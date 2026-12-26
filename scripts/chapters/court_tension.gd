class_name CourtTension
extends RefCounted

## Chapter I ("The Sunken Court") awareness-driven suspense director.
##
## Replaces proximity-only music radar in ch1 with grounded awareness states:
##   * calm        — unaware enemies behind stone stay silent (no music radar).
##   * investigate — enemy investigating a sound or relayed trail; keeps the
##                   combat layer out, disturbs a nearby hanging chain, plays
##                   directional foley, and emits a brief directional caption
##                   without HUD spam.
##   * contact     — confirmed hostile action, visible recognition, incoming
##                   damage, player strike, or authored portcullis siege; opens
##                   the combat layer.
##   * search      — post-contact pursuit toward last known position; eases the
##                   combat layer down once immediate attacks end, plays
##                   directional footfalls and wrong-turn cues.
##   * recovery    — post-combat wind-down followed by an unclaimed 10 s quiet
##                   interval (8–12 s) where `quiet(game)` becomes true and
##                   interruptions are tracked.
##
## Strictly read-only on persistent chapter state (`st`) and enemy AI metas.
## Transient state is stored on `game.level_root` meta (`court_tension`), so
## chapter reloads, restarts and tests isolate cleanly with zero global leaks.

const META_KEY := &"court_tension"
const LAYER_WORLD := 1

const SIGHT_RANGE := 28.0
const SIGHT_MAX_Y := 5.0
const STALKER_SENSE_RANGE := 5.5
const STALKER_SENSE_Y := 2.0

const CONTACT_HOLD_SECONDS := 0.9
const DAMAGE_CONTACT_HOLD := 3.5
const WIND_DOWN_SECONDS := 1.6
const RECOVERY_QUIET_SECONDS := 10.0

const CAPTION_COOLDOWN := 4.5
const CHAIN_CUE_COOLDOWN := 3.2
const STEP_CUE_INTERVAL := 0.72
const STEP_CUE_RANGE := 26.0
const CHAIN_SEARCH_RANGE := 16.0
const WRONG_TURN_DIST := 4.5

const CHAIN_SWAY_AMP := 0.14
const CHAIN_SWAY_FREQ := 6.2
const CHAIN_SWAY_DAMP := 0.065

const SIEGE_SEQUENCES := [
	"ch1_court/north_portcullis",
	"ch1_court/siege_crown",
	"ch1_court/siege_skull",
]


