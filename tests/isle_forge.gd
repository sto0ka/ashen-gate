extends SceneTree

## Standalone headless regression for Chapter XVIII — The Isle of Two Blades:
## the East Cliff Forge of the House of Ash (scripts/chapters/isle_forge.gd, ch18_isle).
##
## Run with isolated XDG_DATA_HOME at fixed 60 fps:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --fixed-fps 60 --script tests/isle_forge.gd
##
## Exercises strict footprint x 14..56 z -26..10, clear west doorway x 14 z -12..-4 y 0..5,
## real capsule walkability across all staggered terraces, suspended bridge, shrine &
## rafter gallery, 12s st.gust gale cycle (>= 0.65) plus standalone fallback, both
## physical solutions (Gale-Bellows & Drop-Hammer via winch / shot pin / explosive cask),
## one-sided Cliff Shortcut, hidden Master-Smith's Cache (forge_secret), safe falls,
## combat, guidance (<= 42 chars), save/load round-trips, old-save/junk repair, and
## flood-fill void-edge / sky-leak geometry audit.

const L = preload("res://scripts/level_builder.gd")
const Forge = preload("res://scripts/chapters/isle_forge.gd")
const Save = preload("res://scripts/save_system.gd")

const DT := 1.0 / 60.0
const CH := "ch18_isle"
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
		printerr("ISLE FORGE TEST TIMEOUT")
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


func _mount(state: Dictionary, init_gust := 0.1) -> Dictionary:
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
	game.wet_zones.clear()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.camera_shake = 0.0
	var mounted_st := state.duplicate(true)
	if init_gust >= 0.0 and not mounted_st.has("gust"):
		mounted_st["gust"] = init_gust
	game.level_states[CH] = mounted_st
	# Stub hub floor west of x 14 so the west doorway (z -12..-4) opens onto solid hub ground.
	L.slab(game.level_root, "stub_hub", Rect2(4.0, -16.0, 10.0, 16.0), 0.0, game.mats.basalt, 0.6)
	var st: Dictionary = game._state()
	Forge.build(game, game.level_root, st)
	_place(Vector3(12.0, 0.0, Forge.DOOR_Z))
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float, drive_gust := true) -> void:
	for _i in int(ceil(seconds / DT)):
		if drive_gust and st.has("gust"):
			st["gust"] = fposmod(float(st["gust"]) + DT / Forge.GUST_PERIOD, 1.0)
		Forge.step(game, st, DT)
	await physics_frame


func _use(at: Vector3) -> String:
	_place(at)
	await _frames(1)
	var prompt := Forge.interact(game, false)
	Forge.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 11.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -4.0, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _enemy_by_id(id: String) -> CharacterBody3D:
	for e: CharacterBody3D in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == id:
			return e
	return null


func _clear_enemies() -> void:
	for e: CharacterBody3D in game.enemies.duplicate():
		game._damage_enemy(e, 10000, false)
	await _frames(2)


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


# Real capsule walk with gravity & move_and_slide (climbs/descends staircases & crosses bridge).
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
	var g := Forge.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42 and str(g.text).length() > 0, "guide length invalid at %s: '%s'" % [stage, g.text])


