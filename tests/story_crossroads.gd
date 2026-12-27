extends SceneTree

## Cross-feature integration suite for Chapters VII, IX, X, and XV.
##
## Proves that the six new story modules work together across every pair of
## route choices and feature states, with real chapter assembly, real saves,
## voice/privacy audits, prompt isolation, capsule exit walkability, and
## old-save compatibility.
##
## Run via:
##   TEST_TIMEOUT=170s nice -n 10 ./run-tests.sh tests/story_crossroads.gd

const REQUIRE_ALL := true

const L = preload("res://scripts/level_builder.gd")
const Save = preload("res://scripts/save_system.gd")
const Chapters = preload("res://scripts/chapters/chapter_registry.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")

const Ch7 = preload("res://scripts/chapters/chapter_7_relay.gd")
const RelayLine = preload("res://scripts/chapters/relay_line.gd")
const RelayVoices = preload("res://scripts/chapters/relay_voices.gd")

const Ch9 = preload("res://scripts/chapters/chapter_9_glass.gd")
const GlassCheckpoint = preload("res://scripts/chapters/glass_checkpoint.gd")

const Ch10 = preload("res://scripts/chapters/chapter_10_breach.gd")
const BreachWicket = preload("res://scripts/chapters/breach_wicket.gd")
const Ch11 = preload("res://scripts/chapters/chapter_11_cathedral.gd")
const IsleWitness = preload("res://scripts/chapters/isle_witness.gd")

const Ch15 = preload("res://scripts/chapters/chapter_15_watch.gd")
const WatchAccount = preload("res://scripts/chapters/watch_account.gd")
const WatchSquare = preload("res://scripts/chapters/watch_square.gd")
const WatchWard = preload("res://scripts/chapters/watch_ward.gd")
const WatchArsenal = preload("res://scripts/chapters/watch_arsenal.gd")
const WatchWindows = preload("res://scripts/chapters/watch_windows.gd")
const WatchLift = preload("res://scripts/chapters/watch_lift.gd")
const ExpeditionRoad = preload("res://scripts/chapters/expedition_road.gd")

const MODULE_SPECS := {
	"glass_keyhole": "res://scripts/chapters/glass_keyhole.gd",
	"glass_count": "res://scripts/chapters/glass_count.gd",
	"watch_count": "res://scripts/chapters/watch_count.gd",
	"watch_statue": "res://scripts/chapters/watch_statue.gd",
	"relay_game": "res://scripts/chapters/relay_game.gd",
	"breach_hand": "res://scripts/chapters/breach_hand.gd",
}

const FACTORS := {
	"lock": ["barge", "mark", "none"],
	"heart_choice": ["caelen", "ilse"],
	"hesk": ["recorded", "private", "unknown"],
	"line_choice": ["all_nell", "left_runners", "left_sorters"],
	"core_choice": ["blind", "key"],
	"account_choice": ["file", "withhold", ""],
	"keyhole": ["done", "skipped"],
	"winter_count": ["done", "skipped"],
	"relay_game": ["done", "skipped"],
	"hand_choice": ["spared", "fell", ""],
}

## 14-row pairwise covering array: covers 100% of all 280 factor pairs across
## all 10 factors (including hand_choice spared/fell/"", row 0 all-skipped,
## rows 1-2 all-active on distinct lock/line/heart/hesk/core/account routes).
const COMBINATIONS := [
	{"lock": "none",  "heart_choice": "ilse",   "hesk": "unknown",  "line_choice": "left_runners", "core_choice": "key",   "account_choice": "",         "keyhole": "skipped", "winter_count": "skipped", "relay_game": "skipped", "hand_choice": ""},
	{"lock": "barge", "heart_choice": "caelen", "hesk": "private",  "line_choice": "all_nell",     "core_choice": "blind", "account_choice": "file",     "keyhole": "done",    "winter_count": "done",    "relay_game": "done",    "hand_choice": "spared"},
	{"lock": "mark",  "heart_choice": "ilse",   "hesk": "recorded", "line_choice": "left_sorters", "core_choice": "key",   "account_choice": "withhold", "keyhole": "done",    "winter_count": "done",    "relay_game": "done",    "hand_choice": "fell"},
	{"lock": "barge", "heart_choice": "caelen", "hesk": "private",  "line_choice": "left_sorters", "core_choice": "blind", "account_choice": "",         "keyhole": "skipped", "winter_count": "skipped", "relay_game": "skipped", "hand_choice": "fell"},
	{"lock": "mark",  "heart_choice": "caelen", "hesk": "recorded", "line_choice": "left_runners", "core_choice": "blind", "account_choice": "file",     "keyhole": "skipped", "winter_count": "skipped", "relay_game": "skipped", "hand_choice": "spared"},
	{"lock": "none",  "heart_choice": "caelen", "hesk": "unknown",  "line_choice": "all_nell",     "core_choice": "blind", "account_choice": "withhold", "keyhole": "skipped", "winter_count": "skipped", "relay_game": "done",    "hand_choice": ""},
	{"lock": "mark",  "heart_choice": "ilse",   "hesk": "unknown",  "line_choice": "all_nell",     "core_choice": "key",   "account_choice": "file",     "keyhole": "done",    "winter_count": "done",    "relay_game": "skipped", "hand_choice": ""},
	{"lock": "none",  "heart_choice": "ilse",   "hesk": "private",  "line_choice": "left_runners", "core_choice": "blind", "account_choice": "withhold", "keyhole": "done",    "winter_count": "done",    "relay_game": "done",    "hand_choice": "spared"},
	{"lock": "barge", "heart_choice": "caelen", "hesk": "unknown",  "line_choice": "left_sorters", "core_choice": "key",   "account_choice": "",         "keyhole": "done",    "winter_count": "done",    "relay_game": "done",    "hand_choice": "spared"},
	{"lock": "barge", "heart_choice": "ilse",   "hesk": "recorded", "line_choice": "all_nell",     "core_choice": "key",   "account_choice": "",         "keyhole": "skipped", "winter_count": "done",    "relay_game": "done",    "hand_choice": ""},
	{"lock": "none",  "heart_choice": "ilse",   "hesk": "recorded", "line_choice": "left_sorters", "core_choice": "key",   "account_choice": "file",     "keyhole": "done",    "winter_count": "skipped", "relay_game": "skipped", "hand_choice": "fell"},
	{"lock": "barge", "heart_choice": "caelen", "hesk": "unknown",  "line_choice": "left_runners", "core_choice": "blind", "account_choice": "withhold", "keyhole": "done",    "winter_count": "done",    "relay_game": "skipped", "hand_choice": "fell"},
	{"lock": "mark",  "heart_choice": "caelen", "hesk": "private",  "line_choice": "left_sorters", "core_choice": "key",   "account_choice": "withhold", "keyhole": "skipped", "winter_count": "skipped", "relay_game": "skipped", "hand_choice": ""},
	{"lock": "mark",  "heart_choice": "ilse",   "hesk": "private",  "line_choice": "all_nell",     "core_choice": "key",   "account_choice": "",         "keyhole": "done",    "winter_count": "done",    "relay_game": "done",    "hand_choice": "fell"},
]