## Per-physics-frame Chapter I suspense update.
## Called from main.gd's adaptive music block ONLY in ch1_court.
## Returns true when the combat music layer should be active, false otherwise.
static func step(game, delta: float) -> bool:
	if not _is_ch1(game):
		return false
	var dt := clampf(delta, 0.0, 0.5)
	var ctx := _ensure_ctx(game)
	ctx.clock = float(ctx.clock) + dt
	ctx.caption_cd = maxf(0.0, float(ctx.caption_cd) - dt)
	ctx.chain_cd = maxf(0.0, float(ctx.chain_cd) - dt)
	ctx.step_cd = maxf(0.0, float(ctx.step_cd) - dt)
	ctx.damage_timer = maxf(0.0, float(ctx.damage_timer) - dt)
	ctx.contact_hold = maxf(0.0, float(ctx.contact_hold) - dt)

	_tick_chains(ctx, dt)

	var player := _player(game)
	var raw_hp: Variant = game.get("hp")
	var hp := int(raw_hp) if raw_hp != null else 100
	var raw_hurt: Variant = game.get("hurt_cooldown")
	var hurt_cd := float(raw_hurt) if raw_hurt != null else 0.0
	if player == null or hp <= 0:
		ctx.prev_hp = hp
		ctx.prev_hurt_cd = hurt_cd
		ctx.phase = "calm"
		ctx.combat = false
		ctx.wind_down = 0.0
		ctx.recovery = 0.0
		return false

	var st := _chapter_state(game)
	var enemies: Array = _array_prop(game, "enemies")
	var bolts: Array = _array_prop(game, "enemy_bolts")
	var waves: Array = _array_prop(game, "active_shockwaves")
	var siege := _authored_siege(game, st)
	var blackout := _blackout_active(game)

	var live_count := 0
	var direct_contact := false
	var investigating := false
	var inv_enemy: CharacterBody3D = null
	var inv_target := Vector3.ZERO
	var inv_kind := ""
	var inv_best_dist := INF
	var prev_enemy_hp: Dictionary = ctx.enemy_hp
	var next_enemy_hp: Dictionary = {}

	for entry: Variant in enemies:
		if not entry is CharacterBody3D or not is_instance_valid(entry):
			continue
		var e := entry as CharacterBody3D
		if e.is_queued_for_deletion():
			continue
		if bool(e.get_meta("dormant", false)) or float(e.get_meta("emerge_timer", 0.0)) > 0.0:
			continue
		var ehp := int(e.get_meta("hp", 1))
		if ehp <= 0:
			continue
		live_count += 1
		var eid := e.get_instance_id()
		next_enemy_hp[eid] = ehp

		var struck := float(e.get_meta("hit_flash", 0.0)) > 0.15 \
			or (prev_enemy_hp.has(eid) and ehp < int(prev_enemy_hp[eid]))
		var attacking := (float(e.get_meta("windup", 0.0)) > 0.0 and not str(e.get_meta("pending", "")).is_empty()) \
			or float(e.get_meta("rush_timer", 0.0)) > 0.0
		var solid_frozen := _is_solid_frozen(e)

		if struck or (attacking and not solid_frozen):
			direct_contact = true
			continue

		var kind := str(e.get_meta("kind", "shrieker")).to_lower()
		var mode := str(e.get_meta("tactical_mode", "")).to_lower()
		var alerted := bool(e.get_meta("squad_alerted", false))
		var sensed_time := float(e.get_meta("sensed_time", 0.0))
		var search_time := float(e.get_meta("search_time", 0.0))
		var offset := player.global_position - e.global_position
		var flat_dist := Vector2(offset.x, offset.z).length()

		if kind == "stalker":
			var sense_r := 2.5 if search_time > 0.0 else STALKER_SENSE_RANGE
			var close_sense := flat_dist <= sense_r and absf(offset.y) < STALKER_SENSE_Y
			if not solid_frozen and close_sense and _has_los(game, e, player, 1.05):
				direct_contact = true
			elif not solid_frozen and (search_time > 0.0 or (sensed_time > 0.0 and not close_sense)):
				investigating = true
				var target := _stalker_target(e)
				if flat_dist < inv_best_dist:
					inv_best_dist = flat_dist
					inv_enemy = e
					inv_target = target
					inv_kind = kind
		else:
			var in_sight := flat_dist < SIGHT_RANGE and absf(offset.y) < SIGHT_MAX_Y
			if not solid_frozen and alerted and mode != "investigate" and in_sight and _has_los(game, e, player, 1.15):
				direct_contact = true
			elif not solid_frozen and (mode == "investigate" or (sensed_time > 0.0 and not in_sight) or search_time > 0.0):
				if sensed_time > 0.0 or search_time > 0.0:
					investigating = true
					var target: Vector3 = e.get_meta("sensed_target", e.global_position) if e.has_meta("sensed_target") else e.global_position
					if flat_dist < inv_best_dist:
						inv_best_dist = flat_dist
						inv_enemy = e
						inv_target = target
						inv_kind = kind

	ctx.enemy_hp = next_enemy_hp

	# Active enemy projectiles or hostile shockwaves count as confirmed contact.
	var hostile_fx := _has_valid_entries(bolts) or _has_valid_entries(waves)

	# Incoming hostile damage detection (works even from unseen/off-screen hits).
	var initialized := bool(ctx.hp_init)
	var prev_hp := int(ctx.prev_hp) if initialized else hp
	var prev_hurt := float(ctx.prev_hurt_cd) if initialized else hurt_cd
	ctx.hp_init = true
	ctx.prev_hp = hp
	ctx.prev_hurt_cd = hurt_cd

	var took_damage := initialized and (
		(hurt_cd > prev_hurt + 0.05)
		or (hp < prev_hp and (hurt_cd > 0.0 or live_count > 0 or hostile_fx))
	)
	if took_damage:
		ctx.damage_timer = DAMAGE_CONTACT_HOLD

	# If the player just cleared the last enemy in the room, let combat ease out
	# promptly instead of holding stale timers on an empty floor.
	var cleared_room := int(ctx.prev_live_count) > 0 and live_count == 0 and not siege and not hostile_fx
	ctx.prev_live_count = live_count
	if cleared_room:
		ctx.contact_hold = 0.0
		if not took_damage:
			ctx.damage_timer = minf(float(ctx.damage_timer), 0.25)

	var immediate_contact := siege or direct_contact or hostile_fx or took_damage or float(ctx.damage_timer) > 0.0
	if direct_contact or hostile_fx or siege:
		ctx.contact_hold = CONTACT_HOLD_SECONDS if (live_count > 0 or siege or hostile_fx) else 0.0

	var prev_phase := str(ctx.phase)
	var next_phase := prev_phase

	if immediate_contact:
		next_phase = "contact"
	elif prev_phase == "contact" and float(ctx.contact_hold) > 0.0 and live_count > 0:
		next_phase = "contact"
	elif investigating:
		if prev_phase == "contact" or prev_phase == "search":
			next_phase = "search"
		else:
			next_phase = "investigate"
	elif prev_phase == "contact":
		next_phase = "recovery"
		ctx.wind_down = WIND_DOWN_SECONDS
		ctx.recovery = RECOVERY_QUIET_SECONDS
		ctx.recovery_exhaled = false
	elif prev_phase == "search":
		next_phase = "recovery"
		ctx.wind_down = maxf(float(ctx.wind_down), 0.35)
		ctx.recovery = RECOVERY_QUIET_SECONDS
		ctx.recovery_exhaled = false
	elif prev_phase == "recovery":
		if blackout:
			ctx.wind_down = maxf(float(ctx.wind_down), 0.25)
		elif float(ctx.wind_down) > 0.0:
			ctx.wind_down = maxf(0.0, float(ctx.wind_down) - dt)
			if float(ctx.wind_down) <= 0.0 and not bool(ctx.recovery_exhaled):
				ctx.recovery_exhaled = true
				_duck_music(game, 1.6, -4.0)
		else:
			ctx.recovery = maxf(0.0, float(ctx.recovery) - dt)
			if float(ctx.recovery) <= 0.0:
				next_phase = "calm"
	else:
		next_phase = "calm"

	# Track recovery interruptions when real contact breaks an unclaimed breather.
	if prev_phase == "recovery" and next_phase == "contact" and float(ctx.wind_down) <= 0.0 and float(ctx.recovery) > 0.0:
		ctx.recovery_interrupts = int(ctx.recovery_interrupts) + 1

	# Transition side-effects.
	if next_phase == "contact":
		ctx.wind_down = 0.0
		ctx.recovery = 0.0
		ctx.wrong_turn_noted = false
	elif next_phase == "search" and prev_phase == "contact":
		ctx.wind_down = WIND_DOWN_SECONDS
		ctx.wrong_turn_noted = false
	elif next_phase == "search":
		ctx.wind_down = maxf(0.0, float(ctx.wind_down) - dt)
	elif next_phase == "investigate":
		ctx.wind_down = 0.0
		if prev_phase == "calm" or prev_phase == "recovery":
			_duck_music(game, 0.85, -2.5)
	elif next_phase == "calm":
		ctx.wind_down = 0.0
		ctx.recovery = 0.0
		ctx.wrong_turn_noted = false
		ctx.last_inv_id = 0

	ctx.phase = next_phase
	ctx.combat = (next_phase == "contact")

	# Grounded audible + accessible visible cues for investigation & search.
	if (next_phase == "investigate" or next_phase == "search") and is_instance_valid(inv_enemy):
		_emit_awareness_cues(game, ctx, player, inv_enemy, inv_kind, inv_target, prev_phase, next_phase)

	return bool(ctx.combat)


