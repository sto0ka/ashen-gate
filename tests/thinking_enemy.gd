extends SceneTree

## Headless integration suite for the "thinking enemy" layer.
## Exercises the real game scene, stock non-boss enemies spawned through
## game._enemy(), and the real EnemyAI.update_all() loop over fixed 60 Hz
## physics frames on an isolated flat arena.

const AI = preload("res://scripts/enemy_ai.gd")
const ElementalComponent = preload("res://scripts/elemental.gd")
const LevelBuilder = preload("res://scripts/level_builder.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")
const Smoke = preload("res://tests/smoke.gd")

const DT := 1.0 / 60.0
const EXPECTED_ROLES := {
	"shrieker": "rushdown",
	"executioner": "guard",
	"acolyte": "flanker",
	"stalker": "ambusher",
	"ash_sentinel": "denial",
}
const KNOWN_MELEE_ATTACKS := ["melee", "lunge", "shield_charge", "cinder_nova", "tolling_wave"]
const KNOWN_RANGED_ATTACKS := ["cast", "cinder_lob", "sonic_volley", "boss_triple"]

var game
var failures: Array[String] = []
var alerts: Array[Dictionary] = []
var spawn_positions: Dictionary = {}
var serial := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 60
	create_timer(120.0).timeout.connect(func() -> void:
		printerr("THINKING ENEMY TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		printerr("FAIL: ", msg)


# =============================================================================
# Harness
# =============================================================================

func _reset_arena() -> Node3D:
	for e in game.enemies.duplicate():
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			e.free()
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.npc_nodes.clear()
	game.pickups.clear()
	game.noise_events.clear()
	game.torches.clear()
	game.crypt_torches.clear()
	game.active_fire_patches.clear()
	game.active_shockwaves.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	if is_instance_valid(game.level_root):
		game.level_root.free()
	var root := Node3D.new()
	root.name = "ThinkingTestRoot"
	game.add_child(root)
	game.level_root = root
	# Open flat arena: 80 x 80 m at y = 0 with no obstacles or holes.
	LevelBuilder.slab(root, "thinking_arena_floor", Rect2(-40.0, -40.0, 80.0, 80.0), 0.0, game.mats.floor)
	spawn_positions.clear()
	return root


func _prep_player(hp: int = 1000) -> void:
	game.player.global_position = Vector3(0.0, 0.1, 0.0)
	game.player.velocity = Vector3.ZERO
	game.camera.rotation = Vector3.ZERO
	game.hp = hp
	game.mana = game.max_mana
	game.hurt_cooldown = 0.0
	game.parry_window = 0.0
	game.parry_active_timer = 0.0
	game.parry_cooldown = 0.0
	game.hitstop_time = 0.0


func _step() -> void:
	await physics_frame
	# Mirror the non-AI timers that main._physics_process normally ticks, since
	# main's physics process is disabled in this harness.
	game.hurt_cooldown = maxf(0.0, float(game.hurt_cooldown) - DT)
	game.parry_window = maxf(0.0, float(game.parry_window) - DT)
	game.parry_active_timer = maxf(0.0, float(game.parry_active_timer) - DT)
	game.parry_cooldown = maxf(0.0, float(game.parry_cooldown) - DT)
	game.hitstop_time = 0.0
	game.elapsed += DT
	AI.update_all(game, DT)
	PhysicsSandbox.tick_noises(game.noise_events, DT)


func _tick(frames: int) -> void:
	for _i in frames:
		await _step()


func _find_enemy(enemy_id: String) -> CharacterBody3D:
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == enemy_id:
			return e
	return null


func _spawn(kind: String, pos: Vector3) -> CharacterBody3D:
	serial += 1
	var enemy_id := "te_%s_%d" % [kind, serial]
	game._enemy(pos, false, enemy_id, false, kind)
	var enemy := _find_enemy(enemy_id)
	if enemy != null:
		spawn_positions[enemy_id] = pos
	return enemy


func _ring_pos(radius: float, angle_deg: float) -> Vector3:
	var a := deg_to_rad(angle_deg)
	return Vector3(cos(a) * radius, 0.05, sin(a) * radius)


func _make_ready(enemies: Array) -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.set_meta("attack", 0.0)


func _is_frozen(enemy: CharacterBody3D) -> bool:
	if not is_instance_valid(enemy) or not enemy.has_meta("elemental"):
		return false
	var elem = enemy.get_meta("elemental")
	return is_instance_valid(elem) and elem is ElementalComponent and elem.is_solid_frozen()


func _has_active_windup(enemy: CharacterBody3D) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not game.enemies.has(enemy):
		return false
	var pending := str(enemy.get_meta("pending", ""))
	var windup := float(enemy.get_meta("windup", 0.0))
	return not pending.is_empty() and windup > 0.0 and not _is_frozen(enemy) \
		and float(enemy.get_meta("stagger", 0.0)) <= 0.0


func _is_ranged_attack(attack: String) -> bool:
	if attack in KNOWN_RANGED_ATTACKS:
		return true
	if attack in KNOWN_MELEE_ATTACKS:
		return false
	var a := attack.to_lower()
	for token in ["cast", "lob", "volley", "bolt", "shot", "orb", "spit", "missile", "arrow", "ball", "spell", "hex"]:
		if a.contains(token):
			return true
	return false


func _on_enemy_alerted(id: String, pos: Vector3) -> void:
	var enemy_pos := Vector3.INF
	var enemy := _find_enemy(id)
	if is_instance_valid(enemy):
		enemy_pos = enemy.global_position
	alerts.append({
		"id": id,
		"pos": pos,
		"enemy_pos": enemy_pos,
		"player_pos": game.player.global_position,
		"t": float(game.elapsed),
	})


func _new_stats() -> Dictionary:
	return {
		"frames": 0,
		"melee_violations": [],
		"ranged_violations": [],
		"max_melee": 0,
		"max_ranged": 0,
		"started": {},
		"released": {},
		"pending_seen": {},
		"melee_damage_events": 0,
		"ranged_bolt_events": 0,
		"shockwave_events": 0,
		"rush_events": 0,
	}


func _new_prev() -> Dictionary:
	return {"hp": int(game.hp), "bolts": game.enemy_bolts.size(), "waves": game.active_shockwaves.size(), "rushes": 0}


func _observe(enemies: Array, stats: Dictionary, prev: Dictionary, gprev: Dictionary) -> void:
	var melee_now: Array[String] = []
	var ranged_now: Array[String] = []
	for e in enemies:
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		var sid: int = int(e.get_instance_id())
		var pending := str(e.get_meta("pending", ""))
		var windup := float(e.get_meta("windup", 0.0))
		var frozen := _is_frozen(e)
		var stagger := float(e.get_meta("stagger", 0.0))
		var active: bool = not pending.is_empty() and windup > 0.0 and not frozen and stagger <= 0.0 and game.enemies.has(e)
		if active:
			if _is_ranged_attack(pending):
				ranged_now.append("%s:%s" % [str(e.get_meta("id", "")), pending])
			else:
				melee_now.append("%s:%s" % [str(e.get_meta("id", "")), pending])
			stats.pending_seen[pending] = int(stats.pending_seen.get(pending, 0)) + 1
		var prev_entry: Dictionary = prev.get(sid, {"pending": "", "windup": 0.0})
		var pp := str(prev_entry.pending)
		var pw := float(prev_entry.windup)
		if pp.is_empty() and not pending.is_empty() and windup > 0.0 and game.enemies.has(e):
			stats.started[pending] = int(stats.started.get(pending, 0)) + 1
		if not pp.is_empty() and pw > 0.0 and (pending.is_empty() or windup <= 0.0):
			# A transition out of an active windup while not frozen/staggered is
			# a release; interruption paths are excluded and checked separately.
			if not frozen and stagger <= 0.0 and game.enemies.has(e):
				stats.released[pp] = int(stats.released.get(pp, 0)) + 1
		prev[sid] = {"pending": pending, "windup": windup}

	stats.max_melee = maxi(int(stats.max_melee), melee_now.size())
	stats.max_ranged = maxi(int(stats.max_ranged), ranged_now.size())
	if melee_now.size() > 1 and stats.melee_violations.size() < 5:
		stats.melee_violations.append("f%d [%s]" % [int(stats.frames), ", ".join(melee_now)])
	if ranged_now.size() > 1 and stats.ranged_violations.size() < 5:
		stats.ranged_violations.append("f%d [%s]" % [int(stats.frames), ", ".join(ranged_now)])

	var hp_now := int(game.hp)
	if hp_now < int(gprev.hp):
		stats.melee_damage_events = int(stats.melee_damage_events) + 1
	var bolts_now: int = int(game.enemy_bolts.size())
	if bolts_now > int(gprev.bolts):
		stats.ranged_bolt_events = int(stats.ranged_bolt_events) + (bolts_now - int(gprev.bolts))
	var waves_now: int = int(game.active_shockwaves.size())
	if waves_now > int(gprev.waves):
		stats.shockwave_events = int(stats.shockwave_events) + (waves_now - int(gprev.waves))
	var rushes := 0
	for e in enemies:
		if is_instance_valid(e) and not e.is_queued_for_deletion() and float(e.get_meta("rush_timer", 0.0)) > 0.0:
			rushes += 1
	if rushes > int(gprev.rushes):
		stats.rush_events = int(stats.rush_events) + (rushes - int(gprev.rushes))
	gprev.hp = hp_now
	gprev.bolts = bolts_now
	gprev.waves = waves_now
	gprev.rushes = rushes
	stats.frames = int(stats.frames) + 1


func _find_active_windup(enemies: Array, want_ranged: bool, min_windup: float = 0.0) -> CharacterBody3D:
	for e in enemies:
		if not _has_active_windup(e):
			continue
		var pending := str(e.get_meta("pending", ""))
		if _is_ranged_attack(pending) != want_ranged:
			continue
		if float(e.get_meta("windup", 0.0)) >= min_windup:
			return e
	return null


func _wait_for_windup(enemies: Array, want_ranged: bool, min_windup: float, max_frames: int,
		stats: Dictionary, prev: Dictionary, gprev: Dictionary) -> CharacterBody3D:
	for _i in max_frames:
		await _step()
		_observe(enemies, stats, prev, gprev)
		var holder := _find_active_windup(enemies, want_ranged, min_windup)
		if holder != null:
			return holder
	return null


func _released_total(stats: Dictionary, ranged: bool) -> int:
	var total := 0
	var released: Dictionary = stats.released
	for attack in released:
		if _is_ranged_attack(str(attack)) == ranged:
			total += int(released[attack])
	return total


func _summarize_stats(stats: Dictionary) -> String:
	return "frames=%d max_melee=%d max_ranged=%d started=%s released=%s damage=%d bolts=%d waves=%d" % [
		int(stats.frames), int(stats.max_melee), int(stats.max_ranged),
		str(stats.started), str(stats.released),
		int(stats.melee_damage_events), int(stats.ranged_bolt_events), int(stats.shockwave_events),
	]


# =============================================================================
# Suite
# =============================================================================

func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	Smoke.TestAudio.install(game)
	for _i in 4:
		await process_frame
	game.set_physics_process(false)
	game.depth_bus.enemy_alerted.connect(_on_enemy_alerted)

	await _test_role_meta_at_spawn()
	await _test_regroup_and_senses()
	await _test_slot_bounds_alerts_and_releases()
	await _test_freeze_interrupts_windup_and_frees_slot()
	await _test_stagger_interrupts_windup_and_frees_slot()
	await _test_death_and_reset_free_slots()

	game.audio_3d.stop_all()
	for _i in 6:
		await process_frame
	game.free()
	for _i in 3:
		await process_frame
	if not failures.is_empty():
		printerr("THINKING ENEMY FAILED (%d): %s" % [failures.size(), str(failures)])
		quit(1)
		return
	print("THINKING ENEMY PASS: role meta at spawn, local attack slot bounds, released attacks, enemy_alerted cues, freeze/stagger windup interruption, death/reset slot release")
	quit()


func _test_role_meta_at_spawn() -> void:
	_reset_arena()
	_prep_player()
	var spawn_specs := [
		["shrieker", Vector3(-8.0, 0.05, 0.0)],
		["executioner", Vector3(-4.0, 0.05, 4.0)],
		["acolyte", Vector3(0.0, 0.05, 8.0)],
		["stalker", Vector3(4.0, 0.05, 4.0)],
		["ash_sentinel", Vector3(8.0, 0.05, 0.0)],
	]
	for spec in spawn_specs:
		var kind: String = spec[0]
		var enemy := _spawn(kind, spec[1])
		_check(is_instance_valid(enemy), "Failed to spawn stock %s enemy" % kind)
		if enemy == null:
			continue
		var expected: String = EXPECTED_ROLES[kind]
		_check(enemy.has_meta("role"), "%s spawned without role meta" % kind)
		var got := str(enemy.get_meta("role", "")).to_lower()
		_check(got == expected, "%s role meta at spawn expected '%s', got '%s'" % [kind, expected, got])
	await physics_frame


func _test_slot_bounds_alerts_and_releases() -> void:
	_reset_arena()
	_prep_player()
	alerts.clear()
	var group: Array = []
	# Compact one-group formation: everything starts within ~7 m of the player
	# and within a few metres of at least one other attacker of its slot class.
	var layout := [
		["shrieker", _ring_pos(2.2, 0.0)],
		["shrieker", _ring_pos(2.2, 120.0)],
		["shrieker", _ring_pos(2.2, 240.0)],
		["stalker", _ring_pos(3.0, 60.0)],
		["executioner", _ring_pos(3.5, 30.0)],
		["acolyte", _ring_pos(5.8, 20.0)],
		["acolyte", _ring_pos(5.8, 50.0)],
		["ash_sentinel", _ring_pos(7.0, 35.0)],
	]
	for entry in layout:
		var enemy := _spawn(entry[0], entry[1])
		_check(is_instance_valid(enemy), "Failed to spawn cluster %s" % entry[0])
		if enemy != null:
			group.append(enemy)
	var stats := _new_stats()
	var prev := {}
	var gprev := _new_prev()

	for _i in 720:
		await _step()
		_observe(group, stats, prev, gprev)

	var diag := _summarize_stats(stats)
	_check(stats.melee_violations.is_empty(), "Local melee slot exceeded 1 concurrent windup (%s): %s" % [diag, str(stats.melee_violations)])
	_check(stats.ranged_violations.is_empty(), "Local ranged slot exceeded 1 concurrent windup (%s): %s" % [diag, str(stats.ranged_violations)])
	_check(int(stats.max_melee) >= 1, "No melee windup ever observed in mixed cluster (%s)" % diag)
	_check(int(stats.max_ranged) >= 1, "No ranged windup ever observed in mixed cluster (%s)" % diag)
	_check(int(stats.max_melee) <= 1 and int(stats.max_ranged) <= 1, "Slot bounds violated in mixed cluster (%s)" % diag)
	_check(_released_total(stats, false) > 0, "No meaningful melee attack was released after windup (%s)" % diag)
	_check(_released_total(stats, true) > 0, "No meaningful ranged attack was released after windup (%s)" % diag)
	_check(int(stats.melee_damage_events) > 0, "Melee attacks never landed damage on player (%s)" % diag)
	_check(int(stats.ranged_bolt_events) > 0, "Ranged attacks never produced enemy projectiles (%s)" % diag)

	# Alert cues through the depth event bus.
	var alerted_ids := {}
	for alert in alerts:
		alerted_ids[str(alert["id"])] = true
	for e in group:
		var enemy_id := str(e.get_meta("id", ""))
		_check(alerted_ids.has(enemy_id), "depth_bus.enemy_alerted not emitted for %s (%s)" % [enemy_id, e.get_meta("kind")])
	var bad_positions: Array[String] = []
	for alert in alerts:
		var signal_pos: Vector3 = alert["pos"]
		var enemy_pos: Vector3 = alert["enemy_pos"]
		if not enemy_pos.is_finite():
			enemy_pos = spawn_positions.get(str(alert["id"]), Vector3.ZERO)
		var player_pos: Vector3 = alert["player_pos"]
		var near_enemy := signal_pos.distance_to(enemy_pos)
		var near_player := signal_pos.distance_to(player_pos)
		if not signal_pos.is_finite() or minf(near_enemy, near_player) > 4.5:
			bad_positions.append("%s pos=%s enemy=%s player=%s" % [str(alert["id"]), str(signal_pos), str(enemy_pos), str(player_pos)])
	_check(bad_positions.is_empty(), "enemy_alerted carried invalid position payloads: %s" % str(bad_positions.slice(0, 3)))
	for e in group:
		if is_instance_valid(e):
			e.free()
	game.enemies.clear()
	await physics_frame


func _test_freeze_interrupts_windup_and_frees_slot() -> void:
	_reset_arena()
	_prep_player()
	var group: Array = []
	for angle in [0.0, 120.0, 240.0]:
		var enemy := _spawn("acolyte", _ring_pos(7.0, angle))
		_check(is_instance_valid(enemy), "Failed to spawn acolyte for freeze test")
		if enemy != null:
			group.append(enemy)
	_check(group.size() == 3, "Freeze test expected 3 acolytes, got %d" % group.size())
	if group.size() < 3:
		return
	_make_ready(group)
	var stats := _new_stats()
	var prev := {}
	var gprev := _new_prev()
	var holder := await _wait_for_windup(group, true, 0.15, 120, stats, prev, gprev)
	_check(holder != null, "Acolyte group never started a ranged windup before freeze test")
	if holder == null:
		return
	_check(int(stats.max_ranged) <= 1, "Multiple ranged windups active at freeze start (%s)" % _summarize_stats(stats))

	var hp_before := int(game.hp)
	var bolts_before: int = int(game.enemy_bolts.size())
	var waves_before: int = int(game.active_shockwaves.size())
	var elem: ElementalComponent = holder.get_meta("elemental")
	elem.apply_frost(2.5, true)
	_check(elem.is_solid_frozen(), "apply_frost(low_hp_freeze=true) did not solid-freeze acolyte")

	var cancelled := false
	for _i in 8:
		await _step()
		_observe(group, stats, prev, gprev)
		if str(holder.get_meta("pending", "")) == "" and float(holder.get_meta("windup", 0.0)) <= 0.0:
			cancelled = true
			break
	_check(cancelled, "Freeze did not interrupt/cancel the acolyte windup (pending='%s' windup=%.3f)" % [
		str(holder.get_meta("pending", "")), float(holder.get_meta("windup", 0.0))])
	_check(game.enemy_bolts.size() == bolts_before, "Frozen windup holder still released a ranged attack")
	_check(int(game.hp) == hp_before and game.active_shockwaves.size() == waves_before, "Frozen windup holder caused unrelated effect")

	# While the holder stays frozen, an ally must be able to take the freed slot
	# and actually release an attack.
	var released_before := _released_total(stats, true)
	var ally_started := false
	var ally_released := false
	var holder_reactivated := false
	var thawed_early := false
	for _i in 60:
		await _step()
		_observe(group, stats, prev, gprev)
		if not elem.is_solid_frozen():
			thawed_early = true
		if _has_active_windup(holder) or str(holder.get_meta("pending", "")) != "" or float(holder.get_meta("windup", 0.0)) > 0.0:
			holder_reactivated = true
		var active_ranged := _find_active_windup(group, true, 0.0)
		if active_ranged != null and active_ranged != holder:
			ally_started = true
			break
	_check(not thawed_early, "Acolyte thawed earlier than expected during slot-reuse window")
	_check(ally_started, "Freezing the ranged slot holder did not let an ally start a ranged windup")
	if ally_started:
		for _i in 45:
			await _step()
			_observe(group, stats, prev, gprev)
			if not elem.is_solid_frozen():
				thawed_early = true
			if _has_active_windup(holder) or str(holder.get_meta("pending", "")) != "" or float(holder.get_meta("windup", 0.0)) > 0.0:
				holder_reactivated = true
			if _released_total(stats, true) > released_before:
				ally_released = true
				break
	_check(not thawed_early, "Acolyte thawed before ally finished the freed-slot attack")
	_check(not holder_reactivated, "Frozen acolyte windup resurrected while frozen (pending='%s' windup=%.3f)" % [
		str(holder.get_meta("pending", "")), float(holder.get_meta("windup", 0.0))])
	_check(ally_released, "Ally took the freed ranged slot during freeze but never released an attack")
	_check(_released_total(stats, true) > released_before, "No ranged release occurred while slot holder was frozen")

	# After thawing, the previously frozen enemy must rejoin the rotation.
	var thawed := false
	var holder_attacked_again := false
	for _i in 420:
		await _step()
		_observe(group, stats, prev, gprev)
		if not elem.is_solid_frozen():
			thawed = true
		if thawed and _find_active_windup(group, true, 0.0) == holder:
			holder_attacked_again = true
			break
	_check(thawed, "Acolyte never thawed after frost expired")
	_check(holder_attacked_again, "Acolyte never attacked again after freeze thawed")
	_check(stats.ranged_violations.is_empty(), "Ranged slot violated across freeze test: %s" % str(stats.ranged_violations))
	for e in group:
		if is_instance_valid(e):
			e.free()
	game.enemies.clear()
	await physics_frame


func _test_stagger_interrupts_windup_and_frees_slot() -> void:
	_reset_arena()
	_prep_player()
	var group: Array = []
	for angle in [0.0, 120.0, 240.0]:
		var enemy := _spawn("shrieker", _ring_pos(2.2, angle))
		_check(is_instance_valid(enemy), "Failed to spawn shrieker for stagger test")
		if enemy != null:
			group.append(enemy)
	_check(group.size() == 3, "Stagger test expected 3 shriekers, got %d" % group.size())
	if group.size() < 3:
		return
	_make_ready(group)
	var stats := _new_stats()
	var prev := {}
	var gprev := _new_prev()
	var holder := await _wait_for_windup(group, false, 0.12, 120, stats, prev, gprev)
	_check(holder != null, "Shrieker group never started a melee windup before stagger test")
	if holder == null:
		return
	_check(int(stats.max_melee) <= 1, "Multiple melee windups active at stagger start (%s)" % _summarize_stats(stats))

	var hp_before := int(game.hp)
	var bolts_before: int = int(game.enemy_bolts.size())
	holder.set_meta("stagger", 1.8)
	var cancelled := false
	for _i in 8:
		await _step()
		_observe(group, stats, prev, gprev)
		if str(holder.get_meta("pending", "")) == "" and float(holder.get_meta("windup", 0.0)) <= 0.0:
			cancelled = true
			break
	_check(cancelled, "Stagger did not interrupt/cancel the shrieker windup (pending='%s' windup=%.3f)" % [
		str(holder.get_meta("pending", "")), float(holder.get_meta("windup", 0.0))])
	_check(int(game.hp) == hp_before, "Staggered windup holder still dealt melee damage")
	_check(game.enemy_bolts.size() == bolts_before, "Staggered shrieker produced unexpected ranged effect")

	var released_before := _released_total(stats, false)
	var stagger_before := float(holder.get_meta("stagger", 0.0))
	var ally_started := false
	var ally_released := false
	var hit_after := false
	var holder_reactivated := false
	for _i in 75:
		await _step()
		_observe(group, stats, prev, gprev)
		if _has_active_windup(holder) or float(holder.get_meta("stagger", 0.0)) <= 0.0:
			holder_reactivated = true
		var ally := _find_active_windup(group, false, 0.0)
		if ally != null and ally != holder:
			ally_started = true
		if ally_started and _released_total(stats, false) > released_before:
			ally_released = true
		if ally_released and int(game.hp) < hp_before:
			hit_after = true
			break
	_check(ally_started, "Staggering the melee slot holder did not let an ally start a melee windup")
	_check(ally_released, "Ally took the freed melee slot during stagger but never released an attack")
	_check(hit_after, "Ally melee release during stagger did not land meaningful damage")
	_check(not holder_reactivated, "Staggered shrieker reactivated/regained a windup while still staggered")
	_check(float(holder.get_meta("stagger", 0.0)) > 0.0 and float(holder.get_meta("stagger", 0.0)) < stagger_before,
		"Stagger timer did not progress while ally used the slot")
	_check(str(holder.get_meta("pending", "")) == "" and float(holder.get_meta("windup", 0.0)) <= 0.0,
		"Staggered shrieker regained a windup while still staggered")

	# Once stagger ends, the holder must be able to attack again.
	var holder_attacked_again := false
	for _i in 300:
		await _step()
		_observe(group, stats, prev, gprev)
		if float(holder.get_meta("stagger", 0.0)) <= 0.0 and _find_active_windup(group, false, 0.0) == holder:
			holder_attacked_again = true
			break
	_check(holder_attacked_again, "Shrieker never attacked again after stagger expired")
	_check(stats.melee_violations.is_empty(), "Melee slot violated across stagger test: %s" % str(stats.melee_violations))
	for e in group:
		if is_instance_valid(e):
			e.free()
	game.enemies.clear()
	await physics_frame


func _test_death_and_reset_free_slots() -> void:
	_reset_arena()
	_prep_player()
	var pair: Array = []
	for angle in [0.0, 180.0]:
		var enemy := _spawn("shrieker", _ring_pos(2.2, angle))
		_check(is_instance_valid(enemy), "Failed to spawn shrieker for death test")
		if enemy != null:
			pair.append(enemy)
	_check(pair.size() == 2, "Death test expected 2 shriekers, got %d" % pair.size())
	if pair.size() < 2:
		return
	_make_ready(pair)
	var stats := _new_stats()
	var prev := {}
	var gprev := _new_prev()
	var holder := await _wait_for_windup(pair, false, 0.12, 120, stats, prev, gprev)
	_check(holder != null, "Shrieker pair never started a windup before death test")
	if holder == null:
		return
	var survivor: CharacterBody3D = pair[1] if pair[0] == holder else pair[0]
	var holder_id := str(holder.get_meta("id", ""))
	var hp_before := int(game.hp)
	game._damage_enemy(holder, 9999)
	_check(not game.enemies.has(holder), "Killed slot holder remained in game.enemies")
	_check(int(holder.get_meta("hp", 0)) <= 0, "Killed slot holder kept positive HP")
	_check(str(holder.get_meta("pending", "")) == "" or not _has_active_windup(holder), "Dead holder still counted as active windup")

	var alive_group: Array = [survivor]
	var released_before := _released_total(stats, false)
	var survivor_started := false
	var survivor_released := false
	var hit_after := false
	for _i in 90:
		await _step()
		_observe(alive_group, stats, prev, gprev)
		if _find_active_windup(alive_group, false, 0.0) == survivor:
			survivor_started = true
		if survivor_started and _released_total(stats, false) > released_before:
			survivor_released = true
		if survivor_released and int(game.hp) < hp_before:
			hit_after = true
			break
	_check(survivor_started, "Killing the melee slot holder did not free the slot for survivor %s (holder %s)" % [str(survivor.get_meta("id", "")), holder_id])
	_check(survivor_released, "Survivor started after holder death but never released an attack")
	_check(hit_after, "Survivor's post-death release did not land meaningful damage")
	_check(stats.melee_violations.is_empty(), "Melee slot violated after holder death: %s" % str(stats.melee_violations))

	# Reset while a slot is actively occupied: build another ready attacker and
	# reset the arena mid-windup, then verify a fresh pair can use the slot.
	var extra := _spawn("shrieker", _ring_pos(2.2, 90.0))
	_check(is_instance_valid(extra), "Failed to spawn extra shrieker before reset")
	if extra != null:
		extra.set_meta("attack", 0.0)
		var reset_group: Array = [survivor, extra]
		var reset_prev := {}
		var reset_stats := _new_stats()
		var reset_gprev := _new_prev()
		for e in reset_group:
			if is_instance_valid(e):
				reset_prev[e.get_instance_id()] = {"pending": str(e.get_meta("pending", "")), "windup": float(e.get_meta("windup", 0.0))}
		var active_before_reset := await _wait_for_windup(reset_group, false, 0.0, 150, reset_stats, reset_prev, reset_gprev)
		_check(active_before_reset != null, "No active windup present immediately before arena reset")
	_reset_arena()
	_prep_player()
	_check(game.enemies.is_empty(), "Arena reset left stale enemies in game.enemies")

	var fresh: Array = []
	for angle in [0.0, 180.0]:
		var enemy := _spawn("shrieker", _ring_pos(2.2, angle))
		_check(is_instance_valid(enemy), "Failed to spawn fresh shrieker after reset")
		if enemy != null:
			fresh.append(enemy)
	_check(fresh.size() == 2, "Reset test expected 2 fresh shriekers, got %d" % fresh.size())
	if fresh.size() < 2:
		return
	_make_ready(fresh)
	var fresh_stats := _new_stats()
	var fresh_prev := {}
	for e in fresh:
		fresh_prev[e.get_instance_id()] = {"pending": str(e.get_meta("pending", "")), "windup": float(e.get_meta("windup", 0.0))}
	var fresh_gprev := _new_prev()
	for _i in 180:
		await _step()
		_observe(fresh, fresh_stats, fresh_prev, fresh_gprev)
	var fresh_diag := _summarize_stats(fresh_stats)
	_check(_released_total(fresh_stats, false) > 0, "Fresh group after reset never released a melee attack (%s)" % fresh_diag)
	_check(int(fresh_stats.melee_damage_events) > 0, "Fresh group after reset never landed melee damage (%s)" % fresh_diag)
	_check(fresh_stats.melee_violations.is_empty(), "Melee slot violated after reset: %s" % str(fresh_stats.melee_violations))
	_check(int(fresh_stats.max_melee) <= 1, "Melee slot bound exceeded after reset (%s)" % fresh_diag)

func _test_regroup_and_senses() -> void:
	_reset_arena()
	_prep_player()
	alerts.clear()
	var hunter := _spawn("stalker", Vector3(12, .05, 0))
	await _tick(8)
	_check(alerts.is_empty(), "silent distant player does not trigger a stalker alert")
	game.player.position = hunter.position + Vector3.LEFT * 4
	await _tick(3)
	_check(alerts.size() == 1, "stalker alerts within sensing range")
	game.player.position = Vector3.ZERO
	await _tick(3)
	game.player.position = hunter.position + Vector3.LEFT * 4
	await _tick(3)
	_check(alerts.size() == 1, "brief loss of contact does not repeat the alert")

	_reset_arena()
	_prep_player()
	var runner := _spawn("shrieker", Vector3(3, .05, 0))
	runner.set_meta("hp", 10)
	await _tick(12)
	_check(runner.get_meta("tactical_mode") == "retreat", "wounded attacker breaks off")
	await _tick(160)
	_check(runner.get_meta("tactical_mode") != "retreat", "wounded attacker regroups")
	game.player.position = runner.position + Vector3.LEFT * 2
	await _tick(6)
	_check(_has_active_windup(runner), "regrouped attacker can attack again")

	_reset_arena()
	_prep_player()
	game._enemy(Vector3(2, .05, 0), false, "test_warden", true, "warden")
	var warden := _find_enemy("test_warden")
	warden.set_meta("windup", .5)
	warden.set_meta("pending", "boss_triple")
	warden.get_meta("elemental").apply_frost(1.0, true)
	await _tick(3)
	_check(warden.get_meta("pending") == "boss_triple" and warden.get_meta("windup") == .5,
		"ordinary interruption rules leave a paused Warden attack intact")
