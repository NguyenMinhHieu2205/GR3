class_name DataLoader
extends RefCounted

const CACHE_PATH := "user://words_cache.json"
const CACHE_VERSION := 2

var _memory_cache_path: String = ""
var _memory_cache: Array[WordEntry] = []

func load_csv(path: String) -> Array[WordEntry]:
	if _memory_cache_path == path and not _memory_cache.is_empty():
		return _memory_cache
	var cached: Array[WordEntry] = _load_cache(path)
	if not cached.is_empty():
		_memory_cache_path = path
		_memory_cache = cached
		return cached
	var results: Array[WordEntry] = _load_csv_raw(path)
	if not results.is_empty():
		_save_cache(path, results)
		_memory_cache_path = path
		_memory_cache = results
	return results

func _load_csv_raw(path: String) -> Array[WordEntry]:
	var results: Array[WordEntry] = []
	if not FileAccess.file_exists(path):
		push_error("CSV not found: %s" % path)
		return results
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open CSV: %s" % path)
		return results
	if file.eof_reached():
		return results

	var header: PackedStringArray = file.get_csv_line()
	var bom: String = String.chr(65279)
	var lower_header: Array[String] = []
	lower_header.resize(header.size())
	for i in range(header.size()):
		var col: String = String(header[i]).strip_edges().to_lower()
		if i == 0:
			col = col.replace(bom, "")
		lower_header[i] = col
	var word_index: int = lower_header.find("word")
	var meaning_index: int = lower_header.find("meaning")
	if word_index == -1 or meaning_index == -1:
		word_index = lower_header.find("tu")
		meaning_index = lower_header.find("nghia")
	if word_index == -1 or meaning_index == -1:
		word_index = 0
		meaning_index = 1

	var seen: Dictionary = {}
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() == 0:
			continue
		if row.size() <= maxi(word_index, meaning_index):
			continue
		var raw_word: String = String(row[word_index]).strip_edges()
		var raw_meaning: String = String(row[meaning_index]).strip_edges()
		_add_entry(raw_word, raw_meaning, seen, results)
	return results

func load_json(path: String) -> Array[WordEntry]:
	var results: Array[WordEntry] = []
	if not FileAccess.file_exists(path):
		push_error("JSON not found: %s" % path)
		return results
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open JSON: %s" % path)
		return results
	var data: Variant = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_ARRAY:
		push_error("Invalid JSON format for words")
		return results
	var seen: Dictionary = {}
	for item in data:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var raw_word: String = String(item.get("word", "")).strip_edges()
		var raw_meaning: String = String(item.get("meaning", "")).strip_edges()
		_add_entry(raw_word, raw_meaning, seen, results)
	return results

func _add_entry(raw_word: String, raw_meaning: String, seen: Dictionary, results: Array[WordEntry]) -> void:
	if raw_word == "" or raw_meaning == "":
		return
	var clean_word: String = VietnameseNormalizer.clean_word(raw_word)
	var puzzle_word: String = VietnameseNormalizer.compact_word(clean_word)
	if puzzle_word.length() < 3:
		return
	if seen.has(puzzle_word):
		return
	seen[puzzle_word] = true
	results.append(WordEntry.new(clean_word, raw_meaning))

func _load_cache(path: String) -> Array[WordEntry]:
	if not FileAccess.file_exists(CACHE_PATH):
		return []
	var file: FileAccess = FileAccess.open(CACHE_PATH, FileAccess.READ)
	if file == null:
		return []
	var data: Variant = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return []
	if int(data.get("version", 0)) != CACHE_VERSION:
		return []
	if String(data.get("source_path", "")) != path:
		return []
	var expected_mtime: int = int(data.get("source_mtime", -1))
	var expected_size: int = int(data.get("source_size", -1))
	if expected_mtime >= 0 and expected_mtime != FileAccess.get_modified_time(path):
		return []
	if expected_size >= 0 and expected_size != _get_file_size(path):
		return []
	var items: Variant = data.get("words", [])
	if typeof(items) != TYPE_ARRAY:
		return []
	var results: Array[WordEntry] = []
	var seen: Dictionary = {}
	for item in items:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var raw_word: String = String(item.get("word", "")).strip_edges()
		var raw_meaning: String = String(item.get("meaning", "")).strip_edges()
		_add_entry(raw_word, raw_meaning, seen, results)
	return results

func _save_cache(path: String, entries: Array[WordEntry]) -> void:
	var words: Array = []
	for entry in entries:
		words.append({
			"word": entry.word,
			"meaning": entry.meaning,
		})
	var data: Dictionary = {
		"version": CACHE_VERSION,
		"source_path": path,
		"source_mtime": FileAccess.get_modified_time(path),
		"source_size": _get_file_size(path),
		"words": words,
	}
	var file: FileAccess = FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data))

func _get_file_size(path: String) -> int:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return -1
	return int(file.get_length())
