class_name CombatCues
extends RefCounted

## Diegetic combat feel & spatial anticipation cues for eligible stock nonbosses.
##
## Public API:
##   CombatCues.step(game, enemy, delta)    -- called after EnemyAI.update_all per eligible stock nonboss
##   CombatCues.resisted(game, enemy, kind) -- called at resisted control impact
##
## Strictly read-only on enemy/combat state: never mutates HP, timers, velocity,
## transforms, meta, warning rings, camera shake, or HUD text. Owns a single
## child Node3D ("combat_cues") per active enemy so cleanup is automatic on free.

const CombatSystems = preload("res://scripts/combat_systems.gd")
const CUE_SHADER := preload("res://shaders/combat_cues.gdshader")

const RIG_NAME := &"combat_cues"
const LAYER_WORLD := CombatSystems.LAYER_WORLD

# Culling & throttling thresholds.
const MAX_CUE_DIST := 26.0
const MAX_CUE_DIST_SQ := MAX_CUE_DIST * MAX_CUE_DIST
const MAX_CUE_Y := 7.5
const AUDIO_MAX_DIST := 20.0
const AUDIO_MAX_DIST_SQ := AUDIO_MAX_DIST * AUDIO_MAX_DIST
const LOS_INTERVAL := 0.10
const LANE_RAY_INTERVAL := 0.06

# Cue timing constants.
const RESIST_DURATION := 0.38
const RESIST_BRACE_DURATION := 0.28
const RESIST_VISUAL_COOLDOWN := 0.14
const RESIST_AUDIO_COOLDOWN := 0.28
const INTERRUPT_BURST_TIME := 0.28
const GLOBAL_ANTICIPATION_COOLDOWN := 0.14
const GLOBAL_FEEDBACK_COOLDOWN := 0.12

# Shader mode constants (matching shaders/combat_cues.gdshader).
const MODE_MELEE := 0
const MODE_LANE := 1
const MODE_NOVA := 2
const MODE_RECOVERY := 3
const MODE_STAGGER := 4
const MODE_RETICLE := 5
const MODE_SIGHTLINE := 6
const MODE_SIGIL := 7
const MODE_POSTURE := 8

# Palette tuned to Ashen Gate's gothic ember / brass / arcane / iron register.
const COL_MELEE := Color("e8482c")
const COL_MELEE_HEAVY := Color("eb6a34")
const COL_CINDER := Color("ff7828")
const COL_PARRY_GOLD := Color("ffd04a")
const COL_LUNGE := Color("f04630")
const COL_SHIELD_CHARGE := Color("f59c3d")
const COL_ARCANE := Color("c478ff")
const COL_ARCANE_BRIGHT := Color("eed8ff")
const COL_RECOVERY := Color("76bfd0")
const COL_RECOVERY_ACCENT := Color("d0c294")
const COL_STAGGER := Color("e4be72")
const COL_COUNTER := Color("ffdd7c")
const COL_COUNTER_BRIGHT := Color("fff2c4")
const COL_FLANK := Color("db8b66")
const COL_BRACE := Color("8ab4cf")
const COL_RESIST_FROST := Color("ff943c")
const COL_RESIST_FROST_ACCENT := Color("9beeff")
const COL_RESIST_SHOCK := Color("6be6ff")
const COL_RESIST_POISE := Color("e8bc68")
const COL_RESIST_ANCHOR := Color("9fc2dc")
const COL_RESIST_SHIELD := Color("f0c470")
const COL_RESIST_DEFAULT := Color("c8d4e0")

static var _centered_plane: ArrayMesh
static var _lane_plane: ArrayMesh
static var _billboard_quad: ArrayMesh
static var _crossed_ribbon: ArrayMesh
static var _last_audio_clock: Dictionary = {}


class CueRig extends Node3D:
	var built: bool = false
	var ground_cue: MeshInstance3D
	var lane_cue: MeshInstance3D
	var chest_cue: MeshInstance3D
	var sight_cue: MeshInstance3D
	var resist_cue: MeshInstance3D
	var ground_mat: ShaderMaterial
	var lane_mat: ShaderMaterial
	var chest_mat: ShaderMaterial
	var sight_mat: ShaderMaterial
	var resist_mat: ShaderMaterial

	var prev_windup: float = 0.0
	var prev_rush: float = 0.0
	var prev_stagger: float = 0.0
	var prev_pending: String = ""

	var stagger_max: float = 0.0
	var is_counter_opening: bool = false
	var interrupt_burst: float = 0.0
	var rush_max: float = 0.0
	var recovery_active: bool = false
	var recovery_max: float = 0.0

	var resist_timer: float = 0.0
	var resist_duration: float = RESIST_DURATION
	var resist_brace_timer: float = 0.0
	var resist_color: Color = COL_RESIST_DEFAULT
	var resist_accent: Color = COL_COUNTER_BRIGHT
	var resist_fx_scale: float = 1.0
	var resist_motion_scale: float = 1.0
	var last_resist_visual_t: float = -999.0
	var last_resist_audio_t: float = -999.0

	var los_visible: bool = true
	var los_timer: float = 0.0
	var lane_length: float = 4.0
	var lane_ray_timer: float = 0.0
	var clock: float = 0.0
	var last_step_frame: int = -1

	func _ready() -> void:
		set_process(false)
		set_physics_process(false)

	func _process(delta: float) -> void:
		# Fallback decay only when resisted() fired on a node not currently stepped.
		var frame := Engine.get_process_frames()
		if frame <= last_step_frame + 1:
			set_process(false)
			return
		if resist_timer <= 0.0 and resist_brace_timer <= 0.0:
			hide_all()
			set_process(false)
			return
		clock += delta
		resist_timer = maxf(0.0, resist_timer - delta)
		resist_brace_timer = maxf(0.0, resist_brace_timer - delta)
		if built and is_instance_valid(resist_cue):
			if resist_timer > 0.0:
				var p := 1.0 - resist_timer / maxf(0.05, resist_duration)
				resist_cue.visible = true
				var s := lerpf(0.88, 1.38, sqrt(clampf(p, 0.0, 1.0)))
				resist_cue.scale = Vector3(s, s, 1.0)
				resist_mat.set_shader_parameter("u_progress", clampf(p, 0.0, 1.0))
				resist_mat.set_shader_parameter("u_time", clock)
				resist_mat.set_shader_parameter("u_intensity", resist_fx_scale)
				resist_mat.set_shader_parameter("u_motion", resist_motion_scale)
			else:
				resist_cue.visible = false
		if built and is_instance_valid(ground_cue) and ground_cue.visible:
			if resist_brace_timer > 0.0:
				var bf := clampf(resist_brace_timer / RESIST_BRACE_DURATION, 0.0, 1.0)
				ground_mat.set_shader_parameter("u_intensity", 0.82 * bf * resist_fx_scale)
				ground_mat.set_shader_parameter("u_time", clock)
			else:
				ground_cue.visible = false
		if resist_timer <= 0.0 and resist_brace_timer <= 0.0:
			hide_all()
			set_process(false)

	func hide_all() -> void:
		visible = false
		if not built:
			return
		if is_instance_valid(ground_cue):
			ground_cue.visible = false
		if is_instance_valid(lane_cue):
			lane_cue.visible = false
		if is_instance_valid(chest_cue):
			chest_cue.visible = false
		if is_instance_valid(sight_cue):
			sight_cue.visible = false
		if is_instance_valid(resist_cue):
			resist_cue.visible = false