## True when Chapter I is genuinely quiet for a short exchange (e.g. Torin's
## camp or gearbox scene): no active combat, no enemy investigating/searching,
## no authored siege or blackout, and any post-combat wind-down has settled.
static func quiet(game) -> bool:
	if not _is_ch1(game):
		return false
	var player := _player(game)
	var raw_hp: Variant = game.get("hp")
	var hp := int(raw_hp) if raw_hp != null else 100
	if player == null or hp <= 0:
		return false
	var st := _chapter_state(game)
	if _authored_siege(game, st) or _blackout_active(game):
		return false
	var host := _host(game)
	if host != null and host.has_meta(META_KEY):
		var ctx: Dictionary = host.get_meta(META_KEY)
		var p := str(ctx.get("phase", "calm"))
		if p == "contact" or p == "search" or p == "investigate":
			return false
		if p == "recovery" and float(ctx.get("wind_down", 0.0)) > 0.0:
			return false
		if float(ctx.get("damage_timer", 0.0)) > 0.0 or float(ctx.get("contact_hold", 0.0)) > 0.0:
			return false
		return true
	# Before step() has run, inspect live threats directly so callers never get
	# a false quiet reading on frame 0.
	return not _has_live_disturbance(game, player)


## Read-only phase name ("calm", "investigate", "contact", "search", "recovery").
static func phase(game) -> String:
	if not _is_ch1(game):
		return "calm"
	var host := _host(game)
	if host != null and host.has_meta(META_KEY):
		return str((host.get_meta(META_KEY) as Dictionary).get("phase", "calm"))
	return "calm"


