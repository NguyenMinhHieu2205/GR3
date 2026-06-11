extends Control

@onready var start_menu: Control = $StartMenu
@onready var game_board: UIController = $GameBoard
@onready var menu_card: PanelContainer = $StartMenu/CenterContainer/Card
@onready var menu_title: Label = $StartMenu/CenterContainer/Card/VBoxContainer/TitleLabel
@onready var menu_subtitle: Label = $StartMenu/CenterContainer/Card/VBoxContainer/SubtitleLabel
@onready var menu_difficulty_label: Label = $StartMenu/CenterContainer/Card/VBoxContainer/DifficultyRow/DifficultyLabel
@onready var start_button: Button = $StartMenu/CenterContainer/Card/VBoxContainer/StartButton
@onready var continue_button: Button = $StartMenu/CenterContainer/Card/VBoxContainer/ContinueButton
@onready var difficulty_option: OptionButton = $StartMenu/CenterContainer/Card/VBoxContainer/DifficultyRow/DifficultyOption

const CSV_PATH := "res://tutu.csv"
const MIN_BOARD_SIZE := 10
const MAX_BOARD_SIZE := 24
const MIN_WORD_LENGTH := 3
const MAX_WORD_LENGTH := 20
const WORD_POOL_FACTOR := 5
const GENERATE_ATTEMPTS := 30
const FONT_PATH := "res://assets/fonts/NotoSans-Regular.ttf"

const DIFFICULTY_LABELS := ["Dễ", "Vừa", "Khó"]
const DIFFICULTY_SETTINGS := {
	0: {"min_words": 5, "max_words": 6, "board_size": 10},
	1: {"min_words": 8, "max_words": 10, "board_size": 13},
	2: {"min_words": 12, "max_words": 15, "board_size": 16},
}

var data_loader: DataLoader = DataLoader.new()
var level_generator: LevelGenerator = LevelGenerator.new()
var board_generator: BoardGenerator = BoardGenerator.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	start_button.pressed.connect(_on_start_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	game_board.start_new_game_requested.connect(_on_replay_requested)
	game_board.back_to_menu_requested.connect(_on_back_to_menu_requested)
	start_menu.visible = true
	game_board.visible = false
	_setup_difficulty_options()
	_apply_menu_theme()
	_refresh_continue_button()
	_apply_optional_font()

func _on_start_pressed() -> void:
	_start_new_game()

func _on_continue_pressed() -> void:
	var save: Dictionary = SaveManager.load_game()
	if save.is_empty():
		_start_new_game()
		return
	_load_game(save)

func _on_replay_requested() -> void:
	_start_new_game()

func _on_back_to_menu_requested() -> void:
	start_menu.visible = true
	game_board.visible = false
	_refresh_continue_button()


func _start_new_game() -> void:
	var words: Array[WordEntry] = data_loader.load_csv(CSV_PATH)
	if words.is_empty():
		push_error("No words loaded from CSV")
		return
	var config: Dictionary = _compute_level_config(words)
	var board_width: int = int(config["width"])
	var board_height: int = int(config["height"])
	var words_per_level: int = int(config["words_per_level"])
	var min_placed_words: int = int(config["min_placed"])
	var board: Dictionary = _generate_best_board(words, words_per_level, board_width, board_height, min_placed_words)
	var state: GameState = GameState.new()
	state.set_board(board)
	game_board.setup_with_state(state)
	SaveManager.save_game(state)
	start_menu.visible = false
	game_board.visible = true
	_refresh_continue_button()

func _load_game(save: Dictionary) -> void:
	var board: Dictionary = board_generator.build_board_from_saved(save)
	var state: GameState = GameState.new()
	state.set_board(board)
	var inputs: Variant = save.get("inputs", [])
	if typeof(inputs) == TYPE_ARRAY:
		state.apply_inputs(inputs)
	var stats: Variant = save.get("stats", {})
	if typeof(stats) == TYPE_DICTIONARY:
		state.apply_stats(stats)
	game_board.setup_with_state(state)
	start_menu.visible = false
	game_board.visible = true

func _refresh_continue_button() -> void:
	var has_save: bool = SaveManager.has_save()
	continue_button.disabled = not has_save
	continue_button.visible = true

func _apply_optional_font() -> void:
	if not FileAccess.file_exists(FONT_PATH):
		return
	var font_res: Variant = load(FONT_PATH)
	if font_res == null:
		return
	if font_res is FontFile:
		var theme: Theme = Theme.new()
		theme.set_default_font(font_res)
		self.theme = theme

func _apply_menu_theme() -> void:
	var card_style: StyleBoxFlat = StyleBoxFlat.new()
	card_style.bg_color = Color(0.16, 0.16, 0.19, 1)
	card_style.corner_radius_top_left = 14
	card_style.corner_radius_top_right = 14
	card_style.corner_radius_bottom_left = 14
	card_style.corner_radius_bottom_right = 14
	card_style.border_width_left = 1
	card_style.border_width_top = 1
	card_style.border_width_right = 1
	card_style.border_width_bottom = 1
	card_style.border_color = Color(0.28, 0.28, 0.33, 1)
	menu_card.add_theme_stylebox_override("panel", card_style)

	menu_title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1))
	menu_title.add_theme_font_size_override("font_size", 28)
	menu_subtitle.add_theme_color_override("font_color", Color(0.72, 0.76, 0.82, 1))
	menu_subtitle.add_theme_font_size_override("font_size", 14)
	menu_difficulty_label.add_theme_color_override("font_color", Color(0.88, 0.9, 0.95, 1))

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
	for button in [start_button, continue_button]:
		button.add_theme_stylebox_override("normal", base_button)
		button.add_theme_stylebox_override("hover", hover_button)
		button.add_theme_stylebox_override("pressed", pressed_button)

	difficulty_option.add_theme_stylebox_override("normal", base_button)
	difficulty_option.add_theme_stylebox_override("hover", hover_button)
	difficulty_option.add_theme_stylebox_override("pressed", pressed_button)
	difficulty_option.add_theme_stylebox_override("popup", base_button)
	difficulty_option.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1))
	difficulty_option.add_theme_color_override("font_color_hover", Color(1.0, 1.0, 1.0, 1))