# -----------------------------------------------------------------------------
# Public API
# -----------------------------------------------------------------------------

static func step(game, enemy: CharacterBody3D, delta: float) -> void:
	if game == null or delta <= 0.0 or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return
	var rig := _find_rig(enemy)
	if not _is_eligible(enemy):
		if rig != null:
			rig.hide_all()
		return

	var viewer_pos := _viewer_position(game)
	var enemy_pos := enemy.global_position
	var to_enemy := enemy_pos - viewer_pos
	var dist_sq := to_enemy.length_squared()
	if dist_sq > MAX_CUE_DIST_SQ or absf(to_enemy.y) > MAX_CUE_Y:
		if rig != null:
			rig.hide_all()
			_sync_state_only(rig, enemy, delta)
		return

	# Read combat & tactical metadata (strictly read-only).
	var kind := str(enemy.get_meta("kind", "shrieker")).to_lower()
	var role_class := _role_class(enemy, kind)
	var tactical_mode := _read_tactical_mode(enemy)
	var windup := maxf(0.0, float(enemy.get_meta("windup", 0.0)))
	var windup_max := maxf(0.05, float(enemy.get_meta("windup_max", 0.5)))
	var pending := str(enemy.get_meta("pending", "")).to_lower().strip_edges()
	var attack := maxf(0.0, float(enemy.get_meta("attack", 0.0)))
	var rush_time := _read_rush_time(enemy)
	var stagger := maxf(0.0, float(enemy.get_meta("stagger", 0.0)))
	var elem: Variant = enemy.get_meta("elemental", null)
	var solid_frozen := _is_solid_frozen(elem)

	var has_active_state := (
		windup > 0.0
		or rush_time > 0.0
		or stagger > 0.0
		or _is_posture_mode(tactical_mode)
		or (attack >= 0.25 and tactical_mode in ["recover", "retreat", "regroup", "cooldown"])
		or (rig != null and (rig.recovery_active or rig.resist_timer > 0.0 or rig.resist_brace_timer > 0.0 or rig.prev_windup > 0.0 or rig.prev_rush > 0.0))
	)
	if not has_active_state:
		if rig != null:
			_commit_prev(rig, windup, rush_time, stagger, pending)
			rig.stagger_max = 0.0
			rig.is_counter_opening = false
			rig.hide_all()
			rig.clock += delta
			rig.last_step_frame = Engine.get_process_frames()
		return

	if rig == null:
		rig = _ensure_rig(enemy)
	rig.clock += delta
	rig.last_step_frame = Engine.get_process_frames()
	if rig.is_processing():
		rig.set_process(false)

	# Tick local cue timers.
	rig.interrupt_burst = maxf(0.0, rig.interrupt_burst - delta / INTERRUPT_BURST_TIME)
	rig.resist_timer = maxf(0.0, rig.resist_timer - delta)
	rig.resist_brace_timer = maxf(0.0, rig.resist_brace_timer - delta)
	rig.los_timer = maxf(0.0, rig.los_timer - delta)
	rig.lane_ray_timer = maxf(0.0, rig.lane_ray_timer - delta)

	# Detect state transitions before culling visuals so transitions stay clean.
	var entered_windup := windup > 0.0 and (rig.prev_windup <= 0.0 or rig.prev_pending != pending)
	var entered_rush := rush_time > 0.0 and rig.prev_rush <= 0.0
	var entered_stagger := stagger > 0.0 and rig.prev_stagger <= 0.0
	var interrupted := entered_stagger and (rig.prev_windup > 0.0 or rig.prev_rush > 0.0)
	var finished_attack := (rig.prev_windup > 0.0 or rig.prev_rush > 0.0) and windup <= 0.0 and rush_time <= 0.0 and stagger <= 0.0

	if entered_stagger:
		rig.stagger_max = maxf(stagger, 0.25)
		rig.is_counter_opening = interrupted or stagger >= 0.9
		rig.interrupt_burst = 1.0 if rig.is_counter_opening else 0.45
		rig.recovery_active = false
	elif stagger > 0.0:
		rig.stagger_max = maxf(rig.stagger_max, stagger)
		if stagger >= 0.9:
			rig.is_counter_opening = true
	else:
		rig.stagger_max = 0.0
		rig.is_counter_opening = false

	if entered_rush:
		rig.rush_max = maxf(rush_time, 0.30)
		rig.lane_ray_timer = 0.0
	elif rush_time > 0.0:
		rig.rush_max = maxf(rig.rush_max, rush_time)

	if entered_windup:
		rig.recovery_active = false
		rig.lane_ray_timer = 0.0

	if finished_attack and attack >= 0.25:
		rig.recovery_active = true
		rig.recovery_max = attack
	elif not rig.recovery_active and tactical_mode in ["recover", "retreat", "regroup", "cooldown"] and attack >= 0.25:
		rig.recovery_active = true
		rig.recovery_max = maxf(attack, 0.8)
	elif attack <= 0.05 or windup > 0.0 or rush_time > 0.0 or stagger > 0.0:
		rig.recovery_active = false

	# Cheap frustum / behind-camera cull (keep very close threats within 3.5m live).
	var behind_camera := _is_behind_camera(game, enemy_pos, dist_sq)
	if behind_camera:
		rig.hide_all()
		_commit_prev(rig, windup, rush_time, stagger, pending)
		return

	# Throttled line-of-sight check (forced on important state entry) -> no through-wall tells.
	if rig.los_timer <= 0.0 or entered_windup or entered_rush or entered_stagger:
		rig.los_visible = _has_line_of_sight(enemy, viewer_pos)
		rig.los_timer = LOS_INTERVAL

	if not rig.los_visible:
		rig.hide_all()
		_commit_prev(rig, windup, rush_time, stagger, pending)
		return

	# Visibility passed: lazily build cue meshes and gather visual scaling.
	_ensure_meshes(rig)
	rig.visible = true
	rig.ground_cue.visible = false
	rig.lane_cue.visible = false
	rig.chest_cue.visible = false
	rig.sight_cue.visible = false

	var fx_scale := _effects_scale(game)
	var motion_scale := _motion_scale(game)
	var pressure_boost := 1.12 if tactical_mode in ["press", "pressure", "commit", "charge", "pursue"] else 1.0
	var sprite_h := _sprite_height(enemy, kind)
	var base_radius := _base_radius(kind, role_class)
	var can_audio := dist_sq <= AUDIO_MAX_DIST_SQ
	var role_pitch := _role_pitch(role_class)

	# 1. Primary combat state cue (mutually exclusive hierarchy).
	if solid_frozen:
		# Frozen enemies are immobilized; sprite ice shader communicates status cleanly.
		pass
	elif stagger > 0.0:
		var prog := clampf(stagger / maxf(0.25, rig.stagger_max), 0.0, 1.0)
		var burst_val := rig.interrupt_burst * (0.55 if fx_scale < 0.7 else 1.0)
		var g_col := COL_COUNTER if rig.is_counter_opening else COL_STAGGER
		_show_ground(rig, MODE_STAGGER, base_radius * 1.18, g_col, COL_COUNTER_BRIGHT,
			prog, 0.0, burst_val, 0.95 * fx_scale, motion_scale, 0.0)
		if rig.is_counter_opening or rig.interrupt_burst > 0.05:
			var chest_s := lerpf(0.76, 1.15, rig.interrupt_burst)
			_show_chest(rig, MODE_SIGIL, Vector3(0.0, clampf(sprite_h * 0.62, 1.18, 1.82), 0.0),
				chest_s, g_col, COL_COUNTER_BRIGHT, prog, burst_val, 0.92 * fx_scale, motion_scale, 0.0)
		if interrupted and can_audio:
			_play_cue_audio(game, "feedback", "key_turn", enemy_pos + Vector3.UP * 1.2,
				1.45 * role_pitch, 18.0, -11.0, fx_scale)
	elif rush_time > 0.0:
		var rush_kind := str(enemy.get_meta("rush_kind", "")).to_lower()
		var is_heavy := rush_kind == "shield_charge" or kind == "executioner" or role_class == "heavy"
		var dir := _rush_direction(enemy)
		var speed := 13.2 if is_heavy else 11.2
		var nominal := clampf(rush_time * speed, 1.6, 8.2 if is_heavy else 5.8)
		if rig.lane_ray_timer <= 0.0:
			rig.lane_length = _clip_forward_distance(enemy, enemy_pos + Vector3.UP * 0.55, dir, nominal)
			rig.lane_ray_timer = LANE_RAY_INTERVAL
		var rem := clampf(rush_time / maxf(0.30, rig.rush_max), 0.0, 1.0)
		var lane_w := 1.65 if is_heavy else 1.15
		var lane_col := COL_SHIELD_CHARGE if is_heavy else COL_LUNGE
		_show_lane(rig, enemy, dir, lane_w, minf(rig.lane_length, nominal), lane_col, COL_PARRY_GOLD,
			rem, 0.0, 0.92 * fx_scale * pressure_boost, motion_scale, 1.0)
	elif windup > 0.0:
		var prog := clampf(1.0 - windup / windup_max, 0.0, 1.0)
		var attack_class := _classify_attack(pending, kind, role_class)
		match attack_class:
			"charge":
				var is_heavy := pending == "shield_charge" or kind == "executioner" or role_class == "heavy"
				var dir := _rush_direction(enemy)
				var nominal := 8.2 if is_heavy else 5.6
				if rig.lane_ray_timer <= 0.0:
					rig.lane_length = _clip_forward_distance(enemy, enemy_pos + Vector3.UP * 0.55, dir, nominal)
					rig.lane_ray_timer = LANE_RAY_INTERVAL
				var parry_w := 0.28
				var parry_k := clampf(1.0 - windup / parry_w, 0.0, 1.0) if windup <= parry_w else 0.0
				if fx_scale < 0.7:
					parry_k *= 0.65
				var lane_w := 1.65 if is_heavy else 1.15
				var lane_col := COL_SHIELD_CHARGE if is_heavy else COL_LUNGE
				_show_lane(rig, enemy, dir, lane_w, rig.lane_length, lane_col, COL_PARRY_GOLD,
					prog, parry_k, 0.98 * fx_scale * pressure_boost, motion_scale, 0.0)
				if entered_windup and can_audio:
					var sname := "chain_strain" if is_heavy else "stalker"
					var pitch := (1.22 if is_heavy else 1.32) * role_pitch
					_play_cue_audio(game, "anticipation", sname, enemy_pos + Vector3.UP,
						pitch, 18.0 if is_heavy else 16.0, -13.0 if is_heavy else -14.0, fx_scale)
			"ranged":
				var is_cinder := pending == "cinder_lob" or kind == "ash_sentinel"
				var launch_h := clampf(sprite_h * 0.70, 1.50, 1.95)
				if kind == "acolyte":
					launch_h = 1.65
				var r_col := COL_CINDER if is_cinder else COL_ARCANE
				var r_acc := COL_PARRY_GOLD if is_cinder else COL_ARCANE_BRIGHT
				_show_chest(rig, MODE_RETICLE, Vector3(0.0, launch_h, 0.0), 1.32,
					r_col, r_acc, prog, 0.0, 0.95 * fx_scale * pressure_boost, motion_scale, 0.0)
				_show_sightline(rig, game, enemy, launch_h, r_col, r_acc, prog,
					0.85 * fx_scale * pressure_boost, motion_scale)
				if entered_windup and can_audio:
					var sname := "cast" if is_cinder else "portal"
					var pitch := (0.78 if is_cinder else 1.48) * role_pitch
					_play_cue_audio(game, "anticipation", sname, enemy_pos + Vector3.UP * launch_h,
						pitch, 18.0, -14.0, fx_scale)
			"nova":
				_show_ground(rig, MODE_NOVA, 3.45, COL_CINDER, COL_PARRY_GOLD,
					prog, 0.0, 0.0, 0.95 * fx_scale * pressure_boost, motion_scale, 0.0)
				if entered_windup and can_audio:
					_play_cue_audio(game, "anticipation", "gear_grind", enemy_pos + Vector3.UP * 0.8,
						0.76 * role_pitch, 18.0, -13.0, fx_scale)
			_:
				var is_heavy := kind == "executioner" or kind == "ash_sentinel" or role_class == "heavy"
				var reach := 3.35 if kind == "ash_sentinel" else (2.95 if is_heavy else 2.65)
				var parry_w := 0.26 if kind == "executioner" else 0.28
				var parry_k := (0.65 + 0.35 * sin(prog * PI)) if windup <= parry_w else 0.0
				if fx_scale < 0.7:
					parry_k *= 0.65
				var m_col := COL_CINDER if kind == "ash_sentinel" else (COL_MELEE_HEAVY if is_heavy else COL_MELEE)
				_show_ground(rig, MODE_MELEE, reach, m_col, COL_PARRY_GOLD,
					prog, parry_k, 0.0, 0.96 * fx_scale * pressure_boost, motion_scale, 1.0 if is_heavy else 0.0)
				if entered_windup and can_audio:
					var sname := "lever" if is_heavy else "key_turn"
					var pitch := (0.74 if is_heavy else (0.95 if kind == "stalker" else 0.84)) * role_pitch
					_play_cue_audio(game, "anticipation", sname, enemy_pos + Vector3.UP * 1.1,
						pitch, 16.0 if is_heavy else 15.0, -14.0 if is_heavy else -15.0, fx_scale)
	elif rig.recovery_active and attack > 0.05:
		var rem := clampf(attack / maxf(0.10, rig.recovery_max), 0.0, 1.0)
		var fade := smoothstep(0.05, 0.22, attack)
		_show_ground(rig, MODE_RECOVERY, base_radius * 1.06, COL_RECOVERY, COL_RECOVERY_ACCENT,
			rem, 0.0, 0.0, 0.62 * fade * fx_scale, motion_scale, 0.0)
	elif _is_posture_mode(tactical_mode) and dist_sq <= 16.0 * 16.0:
		_show_tactical_posture(rig, enemy, tactical_mode, kind, base_radius, sprite_h, fx_scale, motion_scale)

	# 2. Resisted control impact overlay (can display cleanly alongside any active state).
	if rig.resist_timer > 0.0:
		var rp := clampf(1.0 - rig.resist_timer / maxf(0.05, rig.resist_duration), 0.0, 1.0)
		var rs := lerpf(0.88, 1.38, sqrt(rp))
		rig.resist_cue.visible = true
		rig.resist_cue.position = Vector3(0.0, clampf(sprite_h * 0.58, 1.12, 1.72), 0.0)
		rig.resist_cue.scale = Vector3(rs, rs, 1.0)
		rig.resist_mat.set_shader_parameter("u_mode", MODE_SIGIL)
		rig.resist_mat.set_shader_parameter("u_aux", 1.0)
		rig.resist_mat.set_shader_parameter("u_progress", rp)
		rig.resist_mat.set_shader_parameter("u_color", rig.resist_color)
		rig.resist_mat.set_shader_parameter("u_accent", rig.resist_accent)
		rig.resist_mat.set_shader_parameter("u_intensity", 1.02 * fx_scale)
		rig.resist_mat.set_shader_parameter("u_motion", motion_scale)
		rig.resist_mat.set_shader_parameter("u_time", rig.clock)
		rig.resist_mat.set_shader_parameter("u_billboard", 1.0)
	else:
		rig.resist_cue.visible = false

	# Foot-anchor brace flash for resisted push/repulse/poise when ground_cue is otherwise free.
	if rig.resist_brace_timer > 0.0 and not rig.ground_cue.visible and not rig.lane_cue.visible:
		var bf := clampf(rig.resist_brace_timer / RESIST_BRACE_DURATION, 0.0, 1.0)
		_show_ground(rig, MODE_POSTURE, base_radius * 1.15, rig.resist_color, rig.resist_accent,
			bf, 0.0, 0.0, 0.82 * bf * fx_scale, motion_scale, 1.0)

	if not rig.ground_cue.visible and not rig.lane_cue.visible and not rig.chest_cue.visible and not rig.sight_cue.visible and not rig.resist_cue.visible:
		rig.visible = false

	_commit_prev(rig, windup, rush_time, stagger, pending)


