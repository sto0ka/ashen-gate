extends RefCounted

## Chapter IV — Autonomous hub encounters & Grey Tide lift management.
##
## Spawns rival Watch (sound-driven) and Scavenger (light-wary) patrols around
## the Inverted Quay central hub and cross bridges, lets them patrol and
## skirmish autonomously with fair telegraphs, and manages Grey Tide lifting
## for staggered or Repulsed enemies (never the player, never quest enemies,
## and never killing bystanders for free).

const CombatSystems = preload("res://scripts/combat_systems.gd")
const ElementalComponent = preload("res://scripts/elemental.gd")
const Meshes3D = preload("res://scripts/meshes_3d.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")
const Visuals = preload("res://scripts/visuals.gd")
const AIBlackboard = preload("res://scripts/depth/ai_blackboard.gd")

const META_KEY := &"hollow_patrols"
const LAYER_WORLD := CombatSystems.LAYER_WORLD
const LAYER_ENEMY := CombatSystems.LAYER_ENEMY
const GRAVITY := 18.0
const SEPARATION_RADIUS := 2.15

# Watch stalker tactical deepening (Slice 1) tuning, authored in data/depth/watch.json.
const WATCH_CFG_PATH := "res://data/depth/watch.json"
const FLANK_MIN_DIST := 2.4
const FLANK_MAX_DIST := 7.5
const FLANK_TELEGRAPH := 0.3
const STUCK_TIME_LIMIT := 0.7

static var _watch_cfg_cache: Dictionary = {}

# Central hub walkable bounds (y = 0) and open raft well / cross bridges.
const HUB_HALF_X := 15.0
const HUB_HALF_Z := 10.0
const HOLE_HALF := 3.0
const HOLE_MARGIN := 0.85
const BRIDGE_MIN_X := 14.5
const BRIDGE_MAX_X := 22.0
const BRIDGE_HALF_Z := 3.0

# Grey Tide lift tuning (matches Chapter IV's 4.1 m raft rise).
const TIDE_LIFT_HEIGHT := 4.1
const TIDE_REPULSE_BONUS := 0.6
const TIDE_MIN_HEADROOM := 0.75
const TIDE_FALL_MIN_DROP := 2.0
const TIDE_ABYSS_Y := -6.0
const TIDE_COLOR := Color("9fd7f0")
const WATCH_TINT := Color("78c8f0")
const SCAV_TINT := Color("e89a4a")
const BLOOD := Color("bd2820")
const VIOLET := Color("bd69f3")

# Light-wariness thresholds for Scavengers.
const LIGHT_RECOIL_THRESHOLD := 0.56
const LIGHT_AVOID_THRESHOLD := 0.22

const PATROL_SPECS := [
	{
		"id": "hollow_patrol_watch_stalker",
		"faction": "watch",
		"kind": "stalker",
		"armored": false,
		"pos": Vector3(-6.2, 0.05, -6.2),
		"route": [
			Vector3(-6.2, 0.0, -6.2),
			Vector3(-11.5, 0.0, -4.5),
			Vector3(-18.5, 0.0, 0.0),
			Vector3(-11.5, 0.0, 4.5),
			Vector3(-5.5, 0.0, 6.2),
			Vector3(-11.5, 0.0, -4.5),
		],
	},
	{
		"id": "hollow_patrol_watch_exec",
		"faction": "watch",
		"kind": "executioner",
		"armored": true,
		"pos": Vector3(2.5, 0.05, -7.2),
		"route": [
			Vector3(2.5, 0.0, -7.2),
			Vector3(11.2, 0.0, -5.5),
			Vector3(11.4, 0.0, 2.6),
			Vector3(4.8, 0.0, -6.6),
			Vector3(-4.8, 0.0, -6.6),
		],
	},
	{
		"id": "hollow_patrol_scav_raider",
		"faction": "scavenger",
		"kind": "shrieker",
		"armored": false,
		"pos": Vector3(11.2, 0.05, 5.2),
		"route": [
			Vector3(11.2, 0.0, 5.2),
			Vector3(12.8, 0.0, 0.0),
			Vector3(18.5, 0.0, 0.0),
			Vector3(12.2, 0.0, -5.2),
			Vector3(6.2, 0.0, -8.4),
			Vector3(12.2, 0.0, -5.2),
			Vector3(12.4, 0.0, 4.5),
		],
	},
	{
		"id": "hollow_patrol_scav_skulk",
		"faction": "scavenger",
		"kind": "shrieker",
		"armored": false,
		"pos": Vector3(-11.4, 0.05, 5.6),
		"route": [
			Vector3(-11.4, 0.0, 5.6),
			Vector3(-5.2, 0.0, 8.6),
			Vector3(4.8, 0.0, 8.6),
			Vector3(-5.2, 0.0, 8.6),
			Vector3(-12.2, 0.0, 0.5),
			Vector3(-11.8, 0.0, -4.8),
		],
	},
	{
		"id": "hollow_patrol_scav_caster",
		"faction": "scavenger",
		"kind": "acolyte",
		"armored": false,
		"pos": Vector3(11.8, 0.05, -2.6),
		"route": [
			Vector3(11.8, 0.0, -2.6),
			Vector3(12.6, 0.0, 4.2),
			Vector3(6.8, 0.0, 8.8),
			Vector3(12.6, 0.0, 4.2),
			Vector3(12.0, 0.0, -7.8),
		],
	},
]


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	var units: Array[CharacterBody3D] = []
	var dead_list: Array = st.get("dead", []) if st.get("dead") is Array else []
	for spec: Dictionary in PATROL_SPECS:
		var enemy_id: String = spec.id
		if dead_list.has(enemy_id):
			continue
		var before_count: int = game.enemies.size()
		game._enemy(spec.pos, bool(spec.armored), enemy_id, false, str(spec.kind))
		if game.enemies.size() <= before_count:
			continue
		var enemy: CharacterBody3D = game.enemies.back()
		if not is_instance_valid(enemy) or str(enemy.get_meta("id", "")) != enemy_id:
			continue
		var faction: String = spec.faction
		enemy.set_meta("hollow_autonomous", true)
		enemy.set_meta("hollow_patrol", true)
		enemy.set_meta("faction", faction)
		enemy.set_meta("sound_hunter", faction == "watch")
		enemy.set_meta("light_wary", faction == "scavenger")
		enemy.set_meta("home_pos", enemy.global_position)
		enemy.set_meta("patrol_points", spec.route.duplicate())
		enemy.set_meta("patrol_index", 1 % spec.route.size())
		enemy.set_meta("strafe_sign", 1.0 if units.size() % 2 == 0 else -1.0)
		enemy.set_meta("patrol_pause", 0.0)
		enemy.set_meta("light_wary_timer", 0.0)
		enemy.set_meta("disengage_timer", 0.0)
		enemy.set_meta("player_aggro", 0.0)
		enemy.set_meta("sound_focus", 0.0)
		enemy.set_meta("search_time", 0.0)
		enemy.set_meta("sonar_cd", 0.0)
		enemy.set_meta("light_cue_cd", 0.0)
		enemy.set_meta("blink_cooldown", 0.0)
		if faction == "watch" and spec.kind == "stalker":
			var bb := AIBlackboard.new()
			bb.flank_sign = float(enemy.get_meta("strafe_sign", 1.0))
			bb.last_position = enemy.global_position
			enemy.set_meta("blackboard", bb)
		_tint_warning_ring(enemy, WATCH_TINT if faction == "watch" else SCAV_TINT)
		units.append(enemy)

	var rt := {
		"root": root,
		"units": units,
		"bolts": [],
		"phase": "calm",
		"phase_time": 0.0,
		"clock": 0.0,
		"light_cache_t": -10.0,
		"scene_lights": [],
		"skirmish_hits": 0,
		"tide_lifts": 0,
		"light_recoils": 0,
	}
	root.set_meta(META_KEY, rt)


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	if delta <= 0.0 or game == null:
		return
	var root: Node3D = game.get("level_root")
	if not is_instance_valid(root) or not root.has_meta(META_KEY):
		return
	var rt: Dictionary = root.get_meta(META_KEY)
	var phase_key := phase.strip_edges().to_lower()
	if phase_key.is_empty():
		phase_key = "calm"
	rt.clock = float(rt.clock) + delta
	if str(rt.phase) != phase_key:
		rt.phase = phase_key
		rt.phase_time = 0.0
	else:
		rt.phase_time = float(rt.phase_time) + delta

	_track_repulse_windows(game, delta)
	_step_tide(game, rt, st, delta, phase_key)
	_step_skirmish_bolts(game, rt, st, delta)
	_step_autonomous_units(game, rt, st, delta, phase_key)


# =============================================================================
# Grey Tide Lifting (Staggered or Repulsed Enemies Only, Never Player)
# =============================================================================

static func _track_repulse_windows(game, delta: float) -> void:
	for entry in game.enemies.duplicate():
		var enemy := entry as CharacterBody3D
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if enemy.has_meta("tide_repulse_window"):
			_tick_timer(enemy, &"tide_repulse_window", delta)


