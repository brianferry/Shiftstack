# gdlint: disable=max-public-methods
extends GutTest
## The Settings autoload: defaults, saving, loading and key remapping.
## Uses a throwaway save file so the player's real settings are untouched.

const TEST_PATH := "user://test_settings.cfg"

var _real_path: String


func before_each() -> void:
	_real_path = Settings.save_path
	Settings.save_path = TEST_PATH
	Settings.reset_to_defaults()


func after_each() -> void:
	Settings.reset_to_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Settings.save_path = _real_path


func test_defaults() -> void:
	assert_false(Settings.reduce_flashing)
	assert_false(Settings.reduce_motion)
	assert_false(Settings.easy_mode)
	assert_false(Settings.raise_toggle)
	assert_eq(Settings.rise_mult(), 1.0)
	assert_eq(Settings.damage_mult(), 1.0)


func test_easy_mode_multipliers() -> void:
	Settings.set_option("easy_mode", true)
	assert_eq(Settings.rise_mult(), Settings.EASY_RISE_MULT)
	assert_eq(Settings.damage_mult(), Settings.EASY_DAMAGE_MULT)


func test_options_survive_save_and_load() -> void:
	Settings.set_option("reduce_flashing", true)
	Settings.set_option("music_volume", 0.3)
	Settings.reduce_flashing = false
	Settings.music_volume = 1.0
	Settings.load_settings()
	assert_true(Settings.reduce_flashing)
	assert_almost_eq(Settings.music_volume, 0.3, 0.001)


func test_volume_is_clamped() -> void:
	Settings.set_option("sfx_volume", 1.7)
	assert_eq(Settings.sfx_volume, 1.0)
	Settings.set_option("sfx_volume", -0.5)
	assert_eq(Settings.sfx_volume, 0.0)


func test_volume_drives_the_audio_buses() -> void:
	Settings.set_option("music_volume", 0.0)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")))
	Settings.set_option("music_volume", 0.5)
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")))
	assert_almost_eq(
		AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")), linear_to_db(0.5), 0.01
	)


func test_every_gameplay_action_can_be_rebound() -> void:
	var keys: Array[Key] = [KEY_I, KEY_K, KEY_J, KEY_L, KEY_F, KEY_G, KEY_T, KEY_Y]
	for i in Settings.REMAPPABLE.size():
		var action := Settings.REMAPPABLE[i]
		assert_true(Settings.rebind(action, keys[i]), str(action))
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[i]
		ev.pressed = true
		assert_true(ev.is_action_pressed(action), "%s responds to the new key" % action)


func test_rebind_survives_save_and_load() -> void:
	Settings.rebind(&"swap", KEY_F)
	InputMap.action_erase_events(&"swap")
	Settings.load_settings()
	assert_string_starts_with(Settings.key_names(&"swap"), "F")


func test_rebind_keeps_secondary_keys() -> void:
	Settings.rebind(&"swap", KEY_F)
	assert_eq(Settings.key_names(&"swap"), "F / Z / Enter")


func test_rebind_refuses_reserved_keys() -> void:
	assert_false(Settings.rebind(&"swap", KEY_ESCAPE), "Esc is reserved for menus")
	assert_eq(Settings.key_names(&"swap"), "Space / Z / Enter", "unchanged after refusal")


# Review F3: secondary keys were locked to their default action forever.
func test_rebind_takes_a_key_from_the_action_that_had_it() -> void:
	assert_true(Settings.rebind(&"swap", KEY_A), "A moves from Move left to Swap")
	assert_eq(Settings.key_names(&"swap"), "A / Z / Enter")
	assert_eq(Settings.key_names(&"cursor_left"), "Left", "Move left keeps its other key")


# Review F3: two actions couldn't trade keys.
func test_rebind_to_another_actions_only_key_swaps_them() -> void:
	Settings.rebind(&"restart", KEY_T)
	assert_true(Settings.rebind(&"raise", KEY_T), "T is Retry's only key")
	assert_eq(Settings.key_names(&"raise"), "T / Shift")
	assert_eq(Settings.key_names(&"restart"), "X", "Retry gets Raise's old key")