## Read-only snapshot for diagnostics and isolated tests.
static func snapshot(game) -> Dictionary:
	if not _is_ch1(game):
		return {"phase": "calm", "combat": false, "quiet": false}
	var host := _host(game)
	if host == null or not host.has_meta(META_KEY):
		return {"phase": "calm", "combat": false, "quiet": quiet(game)}
	var ctx: Dictionary = host.get_meta(META_KEY)
	return {
		"phase": str(ctx.phase),
		"combat": bool(ctx.combat),
		"quiet": quiet(game),
		"wind_down": float(ctx.wind_down),
		"recovery_remaining": float(ctx.recovery),
		"recovery_interrupts": int(ctx.recovery_interrupts),
		"last_caption": (ctx.last_caption as Dictionary).duplicate(),
		"caption_count": int(ctx.caption_count),
		"disturbed_chains": int(ctx.disturbed_chains),
		"step_cues": int(ctx.step_cues),
		"wrong_turn_noted": bool(ctx.wrong_turn_noted),
	}


# =============================================================================
# Grounded Audible & Accessible Visible Cues
# =============================================================================

static func _emit_awareness_cues(game, ctx: Dictionary, player: Node3D, enemy: CharacterBody3D,
		kind: String, target: Vector3, prev_phase: String, cur_phase: String) -> void:
	var eid := enemy.get_instance_id()
	var prev_target: Vector3 = ctx.last_inv_target
	var target_shifted := target.distance_to(prev_target) > 2.2
	var fresh_event := prev_phase != cur_phase or int(ctx.last_inv_id) != eid or target_shifted

	if fresh_event:
		ctx.last_inv_id = eid
		ctx.last_inv_target = target
		_disturb_nearest_chain(game, ctx, enemy.global_position, target)

	# Grounded directional footfalls when moving toward a sound or last known
	# position beyond EnemyAI's close 14 m footstep radius (or on fresh turn).
	var flat_vel := Vector2(enemy.velocity.x, enemy.velocity.z)
	var dist := enemy.global_position.distance_to(player.global_position)
	if dist <= STEP_CUE_RANGE and float(ctx.step_cd) <= 0.0 and (flat_vel.length() > 0.45 or fresh_event):
		# EnemyAI already plays close steps inside 14 m when its rig steps; fill
		# the 10–26 m listening band (and initial turn) so footsteps carry truly.
		if dist >= 10.0 or fresh_event:
			var pitch := 0.82 if kind == "executioner" else (1.06 if kind == "stalker" else 0.94)
			_play_at(game, "step", enemy.global_position, pitch, 28.0, -10.0)
			ctx.step_cues = int(ctx.step_cues) + 1
			ctx.step_cd = STEP_CUE_INTERVAL

	# Accessible brief directional caption (non-queuing, zero HUD spam).
	var dir_label := _direction_label(game, player, enemy.global_position)
	var wrong_way := false
	if cur_phase == "search":
		var stale_gap := target.distance_to(player.global_position)
		var to_target := target - enemy.global_position
		var to_player := player.global_position - enemy.global_position
		var flat_tt := Vector2(to_target.x, to_target.z)
		var flat_tp := Vector2(to_player.x, to_player.z)
		wrong_way = stale_gap >= WRONG_TURN_DIST and (
			flat_tt.length() < 2.2
			or (flat_tt.length() > 0.5 and flat_tp.length() > 0.5 and flat_tt.normalized().dot(flat_tp.normalized()) < 0.78)
		)
	if fresh_event:
		var line := ""
		var cap_kind := cur_phase
		if cur_phase == "investigate":
			if kind == "stalker":
				line = "Keeper Avun turns toward the sound."
			else:
				line = "Footsteps turn toward the disturbance."
		elif wrong_way:
			ctx.wrong_turn_noted = true
			line = "Searching steps pass the wrong way."
			cap_kind = "wrong_turn"
		else:
			line = "Searching steps move toward where you were."
		_emit_caption(game, ctx, dir_label, line, enemy.global_position, cap_kind)
	elif cur_phase == "search" and wrong_way and not bool(ctx.wrong_turn_noted):
		ctx.wrong_turn_noted = true
		_disturb_nearest_chain(game, ctx, enemy.global_position, target)
		_play_at(game, "step", enemy.global_position, 0.9, 28.0, -9.0)
		ctx.step_cues = int(ctx.step_cues) + 1
		if float(ctx.caption_cd) <= CAPTION_COOLDOWN - 1.5:
			ctx.caption_cd = 0.0
			_emit_caption(game, ctx, dir_label, "Searching steps pass the wrong way.", enemy.global_position, "wrong_turn")