static func _step_tide(game, rt: Dictionary, st: Dictionary, delta: float, phase: String) -> void:
	var root: Node3D = rt.root
	var clock: float = float(rt.clock)
	for entry in game.enemies.duplicate():
		var enemy := entry as CharacterBody3D
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		# Never touch player (game.enemies only holds enemies, but guard defensively).
		if enemy == game.get("player"):
			continue

		if bool(enemy.get_meta("tide_lifted", false)):
			if phase == "rise" and not _is_tide_immune(enemy):
				_update_lifted_enemy(game, root, enemy, delta, clock)
			else:
				_release_lifted_enemy(enemy)
			continue

		if bool(enemy.get_meta("tide_falling", false)):
			_update_tide_falling(game, st, enemy, delta)

		if phase == "warning":
			if not _is_tide_immune(enemy) and _is_staggered_or_repulsed(enemy):
				var wisp_cd := _tick_timer(enemy, &"tide_wisp_cd", delta)
				if wisp_cd <= 0.0:
					enemy.set_meta("tide_wisp_cd", 0.55)
					_spawn_tide_motes(root, enemy.global_position + Vector3.UP * 0.5, 6, 0.7)
		elif phase == "rise":
			if not _is_tide_immune(enemy) and _is_staggered_or_repulsed(enemy):
				if _begin_tide_lift(game, root, enemy):
					rt.tide_lifts = int(rt.tide_lifts) + 1


static func _is_tide_immune(enemy: CharacterBody3D) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return true
	if bool(enemy.get_meta("boss", false)):
		return true
	if bool(enemy.get_meta("dormant", false)) or float(enemy.get_meta("emerge_timer", 0.0)) > 0.0:
		return true
	for flag: StringName in [&"quest_enemy", &"tide_immune", &"story_protected", &"no_tide_lift"]:
		if bool(enemy.get_meta(flag, false)):
			return true
	for grp: StringName in [&"quest_enemy", &"tide_immune", &"story_enemy", &"boss"]:
		if enemy.is_in_group(grp):
			return true
	var kind := str(enemy.get_meta("kind", ""))
	if kind == "warden" or kind == "colossus":
		return true
	var eid := str(enemy.get_meta("id", "")).to_lower()
	for token: String in ["quest", "boss", "warden", "colossus", "keeper", "witness", "seraphina", "torin", "malcor"]:
		if eid.contains(token):
			return true
	return false


static func _is_staggered_or_repulsed(enemy: CharacterBody3D) -> bool:
	if float(enemy.get_meta("stagger", 0.0)) > 0.0:
		return true
	if bool(enemy.get_meta("repulsed", false)):
		return true
	if float(enemy.get_meta("tide_repulse_window", 0.0)) > 0.0:
		return true
	return false


static func _begin_tide_lift(game, root: Node3D, enemy: CharacterBody3D) -> bool:
	var height := _capsule_height(enemy)
	var launch_y := enemy.global_position.y
	var boosted := float(enemy.get_meta("tide_repulse_window", 0.0)) > 0.0 or bool(enemy.get_meta("repulsed", false))
	var desired_lift := TIDE_LIFT_HEIGHT + (TIDE_REPULSE_BONUS if boosted else 0.0)
	var max_y := _ceiling_clamped_y(enemy, launch_y, height, desired_lift)
	if max_y - launch_y < TIDE_MIN_HEADROOM:
		return false
	enemy.set_meta("tide_lifted", true)
	enemy.set_meta("tide_falling", false)
	enemy.set_meta("tide_launch_y", launch_y)
	enemy.set_meta("tide_target_y", max_y)
	enemy.set_meta("tide_peak_y", launch_y)
	enemy.set_meta("tide_fx_cd", 0.45)
	enemy.set_meta("windup", 0.0)
	enemy.set_meta("pending", "")
	enemy.set_meta("rush_timer", 0.0)
	enemy.set_meta("repulsed", false)
	enemy.remove_meta("tide_repulse_window")
	var warning: Node3D = enemy.get_meta("warning") if enemy.has_meta("warning") else null
	if is_instance_valid(warning):
		warning.visible = false
	enemy.velocity.y = maxf(enemy.velocity.y, 2.8)
	_spawn_tide_motes(root, enemy.global_position + Vector3.UP * 0.8, 12, 1.3)
	if game.has_method("_sound_at"):
		game._sound_at("wind_gust", enemy.global_position, 1.15)
	return true


static func _update_lifted_enemy(game, root: Node3D, enemy: CharacterBody3D, delta: float, clock: float) -> void:
	# Re-clamp ceiling if Repulse carried the enemy beneath a wharf or overhang.
	var height := _capsule_height(enemy)
	var base_target := float(enemy.get_meta("tide_target_y", enemy.global_position.y + TIDE_LIFT_HEIGHT))
	var launch_y := float(enemy.get_meta("tide_launch_y", 0.0))
	var safe_ceil := _ceiling_clamped_y(enemy, launch_y, height, maxf(0.5, base_target - launch_y))
	var bob := sin(clock * 2.5 + float(enemy.get_instance_id() % 17)) * 0.16
	var goal_y := minf(base_target, safe_ceil) + bob
	var vy := clampf((goal_y - enemy.global_position.y) * 3.0, -1.2, 4.8)
	var horiz := _flat(enemy.velocity).limit_length(9.5) * exp(-delta * 2.8)
	enemy.velocity = Vector3(horiz.x, vy, horiz.z)
	enemy.move_and_slide()
	enemy.set_meta("tide_peak_y", maxf(float(enemy.get_meta("tide_peak_y", launch_y)), enemy.global_position.y))
	enemy.set_meta("windup", 0.0)
	enemy.set_meta("pending", "")
	enemy.set_meta("rush_timer", 0.0)
	var warning: Node3D = enemy.get_meta("warning") if enemy.has_meta("warning") else null
	if is_instance_valid(warning):
		warning.visible = false
	if _tick_timer(enemy, &"tide_fx_cd", delta) <= 0.0:
		enemy.set_meta("tide_fx_cd", 0.55)
		_spawn_tide_motes(root, enemy.global_position + Vector3.UP * 0.4, 6, 0.9)
	var rig: Node3D = enemy.get_meta("rig") if enemy.has_meta("rig") else null
	if is_instance_valid(rig):
		Meshes3D.animate_enemy_rig(rig, clock, 0.0, 0.0, false, true, horiz, 0.0)
	if enemy.global_position.y < TIDE_ABYSS_Y:
		_vanish_into_abyss(game, enemy)


static func _release_lifted_enemy(enemy: CharacterBody3D) -> void:
	enemy.set_meta("tide_lifted", false)
	enemy.set_meta("tide_falling", true)
	enemy.set_meta("tide_fall_time", 0.0)
	enemy.velocity.y = minf(enemy.velocity.y, 0.0)


static func _update_tide_falling(game, st: Dictionary, enemy: CharacterBody3D, delta: float) -> void:
	var fall_t := float(enemy.get_meta("tide_fall_time", 0.0)) + delta
	enemy.set_meta("tide_fall_time", fall_t)
	if enemy.global_position.y < TIDE_ABYSS_Y:
		enemy.set_meta("tide_falling", false)
		_vanish_into_abyss(game, enemy)
		return
	# Apply gravity for autonomous units (and standalone harnesses where EnemyAI isn't ticked).
	if not enemy.is_on_floor():
		if bool(enemy.get_meta("hollow_autonomous", false)):
			var horiz := _flat(enemy.velocity) * exp(-delta * 2.4)
			enemy.velocity = Vector3(horiz.x, enemy.velocity.y - GRAVITY * delta, horiz.z)
			enemy.move_and_slide()
		if fall_t < 3.0:
			return
	var peak_y := float(enemy.get_meta("tide_peak_y", enemy.global_position.y))
	var drop := peak_y - enemy.global_position.y
	enemy.set_meta("tide_falling", false)
	if drop >= TIDE_FALL_MIN_DROP:
		var dmg := clampi(roundi(drop * 6.0), 16, 30)
		enemy.set_meta("stagger", maxf(float(enemy.get_meta("stagger", 0.0)), 0.45))
		if game.has_method("_sound_at"):
			game._sound_at("hit", enemy.global_position, 0.85)
		if game.has_method("_damage_enemy"):
			game._damage_enemy(enemy, dmg, false)
		else:
			_apply_internal_damage(game, st, enemy, dmg, Vector3.UP)


static func _vanish_into_abyss(game, enemy: CharacterBody3D) -> void:
	if not is_instance_valid(enemy) or not game.enemies.has(enemy):
		return
	if game.has_method("_damage_enemy"):
		game._damage_enemy(enemy, 9999, false)
	else:
		game.enemies.erase(enemy)
		enemy.queue_free()


static func _capsule_height(enemy: CharacterBody3D) -> float:
	for child in enemy.get_children():
		if child is CollisionShape3D and not child.disabled and child.shape is CapsuleShape3D:
			return (child.shape as CapsuleShape3D).height
	return 2.0


static func _ceiling_clamped_y(enemy: CharacterBody3D, launch_y: float, height: float, desired_lift: float) -> float:
	var target_y := launch_y + desired_lift
	var world := enemy.get_world_3d()
	if world == null:
		return target_y
	var space := world.direct_space_state
	var from := Vector3(enemy.global_position.x, maxf(launch_y, enemy.global_position.y) + height * 0.55, enemy.global_position.z)
	var to := Vector3(from.x, target_y + height + 0.35, from.z)
	var query := PhysicsRayQueryParameters3D.create(from, to, LAYER_WORLD)
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		target_y = minf(target_y, float(hit.position.y) - height - 0.15)
	return target_y


static func _spawn_tide_motes(root: Node3D, pos: Vector3, count: int, duration: float) -> void:
	if not is_instance_valid(root):
		return
	Visuals.spawn_glyph_drift(root, pos, count, duration, TIDE_COLOR)


