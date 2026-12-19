extends SceneTree
## Standalone verification for Chapter VI's Last Word quick shot
## (scripts/chapters/register_word.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=/tmp/register_word_xdg .tools/Godot_v4.7.2-stable_linux.x86_64 \
##       --headless --path . --script tests/register_word.gd

const Word = preload("res://scripts/chapters/register_word.gd")
const L = preload("res://scripts/level_builder.gd")
const Smoke = preload("res://tests/smoke.gd")

const DT := 1.0 / 60.0
const CH := "ch6_register"

## main.gd with the optional parent hook, so the stamp callback is observable.
const STAMP_SRC := """extends "res://scripts/main.gd"
var stamps: Array = []
func _register_stamp(point: Vector3, normal: Vector3) -> void:
	stamps.append([point, normal])
"""

var game
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("REGISTER WORD TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _reset(st: Dictionary, chapter := CH) -> Node3D:
	for e in game.enemies.duplicate():
		if is_instance_valid(e):
			e.free()
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.pickups.clear()
	game.noise_events.clear()
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	var level := Node3D.new()
	level.name = "RegisterWordTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = chapter
	game.level_states[CH] = st
	var m: Dictionary = game.mats
	L.slab(level, "receiving_floor", Rect2(-20.0, -20.0, 40.0, 40.0), 0.0, m.floor)
	# Back wall, face at z = -10, normal +Z.
	L.box(level, "back_wall", Vector3(0.0, 3.0, -10.5), Vector3(20.0, 6.0, 1.0), m.stone, true)
	# A solid pier that hides the east enemy from the stamp.
	L.box(level, "pier", Vector3(3.6, 2.0, -8.0), Vector3(0.4, 4.0, 4.0), m.stone, true)
	Word.build(game, level, st)
	await physics_frame
	return level


func _aim(from: Vector3, at: Vector3) -> void:
	game.player.global_position = Vector3(from.x, 0.1, from.z)
	game.player.velocity = Vector3.ZERO
	game.camera.global_transform = Transform3D.IDENTITY
	game.camera.look_at_from_position(from, at, Vector3.UP if absf((at - from).normalized().y) < 0.95 else Vector3.FORWARD)


func _tick(st: Dictionary, frames: int) -> void:
	for _i in frames:
		await physics_frame
		game.elapsed += DT
		Word.step(game, st, DT)


func _enemy(pos: Vector3, id: String, armored := false, boss := false, kind := "shrieker") -> CharacterBody3D:
	game._enemy(pos, armored, id, boss, kind)
	return game.enemies.back()


func _json(st: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(st))


func _run() -> void:
	var script := GDScript.new()
	script.source_code = STAMP_SRC
	_check(script.reload() == OK, "stamp hook subclass failed to compile")
	game = preload("res://main.tscn").instantiate()
	game.set_script(script)
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	Smoke.TestAudio.install(game)
	for _i in 4:
		await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.hp = game.max_hp
	game.damage_mult = 1.0

	# ---------------------------------------------------------------------
	# 1. Build: runtime present, seal hidden and inert until the pickup.
	# ---------------------------------------------------------------------
	var st: Dictionary = {"dead": [], "taken": [], "broken": []}
	var level := await _reset(st)
	await physics_frame
	var rt: Dictionary = Word.runtime(game)
	_check(not rt.is_empty(), "runtime missing after build")
	_check(is_instance_valid(rt.view) and rt.sockets.size() == Word.CAP, "seal viewmodel / three sockets missing")
	_aim(Vector3(0, 1.6, 2), Vector3(0, 1.6, -10))
	await _tick(st, 2)
	_check(not rt.view.visible, "seal visible before word_taken")
	Word.fire(game)
	_check(st.word_pending.is_empty() and int(st.charges) == 0, "fired before the seal was taken")

	# ---------------------------------------------------------------------
	# 2. Parent pickup, wall shot: draw, LOS, hush, impact, relief.
	# ---------------------------------------------------------------------
	st.word_taken = true
	st.charges = 2
	var lesser_a := _enemy(Vector3(-1.4, 0.05, -7.5), "col_a")
	var lesser_b := _enemy(Vector3(0.4, 0.05, -6.5), "col_b")
	var lesser_c := _enemy(Vector3(1.4, 0.05, -4.2), "col_c")
	var heavy := _enemy(Vector3(-2.0, 0.05, -8.9), "anchor", false, false, "executioner")
	var big := _enemy(Vector3(2.0, 0.05, -8.4), "warden_proxy", true, true, "shrieker")
	var hidden := _enemy(Vector3(5.2, 0.05, -8.0), "behind_pier")
	var far := _enemy(Vector3(-14.0, 0.05, 6.0), "far_away")
	await physics_frame
	await _tick(st, 2)
	_check(rt.view.visible, "seal not visible after parent pickup")
	var heavy_hp := int(heavy.get_meta("hp"))
	var big_hp := int(big.get_meta("hp"))
	var c_start := lesser_c.global_position
	var hidden_start := hidden.global_position
	var big_start := big.global_position

	Word.fire(game)
	_check(int(st.charges) == 1, "fire did not spend exactly one charge (%d)" % int(st.charges))
	_check(st.word_pending.size() == 1, "no pending strike after fire")
	var pend: Dictionary = st.word_pending[0]
	var pp: Array = pend.point
	_check(absf(float(pp[2]) + 10.0) < 0.05 and absf(float(pp[1]) - 1.6) < 0.05, "strike point not on wall face: %s" % str(pp))
	_check(Vector3(pend.normal[0], pend.normal[1], pend.normal[2]).distance_to(Vector3(0, 0, 1)) < 0.01, "strike normal wrong")
	Word.fire(game)
	_check(int(st.charges) == 1 and st.word_pending.size() == 1, "second fire while press falling should be ignored")
	var strike: Dictionary = rt.strikes.values()[0]
	_check(is_instance_valid(strike.label) and strike.label.text == Word.STAMP_TEXT, "projected rectangle lacks legible stamp text")

	await _tick(st, 24)  # 0.4 s into the draw
	_check(lesser_c.global_position.distance_to(c_start) > 1.2, "lesser collector was not drawn toward the rectangle")
	_check(hidden.global_position.distance_to(hidden_start) < 0.05, "enemy behind solid pier was drawn through the wall")
	_check(big.global_position.distance_to(big_start) < 0.05, "boss should not be drawn in")
	_check(int(heavy.get_meta("hp")) == heavy_hp and game.stamps.is_empty(), "damage applied before impact")
	var snap := _json(st)  # quicksave mid-draw
	_check(snap.word_pending.size() == 1 and float(snap.word_pending[0].left) > 0.5, "quicksave lost pending strike time")

	await _tick(st, 40)
	_check(game.stamps.size() == 1, "_register_stamp should fire exactly once (got %d)" % game.stamps.size())
	if game.stamps.size() == 1:
		_check((game.stamps[0][1] as Vector3).distance_to(Vector3(0, 0, 1)) < 0.01, "stamp normal not passed to parent")
	_check(st.word_pending.is_empty(), "pending strike not cleared after impact")
	_check(st.dead.has("col_a") and st.dead.has("col_b") and st.dead.has("col_c"), "lesser collectors not crushed: %s" % str(st.dead))
	_check(not st.dead.has("behind_pier") and is_instance_valid(hidden) and int(hidden.get_meta("hp")) == int(hidden.get_meta("max_hp")), "solid pier did not stop the stamp")
	_check(not st.dead.has("far_away") and int(far.get_meta("hp")) == int(far.get_meta("max_hp")), "far enemy harmed")
	_check(is_instance_valid(heavy) and game.enemies.has(heavy), "heavy anchor should survive the stamp")
	_check(int(heavy.get_meta("hp")) < heavy_hp, "heavy anchor took no damage")
	_check(not bool(heavy.get_meta("armored")) and not bool(heavy.get_meta("has_shield")), "heavy anchor did not shed armour")
	_check(float(heavy.get_meta("stagger")) > 0.5, "heavy anchor did not stagger")
	_check(bool(big.get_meta("weak_point", false)) and float(big.get_meta("weak_point_time", 0.0)) > 0.0, "boss weak point not exposed")
	_check(int(big.get_meta("hp")) < big_hp and game.enemies.has(big), "boss damage wrong")
	_check(game.hp == game.max_hp, "Caelen was harmed by his own stamp")
	_check(st.word_reliefs.size() == 1 and (st.word_reliefs[0].figures as Array).size() == 3, "relief should emboss three figures: %s" % str(st.word_reliefs))
	_check(rt.holder.get_node_or_null("Relief_1") != null, "relief node missing")
	_check(game.camera_shake > 0.0 and game.camera_shake <= 0.35 and game.flash > 0.0 and game.flash <= 0.4, "shake/flash not restrained")
	_check(rt.impacts == 1, "impact count %d" % rt.impacts)
	await _tick(st, 30)
	_check(game.stamps.size() == 1 and rt.impacts == 1 and int(st.charges) == 1, "impact or spend repeated")
	var json_ok: Variant = JSON.parse_string(JSON.stringify(st))
	_check(json_ok is Dictionary, "state not JSON-safe")

	# ---------------------------------------------------------------------
	# 3. Quicksave restore: exact pending strike, spend not repeated, damage once.
	# ---------------------------------------------------------------------
	var restored: Dictionary = snap
	level = await _reset(restored)
	rt = Word.runtime(game)
	game.stamps.clear()
	_check(rt.strikes.size() == 1, "pending strike not rebuilt from save")
	_check(int(restored.charges) == 1, "restored charges wrong (%d)" % int(restored.charges))
	var target := _enemy(Vector3(0.0, 0.05, -8.6), "col_restore")
	await physics_frame
	await _tick(restored, 40)
	_check(game.stamps.size() == 1, "restored strike stamp count %d" % game.stamps.size())
	_check(restored.dead.has("col_restore"), "restored strike did not land")
	_check(int(restored.charges) == 1, "restore re-spent a charge")
	_check(restored.word_reliefs.size() == 1, "restore relief count %d" % restored.word_reliefs.size())
	await _tick(restored, 20)
	_check(game.stamps.size() == 1, "restored strike applied twice")

	# ---------------------------------------------------------------------
	# 4. Reliefs persist across a remount.
	# ---------------------------------------------------------------------
	var remount := _json(restored)
	level = await _reset(remount)
	rt = Word.runtime(game)
	_check(rt.holder.get_node_or_null("Relief_1") != null and rt.strikes.is_empty(), "relief not restored on remount")

	# ---------------------------------------------------------------------
	# 5. Slugs: pickup, cap 3, leave-in-place at full, collected IDs persist.
	# ---------------------------------------------------------------------
	var sst: Dictionary = {"dead": [], "taken": [], "broken": [], "word_taken": true, "charges": 1}
	level = await _reset(sst)
	rt = Word.runtime(game)
	Word.slug(game, "recv_1", Vector3(4, 0, 4))
	Word.slug(game, "recv_2", Vector3(-4, 0, 4))
	Word.slug(game, "recv_3", Vector3(0, 0, 8))
	Word.slug(game, "recv_1", Vector3(4, 0, 4))
	_check(rt.slugs.size() == 3, "slug duplicate/placement wrong (%d)" % rt.slugs.size())
	_aim(Vector3(4, 1.6, 4.3), Vector3(4, 1.6, -10))
	await _tick(sst, 3)
	_check(int(sst.charges) == 2 and sst.word_slugs.has("recv_1") and not rt.slugs.has("recv_1"), "slug pickup failed")
	_aim(Vector3(-4, 1.6, 4.3), Vector3(-4, 1.6, -10))
	await _tick(sst, 3)
	_check(int(sst.charges) == 3, "second slug pickup failed")
	_aim(Vector3(0, 1.6, 8.2), Vector3(0, 1.6, -10))
	await _tick(sst, 3)
	_check(int(sst.charges) == 3 and rt.slugs.has("recv_3") and not sst.word_slugs.has("recv_3"), "slug taken past cap 3")
	sst.charges = 9
	await _tick(sst, 1)
	_check(int(sst.charges) == Word.CAP, "charges not clamped to cap")
	var sjson := _json(sst)
	level = await _reset(sjson)
	rt = Word.runtime(game)
	Word.slug(game, "recv_1", Vector3(4, 0, 4))
	Word.slug(game, "recv_2", Vector3(-4, 0, 4))
	Word.slug(game, "recv_3", Vector3(0, 0, 8))
	_check(rt.slugs.size() == 1 and rt.slugs.has("recv_3"), "collected slug ids not respected after reload: %s" % str(rt.slugs.keys()))

	# Before the weapon is taken, slugs stay put.
	var pre: Dictionary = {"dead": [], "taken": [], "broken": []}
	level = await _reset(pre)
	rt = Word.runtime(game)
	Word.slug(game, "early", Vector3(0, 0, 0))
	_aim(Vector3(0, 1.6, 0.2), Vector3(0, 1.6, -10))
	await _tick(pre, 3)
	_check(rt.slugs.has("early") and int(pre.charges) == 0, "slug collected before the seal")

	# ---------------------------------------------------------------------
	# 6. Floor shot flings, miss does not spend, dry seal, press_done, leakage.
	# ---------------------------------------------------------------------
	var fst: Dictionary = {"dead": [], "taken": [], "broken": [], "word_taken": true, "charges": 2}
	level = await _reset(fst)
	rt = Word.runtime(game)
	var flung := _enemy(Vector3(0.6, 0.05, -4.0), "flung", false, false, "acolyte")
	var anchor := _enemy(Vector3(-0.8, 0.05, -4.4), "floor_anchor", false, false, "executioner")
	await physics_frame
	_aim(Vector3(0, 1.6, 0), Vector3(0, 0, -4.0))
	game.stamps.clear()
	Word.fire(game)
	_check(fst.word_pending.size() == 1 and bool(fst.word_pending[0].floor), "floor shot not registered as floor")
	await _tick(fst, int(Word.STRIKE_SECONDS / DT) + 2)
	_check(game.stamps.size() == 1, "floor stamp missing")
	_check(is_instance_valid(flung) and game.enemies.has(flung), "flung acolyte should survive the floor stamp")
	if is_instance_valid(flung) and game.enemies.has(flung):
		_check(flung.velocity.y > 5.0 or flung.global_position.y > 0.5, "floor stamp did not fling enemy")
		_check(float(flung.get_meta("stagger")) > 1.0, "flung enemy not staggered")
	_check(is_instance_valid(anchor) and not bool(anchor.get_meta("armored")), "floor stamp did not strip heavy armour")
	_check(int(fst.charges) == 1, "floor shot spend wrong")

	_aim(Vector3(0, 1.6, 0), Vector3(0, 60, 0.01))
	Word.fire(game)
	_check(int(fst.charges) == 1 and fst.word_pending.is_empty(), "missed shot (sky) spent a charge")

	fst.charges = 0
	_aim(Vector3(0, 1.6, 2), Vector3(0, 1.6, -10))
	Word.fire(game)
	_check(fst.word_pending.is_empty(), "dry seal fired")

	fst.charges = 2
	fst.press_done = true
	await _tick(fst, 1)
	_check(not rt.view.visible, "seal visible after press_done")
	Word.fire(game)
	_check(fst.word_pending.is_empty() and int(fst.charges) == 2, "press_done did not disable the seal")
	fst.press_done = false

	# Orchard suspension: no ticks, no visuals, no firing.
	Word.fire(game)
	_check(fst.word_pending.size() == 1, "re-armed seal should fire")
	var left_before := float(fst.word_pending[0].left)
	game.chapter_id = "ch5_orchard"
	await _tick(fst, 30)
	_check(not rt.view.visible, "seal leaked into another chapter")
	_check(is_equal_approx(float(fst.word_pending[0].left), left_before), "pending strike advanced outside chapter")
	var charges_before := int(fst.charges)
	Word.fire(game)
	_check(int(fst.charges) == charges_before, "fire worked outside chapter")
	game.chapter_id = CH
	await _tick(fst, int(Word.STRIKE_SECONDS / DT) + 2)
	_check(fst.word_pending.is_empty(), "suspended strike did not resume")

	# Reduced motion scales the jolt.
	var rst: Dictionary = {"dead": [], "taken": [], "broken": [], "word_taken": true, "charges": 1}
	level = await _reset(rst)
	rt = Word.runtime(game)
	game.settings["reduced_motion"] = true
	game.camera_shake = 0.0
	game.flash = 0.0
	_aim(Vector3(0, 1.6, 2), Vector3(0, 1.6, -10))
	Word.fire(game)
	await _tick(rst, int(Word.STRIKE_SECONDS / DT) + 2)
	_check(rst.word_reliefs.size() == 1, "reduced-motion strike did not land: %s" % str(rst))
	_check(game.camera_shake > 0.0 and game.camera_shake < 0.15 and game.flash < 0.2, "reduced motion not honoured (shake %.2f flash %.2f)" % [game.camera_shake, game.flash])
	game.settings.erase("reduced_motion")

	if failures.is_empty():
		print("REGISTER WORD TEST PASSED")
		quit(0)
	else:
		printerr("REGISTER WORD TEST FAILED: %d" % failures.size())
		quit(1)