static func _emit_caption(game, ctx: Dictionary, dir_label: String, text: String, pos: Vector3, kind: String) -> void:
	if float(ctx.caption_cd) > 0.0 or text.is_empty():
		return
	var narrative: Variant = game.get("narrative")
	var shown := false
	if narrative != null and is_instance_valid(narrative):
		if narrative.has_method("is_gameplay_hud_visible") and not bool(narrative.call("is_gameplay_hud_visible")):
			return
		if narrative.has_method("is_busy") and bool(narrative.call("is_busy")):
			return
		if narrative.has_method("submit_bark"):
			# Empty speaker_id avoids synthesizing a voice chime; ttl = 0.0 drops
			# immediately if the lane is occupied so story lines are never delayed.
			shown = bool(narrative.call("submit_bark", "", "SOUND · " + dir_label, text, pos, 0.0, 0.0))
			if not shown:
				return
	ctx.caption_cd = CAPTION_COOLDOWN
	ctx.caption_count = int(ctx.caption_count) + 1
	ctx.last_caption = {
		"direction": dir_label,
		"text": text,
		"kind": kind,
		"pos": pos,
		"shown": shown,
		"t": float(ctx.clock),
	}


static func _disturb_nearest_chain(game, ctx: Dictionary, enemy_pos: Vector3, target_pos: Vector3) -> void:
	var chains := _get_chains(game, ctx)
	var best: Node3D = null
	var best_d := CHAIN_SEARCH_RANGE
	var anchor := enemy_pos.lerp(target_pos, 0.35)
	for node: Variant in chains:
		if not node is Node3D or not is_instance_valid(node):
			continue
		var lamp := node as Node3D
		if not lamp.is_inside_tree():
			continue
		var d := lamp.global_position.distance_to(anchor)
		if d < best_d:
			best_d = d
			best = lamp
	if best == null:
		return
	var dir := best.global_position - enemy_pos
	var axis := Vector2(dir.x, dir.z)
	axis = axis.normalized() if axis.length_squared() > 0.001 else Vector2(1.0, 0.0)
	var id := best.get_instance_id()
	var swaying: Dictionary = ctx.swaying_chains
	swaying[id] = {
		"node": best,
		"axis": axis,
		"amp": CHAIN_SWAY_AMP,
		"phase": 0.35,
	}
	var angle := sin(0.35) * CHAIN_SWAY_AMP
	best.rotation.x = axis.y * angle
	best.rotation.z = -axis.x * angle
	ctx.disturbed_chains = int(ctx.disturbed_chains) + 1
	if float(ctx.chain_cd) <= 0.0:
		ctx.chain_cd = CHAIN_CUE_COOLDOWN
		_play_at(game, "chain_strain", best.global_position, 1.05, 26.0, -11.5)