static func resisted(game, enemy: CharacterBody3D, kind: String) -> void:
	if game == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_inside_tree():
		return
	if int(enemy.get_meta("hp", 1)) <= 0 or bool(enemy.get_meta("dormant", false)) or float(enemy.get_meta("emerge_timer", 0.0)) > 0.0:
		return
	var enemy_kind := str(enemy.get_meta("kind", "shrieker")).to_lower()
	if bool(enemy.get_meta("briar_duelist", false)) or enemy_kind == "isle_witness":
		return

	var viewer_pos := _viewer_position(game)
	var enemy_pos := enemy.global_position
	var to_enemy := enemy_pos - viewer_pos
	var dist_sq := to_enemy.length_squared()
	if dist_sq > MAX_CUE_DIST_SQ or absf(to_enemy.y) > MAX_CUE_Y:
		return
	if not _has_line_of_sight(enemy, viewer_pos):
		return

	var rig := _ensure_rig(enemy)
	rig.los_visible = true
	rig.los_timer = LOS_INTERVAL

	var now := _clock_now(game)
	if now < rig.last_resist_visual_t:
		rig.last_resist_visual_t = -999.0
	if now < rig.last_resist_audio_t:
		rig.last_resist_audio_t = -999.0

	var norm := kind.to_lower().strip_edges()
	var profile := _resist_profile(norm)
	var fx_scale := _effects_scale(game)
	var motion_scale := _motion_scale(game)

	if now - rig.last_resist_visual_t >= RESIST_VISUAL_COOLDOWN:
		rig.last_resist_visual_t = now
		_ensure_meshes(rig)
		rig.visible = true
		rig.resist_duration = RESIST_DURATION
		rig.resist_timer = RESIST_DURATION
		rig.resist_brace_timer = RESIST_BRACE_DURATION if bool(profile.brace) else 0.0
		rig.resist_color = profile.color
		rig.resist_accent = profile.accent
		rig.resist_fx_scale = 1.02 * fx_scale
		rig.resist_motion_scale = motion_scale

		var sprite_h := _sprite_height(enemy, enemy_kind)
		rig.resist_cue.visible = true
		rig.resist_cue.position = Vector3(0.0, clampf(sprite_h * 0.58, 1.12, 1.72), 0.0)
		rig.resist_cue.scale = Vector3(0.92, 0.92, 1.0)
		rig.resist_mat.set_shader_parameter("u_mode", MODE_SIGIL)
		rig.resist_mat.set_shader_parameter("u_aux", 1.0)
		rig.resist_mat.set_shader_parameter("u_progress", 0.05)
		rig.resist_mat.set_shader_parameter("u_color", rig.resist_color)
		rig.resist_mat.set_shader_parameter("u_accent", rig.resist_accent)
		rig.resist_mat.set_shader_parameter("u_intensity", rig.resist_fx_scale)
		rig.resist_mat.set_shader_parameter("u_motion", motion_scale)
		rig.resist_mat.set_shader_parameter("u_time", rig.clock)
		rig.resist_mat.set_shader_parameter("u_billboard", 1.0)

		if bool(profile.brace) and not rig.ground_cue.visible and not rig.lane_cue.visible:
			var base_radius := _base_radius(enemy_kind, _role_class(enemy, enemy_kind))
			_show_ground(rig, MODE_POSTURE, base_radius * 1.15, rig.resist_color, rig.resist_accent,
				1.0, 0.0, 0.0, 0.82 * fx_scale, motion_scale, 1.0)

		# Enable lightweight self-decay only if this enemy is not currently being stepped.
		if Engine.get_process_frames() > rig.last_step_frame + 1:
			rig.set_process(true)

	if dist_sq <= AUDIO_MAX_DIST_SQ and now - rig.last_resist_audio_t >= RESIST_AUDIO_COOLDOWN:
		rig.last_resist_audio_t = now
		_play_cue_audio(game, "feedback", str(profile.sound), enemy_pos + Vector3.UP * 1.1,
			float(profile.pitch), 18.0, float(profile.vol_db), fx_scale)


