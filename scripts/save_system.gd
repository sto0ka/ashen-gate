class_name SaveSystem
extends RefCounted

const Controls = preload("res://scripts/controls.gd")

const CHECKPOINT_PATH := "user://ashen_gate_checkpoint.json"
const QUICKSAVE_PATH := "user://ashen_gate_save.json"
const PREVIOUS_PATH := "user://ashen_gate_checkpoint_previous.json"
const SETTINGS_PATH := "user://ashen_gate_settings.json"
const SCHEMA_VERSION := 2
# Stable numeric indices used by legacy saves and the automap.
const CHAPTER_IDS := [
	"ch1_court", "ch2_tower", "ch3_kiln", "bonaval", "ch4_hollow", "ch5_orchard",
	"ch6_register", "ch7_relay", "ch8_reach", "ch9_glass", "ch10_breach", "ch11_cathedral", "ch12_house", "ch13_iron", "ch14_flesh", "ch15_watch", "ch16_expedition", "ch17_briars", "ch18_isle",
]
const DIFFICULTIES := ["Story", "Cinder-Breaker", "Torment"]
const GUIDANCE := ["Compass", "Landmarks"]
const TEXT_SIZES := [100, 125, 150]
const TOGGLE_MODES := ["hold", "toggle"]
const WORD_KEYS := [KEY_5, KEY_V, KEY_T, KEY_B, KEY_Z]
const GRAPHICS_PRESETS := {
	"Low": {"volumetric_fog": false, "ssr": false, "ssao": false, "msaa": false, "ssil": false, "upscale": true},
	"Medium": {"volumetric_fog": true, "ssr": false, "ssao": true, "msaa": false, "ssil": false, "upscale": false},
	"High": {"volumetric_fog": true, "ssr": true, "ssao": true, "msaa": true, "ssil": true, "upscale": false},
}
const DEFAULT_SETTINGS := {
	"last_word": KEY_5,
	"mouse_sens": 1.0,
	"pad_sens": 1.0,
	"volume": 1.0,
	"music": 1.0,
	"fullscreen": false,
	"difficulty": "Cinder-Breaker",
	"guidance": "Compass",
	"graphics_preset": "High",
	# True while the game chose the picture and the player has not.
	"graphics_auto": false,
	"reduced_motion": false,
	"reduced_effects": false,
	"fov": 82.0,
	"text_size": 100,
	"run_mode": "hold",
	"tread_mode": "hold",
	"invert_mouse_y": false,
	"invert_stick_y": false,
	"camera_shake": 100.0,
}

const WEAPON_AND_KEY_FIELDS := ["has_arbalest", "has_thurible", "has_voltaic", "has_ashen_key"]
const STAT_DEFAULTS := {
	"hp": 100,
	"max_hp": 100,
	"mana": 75,
	"max_mana": 100,
	"green_mana": 45,
	"damage_mult": 1.0,
	"mana_regen_rate": 0.0,
	"flasks": 2,
	"mode": 0,
}

static func set_graphics_preset(settings: Dictionary, preset: String) -> void:
	settings.graphics_preset = preset
	settings.merge(GRAPHICS_PRESETS[preset], true)

## The next lighter picture, or the same one if there is none.
static func lighter_preset(preset: String) -> String:
	return {"High": "Medium", "Medium": "Low"}.get(preset, preset)