static func _tick_chains(ctx: Dictionary, dt: float) -> void:
	var swaying: Dictionary = ctx.swaying_chains
	if swaying.is_empty():
		return
	for id: Variant in swaying.keys():
		var entry: Dictionary = swaying[id]
		var node: Variant = entry.get("node")
		if not node is Node3D or not is_instance_valid(node):
			swaying.erase(id)
			continue
		var lamp := node as Node3D
		var phase := float(entry.phase) + dt * CHAIN_SWAY_FREQ
		var amp := maxf(0.0, float(entry.amp) - dt * CHAIN_SWAY_DAMP)
		entry.phase = phase
		entry.amp = amp
		if amp <= 0.002:
			lamp.rotation.x = 0.0
			lamp.rotation.z = 0.0
			swaying.erase(id)
		else:
			var angle := sin(phase) * amp
			var axis: Vector2 = entry.axis
			lamp.rotation.x = axis.y * angle
			lamp.rotation.z = -axis.x * angle


static func _get_chains(game, ctx: Dictionary) -> Array:
	if bool(ctx.chains_scanned):
		return ctx.chains
	ctx.chains_scanned = true
	var root := _level_root(game)
	if root == null:
		return ctx.chains
	var found: Array = []
	_collect_chains(root, found)
	ctx.chains = found
	return found


static func _collect_chains(node: Node, out: Array) -> void:
	for child: Node in node.get_children():
		if child is Node3D:
			var n := child as Node3D
			if n.name.begins_with("chain_lantern") or n.get_node_or_null("hanging_iron_chain") != null:
				out.append(n)
				continue
			_collect_chains(n, out)


# =============================================================================
# Awareness, Authored State & Safety Helpers
# =============================================================================

static func _authored_siege(game, st: Dictionary) -> bool:
	if bool(st.get("gate_open", false)):
		return false
	if int(st.get("siege_stage", 0)) > 0:
		return true
	var d: Variant = game.get("story_director")
	if d != null and is_instance_valid(d) and d.has_method("is_sequence_running"):
		for seq: String in SIEGE_SEQUENCES:
			if bool(d.call("is_sequence_running", seq)):
				return true
	return false


static func _blackout_active(game) -> bool:
	var dark: Variant = game.get("ambush_dark_timer")
	if dark != null and float(dark) > 0.0:
		return true
	var pending: Variant = game.get("ambush_pending")
	if pending != null and bool(pending):
		return true
	var d: Variant = game.get("story_director")
	if d != null and is_instance_valid(d) and d.has_method("is_sequence_running"):
		if bool(d.call("is_sequence_running", "ch1_court/ossuary_blackout")):
			return true
	return false