# -----------------------------------------------------------------------------
# Rig & Mesh Management
# -----------------------------------------------------------------------------

static func _find_rig(enemy: CharacterBody3D) -> CueRig:
	return enemy.get_node_or_null(NodePath(RIG_NAME)) as CueRig


static func _ensure_rig(enemy: CharacterBody3D) -> CueRig:
	var existing := _find_rig(enemy)
	if existing != null:
		return existing
	var rig := CueRig.new()
	rig.name = RIG_NAME
	rig.visible = false
	enemy.add_child(rig)
	return rig


static func _ensure_meshes(rig: CueRig) -> void:
	if rig.built:
		return
	rig.built = true

	rig.ground_mat = _make_material(MODE_MELEE, 0.0)
	rig.ground_cue = _make_mesh_node("ground_cue", _get_centered_plane(), rig.ground_mat)
	rig.ground_cue.position = Vector3(0.0, 0.098, 0.0)
	rig.add_child(rig.ground_cue)

	rig.lane_mat = _make_material(MODE_LANE, 0.0)
	rig.lane_cue = _make_mesh_node("lane_cue", _get_lane_plane(), rig.lane_mat)
	rig.lane_cue.position = Vector3(0.0, 0.102, 0.0)
	rig.add_child(rig.lane_cue)

	rig.chest_mat = _make_material(MODE_RETICLE, 1.0)
	rig.chest_cue = _make_mesh_node("chest_cue", _get_billboard_quad(), rig.chest_mat)
	rig.add_child(rig.chest_cue)

	rig.sight_mat = _make_material(MODE_SIGHTLINE, 0.0)
	rig.sight_cue = _make_mesh_node("sight_cue", _get_crossed_ribbon(), rig.sight_mat)
	rig.add_child(rig.sight_cue)

	rig.resist_mat = _make_material(MODE_SIGIL, 1.0)
	rig.resist_cue = _make_mesh_node("resist_cue", _get_billboard_quad(), rig.resist_mat)
	rig.add_child(rig.resist_cue)