static func normalize_settings(settings: Dictionary) -> Dictionary:
	var result := DEFAULT_SETTINGS.duplicate()
	var preset: Variant = settings.get("graphics_preset")
	set_graphics_preset(result, preset if preset is String and GRAPHICS_PRESETS.has(preset) else "High")
	if preset is String and preset == "Custom":
		result.graphics_preset = "Custom"
	var sensitivity: Variant = settings.get("mouse_sens")
	if _is_number(sensitivity):
		result.mouse_sens = clampf(float(sensitivity), 0.4, 2.4)
	var stick_sensitivity: Variant = settings.get("pad_sens")
	if _is_number(stick_sensitivity):
		result.pad_sens = clampf(float(stick_sensitivity), 0.4, 2.4)
	for key: String in ["volume", "music"]:
		if _is_number(settings.get(key)):
			result[key] = clampf(float(settings[key]), 0.0, 1.0)
	var word_key: Variant = settings.get("last_word")
	var legacy_word: Variant = int(word_key) if _is_number(word_key) and int(word_key) in WORD_KEYS else null
	result["bindings"] = Controls.normalize_bindings(settings.get("bindings"), legacy_word)
	var word_binding: int = int(result.bindings.get("word", KEY_5))
	if word_binding > 0:
		result.last_word = word_binding
	elif legacy_word != null:
		result.last_word = int(legacy_word)
	var difficulty: Variant = settings.get("difficulty")
	if difficulty is String and difficulty in DIFFICULTIES:
		result.difficulty = difficulty
	var guidance: Variant = settings.get("guidance")
	if guidance is String and guidance in GUIDANCE:
		result.guidance = guidance
	# Keep individual switches from older settings files and hand edits.
	for key: String in GRAPHICS_PRESETS.High:
		if settings.get(key) is bool and settings[key] != result[key]:
			result[key] = settings[key]
			result.graphics_preset = "Custom"
	result.graphics_auto = settings.get("graphics_auto") is bool and settings.graphics_auto and result.graphics_preset != "Custom"
	for key: String in ["reduced_motion", "reduced_effects", "fullscreen"]:
		var enabled: Variant = settings.get(key)
		if enabled is bool:
			result[key] = enabled
	if _is_number(settings.get("fov")):
		result.fov = clampf(float(settings.fov), 70.0, 110.0)
	if _is_number(settings.get("camera_shake")):
		result.camera_shake = clampf(float(settings.camera_shake), 0.0, 100.0)
	if _is_number(settings.get("text_size")):
		result.text_size = _nearest_text_size(float(settings.text_size))
	for key: String in ["run_mode", "tread_mode"]:
		if settings.get(key) is String and settings[key] in TOGGLE_MODES:
			result[key] = settings[key]
	for key: String in ["invert_mouse_y", "invert_stick_y"]:
		if settings.get(key) is bool:
			result[key] = settings[key]
	return result

static func _nearest_text_size(value: float) -> int:
	var best: int = TEXT_SIZES[0]
	for size: int in TEXT_SIZES:
		if absf(float(size) - value) < absf(float(best) - value):
			best = size
	return best

## Text size as a multiplier: 100 % -> 1.0, 150 % -> 1.5.
static func text_scale(settings: Dictionary) -> float:
	var value: Variant = settings.get("text_size", 100)
	return clampf(float(value), 100.0, 150.0) / 100.0 if _is_number(value) else 1.0

static func save_settings(settings: Dictionary) -> void:
	_write_json(SETTINGS_PATH, normalize_settings(settings))

static func load_settings() -> Dictionary:
	var saved := _read_json(SETTINGS_PATH)
	# A downloaded build fills the screen until the player says otherwise.
	if OS.has_feature("template") and not saved.has("fullscreen"):
		saved["fullscreen"] = true
	if not FileAccess.file_exists(SETTINGS_PATH) and DisplayServer.get_name() != "headless":
		var discrete := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
		set_graphics_preset(saved, "High" if discrete else "Low")
		saved["graphics_auto"] = true
		save_settings(saved)
	return normalize_settings(saved)

static func difficulty_damage_multiplier(diff: String) -> float:
	match diff:
		"Story":
			return 0.65
		"Torment":
			return 1.45
		_:
			return 1.0

static func chapter_id_for_stage(stage: int) -> String:
	if stage >= 0 and stage < CHAPTER_IDS.size():
		return CHAPTER_IDS[stage]
	return ""