func _bounds_ok() -> bool:
	var ok := true
	var holder: Node = (Forge.runtime(game) as Dictionary).holder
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
			if box.position.x < 13.85 or box.end.x > 56.15 or box.position.z < -26.15 or box.end.z > 10.15 or box.position.y < -1.0 or box.end.y > 15.0:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# 1. API contract, key prefixes, footprint bounds, terrace heights & west doorway.
	var def := Forge.default_state()
	_check(def.has("forge_done") and def.has("forge_secret"), "default_state missing forge_done or forge_secret")
	for k: String in def.keys():
		_check(k.begins_with("forge_"), "state key missing forge_ prefix: %s" % k)

	var st := await _mount({})
	_check(game.level_root.has_meta(Forge.META_KEY) and not Forge.runtime(game).is_empty(), "runtime missing from root meta")
	_check(_bounds_ok(), "geometry escapes strict footprint x 14..56 z -26..10")

	# Verify all vertical terrace elevations.
	_check(absf(_floor_y(20.0, -8.0)) < 0.06, "forecourt floor not at y 0")
	_check(absf(_floor_y(33.0, -5.0)) < 0.06, "maple gorge floor not at y 0")
	_check(absf(_floor_y(32.0, 5.0) - Forge.TIER1_Y) < 0.08, "Tier 1 not at y 2.4")
	_check(absf(_floor_y(46.0, 4.0) - Forge.TIER2_Y) < 0.08, "Tier 2 SE Overlook not at y 4.6")
	_check(absf(_floor_y(Forge.BRIDGE_X, -5.0) - Forge.TIER2_Y) < 0.08, "Suspended Bridge deck not at y 4.6")
	_check(absf(_floor_y(36.0, -16.0) - Forge.TIER2_Y) < 0.08, "Tier 2 North Overlook not at y 4.6")
	_check(absf(_floor_y(48.0, -18.0) - Forge.SHRINE_Y) < 0.08, "Tier 3 Forge Shrine not at y 6.8")
	_check(absf(_floor_y(52.5, -12.5) - Forge.RAFTER_Y) < 0.08, "Rafter Gallery not at y 8.4")

	# Clear west doorway at x 14, z -12..-4, y 0..5; solid walls elsewhere.
	for z_off: float in [-11.5, -8.0, -4.5]:
		for y_off: float in [1.0, 4.4]:
			_check(_ray(Vector3(12.5, y_off, z_off), Vector3(15.5, y_off, z_off)).is_empty(), "west doorway blocked at z=%.1f y=%.1f" % [z_off, y_off])
	_check(not _ray(Vector3(12.5, 1.5, -14.0), Vector3(15.5, 1.5, -14.0)).is_empty(), "west north perimeter wall missing")
	_check(not _ray(Vector3(12.5, 1.5, -2.0), Vector3(15.5, 1.5, -2.0)).is_empty(), "west south perimeter wall missing")
	_check(not _ray(Vector3(12.5, 6.5, Forge.DOOR_Z), Vector3(15.5, 6.5, Forge.DOOR_Z)).is_empty(), "west doorway lintel missing above y 5")
	_check(not _ray(Vector3(35.0, 2.0, -24.5), Vector3(35.0, 2.0, -27.0)).is_empty(), "north perimeter wall missing")
	_check(not _ray(Vector3(35.0, 2.0, 8.5), Vector3(35.0, 2.0, 11.0)).is_empty(), "south perimeter wall missing")
	_check(not _ray(Vector3(54.5, 2.0, -8.0), Vector3(57.0, 2.0, -8.0)).is_empty(), "east perimeter wall missing")

	# Walk from stub hub through west doorway into the Forecourt.
	_guide_ok(st, "fresh")
	_check(str(Forge.guide(st).text).contains("ENTER"), "fresh guide should point into the forge")
	_place(Vector3(12.0, 0.0, Forge.DOOR_Z))
	await _walk(Vector3(18.0, 0.0, Forge.DOOR_Z), 4.0)
	_check(_pos().x > 17.0, "could not walk through west doorway into forecourt (%s)" % str(_pos()))
	await _tick(st, 0.1)
	_check(bool(st.forge_seen), "entering forecourt did not set forge_seen")
	_check(_journal("forge_enter").contains("House of Ash"), "entry journal missing")
	_guide_ok(st, "entered")

	# Verify all enemies, pickups & breakables use forge_ IDs and combat clears cleanly.
	for eid: String in ["forge_sentry_0", "forge_raider_0", "forge_acolyte_0", "forge_stalker_0", "forge_watch_0", "forge_warden"]:
		_check(_enemy_by_id(eid) != null, "missing tactical enemy: %s" % eid)
	var warden := _enemy_by_id("forge_warden")
	_check(warden != null and bool(warden.get_meta("armored")) and bool(warden.get_meta("has_shield")), "forge_warden should be armored & shielded")
	for p: Dictionary in game.pickups:
		_check(str(p.get("id", "")).begins_with("forge_"), "pickup id missing forge_ prefix: %s" % str(p.get("id", "")))
	for b: RigidBody3D in game.breakables:
		_check(str(b.get_meta("id", "")).begins_with("forge_"), "breakable id missing forge_ prefix: %s" % str(b.get_meta("id", "")))
	await _clear_enemies()
	_check(game.enemies.is_empty(), "enemies failed to clear cleanly")

	# 2. Route A — GALE-BELLOWS ("wind") with FULL REAL CAPSULE WALK across all staggered terraces,
	#    suspended bridge, 12s gust cycle (gale >= 0.65), warden shield shatter & blade recovery!
	st = await _mount({}, 0.1)
	# Clear non-warden enemies for uninterrupted capsule walk verification (keep warden to test shield shatter!).
	for e: CharacterBody3D in game.enemies.duplicate():
		if str(e.get_meta("id", "")) != Forge.WARDEN_ID:
			game._damage_enemy(e, 10000, false)
	await _frames(2)

	# Read Ash-Smith's Chronicle near entry.
	_check((await _use(Forge.LOG_USE)).contains("CHRONICLE"), "Chronicle prompt missing")
	_check(bool(st.forge_log_read) and _journal("forge_log").contains("Gale-Louvers"), "Chronicle did not log hint")

	# Walk from Forecourt up Stair 1 -> Tier 1 South Maple Terrace (y 2.4).
	_place(Vector3(17.5, 0.0, 6.4))
	await _walk(Vector3(28.0, 0.0, 6.4), 7.0)
	_check(absf(_pos().y - Forge.TIER1_Y) < 0.35 and _pos().x > 27.0, "could not climb Stair 1 to Tier 1 (%s)" % str(_pos()))

	# Walk to South Gale-Louver and open it.
	await _walk(Forge.LOUVER_S_USE, 5.0)
	_check((await _use(Forge.LOUVER_S_USE)).contains("SOUTH GALE-LOUVER"), "South Gale-Louver prompt missing")
	_check(bool(st.forge_louver_s) and not bool(st.forge_gale_fired), "single louver must not fire forge")
	_guide_ok(st, "south_louver")

	# Walk up Stair 2 (Tier 1 y 2.4 -> Tier 2 SE Overlook y 4.6).
	await _walk(Vector3(36.0, 0.0, 7.0), 5.0)
	await _walk(Vector3(45.0, 0.0, 7.0), 7.0)
	_check(absf(_pos().y - Forge.TIER2_Y) < 0.35 and _pos().x > 44.0, "could not climb Stair 2 to Tier 2 SE (%s)" % str(_pos()))

	# Walk onto South Bridgehead & cross the Suspended Bridge NORTH across Maple Gorge!
	await _walk(Vector3(45.0, 0.0, 2.5), 4.0)
	await _walk(Vector3(Forge.BRIDGE_X, 0.0, 2.5), 4.0)
	# Verify gale crosswind nudge on the bridge during st.gust >= 0.65 (still crosses safely inside rails).
	st["gust"] = 0.72
	_place(Vector3(Forge.BRIDGE_X, Forge.TIER2_Y, -5.0))
	await _frames(2)
	var vx_before := game.player.velocity.x
	await _tick(st, 0.25, false)
	_check(game.player.velocity.x < vx_before, "gale did not apply crosswind push on Suspended Bridge")
	st["gust"] = 0.2
	_place(Vector3(Forge.BRIDGE_X, Forge.TIER2_Y, 1.8))
	await _walk(Vector3(Forge.BRIDGE_X, 0.0, -12.0), 8.0)
	_check(absf(_pos().y - Forge.TIER2_Y) < 0.35 and _pos().z < -11.0, "could not cross Suspended Bridge north (%s)" % str(_pos()))

	# Walk to North Gale-Louver on Tier 2 North & open it during calm air (st.gust < 0.65).
	await _walk(Forge.LOUVER_N_USE, 5.0)
	_check((await _use(Forge.LOUVER_N_USE)).contains("NORTH GALE-LOUVER"), "North Gale-Louver prompt missing")
	_check(bool(st.forge_louver_n) and not bool(st.forge_gale_fired), "both louvers during calm (gust=0.2) should wait for gale >= 0.65")
	_guide_ok(st, "waiting_gale")
	_check(str(Forge.guide(st).text).contains("GALE"), "guide should say WAIT FOR THE GALE when both louvers open")

	# Advance 12s st.gust cycle until gale >= 0.65 triggers the Gale-Bellows!
	await _tick(st, 6.0, true)  # 0.2 + 6/12 = 0.70 >= 0.65!
	_check(bool(st.forge_gale_fired) and bool(st.forge_unlocked), "gale >= 0.65 did not fire Gale-Bellows and unlock crucible")
	warden = _enemy_by_id(Forge.WARDEN_ID)
	_check(warden != null and not bool(warden.get_meta("has_shield")) and int(warden.get_meta("shield_hp")) == 0, "Gale-Bellows did not shatter Ash-Smith Warden's shield")
	_guide_ok(st, "crucible_open")

	# Climb Stair 3 (Tier 2 North y 4.6 -> Tier 3 Forge Shrine y 6.8) and claim Ashen Half-Blade!
	if is_instance_valid(warden):
		game._damage_enemy(warden, 10000, false)
	await _frames(2)
	await _walk(Vector3(36.2, 0.0, -21.8), 6.0)
	await _walk(Vector3(45.5, 0.0, -21.8), 7.0)
	_check(absf(_pos().y - Forge.SHRINE_Y) < 0.35 and _pos().x > 44.5, "could not climb Stair 3 to Forge Shrine (%s)" % str(_pos()))
	await _walk(Forge.BLADE_USE, 6.0)
	_check((await _use(Forge.BLADE_USE)).contains("ASHEN HALF-BLADE"), "Ashen Half-Blade claim prompt missing")
	_check(bool(st.forge_done) and str(st.forge_method) == "wind", "Route A did not recover Ashen Half-Blade via wind")
	_check(_journal("forge_blade_taken").contains("louvers"), "Route A journal missing wind telling")
	_guide_ok(st, "done_wind")

	# 3. Route B — DROP-HAMMER STRIKE ("hammer") via Rafter Gallery Winch + One-Sided Cliff Shortcut!
	st = await _mount({}, 0.1)
	# Verify Crucible Clamp blocks claiming before either solution is solved.
	var locked_prompt := await _use(Forge.BLADE_USE)
	_check(locked_prompt.contains("CRUCIBLE CLAMP") and not bool(st.forge_done), "blade must stay clamped before solving puzzle")
	# Verify Cliff Shortcut Gate cannot be unbarred from the west (below/outside).
	_check(not _ray(Vector3(30.8, Forge.TIER2_Y + 1.5, Forge.SHORTCUT_Z), Vector3(33.0, Forge.TIER2_Y + 1.5, Forge.SHORTCUT_Z)).is_empty(), "Shortcut Gate should block initially")
	var out_prompt := await _use(Forge.SHORTCUT_OUT)
	_check(out_prompt.contains("BARRED") and not bool(st.forge_shortcut), "Shortcut Gate must not unbar from west side")

	# Climb Stair 4 inside the Forge Shrine (y 6.8 -> Rafter Gallery y 8.4) with real capsule!
	warden = _enemy_by_id(Forge.WARDEN_ID)
	var warden_hp_before := int(warden.get_meta("hp")) if warden != null else 0
	_place(Vector3(44.8, Forge.SHRINE_Y, -12.3))
	await _walk(Vector3(51.5, 0.0, -12.3), 6.0)
	_check(absf(_pos().y - Forge.RAFTER_Y) < 0.35 and _pos().x > 50.5, "could not climb Stair 4 to Rafter Gallery (%s)" % str(_pos()))
	await _walk(Forge.HAMMER_USE, 3.0)
	_check((await _use(Forge.HAMMER_USE)).contains("DROP-HAMMER"), "Drop-Hammer winch prompt missing")
	_check(bool(st.forge_hammer) and bool(st.forge_unlocked) and not bool(st.forge_gale_fired), "Route B should unlock crucible via hammer without firing louvers")
	_check(warden != null and int(warden.get_meta("hp")) < warden_hp_before, "Drop-Hammer shockwave did not damage Ash-Smith Warden")

	# Walk back down Stair 4 to Shrine floor, clear Warden, claim Ashen Half-Blade via hammer.
	await _walk(Vector3(44.8, 0.0, -12.3), 6.0)
	_check(absf(_pos().y - Forge.SHRINE_Y) < 0.35, "could not descend Stair 4 (%s)" % str(_pos()))
	await _clear_enemies()
	await _walk(Forge.BLADE_USE, 5.0)
	await _use(Forge.BLADE_USE)
	_check(bool(st.forge_done) and str(st.forge_method) == "hammer", "Route B did not recover Ashen Half-Blade via hammer")
	_check(_journal("forge_blade_taken").contains("drop-hammer"), "Route B journal missing hammer telling")

	# Descend Stair 3 to Tier 2 North, unbar Cliff Shortcut from east, and walk TWO-WAY on Shortcut Stair!
	await _walk(Vector3(44.5, 0.0, -21.8), 5.0)
	await _walk(Vector3(36.0, 0.0, -21.8), 7.0)
	_check(absf(_pos().y - Forge.TIER2_Y) < 0.35, "could not descend Stair 3 (%s)" % str(_pos()))
	await _walk(Forge.SHORTCUT_IN, 5.0)
	_check((await _use(Forge.SHORTCUT_IN)).contains("SHORTCUT"), "inside Shortcut latch prompt missing")
	_check(bool(st.forge_shortcut), "Cliff Shortcut did not unbar from east side")
	_check(_ray(Vector3(30.8, Forge.TIER2_Y + 1.5, Forge.SHORTCUT_Z), Vector3(33.0, Forge.TIER2_Y + 1.5, Forge.SHORTCUT_Z)).is_empty(), "Shortcut Gate collider still blocking")
	# Walk west through opened gate & down Shortcut Stair to Forecourt (y 0.0)!
	await _walk(Vector3(16.0, 0.0, Forge.SHORTCUT_Z), 11.0)
	_check(absf(_pos().y) < 0.35 and _pos().x < 18.0, "could not descend Shortcut Stair to Forecourt (%s)" % str(_pos()))
	# Walk back UP Shortcut Stair to Tier 2 North (two-way check)!
	await _walk(Vector3(33.5, 0.0, Forge.SHORTCUT_Z), 11.0)
	_check(absf(_pos().y - Forge.TIER2_Y) < 0.35 and _pos().x > 32.0, "could not ascend Shortcut Stair to Tier 2 North (%s)" % str(_pos()))

	# 4. Route B physical alternatives: (a) shooting the Tension Pin & (b) detonating the Alchemical Cask!
	st = await _mount({}, 0.1)
	var orb := Node3D.new()
	game.level_root.add_child(orb)
	orb.global_position = Forge.PIN_POS + Vector3(0.0, 0.2, 0.0)
	game.bolts.append({"node": orb, "kind": "arbalest"})
	await _tick(st, 0.1)
	_check(bool(st.forge_hammer) and bool(st.forge_unlocked), "bolt hitting Tension Pin did not release Drop-Hammer")

	st = await _mount({}, 0.1)
	(st.broken as Array).append(Forge.CASK_ID)
	await _tick(st, 0.1)
	_check(bool(st.forge_hammer) and bool(st.forge_unlocked), "detonating alchemical cask did not release Drop-Hammer")

	# 5. Standalone gust fallback (no st.gust key) & order-independent Route A + "both" method.
	st = await _mount({}, -1.0)  # Omit st.gust entirely!
	_check(not st.has("gust"), "test setup should omit st.gust for fallback check")
	await _use(Forge.LOUVER_N_USE)
	_guide_ok(st, "north_only")
	await _use(Forge.LOUVER_S_USE)
	await _tick(st, 8.5, false)  # Internal fallback clock crosses 0.65 * 12s = 7.8s!
	_check(bool(st.forge_gale_fired), "standalone gust fallback did not trigger gale >= 0.65")
	await _use(Forge.HAMMER_USE)
	await _use(Forge.BLADE_USE)
	_check(bool(st.forge_done) and str(st.forge_method) == "both", "completing both routes did not record method=both")
	_check(_journal("forge_blade_taken").contains("flues") and _journal("forge_blade_taken").contains("hammer"), "both-routes journal missing combined telling")

	# 6. Hidden Master-Smith's Cache (st.forge_secret) via real capsule walk around maple screen!
	st = await _mount({}, 0.1)
	await _clear_enemies()
	_place(Vector3(45.0, Forge.TIER2_Y, 7.0))
	await _walk(Vector3(47.2, 0.0, 2.0), 5.0)
	await _walk(Vector3(52.2, 0.0, 2.0), 5.0)
	await _walk(Forge.SECRET_USE, 5.0)
	_check(_pos().x > 51.0 and _pos().z > 5.8 and absf(_pos().y - Forge.TIER2_Y) < 0.35, "could not walk behind screen to Master-Smith's Cache (%s)" % str(_pos()))
	var flasks_before: int = game.flasks
	var green_before: int = game.green_mana
	_check((await _use(Forge.SECRET_USE)).contains("MASTER-SMITH"), "hidden cache prompt missing")
	_check(bool(st.forge_secret), "forge_secret not set")
	_check(game.flasks == flasks_before + 1 and game.green_mana > green_before, "secret did not grant flask + green mana")
	_check(_journal("forge_secret_found").contains("House of Ash"), "secret journal entry missing")

	# 7. Safe falls verification (Tier 1, Suspended Bridge into wet Quench Brook, Tier 3 into wet Quench Brook).
	st = await _mount({}, 0.1)
	await _clear_enemies()
	for drop_spec: Dictionary in [
		{"name": "Tier 1 drop", "pos": Vector3(24.0, Forge.TIER1_Y + 0.1, 4.0)},
		{"name": "Suspended Bridge drop", "pos": Vector3(36.0, Forge.TIER2_Y + 0.1, -5.0)},
		{"name": "Shrine cliff drop", "pos": Vector3(46.0, Forge.SHRINE_Y + 0.1, -5.0)},
	]:
		game.hp = 100
		game._fall_grace_time = 0.0
		game._fall_peak_speed = 0.0
		game.player.global_position = drop_spec.pos
		game.player.velocity = Vector3.ZERO
		var peak_speed := 0.0
		for _t in 120:
			await physics_frame
			var was_grounded := game.player.is_on_floor()
			if not was_grounded:
				game.player.velocity.y -= GRAV * DT
				peak_speed = maxf(peak_speed, maxf(0.0, -game.player.velocity.y))
			else:
				game.player.velocity.y = -0.1
			game.player.move_and_slide()
			if not was_grounded and game.player.is_on_floor():
				if peak_speed > 3.0:
					game._play_landing(peak_speed, false)
				break
		_check(game.hp > 0 and absf(_pos().y) < 0.25, "%s was unsafe (hp=%d pos=%s)" % [drop_spec.name, game.hp, str(_pos())])
		# Verify player can walk straight back west from landing spot to Forecourt!
		await _walk(Vector3(19.0, 0.0, Forge.DOOR_Z), 12.0)
		_check(_pos().x < 22.0, "player softlocked after %s (%s)" % [drop_spec.name, str(_pos())])

	# 8. Full Save / Load round-trip via SaveSystem disk write & read in isolated XDG_DATA_HOME!
	st = await _mount({}, 0.35)
	st.forge_hammer = true
	st.forge_unlocked = true
	st.forge_shortcut = true
	st.forge_secret = true
	st.forge_done = true
	st.forge_method = "hammer"
	_check(Save.write_save(game, false), "Save.write_save failed to write quicksave to isolated XDG_DATA_HOME")
	var disk_save: Dictionary = Save.read_save(false)
	_check(not disk_save.is_empty() and str(disk_save.get("chapter_id", "")) == CH, "Save.read_save failed to reload ch18_isle")
	var saved_ch: Dictionary = disk_save.get("level_states", {}).get(CH, {})
	_check(
		bool(saved_ch.get("forge_done", false)) and bool(saved_ch.get("forge_secret", false))
		and bool(saved_ch.get("forge_shortcut", false)) and str(saved_ch.get("forge_method", "")) == "hammer",
		"disk save round-trip lost forge state"
	)

	var reloaded := await _mount(saved_ch.duplicate(true))
	var rt := Forge.runtime(game)
	_check((rt.shortcut_gate as StaticBody3D).collision_layer == 0, "reloaded Cliff Shortcut Gate should stay open")
	_check(not (rt.blade_node as Node3D).visible, "reloaded Ashen Half-Blade should stay hidden once taken")
	_check(not (rt.secret_node as Node3D).visible, "reloaded Master-Smith's Cache should stay hidden once taken")
	_check(not (rt.clamp_node as Node3D).visible, "reloaded Crucible Clamp should stay open")
	_check(bool(reloaded.forge_done) and bool(reloaded.forge_secret), "reloaded flags corrupted")

	# 9. Old-save & junk-state repair.
	st = await _mount({"forge_method": "bogus", "forge_done": 1.0, "forge_secret": "true", "forge_gale_fired": 1})
	_check(bool(st.forge_done) and bool(st.forge_secret) and bool(st.forge_unlocked) and str(st.forge_method) == "wind", "junk state not repaired cleanly")
	st = await _mount({})  # Minimal empty old save
	_check(st.has("forge_done") and st.has("forge_secret") and st.has("forge_shortcut") and st.has("dead"), "empty old save not populated with defaults")

	# 10. Flood-fill void-edge & indoor sky-leak audit across all layers (initial & progressed).
	for progressed: bool in [false, true]:
		var audit_st: Dictionary = {} if not progressed else {
			"forge_seen": true, "forge_louver_s": true, "forge_louver_n": true,
			"forge_gale_fired": true, "forge_hammer": true, "forge_unlocked": true,
			"forge_shortcut": true, "forge_secret": true, "forge_done": true, "forge_method": "both",
		}
		await _mount(audit_st, 0.1)
		_audit_geometry("progressed" if progressed else "initial")

	# 11. Strict geometry_audit-style two-way capsule traversal on all 5 staircases.
	await _mount({"forge_shortcut": true}, 0.1)
	await _clear_enemies()
	for spec: Dictionary in [
		{"name": "forge_stair_1", "a": Forge.STAIR_1_A, "b": Forge.STAIR_1_B},
		{"name": "forge_stair_2", "a": Forge.STAIR_2_A, "b": Forge.STAIR_2_B},
		{"name": "forge_stair_3", "a": Forge.STAIR_3_A, "b": Forge.STAIR_3_B},
		{"name": "forge_stair_4", "a": Forge.STAIR_4_A, "b": Forge.STAIR_4_B},
		{"name": "forge_shortcut_stair", "a": Forge.SHORTCUT_STAIR_A, "b": Forge.SHORTCUT_STAIR_B},
	]:
		var a: Vector3 = spec.a
		var b: Vector3 = spec.b
		var run := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
		await _walk_stair_strict(spec.name + "_up", a - run * 0.45, b + run * 0.45)
		await _walk_stair_strict(spec.name + "_dn", b + run * 0.45, a - run * 0.45)

	if failures.is_empty():
		print("ISLE FORGE PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("ISLE FORGE FAILED %d/%d" % [failures.size(), checks])
		quit(1)


func _walk_stair_strict(label: String, start: Vector3, end: Vector3) -> void:
	game.player.global_position = start + Vector3.UP * 0.15
	game.player.velocity = Vector3.ZERO
	for _i in 24:
		await physics_frame
		game.player.velocity = Vector3(0.0, -0.1 if game.player.is_on_floor() else game.player.velocity.y - GRAV * DT, 0.0)
		game.player.move_and_slide()
	var start_error := absf(game.player.global_position.y - start.y)
	var dir := Vector3(end.x - start.x, 0.0, end.z - start.z).normalized()
	var longest_airborne := 0
	var airborne := 0
	for _i in ceili(start.distance_to(end) / (2.0 * DT)) + 45:
		await physics_frame
		var offset := end - game.player.global_position
		if Vector2(offset.x, offset.z).length() <= 0.15:
			break
		var vy := -0.1 if game.player.is_on_floor() else game.player.velocity.y - GRAV * DT
		game.player.velocity = dir * 3.5 + Vector3.UP * vy
		game.player.move_and_slide()
		airborne = 0 if game.player.is_on_floor() else airborne + 1
		longest_airborne = maxi(longest_airborne, airborne)
	var reached := game.player.global_position
	var remaining := Vector2(end.x - reached.x, end.z - reached.z).length()
	_check(
		start_error <= 0.36 and remaining <= 0.15 and absf(reached.y - end.y) <= 0.36 and longest_airborne <= 4,
		"%s strict stair check failed: start_err=%.2f rem=%.2f y_err=%.2f air=%d pos=%s" % [
			label, start_error, remaining, absf(reached.y - end.y), longest_airborne, str(reached),
		]
	)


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
		Vector3(18.0, 0.0, Forge.DOOR_Z),
		Vector3(38.0, 0.0, -5.0),
		Vector3(32.0, Forge.TIER1_Y, 5.0),
		Vector3(46.0, Forge.TIER2_Y, 4.0),
		Vector3(52.2, Forge.TIER2_Y, 6.5),
		Vector3(Forge.BRIDGE_X, Forge.TIER2_Y, -5.0),
		Vector3(36.0, Forge.TIER2_Y, -16.0),
		Vector3(48.0, Forge.SHRINE_Y, -18.0),
		Vector3(52.2, Forge.RAFTER_Y, -12.6),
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
			if nb.x < 14.0 or nb.x > 56.0 or nb.z < -26.0 or nb.z > 10.0:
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
	_check(cells.size() > 1400, "%s geometry audit reached too few cells (%d)" % [label, cells.size()])
	_check(void_edges == 0, "%s geometry audit found %d unprotected void edges" % [label, void_edges])
	_check(sky_leaks == 0, "%s geometry audit found %d indoor sky leaks" % [label, sky_leaks])
