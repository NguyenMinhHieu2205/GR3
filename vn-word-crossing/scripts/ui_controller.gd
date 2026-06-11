class_name UIController
extends Control

signal start_new_game_requested
signal back_to_menu_requested

const TILE_SCENE := preload("res://scenes/Tile.tscn")
const MAX_TILE_SIZE := 40
const MIN_TILE_SIZE := 22
const BOARD_MARGIN_WIDTH := 342
const BOARD_MARGIN_HEIGHT := 150
const HINT_LETTER_COST := 1
const HINT_WORD_COST := 3

@onready var board_grid: GridContainer = $MarginContainer/RootVBox/RootHBox/LeftColumn/BoardCard/BoardBox/BoardGrid
@onready var clue_title: Label = $MarginContainer/RootVBox/RootHBox/RightColumn/ControlCard/ControlBox/ClueTitle
@onready var clue_list: HFlowContainer = $MarginContainer/RootVBox/RootHBox/RightColumn/ControlCard/ControlBox/ClueList
@onready var replay_button: Button = $MarginContainer/RootVBox/RootHBox/RightColumn/ControlCard/ControlBox/ActionRow/ReplayButton
@onready var menu_button: Button = $MarginContainer/RootVBox/HeaderBar/MenuButton
@onready var hint_letter_button: Button = $MarginContainer/RootVBox/RootHBox/RightColumn/ControlCard/ControlBox/ActionRow/HintLetterButton
@onready var hint_word_button: Button = $MarginContainer/RootVBox/RootHBox/RightColumn/ControlCard/ControlBox/ActionRow/HintWordButton
@onready var guess_input: LineEdit = $MarginContainer/RootVBox/RootHBox/RightColumn/ControlCard/ControlBox/GuessRow/GuessInput
@onready var guess_button: Button = $MarginContainer/RootVBox/RootHBox/RightColumn/ControlCard/ControlBox/GuessRow/GuessButton
@onready var status_label: Label = $MarginContainer/RootVBox/RootHBox/RightColumn/ControlCard/ControlBox/StatusLabel
@onready var stats_label: Label = $MarginContainer/RootVBox/RootHBox/RightColumn/ControlCard/ControlBox/StatsLabel
@onready var time_label: Label = $MarginContainer/RootVBox/HeaderBar/TimeLabel
@onready var completion_card: PanelContainer = $MarginContainer/RootVBox/RootHBox/RightColumn/CompletionCard
@onready var completion_box: VBoxContainer = $MarginContainer/RootVBox/RootHBox/RightColumn/CompletionCard/CompletionBox
@onready var completion_title: Label = $MarginContainer/RootVBox/RootHBox/RightColumn/CompletionCard/CompletionBox/StatsTitle
@onready var completion_bar: ProgressBar = $MarginContainer/RootVBox/RootHBox/RightColumn/CompletionCard/CompletionBox/CompletionRow/CompletionBar
@onready var accuracy_bar: ProgressBar = $MarginContainer/RootVBox/RootHBox/RightColumn/CompletionCard/CompletionBox/AccuracyRow/AccuracyBar
@onready var history_list: VBoxContainer = $MarginContainer/RootVBox/RootHBox/RightColumn/CompletionCard/CompletionBox/HistoryList
@onready var win_overlay: ColorRect = $WinOverlay
@onready var win_popup: PanelContainer = $WinOverlay/WinPopup
@onready var win_summary: Label = $WinOverlay/WinPopup/WinBox/WinSummary
@onready var win_stats: Label = $WinOverlay/WinPopup/WinBox/WinStats
@onready var win_progress: ProgressBar = $WinOverlay/WinPopup/WinBox/WinProgress
@onready var win_continue_button: Button = $WinOverlay/WinPopup/WinBox/WinButtons/WinContinueButton
@onready var win_menu_button: Button = $WinOverlay/WinPopup/WinBox/WinButtons/WinMenuButton
@onready var input_controller: InputController = $InputController

var game_state: GameState
var tile_buttons: Dictionary = {}
var clue_labels: Dictionary = {}
var clue_texts: Dictionary = {}
var last_time_second: int = -1
var completion_revealed: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var best_score: int = 0
var total_stars: int = 0

