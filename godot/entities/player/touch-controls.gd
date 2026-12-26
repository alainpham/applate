class_name PlayerTouchControls
extends Control

signal aim_dragged(relative: Vector2)
signal throw_aim_changed(aiming: bool)
signal jump_requested
signal roll_requested
signal throw_requested

enum Gesture { NONE, MOVE, LOOK, JUMP, ROLL, CROUCH, THROW }

const STICK_RADIUS := 66.0
const ACTION_RADIUS := 48.0
const THROW_RADIUS := 68.0
const STICK_DEADZONE := 0.12
const OUTLINE := Color(0.82, 0.93, 1.0, 0.78)
const BACKGROUND := Color(0.04, 0.1, 0.16, 0.68)
const PRESSED := Color(0.26, 0.49, 0.68, 0.94)

var movement := Vector2.ZERO
var crouch_enabled := false
var _stick_origin := Vector2.ZERO
var _touches: Dictionary[int, Gesture] = {}
var _aim_positions: Dictionary[int, Vector2] = {}

static func is_available() -> bool:
	return (
		OS.has_feature("mobile")
		or OS.has_feature("web_android")
		or OS.has_feature("web_ios")
		or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())
	)

func _ready() -> void:
	visible = is_available()
	set_process_input(visible)
	set_process_unhandled_input(visible)
	resized.connect(_cancel_touches)

func is_aiming_throw() -> bool:
	return Gesture.THROW in _touches.values()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch or not event.pressed or event.canceled:
		return
	var gesture := _gesture_at(event.position)
	if gesture == Gesture.NONE or gesture in _touches.values():
		return
	_touches[event.index] = gesture
	get_viewport().set_input_as_handled()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match gesture:
		Gesture.MOVE:
			_stick_origin = event.position
		Gesture.LOOK, Gesture.THROW:
			_aim_positions[event.index] = event.position
		Gesture.JUMP:
			jump_requested.emit()
		Gesture.ROLL:
			roll_requested.emit()
		Gesture.CROUCH:
			crouch_enabled = not crouch_enabled
	if gesture == Gesture.THROW:
		throw_aim_changed.emit(true)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag and event.index in _touches:
		get_viewport().set_input_as_handled()
		match _touches[event.index]:
			Gesture.MOVE:
				var offset: Vector2 = (event.position - _stick_origin) / (STICK_RADIUS * _layout_scale())
				var strength := clampf(inverse_lerp(STICK_DEADZONE, 1.0, offset.length()), 0.0, 1.0)
				movement = offset.normalized() * strength
				queue_redraw()
			Gesture.LOOK, Gesture.THROW:
				# Godot Web can mix up relative deltas when multiple fingers are down.
				var relative: Vector2 = event.position - _aim_positions[event.index]
				_aim_positions[event.index] = event.position
				if _touches[event.index] == Gesture.THROW or not is_aiming_throw():
					aim_dragged.emit(relative / _layout_scale())
	elif event is InputEventScreenTouch and (not event.pressed or event.canceled) and event.index in _touches:
		get_viewport().set_input_as_handled()
		var gesture: Gesture = _touches[event.index]
		_touches.erase(event.index)
		_aim_positions.erase(event.index)
		if gesture == Gesture.MOVE:
			movement = Vector2.ZERO
		elif gesture == Gesture.THROW:
			throw_aim_changed.emit(false)
			if not event.canceled:
				throw_requested.emit()
		queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_touches()

func _cancel_touches() -> void:
	var was_aiming := is_aiming_throw()
	_touches.clear()
	_aim_positions.clear()
	movement = Vector2.ZERO
	if was_aiming:
		throw_aim_changed.emit(false)
	queue_redraw()

func _gesture_at(point: Vector2) -> Gesture:
	var scale := _layout_scale()
	if point.distance_to(_throw_center()) <= THROW_RADIUS * scale:
		return Gesture.THROW
	if point.distance_to(_jump_center()) <= ACTION_RADIUS * scale:
		return Gesture.JUMP
	if point.distance_to(_roll_center()) <= ACTION_RADIUS * scale:
		return Gesture.ROLL
	if point.distance_to(_crouch_center()) <= ACTION_RADIUS * scale:
		return Gesture.CROUCH
	if point.x >= size.x * 0.5:
		return Gesture.LOOK
	if point.y >= size.y * 0.5:
		return Gesture.MOVE
	return Gesture.NONE

func _layout_scale() -> float:
	return maxf(minf(size.x, size.y) / 720.0, 0.001)

func _throw_center() -> Vector2:
	return size - Vector2(108.0, 116.0) * _layout_scale()

func _jump_center() -> Vector2:
	return size - Vector2(108.0, 254.0) * _layout_scale()

func _roll_center() -> Vector2:
	return size - Vector2(242.0, 106.0) * _layout_scale()

func _crouch_center() -> Vector2:
	return size - Vector2(242.0, 244.0) * _layout_scale()

func _draw() -> void:
	var scale := _layout_scale()
	var moving := Gesture.MOVE in _touches.values()
	var aiming := is_aiming_throw()
	var stick_center := _stick_origin if moving else Vector2(118.0 * scale, size.y - 118.0 * scale)
	draw_circle(stick_center, STICK_RADIUS * scale, BACKGROUND, true, -1.0, true)
	draw_circle(stick_center, STICK_RADIUS * scale, OUTLINE, false, 2.0 * scale, true)
	if moving:
		draw_circle(stick_center + movement * STICK_RADIUS * scale * 0.65, 24.0 * scale, OUTLINE, true, -1.0, true)
	else:
		_draw_label("Move", stick_center, roundi(23.0 * scale))
	_draw_button("Roll", _roll_center(), ACTION_RADIUS * scale, Gesture.ROLL in _touches.values())
	_draw_button("Jump", _jump_center(), ACTION_RADIUS * scale, Gesture.JUMP in _touches.values())
	_draw_button("Stand" if crouch_enabled else "Crouch", _crouch_center(), ACTION_RADIUS * scale, crouch_enabled)
	_draw_button("Throw", _throw_center(), THROW_RADIUS * scale, aiming)

func _draw_button(label: String, center: Vector2, radius: float, pressed: bool) -> void:
	draw_circle(center, radius, PRESSED if pressed else BACKGROUND, true, -1.0, true)
	draw_circle(center, radius, OUTLINE, false, 2.0 * _layout_scale(), true)
	_draw_label(label, center, roundi(23.0 * _layout_scale()))

func _draw_label(label: String, center: Vector2, font_size: int) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	draw_string(font, center + Vector2(-width * 0.5, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
