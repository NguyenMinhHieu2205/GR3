class_name SaveManager
extends RefCounted

const SAVE_PATH := "user://save_game.json"
const RECORD_PATH := "user://records.json"
const SAVE_VERSION := 1
const STARTING_STARS := 3

static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

static func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Failed to open save file")
		return {}
	var data: Variant = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Invalid save format")
		return {}
	if int(data.get("version", 0)) != SAVE_VERSION:
		push_error("Save version mismatch")
		return {}
	return data

static func save_game(state: GameState) -> bool:
	var data: Dictionary = state.to_save_data()
	data["version"] = SAVE_VERSION
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Failed to write save file")
		return false
	file.store_string(JSON.stringify(data))
	return true

static func clear_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var abs_path: String = ProjectSettings.globalize_path(SAVE_PATH)
	DirAccess.remove_absolute(abs_path)

static func load_best_score() -> int:
	return int(load_records().get("best_score", 0))

static func save_best_score(score: int) -> bool:
	var data: Dictionary = load_records()
	data["best_score"] = score
	return save_records(data)

static func load_total_stars() -> int:
	return int(load_records().get("total_stars", STARTING_STARS))

static func add_stars(amount: int) -> bool:
	if amount <= 0:
		return true
	var data: Dictionary = load_records()
	data["total_stars"] = int(data.get("total_stars", STARTING_STARS)) + amount
	data["earned_stars"] = int(data.get("earned_stars", 0)) + amount
	return save_records(data)

static func spend_stars(amount: int) -> bool:
	if amount <= 0:
		return true
	var data: Dictionary = load_records()
	var current: int = int(data.get("total_stars", STARTING_STARS))
	if current < amount:
		return false
	data["total_stars"] = current - amount
	data["spent_stars"] = int(data.get("spent_stars", 0)) + amount
	return save_records(data)

static func add_played_game() -> bool:
	var data: Dictionary = load_records()
	data["games_played"] = int(data.get("games_played", 0)) + 1
	return save_records(data)

static func load_records() -> Dictionary:
	if not FileAccess.file_exists(RECORD_PATH):
		return _default_records()
	var file: FileAccess = FileAccess.open(RECORD_PATH, FileAccess.READ)
	if file == null:
		return _default_records()
	var data: Variant = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return _default_records()
	var records: Dictionary = data
	if not bool(records.get("initialized", false)):
		records["initialized"] = true
		records["total_stars"] = maxi(int(records.get("total_stars", 0)), STARTING_STARS)
	return records

static func save_records(data: Dictionary) -> bool:
	data["initialized"] = true
	var file: FileAccess = FileAccess.open(RECORD_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Failed to write records file")
		return false
	file.store_string(JSON.stringify(data))
	return true

static func _default_records() -> Dictionary:
	return {
		"initialized": true,
		"best_score": 0,
		"total_stars": STARTING_STARS,
		"earned_stars": 0,
		"spent_stars": 0,
		"games_played": 0,
	}
