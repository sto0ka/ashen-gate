extends SceneTree

## Standalone headless verification for Chapter XII — The House of Yesterday
## (East Wing: The Conservatory, scripts/chapters/house_garden.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   ./run-tests.sh tests/house_garden.gd

const L = preload("res://scripts/level_builder.gd")
const Garden = preload("res://scripts/chapters/house_garden.gd")

const TICK := 1.0 / 60.0
const CID := "ch12_house"


class TestAudio extends "res://scripts/audio_3d.gd":
	var cues: Array[String] = []

	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass

	func play_2d(cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_at(_parent: Node3D, cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass


class TestGame extends "res://scripts/main.gd":
	func _setup_audio() -> void:
		audio_3d = TestAudio.new()
		add_child(audio_3d)


var game: TestGame
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(180.0).timeout.connect(func() -> void:
		printerr("HOUSE GARDEN TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _mount(initial_st: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.enemies.clear()
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.fonts.clear()
	game.wet_zones.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	game.voltaic_conduits.clear()
	game.shootable_targets.clear()
	game.checkpoint_triggers.clear()
	game.held_body = null

	var level := Node3D.new()
	level.name = "HouseGardenTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = CID
	game.level_states[CID] = initial_st

	# Simulated parent hub floor just west of the x = 14 threshold.
	L.slab(level, "parent_hub_floor", Rect2(4.0, -10.0, 10.0, 20.0), 0.0, game.mats.floor, 0.7)

	Garden.build(game, level, initial_st)
	game.hp = game.max_hp
	game.mana = game.max_mana
	game.hurt_cooldown = 0.0
	return initial_st


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _shift(st: Dictionary, to_yesterday: bool) -> bool:
	if bool(st.get("yesterday", false)) == to_yesterday:
		return true
	if not Garden.can_shift(game, st):
		return false
	st["yesterday"] = to_yesterday
	Garden.set_era(game, st)
	return true


func _walk(from: Vector3, to: Vector3, st: Dictionary, max_steps: int = 380) -> Vector3:
	_place(from)
	for _i in max_steps:
		await physics_frame
		Garden.step(game, st, TICK)
		var pos := game.player.global_position
		var flat := Vector3(to.x - pos.x, 0.0, to.z - pos.z)
		if flat.length() < 0.35:
			break
		var dir := flat.normalized()
		var vy := -0.45 if game.player.is_on_floor() else game.player.velocity.y - 18.0 * TICK
		game.player.velocity = Vector3(dir.x * 6.4, vy, dir.z * 6.4)
		game.player.move_and_slide()
	return game.player.global_position


func _json_roundtrip(st: Dictionary) -> Dictionary:
	var encoded := JSON.stringify(st)
	var parsed: Variant = JSON.parse_string(encoded)
	_check(parsed is Dictionary, "State failed JSON round-trip")
	return parsed as Dictionary if parsed is Dictionary else {}


func _check_no_cycles(rt: Dictionary, level_root: Node3D, g: Node, st: Dictionary) -> void:
	for k: Variant in rt.keys():
		var v: Variant = rt[k]
		if v is Object:
			_check(v != level_root and v != g, "Runtime key '%s' references root or game" % str(k))
		elif v is Dictionary:
			_check(v != st, "Runtime key '%s' references st" % str(k))


func _check_footprint(holder: Node3D) -> void:
	var ok := true
	for node: Node in holder.find_children("*", "StaticBody3D", true, false):
		var sb := node as StaticBody3D
		for child: Node in sb.get_children():
			if not child is CollisionShape3D:
				continue
			var cs := child as CollisionShape3D
			var shape := cs.shape
			var half := Vector3.ZERO
			if shape is BoxShape3D:
				half = (shape as BoxShape3D).size * 0.5
			elif shape is CylinderShape3D:
				var cyl := shape as CylinderShape3D
				half = Vector3(cyl.radius, cyl.height * 0.5, cyl.radius)
			else:
				continue
			var xf := cs.global_transform
			var min_x := INF
			var max_x := -INF
			var min_z := INF
			var max_z := -INF
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					for sz: float in [-1.0, 1.0]:
						var corner := xf * Vector3(half.x * sx, half.y * sy, half.z * sz)
						min_x = minf(min_x, corner.x)
						max_x = maxf(max_x, corner.x)
						min_z = minf(min_z, corner.z)
						max_z = maxf(max_z, corner.z)
			if min_x < Garden.X_MIN - 0.03 or max_x > Garden.X_MAX + 0.03 or min_z < Garden.Z_MIN - 0.03 or max_z > Garden.Z_MAX + 0.03:
				ok = false
				printerr("  Solid outside x 14..54 z -16..16: ", sb.name, " x=[%.2f..%.2f] z=[%.2f..%.2f]" % [min_x, max_x, min_z, max_z])
	_check(ok, "All StaticBody3D colliders must stay strictly inside x 14..54, z -16..16")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await _frames(3)

	# =========================================================================
	# PASS 1: build contract, defaults, footprint, open threshold, can_shift
	# =========================================================================
	var st := _mount({})
	await _frames(2)
	var rt := Garden.runtime(game)
	_check(not rt.is_empty(), "Runtime metadata missing after build")
	_check_no_cycles(rt, game.level_root, game, st)
	_check_footprint(rt.holder)

	# Default state values are JSON-safe with garden_ prefix + yesterday = false.
	_check(st.get("yesterday") == false, "Default st.yesterday must be false")
	_check(st.get("garden_done") == false, "Default st.garden_done must be false")
	_check(st.get("garden_has_seed") == false, "Default st.garden_has_seed must be false")
	_check(st.get("garden_planted") == false, "Default st.garden_planted must be false")
	_check(st.get("garden_shortcut") == false, "Default st.garden_shortcut must be false")
	_check(st.get("garden_secret") == false, "Default st.garden_secret must be false")

	# Guide contract on empty dict and active state.
	var g0 := Garden.guide({})
	_check(g0.has("text") and g0.has("target") and g0.target is Vector3, "guide({}) must return {text, target}")
	_check(str(g0.text).length() <= 42, "guide text must be <= 42 chars (got '%s')" % g0.text)

	# Outside wing: interact empty, can_shift always true.
	_place(Vector3(10.0, 0.05, 0.0))
	_check(Garden.interact(game, false) == "", "interact outside east wing must return empty")
	_check(Garden.can_shift(game, st), "can_shift outside east wing must return true")

	# West threshold x = 14, z = -3..3 open in Today and Yesterday.
	var enter_today := await _walk(Vector3(11.5, 0.05, 0.0), Vector3(18.0, 0.05, 0.0), st)
	_check(enter_today.x > 17.2, "West threshold blocked in Today (stopped at %s)" % enter_today)
	var enter_south := await _walk(Vector3(11.5, 0.05, 2.0), Vector3(17.5, 0.05, 2.0), st)
	_check(enter_south.x > 16.8, "West threshold z=+2 blocked (stopped at %s)" % enter_south)
	_check(_shift(st, true), "Should be able to shift to Yesterday in vestibule")
	var enter_past := await _walk(Vector3(11.5, 0.05, -2.0), Vector3(17.5, 0.05, -2.0), st)
	_check(enter_past.x > 16.8, "West threshold z=-2 blocked in Yesterday (stopped at %s)" % enter_past)
	_check(_shift(st, false), "Should shift back to Today in vestibule")

	# Botanist's Almanac readable.
	_place(Garden.ALMANAC_POS + Vector3(-1.2, 0.05, 0.0))
	_check(Garden.interact(game, false).contains("ALMANAC"), "Almanac prompt should show")
	Garden.interact(game, true)
	_check(bool(st.get("garden_almanac_read", false)), "Reading almanac must set garden_almanac_read")

	# can_shift rejects unsafe destinations BEFORE switch!
	# A) Standing in Today breach (where Yesterday brick wall is solid) -> reject shift to Yesterday.
	_place(Garden.SECRET_BREACH_POS + Vector3(0.0, 0.05, 0.0))
	_check(not Garden.can_shift(game, st), "can_shift must reject shifting into Yesterday secret brick wall")
	# B) Standing where Yesterday marble bench sits -> reject shift to Yesterday.
	_place(Vector3(25.2, 0.05, 0.0))
	_check(not Garden.can_shift(game, st), "can_shift must reject shifting into Yesterday marble bench")
	# C) Shift to Yesterday on open floor, then stand where Today fallen truss sits -> reject shift to Today.
	_place(Vector3(18.0, 0.05, 0.0))
	_check(_shift(st, true), "Safe vestibule shift to Yesterday failed")
	_place(Vector3(30.5, 0.05, 5.8))
	_check(not Garden.can_shift(game, st), "can_shift must reject shifting into Today fallen truss")
	# D) Standing where Today collapsed bridge wreckage sits -> reject shift to Today.
	_place(Vector3(48.5, 0.05, 0.0))
	_check(not Garden.can_shift(game, st), "can_shift must reject shifting into Today bridge wreckage")

	# =========================================================================
	# PASS 2: Traversal puzzle — plant in Yesterday, climb in Today, cross in Yesterday
	# =========================================================================
	_place(Vector3(18.0, 0.05, 0.0))
	_check(_shift(st, false), "Shift back to Today failed")

	# In Today, potting bench is charred and cutting cannot be taken.
	_place(Garden.SEED_POS + Vector3(0.0, 0.05, 0.0))
	_check(Garden.interact(game, false).contains("YESTERDAY"), "Today potting bench should hint shifting to Yesterday")
	Garden.interact(game, true)
	_check(not bool(st.get("garden_has_seed", false)), "Cannot take cutting in Today")

	# Shift to Yesterday at potting bench -> take Ironwood Cutting.
	_check(_shift(st, true), "Should safely shift to Yesterday at SEED_POS")
	_check(Garden.interact(game, false).contains("TAKE"), "Yesterday potting bench should offer Ironwood Cutting")
	Garden.interact(game, true)
	_check(bool(st.get("garden_has_seed", false)), "Taking cutting must set st.garden_has_seed = true")
	var g_seed := Garden.guide(st)
	_check(str(g_seed.text).length() <= 42 and str(g_seed.text).contains("PLANT"), "Guide should direct to plant cutting")

	# Plant cutting in Yesterday at Cistern Loam Bed.
	_place(Garden.PLANTER_POS + Vector3(0.0, 0.05, 0.0))
	_check(Garden.interact(game, false).contains("PLANT"), "Planter should offer planting with seed in Yesterday")
	Garden.interact(game, true)
	_check(bool(st.get("garden_planted", false)), "Planting must set st.garden_planted = true")
	_check((rt.past_sapling as Node3D).visible, "Yesterday sapling must appear immediately upon planting")
	_check(not (rt.today_tree as Node3D).visible, "Today Ironwood tree must stay hidden while in Yesterday")

	# Unsafe shift check: standing under Today's grown Ironwood bough in Yesterday must be rejected!
	_place(Vector3(36.8, 0.05, 7.6))
	_check(not Garden.can_shift(game, st), "can_shift must reject shifting into grown Ironwood bough")

	# Safe shift right at PLANTER_POS -> Today!
	_place(Garden.PLANTER_POS + Vector3(0.0, 0.05, 0.0))
	_check(_shift(st, false), "Must be able to shift to Today right at PLANTER_POS")
	_check((rt.today_tree as Node3D).visible, "Ancient Ironwood tree must appear in Today after planting")
	_check(not (rt.past_sapling as Node3D).visible, "Sapling must hide in Today")
	var g_climb := Garden.guide(st)
	_check(str(g_climb.text).length() <= 42 and str(g_climb.text).contains("CLIMB"), "Guide should direct to climb Ironwood")

	# Physically walk UP the grown Ironwood bough from floor (y=0) to South-East Landing (y=4.2)!
	var climb_end := await _walk(Vector3(32.0, 0.05, 7.6), Vector3(46.5, 4.2, 7.6), st, 420)
	_check(climb_end.x > 45.2 and climb_end.y >= 4.0, "Failed to climb Ironwood bough to SE Landing (ended at %s)" % climb_end)

	# In Today, center gallery bridge is collapsed (walking north from SE Landing drops off the gap).
	var gap_drop := await _walk(Vector3(48.0, 4.25, 3.6), Vector3(48.0, 4.25, -5.0), st, 120)
	_check(gap_drop.y < 3.6, "Today center bridge should be collapsed (player stayed at %s)" % gap_drop)

	# On South-East Landing, shift to Yesterday to restore the sunset catwalk bridge!
	_place(Garden.SE_LANDING_POS + Vector3(0.0, 0.05, 0.0))
	_check(_shift(st, true), "SE Landing must be safe to shift to Yesterday")
	var g_key := Garden.guide(st)
	_check(str(g_key.text).length() <= 42 and str(g_key.text).contains("LIVING KEY"), "Guide should point to Living Key")

	# Physically walk across the restored Sunset Bridge from SE Landing to NE Sanctuary!
	var bridge_end := await _walk(Vector3(48.0, 4.25, 5.5), Vector3(48.0, 4.25, -6.0), st, 320)
	_check(bridge_end.z < -5.2 and bridge_end.y >= 4.05, "Failed to cross restored Yesterday bridge (ended at %s)" % bridge_end)

	# Claim the Living Key in Yesterday -> sets st.garden_done = true!
	_place(Garden.KEY_POS + Vector3(-1.4, 0.05, 0.0))
	_check(Garden.interact(game, false).contains("LIVING KEY"), "Shrine should offer Living Key in Yesterday")
	Garden.interact(game, true)
	_check(bool(st.get("garden_done", false)), "Claiming Living Key must set st.garden_done = true")
	_check(not (rt.key_visual as Node3D).visible, "Living Key visual should hide once claimed")
	var g_done := Garden.guide(st)
	_check(str(g_done.text).length() <= 42 and str(g_done.text).contains("RETURN"), "Guide after done should direct west to hub")

	# =========================================================================
	# PASS 3: Physical shortcut — North Service Stair winch + bidirectional walk
	# =========================================================================
	_place(Garden.SHORTCUT_POS + Vector3(1.2, 0.05, 0.0))
	_check(Garden.interact(game, false).contains("SERVICE STAIR"), "Winch should offer releasing North Service Stair")
	Garden.interact(game, true)
	_check(bool(st.get("garden_shortcut", false)), "Pulling winch must set st.garden_shortcut = true")
	_check((rt.shortcut_open as Node3D).visible and not (rt.shortcut_stowed as Node3D).visible, "North Service Stair should swap to lowered state")

	# Walk DOWN the shortcut stair to ground floor (y = 0) in Yesterday.
	var stair_down := await _walk(Vector3(44.2, 4.25, -12.2), Vector3(31.5, 0.05, -12.2), st, 360)
	_check(stair_down.x < 32.5 and stair_down.y < 0.6, "Walking down North Service Stair failed (ended at %s)" % stair_down)

	# Shift to Today and walk BACK UP the shortcut stair to NE Sanctuary (y = 4.2)!
	_check(_shift(st, false), "Shift to Today at foot of North Service Stair failed")
	var stair_up := await _walk(Vector3(31.8, 0.05, -12.2), Vector3(44.8, 4.25, -12.2), st, 380)
	_check(stair_up.x > 44.0 and stair_up.y >= 4.0, "Walking up North Service Stair in Today failed (ended at %s)" % stair_up)

	# =========================================================================
	# PASS 4: Physical secret — Cold-Frame Vault (breach in Today, claim in Yesterday)
	# =========================================================================
	# In Yesterday, the north brick wall seals the vault.
	_place(Vector3(22.3, 0.05, -7.2))
	_check(_shift(st, true), "Shift to Yesterday south of vault failed")
	var blocked_vault := await _walk(Vector3(22.3, 0.05, -7.2), Vector3(22.3, 0.05, -12.2), st, 180)
	_check(blocked_vault.z > -9.2, "Yesterday brick wall should block vault entry (reached %s)" % blocked_vault)

	# Shift to Today -> walk cleanly through the fire-blown breach into the vault!
	_place(Vector3(22.3, 0.05, -7.2))
	_check(_shift(st, false), "Shift to Today south of vault failed")
	var entered_vault := await _walk(Vector3(22.3, 0.05, -7.2), Garden.SECRET_SAFE_POS + Vector3(0.0, 0.05, 0.0), st, 220)
	_check(entered_vault.z < -11.5, "Today breach should allow walking into secret vault (stopped at %s)" % entered_vault)

	# Inside vault in Today: scorched box cannot be claimed yet.
	_place(Garden.SECRET_SAFE_POS + Vector3(0.0, 0.05, 0.0))
	_check(Garden.interact(game, false).contains("YESTERDAY"), "Today vault case should hint shifting to Yesterday")
	Garden.interact(game, true)
	_check(not bool(st.get("garden_secret", false)), "Secret cannot be claimed in Today")

	# Shift to Yesterday inside the vault -> claim Keepsake & restore HP/Mana!
	game.hp = 20
	game.mana = 5.0
	_check(_shift(st, true), "Vault interior must be safe to shift to Yesterday")
	_check(Garden.interact(game, false).contains("KEEPSAKE"), "Yesterday vault should offer Gardener's Keepsake")
	Garden.interact(game, true)
	_check(bool(st.get("garden_secret", false)), "Opening keepsake must set st.garden_secret = true")
	_check(game.hp == game.max_hp and game.mana == game.max_mana, "Secret keepsake should restore full HP and mana")

	# Shift back to Today inside vault and exit cleanly (zero softlock!).
	_check(_shift(st, false), "Vault interior must shift back to Today cleanly")
	var exited_vault := await _walk(Garden.SECRET_SAFE_POS + Vector3(0.0, 0.05, 0.0), Vector3(22.3, 0.05, -7.2), st, 220)
	_check(exited_vault.z > -7.8, "Player must be able to walk back out of vault in Today (stopped at %s)" % exited_vault)

	# =========================================================================
	# PASS 5: JSON save/reload round-trip + step() animation stability
	# =========================================================================
	var saved := _json_roundtrip(st)
	var st2 := _mount(saved)
	await _frames(2)
	var rt2 := Garden.runtime(game)
	_check(not rt2.is_empty(), "Runtime metadata missing after reload")
	_check(bool(st2.get("garden_done", false)), "garden_done lost across JSON reload")
	_check(bool(st2.get("garden_planted", false)), "garden_planted lost across JSON reload")
	_check(bool(st2.get("garden_shortcut", false)), "garden_shortcut lost across JSON reload")
	_check(bool(st2.get("garden_secret", false)), "garden_secret lost across JSON reload")
	_check((rt2.today_tree as Node3D).visible, "Reloaded Today state should keep Ancient Ironwood visible")
	_check((rt2.shortcut_open as Node3D).visible, "Reloaded state should keep North Service Stair lowered")

	# Step in both eras without errors.
	for _i in 30:
		Garden.step(game, st2, TICK)
	st2["yesterday"] = true
	Garden.set_era(game, st2)
	for _i in 30:
		Garden.step(game, st2, TICK)

	if failures.is_empty():
		print("PASS: house_garden (5 passes, all traversal/era/shortcut/secret/reload checks green)")
		quit(0)
	else:
		printerr("FAILED house_garden with %d error(s)" % failures.size())
		quit(1)
