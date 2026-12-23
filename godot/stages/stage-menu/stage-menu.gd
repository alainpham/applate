extends CanvasLayer

@onready var menu_button: Button = $Layout/MenuButton

func _ready() -> void:
	if PlayerTouchControls.is_available():
		menu_button.text = "Stages"
		menu_button.tooltip_text = ""
		get_viewport().size_changed.connect(_resize_touch_button)
		_resize_touch_button()

func _resize_touch_button() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var scale := minf(viewport_size.x, viewport_size.y) / 720.0
	menu_button.offset_left = menu_button.offset_right - 152.0 * scale
	menu_button.offset_bottom = menu_button.offset_top + 88.0 * scale
	menu_button.add_theme_font_size_override("font_size", roundi(26.0 * scale))

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		return_to_menu()

func return_to_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://stages/main.tscn")