static func serialize_game(game: Object) -> Dictionary:
	if not is_instance_valid(game):
		return {}
	var player: Node3D = game.get("player") as Node3D
	if not is_instance_valid(player):
		return {}

	var chapter: Variant = game.get("chapter_id")
	if chapter == null or str(chapter).is_empty():
		var stage: Variant = game.get("stage")
		chapter = chapter_id_for_stage(int(stage)) if stage is int else ""
	var states: Dictionary = {}
	var game_states: Variant = game.get("level_states")
	if game_states is Dictionary:
		for key: Variant in game_states:
			var chapter_key := chapter_id_for_stage(key) if key is int else str(key)
			var state: Variant = game_states[key]
			if not chapter_key.is_empty() and state is Dictionary:
				states[chapter_key] = state.duplicate(true)

	var pos := player.position
	var loose: Variant = game.get("loose_things")
	if loose is Object and loose.has_method("safe_spot"):
		pos = loose.safe_spot(player)
		if states.has(str(chapter)):
			loose.note_blocks(game, states[str(chapter)])
	var data := {
		"schema_version": SCHEMA_VERSION,
		"chapter_id": str(chapter),
		"level_states": states,
		"pos": [pos.x, pos.y, pos.z],
		"yaw": player.rotation.y,
		"pitch": _number_or(game.get("pitch"), 0.0),
	}
	for key: String in WEAPON_AND_KEY_FIELDS:
		data[key] = game.get(key) == true
	for key: String in STAT_DEFAULTS:
		data[key] = _number_or(game.get(key), STAT_DEFAULTS[key])
	for key: String in ["story_flags", "journal_entries"]:
		var entries: Variant = game.get(key)
		data[key] = entries.duplicate(true) if entries is Array else []
	for key: String in ["seen_echoes", "triggered_volumes"]:
		var flags: Variant = game.get(key)
		data[key] = flags.duplicate(true) if flags is Dictionary else {}
	# Which playthrough this is, so that a new game never falls back on an old one.
	var run: Variant = game.get("run_id")
	data["run_id"] = run if run is String else ""
	return data

# Keep entry snapshots out of serialize_game so repeated visits never nest saves.
static func valid_entry(data: Dictionary) -> Dictionary:
	var entry: Variant = data.get("chapter_entry")
	if not entry is Dictionary or entry.has("chapter_entry") or not _is_valid_save(entry):
		return {}
	if entry.chapter_id != data.get("chapter_id") or entry.hp <= 0:
		return {}
	return entry


static func write_save(game: Object, is_checkpoint: bool = false) -> bool:
	var data := serialize_game(game)
	var entry: Variant = game.get("chapter_entry")
	if entry is Dictionary and entry.get("chapter_id") == data.get("chapter_id"):
		data["chapter_entry"] = entry
	if not _is_valid_save(data):
		return false
	return _write_json(CHECKPOINT_PATH if is_checkpoint else QUICKSAVE_PATH, data)

# Older builds moved the checkpoint aside immediately on New Game.
static func _checkpoint_path() -> String:
	return CHECKPOINT_PATH if FileAccess.file_exists(CHECKPOINT_PATH) else PREVIOUS_PATH

static func read_save(is_checkpoint: bool = false) -> Dictionary:
	var data := _read_json(_checkpoint_path() if is_checkpoint else QUICKSAVE_PATH)
	if not data.has("schema_version") and data.has("stage"):
		data = _upgrade_legacy_save(data)
	var states: Variant = data.get("level_states")
	if states is Dictionary:
		var flags: Variant = data.get("story_flags")
		data["level_states"] = normalize_level_states(states, flags if flags is Array else [])
	return data if _is_valid_save(data) else {}