static func _make_material(mode: int, billboard: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CUE_SHADER
	mat.render_priority = 1
	mat.set_shader_parameter("u_mode", mode)
	mat.set_shader_parameter("u_billboard", billboard)
	return mat


static func _make_mesh_node(node_name: String, mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visible = false
	return mi


static func _show_ground(rig: CueRig, mode: int, radius: float, color: Color, accent: Color,
		progress: float, parry: float, burst: float, intensity: float, motion: float, aux: float) -> void:
	rig.ground_cue.visible = true
	rig.ground_cue.position = Vector3(0.0, 0.098, 0.0)
	rig.ground_cue.rotation = Vector3.ZERO
	rig.ground_cue.scale = Vector3(radius, 1.0, radius)
	var m := rig.ground_mat
	m.set_shader_parameter("u_mode", mode)
	m.set_shader_parameter("u_color", color)
	m.set_shader_parameter("u_accent", accent)
	m.set_shader_parameter("u_progress", clampf(progress, 0.0, 1.0))
	m.set_shader_parameter("u_parry", clampf(parry, -1.0, 1.0))
	m.set_shader_parameter("u_burst", clampf(burst, 0.0, 1.0))
	m.set_shader_parameter("u_intensity", intensity)
	m.set_shader_parameter("u_motion", motion)
	m.set_shader_parameter("u_time", rig.clock)
	m.set_shader_parameter("u_aux", aux)
	m.set_shader_parameter("u_billboard", 0.0)


static func _show_lane(rig: CueRig, enemy: CharacterBody3D, world_dir: Vector3, width: float, length: float,
		color: Color, accent: Color, progress: float, parry: float, intensity: float, motion: float, aux: float) -> void:
	var clamped_len := maxf(0.85, length)
	var flat_dir := Vector3(world_dir.x, 0.0, world_dir.z)
	if flat_dir.length_squared() < 0.0001:
		flat_dir = -enemy.global_transform.basis.z
		flat_dir.y = 0.0
	flat_dir = flat_dir.normalized() if flat_dir.length_squared() > 0.0001 else Vector3.FORWARD

	# Orient lane along locked world rush_direction even if enemy yaw drifts.
	var world_yaw := atan2(-flat_dir.x, -flat_dir.z)
	var local_dir := enemy.global_transform.basis.inverse() * flat_dir
	local_dir.y = 0.0
	if local_dir.length_squared() < 0.0001:
		local_dir = Vector3.FORWARD
	local_dir = local_dir.normalized()

	rig.lane_cue.visible = true
	rig.lane_cue.position = Vector3(0.0, 0.102, 0.0) + local_dir * 0.35
	rig.lane_cue.global_rotation = Vector3(0.0, world_yaw, 0.0)
	rig.lane_cue.scale = Vector3(width, 1.0, clamped_len)
	var m := rig.lane_mat
	m.set_shader_parameter("u_mode", MODE_LANE)
	m.set_shader_parameter("u_color", color)
	m.set_shader_parameter("u_accent", accent)
	m.set_shader_parameter("u_progress", clampf(progress, 0.0, 1.0))
	m.set_shader_parameter("u_parry", clampf(parry, 0.0, 1.0))
	m.set_shader_parameter("u_burst", 0.0)
	m.set_shader_parameter("u_intensity", intensity)
	m.set_shader_parameter("u_motion", motion)
	m.set_shader_parameter("u_time", rig.clock)
	m.set_shader_parameter("u_aux", aux)
	m.set_shader_parameter("u_billboard", 0.0)


static func _show_chest(rig: CueRig, mode: int, local_pos: Vector3, size: float, color: Color, accent: Color,
		progress: float, burst: float, intensity: float, motion: float, aux: float) -> void:
	rig.chest_cue.visible = true
	rig.chest_cue.position = local_pos
	rig.chest_cue.scale = Vector3(size, size, 1.0)
	var m := rig.chest_mat
	m.set_shader_parameter("u_mode", mode)
	m.set_shader_parameter("u_color", color)
	m.set_shader_parameter("u_accent", accent)
	m.set_shader_parameter("u_progress", clampf(progress, 0.0, 1.0))
	m.set_shader_parameter("u_burst", clampf(burst, 0.0, 1.0))
	m.set_shader_parameter("u_intensity", intensity)
	m.set_shader_parameter("u_motion", motion)
	m.set_shader_parameter("u_time", rig.clock)
	m.set_shader_parameter("u_aux", aux)
	m.set_shader_parameter("u_billboard", 1.0)


static func _show_sightline(rig: CueRig, game, enemy: CharacterBody3D, launch_h: float,
		color: Color, accent: Color, progress: float, intensity: float, motion: float) -> void:
	var origin := enemy.global_position + Vector3.UP * launch_h
	var target := _player_aim_point(game, origin - enemy.global_transform.basis.z * 4.5)
	var to_target := target - origin
	var dist := to_target.length()
	if dist < 0.75:
		rig.sight_cue.visible = false
		return
	var dir := to_target / dist
	var desired_len := minf(dist - 0.35, 5.2)
	if desired_len < 0.55:
		rig.sight_cue.visible = false
		return
	var clipped := _clip_forward_distance(enemy, origin, dir, desired_len)
	if clipped < 0.45:
		rig.sight_cue.visible = false
		return

	var up := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.96 else Vector3.UP
	var width := lerpf(0.32, 0.16, progress)
	rig.sight_cue.visible = true
	rig.sight_cue.global_position = origin
	rig.sight_cue.look_at(origin + dir * clipped, up)
	rig.sight_cue.scale = Vector3(width, width, clipped)
	var m := rig.sight_mat
	m.set_shader_parameter("u_mode", MODE_SIGHTLINE)
	m.set_shader_parameter("u_color", color)
	m.set_shader_parameter("u_accent", accent)
	m.set_shader_parameter("u_progress", clampf(progress, 0.0, 1.0))
	m.set_shader_parameter("u_intensity", intensity)
	m.set_shader_parameter("u_motion", motion)
	m.set_shader_parameter("u_time", rig.clock)
	m.set_shader_parameter("u_billboard", 0.0)


static func _show_tactical_posture(rig: CueRig, enemy: CharacterBody3D, tactical_mode: String,
		kind: String, base_radius: float, sprite_h: float, fx_scale: float, motion_scale: float) -> void:
	match tactical_mode:
		"flank", "circle", "ambush", "wrap":
			var side := float(enemy.get_meta("strafe_sign", 1.0))
			if enemy.has_meta("blackboard"):
				var bb: Variant = enemy.get_meta("blackboard")
				if bb != null and bb is Object and bb.get("flank_sign") != null:
					side = float(bb.get("flank_sign"))
			_show_ground(rig, MODE_POSTURE, base_radius * 1.14, COL_FLANK, COL_PARRY_GOLD,
				1.0, 1.0 if side >= 0.0 else -1.0, 0.0, 0.50 * fx_scale, motion_scale, 0.0)
		"brace", "guard", "hold", "anchor", "fortify", "shield_wall":
			_show_ground(rig, MODE_POSTURE, base_radius * 1.12, COL_BRACE, COL_COUNTER_BRIGHT,
				1.0, 0.0, 0.0, 0.46 * fx_scale, motion_scale, 1.0)
		"deny", "denial":
			_show_ground(rig, MODE_POSTURE, base_radius * 1.18, COL_CINDER, COL_PARRY_GOLD,
				1.0, 0.0, 0.0, 0.44 * fx_scale, motion_scale, 1.0)
		"suppress", "overwatch", "aim":
			var launch_h := 1.65 if kind == "acolyte" else clampf(sprite_h * 0.68, 1.45, 1.90)
			var col := COL_CINDER if kind == "ash_sentinel" else COL_ARCANE
			var acc := COL_PARRY_GOLD if kind == "ash_sentinel" else COL_ARCANE_BRIGHT
			_show_chest(rig, MODE_RETICLE, Vector3(0.0, launch_h, 0.0), 0.72,
				col, acc, 0.14, 0.0, 0.40 * fx_scale, motion_scale, 0.0)


# -----------------------------------------------------------------------------
# Classification, State & Physics Helpers
# -----------------------------------------------------------------------------

static func _is_eligible(enemy: CharacterBody3D) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_inside_tree():
		return false
	# The Gate-Lord cannot be wounded, so only the path of his charge is shown.
	var charging := bool(enemy.get_meta("env_only", false)) and (str(enemy.get_meta("pending", "")) == "shield_charge" or float(enemy.get_meta("rush_timer", 0.0)) > 0.0)
	if (bool(enemy.get_meta("boss", false)) or bool(enemy.get_meta("env_only", false))) and not charging:
		return false
	if bool(enemy.get_meta("briar_duelist", false)) or bool(enemy.get_meta("hollow_autonomous", false)):
		return false
	var kind := str(enemy.get_meta("kind", "shrieker")).to_lower()
	if kind == "isle_witness" or kind == "warden" or kind == "colossus":
		return false
	if int(enemy.get_meta("hp", 1)) <= 0:
		return false
	if bool(enemy.get_meta("dormant", false)) or float(enemy.get_meta("emerge_timer", 0.0)) > 0.0:
		return false
	if bool(enemy.get_meta("tide_lifted", false)):
		return false
	return true


static func _sync_state_only(rig: CueRig, enemy: CharacterBody3D, delta: float) -> void:
	rig.clock += delta
	rig.last_step_frame = Engine.get_process_frames()
	rig.interrupt_burst = maxf(0.0, rig.interrupt_burst - delta / INTERRUPT_BURST_TIME)
	rig.resist_timer = maxf(0.0, rig.resist_timer - delta)
	rig.resist_brace_timer = maxf(0.0, rig.resist_brace_timer - delta)
	var windup := maxf(0.0, float(enemy.get_meta("windup", 0.0)))
	var rush_time := _read_rush_time(enemy)
	var stagger := maxf(0.0, float(enemy.get_meta("stagger", 0.0)))
	var pending := str(enemy.get_meta("pending", "")).to_lower().strip_edges()
	_commit_prev(rig, windup, rush_time, stagger, pending)


static func _commit_prev(rig: CueRig, windup: float, rush_time: float, stagger: float, pending: String) -> void:
	rig.prev_windup = windup
	rig.prev_rush = rush_time
	rig.prev_stagger = stagger
	rig.prev_pending = pending


static func _read_rush_time(enemy: CharacterBody3D) -> float:
	var a := float(enemy.get_meta("rush_timer", 0.0))
	var b := float(enemy.get_meta("rush_time", 0.0))
	return maxf(0.0, maxf(a, b))


static func _read_tactical_mode(enemy: CharacterBody3D) -> String:
	var mode := str(enemy.get_meta("tactical_mode", "")).to_lower().strip_edges()
	if not mode.is_empty():
		return mode
	if enemy.has_meta("blackboard"):
		var bb: Variant = enemy.get_meta("blackboard")
		if bb is Dictionary and (bb as Dictionary).has("mode"):
			return str((bb as Dictionary).get("mode", "")).to_lower().strip_edges()
		if bb != null and bb is Object and bb.get("mode") != null:
			return str(bb.get("mode")).to_lower().strip_edges()
	return ""


static func _role_class(enemy: CharacterBody3D, kind: String) -> String:
	var role := str(enemy.get_meta("role", "")).to_lower().strip_edges()
	if kind == "acolyte":
		return "ranged"
	match role:
		"heavy", "bulwark", "vanguard", "bruiser", "anchor", "juggernaut", "sentinel", "tank", "guard", "denial", "executioner", "ash_sentinel":
			return "heavy"
		"ranged", "caster", "artillery", "sniper", "support", "hexer", "acolyte":
			return "ranged"
		"stalker", "assassin", "hunter", "ambusher":
			return "stalker"
		"skirmisher", "rusher", "rushdown", "flanker", "raider", "striker", "shrieker":
			return "skirmisher"
	match kind:
		"executioner", "ash_sentinel":
			return "heavy"
		"stalker":
			return "stalker"
		_:
			return "skirmisher"


static func _classify_attack(pending: String, kind: String, role_class: String) -> String:
	match pending:
		"lunge", "shield_charge", "charge", "rush", "bull_rush":
			return "charge"
		"cast", "cinder_lob", "sonic_volley", "boss_triple", "volley", "snipe", "bolt", "ranged":
			return "ranged"
		"cinder_nova", "tolling_wave", "nova", "slam", "shockwave":
			return "nova"
		"melee", "cleave", "slash", "strike":
			return "melee"
	if kind == "acolyte" or role_class == "ranged":
		return "ranged"
	return "melee"


static func _is_posture_mode(tactical_mode: String) -> bool:
	return tactical_mode in [
		"flank", "circle", "ambush", "wrap",
		"brace", "guard", "hold", "anchor", "fortify", "shield_wall",
		"deny", "denial",
		"suppress", "overwatch", "aim",
	]


static func _is_solid_frozen(elem: Variant) -> bool:
	if elem == null or not is_instance_valid(elem):
		return false
	if elem is Object and elem.has_method("is_solid_frozen"):
		return bool(elem.call("is_solid_frozen"))
	return false


static func _rush_direction(enemy: CharacterBody3D) -> Vector3:
	var raw: Variant = enemy.get_meta("rush_direction", Vector3.ZERO)
	if raw is Vector3:
		var flat := Vector3((raw as Vector3).x, 0.0, (raw as Vector3).z)
		if flat.length_squared() > 0.0001:
			return flat.normalized()
	var fwd := -enemy.global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD


static func _sprite_height(enemy: CharacterBody3D, kind: String) -> float:
	if enemy.has_meta("rig"):
		var mesh_rig: Variant = enemy.get_meta("rig")
		if mesh_rig is Node and is_instance_valid(mesh_rig) and mesh_rig.has_meta("sprite_height"):
			return float(mesh_rig.get_meta("sprite_height"))
	match kind:
		"ash_sentinel": return 2.95
		"executioner": return 2.55
		"acolyte": return 2.35
		"stalker": return 2.25
		_: return 2.15


static func _base_radius(kind: String, role_class: String) -> float:
	if kind == "ash_sentinel":
		return 1.38
	if kind == "executioner" or role_class == "heavy":
		return 1.24
	if kind == "acolyte" or role_class == "ranged":
		return 1.22
	return 1.08


static func _role_pitch(role_class: String) -> float:
	match role_class:
		"heavy": return 0.86
		"ranged": return 1.06
		"stalker": return 1.12
		_: return 1.0


static func _resist_profile(kind: String) -> Dictionary:
	if kind in ["frost", "freeze", "chill", "cold", "ice", "frost_immune"]:
		return {
			"color": COL_RESIST_FROST,
			"accent": COL_RESIST_FROST_ACCENT,
			"sound": "frost",
			"pitch": 1.62,
			"vol_db": -11.0,
			"brace": false,
		}
	if kind in ["shock", "voltaic", "lightning", "electric", "arc"]:
		return {
			"color": COL_RESIST_SHOCK,
			"accent": COL_PARRY_GOLD,
			"sound": "voltaic",
			"pitch": 0.74,
			"vol_db": -12.0,
			"brace": true,
		}
	if kind in ["repulse", "push", "knockback", "lift", "grasp", "pull", "tide", "displacement"]:
		return {
			"color": COL_RESIST_ANCHOR,
			"accent": COL_COUNTER_BRIGHT,
			"sound": "land",
			"pitch": 0.68,
			"vol_db": -10.5,
			"brace": true,
		}
	if kind in ["stagger", "interrupt", "stun", "poise", "interrupt_recovery"]:
		return {
			"color": COL_RESIST_POISE,
			"accent": COL_COUNTER_BRIGHT,
			"sound": "lever",
			"pitch": 0.70,
			"vol_db": -11.0,
			"brace": true,
		}
	if kind in ["shield", "guard", "block", "deflect"]:
		return {
			"color": COL_RESIST_SHIELD,
			"accent": COL_COUNTER_BRIGHT,
			"sound": "parry",
			"pitch": 0.76,
			"vol_db": -11.5,
			"brace": true,
		}
	return {
		"color": COL_RESIST_DEFAULT,
		"accent": COL_COUNTER_BRIGHT,
		"sound": "lever",
		"pitch": 0.82,
		"vol_db": -12.0,
		"brace": true,
	}


static func _viewer_position(game) -> Vector3:
	var cam: Variant = game.get("camera")
	if cam is Node3D and is_instance_valid(cam) and cam.is_inside_tree():
		return (cam as Node3D).global_position
	var player: Variant = game.get("player")
	if player is Node3D and is_instance_valid(player) and player.is_inside_tree():
		return (player as Node3D).global_position + Vector3.UP * 1.6
	return Vector3.ZERO


static func _player_aim_point(game, fallback: Vector3) -> Vector3:
	var player: Variant = game.get("player")
	if player is Node3D and is_instance_valid(player) and player.is_inside_tree():
		return (player as Node3D).global_position + Vector3.UP * 1.15
	var cam: Variant = game.get("camera")
	if cam is Node3D and is_instance_valid(cam) and cam.is_inside_tree():
		return (cam as Node3D).global_position - Vector3.UP * 0.35
	return fallback


static func _is_behind_camera(game, target_pos: Vector3, dist_sq: float) -> bool:
	if dist_sq <= 12.25:
		return false
	var cam: Variant = game.get("camera")
	if not (cam is Camera3D) or not is_instance_valid(cam) or not cam.is_inside_tree():
		return false
	var c := cam as Camera3D
	var to_target := target_pos - c.global_position
	if to_target.length_squared() < 0.001:
		return false
	var forward := -c.global_transform.basis.z
	return to_target.normalized().dot(forward) < -0.25


static func _has_line_of_sight(enemy: CharacterBody3D, viewer_pos: Vector3) -> bool:
	var world := enemy.get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	var space := world.direct_space_state
	var base := enemy.global_position
	var chest := base + Vector3.UP * 1.25
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(viewer_pos, chest, LAYER_WORLD)).is_empty():
		return true
	var low := base + Vector3.UP * 0.45
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(viewer_pos, low, LAYER_WORLD)).is_empty()