func _setup_difficulty_options() -> void:
	difficulty_option.clear()
	for label in DIFFICULTY_LABELS:
		difficulty_option.add_item(label)
	difficulty_option.select(1)

func _compute_level_config(words: Array[WordEntry]) -> Dictionary:
	var difficulty: Dictionary = _get_difficulty_settings()
	var min_words: int = int(difficulty.get("min_words", 10))
	var max_words: int = int(difficulty.get("max_words", 13))
	var board_size: int = int(difficulty.get("board_size", 15))
	board_size = clampi(board_size, MIN_BOARD_SIZE, MAX_BOARD_SIZE)
	var max_word_length: int = mini(MAX_WORD_LENGTH, board_size)
	var available_words: int = _count_words_in_length_range(words, MIN_WORD_LENGTH, max_word_length)
	if available_words <= 0:
		available_words = words.size()
	var words_per_level: int = _pick_word_count(min_words, max_words, available_words)
	var min_placed: int = mini(min_words, words_per_level)
	return {
		"width": board_size,
		"height": board_size,
		"words_per_level": words_per_level,
		"min_placed": min_placed,
	}

func _generate_best_board(words: Array[WordEntry], word_count: int, board_width: int, board_height: int, min_placed: int) -> Dictionary:
	var best_board: Dictionary = {}
	var best_placed_count: int = -1
	var max_word_length: int = mini(MAX_WORD_LENGTH, mini(board_width, board_height))
	for _attempt in range(GENERATE_ATTEMPTS):
		var level_words: Array[WordEntry] = level_generator.pick_words(words, word_count, MIN_WORD_LENGTH, max_word_length, WORD_POOL_FACTOR)
		var board: Dictionary = board_generator.generate_board(level_words, board_width, board_height)
		var placed_count: int = _count_placed_words(board)
		if placed_count > best_placed_count:
			best_placed_count = placed_count
			best_board = board
		if placed_count >= min_placed:
			break
	return best_board

func _pick_word_count(min_words: int, max_words: int, available_words: int) -> int:
	var requested_count: int = rng.randi_range(min_words, max_words)
	return mini(requested_count, available_words)

func _count_placed_words(board: Dictionary) -> int:
	var placed_words: Variant = board.get("placed_words", [])
	if typeof(placed_words) != TYPE_ARRAY:
		return 0
	return placed_words.size()

func _count_words_in_length_range(words: Array[WordEntry], min_len: int, max_len: int) -> int:
	var count: int = 0
	for entry in words:
		if entry.length >= min_len and entry.length <= max_len:
			count += 1
	return count

func _get_difficulty_settings() -> Dictionary:
	var idx: int = difficulty_option.get_selected_id()
	if not DIFFICULTY_SETTINGS.has(idx):
		idx = 1
	return DIFFICULTY_SETTINGS[idx]
