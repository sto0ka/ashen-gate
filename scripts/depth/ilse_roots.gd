extends RefCounted

## Rooted Ilse (chapters XII, XIV, XVI).
##
## Active ONLY when Remembrance.fact(game, "heart") == "ilse". On "caelen" or
## unset heart_choice, nothing is built, spoken or prompted.
##
## Three quiet meetings where her roots push up through a floor:
##   * XII (ch12_house): Conservatory, today's side, at the foot of the grown
##     ironwood (only once st.garden_planted is true and not st.yesterday).
##   * XIV (ch14_flesh): A floor drain in the Breathing Hall. She hates it here
##     and gives one true, actionable fact checked against the live room ahead;
##     never repeats a fact that is no longer true.
##   * XVI (ch16_expedition): The last crack on the road out of the city, where
##     her roots stop before open country. Counts earlier knocks (0, 1, or 2)
##     and opens its white buds after the knock, staying open across reloads.
##
## Durable state per chapter (flat JSON-safe bools in chapter default_state()):
##   ilse_heard: bool   — she has spoken her opening line here
##   ilse_knocked: bool — Caelen knocked back (once, twice, once)
## Runtime node references live only in game.level_root metadata under META_KEY.

const L = preload("res://scripts/level_builder.gd")
const OrchardDressing = preload("res://scripts/chapters/orchard_dressing.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")

const META_KEY := &"ilse_roots"
const GROUP := "ilse_roots"
const PROMPT := "[ E ] KNOCK BACK"

const STIR_DIST := 3.5
const INTERACT_DIST := 2.3
const MAX_DY := 1.8

const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")

# Family knock rhythm: once, twice, once (seconds from knock start).
const KNOCK_TIMES := [0.0, 0.55, 0.78, 1.33]
const KNOCK_PITCHES := [1.42, 1.50, 1.52, 1.42]
const KNOCK_CAPTIONS := [
	"[ KNOCK ]  •",
	"[ KNOCK ]  •   •",
	"[ KNOCK ]  •   • •",
	"[ KNOCK ]  •   • •   •   (ONCE, TWICE, ONCE)",
]
const PULSE_TRAVEL := 0.50
const REPLY_TIME := 1.68
const KNOCK_TOTAL := 2.25
const STIR_TIME := 1.15
const BLOOM_SPEED := 1.4
const PULSE_RINGS := 10
const MAX_RUNNER_SPAN := 2.25

const SITES := {
	"ch12_house": {
		"pos": Vector3(33.2, 0.0, 10.95),
		"yaw": 0.0,
		"speaker": "THE GARDEN — ILSE'S VOICE",
		"kind": "ironwood",
		"blooms": false,
	},
	"ch14_flesh": {
		"pos": Vector3(-3.35, 0.0, 12.0),
		"yaw": 0.0,
		"speaker": "THE DRAIN — ILSE'S VOICE",
		"kind": "drain",
		"blooms": false,
	},
	"ch16_expedition": {
		"pos": Vector3(-2.2, 0.0, 22.0),
		"yaw": 0.0,
		"speaker": "THE ROAD — ILSE'S VOICE",
		"kind": "crack",
		"blooms": true,
	},
}

# Spoken lines (all <= 2 sentences, < 5.5 s, no em dashes, lowercase Ilse).
const XII_OPEN := "...well this tree wasn't here a minute ago, love. whoever planted it had good soil..."
const XII_CAELEN := "That was me, a hundred winters back."
const XII_REPLY := "...you, gardening? no wonder the sap tastes like lamp oil, love..."

const XIV_OPEN := {
	"lung_ambush": "...hate these warm pipes, love. there's one waiting behind the left wall in the west room...",
	"lung_windway": "...hate these warm pipes, love. there's a wheel on the right wall west that opens a stair...",
	"loom_warden": "...hate these drains, love. keep the bone screens between you and the blue lamps east...",
	"core_valve": "...hate these warm pipes, love. north room, big brass valve only opens on the outbreath...",
	"fallback": "...still tastes like wet copper down here, love. don't stay long...",
}
const XIV_CAELEN := "Got it. Go back up to the trees."
const XIV_REPLY := "...gladly, love. i'm going back up to the rain..."

const XVI_OPEN := "...i said every tree in the city, love. the road out isn't in the city..."
const XVI_CAELEN := "I'll knock on the way back."
const XVI_REPLIES := {
	0: "...oh, now he knocks, at the very last crack in town. go on with you, love...",
	1: "...two out of three, not bad for a locksmith, love. go on, the wind's getting up...",
	2: "...that's three, i've been counting, love. go on, mind your boots out there...",
}


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {"ilse_heard": false, "ilse_knocked": false}


static func normalize(st: Dictionary) -> void:
	var heard: Variant = st.get("ilse_heard", false)
	var knocked: Variant = st.get("ilse_knocked", false)
	var h := bool(heard) if (heard is bool or heard is int or heard is float) else false
	var k := bool(knocked) if (knocked is bool or knocked is int or knocked is float) else false
	if k:
		h = true
	st["ilse_heard"] = h
	st["ilse_knocked"] = k


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	var rt: Dictionary = game.level_root.get_meta(META_KEY)
	return rt if is_instance_valid(rt.get("holder")) else {}


## Count how many earlier meetings (XII and XIV) Caelen knocked back at (0, 1, or 2).
static func knocks_before_xvi(game) -> int:
	if game == null:
		return 0
	var states: Variant = game.get("level_states")
	if not (states is Dictionary):
		return 0
	var total := 0
	for cid: String in ["ch12_house", "ch14_flesh"]:
		var cst: Variant = (states as Dictionary).get(cid)
		if cst is Dictionary:
			var raw: Variant = (cst as Dictionary).get("ilse_knocked", false)
			if (raw is bool or raw is int or raw is float) and bool(raw):
				total += 1
	return total