static func _clip_forward_distance(enemy: CharacterBody3D, origin: Vector3, dir: Vector3, max_dist: float) -> float:
	if max_dist <= 0.0:
		return 0.0
	var world := enemy.get_world_3d()
	if world == null or world.direct_space_state == null:
		return max_dist
	var hit := world.direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(origin, origin + dir * max_dist, LAYER_WORLD)
	)
	if hit.is_empty():
		return max_dist
	var hit_dist := origin.distance_to(hit.position as Vector3)
	return maxf(0.45, hit_dist - 0.25)


# -----------------------------------------------------------------------------
# Accessibility (Reduced Effects / Reduced Motion) & Restrained Audio
# -----------------------------------------------------------------------------

static func _effects_scale(game) -> float:
	var s: Variant = game.get("settings")
	if s is Dictionary:
		var reduced_fx := bool((s as Dictionary).get("reduced_effects", false))
		var reduced_mo := bool((s as Dictionary).get("reduced_motion", false))
		if reduced_fx and reduced_mo:
			return 0.42
		if reduced_fx:
			return 0.50
		if reduced_mo:
			return 0.78
	return 1.0


static func _motion_scale(game) -> float:
	var s: Variant = game.get("settings")
	if s is Dictionary:
		if bool((s as Dictionary).get("reduced_motion", false)):
			return 0.22
		if bool((s as Dictionary).get("reduced_effects", false)):
			return 0.65
	return 1.0