# =============================================================================
# Autonomous Patrols, Hearing, Light Wariness & Rival Skirmishes
# =============================================================================

static func _step_autonomous_units(game, rt: Dictionary, st: Dictionary, delta: float, phase: String) -> void:
	var units: Array = rt.units
	var clock: float = float(rt.clock)
	var player: CharacterBody3D = game.get("player")
	if clock - float(rt.light_cache_t) >= 0.45:
		rt.light_cache_t = clock
		rt.scene_lights = _collect_scene_lights(game, rt.root)

	for i in range(units.size() - 1, -1, -1):
		var enemy: CharacterBody3D = units[i] if is_instance_valid(units[i]) else null
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not game.enemies.has(enemy):
			units.remove_at(i)
			continue
		_update_unit(game, rt, st, enemy, player, delta, clock, phase)


static func _update_unit(game, rt: Dictionary, st: Dictionary, enemy: CharacterBody3D, player: CharacterBody3D, delta: float, clock: float, phase: String) -> void:
	if bool(enemy.get_meta("dormant", false)) or float(enemy.get_meta("emerge_timer", 0.0)) > 0.0:
		return
	if bool(enemy.get_meta("tide_lifted", false)) or bool(enemy.get_meta("tide_falling", false)):
		return
	var elemental: ElementalComponent = enemy.get_meta("elemental") if enemy.has_meta("elemental") else null
	var frozen := is_instance_valid(elemental) and elemental.is_solid_frozen()
	if frozen or float(enemy.get_meta("stagger", 0.0)) > 0.0:
		return

	var slow := elemental.slow_multiplier() if is_instance_valid(elemental) else 1.0
	var kind := str(enemy.get_meta("kind", "shrieker"))
	var faction := str(enemy.get_meta("faction", "scavenger"))
	var rig: Node3D = enemy.get_meta("rig") if enemy.has_meta("rig") else null
	var warning: Node3D = enemy.get_meta("warning") if enemy.has_meta("warning") else null
	if is_instance_valid(warning):
		warning.visible = false

	# Track player provocation (distinguishing player hits from skirmish flashes).
	if float(enemy.get_meta("hit_flash", 0.0)) > 0.72 and clock - float(enemy.get_meta("_skirmish_flash_at", -99.0)) > 0.25:
		enemy.set_meta("player_aggro", 8.5)
		_alert_faction_player(rt.units, enemy, faction, 10.0)

	_tick_timer(enemy, &"player_aggro", delta)
	_tick_timer(enemy, &"disengage_timer", delta)
	_tick_timer(enemy, &"light_wary_timer", delta)
	_tick_timer(enemy, &"blink_cooldown", delta)
	_tick_timer(enemy, &"sonar_cd", delta)
	_tick_timer(enemy, &"light_cue_cd", delta)
	_tick_timer(enemy, &"patrol_pause", delta)
	var attack_ready := _tick_timer(enemy, &"attack", delta * slow) <= 0.0

	# Hearing runs continuously for both Watch (long range + relay) and Scavengers.
	_listen_unit(game, rt.units, enemy, rig, faction, kind, delta)

	# Light-wariness for Scavengers.
	var light_info := {"intensity": 0.0, "source": Vector3.ZERO, "urgent": false}
	if bool(enemy.get_meta("light_wary", false)):
		light_info = _sample_light(game, rt, enemy.global_position)
		if float(light_info.intensity) >= LIGHT_RECOIL_THRESHOLD:
			var was_wary := float(enemy.get_meta("light_wary_timer", 0.0)) > 0.0
			enemy.set_meta("light_wary_timer", maxf(float(enemy.get_meta("light_wary_timer", 0.0)), 1.35))
			enemy.set_meta("light_source", light_info.source)
			if not was_wary or bool(light_info.urgent):
				rt.light_recoils = int(rt.light_recoils) + 1
				if float(enemy.get_meta("light_cue_cd", 0.0)) <= 0.0:
					enemy.set_meta("light_cue_cd", 1.8)
					if game.has_method("_sound_at"):
						game._sound_at("step", enemy.global_position, 1.35)
				# Flashing bright light breaks non-imminent scavenger windups.
				if float(enemy.get_meta("windup", 0.0)) > 0.22:
					enemy.set_meta("windup", 0.0)
					enemy.set_meta("pending", "")
				if kind == "acolyte" and float(enemy.get_meta("blink_cooldown", 0.0)) <= 0.0:
					if _try_scavenger_blink(game, enemy, light_info.source):
						enemy.set_meta("blink_cooldown", 4.2)
						enemy.set_meta("attack", 0.45)

	var windup_progress := 0.0
	var parry_glint := 0.0
	var pending := str(enemy.get_meta("pending", ""))

	# 1. Active rush (lunge / shield charge) with hole & ledge safety.
	if float(enemy.get_meta("rush_timer", 0.0)) > 0.0:
		_update_rush(game, rt, st, enemy, player, delta, clock)
		_animate_unit(game, enemy, player, rig, clock, 0.0, 0.0)
		return

	# 2. Active telegraphed windup.
	if float(enemy.get_meta("windup", 0.0)) > 0.0:
		var atk_target := _resolve_attack_target(game, enemy, player)
		if not is_instance_valid(atk_target):
			enemy.set_meta("windup", 0.0)
			enemy.set_meta("pending", "")
			_move_unit(enemy, Vector3.ZERO, delta, 14.0)
			_animate_unit(game, enemy, player, rig, clock, 0.0, 0.0)
			return
		if is_instance_valid(warning):
			warning.visible = true
		if pending != "lunge" and pending != "shield_charge":
			_face(enemy, atk_target.global_position - enemy.global_position, delta)
		var windup := _tick_timer(enemy, &"windup", delta * slow)
		var windup_max := maxf(0.1, float(enemy.get_meta("windup_max", 0.55)))
		windup_progress = 1.0 - windup / windup_max
		var parry_window := 0.26 if kind == "executioner" and pending == "melee" else 0.28
		if atk_target == player and pending in ["melee", "lunge", "shield_charge"] and windup <= parry_window:
			parry_glint = 0.72 + 0.28 * cos(windup * TAU / parry_window)
		_move_unit(enemy, Vector3.ZERO, delta, 14.0)
		if windup <= 0.0:
			enemy.set_meta("pending", "")
			if is_instance_valid(warning):
				warning.visible = false
			_release_attack(game, rt, st, enemy, atk_target, player, rig, kind, pending, clock)
		_animate_unit(game, enemy, player, rig, clock, windup_progress, parry_glint)
		return

	# 3. Choose target or autonomous activity.
	var strafe := _strafe_sign(enemy, delta)
	var target_choice := _choose_target(game, enemy, player, faction, kind)
	var target: Node3D = target_choice.node
	var target_is_player: bool = bool(target_choice.is_player)
	var desired := Vector3.ZERO
	var facing := -enemy.global_transform.basis.z
	var attack := ""

	# Watch stalker tactical memory (mode / last_known / sighting / threat / alert).
	var stalker_bb: AIBlackboard = null
	if faction == "watch" and kind == "stalker":
		stalker_bb = _maintain_stalker_blackboard(game, enemy, target, target_is_player, clock, delta)

	var player_close: bool = is_instance_valid(player) and game.hp > 0 and _flat(player.global_position - enemy.global_position).length() <= 2.5
	var wary_recoil: bool = bool(enemy.get_meta("light_wary", false)) and float(enemy.get_meta("light_wary_timer", 0.0)) > 0.0 and not player_close

	if stalker_bb != null and stalker_bb.mode == AIBlackboard.MODE_RETREAT:
		desired = _flat(_route_around_hole(enemy.global_position, stalker_bb.maneuver_goal)).normalized() * 3.4
		facing = desired
		enemy.set_meta("ai_state", "retreat")
	elif wary_recoil:
		var lsrc: Vector3 = enemy.get_meta("light_source", Vector3.ZERO)
		var away := _flat(enemy.global_position - lsrc)
		if away.length_squared() < 0.04:
			away = _flat(enemy.global_position)
		if away.length_squared() < 0.04:
			away = Vector3.RIGHT
		var retreat_goal := _clamp_to_safe_hub(enemy.global_position + away.normalized() * 6.0)
		var step_dir := _route_around_hole(enemy.global_position, retreat_goal)
		desired = _flat(step_dir).normalized() * 4.5
		facing = desired
		enemy.set_meta("ai_state", "light_recoil")
	elif is_instance_valid(target):
		var offset := target.global_position - enemy.global_position
		var dist := _flat(offset).length()
		var routed := _route_around_hole(enemy.global_position, target.global_position)
		var toward := _flat(routed).normalized()
		var side := toward.cross(Vector3.UP)
		facing = offset
		enemy.set_meta("ai_state", "engage_player" if target_is_player else "skirmish")

		# Bruised scavenger briefly disengages from NPC skirmish so hub fights stay dynamic.
		if not target_is_player and faction == "scavenger" and float(enemy.get_meta("disengage_timer", 0.0)) > 0.0:
			var fall_back := _clamp_to_safe_hub(enemy.global_position - toward * 6.5)
			desired = _flat(_route_around_hole(enemy.global_position, fall_back)).normalized() * 3.8
			facing = offset
		else:
			# During tide warning, avoid pressing right over the central hole lip.
			var cautious_lip := phase == "warning" and _in_hole(enemy.global_position, 1.9)
			match kind:
				"stalker":
					if stalker_bb != null:
						var sm := _stalker_flank_move(game, enemy, target, offset, dist, toward, side, strafe, rig, warning, stalker_bb)
						desired = sm.desired
						facing = sm.facing
						attack = sm.attack
					else:
						desired = toward * (4.3 if dist > 1.85 else 0.0) + side * strafe * 0.9
						if dist <= 2.65:
							attack = "melee"
				"executioner":
					desired = toward * (2.55 if dist > 2.35 else 0.0) + side * strafe * 0.45
					if dist <= 2.9:
						attack = "melee"
					elif bool(enemy.get_meta("has_shield", false)) and dist >= 4.6 and dist <= 9.0 and not cautious_lip and not _segment_hits_hole(enemy.global_position, target.global_position, 1.0):
						attack = "shield_charge"
				"shrieker":
					desired = toward * (3.7 if dist > 1.9 else 0.0) + side * strafe * 1.4
					if dist <= 2.55:
						attack = "melee"
					elif dist >= 3.6 and dist <= 6.4 and not cautious_lip and not _segment_hits_hole(enemy.global_position, target.global_position, 0.95):
						attack = "lunge"
				"acolyte":
					if float(enemy.get_meta("blink_cooldown", 0.0)) <= 0.0 and dist < 4.5:
						if _try_scavenger_blink(game, enemy, target.global_position):
							enemy.set_meta("blink_cooldown", 4.5)
							enemy.set_meta("attack", 0.45)
							_animate_unit(game, enemy, player, rig, clock, 0.0, 0.0)
							return
					desired = side * strafe * 1.25
					if dist < 6.8:
						desired -= toward * 2.6
					elif dist > 12.5:
						desired += toward * 2.3
					if dist <= 13.5:
						attack = "cast"
				_:
					desired = toward * (3.2 if dist > 1.9 else 0.0)
					if dist <= 2.5:
						attack = "melee"

			# Scavengers in penumbra light hesitate to push directly into the lamp.
			if bool(enemy.get_meta("light_wary", false)) and float(light_info.intensity) >= LIGHT_AVOID_THRESHOLD:
				var away_l := _flat(enemy.global_position - Vector3(light_info.source)).normalized()
				desired += away_l * 2.4
	elif float(enemy.get_meta("search_time", 0.0)) > 0.0:
		var sound_goal := _clamp_to_safe_hub(Vector3(enemy.get_meta("sound_target", enemy.global_position)))
		if bool(enemy.get_meta("light_wary", false)) and float(_sample_light(game, rt, sound_goal).intensity) >= LIGHT_RECOIL_THRESHOLD:
			# Scavengers skirt bright noise sources instead of rushing into light.
			var away_bright := _flat(enemy.global_position - sound_goal).normalized()
			sound_goal = _clamp_to_safe_hub(sound_goal + away_bright * 4.5)
		var routed := _route_around_hole(enemy.global_position, sound_goal)
		var gap := _flat(sound_goal - enemy.global_position).length()
		facing = routed
		enemy.set_meta("ai_state", "investigate")
		if gap > 1.35:
			var speed := 4.4 if faction == "watch" else 3.2
			desired = _flat(routed).normalized() * minf(speed, sqrt(14.0 * gap))
		else:
			if enemy.get_meta("hold_bridge", false):
				enemy.set_meta("hold_bridge", false)
				enemy.set_meta("search_time", 3.5)
				enemy.set_meta("bridge_guard", true)
			elif not enemy.get_meta("bridge_guard", false):
				enemy.set_meta("search_time", minf(0.8, float(enemy.get_meta("search_time", 0.0))))
			desired = Vector3.ZERO
	elif stalker_bb != null and stalker_bb.sighting_memory > 0.0:
		# Lost sight of the target: search its last known position before giving up.
		var last_goal := _clamp_to_safe_hub(stalker_bb.last_known)
		var routed := _route_around_hole(enemy.global_position, last_goal)
		var gap := _flat(last_goal - enemy.global_position).length()
		facing = routed
		enemy.set_meta("ai_state", "search")
		if gap > 1.2:
			desired = _flat(routed).normalized() * 3.4
		else:
			stalker_bb.sighting_memory = 0.0
	else:
		enemy.set_meta("ai_state", "patrol")
		var route: Array = enemy.get_meta("patrol_points", [])
		if not route.is_empty():
			var idx := int(enemy.get_meta("patrol_index", 0)) % route.size()
			var wp: Vector3 = route[idx]
			# Skip bridge waypoints if the bridge has no walkable floor in a minimal harness.
			if absf(wp.x) > HUB_HALF_X and not _has_footing_at(enemy, wp):
				idx = (idx + 1) % route.size()
				enemy.set_meta("patrol_index", idx)
				wp = route[idx]
			if bool(enemy.get_meta("light_wary", false)) and float(_sample_light(game, rt, wp).intensity) >= LIGHT_RECOIL_THRESHOLD:
				idx = (idx + 1) % route.size()
				enemy.set_meta("patrol_index", idx)
				wp = route[idx]
			var to_wp := _flat(wp - enemy.global_position)
			if to_wp.length() < 1.2:
				enemy.set_meta("patrol_index", (idx + 1) % route.size())
				enemy.set_meta("patrol_pause", 0.35)
				desired = Vector3.ZERO
			elif float(enemy.get_meta("patrol_pause", 0.0)) <= 0.0:
				var routed := _route_around_hole(enemy.global_position, wp)
				facing = routed
				var patrol_speed := 2.45 if kind == "executioner" else 3.15 if kind == "stalker" else 3.0
				desired = _flat(routed).normalized() * patrol_speed
				if bool(enemy.get_meta("light_wary", false)) and float(light_info.intensity) >= LIGHT_AVOID_THRESHOLD:
					var away_l := _flat(enemy.global_position - Vector3(light_info.source)).normalized()
					desired += away_l * 2.0

	_face(enemy, facing, delta)
	if attack_ready and not attack.is_empty() and is_instance_valid(target) and _can_attack_target(enemy, target, attack):
		var atk_dir := _flat(target.global_position - enemy.global_position).normalized()
		_begin_attack(enemy, target, kind, attack, atk_dir)
		desired = Vector3.ZERO
	else:
		desired += _separation(game.enemies, enemy)
		if _in_hole(enemy.global_position, 1.05):
			var push_out := _flat(enemy.global_position).normalized()
			if push_out.is_zero_approx():
				push_out = Vector3.BACK
			desired += push_out * 3.5
		if not desired.is_zero_approx():
			desired = _steer_safe(enemy, desired, strafe)
		if stalker_bb != null:
			desired = _stalker_recovery(enemy, stalker_bb, desired, delta)

	_move_unit(enemy, desired * slow, delta)
	_animate_unit(game, enemy, player, rig, clock, 0.0, 0.0)