static func _has_live_disturbance(game, player: Node3D) -> bool:
	if _has_valid_entries(_array_prop(game, "enemy_bolts")) or _has_valid_entries(_array_prop(game, "active_shockwaves")):
		return true
	for entry: Variant in _array_prop(game, "enemies"):
		if not entry is CharacterBody3D or not is_instance_valid(entry):
			continue
		var e := entry as CharacterBody3D
		if e.is_queued_for_deletion() or bool(e.get_meta("dormant", false)) or float(e.get_meta("emerge_timer", 0.0)) > 0.0:
			continue
		if int(e.get_meta("hp", 1)) <= 0 or _is_solid_frozen(e):
			continue
		if (float(e.get_meta("windup", 0.0)) > 0.0 and not str(e.get_meta("pending", "")).is_empty()) \
				or float(e.get_meta("rush_timer", 0.0)) > 0.0:
			return true
		if float(e.get_meta("search_time", 0.0)) > 0.0 or float(e.get_meta("sensed_time", 0.0)) > 0.0:
			return true
		if str(e.get_meta("tactical_mode", "")).to_lower() == "investigate":
			return true
		var kind := str(e.get_meta("kind", "shrieker")).to_lower()
		var offset := player.global_position - e.global_position
		var flat_dist := Vector2(offset.x, offset.z).length()
		if kind == "stalker":
			var sense_r := 2.5 if float(e.get_meta("search_time", 0.0)) > 0.0 else STALKER_SENSE_RANGE
			if flat_dist <= sense_r and absf(offset.y) < STALKER_SENSE_Y and _has_los(game, e, player, 1.05):
				return true
		elif bool(e.get_meta("squad_alerted", false)) and flat_dist < SIGHT_RANGE and absf(offset.y) < SIGHT_MAX_Y \
				and _has_los(game, e, player, 1.15):
			return true
	return false


static func _stalker_target(enemy: CharacterBody3D) -> Vector3:
	var route: Variant = enemy.get_meta("sound_route", [])
	if route is Array and not (route as Array).is_empty():
		var last: Variant = (route as Array).back()
		if last is Vector3:
			return last
	if enemy.has_meta("sensed_target") and enemy.get_meta("sensed_target") is Vector3:
		return enemy.get_meta("sensed_target")
	return enemy.global_position


static func _has_los(game, enemy: CharacterBody3D, player: Node3D, height: float) -> bool:
	if not enemy.is_inside_tree():
		return true
	var world3d := enemy.get_world_3d()
	if world3d == null:
		return true
	var cam: Variant = game.get("camera")
	var target := (cam as Camera3D).global_position if cam is Camera3D and is_instance_valid(cam) and (cam as Camera3D).is_inside_tree() else player.global_position + Vector3.UP * 1.15
	var query := PhysicsRayQueryParameters3D.create(enemy.global_position + Vector3.UP * height, target, LAYER_WORLD)
	return world3d.direct_space_state.intersect_ray(query).is_empty()


static func _is_solid_frozen(enemy: CharacterBody3D) -> bool:
	if not enemy.has_meta("elemental"):
		return false
	var elem: Variant = enemy.get_meta("elemental")
	return elem != null and is_instance_valid(elem) and elem.has_method("is_solid_frozen") and bool(elem.call("is_solid_frozen"))