func _ready() -> void:
	replay_button.pressed.connect(_on_replay_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	hint_letter_button.pressed.connect(_on_hint_letter_pressed)
	hint_word_button.pressed.connect(_on_hint_word_pressed)
	guess_button.pressed.connect(_on_guess_pressed)
	guess_input.text_submitted.connect(_on_guess_submitted)
	win_continue_button.pressed.connect(_on_win_continue_pressed)
	win_menu_button.pressed.connect(_on_win_menu_pressed)
	set_process(true)
	hint_letter_button.text = "Lộ 1 chữ (-%d★)" % HINT_LETTER_COST
	hint_word_button.text = "Lộ cả từ (-%d★)" % HINT_WORD_COST
	_apply_ui_theme()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and game_state != null:
		_apply_board_layout()

func setup_with_state(state: GameState) -> void:
	game_state = state
	best_score = SaveManager.load_best_score()
	total_stars = SaveManager.load_total_stars()
	_build_board()
	_build_clues()
	_show_play_widgets(false)
	completion_card.visible = false
	win_overlay.visible = false
	completion_revealed = false
	guess_input.text = ""
	input_controller.setup(self, state)
	refresh_all_tiles()
	refresh_clues()
	_update_guess_placeholder()
	_update_status()
	_start_selected_word_timer()
	_update_time_label()
	_refresh_history()
	_play_intro_animation()

func _process(_delta: float) -> void:
	if game_state == null:
		return
	var seconds: int = game_state.get_elapsed_seconds()
	if seconds != last_time_second:
		last_time_second = seconds
		_update_time_label()

func refresh_tile(pos: Vector2i) -> void:
	if not tile_buttons.has(pos):
		return
	var tile_button: TileButton = tile_buttons[pos]
	var is_selected: bool = input_controller.selected_pos == pos
	var cell: Variant = game_state.get_tile(pos)
	var is_active: bool = false
	if cell != null and input_controller.active_word_id >= 0:
		var word_ids: Array = cell.get("word_ids", [])
		if word_ids.has(input_controller.active_word_id):
			is_active = true
	tile_button.update_view(cell, is_selected, is_active)

func refresh_all_tiles() -> void:
	for pos in tile_buttons.keys():
		refresh_tile(pos)

func _build_board() -> void:
	_clear_children(board_grid)
	tile_buttons = {}
	var tile_size: int = _apply_board_layout()
	for y in range(game_state.height):
		for x in range(game_state.width):
			var tile: TileButton = TILE_SCENE.instantiate()
			tile.set_display_size(tile_size)
			tile.grid_pos = Vector2i(x, y)
			tile.tile_pressed.connect(_on_tile_pressed)
			board_grid.add_child(tile)
			var pos: Vector2i = Vector2i(x, y)
			tile_buttons[pos] = tile
			tile.update_view(game_state.get_tile(pos), false, false)

func _apply_board_layout() -> int:
	var tile_size: int = _get_tile_size_for_board(game_state.width, game_state.height)
	var tile_spacing: int = _get_tile_spacing(tile_size)
	board_grid.columns = game_state.width
	board_grid.add_theme_constant_override("h_separation", tile_spacing)
	board_grid.add_theme_constant_override("v_separation", tile_spacing)
	for tile in tile_buttons.values():
		tile.set_display_size(tile_size)
	return tile_size

func _get_tile_size_for_board(width: int, height: int) -> int:
	var viewport_size: Vector2 = get_viewport_rect().size
	var available_width: float = maxf(220.0, viewport_size.x - float(BOARD_MARGIN_WIDTH))
	var available_height: float = maxf(220.0, viewport_size.y - float(BOARD_MARGIN_HEIGHT))
	var width_based: int = int(floor((available_width - float(maxi(width - 1, 0) * 2)) / float(maxi(width, 1))))
	var height_based: int = int(floor((available_height - float(maxi(height - 1, 0) * 2)) / float(maxi(height, 1))))
	return clampi(mini(width_based, height_based), MIN_TILE_SIZE, MAX_TILE_SIZE)

func _get_tile_spacing(tile_size: int) -> int:
	if tile_size <= 24:
		return 1
	if tile_size <= 32:
		return 2
	return 3

func _build_clues() -> void:
	_clear_children(clue_list)
	clue_labels = {}
	clue_texts = {}
	var index: int = 1
	for word_data in game_state.placed_words:
		var entry: WordEntry = word_data["entry"]
		var label: Button = Button.new()
		var hidden_text: String = str(index)
		var hint_text: String = "%d. %s" % [index, entry.meaning]
		label.text = hidden_text
		label.custom_minimum_size = Vector2(36, 32)
		label.focus_mode = Control.FOCUS_NONE
		label.pressed.connect(_on_clue_pressed.bind(word_data["id"]))
		clue_list.add_child(label)
		clue_labels[word_data["id"]] = label
		clue_texts[word_data["id"]] = {"hidden": hidden_text, "hint": hint_text}
		index += 1
	_update_clue_title()

func _build_keyboard() -> void:
	pass

func _build_diacritics() -> void:
	pass

func _update_status() -> void:
	if game_state == null:
		status_label.text = ""
		return
	var completed: int = game_state.count_completed()
	var total: int = game_state.placed_words.size()
	status_label.text = "Đã đúng %d/%d từ | Điểm: %d | Sao: %d | Kỷ lục: %d" % [completed, total, game_state.score, total_stars, best_score]
	if game_state.is_complete():
		status_label.text = "Hoàn thành!"
		_show_completion_card()
	_update_stats()

func refresh_clues() -> void:
	if game_state == null:
		return
	_update_clue_title()
	for word_data in game_state.placed_words:
		var word_id: int = word_data["id"]
		var label: Button = clue_labels.get(word_id, null)
		if label == null:
			continue
		var text_data: Dictionary = {}
		var raw_text_data: Variant = clue_texts.get(word_id, {})
		if typeof(raw_text_data) == TYPE_DICTIONARY:
			text_data = raw_text_data
		var hidden_text: String = String(text_data.get("hidden", label.text))
		var completed: bool = bool(word_data.get("completed", false))
		if completed:
			label.text = "%s ✓" % hidden_text
			_set_clue_style(label, Color(0.2, 0.75, 0.3), Color(0.75, 1.0, 0.8))
		elif word_id == input_controller.active_word_id:
			label.text = hidden_text
			_set_clue_style(label, Color(0.3, 0.7, 1.0), Color(0.7, 0.9, 1.0))
		else:
			label.text = hidden_text
			_clear_clue_style(label)

	if game_state != null and game_state.is_complete() and not completion_revealed:
		_show_completion_card()

func _on_tile_pressed(pos: Vector2i) -> void:
	input_controller.select_tile(pos)
	_start_selected_word_timer()
	refresh_clues()
	_update_guess_placeholder()

func _on_clue_pressed(word_id: int) -> void:
	input_controller.select_word(word_id)
	_start_selected_word_timer()
	guess_input.text = ""
	refresh_all_tiles()
	refresh_clues()
	_update_guess_placeholder()

func _on_letter_button_pressed(letter: String) -> void:
	input_controller.apply_letter(letter)

func _on_tone_pressed(tone: int) -> void:
	input_controller.apply_tone(tone)

func _on_check_pressed() -> void:
	game_state.check_all_words()
	refresh_all_tiles()
	refresh_clues()
	_update_status()
	SaveManager.save_game(game_state)

func _on_replay_pressed() -> void:
	emit_signal("start_new_game_requested")

func _on_menu_pressed() -> void:
	if game_state != null:
		SaveManager.save_game(game_state)
	emit_signal("back_to_menu_requested")

func _on_win_continue_pressed() -> void:
	emit_signal("start_new_game_requested")

func _on_win_menu_pressed() -> void:
	if game_state != null:
		SaveManager.save_game(game_state)
	emit_signal("back_to_menu_requested")

func _on_hint_letter_pressed() -> void:
	if not _apply_hint("letter"):
		status_label.text = "Hãy chọn gợi ý"

func _on_hint_word_pressed() -> void:
	if not _apply_hint("word"):
		status_label.text = "Hãy chọn gợi ý"

func _on_guess_submitted(_text: String) -> void:
	_on_guess_pressed()

func _on_guess_pressed() -> void:
	if game_state == null:
		return
	var word_id: int = input_controller.active_word_id
	if word_id < 0:
		status_label.text = "Hãy chọn gợi ý"
		return
	var guess: String = guess_input.text.strip_edges()
	if guess == "":
		return
	var word_data: Variant = game_state.get_word_data(word_id)
	if word_data == null:
		return
	var entry: WordEntry = word_data["entry"]
	var correct: bool = VietnameseNormalizer.matches_answer(guess, entry.word)
	if correct:
		var earned_score: int = game_state.award_score_for_word(word_id)
		game_state.record_guess(word_id, guess, correct, earned_score)
		game_state.reveal_word(word_id)
		game_state.pause_active_word_timer()
		guess_input.text = ""
		refresh_all_tiles()
		refresh_clues()
		_update_status()
		_refresh_history()
		SaveManager.save_game(game_state)
	else:
		game_state.record_guess(word_id, guess, correct)
		status_label.text = "Chưa đúng, thử lại"
		_update_stats()
		_update_time_label()
		_refresh_history()
		SaveManager.save_game(game_state)

func _update_guess_placeholder() -> void:
	if game_state == null:
		return
	var word_id: int = input_controller.active_word_id
	if word_id < 0:
		guess_input.placeholder_text = "Nhập từ đoán"
		return
	var word_data: Variant = game_state.get_word_data(word_id)
	if word_data == null:
		guess_input.placeholder_text = "Nhập từ đoán"
		return
	var entry: WordEntry = word_data["entry"]
	guess_input.placeholder_text = "Nhập từ (%d chữ)" % entry.length

func _apply_hint(kind: String) -> bool:
	if game_state == null:
		return false
	var word_id: int = input_controller.active_word_id
	if word_id < 0:
		return false
	var cost: int = _get_hint_cost(kind)
	if total_stars < cost:
		status_label.text = "Không đủ sao để dùng gợi ý (%d sao)" % cost
		return false
	if not SaveManager.spend_stars(cost):
		status_label.text = "Không đủ sao để dùng gợi ý (%d sao)" % cost
		return false
	total_stars -= cost
	var changed: bool = false
	var hint_message: String = ""
	if kind == "letter":
		var letter_result: Dictionary = _apply_letter_hint(word_id)
		changed = bool(letter_result.get("changed", false))
		hint_message = String(letter_result.get("message", ""))
		if changed:
			game_state.mark_hinted_letter(word_id)
	elif kind == "word":
		changed = game_state.reveal_word(word_id)
		if changed:
			game_state.mark_hinted_word(word_id)
			game_state.pause_active_word_timer()
	if not changed:
		SaveManager.add_stars(cost)
		total_stars += cost
		return false
	refresh_all_tiles()
	refresh_clues()
	_update_status()
	if hint_message != "":
		status_label.text = hint_message
	SaveManager.save_game(game_state)
	return true

func _get_hint_cost(kind: String) -> int:
	if kind == "word":
		return HINT_WORD_COST
	return HINT_LETTER_COST

func _apply_letter_hint(word_id: int) -> Dictionary:
	var word_data: Variant = game_state.get_word_data(word_id)
	if word_data == null:
		return {"changed": false, "message": ""}
	var entry: WordEntry = word_data["entry"]
	var start: Vector2i = Vector2i(word_data["start"])
	var dir: Vector2i = Vector2i(word_data["dir"])
	var positions: Array[Vector2i] = []
	for i in range(entry.length):
		var pos: Vector2i = start + dir * i
		var cell: Variant = game_state.get_tile(pos)
		if cell == null:
			continue
		if String(cell.get("input_char", "")) == cell["original_char"]:
			continue
		positions.append(pos)
	if positions.is_empty():
		return {"changed": false, "message": ""}
	rng.randomize()
	var reveal_pos: Vector2i = positions[0]
	var mode: int = rng.randi_range(0, 2)
	var message: String = ""
	if mode == 0:
		reveal_pos = positions[0]
		message = "Đã mở chữ đầu"
	elif mode == 1:
		reveal_pos = positions[rng.randi_range(0, positions.size() - 1)]
		message = "Đã mở một chữ ngẫu nhiên"
	else:
		var middle_index: int = int(positions.size() / 2)
		reveal_pos = positions[middle_index]
		message = "Đã mở chữ ở giữa"
	var cell_to_reveal: Variant = game_state.get_tile(reveal_pos)
	if cell_to_reveal == null:
		return {"changed": false, "message": ""}
	cell_to_reveal["input_char"] = cell_to_reveal["original_char"]
	cell_to_reveal["is_filled"] = true
	cell_to_reveal["is_correct"] = true
	game_state.check_word(word_id)
	return {"changed": true, "message": message}

func _update_clue_title() -> void:
	if game_state == null:
		return
	var word_id: int = input_controller.active_word_id
	if word_id < 0:
		clue_title.text = "Chọn số để xem gợi ý (%d)" % game_state.placed_words.size()
		return
	var text_data: Dictionary = {}
	var raw_text_data: Variant = clue_texts.get(word_id, {})
	if typeof(raw_text_data) == TYPE_DICTIONARY:
		text_data = raw_text_data
	clue_title.text = String(text_data.get("hint", "Gợi ý (%d)" % game_state.placed_words.size()))

func _update_stats() -> void:
	if game_state == null:
		stats_label.text = ""
		return
	if not completion_revealed:
		stats_label.text = "Điểm: %d | Sao: %d | Kỷ lục: %d\n%s" % [game_state.score, total_stars, best_score, _get_mission_summary_text()]
		completion_bar.value = 0
		accuracy_bar.value = 0
		return
	var completed: int = game_state.count_completed()
	var total: int = game_state.placed_words.size()
	var attempts: int = game_state.guess_attempts
	var correct: int = game_state.guess_correct
	var accuracy: String = "--"
	if attempts > 0:
		var percent: int = int(round(float(correct) / float(attempts) * 100.0))
		accuracy = "%d%% (%d/%d)" % [percent, correct, attempts]
	stats_label.text = "Điểm: %d | Sao: %d | Kỷ lục: %d | Hoàn thành: %d/%d | Tỉ lệ đúng: %s\n%s" % [game_state.score, total_stars, best_score, completed, total, accuracy, _get_mission_summary_text()]
	var completion_percent: int = 0
	if total > 0:
		completion_percent = int(round(float(completed) / float(total) * 100.0))
	completion_bar.value = completion_percent
	accuracy_bar.value = 0 if attempts == 0 else int(round(float(correct) / float(attempts) * 100.0))

func _update_time_label() -> void:
	if game_state == null:
		time_label.text = ""
		return
	var seconds: int = game_state.get_elapsed_seconds()
	var minutes: int = int(seconds / 60)
	var remain: int = int(seconds % 60)
	time_label.text = "Thời gian: %02d:%02d" % [minutes, remain]

func _show_play_widgets(visible_state: bool) -> void:
	if not visible_state:
		stats_label.text = ""
		time_label.text = ""
		completion_card.visible = false

func _apply_ui_theme() -> void:
	var card_style: StyleBoxFlat = StyleBoxFlat.new()
	card_style.bg_color = Color(0.16, 0.16, 0.19, 1)
	card_style.corner_radius_top_left = 12
	card_style.corner_radius_top_right = 12
	card_style.corner_radius_bottom_left = 12
	card_style.corner_radius_bottom_right = 12
	card_style.border_width_left = 1
	card_style.border_width_top = 1
	card_style.border_width_right = 1
	card_style.border_width_bottom = 1
	card_style.border_color = Color(0.28, 0.28, 0.33, 1)
	for panel in [completion_card, win_popup]:
		panel.add_theme_stylebox_override("panel", card_style)

	var base_button: StyleBoxFlat = StyleBoxFlat.new()
	base_button.bg_color = Color(0.24, 0.24, 0.28, 1)
	base_button.corner_radius_top_left = 10
	base_button.corner_radius_top_right = 10
	base_button.corner_radius_bottom_left = 10
	base_button.corner_radius_bottom_right = 10
	base_button.border_width_left = 1
	base_button.border_width_top = 1
	base_button.border_width_right = 1
	base_button.border_width_bottom = 1
	base_button.border_color = Color(0.38, 0.38, 0.43, 1)
	var hover_button: StyleBoxFlat = base_button.duplicate() as StyleBoxFlat
	hover_button.bg_color = Color(0.30, 0.30, 0.35, 1)
	var pressed_button: StyleBoxFlat = base_button.duplicate() as StyleBoxFlat
	pressed_button.bg_color = Color(0.20, 0.20, 0.24, 1)
	for button in [replay_button, menu_button, guess_button, hint_letter_button, hint_word_button, win_continue_button, win_menu_button]:
		button.add_theme_stylebox_override("normal", base_button)
		button.add_theme_stylebox_override("hover", hover_button)
		button.add_theme_stylebox_override("pressed", pressed_button)

	var progress_fill: StyleBoxFlat = StyleBoxFlat.new()
	progress_fill.bg_color = Color(0.25, 0.75, 0.95, 1)
	progress_fill.corner_radius_top_left = 10
	progress_fill.corner_radius_top_right = 10
	progress_fill.corner_radius_bottom_left = 10
	progress_fill.corner_radius_bottom_right = 10
	var progress_bg: StyleBoxFlat = StyleBoxFlat.new()
	progress_bg.bg_color = Color(0.12, 0.12, 0.14, 1)
	progress_bg.corner_radius_top_left = 10
	progress_bg.corner_radius_top_right = 10
	progress_bg.corner_radius_bottom_left = 10
	progress_bg.corner_radius_bottom_right = 10
	for bar in [completion_bar, accuracy_bar, win_progress]:
		bar.add_theme_stylebox_override("fill", progress_fill)
		bar.add_theme_stylebox_override("background", progress_bg)

func _show_completion_card() -> void:
	if completion_revealed:
		return
	completion_revealed = true
	_update_best_score()
	var earned_stars: int = _award_mission_stars()
	completion_card.visible = false
	_show_play_widgets(true)
	_update_stats()
	win_overlay.visible = true
	win_summary.text = "Bạn đạt %d/3 sao nhiệm vụ." % game_state.get_mission_star_count()
	var completed: int = game_state.count_completed()
	var total: int = game_state.placed_words.size()
	var attempts: int = game_state.guess_attempts
	var correct: int = game_state.guess_correct
	var accuracy: int = 0
	if attempts > 0:
		accuracy = int(round(float(correct) / float(attempts) * 100.0))
	win_stats.text = "Điểm %d | +%d sao | Tổng sao %d | Kỷ lục %d | Đúng %d/%d từ | Tỉ lệ đúng %d%% | Thời gian %s\n%s" % [game_state.score, earned_stars, total_stars, best_score, completed, total, accuracy, time_label.text.replace("Thời gian: ", ""), _get_mission_summary_text()]
	win_progress.value = 100.0
	win_overlay.modulate = Color(1, 1, 1, 0)
	win_popup.scale = Vector2(0.92, 0.92)
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(win_overlay, "modulate", Color(1, 1, 1, 1), 0.2)
	tween.parallel().tween_property(win_popup, "scale", Vector2(1, 1), 0.22)

func _play_intro_animation() -> void:
	modulate = Color(1, 1, 1, 0)
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate", Color(1, 1, 1, 1), 0.25)

func _set_clue_style(button: Button, border_color: Color, text_color: Color) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.draw_center = false
	style.set_border_width_all(2)
	style.border_color = border_color
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_color_hover", text_color)
	button.add_theme_color_override("font_color_pressed", text_color)

func _clear_clue_style(button: Button) -> void:
	button.remove_theme_stylebox_override("normal")
	button.remove_theme_stylebox_override("hover")
	button.remove_theme_stylebox_override("pressed")
	button.remove_theme_color_override("font_color")
	button.remove_theme_color_override("font_color_hover")
	button.remove_theme_color_override("font_color_pressed")

func _refresh_history() -> void:
	if game_state == null:
		return
	_clear_children(history_list)
	var history: Array[Dictionary] = game_state.guess_history
	for i in range(history.size() - 1, -1, -1):
		var item: Variant = history[i]
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var time_sec: int = int(item.get("time", 0))
		var minutes: int = int(time_sec / 60)
		var remain: int = int(time_sec % 60)
		var time_text: String = "%02d:%02d" % [minutes, remain]
		var word: String = String(item.get("word", ""))
		var guess: String = String(item.get("guess", ""))
		var correct: bool = bool(item.get("correct", false))
		var result_text: String = "Đúng" if correct else "Sai"
		var earned_score: int = int(item.get("score", 0))
		var label: Label = Label.new()
		label.text = "%s | %s | %s | %s | +%d" % [time_text, word, guess, result_text, earned_score]
		history_list.add_child(label)

func _start_selected_word_timer() -> void:
	if game_state == null:
		return
	game_state.select_word_timer(input_controller.active_word_id)

func _update_best_score() -> void:
	if game_state == null or game_state.score <= best_score:
		return
	best_score = game_state.score
	SaveManager.save_best_score(best_score)

func _award_mission_stars() -> int:
	if game_state == null or game_state.stars_awarded:
		return 0
	var earned: int = game_state.get_mission_star_count()
	if earned > 0:
		SaveManager.add_stars(earned)
		total_stars += earned
	SaveManager.add_played_game()
	game_state.stars_awarded = true
	SaveManager.save_game(game_state)
	return earned

func _get_mission_summary_text() -> String:
	if game_state == null or game_state.missions.is_empty():
		return ""
	var lines: Array[String] = []
	for mission in game_state.missions:
		var mark: String = "✓" if game_state.is_mission_complete(mission) else "•"
		var text: String = String(mission.get("text", ""))
		var progress: String = game_state.get_mission_progress_text(mission)
		if progress != "":
			lines.append("%s %s (%s)" % [mark, text, progress])
		else:
			lines.append("%s %s" % [mark, text])
	return "\n".join(lines)

func _clear_children(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()