# =============================================================================
# Target Selection, Hearing & Light Sampling
# =============================================================================

static func _choose_target(game, enemy: CharacterBody3D, player: CharacterBody3D, faction: String, kind: String) -> Dictionary:
	var player_valid: bool = is_instance_valid(player) and game.hp > 0 and absf(player.global_position.y - enemy.global_position.y) < 3.6
	var player_dist := INF
	var sees_player := false
	if player_valid:
		player_dist = _flat(player.global_position - enemy.global_position).length()
		var aggro := float(enemy.get_meta("player_aggro", 0.0)) > 0.0
		var sense_range := 14.5 if aggro else (5.8 if kind == "stalker" else 11.0 if faction == "watch" else 10.2)
		if player_dist <= sense_range and _clear_los(enemy, player, 1.15):
			sees_player = true

	var best_rival: CharacterBody3D = null
	var rival_dist := INF
	var rival_range := 14.0 if str(enemy.get_meta("ai_state", "")) == "skirmish" else 12.2
	for entry in game.enemies:
		var other := entry as CharacterBody3D
		if not is_instance_valid(other) or other == enemy or other.is_queued_for_deletion():
			continue
		if bool(other.get_meta("tide_lifted", false)) or bool(other.get_meta("dormant", false)):
			continue
		var other_faction := str(other.get_meta("faction", ""))
		if other_faction.is_empty() or other_faction == faction:
			continue
		if absf(other.global_position.y - enemy.global_position.y) > 2.5:
			continue
		var d := _flat(other.global_position - enemy.global_position).length()
		if d <= rival_range and d < rival_dist and _clear_los(enemy, other, 1.1):
			rival_dist = d
			best_rival = other

	var provoked := float(enemy.get_meta("player_aggro", 0.0)) > 0.0
	if sees_player and (provoked or player_dist <= 6.2):
		return {"node": player, "is_player": true}
	if is_instance_valid(best_rival) and (not sees_player or rival_dist + 2.5 < player_dist):
		return {"node": best_rival, "is_player": false}
	if sees_player:
		return {"node": player, "is_player": true}
	return {"node": null, "is_player": false}


static func _alert_faction_player(units: Array, source: CharacterBody3D, faction: String, radius: float) -> void:
	for entry: Variant in units:
		if not is_instance_valid(entry):
			continue
		var ally := entry as CharacterBody3D
		if ally == source or ally.is_queued_for_deletion():
			continue
		if str(ally.get_meta("faction", "")) == faction and ally.global_position.distance_to(source.global_position) <= radius:
			ally.set_meta("player_aggro", maxf(float(ally.get_meta("player_aggro", 0.0)), 5.5))