static func _direction_label(game, player: Node3D, pos: Vector3) -> String:
	var basis := player.global_transform.basis
	var cam: Variant = game.get("camera")
	if cam is Camera3D and is_instance_valid(cam) and (cam as Camera3D).is_inside_tree():
		basis = (cam as Camera3D).global_transform.basis
	var fwd := Vector3(-basis.z.x, 0.0, -basis.z.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var right := Vector3(basis.x.x, 0.0, basis.x.z)
	right = right.normalized() if right.length_squared() > 0.0001 else Vector3.RIGHT
	var delta := pos - player.global_position
	var flat := Vector3(delta.x, 0.0, delta.z)
	var label := "NEARBY"
	if flat.length() >= 0.8:
		var dir := flat.normalized()
		var f := dir.dot(fwd)
		var r := dir.dot(right)
		if f >= 0.38 and absf(r) < 0.38:
			label = "AHEAD"
		elif f <= -0.38 and absf(r) < 0.38:
			label = "BEHIND"
		elif r >= 0.38 and absf(f) < 0.38:
			label = "RIGHT"
		elif r <= -0.38 and absf(f) < 0.38:
			label = "LEFT"
		elif f > 0.0 and r > 0.0:
			label = "AHEAD-RIGHT"
		elif f > 0.0 and r < 0.0:
			label = "AHEAD-LEFT"
		elif f < 0.0 and r > 0.0:
			label = "BEHIND-RIGHT"
		else:
			label = "BEHIND-LEFT"
	if delta.y >= 2.2:
		label += " ABOVE"
	elif delta.y <= -2.2:
		label += " BELOW"
	return label


static func _play_at(game, sname: String, pos: Vector3, pitch: float, max_dist: float, vol_db: float) -> void:
	var audio: Variant = game.get("audio_3d")
	var root := _level_root(game)
	if audio != null and is_instance_valid(audio) and root != null and audio.has_method("play_at"):
		audio.call("play_at", root, sname, pos, pitch, max_dist, vol_db)


static func _duck_music(game, duration: float, depth_db: float) -> void:
	var audio: Variant = game.get("audio_3d")
	if audio != null and is_instance_valid(audio) and audio.has_method("duck_music"):
		audio.call("duck_music", duration, depth_db)


static func _ensure_ctx(game) -> Dictionary:
	var host := _host(game)
	if host != null and host.has_meta(META_KEY):
		return host.get_meta(META_KEY)
	var ctx := {
		"phase": "calm",
		"combat": false,
		"clock": 0.0,
		"wind_down": 0.0,
		"recovery": 0.0,
		"recovery_exhaled": false,
		"recovery_interrupts": 0,
		"contact_hold": 0.0,
		"damage_timer": 0.0,
		"caption_cd": 0.0,
		"chain_cd": 0.0,
		"step_cd": 0.0,
		"hp_init": false,
		"prev_hp": 100,
		"prev_hurt_cd": 0.0,
		"prev_live_count": 0,
		"enemy_hp": {},
		"last_inv_id": 0,
		"last_inv_target": Vector3.INF,
		"wrong_turn_noted": false,
		"last_caption": {},
		"caption_count": 0,
		"disturbed_chains": 0,
		"step_cues": 0,
		"chains_scanned": false,
		"chains": [],
		"swaying_chains": {},
	}
	if host != null:
		host.set_meta(META_KEY, ctx)
	return ctx


static func _is_ch1(game) -> bool:
	if game == null or not is_instance_valid(game):
		return false
	var raw_cid: Variant = game.get("chapter_id")
	if raw_cid != null:
		var cid := str(raw_cid)
		if not cid.is_empty() and cid != "ch1_court":
			return false
	return true


static func _chapter_state(game) -> Dictionary:
	var root := _level_root(game)
	if root != null and root.has_meta("court_state"):
		var s: Variant = root.get_meta("court_state")
		if s is Dictionary:
			return s
	if game.has_method("_state"):
		var s: Variant = game.call("_state")
		if s is Dictionary:
			return s
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).has("ch1_court"):
		var s: Variant = (states as Dictionary)["ch1_court"]
		if s is Dictionary:
			return s
	return {}


static func _level_root(game) -> Node3D:
	var root: Variant = game.get("level_root")
	if root is Node3D and is_instance_valid(root):
		return root as Node3D
	return null


static func _host(game) -> Object:
	var root := _level_root(game)
	if root != null:
		return root
	return game if game is Object else null


static func _player(game) -> Node3D:
	var p: Variant = game.get("player")
	if p is Node3D and is_instance_valid(p):
		return p as Node3D
	return null


static func _array_prop(game, prop: String) -> Array:
	var v: Variant = game.get(prop)
	return v if v is Array else []


static func _has_valid_entries(items: Array) -> bool:
	for item: Variant in items:
		if item is Dictionary:
			var n: Variant = (item as Dictionary).get("node")
			if n is Node and is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
				return true
		elif item is Node and is_instance_valid(item) and not (item as Node).is_queued_for_deletion():
			return true
	return false