static func _clock_now(game) -> float:
	var elapsed: Variant = game.get("elapsed")
	if elapsed is float or elapsed is int:
		return float(elapsed)
	return Time.get_ticks_msec() * 0.001


static func _play_cue_audio(game, category: String, sname: String, world_pos: Vector3,
		pitch: float, max_dist: float, vol_db: float, fx_scale: float) -> void:
	var now := _clock_now(game)
	var prev := float(_last_audio_clock.get(category, -999.0))
	if now < prev:
		prev = -999.0
	var min_gap := GLOBAL_ANTICIPATION_COOLDOWN if category == "anticipation" else GLOBAL_FEEDBACK_COOLDOWN
	if now - prev < min_gap:
		return
	_last_audio_clock[category] = now

	var adj_db := vol_db - (3.0 if fx_scale < 0.7 else 0.0)
	var audio: Variant = game.get("audio_3d")
	var parent: Variant = game.get("level_root")
	if audio is Object and is_instance_valid(audio) and audio.has_method("play_at") and parent is Node3D and is_instance_valid(parent):
		audio.call("play_at", parent, sname, world_pos, clampf(pitch, 0.55, 1.85), max_dist, adj_db)
	elif game is Object and game.has_method("_sound_at"):
		game.call("_sound_at", sname, world_pos, clampf(pitch, 0.55, 1.85))