static func _listen_unit(game, units: Array, enemy: CharacterBody3D, rig: Node3D, faction: String, kind: String, delta: float) -> void:
	_tick_timer(enemy, &"search_time", delta)
	var focus := _tick_timer(enemy, &"sound_focus", delta)
	var events: Array = game.noise_events
	if events.is_empty():
		return
	var previous: Dictionary = enemy.get_meta("last_event", {})
	if is_same(previous, events.back()):
		return
	var fresh: Array = []
	var my_id := enemy.get_instance_id()
	for i in range(events.size() - 1, -1, -1):
		var event: Dictionary = events[i]
		if is_same(event, previous):
			break
		if int(event.get("source_id", 0)) == my_id:
			continue
		if focus <= 0.0 or float(event.get("strength", 0.0)) >= 2.0:
			fresh.append(event)
	enemy.set_meta("last_event", events.back())
	var hearing: float = _watch_config().hearing if kind == "stalker" else (18.5 if faction == "watch" else 13.5)
	var noise := PhysicsSandbox.get_nearest_noise(fresh, enemy.global_position, hearing)
	if noise.is_empty():
		return
	if float(noise.strength) >= 2.0:
		enemy.set_meta("sound_focus", 1.2)
	var pos: Vector3 = noise.pos
	enemy.set_meta("hold_bridge", faction == "watch" and noise.get("bonded_alarm", false))
	enemy.set_meta("bridge_guard", false)
	enemy.set_meta("sound_target", pos)
	var dist := _flat(pos - enemy.global_position).length()
	enemy.set_meta("search_time", clampf(2.4 + dist / 4.5, 2.5, 6.5))
	if faction == "watch":
		if kind == "stalker" and is_instance_valid(rig):
			Meshes3D.trigger_sonar_pulse(rig)
		if float(enemy.get_meta("sonar_cd", 0.0)) <= 0.0:
			enemy.set_meta("sonar_cd", 2.2)
			if game.has_method("_sound_at"):
				game._sound_at("stalker", enemy.global_position, 1.0 if kind == "stalker" else 0.85)
		if kind == "stalker" and float(noise.strength) >= 1.5:
			for entry: Variant in units:
				if not is_instance_valid(entry):
					continue
				var ally := entry as CharacterBody3D
				if ally == enemy or str(ally.get_meta("faction", "")) != "watch":
					continue
				if ally.global_position.distance_to(enemy.global_position) <= 16.0:
					ally.set_meta("sound_target", pos)
					ally.set_meta("search_time", maxf(float(ally.get_meta("search_time", 0.0)), 4.2))


static func _collect_scene_lights(game, root: Node3D) -> Array[Light3D]:
	var lights: Array[Light3D] = []
	if is_instance_valid(root):
		var stack: Array[Node] = [root]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is OmniLight3D or node is SpotLight3D:
				var light := node as Light3D
				if not bool(light.get_meta("ignore_scavenger_light", false)):
					var lname := light.name.to_lower()
					if not lname.contains("ambient") and not lname.contains("fill") and not lname.contains("sky"):
						lights.append(light)
			for child in node.get_children():
				stack.append(child)
	var player: Node3D = game.get("player")
	if is_instance_valid(player):
		for child in player.find_children("*", "Light3D", true, false):
			if (child is OmniLight3D or child is SpotLight3D) and not lights.has(child):
				lights.append(child as Light3D)
	return lights


static func _sample_light(game, rt: Dictionary, pos: Vector3) -> Dictionary:
	var best_intensity := 0.0
	var best_source := Vector3.ZERO
	var urgent := false
	var sample_pt := pos + Vector3.UP * 1.0
	var root: Node3D = rt.root
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state if is_instance_valid(root) and root.get_world_3d() != null else null

	# 1. Explicit torches in game.torches.
	var torches: Variant = game.get("torches")
	if torches is Array:
		for item in torches:
			var l := item as OmniLight3D
			if not is_instance_valid(l) or not l.is_visible_in_tree() or l.light_energy < 0.35:
				continue
			var r := clampf(l.omni_range, 4.5, 8.5)
			var val := _eval_omni(space, l.global_position, sample_pt, r, l.light_energy / 2.6)
			if val > best_intensity:
				best_intensity = val
				best_source = l.global_position

	# 2. Active fire patches (player / cask fire).
	var patches: Variant = game.get("active_fire_patches")
	if patches is Array:
		for patch in patches:
			if not patch is Dictionary or float(patch.get("time_left", 0.0)) <= 0.0:
				continue
			var node := patch.get("node") as Node3D
			if not is_instance_valid(node):
				continue
			var val := _eval_omni(space, node.global_position + Vector3.UP * 0.5, sample_pt, 6.8, 1.8)
			if val > best_intensity:
				best_intensity = val
				best_source = node.global_position
				urgent = true

	# 3. Flying player spell bolts.
	var bolts: Variant = game.get("bolts")
	if bolts is Array:
		for bolt in bolts:
			if not bolt is Dictionary:
				continue
			var node := bolt.get("node") as Node3D
			if not is_instance_valid(node):
				continue
			var val := _eval_omni(space, node.global_position, sample_pt, 5.2, 1.35)
			if val > best_intensity:
				best_intensity = val
				best_source = node.global_position
				urgent = true

	# 4. Cached scene lights (including Chapter IV Hesk raft flame & player/camera lanterns).
	var quay_meta: Variant = root.get_meta("quay", {}) if is_instance_valid(root) else {}
	var raft_flame: Light3D = quay_meta.get("flame") as Light3D if quay_meta is Dictionary else null
	var extra_lights: Array = []
	var custom_lights: Variant = root.get_meta("hollow_lights", []) if is_instance_valid(root) else []
	if custom_lights is Array:
		extra_lights.append_array(custom_lights)
	if is_instance_valid(raft_flame):
		extra_lights.append(raft_flame)
	var player: Node3D = game.get("player")
	for item in rt.scene_lights + extra_lights:
		if not is_instance_valid(item):
			continue
		var l := item as Light3D
		if not is_instance_valid(l) or not l.is_visible_in_tree() or l.light_energy < 0.45:
			continue
		if bool(l.get_meta("ignore_scavenger_light", false)):
			continue
		var on_player := is_instance_valid(player) and (l == player or player.is_ancestor_of(l))
		var val := 0.0
		if l is SpotLight3D:
			var sp := l as SpotLight3D
			var reach := clampf(sp.spot_range, 4.0, 14.0)
			var to_p := sample_pt - sp.global_position
			var d := to_p.length()
			if d < reach and d > 0.01:
				var fwd := -sp.global_transform.basis.z
				var angle_deg := rad_to_deg(acos(clampf(fwd.dot(to_p / d), -1.0, 1.0)))
				if angle_deg <= sp.spot_angle + 8.0 and _light_unoccluded(space, sp.global_position, sample_pt):
					val = (1.0 - d / reach) * clampf(sp.light_energy / 2.2, 0.45, 2.0)
		elif l is OmniLight3D:
			var om := l as OmniLight3D
			var tagged := l == raft_flame or on_player or bool(l.get_meta("hollow_light", false)) or bool(l.get_meta("bright_light", false)) or l.is_in_group(&"hollow_light")
			# Ignore broad ambient room fill lights unless explicitly tagged.
			if not tagged and (om.omni_range > 12.5 or om.light_energy < 1.2):
				continue
			var r := minf(om.omni_range, 8.2 if l == raft_flame else 8.5)
			val = _eval_omni(space, om.global_position, sample_pt, r, om.light_energy / 3.0)
		if val > best_intensity:
			best_intensity = val
			best_source = l.global_position
			if on_player:
				urgent = true

	return {"intensity": best_intensity, "source": best_source, "urgent": urgent}


static func _eval_omni(space: PhysicsDirectSpaceState3D, light_pos: Vector3, sample_pt: Vector3, radius: float, strength: float) -> float:
	if radius <= 0.05:
		return 0.0
	var d := light_pos.distance_to(sample_pt)
	if d >= radius:
		return 0.0
	if not _light_unoccluded(space, light_pos, sample_pt):
		return 0.0
	return (1.0 - d / radius) * clampf(strength, 0.3, 2.2)