# Merge every saved chapter over ChapterRegistry.default_state(), repair types,
# rebuild story_world and apply pre-story-world migrations. Unknown fields are
# preserved. Non-dictionary entries stay as-is so validation still rejects them.
static func normalize_level_states(raw_states: Dictionary, story_flags: Array = []) -> Dictionary:
	var result := {}
	for key: Variant in raw_states:
		var raw: Variant = raw_states[key]
		var chapter_id := _chapter_key(key)
		if chapter_id.is_empty() or not raw is Dictionary or not ChapterRegistry.CHAPTERS.has(chapter_id):
			result[chapter_id if not chapter_id.is_empty() else key] = raw.duplicate(true) if raw is Dictionary or raw is Array else raw
			continue
		var raw_state: Dictionary = raw
		var state := ChapterRegistry.default_state(chapter_id)
		for field: Variant in raw_state:
			if field == "story_world":
				continue
			var value: Variant = raw_state[field]
			state[field] = _coerce(value, state[field]) if state.has(field) else _copy(value)
		var raw_world: Dictionary = raw_state.story_world if raw_state.get("story_world") is Dictionary else {}
		var world: Dictionary = state.story_world
		for field: Variant in raw_world:
			if field == "completed_sequences":
				continue
			var value: Variant = raw_world[field]
			world[field] = _coerce(value, world[field]) if world.has(field) else _copy(value)
		world["completed_sequences"] = _clean_sequences(raw_world.get("completed_sequences"))
		_migrate_chapter_state(chapter_id, state, world, raw_world, story_flags)
		result[chapter_id] = state
	return result

static func _migrate_chapter_state(chapter_id: String, state: Dictionary, world: Dictionary, raw_world: Dictionary, story_flags: Array) -> void:
	match chapter_id:
		"ch1_court":
			if _is_true(state.get("gate_open")):
				state["siege_stage"] = maxi(3, int(_number_or(state.get("siege_stage"), 0)))
				state["torin_hollowed"] = true
			if _is_true(state.get("gatehouse_open")) and str(raw_world.get("seraphina_mark", "")).is_empty():
				world["seraphina_mark"] = "gatehouse_winch"
		"ch2_tower":
			if _is_true(state.get("boss_dead")):
				var dying: bool = world.get("midway") is Dictionary and world.midway.has("ch2_tower/belfry_shaft")
				state["bell_fallen"] = not dying
				world["belfry_shaft_open"] = not dying
			elif _is_true(world.get("belfry_shaft_open")):
				world["belfry_shaft_open"] = false
			if not raw_world.has("malcor_departed"):
				var wards: Variant = state.get("wards")
				var shattered := {}
				if wards is Array:
					for ward: Variant in wards:
						shattered[str(ward)] = true
				if story_flags.has("npc_malcor_choir") or shattered.size() >= 3:
					world["malcor_departed"] = true
		"ch3_kiln":
			if _is_true(state.get("great_gate_open")):
				state["gate_turns"] = 3
				state["act_complete"] = not _is_true(state.get("unsealing"))
			if _is_true(state.get("gauntlet_triggered")) and str(raw_world.get("seraphina_mark", "")).is_empty():
				world["seraphina_mark"] = "kiln_safe_gantry"

static func _chapter_key(key: Variant) -> String:
	if key is int:
		return chapter_id_for_stage(key)
	var text := str(key)
	if text.is_valid_int():
		return chapter_id_for_stage(text.to_int())
	return text

# Keep a saved value only when it matches the default's JSON type.
static func _coerce(value: Variant, fallback: Variant) -> Variant:
	if fallback is bool:
		return value if value is bool else fallback
	if fallback is int:
		if not _is_number(value):
			return fallback
		return int(value) if float(value) == floorf(float(value)) else float(value)
	if fallback is float:
		return float(value) if _is_number(value) else fallback
	if fallback is String or fallback is StringName:
		return str(value) if value is String or value is StringName else fallback
	if fallback is Array:
		return value.duplicate(true) if value is Array else fallback
	if fallback is Dictionary:
		return value.duplicate(true) if value is Dictionary else fallback
	return _copy(value)

static func _is_true(value: Variant) -> bool:
	return value is bool and value

static func _copy(value: Variant) -> Variant:
	if value is Array or value is Dictionary:
		return value.duplicate(true)
	return value

