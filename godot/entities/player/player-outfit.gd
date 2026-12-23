class_name PlayerOutfit
extends RefCounted

const NINJA := "ninja"
const FOREMAN := "foreman"
const CAPYBARA := "capybara"
const PRINCESS := "princess"
const CAT := "cat"
const KNIGHT := "knight"
const TEDDY_BEAR := "teddy_bear"
const TIGER := "tiger"
const MESH_NAMES := {
	NINJA: "Character_Ninja",
	FOREMAN: "Character_Foreman",
	CAPYBARA: "Character_Capybara",
	PRINCESS: "Character_Princess",
	CAT: "Character_Cat",
	KNIGHT: "Character_Knight",
	TEDDY_BEAR: "Character_TeddyBear",
	TIGER: "Character_Tiger",
}
const PREFERENCES_PATH := "user://player-outfit.cfg"

static var _selected := _load_selection()

static func get_selected() -> String:
	return _selected

static func select(outfit: String) -> void:
	if outfit == _selected or not MESH_NAMES.has(outfit):
		return
	_selected = outfit
	var preferences := ConfigFile.new()
	preferences.set_value("player", "outfit", outfit)
	var error := preferences.save(PREFERENCES_PATH)
	if error != OK:
		push_warning("Could not save the selected player outfit: " + error_string(error))

static func _load_selection() -> String:
	var preferences := ConfigFile.new()
	if preferences.load(PREFERENCES_PATH) == OK:
		var outfit: String = str(preferences.get_value("player", "outfit", NINJA))
		if MESH_NAMES.has(outfit):
			return outfit
	return NINJA