static func _light_unoccluded(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	if space == null:
		return true
	var query := PhysicsRayQueryParameters3D.create(from, to, LAYER_WORLD)
	return space.intersect_ray(query).is_empty()


# =============================================================================
# Fair Telegraphs, Attacks & Skirmish Resolution
# =============================================================================

static func _begin_attack(enemy: CharacterBody3D, target: Node3D, kind: String, attack: String, direction: Vector3) -> void:
	var duration := 0.56
	match attack:
		"lunge":
			duration = 0.52
		"shield_charge":
			duration = 0.70
		"cast":
			duration = 0.58
		"melee":
			match kind:
				"executioner": duration = 0.62
				"stalker": duration = 0.38
				"shrieker": duration = 0.42
				_: duration = 0.50
	enemy.set_meta("pending", attack)
	enemy.set_meta("windup", duration)
	enemy.set_meta("windup_max", duration)
	enemy.set_meta("attack_target", target)
	if attack in ["lunge", "shield_charge"] and not direction.is_zero_approx():
		enemy.set_meta("rush_direction", direction)
		enemy.look_at(enemy.global_position + direction, Vector3.UP)


static func _resolve_attack_target(game, enemy: CharacterBody3D, player: CharacterBody3D) -> Node3D:
	var stored: Variant = enemy.get_meta("attack_target", null)
	if is_instance_valid(stored) and stored is Node3D and not stored.is_queued_for_deletion():
		if stored == player:
			return player if game.hp > 0 else null
		if stored is CharacterBody3D and game.enemies.has(stored):
			return stored
	return null


static func _release_attack(game, rt: Dictionary, st: Dictionary, enemy: CharacterBody3D, target: Node3D, player: CharacterBody3D, rig: Node3D, kind: String, attack: String, clock: float) -> void:
	var is_player := target == player
	var recovery := 1.45
	match kind:
		"stalker": recovery = 0.95 if is_player else 1.75
		"shrieker": recovery = 1.05 if is_player else 1.85
		"acolyte": recovery = 1.95 if is_player else 2.45
		"executioner": recovery = 1.7 if is_player else 2.25
	enemy.set_meta("attack", recovery)

	match attack:
		"lunge", "shield_charge":
			_slash(rig, BLOOD if attack == "lunge" else Color("ffc888"))
			enemy.set_meta("rush_timer", 0.46 if attack == "lunge" else 0.62)
			enemy.set_meta("rush_kind", attack)
			enemy.set_meta("rush_target", target)
			if game.has_method("_sound_at"):
				game._sound_at("axe" if attack == "lunge" else "maul", enemy.global_position)
		"melee":
			_slash(rig, WATCH_TINT if str(enemy.get_meta("faction", "")) == "watch" else BLOOD)
			var reach := 3.0 if kind == "executioner" else 2.85
			if _flat(target.global_position - enemy.global_position).length() <= reach and _can_attack_target(enemy, target, attack):
				if is_player:
					var dmg := 17 if kind == "stalker" else (20 if kind == "executioner" else 12)
					game._hurt(dmg, enemy.global_position, BLOOD, enemy)
				elif target is CharacterBody3D:
					var sdmg := 12 if kind == "executioner" else (11 if kind == "stalker" else 9)
					_apply_skirmish_hit(game, rt, st, enemy, target as CharacterBody3D, sdmg, clock)
		"cast":
			if not _can_attack_target(enemy, target, attack):
				return
			if is_player:
				game._enemy_cast(enemy, false)
			elif target is CharacterBody3D:
				_spawn_skirmish_bolt(game, rt, enemy, target as CharacterBody3D)


static func _update_rush(game, rt: Dictionary, st: Dictionary, enemy: CharacterBody3D, player: CharacterBody3D, delta: float, clock: float) -> void:
	var attack := str(enemy.get_meta("rush_kind", "lunge"))
	var direction: Vector3 = enemy.get_meta("rush_direction", Vector3.ZERO)
	var speed := 10.6 if attack == "lunge" else 12.2
	var time_left := _tick_timer(enemy, &"rush_timer", delta)
	var next_probe := enemy.global_position + direction * 1.15
	if _in_hole(next_probe, 0.72) or not _has_footing_at(enemy, next_probe):
		enemy.set_meta("rush_timer", 0.0)
		_move_unit(enemy, Vector3.ZERO, delta, 40.0)
		return
	_move_unit(enemy, direction * speed, delta, 75.0)
	var target: Variant = enemy.get_meta("rush_target", null)
	if is_instance_valid(target) and target is Node3D and not target.is_queued_for_deletion():
		var offset: Vector3 = (target as Node3D).global_position - enemy.global_position
		var in_front := _flat(offset).normalized().dot(direction) > 0.2
		if in_front and _flat(offset).length() <= 2.0 and _can_attack_target(enemy, target as Node3D, attack):
			enemy.set_meta("rush_timer", 0.0)
			if target == player:
				game._hurt(16 if attack == "lunge" else 24, enemy.global_position, BLOOD, enemy)
			elif target is CharacterBody3D:
				_apply_skirmish_hit(game, rt, st, enemy, target as CharacterBody3D, 13 if attack == "shield_charge" else 10, clock)
			return
	if time_left <= 0.0 or enemy.is_on_wall():
		enemy.set_meta("rush_timer", 0.0)
		if attack == "shield_charge" and enemy.is_on_wall() and target == player:
			# Only self-stagger on wall crash during player combat (not NPC skirmish).
			enemy.set_meta("stagger", 0.6)
			enemy.velocity.x *= 0.15
			enemy.velocity.z *= 0.15


static func _spawn_skirmish_bolt(game, rt: Dictionary, source: CharacterBody3D, target: CharacterBody3D) -> void:
	var origin := source.global_position + Vector3.UP * 1.55
	var aim := target.global_position + Vector3.UP * 1.1
	var dir := (aim - origin).normalized()
	if dir.is_zero_approx():
		return
	var orb: Node3D = null
	if game.has_method("_spell_orb"):
		orb = game._spell_orb(origin, "curse", false)
		for child in orb.get_children():
			if child is Light3D:
				child.set_meta("ignore_scavenger_light", true)
	rt.bolts.append({
		"node": orb,
		"pos": origin,
		"source": source,
		"faction": str(source.get_meta("faction", "scavenger")),
		"dir": dir,
		"speed": 14.0,
		"life": 2.4,
		"damage": 10,
	})
	if game.has_method("_sound_at"):
		game._sound_at("cast", source.global_position, 0.92)


static func _step_skirmish_bolts(game, rt: Dictionary, st: Dictionary, delta: float) -> void:
	var bolts: Array = rt.bolts
	if bolts.is_empty():
		return
	var root: Node3D = rt.root
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state if is_instance_valid(root) and root.get_world_3d() != null else null
	var clock: float = float(rt.clock)
	for i in range(bolts.size() - 1, -1, -1):
		var bolt: Dictionary = bolts[i]
		var from: Vector3 = bolt.pos
		var to: Vector3 = from + Vector3(bolt.dir) * float(bolt.speed) * delta
		var hit_done := false
		if space != null:
			var query := PhysicsRayQueryParameters3D.create(from, to, LAYER_WORLD | LAYER_ENEMY)
			var src: CharacterBody3D = bolt.source if is_instance_valid(bolt.source) else null
			if is_instance_valid(src):
				query.exclude = [src.get_rid()]
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				var col: Object = hit.collider
				if col is CharacterBody3D and game.enemies.has(col):
					var foe := col as CharacterBody3D
					if str(foe.get_meta("faction", "")) != str(bolt.faction):
						_apply_skirmish_hit(game, rt, st, src, foe, int(bolt.damage), clock)
				if game.has_method("_spell_impact"):
					game._spell_impact(hit.position, VIOLET)
				hit_done = true
		bolt.pos = to
		var node := bolt.node as Node3D
		if is_instance_valid(node):
			node.global_position = to
		bolt.life = float(bolt.life) - delta
		if hit_done or float(bolt.life) <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
			bolts.remove_at(i)


static func _apply_skirmish_hit(game, rt: Dictionary, st: Dictionary, attacker: CharacterBody3D, target: CharacterBody3D, damage: int, clock: float) -> void:
	if not is_instance_valid(target) or not game.enemies.has(target):
		return
	var final_dmg := damage
	# Executioner's shield absorbs half of frontal skirmish blows.
	if bool(target.get_meta("has_shield", false)) and is_instance_valid(attacker):
		var fwd := -target.global_transform.basis.z
		var from_atk := _flat(attacker.global_position - target.global_position).normalized()
		if fwd.dot(from_atk) > 0.25:
			final_dmg = maxi(3, int(round(float(damage) * 0.5)))
			var sh := maxf(10.0, float(target.get_meta("shield_hp", CombatSystems.SHIELD_HP)) - float(damage))
			target.set_meta("shield_hp", sh)
	var health := int(target.get_meta("hp", 65)) - final_dmg
	target.set_meta("hp", health)
	target.set_meta("hit_flash", 1.0)
	target.set_meta("_skirmish_flash_at", clock)
	rt.skirmish_hits = int(rt.skirmish_hits) + 1

	# Emit skirmish clatter so nearby Watch hear the fight.
	var noise_entry := {"pos": target.global_position, "radius": 18.0, "strength": 1.6, "ttl": 3.5, "source_id": target.get_instance_id()}
	game.noise_events.append(noise_entry)
	if game.has_method("_sound_at"):
		game._sound_at("hit", target.global_position, 1.05)

	# Small non-staggering shove (never triggers tide lift for free!).
	if is_instance_valid(attacker) and health > 0:
		var away := _flat(target.global_position - attacker.global_position).normalized()
		if not away.is_zero_approx() and not _in_hole(target.global_position + away * 0.9, 0.85):
			target.velocity.x += away.x * 2.4
			target.velocity.z += away.z * 2.4
	if health > 0 and str(target.get_meta("faction", "")) == "scavenger":
		var max_hp := maxi(1, int(target.get_meta("max_hp", 65)))
		if float(health) / float(max_hp) <= 0.38 and float(target.get_meta("player_aggro", 0.0)) <= 0.0:
			target.set_meta("disengage_timer", 3.0)

	if health <= 0:
		var away_dir := _flat(target.global_position - attacker.global_position).normalized() if is_instance_valid(attacker) else Vector3.BACK
		_apply_internal_damage(game, st, target, final_dmg, away_dir, true)


static func _apply_internal_damage(game, st: Dictionary, target: CharacterBody3D, damage: int, away_dir: Vector3, already_reduced: bool = false) -> void:
	if not is_instance_valid(target) or not game.enemies.has(target):
		return
	var health := int(target.get_meta("hp", 0))
	if not already_reduced:
		health -= damage
		target.set_meta("hp", health)
	if health > 0:
		return
	var warning: Node3D = target.get_meta("warning") if target.has_meta("warning") else null
	if is_instance_valid(warning):
		warning.visible = false
	var eid := str(target.get_meta("id", ""))
	if not eid.is_empty():
		if st.get("dead") is Array and not (st.dead as Array).has(eid):
			(st.dead as Array).append(eid)
		if game.has_method("_state"):
			var gst: Variant = game._state()
			if gst is Dictionary and gst.get("dead") is Array and not (gst.dead as Array).has(eid):
				(gst.dead as Array).append(eid)
	target.collision_layer = 0
	target.collision_mask = 0
	game.enemies.erase(target)
	if game.get("bosses") is Array:
		game.bosses.erase(target)
	if is_instance_valid(game.get("level_root")) and game.get("mats") is Dictionary and game.get("rng") is RandomNumberGenerator:
		var mats: Dictionary = game.mats
		if mats.has("blood"):
			Visuals.spawn_gibs(game.level_root, target.global_position + Vector3.UP * 0.9, away_dir, mats.blood, game.rng, 7, "blood")
	target.queue_free()


# =============================================================================
# Safe Navigation, Hole Avoidance, Steering & Helpers
# =============================================================================

static func _in_hole(pos: Vector3, margin: float = HOLE_MARGIN) -> bool:
	return absf(pos.x) < HOLE_HALF + margin and absf(pos.z) < HOLE_HALF + margin


static func _clamp_to_safe_hub(pos: Vector3) -> Vector3:
	var p := Vector3(pos.x, 0.0, pos.z)
	if absf(p.x) > HUB_HALF_X - 0.8 and absf(p.z) <= BRIDGE_HALF_Z - 0.65:
		p.x = clampf(p.x, -(BRIDGE_MAX_X - 0.9), BRIDGE_MAX_X - 0.9)
		p.z = clampf(p.z, -(BRIDGE_HALF_Z - 0.85), BRIDGE_HALF_Z - 0.85)
		return p
	p.x = clampf(p.x, -(HUB_HALF_X - 0.9), HUB_HALF_X - 0.9)
	p.z = clampf(p.z, -(HUB_HALF_Z - 0.9), HUB_HALF_Z - 0.9)
	if _in_hole(p, HOLE_MARGIN + 0.35):
		var edge := HOLE_HALF + HOLE_MARGIN + 0.6
		if absf(p.x) >= absf(p.z):
			p.x = edge if p.x >= 0.0 else -edge
		else:
			p.z = edge if p.z >= 0.0 else -edge
	return p


static func _route_around_hole(from: Vector3, to: Vector3) -> Vector3:
	# Funnel through bridge mouths when crossing between hub and cross bridges.
	var from_bridge := absf(from.x) > BRIDGE_MIN_X
	var to_bridge := absf(to.x) > BRIDGE_MIN_X
	if from_bridge != to_bridge:
		var side_sign := -1.0 if (from.x < 0.0 if from_bridge else to.x < 0.0) else 1.0
		var mouth := Vector3(side_sign * 14.2, 0.0, clampf(to.z if from_bridge else from.z, -1.6, 1.6))
		if _flat(mouth - from).length() > 1.25:
			to = mouth
	if not _segment_hits_hole(from, to, HOLE_MARGIN + 0.15):
		return to - from
	var c := HOLE_HALF + HOLE_MARGIN + 0.85
	var corners := [
		Vector3(-c, 0.0, -c),
		Vector3(c, 0.0, -c),
		Vector3(c, 0.0, c),
		Vector3(-c, 0.0, c),
	]
	var best_corner: Vector3 = corners[0]
	var best_cost := INF
	for corner: Vector3 in corners:
		if _segment_hits_hole(from, corner, HOLE_MARGIN - 0.1):
			continue
		var cost := _flat(corner - from).length() + _flat(to - corner).length()
		if cost < best_cost:
			best_cost = cost
			best_corner = corner
	return best_corner - from


static func _segment_hits_hole(a: Vector3, b: Vector3, margin: float) -> bool:
	var h := HOLE_HALF + margin
	var p0 := Vector2(a.x, a.z)
	var p1 := Vector2(b.x, b.z)
	var d := p1 - p0
	var tmin := 0.0
	var tmax := 1.0
	for axis in 2:
		var orig := p0.x if axis == 0 else p0.y
		var dir := d.x if axis == 0 else d.y
		if absf(dir) < 0.0001:
			if orig < -h or orig > h:
				return false
		else:
			var t1 := (-h - orig) / dir
			var t2 := (h - orig) / dir
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return false
	return true


static func _steer_safe(enemy: CharacterBody3D, desired: Vector3, side: float) -> Vector3:
	var speed := desired.length()
	var dir := desired.normalized()
	if _direction_safe(enemy, dir):
		return desired
	for angle: float in [0.75, 1.35, 2.0]:
		for s: float in [side, -side]:
			var candidate := dir.rotated(Vector3.UP, s * angle)
			if _direction_safe(enemy, candidate):
				return candidate * speed
	return Vector3.ZERO


static func _direction_safe(enemy: CharacterBody3D, dir: Vector3) -> bool:
	var from := enemy.global_position + Vector3.UP * 0.85
	var probe := enemy.global_position + dir * 1.25
	if _in_hole(probe, 0.72):
		return false
	if absf(probe.x) > BRIDGE_MAX_X - 0.45:
		return false
	if absf(probe.x) > HUB_HALF_X + 0.35 and absf(probe.z) > BRIDGE_HALF_Z - 0.55:
		return false
	if _ray_blocked(enemy, from, from + dir * 1.25):
		return false
	return _has_footing_at(enemy, probe)


static func _has_footing_at(enemy: CharacterBody3D, point: Vector3) -> bool:
	var world := enemy.get_world_3d()
	if world == null:
		return true
	var from := Vector3(point.x, enemy.global_position.y + 0.9, point.z)
	var to := Vector3(point.x, enemy.global_position.y - 1.4, point.z)
	var hit := world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, LAYER_WORLD))
	return not hit.is_empty() and hit.normal.y > 0.7