## Inspect the live Chapter XIV world and pick one true, useful fact about a
## room ahead. Returns "fallback" once nothing ahead still needs telling.
static func xiv_fact(game, st: Dictionary) -> String:
	if game == null:
		return "fallback"
	if not bool(st.get("lung_done", false)):
		var aco := _find_live_enemy(game, "flesh_lung_aco_0")
		if aco != null and aco.global_position.x < -12.0 and aco.global_position.z > 0.0:
			return "lung_ambush"
		if not bool(st.get("lung_windway", false)):
			return "lung_windway"
	if not bool(st.get("loom_done", false)):
		var warden := _find_live_enemy(game, "flesh_loom_warden")
		if warden != null:
			return "loom_warden"
	if bool(st.get("lung_done", false)) and bool(st.get("loom_done", false)) \
			and not bool(st.get("core_done", false)) and not bool(st.get("core_valve", false)):
		return "core_valve"
	return "fallback"


static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	normalize(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
		root.remove_meta(META_KEY)
	if Remembrance.fact(game, "heart") != "ilse":
		return
	var cid := str(game.chapter_id)
	if not SITES.has(cid):
		return
	var spec: Dictionary = SITES[cid]
	var holder := Node3D.new()
	holder.name = "IlseRoot_" + cid
	holder.position = spec.pos
	holder.rotation.y = float(spec.yaw)
	root.add_child(holder)

	var bark_mat := OrchardDressing.bark(Color("ddd8e6"), Color("9c95b0"))
	bark_mat.emission_energy_multiplier = 0.36
	bark_mat.normal_scale = 1.9
	bark_mat.uv1_scale = Vector3(2.8, 2.8, 2.8)
	var bud_mat := _mat(Color("faf8f2"), Color("ebe6f5"), 0.56, 0.52)
	var petal_mat := _mat(Color("fffef9"), Color("f4efe6"), 0.58, 0.45)
	petal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var rt := {
		"chapter": cid,
		"pos": spec.pos,
		"speaker": str(spec.speaker),
		"kind": str(spec.kind),
		"blooms": bool(spec.blooms),
		"holder": holder,
		"root_rig": null,
		"light": null,
		"bark_mat": bark_mat,
		"bud_mat": bud_mat,
		"petal_mat": petal_mat,
		"pulse_rings": [],
		"pulse_mats": [],
		"buds": [],
		"waves": [],
		"clock": 0.0,
		"stir_t": 0.0,
		"knocking": false,
		"knock_t": 0.0,
		"knock_idx": 0,
		"reply_sent": false,
		"reply_knocks": 0,
		"bloom": 1.0 if (bool(spec.blooms) and bool(st.ilse_knocked)) else 0.0,
		"xiv_fact": "",
		"said": [],
	}
	root.set_meta(META_KEY, rt)
	_build_fixture(game, holder, str(spec.kind))
	_build_root_geometry(holder, rt)
	_sync(game, st, rt)


static func set_era(game, st: Dictionary) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	normalize(st)
	if not _site_visible(str(rt.chapter), st) and bool(rt.knocking):
		rt.knocking = false
		(rt.waves as Array).clear()
	_sync(game, st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or _ui_paused(game):
		return
	normalize(st)
	var cid := str(rt.chapter)
	if str(game.chapter_id) != cid:
		return
	var dt := clampf(delta, 0.0, 0.1)
	rt.clock = float(rt.clock) + dt

	var active := _site_visible(cid, st)
	if not active:
		_sync(game, st, rt)
		return

	# Advance knock rhythm (once, twice, once), visual pulse waves, and reply lines.
	if bool(rt.knocking):
		_step_knock(game, st, rt, dt)
	_step_waves(rt, dt)

	# Decay stir motion.
	if float(rt.stir_t) > 0.0:
		rt.stir_t = maxf(0.0, float(rt.stir_t) - dt)

	# Bloom white buds in XVI once knocked.
	if bool(rt.blooms) and bool(st.ilse_knocked) and float(rt.bloom) < 1.0:
		if _reduced_motion(game):
			rt.bloom = 1.0
		else:
			rt.bloom = minf(1.0, float(rt.bloom) + dt * BLOOM_SPEED)

	# Proximity stir and opening line (wait if busy/title/fight; give up quietly if he walks on).
	if not bool(st.ilse_heard) and not bool(rt.knocking):
		var p := _player_pos(game)
		if _near(p, rt.pos, STIR_DIST) and _can_speak(game, st):
			_speak_opening(game, st, rt)

	_sync(game, st, rt)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var cid := str(rt.chapter)
	if str(game.chapter_id) != cid:
		return ""
	if int(game.hp) <= 0:
		return ""
	var st: Dictionary = game._state()
	normalize(st)
	if not _site_visible(cid, st):
		return ""
	if not bool(st.ilse_heard) or bool(st.ilse_knocked) or bool(rt.knocking):
		return ""
	var p := _player_pos(game)
	if not _near(p, rt.pos, INTERACT_DIST):
		return ""
	if use:
		_start_knock(game, st, rt)
	return PROMPT


# =============================================================================
# Opening & knock flow
# =============================================================================

static func _speak_opening(game, st: Dictionary, rt: Dictionary) -> void:
	st["ilse_heard"] = true
	rt.stir_t = STIR_TIME
	var cid := str(rt.chapter)
	var line := ""
	var dur := 4.6
	match cid:
		"ch12_house":
			line = XII_OPEN
			dur = 4.6
		"ch14_flesh":
			var fact := xiv_fact(game, st)
			rt.xiv_fact = fact
			line = str(XIV_OPEN.get(fact, XIV_OPEN.fallback))
			dur = 4.8 if fact != "fallback" else 4.0
		"ch16_expedition":
			line = XVI_OPEN
			dur = 4.5
	if line.is_empty():
		return
	game._sound_at("step", (rt.pos as Vector3) + Vector3.UP * 0.25, 0.78)
	if float(game.get("message_time")) <= 0.0:
		game._message("THE PALE ROOT STIRS", 2.2)
	_say(game, rt, "ilse_root_%s_open" % cid, "ilse", str(rt.speaker), line, dur, ILSE_COL, (rt.pos as Vector3) + Vector3.UP * 0.35)


static func _start_knock(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.ilse_knocked) or bool(rt.knocking):
		return
	# Snapshot earlier knock count BEFORE committing this chapter's state.
	rt.reply_knocks = knocks_before_xvi(game) if str(rt.chapter) == "ch16_expedition" else 0
	st["ilse_knocked"] = true
	st["ilse_heard"] = true
	rt.knocking = true
	rt.knock_t = 0.0
	rt.knock_idx = 0
	rt.reply_sent = false
	_fire_tap(game, rt, 0)
	rt.knock_idx = 1
	_sync(game, st, rt)


static func _step_knock(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	rt.knock_t = float(rt.knock_t) + dt
	var t := float(rt.knock_t)
	while int(rt.knock_idx) < KNOCK_TIMES.size() and t >= float(KNOCK_TIMES[int(rt.knock_idx)]):
		_fire_tap(game, rt, int(rt.knock_idx))
		rt.knock_idx = int(rt.knock_idx) + 1
	if not bool(rt.reply_sent) and t >= REPLY_TIME:
		rt.reply_sent = true
		_send_reply(game, st, rt)
	if t >= KNOCK_TOTAL:
		rt.knocking = false


static func _fire_tap(game, rt: Dictionary, idx: int) -> void:
	var pos: Vector3 = rt.pos
	game._sound_at("lever", pos + Vector3.UP * 0.22, float(KNOCK_PITCHES[idx]))
	var cap_time := 2.6 if idx == KNOCK_CAPTIONS.size() - 1 else 1.2
	game._message(str(KNOCK_CAPTIONS[idx]), cap_time)
	(rt.waves as Array).append(0.0)


static func _step_waves(rt: Dictionary, dt: float) -> void:
	var waves: Array = rt.waves
	for i in range(waves.size() - 1, -1, -1):
		var u := float(waves[i]) + dt / PULSE_TRAVEL
		if u >= 1.2:
			waves.remove_at(i)
		else:
			waves[i] = u


static func _send_reply(game, st: Dictionary, rt: Dictionary) -> void:
	var cid := str(rt.chapter)
	var origin := (rt.pos as Vector3) + Vector3.UP * 0.35
	var caelen_line := ""
	var caelen_dur := 2.8
	var ilse_line := ""
	var ilse_dur := 4.6
	match cid:
		"ch12_house":
			caelen_line = XII_CAELEN
			caelen_dur = 3.0
			ilse_line = XII_REPLY
			ilse_dur = 4.2
		"ch14_flesh":
			caelen_line = XIV_CAELEN
			caelen_dur = 2.8
			ilse_line = XIV_REPLY
			ilse_dur = 3.6
		"ch16_expedition":
			caelen_line = XVI_CAELEN
			caelen_dur = 2.6
			var k := clampi(int(rt.reply_knocks), 0, 2)
			ilse_line = str(XVI_REPLIES[k])
			ilse_dur = 4.7
	if not caelen_line.is_empty():
		_say(game, rt, "ilse_root_%s_caelen" % cid, "", "CAELEN", caelen_line, caelen_dur, CAELEN_COL, null)
	if not ilse_line.is_empty():
		_say(game, rt, "ilse_root_%s_reply" % cid, "ilse", str(rt.speaker), ilse_line, ilse_dur, ILSE_COL, origin)


static func _say(game, rt: Dictionary, line_id: String, speaker_id: String, speaker: String, text: String, duration: float, color: Color, origin: Variant) -> void:
	if rt.has("said"):
		(rt.said as Array).append([speaker, text])
	var n: Variant = game.get("narrative")
	if not is_instance_valid(n):
		return
	if n.has_method("submit_line"):
		var payload := {
			"id": line_id,
			"group_id": GROUP,
			"speaker_id": speaker_id,
			"speaker": speaker,
			"line": text,
			"duration": minf(duration, 5.4),
			"color": color,
			"priority": NarrativeSystem.Priority.DIALOGUE,
			"interrupt": NarrativeSystem.Interrupt.QUEUE,
		}
		if origin is Vector3:
			payload["world_origin"] = origin
		n.submit_line(payload)
	elif n.has_method("say"):
		n.say(speaker, text, minf(duration, 5.4), color)


# =============================================================================
# Visibility, silence & fight checks
# =============================================================================

static func _site_visible(cid: String, st: Dictionary) -> bool:
	if cid == "ch12_house":
		return (not bool(st.get("yesterday", false))) and bool(st.get("garden_planted", false))
	return SITES.has(cid)


static func _can_speak(game, st: Dictionary) -> bool:
	if int(game.hp) <= 0:
		return false
	var sd: Variant = game.get("story_director")
	if is_instance_valid(sd) and sd.has_method("is_transitioning") and bool(sd.is_transitioning()):
		return false
	var n: Variant = game.get("narrative")
	if is_instance_valid(n):
		if float(n.chapter_timer) > 0.0:
			return false
		if n.has_method("is_act_banner_visible") and bool(n.is_act_banner_visible()):
			return false
		if n.has_method("is_gameplay_hud_visible") and not bool(n.is_gameplay_hud_visible()):
			return false
		if n.has_method("is_busy") and bool(n.is_busy()):
			return false
	if _in_fight(game, st):
		return false
	return true


static func _in_fight(game, st: Dictionary) -> bool:
	if float(game.get("hurt_cooldown")) > 0.0:
		return true
	for arr_name: String in ["enemy_bolts", "active_shockwaves"]:
		var arr: Variant = game.get(arr_name)
		if arr is Array and not (arr as Array).is_empty():
			return true
	var pl := _player_node(game)
	if pl == null:
		return false
	var p := pl.global_position
	# In XVI, do not speak while the basin echo is actively sweeping the floor under the player.
	if str(game.chapter_id) == "ch16_expedition" and int(st.get("notes", 0)) < 3 \
			and float(st.get("cycle", 0.0)) >= 8.0 and absf(p.z) < 21.0:
		return true
	var enemies: Variant = game.get("enemies")
	if not (enemies is Array):
		return false
	var world3d: World3D = pl.get_world_3d() if pl.is_inside_tree() else null
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state if world3d != null else null
	for entry: Variant in (enemies as Array):
		if not (entry is CharacterBody3D) or not is_instance_valid(entry):
			continue
		var e := entry as CharacterBody3D
		if e.is_queued_for_deletion() or bool(e.get_meta("dormant", false)):
			continue
		if int(e.get_meta("hp", 1)) <= 0 or float(e.get_meta("emerge_timer", 0.0)) > 0.0:
			continue
		var elem: Variant = e.get_meta("elemental", null)
		if is_instance_valid(elem) and elem.has_method("is_solid_frozen") and bool(elem.is_solid_frozen()):
			continue
		if (float(e.get_meta("windup", 0.0)) > 0.0 and not str(e.get_meta("pending", "")).is_empty()) \
				or float(e.get_meta("rush_timer", 0.0)) > 0.0:
			return true
		if bool(e.get_meta("squad_alerted", false)) or float(e.get_meta("sensed_time", 0.0)) > 0.0 \
				or float(e.get_meta("search_time", 0.0)) > 0.0:
			return true
		var delta := p - e.global_position
		if Vector2(delta.x, delta.z).length() < 11.0 and absf(delta.y) < 3.5:
			if space == null:
				return true
			var q := PhysicsRayQueryParameters3D.create(e.global_position + Vector3.UP * 1.1, p + Vector3.UP * 1.1, L.LAYER_WORLD)
			if space.intersect_ray(q).is_empty():
				return true
	return false


static func _find_live_enemy(game, enemy_id: String) -> CharacterBody3D:
	var enemies: Variant = game.get("enemies")
	if not (enemies is Array):
		return null
	for entry: Variant in (enemies as Array):
		if not (entry is CharacterBody3D) or not is_instance_valid(entry):
			continue
		var e := entry as CharacterBody3D
		if e.is_queued_for_deletion() or str(e.get_meta("id", "")) != enemy_id:
			continue
		if bool(e.get_meta("dormant", false)) or int(e.get_meta("hp", 1)) <= 0:
			continue
		return e
	return null


# =============================================================================
# Visual sync & builders (zero solid collision anywhere)
# =============================================================================

static func _sync(game, st: Dictionary, rt: Dictionary) -> void:
	var holder: Node3D = rt.get("holder")
	if not is_instance_valid(holder):
		return
	var active := _site_visible(str(rt.chapter), st)
	holder.visible = active
	if not active:
		return

	var r_motion := _reduced_motion(game)
	var r_fx := _reduced_effects(game)
	var t := float(rt.clock)
	var p := _player_pos(game)
	var close := _near(p, rt.pos, STIR_DIST + 0.5)
	var stir := float(rt.stir_t) / STIR_TIME

	# Subtle flat tremor on stir (honours reduced_motion; runners stay grounded).
	var rig: Node3D = rt.get("root_rig")
	if is_instance_valid(rig):
		if r_motion:
			rig.position.y = 0.0
			rig.rotation = Vector3.ZERO
		else:
			var shiver := sin(t * 15.0) * 0.012 * stir
			var idle := sin(t * 2.1) * (0.004 if close else 0.0015)
			rig.position.y = 0.009 * stir + maxf(0.0, idle)
			rig.rotation = Vector3(shiver * 0.25, shiver * 0.7, shiver * 0.25)

	# Pale birch-ivory runners carry the brightness directly against dark stone/marl.
	var bark_mat: StandardMaterial3D = rt.bark_mat
	var bark_base := 0.20 if r_fx else 0.36
	bark_mat.emission_energy_multiplier = bark_base + (0.14 if r_fx else 0.32) * stir

	# Outward travelling pulse waves along every runner and fork (ring 0 at opening -> last ring at tips).
	var rings: Array = rt.pulse_rings
	var pmats: Array = rt.pulse_mats
	var waves: Array = rt.waves
	var n_count := rings.size()
	var peak_wave := 0.0
	for i in n_count:
		var frac := float(i) / maxf(1.0, float(n_count - 1))
		var pulse := 0.0
		for wv: Variant in waves:
			var dist := absf(float(wv) - frac)
			if dist < 0.28:
				pulse = maxf(pulse, 1.0 - dist / 0.28)
		peak_wave = maxf(peak_wave, pulse)
		var mat: StandardMaterial3D = pmats[i]
		mat.albedo_color.a = clampf(pulse * 1.45, 0.0, 1.0)
		mat.emission_energy_multiplier = (1.5 if r_fx else 3.2) * pulse
		var ring_node: Node3D = rings[i]
		if is_instance_valid(ring_node):
			ring_node.visible = pulse > 0.04

	# Buds and (in XVI) blooming white blossoms.
	var bloom := clampf(float(rt.bloom), 0.0, 1.0)
	var bud_mat: StandardMaterial3D = rt.bud_mat
	var bud_base := 0.36 if r_fx else 0.56
	var bud_boost := (0.35 if r_fx else 0.75) * (0.45 * stir + 0.85 * peak_wave + (0.2 if close and r_motion else 0.0))
	bud_mat.emission_energy_multiplier = bud_base + bud_boost
	var petal_mat: StandardMaterial3D = rt.petal_mat
	petal_mat.emission_energy_multiplier = (0.42 if r_fx else 0.60) + (0.30 if r_fx else 0.65) * peak_wave

	for b: Dictionary in rt.buds:
		var closed_mesh: Node3D = b.closed
		var flower: Node3D = b.flower
		var petals: Array = b.petals
		if is_instance_valid(closed_mesh):
			closed_mesh.visible = bloom < 0.85
			closed_mesh.scale = Vector3.ONE * lerpf(1.0, 0.35, bloom)
		if is_instance_valid(flower):
			flower.visible = bloom > 0.02
			var fsc := lerpf(0.15, 1.0, smoothstep(0.0, 1.0, bloom))
			flower.scale = Vector3.ONE * fsc
			for p_node: Node3D in petals:
				if is_instance_valid(p_node):
					p_node.rotation.x = lerpf(1.25, 0.28, smoothstep(0.0, 1.0, bloom))

	# Soft local ground light kept low so the pale runners themselves carry the light.
	var light: OmniLight3D = rt.get("light")
	if is_instance_valid(light):
		var base_l := 0.16 if r_fx else 0.30
		var pulse_l := (0.32 if r_fx else 0.75) * peak_wave + (0.08 if r_fx else 0.18) * stir + (0.10 if r_fx else 0.20) * bloom
		light.light_energy = base_l + pulse_l


static func _build_fixture(game, holder: Node3D, kind: String) -> void:
	var m: Dictionary = game.mats
	var pit_mat := _mat(Color("09080c"), Color.BLACK, 0.0, 0.98)
	var iron_dark := _mat(Color("22242a"), Color.BLACK, 0.0, 0.55, 0.72)
	var marl_lip := _mat(Color("1f1b24"), Color.BLACK, 0.0, 0.95)
	if kind == "drain":
		# Flush dark-iron floor drain grate (solid = false). Runners creep out between its bars.
		L.box(holder, "drain_pit", Vector3(0.0, 0.006, 0.0), Vector3(0.84, 0.012, 0.84), pit_mat, false)
		for side: float in [-0.44, 0.44]:
			L.box(holder, "drain_frame_x", Vector3(0.0, 0.015, side), Vector3(0.96, 0.026, 0.065), iron_dark, false)
			L.box(holder, "drain_frame_z", Vector3(side, 0.015, 0.0), Vector3(0.065, 0.026, 0.84), iron_dark, false)
		for i in 5:
			var bx := -0.30 + float(i) * 0.15
			L.box(holder, "drain_bar_%d" % i, Vector3(bx, 0.017, 0.0), Vector3(0.030, 0.020, 0.82), m.iron, false)
	elif kind == "crack":
		# Crooked narrow fissure split across the black marl (the last crack before open country).
		L.box(holder, "crack_void_a", Vector3(-0.34, 0.005, -0.11), Vector3(0.46, 0.010, 0.055), pit_mat, false).rotation.y = 0.34
		L.box(holder, "crack_void_b", Vector3(0.04, 0.005, 0.01), Vector3(0.42, 0.010, 0.065), pit_mat, false).rotation.y = -0.22
		L.box(holder, "crack_void_c", Vector3(0.38, 0.005, 0.13), Vector3(0.38, 0.010, 0.050), pit_mat, false).rotation.y = 0.42
		L.cylinder(holder, "crack_rim_a", Vector3(-0.18, 0.007, -0.02), 0.12, 0.012, marl_lip, false, 6).scale = Vector3(1.5, 1.0, 0.45)
		L.cylinder(holder, "crack_rim_b", Vector3(0.24, 0.007, 0.06), 0.11, 0.012, marl_lip, false, 6).scale = Vector3(1.4, 1.0, 0.45)
	else:
		# XII: tight dark mortar-and-earth seam tucked flush along the base of the west cistern curb.
		L.box(holder, "curb_seam", Vector3(-0.04, 0.005, 0.08), Vector3(0.11, 0.010, 2.24), pit_mat, false)


## Site-specific asymmetric flat root networks (8 thin runners each, 0.62..2.20 m),
## thicker near the opening and tapering flat along paving joints, drain slots, or marl cracks.
## Runner entry: [pts: Array[Vector3], r_start: float, r_end: float, d0: float]
## Bud entry:    [runner_idx: int, pt_idx: int, rot: Vector3]  (anchored directly onto runner wood)
static func _site_layout(kind: String) -> Dictionary:
	if kind == "ironwood":
		return {
			"runners": [
				# R1: long west-south-west paving-joint runner (~2.18 m)
				[[Vector3(0.06, 0.018, -0.35), Vector3(-0.42, 0.022, -0.34), Vector3(-1.02, 0.017, -0.30),
					Vector3(-1.08, 0.014, 0.24), Vector3(-1.66, 0.011, 0.28), Vector3(-2.14, 0.006, 0.22)],
					0.058, 0.006, 0.0],
				# R1a: north-west fork along cross-joint (~0.78 m)
				[[Vector3(-1.02, 0.016, -0.30), Vector3(-1.32, 0.013, -0.68), Vector3(-1.68, 0.006, -0.78)],
					0.024, 0.005, 1.06],
				# R1b: south-west outer fork (~0.64 m)
				[[Vector3(-1.66, 0.011, 0.28), Vector3(-1.78, 0.009, 0.64), Vector3(-2.06, 0.005, 0.84)],
					0.017, 0.005, 1.68],
				# R2: long south-west flagstone runner (~1.88 m)
				[[Vector3(0.06, 0.018, 0.62), Vector3(-0.38, 0.022, 0.66), Vector3(-0.84, 0.016, 0.64),
					Vector3(-0.90, 0.013, 1.24), Vector3(-1.42, 0.010, 1.38), Vector3(-1.82, 0.006, 1.34)],
					0.054, 0.006, 0.0],
				# R2a: outward west-southwest fork off R2 (~0.84 m, no loop-back)
				[[Vector3(-0.84, 0.015, 0.64), Vector3(-1.28, 0.011, 0.78), Vector3(-1.62, 0.005, 0.96)],
					0.022, 0.005, 0.88],
				# R3: shorter northern curb seam runner (~0.94 m, stays clear of ramp)
				[[Vector3(0.06, 0.018, -0.96), Vector3(-0.32, 0.020, -0.94), Vector3(-0.62, 0.013, -1.14),
					Vector3(-0.92, 0.006, -1.16)],
					0.048, 0.006, 0.0],
				# R4: medium central seam runner (~1.24 m)
				[[Vector3(0.06, 0.016, 0.14), Vector3(-0.46, 0.019, 0.08), Vector3(-0.78, 0.013, 0.16),
					Vector3(-1.18, 0.006, 0.04)],
					0.046, 0.005, 0.0],
				# R5: wraps around south-west curb corner along south joint (~1.46 m)
				[[Vector3(0.06, 0.018, 1.26), Vector3(-0.18, 0.020, 1.48), Vector3(-0.12, 0.014, 1.98),
					Vector3(0.36, 0.010, 2.08), Vector3(0.74, 0.005, 1.96)],
					0.050, 0.006, 0.0],
			],
			"buds": [
				[0, 2, Vector3(0.22, 0.6, 0.18)],
				[0, 4, Vector3(-0.18, 1.9, 0.20)],
				[1, 1, Vector3(0.24, -0.7, -0.15)],
				[3, 3, Vector3(-0.20, 0.4, 0.22)],
				[5, 2, Vector3(0.18, 2.3, -0.14)],
				[7, 2, Vector3(-0.16, -1.2, 0.18)],
			],
		}
	if kind == "drain":
		return {
			"runners": [
				# R1: creeps east out of drain across the low brass rail into the main corridor (~2.16 m)
				[[Vector3(0.18, -0.02, 0.14), Vector3(0.44, 0.024, 0.18), Vector3(0.96, 0.016, 0.24),
					Vector3(1.25, 0.026, 0.30), Vector3(1.68, 0.013, 0.44), Vector3(1.98, 0.009, 0.92),
					Vector3(1.86, 0.005, 1.38)],
					0.056, 0.006, 0.0],
				# R1a: runs south along the west edge of the brass rail (~0.88 m)
				[[Vector3(0.96, 0.015, 0.24), Vector3(1.10, 0.012, 0.72), Vector3(1.08, 0.006, 1.14)],
					0.022, 0.005, 0.80],
				# R2: long north runner following the rail mortar joint (~1.98 m)
				[[Vector3(0.15, -0.02, -0.26), Vector3(0.36, 0.024, -0.44), Vector3(0.88, 0.016, -0.62),
					Vector3(1.10, 0.013, -1.12), Vector3(1.12, 0.010, -1.64), Vector3(1.36, 0.005, -1.96)],
					0.054, 0.006, 0.0],
				# R2a: north-west fork clearing the floor stitch at (+0.49, -1.0) (~0.74 m)
				[[Vector3(1.10, 0.013, -1.12), Vector3(0.86, 0.010, -1.44), Vector3(0.34, 0.005, -1.50)],
					0.020, 0.005, 1.24],
				# R3: south-west basalt joint runner (~1.74 m)
				[[Vector3(-0.22, -0.02, 0.24), Vector3(-0.36, 0.024, 0.46), Vector3(-0.44, 0.016, 0.96),
					Vector3(-0.96, 0.012, 1.26), Vector3(-1.46, 0.006, 1.34)],
					0.052, 0.006, 0.0],
				# R3a: south fork off R3 (~0.64 m)
				[[Vector3(-0.44, 0.015, 0.96), Vector3(-0.38, 0.010, 1.38), Vector3(-0.62, 0.005, 1.56)],
					0.020, 0.005, 0.92],
				# R4: north-west diagonal runner (~1.42 m)
				[[Vector3(-0.28, -0.02, -0.14), Vector3(-0.46, 0.024, -0.26), Vector3(-0.92, 0.014, -0.34),
					Vector3(-1.38, 0.006, -0.78)],
					0.048, 0.006, 0.0],
				# R5: short western runner (~0.82 m)
				[[Vector3(-0.30, -0.02, 0.14), Vector3(-0.50, 0.022, 0.22), Vector3(-0.94, 0.012, 0.16),
					Vector3(-1.12, 0.005, 0.34)],
					0.042, 0.005, 0.0],
			],
			"buds": [
				[0, 2, Vector3(0.20, -0.8, 0.16)],
				[0, 5, Vector3(-0.22, 1.2, 0.18)],
				[1, 1, Vector3(-0.16, 0.2, -0.18)],
				[2, 3, Vector3(0.18, 0.5, -0.20)],
				[4, 2, Vector3(-0.18, -1.6, 0.16)],
				[6, 2, Vector3(0.22, 2.1, 0.14)],
			],
		}
	# XVI: last crack in the black marl before open country
	return {
		"runners": [
			# R1: long east-southeast runner reaching toward the timber causeway edge (~2.20 m)
			[[Vector3(0.24, -0.01, 0.09), Vector3(0.62, 0.020, 0.28), Vector3(1.12, 0.016, 0.54),
				Vector3(1.58, 0.012, 0.94), Vector3(1.86, 0.009, 1.48), Vector3(1.74, 0.005, 1.94)],
				0.058, 0.006, 0.0],
			# R1a: east fork across the main walking line (~0.86 m)
			[[Vector3(1.12, 0.015, 0.54), Vector3(1.58, 0.010, 0.36), Vector3(1.96, 0.005, 0.44)],
				0.024, 0.005, 1.02],
			# R2: long north-east runner ending on bare marl (~1.94 m)
			[[Vector3(0.06, -0.01, -0.04), Vector3(0.26, 0.020, -0.44), Vector3(0.68, 0.015, -0.88),
				Vector3(1.18, 0.011, -1.24), Vector3(1.54, 0.005, -1.62)],
				0.054, 0.006, 0.0],
			# R2a: north fork off R2 (~0.72 m)
			[[Vector3(0.68, 0.014, -0.88), Vector3(0.48, 0.010, -1.32), Vector3(0.22, 0.005, -1.54)],
				0.022, 0.005, 0.96],
			# R3: north-west runner extending the fissure (~1.56 m)
			[[Vector3(-0.24, -0.01, -0.08), Vector3(-0.62, 0.020, -0.34), Vector3(-1.04, 0.013, -0.66),
				Vector3(-1.42, 0.005, -1.06)],
				0.052, 0.006, 0.0],
			# R3a: west fork off R3 (~0.65 m)
			[[Vector3(-1.04, 0.012, -0.66), Vector3(-1.38, 0.009, -0.42), Vector3(-1.62, 0.005, -0.52)],
				0.020, 0.005, 0.94],
			# R4: south-west marl runner (~1.34 m)
			[[Vector3(-0.18, -0.01, 0.06), Vector3(-0.46, 0.019, 0.46), Vector3(-0.84, 0.012, 0.88),
				Vector3(-1.04, 0.005, 1.32)],
				0.048, 0.006, 0.0],
			# R5: south creeping runner (~1.04 m)
			[[Vector3(0.40, -0.01, 0.14), Vector3(0.44, 0.018, 0.62), Vector3(0.26, 0.011, 1.02),
				Vector3(0.42, 0.005, 1.34)],
				0.044, 0.005, 0.0],
		],
		"buds": [
			[0, 1, Vector3(0.22, 0.4, 0.16)],
			[0, 3, Vector3(-0.18, 1.6, 0.20)],
			[1, 1, Vector3(0.20, -1.1, -0.15)],
			[2, 2, Vector3(-0.22, 0.9, 0.16)],
			[3, 1, Vector3(0.16, 2.4, -0.18)],
			[4, 2, Vector3(-0.20, -0.6, 0.18)],
			[6, 1, Vector3(0.18, 1.3, -0.14)],
		],
	}


static func _build_root_geometry(holder: Node3D, rt: Dictionary) -> void:
	var rig := Node3D.new()
	rig.name = "root_rig"
	holder.add_child(rig)
	rt.root_rig = rig

	var layout := _site_layout(str(rt.kind))
	var runners: Array = layout.runners
	var wood := OrchardDressing.begin()

	# Prepare smooth alpha-faded radial pulse bands (0 at opening -> PULSE_RINGS - 1 at outer tips).
	var ring_sts: Array = []
	var ring_used: Array[bool] = []
	for i in PULSE_RINGS:
		var pmat := _mat(Color(1.0, 1.0, 1.0, 0.0), Color("ffffff"), 0.0, 0.22)
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		(rt.pulse_mats as Array).append(pmat)
		ring_sts.append(OrchardDressing.begin())
		ring_used.append(false)

	var runner_radii: Array = []
	for r_spec: Array in runners:
		var pts: Array = r_spec[0]
		var r_start: float = float(r_spec[1])
		var r_end: float = float(r_spec[2])
		var d0: float = float(r_spec[3])
		var n := pts.size()
		var cum: Array[float] = [d0]
		for i in range(1, n):
			cum.append(cum[i - 1] + (pts[i] as Vector3).distance_to(pts[i - 1] as Vector3))
		var r_len := maxf(0.01, cum[n - 1] - d0)
		var radii: Array = []
		for i in n:
			var t := (cum[i] - d0) / r_len
			radii.append(lerpf(r_start, r_end, pow(t, 0.58)))
		runner_radii.append(radii)
		OrchardDressing.limb(wood, pts, radii, 8, 3)

		# Sample the exact same cubic curve so outward pulse sleeves hug every bend seamlessly.
		var sub := 3
		for i in range(n - 1):
			var before: Vector3 = pts[maxi(i - 1, 0)]
			var after: Vector3 = pts[mini(i + 2, n - 1)]
			var p_prev: Vector3 = pts[i]
			var r_prev := float(radii[i])
			var d_prev := cum[i]
			for s in range(1, sub + 1):
				var u := float(s) / float(sub)
				var p_cur: Vector3 = (pts[i] as Vector3).cubic_interpolate(pts[i + 1], before, after, u)
				var r_cur := lerpf(float(radii[i]), float(radii[i + 1]), u)
				var d_cur := lerpf(cum[i], cum[i + 1], u)
				var d_mid := (d_prev + d_cur) * 0.5
				var band := clampi(int(floor((d_mid / MAX_RUNNER_SPAN) * float(PULSE_RINGS))), 0, PULSE_RINGS - 1)
				var lift := Vector3(0.0, 0.003, 0.0)
				OrchardDressing.limb(ring_sts[band], [p_prev + lift, p_cur + lift], [r_prev + 0.005, r_cur + 0.005], 6, 1)
				ring_used[band] = true
				p_prev = p_cur
				r_prev = r_cur
				d_prev = d_cur

	var mesh_node := OrchardDressing.add(rig, "pale_root_mesh", wood, rt.bark_mat)
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for i in PULSE_RINGS:
		if ring_used[i]:
			var ring_mesh := OrchardDressing.add(rig, "pulse_ring_%d" % i, ring_sts[i], rt.pulse_mats[i])
			ring_mesh.visible = false
			ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(rt.pulse_rings as Array).append(ring_mesh)
		else:
			var dummy := Node3D.new()
			dummy.name = "pulse_ring_%d" % i
			dummy.visible = false
			rig.add_child(dummy)
			(rt.pulse_rings as Array).append(dummy)

	# Sparse slender white buds anchored directly onto exact runner vertices.
	var bud_spots: Array = layout.buds
	var calyx_mat := _mat(Color("7d8b7e"), Color.BLACK, 0.0, 0.82)
	var stamen_mat := _mat(Color("f0c46c"), Color("e8b552"), 0.65, 0.5)
	var petal_mesh := _make_petal_mesh()
	for i in bud_spots.size():
		var r_idx: int = int(bud_spots[i][0])
		var p_idx: int = int(bud_spots[i][1])
		var pt: Vector3 = runners[r_idx][0][p_idx]
		var rad: float = float(runner_radii[r_idx][p_idx])
		var b_root := Node3D.new()
		b_root.name = "root_bud_%d" % i
		b_root.position = pt + Vector3(0.0, rad * 0.65, 0.0)
		b_root.rotation = bud_spots[i][2]
		b_root.scale = Vector3.ONE * 0.92
		rig.add_child(b_root)

		# Small sage calyx cup at base of bud/flower.
		var calyx := MeshInstance3D.new()
		var cal_m := CylinderMesh.new()
		cal_m.top_radius = 0.024
		cal_m.bottom_radius = 0.010
		cal_m.height = 0.026
		cal_m.radial_segments = 7
		calyx.mesh = cal_m
		calyx.material_override = calyx_mat
		calyx.position = Vector3(0.0, 0.012, 0.0)
		calyx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_root.add_child(calyx)

		# Slender tapered teardrop closed bud (cone tip over narrow rounded base).
		var closed := Node3D.new()
		closed.name = "closed_bud"
		closed.position = Vector3(0.0, 0.022, 0.0)
		b_root.add_child(closed)
		var base_b := MeshInstance3D.new()
		var bsm := SphereMesh.new()
		bsm.radius = 0.024
		bsm.height = 0.056
		bsm.radial_segments = 9
		bsm.rings = 4
		base_b.mesh = bsm
		base_b.material_override = rt.bud_mat
		base_b.position = Vector3(0.0, 0.022, 0.0)
		base_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		closed.add_child(base_b)
		var tip_b := MeshInstance3D.new()
		var bcm := CylinderMesh.new()
		bcm.top_radius = 0.002
		bcm.bottom_radius = 0.022
		bcm.height = 0.058
		bcm.radial_segments = 9
		tip_b.mesh = bcm
		tip_b.material_override = rt.bud_mat
		tip_b.position = Vector3(0.0, 0.058, 0.0)
		tip_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		closed.add_child(tip_b)

		var flower := Node3D.new()
		flower.name = "open_blossom"
		flower.position = Vector3(0.0, 0.032, 0.0)
		flower.visible = false
		b_root.add_child(flower)
		var center := MeshInstance3D.new()
		var cmesh := SphereMesh.new()
		cmesh.radius = 0.022
		cmesh.height = 0.026
		cmesh.radial_segments = 8
		cmesh.rings = 4
		center.mesh = cmesh
		center.material_override = stamen_mat
		center.position = Vector3(0.0, 0.010, 0.0)
		center.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flower.add_child(center)
		var petals: Array = []
		for k in 5:
			var arm := Node3D.new()
			arm.rotation.y = TAU * float(k) / 5.0
			flower.add_child(arm)
			var pivot := Node3D.new()
			pivot.rotation.x = 1.25
			arm.add_child(pivot)
			var petal := MeshInstance3D.new()
			petal.mesh = petal_mesh
			petal.material_override = rt.petal_mat
			petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(petal)
			petals.append(pivot)
		(rt.buds as Array).append({"root": b_root, "closed": closed, "flower": flower, "petals": petals})

	var light := OmniLight3D.new()
	light.name = "root_light"
	light.position = Vector3(-0.35 if str(rt.kind) == "ironwood" else 0.15, 0.36, 0.05)
	light.light_color = Color("f4eeff")
	light.light_energy = 0.30
	light.omni_range = 3.2
	light.shadow_enabled = false
	holder.add_child(light)
	rt.light = light


## Tapered, slightly cupped organic blossom petal lying along +Z from origin.
static func _make_petal_mesh() -> ArrayMesh:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-0.022, 0.008, 0.032),
		Vector3(0.022, 0.008, 0.032),
		Vector3(-0.032, 0.014, 0.072),
		Vector3(0.032, 0.014, 0.072),
		Vector3(0.0, 0.006, 0.106),
	]
	for tri: Array in [
		[0, 2, 1],
		[1, 2, 4],
		[1, 4, 3],
		[3, 4, 5],
	]:
		for idx: int in tri:
			out.add_vertex(pts[idx])
	out.generate_normals()
	return out.commit()


static func _mat(albedo: Color, emit: Color, energy: float, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = albedo
	mt.roughness = rough
	mt.metallic = metal
	if energy > 0.0:
		mt.emission_enabled = true
		mt.emission = emit
		mt.emission_energy_multiplier = energy
	return mt


# =============================================================================
# Small helpers
# =============================================================================

static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _reduced_motion(game) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get("reduced_motion", false))


static func _reduced_effects(game) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get("reduced_effects", false))


static func _player_node(game) -> Node3D:
	var pl: Variant = game.get("player")
	return pl as Node3D if (pl is Node3D and is_instance_valid(pl)) else null


static func _player_pos(game) -> Vector3:
	var pl := _player_node(game)
	return pl.global_position if pl != null else Vector3(0.0, -100.0, 0.0)


static func _near(p: Vector3, at: Vector3, r: float) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < MAX_DY
