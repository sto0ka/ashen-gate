extends SceneTree

## Standalone headless regression for Chapter XVII — The Crown of Briars:
## the east Briar Barrow (scripts/chapters/briar_barrow.gd, ch17_briars).
##
## Run with isolated XDG_DATA_HOME at fixed 60 fps:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --fixed-fps 60 --script tests/briar_barrow.gd
##
## Exercises footprint bounds, clear west passage (x 14, z ±3.5, y 0..5),
## real capsule walkability across all three vertical layers (ground y 0,
## raised north cloister y 3.6, subterranean root-vault y -3.2), both systemic
## routes (PYRE & GALE, ROOT-CRYPT), one-sided Postern Shortcut, optional
## hidden Gravedigger's Reliquary (barrow_secret), combat/enemies, guidance,
## save/load round-trips, and junk-state repair.

const L = preload("res://scripts/level_builder.gd")
const Barrow = preload("res://scripts/chapters/briar_barrow.gd")
const Save = preload("res://scripts/save_system.gd")

const DT := 1.0 / 60.0
const CH := "ch17_briars"
const GRAV := 18.0


class TestAudio extends "res://scripts/audio_3d.gd":
	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass

	func play_2d(_cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		pass

	func play_at(_parent: Node3D, _cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		pass

	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass


class TestGame extends "res://scripts/main.gd":
	func _setup_audio() -> void:
		audio_3d = TestAudio.new()
		add_child(audio_3d)


var game: TestGame
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		printerr("BRIAR BARROW TEST TIMEOUT")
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


func _mount(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.enemies.clear()
	game.bosses.clear()
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.fonts.clear()
	game.torches.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.camera_shake = 0.0
	game.level_states[CH] = state
	# Stub hub floor west of x 14 so the west passage opens onto solid hub ground.
	L.slab(game.level_root, "stub_hub", Rect2(4.0, -8.0, 10.0, 16.0), 0.0, game.mats.basalt, 0.6)
	var st: Dictionary = game._state()
	Barrow.build(game, game.level_root, st)
	_place(Vector3(12.0, 0.0, 0.0))
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		Barrow.step(game, st, DT)
	await physics_frame


func _use(at: Vector3) -> String:
	_place(at)
	await _frames(1)
	var prompt := Barrow.interact(game, false)
	Barrow.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 6.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -6.0, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _enemy_by_id(id: String) -> CharacterBody3D:
	for e: CharacterBody3D in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == id:
			return e
	return null


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


# Real capsule walk with gravity & move_and_slide (climbs/descends staircases).
func _walk(to: Vector3, seconds: float, speed := 4.4) -> void:
	var body: CharacterBody3D = game.player
	for _i in int(seconds / DT):
		var d := Vector3(to.x - body.global_position.x, 0.0, to.z - body.global_position.z)
		if d.length() < 0.25:
			break
		var v := d.normalized() * speed
		body.velocity.x = v.x
		body.velocity.z = v.z
		body.velocity.y = body.velocity.y - GRAV * DT if not body.is_on_floor() else -0.5
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := Barrow.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42 and str(g.text).length() > 0, "guide length invalid at %s: '%s'" % [stage, g.text])


func _bounds_ok() -> bool:
	var ok := true
	var holder: Node = (Barrow.runtime(game) as Dictionary).holder
	var stack: Array = [holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			if box.position.x < 13.85 or box.end.x > 60.15 or box.position.z < -22.15 or box.end.z > 22.15 or box.position.y < -4.2 or box.end.y > 10.5:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# 1. API contract, key prefixes, footprint bounds, floors & west passage.
	var def := Barrow.default_state()
	_check(def.has("barrow_done") and def.has("barrow_secret"), "default_state missing barrow_done or barrow_secret")
	for k: String in def.keys():
		_check(k.begins_with("barrow_"), "state key missing barrow_ prefix: %s" % k)

	var st := await _mount({})
	_check(game.level_root.has_meta(Barrow.META_KEY) and not Barrow.runtime(game).is_empty(), "runtime missing from root meta")
	_check(_bounds_ok(), "geometry escapes strict footprint x 14..60 z -22..22")

	# Ground y 0, raised cloister y 3.6, subterranean crypt y -3.2.
	_check(absf(_floor_y(20.0, 0.0)) < 0.05 and absf(_floor_y(46.0, 0.0)) < 0.05, "ground floor not at y 0")
	_check(absf(_floor_y(36.0, -16.5, 7.0) - Barrow.CLOISTER_Y) < 0.08, "raised cloister not at y 3.6")
	_check(absf(_floor_y(42.0, 17.8, -0.8) - Barrow.CRYPT_Y) < 0.08, "subterranean crypt floor not at y -3.2")

	# Clear west passage at x 14, z ±3.5, y 0..5; walls elsewhere.
	for z_off: float in [-3.0, 0.0, 3.0]:
		for y_off: float in [1.0, 4.4]:
			_check(_ray(Vector3(12.5, y_off, z_off), Vector3(15.5, y_off, z_off)).is_empty(), "west passage blocked at z=%.1f y=%.1f" % [z_off, y_off])
	_check(not _ray(Vector3(12.5, 1.5, -5.5), Vector3(15.5, 1.5, -5.5)).is_empty(), "west north perimeter wall missing")
	_check(not _ray(Vector3(12.5, 1.5, 5.5), Vector3(15.5, 1.5, 5.5)).is_empty(), "west south perimeter wall missing")
	_check(not _ray(Vector3(12.5, 6.2, 0.0), Vector3(15.5, 6.2, 0.0)).is_empty(), "west passage lintel missing above y 5")
	_check(not _ray(Vector3(35.0, 1.5, -20.5), Vector3(35.0, 1.5, -23.0)).is_empty(), "north perimeter wall missing")
	_check(not _ray(Vector3(35.0, 1.5, 20.5), Vector3(35.0, 1.5, 23.0)).is_empty(), "south perimeter wall missing")
	_check(not _ray(Vector3(58.5, 1.5, 0.0), Vector3(61.0, 1.5, 0.0)).is_empty(), "east perimeter wall missing")

	# Subterranean crypt sealed horizontally against sky-leaks.
	for ang_i in 8:
		var ang := TAU * float(ang_i) / 8.0
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var hit := _ray(Vector3(40.0, Barrow.CRYPT_Y + 1.4, 17.8), Vector3(40.0, Barrow.CRYPT_Y + 1.4, 17.8) + dir * 40.0)
		_check(not hit.is_empty(), "crypt horizontal ray leaked to void at angle %d" % ang_i)

	# Walk from hub into the burial ground through west passage.
	_guide_ok(st, "fresh")
	_check(str(Barrow.guide(st).text).contains("ENTER"), "fresh guide should point into the barrow")
	_place(Vector3(12.0, 0.0, 0.0))
	await _walk(Vector3(18.0, 0.0, 0.0), 4.0)
	_check(_pos().x > 17.0, "could not walk through west passage into burial ground (%s)" % str(_pos()))
	await _tick(st, 0.1)
	_check(bool(st.barrow_seen), "entering burial ground did not set barrow_seen")
	_check(_journal("barrow_enter").contains("Mausoleum"), "entry journal missing")
	_guide_ok(st, "entered")

	# Verify all enemies, pickups & breakables have barrow_ IDs and combat works.
	for eid: String in ["barrow_hound_0", "barrow_cantor_0", "barrow_watch_0", "barrow_crypt_stalker", "barrow_warden"]:
		_check(_enemy_by_id(eid) != null, "missing tactical enemy: %s" % eid)
	var warden := _enemy_by_id("barrow_warden")
	_check(warden != null and bool(warden.get_meta("armored")) and bool(warden.get_meta("has_shield")), "barrow_warden should be armored & shielded")
	for p: Dictionary in game.pickups:
		_check(str(p.get("id", "")).begins_with("barrow_"), "pickup id missing barrow_ prefix: %s" % str(p.get("id", "")))
	for b: RigidBody3D in game.breakables:
		_check(str(b.get_meta("id", "")).begins_with("barrow_"), "breakable id missing barrow_ prefix: %s" % str(b.get_meta("id", "")))
	for e: CharacterBody3D in game.enemies.duplicate():
		game._damage_enemy(e, 10000, false)
	await _frames(2)
	_check(game.enemies.is_empty(), "enemies failed to clear cleanly")

	# 2. Route A — PYRE & GALE ("pyre"): read ledger, kindle both cairns, climb north ridge,
	#    turn wind-vane east, verify Briar Gate burns open & Warden's shield shatters, walk in & claim Silver Thorn.
	st = await _mount({})
	_check(not _ray(Vector3(36.5, 1.5, 0.0), Vector3(39.5, 1.5, 0.0)).is_empty(), "Briar Gate should block initially")
	_check(not _ray(Vector3(36.5, 1.5, Barrow.POSTERN_Z), Vector3(39.5, 1.5, Barrow.POSTERN_Z)).is_empty(), "Postern Gate should block initially")

	# Postern Gate cannot be opened from the outside!
	var out_prompt := await _use(Barrow.POSTERN_OUT)
	_check(out_prompt.contains("BARRED"), "outside Postern prompt should say BARRED")
	_check(not bool(st.barrow_shortcut), "Postern Gate must not unlock from outside")

	# Read Sexton's Ledger.
	_check((await _use(Barrow.LOG_USE)).contains("LEDGER"), "Sexton's Ledger prompt missing")
	_check(bool(st.barrow_log_read) and _journal("barrow_log").contains("pitch-cairns"), "Sexton's Ledger did not log hint")

	# Kindle North and South Pitch-Cairns.
	_check((await _use(Barrow.PYRE_N_USE)).contains("NORTH"), "North Pitch-Cairn prompt missing")
	_check(bool(st.barrow_pyre_n) and not bool(st.barrow_gate_open), "single cairn should not open Briar Gate")
	_guide_ok(st, "one_pyre")
	_check((await _use(Barrow.PYRE_S_USE)).contains("SOUTH"), "South Pitch-Cairn prompt missing")
	_check(bool(st.barrow_pyre_s) and not bool(st.barrow_gate_open), "two cairns without wind-vane should not open Briar Gate")
	_guide_ok(st, "two_pyres")
	_check(str(Barrow.guide(st).text).contains("VANE"), "guide should direct to Wind-Vane once both cairns burn")

	# Real walk up the North Ridge Stair to y 3.6!
	_place(Vector3(19.5, 0.0, -17.0))
	await _walk(Vector3(32.5, 0.0, -17.0), 8.0)
	_check(absf(_pos().y - Barrow.CLOISTER_Y) < 0.35 and _pos().x > 31.5, "could not climb North Ridge Stair (%s)" % str(_pos()))
	await _walk(Vector3(Barrow.VANE_USE.x, 0.0, Barrow.VANE_USE.z), 4.0)
	_check((await _use(Barrow.VANE_USE)).contains("WIND-VANE"), "Wind-Vane prompt missing")
	_check(bool(st.barrow_vane) and bool(st.barrow_gate_open), "aligning Wind-Vane East with lit cairns did not open Briar Gate")
	_check(_ray(Vector3(36.5, 1.5, 0.0), Vector3(39.5, 1.5, 0.0)).is_empty(), "Briar Gate collider still blocking after pyre gale")
	warden = _enemy_by_id("barrow_warden")
	_check(warden != null and not bool(warden.get_meta("has_shield")) and int(warden.get_meta("shield_hp")) == 0, "Pyre Gale did not shatter Briar-Knight's shield")
	_guide_ok(st, "gate_open")

	# Walk back down the North Ridge Stair to y 0.
	await _walk(Vector3(31.5, 0.0, -17.0), 4.0)
	await _walk(Vector3(19.5, 0.0, -17.0), 8.0)
	_check(absf(_pos().y) < 0.35 and _pos().x < 21.0, "could not descend North Ridge Stair (%s)" % str(_pos()))

	# Walk straight through the opened Briar Gate to the Silver Thorn bier (clear warden so capsule isn't blocked by enemy body).
	if is_instance_valid(warden):
		game._damage_enemy(warden, 10000, false)
	await _frames(2)
	_place(Vector3(35.0, 0.0, 0.0))
	await _walk(Vector3(Barrow.THORN_USE.x, 0.0, Barrow.THORN_USE.z), 9.0)
	_check(_pos().x > Barrow.THORN_USE.x - 1.2, "could not walk through opened Briar Gate to bier (%s)" % str(_pos()))
	_check((await _use(Barrow.THORN_USE)).contains("SILVER THORN"), "Silver Thorn prompt missing")
	_check(bool(st.barrow_done) and str(st.barrow_method) == "pyre", "Route A did not claim Silver Thorn by pyre")
	_check(_journal("barrow_thorn_taken").contains("wind-vane"), "Route A journal missing pyre telling")
	_guide_ok(st, "done_pyre")

	# 3. Systemic bonus: Cinder Thurible projectile ignites an unlit Pitch-Cairn!
	st = await _mount({})
	var orb := Node3D.new()
	game.level_root.add_child(orb)
	orb.global_position = Barrow.PYRE_N + Vector3(0.0, 1.0, 0.0)
	game.bolts.append({"node": orb, "kind": "cinder"})
	await _tick(st, 0.1)
	_check(bool(st.barrow_pyre_n), "Cinder bolt proximity did not kindle North Pitch-Cairn")

	# 4. Route B — SUBTERRANEAN ROOT-CRYPT ("crypt") + ONE-SIDED POSTERN SHORTCUT.
	st = await _mount({})
	# Clear enemies for clean pure-capsule walkability verification through crypt & stairs.
	for e: CharacterBody3D in game.enemies.duplicate():
		game._damage_enemy(e, 10000, false)
	await _frames(2)
	_check(not _ray(Vector3(48.0, Barrow.CRYPT_Y + 1.2, 17.8), Vector3(51.0, Barrow.CRYPT_Y + 1.2, 17.8)).is_empty(), "Crypt Portcullis should block initially")

	# Walk down SW Crypt Entry Stair (y 0 -> y -3.2) with real capsule!
	_place(Vector3(17.5, 0.0, 16.5))
	await _walk(Vector3(30.0, 0.0, 16.5), 8.0)
	_check(absf(_pos().y - Barrow.CRYPT_Y) < 0.35 and _pos().x > 28.5, "could not descend SW Crypt Entry Stair (%s)" % str(_pos()))

	# Walk east through the Subterranean Root-Vault to Counterweight Winch.
	await _walk(Vector3(Barrow.WINCH_USE.x, 0.0, Barrow.WINCH_USE.z), 8.0)
	_check(_pos().x > Barrow.WINCH_USE.x - 1.5, "could not walk through Root-Vault to winch (%s)" % str(_pos()))
	_check((await _use(Barrow.WINCH_USE)).contains("COUNTERWEIGHT"), "Counterweight Winch prompt missing")
	_check(bool(st.barrow_crypt) and not bool(st.barrow_gate_open), "Crypt route should raise portcullis without opening front Briar Gate")
	_check(_ray(Vector3(48.0, Barrow.CRYPT_Y + 1.2, 17.8), Vector3(51.0, Barrow.CRYPT_Y + 1.2, 17.8)).is_empty(), "Crypt Portcullis did not open")

	# Walk east past the opened portcullis to crypt vestibule, then climb NORTH up SE Inner Crypt Stair (y -3.2 -> y 0)!
	await _walk(Vector3(54.5, 0.0, 17.5), 7.0)
	_check(_pos().x > 53.0 and absf(_pos().y - Barrow.CRYPT_Y) < 0.35, "could not pass opened Crypt Portcullis (%s)" % str(_pos()))
	await _walk(Vector3(54.5, 0.0, 4.5), 9.0)
	_check(absf(_pos().y) < 0.35 and _pos().z < 5.8, "could not ascend SE Inner Crypt Stair into Sanctum (%s)" % str(_pos()))

	# Unbar the Postern Shortcut from inside the Sanctum and walk straight through to burial ground!
	await _walk(Vector3(40.0, 0.0, Barrow.POSTERN_Z), 9.0)
	_check((await _use(Barrow.POSTERN_IN)).contains("POSTERN"), "inside Postern latch prompt missing")
	_check(bool(st.barrow_shortcut), "Postern Shortcut did not unbar from inside")
	_check(_ray(Vector3(36.5, 1.5, Barrow.POSTERN_Z), Vector3(39.5, 1.5, Barrow.POSTERN_Z)).is_empty(), "Postern Shortcut collider still blocking")
	await _walk(Vector3(34.5, 0.0, Barrow.POSTERN_Z), 5.0)
	_check(_pos().x < 35.5, "could not walk west through unbarred Postern Shortcut (%s)" % str(_pos()))

	# Walk back east through Postern Shortcut and claim the Silver Thorn (Route B = "crypt").
	await _walk(Vector3(41.0, 0.0, Barrow.POSTERN_Z), 5.0)
	await _walk(Vector3(Barrow.THORN_USE.x, 0.0, Barrow.THORN_USE.z), 8.0)
	await _use(Barrow.THORN_USE)
	_check(bool(st.barrow_done) and str(st.barrow_method) == "crypt", "Route B did not claim Silver Thorn by crypt")
	_check(_journal("barrow_thorn_taken").contains("root-vault"), "Route B journal missing crypt telling")

	# 5. Optional Hidden Cache (st.barrow_secret) via real walk along Raised North Cloister!
	st = await _mount({})
	for e: CharacterBody3D in game.enemies.duplicate():
		game._damage_enemy(e, 10000, false)
	await _frames(2)
	_place(Vector3(19.5, 0.0, -17.0))
	await _walk(Vector3(32.5, 0.0, -17.0), 8.0)
	await _walk(Vector3(50.5, 0.0, -13.6), 9.0)
	await _walk(Vector3(55.0, 0.0, -13.6), 4.0)
	await _walk(Vector3(Barrow.SECRET_USE.x, 0.0, Barrow.SECRET_USE.z), 5.0)
	_check(_pos().x > 54.0 and _pos().z < -16.5 and absf(_pos().y - Barrow.CLOISTER_Y) < 0.35, "could not walk to hidden cloister reliquary (%s)" % str(_pos()))
	var flasks_before: int = game.flasks
	var green_before: int = game.green_mana
	_check((await _use(Barrow.SECRET_USE)).contains("RELIQUARY"), "hidden reliquary prompt missing")
	_check(bool(st.barrow_secret), "barrow_secret not set")
	_check(game.flasks == flasks_before + 1 and game.green_mana > green_before, "secret did not grant flask + green mana")
	_check(_journal("barrow_secret_found").contains("sexton"), "secret journal entry missing")

	# 6. Full Save / Load round-trip via SaveSystem disk write & read in isolated XDG_DATA_HOME!
	st.barrow_crypt = true
	st.barrow_shortcut = true
	st.barrow_done = true
	st.barrow_method = "crypt"
	_check(Save.write_save(game, false), "Save.write_save failed to write quicksave to isolated XDG_DATA_HOME")
	var disk_save: Dictionary = Save.read_save(false)
	_check(not disk_save.is_empty() and str(disk_save.get("chapter_id", "")) == CH, "Save.read_save failed to reload ch17_briars")
	var saved_ch: Dictionary = disk_save.get("level_states", {}).get(CH, {})
	_check(bool(saved_ch.get("barrow_done", false)) and bool(saved_ch.get("barrow_secret", false)) and bool(saved_ch.get("barrow_shortcut", false)) and str(saved_ch.get("barrow_method", "")) == "crypt", "disk save round-trip lost barrow state")

	var reloaded := await _mount(saved_ch.duplicate(true))
	var rt := Barrow.runtime(game)
	_check((rt.crypt_gate as StaticBody3D).collision_layer == 0, "reloaded crypt gate should stay open")
	_check((rt.shortcut_gate as StaticBody3D).collision_layer == 0, "reloaded postern shortcut should stay open")
	_check(not (rt.thorn_node as Node3D).visible, "reloaded Silver Thorn should stay hidden once claimed")
	_check(not (rt.secret_node as Node3D).visible, "reloaded secret reliquary should stay hidden once claimed")
	_check(bool(reloaded.barrow_done) and bool(reloaded.barrow_secret), "reloaded flags corrupted")

	# 7. Route A order-independence (Wind-Vane first -> South Cairn -> North Cairn) & "both" method.
	st = await _mount({})
	_check((await _use(Barrow.VANE_USE)).contains("WIND-VANE"), "Wind-Vane first prompt missing")
	_check(bool(st.barrow_vane) and not bool(st.barrow_gate_open), "Wind-Vane alone must not open Briar Gate")
	_guide_ok(st, "vane_only")
	await _use(Barrow.PYRE_S_USE)
	_check(not bool(st.barrow_gate_open), "Wind-Vane + 1 cairn must not open Briar Gate")
	_guide_ok(st, "vane_plus_south")
	await _use(Barrow.PYRE_N_USE)
	_check(bool(st.barrow_gate_open), "Wind-Vane + both cairns in reverse order did not open Briar Gate")
	await _use(Barrow.WINCH_USE)
	_check(bool(st.barrow_crypt), "crypt winch failed after pyre route")
	await _use(Barrow.THORN_USE)
	_check(bool(st.barrow_done) and str(st.barrow_method) == "both", "completing both routes before thorn did not record method=both")
	_check(_journal("barrow_thorn_taken").contains("taproot"), "both-routes journal missing combined telling")

	# 8. Anti-cheat: SE turret seals Hole B from the South Yard at y 0.
	_check(not _ray(Vector3(54.5, 1.5, 17.0), Vector3(54.5, 1.5, 13.0)).is_empty(), "SE turret south face missing above ground")
	_check(not _ray(Vector3(50.5, 1.5, 13.0), Vector3(54.5, 1.5, 13.0)).is_empty(), "SE turret west face missing above ground")

	# 9. Junk state repair.
	st = await _mount({"barrow_method": "nonsense", "barrow_done": 1.0, "barrow_secret": 2, "barrow_pyre_n": 1, "barrow_pyre_s": 1, "barrow_vane": 1})
	_check(bool(st.barrow_done) and bool(st.barrow_secret) and bool(st.barrow_gate_open) and str(st.barrow_method) == "pyre", "junk state not repaired cleanly")

	# 10. Flood-fill void-edge & indoor sky-leak audit across all three vertical layers (initial & progressed).
	for progressed: bool in [false, true]:
		var audit_st: Dictionary = {} if not progressed else {
			"barrow_seen": true, "barrow_pyre_n": true, "barrow_pyre_s": true, "barrow_vane": true,
			"barrow_gate_open": true, "barrow_crypt": true, "barrow_shortcut": true,
			"barrow_secret": true, "barrow_done": true, "barrow_method": "both",
		}
		await _mount(audit_st)
		_audit_geometry("progressed" if progressed else "initial")

	if failures.is_empty():
		print("BRIAR BARROW PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("BRIAR BARROW FAILED %d/%d" % [failures.size(), checks])
		quit(1)


func _audit_geometry(label: String) -> void:
	var space := game.get_world_3d().direct_space_state
	var capsule := (game.player.get_child(0) as CollisionShape3D).shape
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.collision_mask = L.LAYER_WORLD
	clearance.shape = capsule
	var edge_motion := PhysicsTestMotionParameters3D.new()
	var dirs: Array[Vector3] = [
		Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK,
		Vector3(-1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(1, 0, 1),
	]
	var seeds: Array[Vector3] = [
		Vector3(18.0, 0.0, 0.0),
		Vector3(36.0, Barrow.CLOISTER_Y, -16.0),
		Vector3(55.5, Barrow.CLOISTER_Y, -18.0),
		Vector3(35.0, Barrow.CRYPT_Y, 17.5),
		Vector3(54.5, Barrow.CRYPT_Y, 17.5),
		Vector3(46.0, 0.0, 0.0),
	]
	var cells: Array[Vector3] = []
	var visited: Dictionary = {}
	for s: Vector3 in seeds:
		var hit := _ray(s + Vector3.UP * 0.5, s - Vector3.UP * 0.6)
		if not hit.is_empty():
			var p: Vector3 = hit.position
			var key := Vector3i(roundi(p.x / 0.5), roundi(p.y * 8.0), roundi(p.z / 0.5))
			if not visited.has(key):
				visited[key] = true
				cells.append(p)
	var void_edges := 0
	var sky_leaks := 0
	var idx := 0
	while idx < cells.size():
		var cell := cells[idx]
		idx += 1
		for d: Vector3 in dirs:
			var nb := cell + d * 0.5
			if nb.x < 14.0 or nb.x > 60.0 or nb.z < -22.0 or nb.z > 22.0:
				continue
			var rise := 0.52 * d.length()
			var hit := _ray(nb + Vector3.UP * rise, Vector3(nb.x, -10.0, nb.z))
			if hit.is_empty():
				edge_motion.from = Transform3D(Basis.IDENTITY, cell + Vector3.UP * 0.105)
				edge_motion.motion = nb - cell
				if not PhysicsServer3D.body_test_motion(game.player.get_rid(), edge_motion):
					void_edges += 1
				continue
			var nxt: Vector3 = hit.position
			if nxt.y < cell.y - rise or (hit.normal as Vector3).y < cos(game.player.floor_max_angle):
				continue
			var key := Vector3i(roundi(nxt.x / 0.5), roundi(nxt.y * 8.0), roundi(nxt.z / 0.5))
			if visited.has(key):
				continue
			clearance.transform = Transform3D(Basis.IDENTITY, nxt + Vector3.UP * 1.01)
			if space.intersect_shape(clearance, 1).is_empty():
				var y := maxf(cell.y, nxt.y)
				if _ray(Vector3(cell.x, y + 0.55, cell.z), Vector3(nxt.x, y + 0.55, nxt.z)).is_empty() and _ray(Vector3(cell.x, y + 1.5, cell.z), Vector3(nxt.x, y + 1.5, nxt.z)).is_empty():
					visited[key] = true
					cells.append(nxt)
		# Check indoor cells (underneath a solid ceiling) for sky leaks.
		var ceil_hit := _ray(cell + Vector3.UP * 1.8, cell + Vector3.UP * 20.0)
		if not ceil_hit.is_empty() and (ceil_hit.normal as Vector3).y < -0.5:
			var ceiling := (ceil_hit.position as Vector3).y
			for h: float in [0.6, 1.5, 2.5]:
				var orig := cell + Vector3.UP * h
				if orig.y >= ceiling:
					continue
				for i in 16:
					var ang := TAU * float(i) / 16.0
					var dir := Vector3(cos(ang), 0.0, sin(ang))
					if _ray(orig, orig + dir * 120.0).is_empty():
						# Verify floor exists when emerging outside ceiling.
						var escaped := false
						for step in range(1, 90):
							var probe := cell + dir * (step * 0.5)
							var ch := _ray(probe + Vector3.UP * 1.8, probe + Vector3.UP * 20.0)
							if ch.is_empty() or (ch.normal as Vector3).y >= -0.5:
								if _ray(probe + Vector3.UP * 0.52, Vector3(probe.x, probe.y - 3.5, probe.z)).is_empty():
									escaped = true
								break
						if escaped:
							sky_leaks += 1
	_check(cells.size() > 1500, "%s geometry audit reached too few cells (%d)" % [label, cells.size()])
	_check(void_edges == 0, "%s geometry audit found %d unprotected void edges" % [label, void_edges])
	_check(sky_leaks == 0, "%s geometry audit found %d indoor sky leaks" % [label, sky_leaks])