static func _try_scavenger_blink(game, enemy: CharacterBody3D, threat_pos: Vector3) -> bool:
	var away := _flat(enemy.global_position - threat_pos).normalized()
	if away.is_zero_approx():
		away = Vector3.RIGHT
	for angle: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var dir := away.rotated(Vector3.UP, angle)
		var landing := enemy.global_position + dir * 4.2
		if _in_hole(landing, 0.95) or absf(landing.x) > HUB_HALF_X - 0.8 or absf(landing.z) > HUB_HALF_Z - 0.8:
			continue
		if enemy.test_move(enemy.global_transform, dir * 4.2):
			continue
		if not _has_footing_at(enemy, landing):
			continue
		var start := enemy.global_position
		enemy.global_position = Vector3(landing.x, start.y, landing.z)
		enemy.velocity = Vector3.ZERO
		if game.has_method("_sound_at"):
			game._sound_at("cast", enemy.global_position, 1.45)
		return true
	return false


static func _move_unit(enemy: CharacterBody3D, desired: Vector3, delta: float, acceleration: float = 12.0) -> void:
	var horiz := _flat(enemy.velocity).move_toward(desired, delta * acceleration)
	enemy.velocity.x = horiz.x
	enemy.velocity.z = horiz.z
	if not enemy.is_on_floor():
		enemy.velocity.y -= GRAVITY * delta
	elif enemy.velocity.y < 0.0:
		enemy.velocity.y = 0.0
	enemy.move_and_slide()


static func _separation(enemies: Array, enemy: CharacterBody3D) -> Vector3:
	var force := Vector3.ZERO
	for entry in enemies:
		var neighbor := entry as CharacterBody3D
		if not is_instance_valid(neighbor) or neighbor == enemy or neighbor.is_queued_for_deletion():
			continue
		var diff := enemy.global_position - neighbor.global_position
		if absf(diff.y) > 1.5:
			continue
		var d := _flat(diff).length()
		if d < SEPARATION_RADIUS and d > 0.001:
			force += _flat(diff).normalized() * (1.0 - d / SEPARATION_RADIUS) * 2.2
	return force.limit_length(1.6)


static func _can_attack_target(enemy: CharacterBody3D, target: Node3D, attack: String) -> bool:
	if attack == "cast":
		return _clear_los(enemy, target, 1.55)
	return absf(target.global_position.y - enemy.global_position.y) <= 1.45 and _clear_los(enemy, target, 1.05)


static func _clear_los(enemy: CharacterBody3D, target: Node3D, height: float) -> bool:
	return not _ray_blocked(enemy, enemy.global_position + Vector3.UP * height, target.global_position + Vector3.UP * height)


static func _ray_blocked(enemy: CharacterBody3D, from: Vector3, to: Vector3) -> bool:
	var world := enemy.get_world_3d()
	if world == null:
		return false
	return not world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, LAYER_WORLD)).is_empty()


