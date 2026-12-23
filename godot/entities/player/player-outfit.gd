class_name PlayerOutfit
extends RefCounted

const NINJA := "ninja"
const FOREMAN := "foreman"
const PREFERENCES_PATH := "user://player-outfit.cfg"

static var _selected := _load_selection()

static func get_selected() -> String:
	return _selected

static func select(outfit: String) -> void:
	if outfit == _selected or outfit not in [NINJA, FOREMAN]:
		return
	_selected = outfit
	var preferences := ConfigFile.new()
	preferences.set_value("player", "outfit", outfit)
	var error := preferences.save(PREFERENCES_PATH)
	if error != OK:
		push_warning("Could not save the selected player outfit: " + error_string(error))

static func _load_selection() -> String:
	var preferences := ConfigFile.new()
	if preferences.load(PREFERENCES_PATH) == OK and preferences.get_value("player", "outfit", NINJA) == FOREMAN:
		return FOREMAN
	return NINJA