# -----------------------------------------------------------------------------
# Shared Procedural Unit Meshes (Allocated Once)
# -----------------------------------------------------------------------------

static func _get_centered_plane() -> ArrayMesh:
	if _centered_plane != null:
		return _centered_plane
	# XZ plane in [-1..1], UV.y = 0 at -Z (forward), UV.y = 1 at +Z (back).
	var verts := PackedVector3Array([
		Vector3(-1.0, 0.0, -1.0),
		Vector3(1.0, 0.0, -1.0),
		Vector3(1.0, 0.0, 1.0),
		Vector3(-1.0, 0.0, -1.0),
		Vector3(1.0, 0.0, 1.0),
		Vector3(-1.0, 0.0, 1.0),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	_centered_plane = _build_array_mesh(verts, uvs)
	return _centered_plane


static func _get_lane_plane() -> ArrayMesh:
	if _lane_plane != null:
		return _lane_plane
	# XZ plane: x in [-0.5..0.5], z in [-1..0]; UV.y = 0 at far tip (-1), 1 at start (0).
	var verts := PackedVector3Array([
		Vector3(-0.5, 0.0, -1.0),
		Vector3(0.5, 0.0, -1.0),
		Vector3(0.5, 0.0, 0.0),
		Vector3(-0.5, 0.0, -1.0),
		Vector3(0.5, 0.0, 0.0),
		Vector3(-0.5, 0.0, 0.0),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	_lane_plane = _build_array_mesh(verts, uvs)
	return _lane_plane


static func _get_billboard_quad() -> ArrayMesh:
	if _billboard_quad != null:
		return _billboard_quad
	# XY unit quad [-0.5..0.5], billboarded in vertex shader.
	var verts := PackedVector3Array([
		Vector3(-0.5, 0.5, 0.0),
		Vector3(0.5, 0.5, 0.0),
		Vector3(0.5, -0.5, 0.0),
		Vector3(-0.5, 0.5, 0.0),
		Vector3(0.5, -0.5, 0.0),
		Vector3(-0.5, -0.5, 0.0),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	_billboard_quad = _build_array_mesh(verts, uvs)
	return _billboard_quad


static func _get_crossed_ribbon() -> ArrayMesh:
	if _crossed_ribbon != null:
		return _crossed_ribbon
	# Two perpendicular quads along -Z (z in [-1..0]) so sightlines read from any angle.
	var verts := PackedVector3Array([
		# Horizontal strip
		Vector3(-0.5, 0.0, -1.0),
		Vector3(0.5, 0.0, -1.0),
		Vector3(0.5, 0.0, 0.0),
		Vector3(-0.5, 0.0, -1.0),
		Vector3(0.5, 0.0, 0.0),
		Vector3(-0.5, 0.0, 0.0),
		# Vertical strip
		Vector3(0.0, -0.5, -1.0),
		Vector3(0.0, 0.5, -1.0),
		Vector3(0.0, 0.5, 0.0),
		Vector3(0.0, -0.5, -1.0),
		Vector3(0.0, 0.5, 0.0),
		Vector3(0.0, -0.5, 0.0),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	_crossed_ribbon = _build_array_mesh(verts, uvs)
	return _crossed_ribbon


static func _build_array_mesh(verts: PackedVector3Array, uvs: PackedVector2Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