# Review F2: saved bindings skipped every rebind check.
func test_load_drops_reserved_and_duplicate_keys() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", &"swap", [KEY_ESCAPE, KEY_X])
	cfg.save(TEST_PATH)
	Settings.load_settings()
	assert_false(InputMap.action_has_event(&"swap", _key(KEY_ESCAPE)), "Esc stays menu-only")
	var holders := 0
	for action in Settings.REMAPPABLE:
		if InputMap.action_has_event(action, _key(KEY_X)):
			holders += 1
	assert_eq(holders, 1, "X is bound to one action only")
	assert_ne(Settings.key_names(&"swap"), "", "swap still has a key")


# Review F2: one malformed entry aborted the whole load.
func test_load_survives_a_malformed_entry() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("options", "easy_mode", true)
	cfg.set_value("options", "music_volume", 0.25)
	cfg.set_value("controls", &"cursor_up", 4194320)
	cfg.set_value("controls", &"swap", [KEY_F])
	cfg.save(TEST_PATH)
	Settings.load_settings()
	assert_true(Settings.easy_mode)
	assert_eq(Settings.key_names(&"cursor_up"), "Up / W", "bad entry falls back to defaults")
	assert_eq(Settings.key_names(&"swap"), "F", "later entries still load")
	var bus := AudioServer.get_bus_index(&"Music")
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), linear_to_db(0.25), 0.01)


# Re-review R2: untested load branches.
func test_load_skips_options_of_the_wrong_type_and_clamps_volume() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("options", "easy_mode", 1)
	cfg.set_value("options", "reduce_motion", true)
	cfg.set_value("options", "music_volume", 7.5)
	cfg.set_value("options", "sfx_volume", -2.0)
	cfg.save(TEST_PATH)
	Settings.load_settings()
	assert_false(Settings.easy_mode, "an int isn't a bool")
	assert_true(Settings.reduce_motion, "valid values still load")
	assert_eq(Settings.music_volume, 1.0)
	assert_eq(Settings.sfx_volume, 0.0)


func test_a_new_actions_taken_default_does_not_reset_saved_remaps() -> void:
	var cfg := ConfigFile.new()
	for action: StringName in Settings.REMAPPABLE:
		if action == &"switch_board":
			continue  # Saved before it existed.
		cfg.set_value("controls", action, Settings._keys_of(action))
		cfg.set_value("pad", action, Settings.pad_buttons_of(action))
	cfg.set_value("controls", "swap", [KEY_F])
	cfg.set_value("controls", "raise", [KEY_TAB])
	cfg.set_value("pad", "swap", [JOY_BUTTON_X])
	cfg.set_value("pad", "raise", [JOY_BUTTON_LEFT_SHOULDER])
	cfg.save(TEST_PATH)
	Settings.load_settings()
	assert_eq(Settings.key_names(&"swap"), "F", "the Swap remap survives")
	assert_eq(Settings.key_names(&"raise"), "Tab", "the Raise remap survives")
	assert_eq(Settings.pad_name(&"swap"), "X", "the pad Swap remap survives")
	assert_false(KEY_TAB in Settings._keys_of(&"switch_board"), "Tab stays with Raise")
	assert_false(
		JOY_BUTTON_LEFT_SHOULDER in Settings.pad_buttons_of(&"switch_board"), "LB stays with Raise"
	)


func test_load_falls_back_to_all_defaults_when_bindings_cannot_be_resolved() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", &"cursor_up", [KEY_I])
	cfg.set_value("controls", &"swap", [KEY_R, KEY_Z, KEY_ENTER])
	cfg.save(TEST_PATH)
	Settings.load_settings()
	assert_eq(Settings.key_names(&"restart"), "R", "Retry isn't left without a key")
	assert_eq(Settings.key_names(&"swap"), "Space / Z / Enter")
	assert_eq(Settings.key_names(&"cursor_up"), "Up / W")
	assert_push_warning("conflict")


func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	return ev


func test_reset_restores_bindings() -> void:
	Settings.rebind(&"swap", KEY_F)
	Settings.reset_to_defaults()
	assert_eq(Settings.key_names(&"swap"), "Space / Z / Enter")