static func _clean_sequences(value: Variant) -> Dictionary:
	var sequences := {}
	if value is Dictionary:
		for id: Variant in value:
			if _is_true(value[id]) and not str(id).is_empty():
				sequences[str(id)] = true
	return sequences

# The save a returning player means by "continue": whichever was written last.
static func latest_is_checkpoint() -> bool:
	if read_save(true).is_empty():
		return false
	if read_save(false).is_empty():
		return true
	return FileAccess.get_modified_time(_checkpoint_path()) >= FileAccess.get_modified_time(QUICKSAVE_PATH)

static func latest_save() -> Dictionary:
	return read_save(latest_is_checkpoint())

static func has_checkpoint() -> bool:
	return not read_save(true).is_empty()

static func _upgrade_legacy_save(legacy: Dictionary) -> Dictionary:
	var stage: Variant = legacy.get("stage")
	if not _is_number(stage) or float(stage) != floorf(float(stage)):
		return {}
	if stage < 0 or stage >= CHAPTER_IDS.size():
		return {}
	var active_stage := int(stage)
	var states: Dictionary = {}
	for i in CHAPTER_IDS.size():
		var state: Variant = legacy.get("s%d" % i)
		if state is Dictionary:
			states[CHAPTER_IDS[i]] = state
	var data := {
		"schema_version": SCHEMA_VERSION,
		"chapter_id": CHAPTER_IDS[active_stage],
		"level_states": states,
		"has_arbalest": legacy.get("arbalest", false),
		"has_thurible": legacy.get("thurible", false),
		"has_voltaic": false,
		"has_ashen_key": legacy.get("ashen_key", false),
		"pos": legacy.get("pos"),
		"yaw": legacy.get("yaw", 0.0),
		"pitch": legacy.get("pitch", 0.0),
		"story_flags": legacy.get("story_flags", []),
		"journal_entries": legacy.get("journal_entries", []),
		"seen_echoes": {},
		"triggered_volumes": {},
	}
	for key: String in STAT_DEFAULTS:
		data[key] = legacy.get("green" if key == "green_mana" else key, STAT_DEFAULTS[key])
	return data

static func _is_valid_save(data: Dictionary) -> bool:
	var version: Variant = data.get("schema_version")
	if not _is_number(version) or float(version) != SCHEMA_VERSION:
		return false
	var chapter: Variant = data.get("chapter_id")
	var states: Variant = data.get("level_states")
	if not chapter is String or not ChapterRegistry.CHAPTERS.has(chapter) or not states is Dictionary or not states.has(chapter):
		return false
	for key: Variant in states:
		if not key is String or key.is_empty() or not states[key] is Dictionary:
			return false
	var pos: Variant = data.get("pos")
	if not pos is Array or pos.size() != 3:
		return false
	for component: Variant in pos:
		if not _is_number(component):
			return false
	for key: String in WEAPON_AND_KEY_FIELDS:
		if not data.get(key) is bool:
			return false
	for key: String in STAT_DEFAULTS:
		if not _is_number(data.get(key)):
			return false
	var story_flags: Variant = data.get("story_flags")
	var journal_entries: Variant = data.get("journal_entries")
	if not story_flags is Array or not journal_entries is Array:
		return false
	for flag: Variant in story_flags:
		if not flag is String:
			return false
	for entry: Variant in journal_entries:
		if not entry is Dictionary:
			return false
	return (
		_is_number(data.get("yaw"))
		and _is_number(data.get("pitch"))
		and data.get("seen_echoes") is Dictionary
		and data.get("triggered_volumes") is Dictionary
	)

static func _number_or(value: Variant, fallback: Variant) -> Variant:
	return value if _is_number(value) else fallback

static func _is_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))

static func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {}
	var data: Variant = parser.data
	return data if data is Dictionary else {}

static func _write_json(path: String, data: Dictionary) -> bool:
	var temp_path := path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(JSON.stringify(data))
	file.close()
	if stored and DirAccess.rename_absolute(temp_path, path) == OK:
		return true
	DirAccess.remove_absolute(temp_path)
	return false
