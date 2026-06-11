class_name TileButton
extends Button

signal tile_pressed(pos: Vector2i)

@export var grid_pos: Vector2i = Vector2i(-1, -1)

func _ready() -> void:
	pressed.connect(_on_pressed)
	focus_mode = Control.FOCUS_NONE

func _on_pressed() -> void:
	tile_pressed.emit(grid_pos)

func set_display_size(size: int) -> void:
	custom_minimum_size = Vector2(size, size)
	add_theme_font_size_override("font_size", maxi(12, int(size * 0.55)))

func update_view(cell: Variant, is_selected: bool, is_active_word: bool) -> void:
	if cell == null:
		visible = true
		text = ""
		disabled = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clear_border()
		_clear_text_color()
		modulate = Color(1, 1, 1, 0)
		return
	visible = true
	disabled = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var display: String = String(cell.get("input_char", ""))
	text = display
	var is_correct: bool = bool(cell.get("is_correct", false))
	modulate = Color(1, 1, 1, 1)
	_clear_border()
	_clear_text_color()
	_set_text_color(Color(0.94, 0.96, 0.99))
	if is_correct and display != "":
		_set_text_color(Color(0.25, 0.9, 0.4))
		modulate = Color(0.93, 1.0, 0.94, 1)
	if is_active_word:
		_set_border(Color(0.33, 0.78, 1.0))
		modulate = Color(1, 1, 1, 1)

func _set_border(color: Color) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.draw_center = false
	style.set_border_width_all(2)
	style.border_color = color
	add_theme_stylebox_override("normal", style)
	add_theme_stylebox_override("hover", style)
	add_theme_stylebox_override("pressed", style)

func _clear_border() -> void:
	remove_theme_stylebox_override("normal")
	remove_theme_stylebox_override("hover")
	remove_theme_stylebox_override("pressed")

func _set_text_color(color: Color) -> void:
	add_theme_color_override("font_color", color)
	add_theme_color_override("font_color_hover", color)
	add_theme_color_override("font_color_pressed", color)

func _clear_text_color() -> void:
	remove_theme_color_override("font_color")
	remove_theme_color_override("font_color_hover")
	remove_theme_color_override("font_color_pressed")