const NEW_GROUPS := {
	"keyhole": ["glass_keyhole"],
	"glass_count": ["winter_clerk", "winter_door"],
	"relay_game": ["relay_game"],
	"watch_count": ["winter_cart"],
	"watch_statue": ["watch_statue"],
}

const OLD_SAVE_KEYS := {
	"ch7_relay": ["relay_game", "relay_seconds", "relay_heard", "relay_moved", "relay_bin", "relay_call"],
	"ch9_glass": ["keyhole", "winter_taken", "winter_sheet", "winter_heads", "winter_knocks"],
	"ch10_breach": ["hand_choice", "hand_here", "hand_x", "hand_y", "hand_z"],
	"ch15_watch": ["winter_seen", "winter_out", "winter_copies", "winter_time", "winter_ride", "roof_call", "roof_home"],
}

const DT := 0.05


class SpyNarrative extends "res://scripts/narrative.gd":
	var submitted: Array[Dictionary] = []

	func submit_line(line: Dictionary) -> bool:
		var ok := super.submit_line(line)
		if ok:
			var sid := str(line.get("speaker_id", "")).to_lower()
			var spk := str(line.get("speaker", ""))
			if spk.is_empty() and SPEAKER_PROFILES.has(sid):
				spk = str(SPEAKER_PROFILES[sid].get("label", ""))
			submitted.append({
				"speaker_id": sid,
				"speaker": spk,
				"line": str(line.get("line", "")),
				"group_id": str(line.get("group_id", "")),
				"id": str(line.get("id", "")),
			})
		return ok

	func submit_bark(speaker_id: String, speaker_label: String, line: String, world_origin: Variant = null, ttl: float = 1.5, cooldown_s: float = 4.0) -> bool:
		var ok := super.submit_bark(speaker_id, speaker_label, line, world_origin, ttl, cooldown_s)
		if ok:
			var sid := speaker_id.to_lower()
			var spk := speaker_label
			if spk.is_empty() and SPEAKER_PROFILES.has(sid):
				spk = str(SPEAKER_PROFILES[sid].get("label", ""))
			submitted.append({
				"speaker_id": sid,
				"speaker": spk,
				"line": line,
				"group_id": "bark",
				"id": "",
			})
		return ok


var game
var spy: SpyNarrative
var mods: Dictionary = {}
var failures: Array[String] = []
var checks := 0
var hesk_re: RegEx
var caelen_re: RegEx
var ilse_re: RegEx
var captured_prompts: Array[String] = []


