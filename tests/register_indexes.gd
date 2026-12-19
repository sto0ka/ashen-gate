extends SceneTree

## Standalone headless regression for Chapter VI — The Register (East District: The Red Indexes).
## Runs with isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/register_indexes.gd
## Tests the Red Indexes in isolation with a stub west parent gangway ending flush
## at x = 26, z = -4..4, y = 0.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Indexes = preload("res://scripts/chapters/register_indexes.gd")

const TICK := 1.0 / 60.0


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
	create_timer(120.0).timeout.connect(func() -> void:
		printerr("REGISTER INDEXES TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)

	# =========================================================================
	# PASS 1: Fresh build (minimal {} state), west entrance, both physical routes,
	#         hellish machinery, unnamed Hesk secret + bell, Governor reversal & downhill loop.
	# =========================================================================
	var st := _mount_indexes({})
	await _frames(2)

	_check(game.chapter_id == "ch6_register", "chapter_id should be ch6_register")
	_check(st.has("index_done") and not bool(st.index_done), "build() should default st.index_done to false")
	_check(st.has("bell_free") and not bool(st.bell_free), "build() should default st.bell_free to false")
	_check(game.level_root.has_meta(Indexes.META_KEY), "Runtime refs should be stored in level_root metadata")
	var idx: Dictionary = game.level_root.get_meta(Indexes.META_KEY)
	_check_no_cycles(idx, game.level_root, game, st)

	# Verify enemy IDs all start with index_* and generous resources exist!
	_check(game.enemies.size() >= 8, "Red Indexes should spawn a full combat encounter (got %d)" % game.enemies.size())
	_check_enemy_ids("initial")
	var flask_count := 0
	var mana_count := 0
	for pk: Dictionary in game.pickups:
		if str(pk.kind) == "flask":
			flask_count += 1
		elif str(pk.kind) == "mana" or str(pk.kind) == "green":
			mana_count += 1
	_check(flask_count >= 5, "District should provide generous healing flasks (got %d)" % flask_count)
	_check(mana_count >= 10, "District should provide generous blue & green mana pickups (got %d)" % mana_count)
	_check(game.fonts.size() >= 2, "District should include Alchemical Fonts for resupply (got %d)" % game.fonts.size())

	# Verify guide() works even on an empty dict and returns concise text + Vector3.
	_check_guide(Indexes.guide({}), "empty_dict")
	var g0 := Indexes.guide(st)
	_check_guide(g0, "initial")
	_check(g0.target.distance_to(Indexes.GOVERNOR_POS + Vector3.UP) < 0.5, "Initial guide() should point to East Governor")

	# 1. West entrance x = 26, z = -4..4 connects flush to parent gangway at y = 0.
	_freeze_enemies()
	for z_off: float in [-3.0, 0.0, 3.0]:
		var entered := await _walk(Vector3(22.5, 0.05, z_off), Vector3(29.5, 0.05, z_off))
		_check(entered.x > 28.8 and absf(entered.y) < 0.25, "West entrance at z=%.1f should connect flush from parent gangway (stopped at %s)" % [z_off, entered])

	Indexes.step(game, st, TICK)
	_check(game.story_flags.has("index_enter"), "Entering Red Indexes should record entry story event")

	# Compositor's routing desk interaction.
	_place(Indexes.COMPOSITOR_DESK_POS + Vector3(-1.2, 0.05, 0.4))
	_check(Indexes.interact(game, false).contains("ROUTING"), "Compositor desk should show prompt")
	Indexes.interact(game, true)
	_check(game.story_flags.has("index_compositor_desk"), "Reading compositor desk should record story event")

	# Central crossover west gate must block direct shortcut before Governor reversal.
	var blocked_center := await _walk(Vector3(31.5, 0.05, 0.0), Vector3(39.0, 0.05, 0.0))
	_check(blocked_center.x < Indexes.CROSSOVER_WEST_GATE_POS.x - 0.2, "Central crossover west gate must block passage before reversal (reached %s)" % blocked_center)

	# 2. Route 1 (South): Moving Iron Type-Blocks physically carry player across slag furnace!
	var b1: AnimatableBody3D = idx.type_block_1
	idx.block1_t = 0.0
	Indexes.step(game, st, TICK)
	var b1_x0 := b1.position.x
	_place(Vector3(b1_x0, 0.05, Indexes.TYPE_BLOCK_1_Z))
	for _i in 80: # 4.0s -> glides east across furnace to Central Island!
		Indexes.step(game, st, 0.05)
		game.player.velocity = Vector3(0.0, -0.5, 0.0)
		game.player.move_and_slide()
		await physics_frame
	_check(b1.position.x > b1_x0 + 6.5, "Type-Block 1 should glide across furnace trench (x0=%.2f x1=%.2f)" % [b1_x0, b1.position.x])
	_check(game.player.global_position.x > b1_x0 + 5.5 and absf(game.player.global_position.y) < 0.3, "Type-Block 1 should physically carry standing player to Central Island (pos=%s)" % game.player.global_position)

	# Walk from Type-Block 1 onto Central Island and onto Type-Block 2 -> Governor Hall!
	var b2: AnimatableBody3D = idx.type_block_2
	idx.block2_t = 0.0
	Indexes.step(game, st, TICK)
	await physics_frame
	var b2_x0 := b2.position.x
	_place(Vector3(b2_x0, 0.05, Indexes.TYPE_BLOCK_2_Z))
	for _i in 80:
		Indexes.step(game, st, 0.05)
		game.player.velocity = Vector3(0.0, -0.5, 0.0)
		game.player.move_and_slide()
		await physics_frame
	_check(game.player.global_position.x > b2_x0 + 4.2 and absf(game.player.global_position.y) < 0.3, "Type-Block 2 should physically carry player to Governor East Quay (x0=%.2f pos=%s)" % [b2_x0, game.player.global_position])
	var onto_gov := await _walk(game.player.global_position, Vector3(68.2, 0.05, Indexes.TYPE_BLOCK_2_Z))
	_check(onto_gov.x > 67.5, "Player should step cleanly off Type-Block 2 into Governor Hall (pos=%s)" % onto_gov)

	# Furnace Press Ram: crushes index_furnace_1, NEVER instant-kills player at 1 HP!
	game.hp = 1
	game.hurt_cooldown = 0.0
	_place(Indexes.PRESS_LANE_POS + Vector3(0.0, 0.05, 0.2))
	idx.press_t = Indexes.PRESS_STRIKE_T - 0.05
	idx.press_warned = false
	idx.press_struck = false
	for _i in 18:
		Indexes.step(game, st, 0.02)
	_check(st.dead.has("index_furnace_1"), "Furnace Press Ram should crush enemy in press lane")
	_check(game.hp >= 1, "Furnace Press Ram must NEVER instant-kill player (hp=%d)" % game.hp)
	_check(absf(game.player.global_position.z - Indexes.PRESS_LANE_POS.z) > 2.2, "Furnace Press Ram should push player safely onto island shoulder (z=%.2f)" % game.player.global_position.z)

	# Walkable Catch Grate below furnace: mild non-lethal heat + West Rescue Stair climbs back to y = 0!
	game.hp = 1
	game.hurt_cooldown = 0.0
	idx.grate_tick = 0.0
	_place(Vector3(45.0, Indexes.GRATE_Y + 0.05, 14.9))
	Indexes.step(game, st, TICK)
	_check(game.hp >= 1, "Catch grate furnace heat must NEVER instant-kill player (hp=%d)" % game.hp)
	var rescued := await _walk(Vector3(44.2, Indexes.GRATE_Y + 0.05, 14.9), Vector3(38.8, 0.05, 14.9))
	_check(rescued.x < 39.5 and absf(rescued.y) < 0.3, "West Rescue Stair should climb cleanly from catch grate back to y=0 (stopped at %s)" % rescued)

	# 3. Route 2 (North): Walk up Proofreaders' Balcony, drop Suspended Type-Rack, descend to Governor Hall!
	var balc_up := await _walk(Vector3(32.8, 0.05, -13.0), Vector3(42.2, Indexes.BALCONY_Y + 0.05, -13.0))
	_check(balc_up.x > 41.5 and absf(balc_up.y - Indexes.BALCONY_Y) < 0.35, "West Balcony Stair should climb smoothly to y=4.0 (stopped at %s)" % balc_up)

	_place(Indexes.RACK_LEVER_POS + Vector3(0.0, 0.05, -1.1))
	_check(Indexes.interact(game, false).contains("DROP IRON TYPE-RACK"), "Rack release lever should prompt on balcony")
	Indexes.interact(game, true)
	for _i in 35:
		Indexes.step(game, st, TICK)
	await _frames(2)
	_check(bool(st.get("index_rack_dropped", false)), "Pulling rack lever should mark st.index_rack_dropped = true")
	_check(st.dead.has("index_anchor_1") and st.dead.has("index_patrol_1") and st.dead.has("index_patrol_2"), "Dropping iron Type-Rack should crush the patrol squad below")
	_check((idx.aisle_grate as StaticBody3D).collision_layer == 0, "Dropping Type-Rack should spring open the East Patrol Aisle grate")
	_check(game.pickups.any(func(p: Dictionary) -> bool: return str(p.id) == "index_rack_flask"), "Dropping Type-Rack should spill bonus flask supplies")

	var balc_down := await _walk(Vector3(64.8, Indexes.BALCONY_Y + 0.05, -13.0), Vector3(74.2, 0.05, -13.0))
	_check(balc_down.x > 73.4 and absf(balc_down.y) < 0.35, "East Balcony Stair should descend cleanly into Governor Hall (stopped at %s)" % balc_down)

	# 4. Secret Hesk Vault (Backwards Letter KƧƎH, unnamed Hesk privacy, resupply & Chained Bell!)
	var blocked_secret := await _walk(Vector3(49.0, 0.05, -14.0), Vector3(49.0, 0.05, -18.5))
	_check(blocked_secret.z > -16.2, "Backwards-letter door should seal secret vault before opening (reached %s)" % blocked_secret)

	_place(Indexes.MISPRINT_GALLEY_POS + Vector3(0.0, 0.05, 1.3))
	_check(Indexes.interact(game, false).contains("MISPRINTED HESK"), "Misprinted galley should prompt")
	Indexes.interact(game, true)
	_check(game.story_flags.has("index_hesk_misprint"), "Reading misprinted Hesk galley should record story event")

	_place(Indexes.SECRET_DOOR_POS + Vector3(0.0, 0.05, 1.4))
	_check(Indexes.interact(game, false).contains("KƧƎH"), "Backwards iron sort wall should show KƧƎH prompt")
	Indexes.interact(game, true)
	for _i in 45:
		Indexes.step(game, st, TICK)
	_check(bool(st.get("index_secret_open", false)), "Pulling backwards sort should set st.index_secret_open = true")

	var in_vault := await _walk(Vector3(49.0, 0.05, -14.2), Vector3(49.0, 0.05, -18.5))
	_check(in_vault.z < -17.8, "Player should walk cleanly through opened backwards-letter doorway into Hesk vault (stopped at %s)" % in_vault)

	# Read Original Hesk Sheet (UNNAMED / default state — must NOT reveal 'PIP'!)
	game.hp = 40
	game.mana = 10
	_place(Indexes.HESK_SHEET_POS + Vector3(1.2, 0.05, 0.0))
	_check(Indexes.interact(game, false).contains("ORIGINAL HESK SHEET"), "Hesk sheet lectern should prompt")
	Indexes.interact(game, true)
	_check(bool(st.get("index_hesk_read", false)), "Reading original Hesk sheet should set st.index_hesk_read = true")
	_check(game.hp >= game.max_hp and game.mana >= game.max_mana, "Reading Hesk sheet should restore vitality & mana")
	var unnamed_body := Indexes._hesk_sheet_body(game)
	_check(unnamed_body.contains("UNNAMED") and not unnamed_body.to_upper().contains("PIP"), "Unnamed Hesk state must preserve privacy and never leak Pip's name (got '%s')" % unnamed_body)

	# Pull Chained Bell Lever -> sets bell_free = true!
	_place(Indexes.BELL_LEVER_POS + Vector3(-1.2, 0.05, 0.0))
	_check(Indexes.interact(game, false).contains("FREE THE CHAINED CATHEDRAL BELL"), "Bell release lever should prompt")
	Indexes.interact(game, true)
	for _i in 60:
		Indexes.step(game, st, TICK)
	_check(bool(st.bell_free), "Pulling bell lever should set st.bell_free = true")
	_check(not (idx.bell_chains[0] as Node3D).visible, "Freeing cathedral bell should hide restraining chains")

	# 5. Reverse the Great Red Index Governor -> index_done = true, supply train rolls west, downhill charge opens!
	var fw: Node3D = idx.gov_flyweights
	var rot_before := fw.rotation.y
	for _i in 20:
		Indexes.step(game, st, TICK)
	_check(fw.rotation.y > rot_before + 0.3, "Governor flyweights should spin forward before reversal")

	_place(Indexes.GOVERNOR_POS + Vector3(-1.5, 0.05, 0.0))
	_check(Indexes.interact(game, false).contains("REVERSE THE RED INDEX GOVERNOR"), "Governor wheel should prompt")
	Indexes.interact(game, true)
	_check(bool(st.index_done), "Reversing Governor should set st.index_done = true")
	_check_enemy_ids("after_reversal")

	var train: Node3D = idx.supply_train
	for _i in 150: # 2.5s -> supply train rolls all the way west, gates lift open, flywheel reverses!
		Indexes.step(game, st, TICK)
	await _frames(2)
	_check(train.position.x <= Indexes.TRAIN_END_X + 0.2, "Reversing Governor should roll supply train west onto Receiving Floor (x=%.2f)" % train.position.x)
	_check(float(idx.gov_speed) < -1.5, "Reversing Governor should spin machinery in reverse (speed=%.2f)" % float(idx.gov_speed))
	_check((idx.west_gate as StaticBody3D).collision_layer == 0 and (idx.east_gate as StaticBody3D).collision_layer == 0, "Reversing Governor should open both Central Crossover gates")
	_check(game.enemies.any(func(e: CharacterBody3D) -> bool: return is_instance_valid(e) and str(e.get_meta("id", "")) == "index_loop_1"), "Reversing Governor should spawn downhill loop counterattack")

	var g_done := Indexes.guide(st)
	_check_guide(g_done, "done")
	_check(g_done.target.distance_to(Indexes.ENTRY_GUIDE) < 0.5, "After reversal, guide() should point west toward parent gangway")

	# Physically walk the entire Downhill Return Loop from Governor Hall back onto West Parent Gangway!
	_freeze_enemies()
	var loop_top := await _walk(Vector3(73.2, 0.05, 0.0), Vector3(65.5, Indexes.CROSSOVER_HIGH_Y + 0.05, 0.0))
	_check(loop_top.x < 66.2 and absf(loop_top.y - Indexes.CROSSOVER_HIGH_Y) < 0.4, "East Crossover Stair should climb to downhill landing (stopped at %s)" % loop_top)
	var loop_mid := await _walk(loop_top, Vector3(48.0, 1.35, 0.0))
	_check(loop_mid.x < 49.0 and loop_mid.y > 0.8 and loop_mid.y < 2.2, "Downhill charge ramp should descend smoothly through midpoint (stopped at %s)" % loop_mid)
	var loop_out := await _walk(loop_mid, Vector3(23.5, 0.05, 0.0))
	_check(loop_out.x < 24.5 and absf(loop_out.y) < 0.3, "Downhill charge loop should carry player straight back onto parent west gangway (stopped at %s)" % loop_out)

	# =========================================================================
	# PASS 2: Superweapon stamp() shortcuts + Hesk PRIVATE (hesk_home) privacy
	#         + simultaneous ranged windup cap!
	# =========================================================================
	game.story_flags = [Hesk.PRIVATE]
	var st2 := _mount_indexes({"dead": [], "taken": [], "broken": []})
	await _frames(2)
	var idx2: Dictionary = game.level_root.get_meta(Indexes.META_KEY)
	_freeze_enemies()

	# Bridge chasm is open before stamp.
	_check(not (idx2.stamped_bridge as StaticBody3D).visible and (idx2.stamped_bridge as StaticBody3D).collision_layer == 0, "Stamped furnace bridge should not exist before stamp()")

	# Stamp Engraved Brass Platen -> locks permanent bridge across south furnace chasm!
	Indexes.stamp(game, Indexes.PLATEN_BRIDGE_POS, Vector3.UP)
	await _frames(2)
	_check(bool(st2.get("index_bridge_stamped", false)), "stamp() on Engraved Platen should set st.index_bridge_stamped = true")
	_check((idx2.stamped_bridge as StaticBody3D).collision_layer == L.LAYER_WORLD and (idx2.stamped_bridge as StaticBody3D).visible, "Stamped bridge should become solid and visible")
	var bridge_cross := await _walk(Vector3(41.2, 0.05, 18.2), Vector3(65.0, 0.05, 18.2))
	_check(bridge_cross.x > 64.2 and absf(bridge_cross.y) < 0.25, "Player should sprint straight across stamped furnace bridge (stopped at %s)" % bridge_cross)

	# Stamp Type-Rack platen -> drops rack and crushes patrol!
	Indexes.stamp(game, Indexes.RACK_STAMP_POS, Vector3.BACK)
	for _i in 35:
		Indexes.step(game, st2, TICK)
	_check(bool(st2.get("index_rack_dropped", false)) and st2.dead.has("index_anchor_1"), "stamp() on Type-Rack platen should drop rack and crush patrol")

	# Stamp Backwards-Letter Wall -> blasts open Hesk vault!
	Indexes.stamp(game, Indexes.SECRET_DOOR_POS + Vector3(0.0, 1.5, 0.0), Vector3.BACK)
	_check(bool(st2.get("index_secret_open", false)), "stamp() on backwards-letter wall should open secret Hesk vault")

	# Verify PRIVATE Hesk state preserves privacy (blank line, NEVER reveals 'PIP'!)
	var private_body := Indexes._hesk_sheet_body(game)
	_check(private_body.contains("blank") and not private_body.to_upper().contains("PIP"), "Private Hesk state (hesk_home) must never reveal Pip's name (got '%s')" % private_body)

	# Stamp floor near an index_* enemy -> launches enemy upward & staggers!
	var gov_rush: CharacterBody3D = null
	for e: CharacterBody3D in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == "index_gov_rush_1":
			gov_rush = e
			break
	_check(is_instance_valid(gov_rush), "index_gov_rush_1 should be alive for floor-stamp launch test")
	if is_instance_valid(gov_rush):
		gov_rush.velocity = Vector3.ZERO
		Indexes.stamp(game, gov_rush.global_position + Vector3(0.5, 0.0, 0.0), Vector3.UP)
		_check(gov_rush.velocity.y > 4.5 and float(gov_rush.get_meta("stagger", 0.0)) > 0.5, "Floor stamp() near index_* enemy should fling & stagger it (vy=%.2f)" % gov_rush.velocity.y)

	# Stamp Governor Reversing Platen -> reverses governor directly!
	Indexes.stamp(game, Indexes.GOVERNOR_STAMP_POS, Vector3.LEFT)
	_check(bool(st2.index_done), "stamp() on Governor Reversing Platen should reverse governor (index_done=true)")

	# Simultaneous ranged windup limiter: at most 1 index_* acolyte winding up at a time!
	var acolytes: Array[CharacterBody3D] = []
	for e: CharacterBody3D in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("kind", "")) == "acolyte":
			e.set_meta("windup", 0.45)
			acolytes.append(e)
	_check(acolytes.size() >= 2, "Should have >= 2 index_* acolytes to verify windup cap (got %d)" % acolytes.size())
	Indexes.step(game, st2, TICK)
	var still_winding := 0
	for ac: CharacterBody3D in acolytes:
		if float(ac.get_meta("windup", 0.0)) > 0.0:
			still_winding += 1
	_check(still_winding <= 1, "At most 1 index_* ranged enemy may wind up simultaneously (got %d)" % still_winding)

	# =========================================================================
	# PASS 3: Hesk PUBLIC (hesk_recorded) check + Minimal Reload Persistence!
	# =========================================================================
	game.story_flags = [Hesk.PUBLIC, Hesk.DOLL]
	var st3 := _mount_indexes({
		"dead": ["index_anchor_1", "index_gov_anchor"],
		"taken": ["index_vest_flask_n"],
		"broken": [],
		"index_done": true,
		"bell_free": true,
		"index_bridge_stamped": true,
		"index_rack_dropped": true,
	})
	await _frames(2)
	var idx3: Dictionary = game.level_root.get_meta(Indexes.META_KEY)
	_check((idx3.west_gate as StaticBody3D).collision_layer == 0 and (idx3.east_gate as StaticBody3D).collision_layer == 0, "Reload with index_done=true should keep crossover gates open")
	_check((idx3.supply_train as Node3D).position.x <= Indexes.TRAIN_END_X + 0.1, "Reload with index_done=true should place supply train at west end")
	_check((idx3.stamped_bridge as StaticBody3D).collision_layer == L.LAYER_WORLD, "Reload with index_bridge_stamped=true should keep furnace bridge solid")
	_check((idx3.secret_door as StaticBody3D).collision_layer == 0 and not (idx3.bell_chains[0] as Node3D).visible, "Reload with bell_free=true should keep vault open and bell freed")
	_check(not game.enemies.any(func(e: CharacterBody3D) -> bool: return is_instance_valid(e) and str(e.get_meta("id", "")) in ["index_anchor_1", "index_gov_anchor"]), "Dead index_* enemies must not respawn on reload")
	_check(not game.pickups.any(func(p: Dictionary) -> bool: return str(p.id) == "index_vest_flask_n"), "Taken pickups must not respawn on reload")

	var public_body := Indexes._hesk_sheet_body(game)
	_check(public_body.contains("HESK, PIP") and public_body.contains("chalk handprints"), "Public Hesk state (hesk_recorded + doll) should show Pip and chalk handprints (got '%s')" % public_body)

	# Clean shutdown.
	game.audio_3d.stop_all()
	await _frames(4)
	game.free()
	await process_frame

	if not failures.is_empty():
		for msg: String in failures:
			printerr("REGISTER INDEXES FAIL: ", msg)
		quit(1)
		return
	print("REGISTER INDEXES PASS: west entrance (x26 z±4), South Furnace moving Type-Blocks & press/catch-grates, North Proofreaders' Balcony & Type-Rack crush, secret backwards-letter Hesk sheet (all 3 privacy states) & bell_free, Governor reversal (index_done), downhill return loop, stamp() shortcuts, ranged windup cap, index_* IDs, and reload persistence")
	quit()


func _mount_indexes(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.level_root.free()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.level_root.set_meta("chapter_id", "ch6_register")
	game.add_child(game.level_root)
	game.chapter_id = "ch6_register"
	game.level_states["ch6_register"] = state.duplicate(true)
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.shootable_targets.clear()
	game.voltaic_conduits.clear()
	game.fonts.clear()
	game.inscriptions.clear()
	game.npc_nodes.clear()
	game.wet_zones.clear()
	game.held_body = null
	game.hp = game.max_hp
	game.mana = game.max_mana
	game.green_mana = game.max_mana

	# Stub parent gangway ending flush at x = 26, z = -4..4, y = 0.
	L.slab(game.level_root, "stub_parent_gangway", Rect2(18.0, -4.0, 8.0, 8.0), 0.0, game.mats.stone, 0.8)

	var st: Dictionary = game._state()
	Indexes.build(game, game.level_root, st)
	_place(Vector3(22.5, 0.05, 0.0))
	return st


func _check_enemy_ids(tag: String) -> void:
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v):
			var eid := str((e_v as Node).get_meta("id", ""))
			_check(eid.begins_with("index_"), "Enemy ID in %s must start with index_* (got '%s')" % [tag, eid])


func _check_guide(g: Dictionary, tag: String) -> void:
	_check(g.has("text") and g.has("target"), "guide(%s) must include text and target" % tag)
	var txt := str(g.get("text", ""))
	_check(txt.length() > 0 and txt.length() <= 42, "guide(%s) text length must be 1..42 (got %d: '%s')" % [tag, txt.length(), txt])
	_check(g.get("target") is Vector3, "guide(%s) target must be Vector3" % tag)


func _check_no_cycles(idx: Dictionary, root_node: Node3D, g: Node, st: Dictionary) -> void:
	for k: Variant in idx.keys():
		var v: Variant = idx[k]
		_check(not is_same(v, root_node) and not is_same(v, g) and not is_same(v, st), "idx[%s] must not create a reference cycle" % str(k))
		if v is Array:
			for item: Variant in (v as Array):
				_check(not is_same(item, root_node) and not is_same(item, g) and not is_same(item, st), "idx[%s] element must not reference root/game/st" % str(k))


func _freeze_enemies() -> void:
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v):
			(e_v as Node).set_physics_process(false)


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _walk(from_pos: Vector3, target: Vector3) -> Vector3:
	_place(from_pos)
	var player: CharacterBody3D = game.player
	for _tick in 520:
		await physics_frame
		var offset := target - player.global_position
		offset.y = 0.0
		if offset.length() < 0.22:
			break
		player.velocity = offset.normalized() * 5.6 + Vector3.UP * (-0.5 if player.is_on_floor() else player.velocity.y - 0.32)
		player.move_and_slide()
	return player.global_position


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
