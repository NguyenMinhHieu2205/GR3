class_name LevelGenerator
extends RefCounted

func pick_words(all_words: Array[WordEntry], count: int, min_len: int, max_len: int, _extra_factor: int = 2) -> Array[WordEntry]:
	var filtered: Array[WordEntry] = []
	for entry in all_words:
		if entry.length < min_len or entry.length > max_len:
			continue
		filtered.append(entry)
	if filtered.is_empty():
		return []

	filtered.shuffle()
	var result: Array[WordEntry] = []
	var letter_pool: Dictionary = {}
	var fallback: Array[WordEntry] = []
	var target: int = mini(count, filtered.size())

	var first: WordEntry = filtered.pop_back()
	result.append(first)
	_add_letters(first, letter_pool)

	for entry in filtered:
		if result.size() >= target:
			break
		if _shares_letter(entry, letter_pool):
			result.append(entry)
			_add_letters(entry, letter_pool)
		else:
			fallback.append(entry)

	for entry in fallback:
		if result.size() >= target:
			break
		result.append(entry)
		_add_letters(entry, letter_pool)

	return result

func _shares_letter(entry: WordEntry, letter_pool: Dictionary) -> bool:
	for letter in entry.letters:
		if letter_pool.has(letter):
			return true
	return false

func _add_letters(entry: WordEntry, letter_pool: Dictionary) -> void:
	for letter in entry.letters:
		letter_pool[letter] = true