static func _animate_unit(game, enemy: CharacterBody3D, player: CharacterBody3D, rig: Node3D, clock: float, progress: float, glint: float) -> void:
	if not is_instance_valid(rig):
		return
	var movement := _flat(enemy.velocity)
	var speed := movement.length()
	Meshes3D.animate_enemy_rig(rig, clock, speed, progress, false, false, movement, glint)
	var nearby := is_instance_valid(player) and enemy.global_position.distance_squared_to(player.global_position) < 14.0 * 14.0
	var health := float(enemy.get_meta("hp", 1)) / maxf(1.0, float(enemy.get_meta("max_hp", 1)))
	var shield := float(enemy.get_meta("shield_hp", CombatSystems.SHIELD_HP)) / CombatSystems.SHIELD_HP if bool(enemy.get_meta("has_shield", false)) else 0.0
	Meshes3D.update_enemy_bars(rig, clampf(health, 0.0, 1.0), shield, nearby and (health < 1.0 or shield > 0.0))
	if bool(rig.get_meta("step_triggered", false)):
		rig.set_meta("step_triggered", false)
		if nearby and enemy.is_on_floor() and game.has_method("_sound_at"):
			var pitch := lerpf(0.75, 1.18, clampf(speed / 5.0, 0.0, 1.0))
			game._sound_at("step", enemy.global_position, pitch)


static func _tint_warning_ring(enemy: CharacterBody3D, tint: Color) -> void:
	var warning: Node3D = enemy.get_meta("warning") if enemy.has_meta("warning") else null
	if not is_instance_valid(warning):
		return
	var mesh_node := warning as MeshInstance3D
	if mesh_node == null and warning.get_child_count() > 0:
		mesh_node = warning.get_child(0) as MeshInstance3D
	if mesh_node == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.72)
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_node.material_override = mat


static func _slash(rig: Node3D, color: Color) -> void:
	if is_instance_valid(rig):
		Meshes3D.trigger_slash_arc(rig, color)


static func _tick_timer(enemy: CharacterBody3D, key: StringName, delta: float) -> float:
	var timer := maxf(0.0, float(enemy.get_meta(key, 0.0)) - delta)
	enemy.set_meta(key, timer)
	return timer


static func _strafe_sign(enemy: CharacterBody3D, delta: float) -> float:
	var sign_value := float(enemy.get_meta("strafe_sign", 1.0))
	if _tick_timer(enemy, &"strafe_time", delta) <= 0.0:
		sign_value = -sign_value
		enemy.set_meta("strafe_sign", sign_value)
		enemy.set_meta("strafe_time", 1.4 + float(enemy.get_instance_id() % 9) * 0.09)
	return sign_value


static func _face(enemy: CharacterBody3D, direction: Vector3, delta: float) -> void:
	if _flat(direction).length_squared() > 0.0064:
		var yaw := atan2(-direction.x, -direction.z)
		enemy.rotation.y = lerp_angle(enemy.rotation.y, yaw, minf(1.0, delta * 9.0))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


# =============================================================================
# Watch Stalker Tactical Deepening (Slice 1) — blackboard, flank, recovery
# =============================================================================

static func _watch_config() -> Dictionary:
	if not _watch_cfg_cache.is_empty():
		return _watch_cfg_cache
	var cfg: Dictionary = {
		"hearing": 24.0,
		"search_seconds": 4.0,
		"flank_distance": 3.5,
		"flank_cooldown": 6.0,
	}
	if FileAccess.file_exists(WATCH_CFG_PATH):
		var f := FileAccess.open(WATCH_CFG_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				for key: String in cfg.keys():
					var v: Variant = (parsed as Dictionary).get(key)
					if v is float or v is int:
						var fv := float(v)
						if is_finite(fv) and fv > 0.0:
							cfg[key] = fv
	_watch_cfg_cache = cfg
	return cfg


static func _maintain_stalker_blackboard(game, enemy: CharacterBody3D, target: Node3D, target_is_player: bool, clock: float, delta: float) -> AIBlackboard:
	var bb: AIBlackboard = enemy.get_meta("blackboard") if enemy.has_meta("blackboard") else null
	if bb == null:
		bb = AIBlackboard.new()
		bb.last_position = enemy.global_position
		enemy.set_meta("blackboard", bb)
	bb.tick(delta)

	var engaged: bool = is_instance_valid(target)
	if engaged and _clear_los(enemy, target, 1.15):
		bb.last_known = target.global_position
		bb.threat = target.global_position
		bb.threat_is_player = target_is_player
		bb.sighting_memory = float(_watch_config().search_seconds)
		bb.last_sighted = clock
	elif float(enemy.get_meta("search_time", 0.0)) > 0.0:
		bb.last_known = Vector3(enemy.get_meta("sound_target", bb.last_known))
		bb.threat = bb.last_known

	# Perception keeps ticking while a committed maneuver runs.
	var underway := bb.maneuver_time > 0.0 and _flat(enemy.global_position - bb.maneuver_goal).length() > .45
	if not engaged:
		bb.flank_telegraph = 0.0
	if underway and bb.mode == AIBlackboard.MODE_RETREAT:
		bb.stuck_time = 0.0
	elif engaged:
		if not underway or bb.mode != AIBlackboard.MODE_FLANK:
			bb.mode = AIBlackboard.MODE_ENGAGE
	elif float(enemy.get_meta("search_time", 0.0)) > 0.0:
		bb.mode = AIBlackboard.MODE_INVESTIGATE
	elif bb.sighting_memory > 0.0:
		bb.mode = AIBlackboard.MODE_SEARCH
	else:
		bb.mode = AIBlackboard.MODE_PATROL

	# Emit once on the patrol/investigate -> engaged (alert) transition only.
	if engaged and not bb.alerted:
		bb.alerted = true
		_emit_enemy_alerted(game, enemy)
	elif not engaged:
		bb.alerted = false

	return bb


static func _emit_enemy_alerted(game, enemy: CharacterBody3D) -> void:
	var bus: Variant = game.get("depth_bus")
	if bus == null:
		return
	if bus is Object and bus.has_signal("enemy_alerted"):
		bus.enemy_alerted.emit(str(enemy.get_meta("id", "")), enemy.global_position)


static func _stalker_flank_move(game, enemy: CharacterBody3D, target: Node3D, offset: Vector3, dist: float, toward: Vector3, side: Vector3, strafe: float, rig: Node3D, warning: Node3D, bb: AIBlackboard) -> Dictionary:
	var cfg := _watch_config()
	var desired := toward * (4.3 if dist > 1.85 else 0.0) + side * strafe * 0.9
	var attack := ""
	var facing := offset

	# Commit to a readable, telegraphed flank when there is room to circle.
	if bb.flank_cooldown <= 0.0 and dist >= FLANK_MIN_DIST and dist <= FLANK_MAX_DIST and not _in_hole(enemy.global_position, 1.2):
		bb.flank_cooldown = float(cfg.flank_cooldown)
		bb.flank_telegraph = FLANK_TELEGRAPH
		bb.flank_sign = -bb.flank_sign
		bb.mode = AIBlackboard.MODE_FLANK
		bb.maneuver_goal = _flank_point(enemy, target.global_position, bb.flank_sign, float(cfg.flank_distance))
		bb.maneuver_time = FLANK_TELEGRAPH + 1.1
		if is_instance_valid(rig):
			Meshes3D.trigger_sonar_pulse(rig)
		if game.has_method("_sound_at"):
			game._sound_at("stalker", enemy.global_position, 1.0)

	if bb.flank_telegraph > 0.0:
		desired = Vector3.ZERO
		if is_instance_valid(warning):
			warning.visible = true
		enemy.set_meta("ai_state", "flank_telegraph")
	elif bb.mode == AIBlackboard.MODE_FLANK:
		var routed := _route_around_hole(enemy.global_position, bb.maneuver_goal)
		desired = _flat(routed).normalized() * 4.3
		enemy.set_meta("ai_state", "flank")
		if dist <= 2.65:
			attack = "melee"
			bb.mode = AIBlackboard.MODE_ENGAGE
	else:
		if dist <= 2.65:
			attack = "melee"

	return {"desired": desired, "facing": facing, "attack": attack}


static func _flank_point(enemy: CharacterBody3D, threat: Vector3, sign: float, distance: float) -> Vector3:
	var away := _flat(enemy.global_position - threat).normalized()
	if away.is_zero_approx():
		away = Vector3.RIGHT
	var side := away.cross(Vector3.UP)
	return _clamp_to_safe_hub(threat + away * distance * .25 + side * sign * distance)


static func _stalker_recovery(enemy: CharacterBody3D, bb: AIBlackboard, desired: Vector3, delta: float) -> Vector3:
	var flat_desired := _flat(desired)
	var moved := _flat(enemy.global_position - bb.last_position).length()
	bb.last_position = enemy.global_position
	var speed := flat_desired.length()
	if speed > 0.5 and moved < speed * delta * 0.25:
		bb.stuck_time += delta
	else:
		bb.stuck_time = maxf(0.0, bb.stuck_time - delta * 2.0)

	if bb.stuck_time > STUCK_TIME_LIMIT:
		# Blocked or stuck: fall back toward home, then resume.
		bb.stuck_time = 0.0
		bb.mode = AIBlackboard.MODE_RETREAT
		var home: Vector3 = enemy.get_meta("home_pos", enemy.global_position)
		bb.maneuver_goal = _clamp_to_safe_hub(home)
		if _flat(home - enemy.global_position).length() < 1.2:
			bb.maneuver_goal = _clamp_to_safe_hub(enemy.global_position - flat_desired.normalized() * 2.0)
		bb.maneuver_time = 1.4
		bb.flank_telegraph = 0.0
		return Vector3.ZERO
	return desired