func _initialize() -> void:
	create_timer(155.0).timeout.connect(func() -> void:
		printerr("FAIL: STORY CROSSROADS TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _step(seconds: float) -> void:
	var n := maxi(1, int(ceil(seconds / DT)))
	for _i in n:
		game.narrative.tick(DT)
		game._update_puzzles(DT)


func _place(pos: Vector3, yaw: float = 0.0, pitch_val: float = 0.0) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.08, pos.z)
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = yaw
	game.pitch = pitch_val
	game.head.rotation.x = pitch_val


func _can_walk(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.38
	s.height = 1.65
	q.shape = s
	q.transform = Transform3D(Basis(), from + Vector3.UP * 0.92)
	q.motion = to - from
	q.collision_mask = L.LAYER_WORLD
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= 0.99


func _walk_chain(points: Array, label: String) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		_check(_can_walk(a, b), "%s: capsule blocked from %s to %s" % [label, a, b])


func _plain(v: Variant) -> bool:
	if v is Object:
		return false
	if v is Array:
		for x: Variant in v:
			if not _plain(x):
				return false
	if v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			if not _plain(x):
				return false
	return true


func _values_equivalent(before: Variant, after: Variant) -> bool:
	if before is bool:
		return after is bool and before == after
	if before is String or before is StringName:
		return (after is String or after is StringName) and str(before) == str(after)
	if before is int:
		return (after is int or after is float) and is_equal_approx(float(before), float(after)) and float(after) == floorf(float(after))
	if before is float:
		return (after is int or after is float) and is_equal_approx(float(before), float(after))
	if before is Array:
		if not after is Array or (before as Array).size() != (after as Array).size():
			return false
		for i in (before as Array).size():
			if not _values_equivalent(before[i], after[i]):
				return false
		return true
	if before is Dictionary:
		if not after is Dictionary or (before as Dictionary).size() != (after as Dictionary).size():
			return false
		for k: Variant in before:
			if not (after as Dictionary).has(k):
				return false
			if not _values_equivalent(before[k], after[k]):
				return false
		return true
	return before == after


func _load_modules() -> void:
	for key: String in MODULE_SPECS:
		var path: String = MODULE_SPECS[key]
		if ResourceLoader.exists(path):
			var script := load(path)
			if script != null:
				mods[key] = script
			else:
				mods[key] = null
				_missing_module(key, path)
		else:
			mods[key] = null
			_missing_module(key, path)


func _missing_module(key: String, path: String) -> void:
	if REQUIRE_ALL:
		_check(false, "MISSING MODULE (REQUIRE_ALL=true): %s (%s)" % [key, path])
	else:
		print("SKIPPED: module missing — %s (%s)" % [key, path])


func _verify_pair_coverage() -> void:
	_check(COMBINATIONS.size() >= 10 and COMBINATIONS.size() <= 14,
		"combination count must be 10..14, got %d" % COMBINATIONS.size())
	var keys := FACTORS.keys()
	var required_pairs := {}
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			var k1: String = keys[i]
			var k2: String = keys[j]
			for v1: Variant in FACTORS[k1]:
				for v2: Variant in FACTORS[k2]:
					required_pairs["%s=%s|%s=%s" % [k1, str(v1), k2, str(v2)]] = true
	var covered := {}
	for idx in COMBINATIONS.size():
		var row: Dictionary = COMBINATIONS[idx]
		for k: String in keys:
			_check(row.has(k) and (FACTORS[k] as Array).has(row[k]),
				"row %d invalid value for %s: %s" % [idx, k, str(row.get(k, "<missing>"))])
		for i in keys.size():
			for j in range(i + 1, keys.size()):
				var k1: String = keys[i]
				var k2: String = keys[j]
				var sig := "%s=%s|%s=%s" % [k1, str(row[k1]), k2, str(row[k2])]
				covered[sig] = true
	var missing: Array[String] = []
	for sig: String in required_pairs:
		if not covered.has(sig):
			missing.append(sig)
	_check(missing.is_empty(),
		"pair coverage incomplete: %d/%d pairs covered; missing e.g. %s" % [
			covered.size(), required_pairs.size(), ", ".join(missing.slice(0, 6))
		])


func _install_spy() -> void:
	var old_n: Node = game.narrative
	spy = SpyNarrative.new()
	game.add_child(spy)
	var hud: Control = old_n._hud
	var font: FontFile = old_n.chapter_num_lbl.get_theme_font("font") as FontFile
	spy.setup(hud, font)
	game.narrative = spy
	if game.story_director != null:
		var cb := Callable(game.story_director, "_on_speaker_cue")
		if not spy.is_connected("speaker_cue", cb):
			spy.connect("speaker_cue", cb)
	old_n.queue_free()


func _record_prompt(prompt: String) -> String:
	if not prompt.is_empty():
		captured_prompts.append(prompt)
	return prompt


func _audit_voices_and_privacy(tag: String, c: Dictionary, journal_start: int) -> void:
	var heart: String = c.heart_choice
	var priv: bool = c.hesk == "private"
	for entry: Dictionary in spy.submitted:
		var spk := str(entry.speaker)
		var sid := str(entry.speaker_id)
		var line := str(entry.line)
		if heart == "caelen":
			var caelen_spoke := sid == "caelen" or caelen_re.search(spk) != null
			_check(not caelen_spoke, "%s: mute Caelen spoke! speaker='%s' id='%s' line='%s'" % [tag, spk, sid, line])
		elif heart == "ilse":
			var ilse_spoke := sid == "ilse" or ilse_re.search(spk) != null
			_check(not ilse_spoke, "%s: absent Ilse spoke! speaker='%s' id='%s' line='%s'" % [tag, spk, sid, line])
		if priv:
			var m_spk := hesk_re.search(spk)
			var m_line := hesk_re.search(line)
			_check(m_spk == null and m_line == null,
				"%s: private Hesk leaked in line! speaker='%s' line='%s'" % [tag, spk, line])
	if priv:
		for p_text: String in captured_prompts:
			_check(hesk_re.search(p_text) == null, "%s: private Hesk leaked in prompt '%s'" % [tag, p_text])
		for idx in range(journal_start, game.journal_entries.size()):
			var j: Dictionary = game.journal_entries[idx]
			var jt := str(j.get("title", ""))
			var jb := str(j.get("body", ""))
			_check(hesk_re.search(jt) == null and hesk_re.search(jb) == null,
				"%s: private Hesk leaked in journal '%s': '%s'" % [tag, jt, jb])
		if is_instance_valid(game.level_root):
			for lbl: Node in game.level_root.find_children("*", "Label3D", true, false):
				var txt := str((lbl as Label3D).text)
				_check(hesk_re.search(txt) == null,
					"%s: private Hesk leaked in Label3D (%s): '%s'" % [tag, lbl.name, txt])


func _has_group_line(groups: Array) -> bool:
	for entry: Dictionary in spy.submitted:
		if groups.has(str(entry.group_id)):
			return true
	return false


func _save_and_reload(tag: String, ch: String) -> Dictionary:
	var before: Dictionary = game._state().duplicate(true)
	_check(_plain(before), "%s %s: state must be flat JSON-plain before save" % [tag, ch])
	_check(Save.write_save(game, false), "%s %s: Save.write_save failed" % [tag, ch])
	var lines_before := spy.submitted.size()
	game._load_game(false)
	await _frames(2)
	_check(game.chapter_id == ch, "%s %s: reload landed in '%s'" % [tag, ch, game.chapter_id])
	var after: Dictionary = game._state()
	for k: Variant in before:
		_check(after.has(k), "%s %s: key '%s' missing after reload" % [tag, ch, str(k)])
		if after.has(k):
			_check(_values_equivalent(before[k], after[k]),
				"%s %s: key '%s' changed across reload: before=%s (%d) after=%s (%d)" % [
					tag, ch, str(k), str(before[k]), typeof(before[k]), str(after[k]), typeof(after[k])
				])
	# No new module should emit lines solely from reloading.
	for idx in range(lines_before, spy.submitted.size()):
		var g_id := str(spy.submitted[idx].group_id)
		for list: Array in NEW_GROUPS.values():
			_check(not list.has(g_id), "%s %s: reload replayed module group '%s'" % [tag, ch, g_id])
	return after


func _setup_combination(c: Dictionary) -> void:
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.seen_echoes.clear()
	game.triggered_volumes.clear()
	game.settings["reduced_motion"] = false
	game.settings["reduced_effects"] = false
	game.hp = game.max_hp
	game.unpick_held = false
	game.hurt_cooldown = 0.0
	game.swing_time = 0.0
	game.level_states["ch4_hollow"]["customs_way"] = "filed"
	game.level_states["ch4_hollow"]["lk_choice"] = "" if c.lock == "none" else c.lock
	game.level_states["ch5_orchard"]["heart_choice"] = c.heart_choice
	game.level_states["ch6_register"]["column_choice"] = "sign"
	game.level_states["ch12_house"]["house_choice"] = "keep"
	game.level_states["ch14_flesh"]["core_choice"] = c.core_choice
	game.level_states["ch14_flesh"]["core_done"] = true
	if c.hesk == "recorded":
		game.story_flags.append(Hesk.PUBLIC)
	elif c.hesk == "private":
		game.story_flags.append(Hesk.PRIVATE)
	if c.account_choice != "":
		game.story_flags.append("kiln_confession")


# =============================================================================
# Chapter VII: relay_game
# =============================================================================

func _test_ch7(tag: String, c: Dictionary) -> void:
	var st := Chapters.default_state("ch7_relay")
	var lost: String = c.line_choice.trim_prefix("left_") if str(c.line_choice).begins_with("left_") else ""
	var lifted: Array = []
	for crew: String in ["sorters", "runners", "clerks"]:
		if crew != lost:
			lifted.append(crew)
	st.merge({
		"shift_done": true, "exchange_done": true, "line_entered": true, "line_intro": 4,
		"line_revealed": true, "line_done": true, "relay_home": true,
		"line_choice": c.line_choice, "line_lost": lost, "line_lifted": lifted,
		"nell_saved": c.line_choice == "all_nell",
	}, true)
	if mods.relay_game != null:
		st.merge(mods.relay_game.default_state(), true)
		st["relay_game"] = "ready" if c.relay_game == "done" else ""
	game.level_states["ch7_relay"] = st

	spy.submitted.clear()
	captured_prompts.clear()
	var j_start: int = game.journal_entries.size()
	game._load_chapter("ch7_relay", true, false)
	await _frames(2)
	_step(0.25)
	st = game._state()

	if mods.relay_game != null:
		var RG = mods.relay_game
		if c.relay_game == "skipped":
			_check(not game.level_root.has_meta(RG.META), "%s ch7: skipped relay_game should not mount" % tag)
			_check(not _has_group_line(NEW_GROUPS.relay_game), "%s ch7: skipped relay_game emitted lines" % tag)
		elif c.line_choice == "left_runners":
			_check(str(st.get("relay_game", "")) == "chalk", "%s ch7: left_runners must set relay_game='chalk', got '%s'" % [tag, str(st.get("relay_game", ""))])
			_place(RG.CIRCLE)
			_check(_record_prompt(RG.interact(game, false)) == "", "%s ch7: empty chalk circle must offer no prompt" % tag)
			_check(not _has_group_line(NEW_GROUPS.relay_game), "%s ch7: left_runners must emit no relay_game lines" % tag)
		else:
			var rt: Dictionary = game.level_root.get_meta(RG.META)
			_check(rt.children.size() == 3, "%s ch7: all three runners should be at muster" % tag)
			_place(RG.CIRCLE)
			var p_start := _record_prompt(Ch7.interact(game, false))
			_check("HIDE-AND-SEEK" in p_start, "%s ch7: expected HIDE-AND-SEEK prompt, got '%s'" % [tag, p_start])
			game._use()
			_check(str(st.relay_game) == "hide", "%s ch7: game entered hide phase" % tag)
			_step(7.2)
			_check(str(st.relay_game) == "statue", "%s ch7: game entered statue phase" % tag)
			_step(2.2)
			_check(str(st.relay_game) == "turn", "%s ch7: game entered turn phase" % tag)
			_step(4.7)
			_check(str(st.relay_game) == "seek", "%s ch7: game entered seek phase" % tag)
			var jory_pos: Vector3 = rt.children[1].node.position
			_place(jory_pos + Vector3(-0.4, 0.0, 1.0))
			var p_found := _record_prompt(Ch7.interact(game, false))
			_check("FOUND" in p_found, "%s ch7: expected FOUND prompt by Jory, got '%s'" % [tag, p_found])
			game._use()
			_check(str(st.relay_game) == "played" and Remembrance.fact(game, "relay_game") == "played",
				"%s ch7: completing game records relay_game='played'" % tag)
			_step(1.0)

		# Prompt isolation against main-route prompts in Chapter VII.
		for spec: Array in [
			[RelayLine.GATE_PANEL, "OUTFALL"],
			[RelayVoices.DISPATCH, "DISPATCH"],
			[Ch7.SURFACE, "GREY REACH"],
			[Ch7.RETURN, "REGISTER"],
		]:
			_place(spec[0])
			preload("res://tests/smoke.gd").hear_out(game)
			var main_p := _record_prompt(Ch7.interact(game, false))
			_check(str(spec[1]) in main_p, "%s ch7: main prompt '%s' shadowed at %s (got '%s')" % [tag, spec[1], spec[0], main_p])
			_check(RG.interact(game, false) == "", "%s ch7: relay_game prompt leaked at main spot %s" % [tag, spec[0]])

	# Main routes to Outfall exit and surface exit remain open.
	_walk_chain([Vector3(50.0, 0.0, -5.0), Vector3(50.0, 0.0, -0.25), Vector3(50.0, 0.0, 10.0)], "%s ch7 outfall" % tag)
	_walk_chain([Vector3(0.0, 0.0, 80.0), Vector3(3.4, 0.0, 80.0)], "%s ch7 surface" % tag)
	_walk_chain([Vector3(0.0, 0.0, 80.0), Vector3(0.0, 0.0, 81.5)], "%s ch7 return" % tag)

	await _save_and_reload(tag, "ch7_relay")
	_audit_voices_and_privacy("%s ch7" % tag, c, j_start)


# =============================================================================
# Chapter IX: glass_keyhole + glass_count
# =============================================================================

func _test_ch9(tag: String, c: Dictionary) -> void:
	var st := Chapters.default_state("ch9_glass")
	st.merge({
		"clinic_done": true, "clinic_choice": "lend",
		"rail_done": true, "crown_done": true, "crown_choice": "remember",
		"clinic_filed": true, "rail_filed": true, "crown_filed": true,
	}, true)
	game.level_states["ch9_glass"] = st

	spy.submitted.clear()
	captured_prompts.clear()
	var j_start: int = game.journal_entries.size()
	game._load_chapter("ch9_glass", true, false)
	await _frames(2)
	_step(0.2)
	st = game._state()

	var GK = mods.glass_keyhole
	var GC = mods.glass_count

	# --- glass_keyhole ---
	if GK != null:
		var kh_centre := Vector3(8.0, 4.0, 9.0)
		var kh_left := Vector3(7.0, 4.0, 9.0)
		if c.keyhole == "done":
			_place(kh_centre)
			var kp := _record_prompt(Ch9.interact(game, false))
			if GC != null:
				_check(GC.interact(game, false) == "", "%s ch9: glass_count competed at keyhole spot" % tag)
			if c.lock == "none":
				_check("LOCKED" in kp, "%s ch9: none lock must show LOCKED, got '%s'" % [tag, kp])
				game._use()
				_check(str(st.keyhole) == "", "%s ch9: none lock must keep keyhole empty" % tag)
			elif c.lock == "barge":
				_check("WARM" in kp, "%s ch9: barge lock must show WARM, got '%s'" % [tag, kp])
				game._use()
				_check(str(st.keyhole) == "offered", "%s ch9: barge keyhole offered" % tag)
				_place(kh_left)
				var kp2 := _record_prompt(Ch9.interact(game, false))
				_check("PORTRAIT" in kp2, "%s ch9: barge left offers portrait, got '%s'" % [tag, kp2])
				game._use()
				_check(str(st.keyhole) == "open", "%s ch9: barge keyhole opened" % tag)
				await _frames(1)
				# Even with the portrait screen up, both side alleys to the north gate stay open.
				_walk_chain([Vector3(-24.0, 0.0, -47.0), Vector3(-30.0, 0.0, -49.0), Vector3(-30.0, 0.0, -53.0), Vector3(-24.0, 0.0, -54.0)], "%s ch9 bypass west" % tag)
				_walk_chain([Vector3(-24.0, 0.0, -47.0), Vector3(-18.0, 0.0, -49.0), Vector3(-18.0, 0.0, -53.0), Vector3(-24.0, 0.0, -54.0)], "%s ch9 bypass east" % tag)
				# Cross past screen to collect portrait and restore direct lane.
				_place(Vector3(-24.0, 0.0, -53.0))
				_step(0.1)
				_check(str(st.keyhole) == "posted", "%s ch9: passing gate lens commits posted" % tag)
			elif c.lock == "mark":
				_check("LOOSE BOLT" in kp, "%s ch9: mark lock must show LOOSE BOLT, got '%s'" % [tag, kp])
				game._use()
				_check(str(st.keyhole) == "loose", "%s ch9: mark keyhole loose" % tag)
				_place(kh_left)
				var kp2 := _record_prompt(Ch9.interact(game, false))
				_check("SHORT SPAN" in kp2, "%s ch9: mark left offers short span, got '%s'" % [tag, kp2])
				game._use()
				_check(str(st.keyhole) == "short", "%s ch9: mark keyhole short span" % tag)
		else:
			_check(str(st.keyhole) == "", "%s ch9: skipped keyhole stays empty" % tag)
			_check(not _has_group_line(NEW_GROUPS.keyhole), "%s ch9: skipped keyhole emitted lines" % tag)

	# --- glass_count ---
	if GC != null:
		if c.winter_count == "done":
			# Arrival / keyhole lines are already recorded in spy.submitted; clear the lane so Halloway can speak.
			game.narrative.clear_chapter()
			game.narrative.chapter_timer = 0.0
			_place(GC.DESK + Vector3(0.0, 0.0, 1.0))
			var dp := _record_prompt(Ch9.interact(game, false))
			_check("STOVE SHEET" in dp, "%s ch9: expected stove sheet prompt, got '%s'" % [tag, dp])
			if GK != null:
				_check(GK.interact(game, false) == "", "%s ch9: glass_keyhole competed at stove desk" % tag)
			game._use()
			_place(GC.DESK + Vector3(-0.5, 0.0, 1.0))
			_record_prompt(Ch9.interact(game, false))
			game._use()
			_place(GC.DESK + Vector3(0.5, 0.0, 1.0))
			_record_prompt(Ch9.interact(game, false))
			game._use()
			_check(bool(st.winter_taken), "%s ch9: stove sheet taken" % tag)
			# Knock and write all 6 doors (door 1 short by 1 to exercise cupboard branch in XV).
			for i in 6:
				var x_off := 0.0 if i == 1 else -0.5
				_place(GC.door(i) + Vector3(x_off, 0.0, 1.0))
				var knock_p := _record_prompt(Ch9.interact(game, false))
				_check("KNOCK" in knock_p, "%s ch9: expected KNOCK at door %d, got '%s'" % [tag, i, knock_p])
				if GK != null:
					_check(GK.interact(game, false) == "", "%s ch9: glass_keyhole competed at door %d" % [tag, i])
				game._use()
				var write_p := _record_prompt(Ch9.interact(game, false))
				_check("HOLD E" in write_p, "%s ch9: expected HOLD E at door %d, got '%s'" % [tag, i, write_p])
				game.unpick_held = true
				game._use()
				_step(GC.HOLD + 0.1)
				game.unpick_held = false
			_check(str(st.winter_sheet) == "marked" and not str(GC.heads(st)).contains("-"),
				"%s ch9: winter count completed, sheet='%s' heads='%s'" % [tag, str(st.winter_sheet), str(GC.heads(st))])
		else:
			_check(str(st.winter_sheet) == "" and str(GC.heads(st)) == GC.EMPTY, "%s ch9: skipped winter count clean" % tag)
			_check(not _has_group_line(NEW_GROUPS.glass_count), "%s ch9: skipped glass_count emitted lines" % tag)

	# Prompt isolation against main-route & kiosk prompts in Chapter IX.
	for spec: Array in [
		[Ch9.EXIT, "NIGHT LIFT"],
		[Vector3(-24.0, 0.0, -54.5), "CITY WALL"],
		[Ch9.CACHE, "TOLL BOX"],
		[GlassCheckpoint.STAND_STAFFED, ""],
		[GlassCheckpoint.STAND_READER, ""],
	]:
		_place(spec[0])
		preload("res://tests/smoke.gd").hear_out(game)
		var mp := _record_prompt(Ch9.interact(game, false))
		if not str(spec[1]).is_empty():
			_check(str(spec[1]) in mp, "%s ch9: main prompt '%s' shadowed at %s (got '%s')" % [tag, spec[1], spec[0], mp])
		if GK != null:
			_check(GK.interact(game, false) == "", "%s ch9: glass_keyhole leaked at %s" % [tag, spec[0]])
		if GC != null:
			_check(GC.interact(game, false) == "", "%s ch9: glass_count leaked at %s" % [tag, spec[0]])

	# Main routes to exits remain open.
	_walk_chain([Vector3(0.0, 0.0, 42.0), Vector3(0.0, 0.0, 45.2)], "%s ch9 south exit" % tag)
	_walk_chain([Vector3(-24.0, 0.0, -46.0), Vector3(-24.0, 0.0, -54.5)], "%s ch9 north exit" % tag)

	await _save_and_reload(tag, "ch9_glass")
	_audit_voices_and_privacy("%s ch9" % tag, c, j_start)


# =============================================================================
# Chapter X: breach_hand (plus breach_wicket mother interaction)
# =============================================================================

func _test_ch10(tag: String, c: Dictionary) -> void:
	var st := Chapters.default_state("ch10_breach")
	# Admit the wicket arrivals so Mara is present to test the cross-feature
	# hand_choice x heart_choice x Hesk interaction cleanly on every row!
	st["gate_flooded"] = true
	st["portcullis_settled"] = true
	st["wicket_choice"] = "admit" if c.hand_choice != "" else ""
	game.level_states["ch10_breach"] = st

	spy.submitted.clear()
	captured_prompts.clear()
	var j_start: int = game.journal_entries.size()
	game._load_chapter("ch10_breach", true, false)
	await _frames(2)
	st = game._state()

	# Stock Chapter X has 6 crowd + 3 breakers + 1 boss = 10 enemies.
	# breach_hand replaces breach_crowd_2, never spawning an extra enemy.
	_check(game.enemies.size() == 10, "%s ch10: expected 10 stock enemies, got %d" % [tag, game.enemies.size()])

	if mods.breach_hand != null:
		var BH = mods.breach_hand
		_check(game.level_root.has_meta(BH.META), "%s ch10: breach_hand mounted" % tag)
		var man: CharacterBody3D = game.level_root.get_meta(BH.META).man
		if c.hand_choice == "spared":
			_place(man.global_position + Vector3(0.0, 0.0, 3.0), 0.0, -0.95)
			game.swing_time = 0.0
			_step(IsleWitness.LOWER_TIME + 0.25)
			_check(str(st.hand_choice) == "spared" and bool(st.hand_here),
				"%s ch10: lowering blade spares breach_hand (got '%s')" % [tag, str(st.hand_choice)])
			_check(not st.dead.has(BH.ID), "%s ch10: spared man must not be in dead" % tag)
			_check(Remembrance.fact(game, "hand") == "spared", "%s ch10: Remembrance hand fact == spared" % tag)
		elif c.hand_choice == "fell":
			game._damage_enemy(man, Ch10.KILL_DAMAGE)
			_check(str(st.hand_choice) == "fell" and st.dead.has(BH.ID),
				"%s ch10: killing breach_hand sets hand_choice='fell' (got '%s')" % [tag, str(st.hand_choice)])
			_check(Remembrance.fact(game, "hand") == "fell", "%s ch10: Remembrance hand fact == fell" % tag)
		else:
			_step(0.2)
			_check(str(st.hand_choice) == "", "%s ch10: skipped breach_hand stays ''" % tag)
			_check(Remembrance.fact(game, "hand") == "", "%s ch10: skipped hand fact stays ''" % tag)

	# Talk to the woman with the lantern when admitted so breach_hand x heart_choice x Hesk runs.
	if st.wicket_choice == "admit":
		_place(Vector3(6.30, 0.0, 14.95))
		var mp := _record_prompt(Ch10.interact(game, false))
		_check("WOMAN WITH THE LANTERN" in mp, "%s ch10: mother prompt intact, got '%s'" % [tag, mp])
		game._use()
		_step(0.1)

	# Main-route prompts remain intact.
	for spec: Array in [
		[Ch10.RETURN_EXIT, "LIFT BACK"],
		[Ch10.FOUNDRY_LEVER, "FOUNDRY"],
		[Ch10.CAPSTONE_LEVER, "CAPSTONE"],
		[Ch11.BOARD, "DIVING BELL"],
	]:
		_place(spec[0])
		var p_txt := _record_prompt(Ch10.interact(game, false))
		_check(str(spec[1]) in p_txt, "%s ch10: main prompt '%s' shadowed at %s (got '%s')" % [tag, spec[1], spec[0], p_txt])

	# Main route spine from arrival through Sable Gate, Foundry (passing foundry_lever at x=0,z=-2), and Rampart to Diving Bell is open.
	_walk_chain([
		Vector3(0.0, 0.0, 51.0), Vector3(0.0, 0.0, 46.0), Vector3(0.0, 0.0, 24.0),
		Vector3(0.0, 0.0, 12.0), Vector3(2.2, 0.0, -2.0), Vector3(0.0, 0.0, -14.0),
		Vector3(0.0, 0.0, -34.0), Vector3(0.0, 0.0, -50.0),
	], "%s ch10 main spine" % tag)

	await _save_and_reload(tag, "ch10_breach")
	_audit_voices_and_privacy("%s ch10" % tag, c, j_start)


# =============================================================================
# Chapter XV: watch_count + watch_statue
# =============================================================================

func _test_ch15(tag: String, c: Dictionary) -> void:
	var st := Chapters.default_state("ch15_watch")
	st.merge({
		"crossed": true,
		"watch_phase": 0.20,
		"account_choice": c.account_choice,
	}, true)
	game.level_states["ch15_watch"] = st

	spy.submitted.clear()
	captured_prompts.clear()
	var j_start: int = game.journal_entries.size()
	game._load_chapter("ch15_watch", true, false)
	await _frames(2)
	_step(0.2)
	st = game._state()

	var WC = mods.watch_count
	var WS = mods.watch_statue
	var wc_expected: bool = WC != null and c.winter_count == "done"
	var ws_expected: bool = WS != null and c.relay_game == "done" and c.line_choice != "left_runners"

	# Speak to Maren Holme if present so Ch XV voice/Hesk lines always run.
	var acc_rt: Dictionary = WatchAccount.runtime(game)
	if not acc_rt.is_empty() and (acc_rt.witness_root as Node3D).visible:
		_place(WatchAccount.WITNESS_USE)
		_record_prompt(Ch15.interact(game, false))
		game._use()
		_step(0.1)

	# --- watch_count ---
	if WC != null:
		var lane_patrols := get_nodes_in_group(&"lane_patrol")
		if not wc_expected:
			_check(not game.level_root.has_meta(WC.META), "%s ch15: skipped winter_count must not mount watch_count" % tag)
			_check(lane_patrols.is_empty(), "%s ch15: skipped winter_count must have 0 lane_patrol, got %d" % [tag, lane_patrols.size()])
			_check(not _has_group_line(NEW_GROUPS.watch_count), "%s ch15: skipped watch_count emitted lines" % tag)
		else:
			_check(game.level_root.has_meta(WC.META), "%s ch15: watch_count mounted" % tag)
			_check(lane_patrols.size() == 2, "%s ch15: active watch_count should have 2 lane_patrol, got %d" % [tag, lane_patrols.size()])
			# Clear arrival dialogue so watch_count._enter can fire cleanly when player sees the guard.
			game.narrative.clear_chapter()
			game.narrative.chapter_timer = 0.0
			_place(Vector3(-8.1, 0.0, 36.2), 0.0, 0.0)
			await _frames(1)
			_step(0.15)
			_check(bool(st.winter_seen), "%s ch15: seeing cart guard sets winter_seen" % tag)
			_check(_has_group_line(NEW_GROUPS.watch_count), "%s ch15: watch_count emitted cart guard line" % tag)
			# Stand at door 0 wipe side (door(0).x - p.x < -0.24 => p.x > door(0).x + 0.24).
			_place(WC.door(0) + Vector3(0.42, 0.0, -1.0), PI, 0.0)
			var wp := _record_prompt(Ch15.interact(game, false))
			_check("WIPE THE CHALK" in wp, "%s ch15: expected WIPE THE CHALK at door 0, got '%s'" % [tag, wp])
			_check(WatchAccount.interact(game, false) == "", "%s ch15: watch_account competed at stove billet" % tag)
			_check(WatchLift.interact(game, false, true) == "", "%s ch15: watch_lift competed at stove billet" % tag)
			game._use()
			_check(str(st.winter_out)[0] == "w", "%s ch15: wiping door 0 sets winter_out[0]='w'" % tag)

	# --- watch_statue ---
	if WS != null:
		if not ws_expected:
			_check(not game.level_root.has_meta(WS.META), "%s ch15: watch_statue must stay unmounted (relay_game=%s, line=%s)" % [tag, c.relay_game, c.line_choice])
			_place(Vector3(-33.0, 0.0, 0.0))
			_step(0.2)
			_check(not _has_group_line(NEW_GROUPS.watch_statue), "%s ch15: inactive watch_statue emitted lines" % tag)
		else:
			_check(game.level_root.has_meta(WS.META), "%s ch15: watch_statue mounted" % tag)
			st.watch_phase = 0.24
			_place(Vector3(-33.0, 0.0, 0.0))
			_step(0.2)
			var call_now := str(st.get("roof_call", ""))
			_check(not call_now.is_empty(), "%s ch15: active watch_statue must call a warning in ward lane" % tag)
			_check(_has_group_line(NEW_GROUPS.watch_statue), "%s ch15: active watch_statue emitted roof line" % tag)
			if c.account_choice != "file":
				var ws_rt: Dictionary = game.level_root.get_meta(WS.META)
				_check(call_now == "statue" and bool(ws_rt.covered),
					"%s ch15: holding still under sweep gives statue cover (call='%s', covered=%s)" % [tag, call_now, str(ws_rt.covered)])

	# Main-route prompts remain unshadowed by watch_count / watch_statue.
	for spec: Array in [
		[WatchLift.UPPER, "FIRST ENGINE"],
		[ExpeditionRoad.CITY, "NORTH ROAD"],
		[WatchAccount.DESK_POS + Vector3(0.0, 0.0, 1.2), ""],
		[WatchWindows.BOX + Vector3(0.0, 0.0, 1.0), "BOOKBINDER"],
		[WatchWard.CELLAR_USE, "WITNESS LIST"],
		[WatchWard.GLOBE_USE, "GLOBE"],
		[WatchArsenal.BOILER_USE, ""],
	]:
		_place(spec[0])
		var mp := _record_prompt(Ch15.interact(game, false))
		if not str(spec[1]).is_empty():
			_check(str(spec[1]) in mp.to_upper(), "%s ch15: main prompt '%s' shadowed at %s (got '%s')" % [tag, spec[1], spec[0], mp])
		if WC != null:
			_check(WC.interact(game, false) == "", "%s ch15: watch_count leaked at main spot %s" % [tag, spec[0]])

	# Main routes to exits and districts remain open (passing square column at x=3.9,z=-13 and ward lamp posts on z=0).
	_walk_chain([
		Vector3(0.0, 0.0, 35.0), Vector3(0.0, 0.0, 18.0), Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.0, -10.0), Vector3(7.2, 0.0, -10.0), Vector3(7.2, 0.0, -14.0),
	], "%s ch15 main road" % tag)
	_walk_chain([Vector3(0.0, 0.0, 0.0), Vector3(-14.0, 0.0, -2.85), Vector3(-50.0, 0.0, -2.85), Vector3(-51.0, 0.0, 0.0)], "%s ch15 west ward" % tag)
	_walk_chain([Vector3(0.0, 0.0, 0.0), Vector3(14.0, 0.0, 0.0)], "%s ch15 east arsenal" % tag)

	await _save_and_reload(tag, "ch15_watch")
	_audit_voices_and_privacy("%s ch15" % tag, c, j_start)


# =============================================================================
# Old-save test: erase all new keys from real saved JSON on disk and reload
# =============================================================================

func _test_old_saves() -> void:
	_setup_combination(COMBINATIONS[0])
	# Pre-set arrival flags so only new-module lines would appear if anything leaked.
	for fl: String in ["relay_arrival", "parish_arrival", "breach_arrival"]:
		game.story_flags.append(fl)
	game.level_states["ch7_relay"].merge({"shift_done": true, "exchange_done": true, "line_done": true, "line_choice": "all_nell", "line_lifted": ["sorters", "runners", "clerks"], "relay_home": true}, true)
	game.level_states["ch9_glass"].merge({"clinic_done": true, "rail_done": true, "crown_done": true, "crown_choice": "remember"}, true)
	game.level_states["ch15_watch"].merge({"crossed": true, "verdict_arrived": true}, true)

	for ch: String in ["ch7_relay", "ch9_glass", "ch10_breach", "ch15_watch"]:
		game._load_chapter(ch, true, false)
		await _frames(2)
		var data := Save.serialize_game(game)
		for cid: String in OLD_SAVE_KEYS:
			if data.level_states.has(cid):
				for key: String in OLD_SAVE_KEYS[cid]:
					(data.level_states[cid] as Dictionary).erase(key)
		_check(Save._write_json(Save.QUICKSAVE_PATH, data), "old_save %s: wrote stripped JSON" % ch)

		spy.submitted.clear()
		game._load_game(false)
		await _frames(2)
		_step(0.3)

		_check(game.chapter_id == ch, "old_save %s: loaded cleanly" % ch)
		for list: Array in NEW_GROUPS.values():
			_check(not _has_group_line(list), "old_save %s: unexpected new-module lines in %s" % [ch, str(list)])
		if ch == "ch7_relay" and mods.relay_game != null:
			_check(not game.level_root.has_meta(mods.relay_game.META), "old_save ch7: sealed hall without key must not mount relay_game")
		if ch == "ch10_breach":
			_check(game.enemies.size() == 10, "old_save ch10: stock enemy count 10, got %d" % game.enemies.size())
		if ch == "ch15_watch":
			_check(get_nodes_in_group(&"lane_patrol").is_empty(), "old_save ch15: no lane_patrol enemies on old save")
			if mods.watch_count != null:
				_check(not game.level_root.has_meta(mods.watch_count.META), "old_save ch15: watch_count unmounted on old save")
			if mods.watch_statue != null:
				_check(not game.level_root.has_meta(mods.watch_statue.META), "old_save ch15: watch_statue unmounted on old save")


func _suite_spec() -> Dictionary:
	return {"name": "STORY CROSSROADS A", "start": 0, "end": 7, "verify_pairs": true, "old_saves": true}


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var spec := _suite_spec()
	hesk_re = RegEx.new()
	hesk_re.compile("(?i)\\b(mara|tomas|hesk|pip)\\b")
	caelen_re = RegEx.new()
	caelen_re.compile("(?i)\\bcaelen\\b")
	ilse_re = RegEx.new()
	ilse_re.compile("(?i)\\bilse\\b")

	_load_modules()
	if bool(spec.verify_pairs):
		_verify_pair_coverage()

	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _frames(2)
	_install_spy()

	var start_idx := int(spec.start)
	var end_idx := int(spec.end)
	for idx in range(start_idx, end_idx):
		var c: Dictionary = COMBINATIONS[idx]
		var tag := "C%02d[lock=%s,heart=%s,hesk=%s,line=%s,core=%s,acc=%s,kh=%s,wc=%s,rg=%s,hand=%s]" % [
			idx, c.lock, c.heart_choice, c.hesk, c.line_choice, c.core_choice,
			c.account_choice if c.account_choice != "" else "none",
			c.keyhole, c.winter_count, c.relay_game,
			c.hand_choice if c.hand_choice != "" else "skip",
		]
		_setup_combination(c)
		await _test_ch7(tag, c)
		await _test_ch9(tag, c)
		await _test_ch10(tag, c)
		await _test_ch15(tag, c)

	if bool(spec.old_saves):
		await _test_old_saves()

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	var elapsed := float(Time.get_ticks_msec() - t0) / 1000.0
	var count := end_idx - start_idx
	if failures.is_empty():
		print("%s PASS (%d checks, %d combos [%d..%d], %.1fs)" % [spec.name, checks, count, start_idx, end_idx - 1, elapsed])
		quit(0)
	else:
		printerr("%s FAILED %d/%d (%.1fs)" % [spec.name, failures.size(), checks, elapsed])
		quit(1)
