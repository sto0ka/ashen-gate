extends RefCounted

## Chapter V — Orchard of Voices: Signature Echo System & Hub Encounter.
##
## Manages sound & light memory at the 4 courtyard trees (x ± 8, z ± 8, r = 0.8),
## replays captured/primed memories as visible & audible decoys during Chorus
## using game.noise_events and existing EnemyAI stalker hearing, spawns 3
## roaming sound hunters in the hub courtyard without touching wing enemies,
## and rewards clever non-violent play with an optional Listener's Cache.

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")
const Visuals = preload("res://scripts/visuals.gd")

const META_KEY := &"orchard_echo"
const PHASE_CALM := 12.0
const PHASE_WARNING := 3.0
const PHASE_CHORUS := 7.0
const PHASE_PERIOD := 22.0

const COURTYARD_HALF := 14.0
const TREE_RADIUS := 0.8
const DEVICE_OFFSET := 1.18
const CAPTURE_RADIUS := 10.2
const LIGHT_CAPTURE_RADIUS := 7.5
const LOUD_THRESHOLD := 1.1
const INTERACT_REACH := 2.65
const REPLAY_INTERVAL := 2.4
const LURE_PROXIMITY := 5.2
const LOCKS_REQUIRED := 2

const CACHE_POS := Vector3(11.4, 0.0, -11.4)

const COLOR_DORMANT := Color("3b5d62")
const COLOR_CAPTURED := Color("ffbd66")
const COLOR_PRIMED := Color("76ffd9")
const COLOR_LIGHT := Color("fff0b8")
const COLOR_HARMONIC := Color("ffe680")
const COLOR_WARNING := Color("ffb84d")
const COLOR_CHORUS := Color("76ffd9")

const TREE_SPECS := [
	{"id": "nw", "pos": Vector3(-8.0, 0.0, -8.0), "label": "NORTH-WEST BOUGH", "pitch": 0.88},
	{"id": "ne", "pos": Vector3(8.0, 0.0, -8.0), "label": "NORTH-EAST BOUGH", "pitch": 1.00},
	{"id": "sw", "pos": Vector3(-8.0, 0.0, 8.0), "label": "SOUTH-WEST BOUGH", "pitch": 1.12},
	{"id": "se", "pos": Vector3(8.0, 0.0, 8.0), "label": "SOUTH-EAST BOUGH", "pitch": 1.24},
]

const HUNTER_SPECS := [
	{
		"id": "orchard_hub_hunter_nw",
		"pos": Vector3(-5.0, 0.05, -5.0),
		"route": [
			Vector3(-5.0, 0.0, -5.0),
			Vector3(-10.8, 0.0, -5.0),
			Vector3(-10.8, 0.0, -10.8),
			Vector3(-4.8, 0.0, -10.8),
		],
	},
	{
		"id": "orchard_hub_hunter_ne",
		"pos": Vector3(5.0, 0.05, -5.0),
		"route": [
			Vector3(5.0, 0.0, -5.0),
			Vector3(10.8, 0.0, -5.0),
			Vector3(5.0, 0.0, -10.8),
			Vector3(-1.5, 0.0, -6.5),
		],
	},
	{
		"id": "orchard_hub_hunter_se",
		# Clear of the way in, z 10: nobody is bitten before the first look round.
		"pos": Vector3(6.0, 0.05, 2.5),
		"route": [
			Vector3(6.0, 0.0, 2.5),
			Vector3(11.4, 0.0, 2.6),
			Vector3(11.4, 0.0, -1.6),
			Vector3(1.4, 0.0, 1.6),
		],
	},
]


# =============================================================================
# Public API
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	# Snapshot pre-existing static world lights (e.g. hub canopy lights) so trees
	# only capture dynamic/player lights rather than ambient chapter architecture.
	var baseline_lights: Dictionary = _snapshot_baseline_lights(root)
	var holder := Node3D.new()
	holder.name = "OrchardEchoSystem"
	root.add_child(holder)

	var saved_trees: Dictionary = st.get("echo_trees", {}) if st.get("echo_trees") is Dictionary else {}
	var trees: Dictionary = {}
	var tree_order: Array[String] = []
	for spec: Dictionary in TREE_SPECS:
		var tree := _build_tree_device(game, holder, spec, saved_trees.get(spec.id, {}))
		trees[spec.id] = tree
		tree_order.append(spec.id)

	var cache := _build_cache(game, holder, st)
	var hunters := _spawn_hub_hunters(game, st)

	var rt := {
		"root": root,
		"holder": holder,
		"trees": trees,
		"tree_order": tree_order,
		"cache": cache,
		"hunters": hunters,
		"phase": "calm",
		"phase_time": 0.0,
		"clock": 0.0,
		"chorus_cycle": 0,
		"cycle_lures": {},
		"seen_noises": [],
		"baseline_lights": baseline_lights,
		"scene_lights": [],
		"light_cache_t": -10.0,
		"replays_emitted": 0,
		"light_captures": 0,
		"sound_captures": 0,
		"warning_shown": false,
	}
	root.set_meta(META_KEY, rt)
	_sync_cache_visuals(game, rt, st, false)
	for tid: String in tree_order:
		_apply_tree_visuals(trees[tid], "calm", 0.0, 0.0)


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	if delta <= 0.0 or game == null:
		return
	var root: Node3D = game.get("level_root")
	if not is_instance_valid(root) or not root.has_meta(META_KEY):
		return
	var rt: Dictionary = root.get_meta(META_KEY)
	var phase_key := _norm_phase(phase)
	var prev_phase: String = str(rt.phase)
	rt.clock = float(rt.clock) + delta

	if phase_key != prev_phase:
		_on_phase_change(game, rt, st, prev_phase, phase_key)
		rt.phase = phase_key
		rt.phase_time = 0.0
	else:
		rt.phase_time = float(rt.phase_time) + delta

	if phase_key == "chorus":
		_step_chorus_replays(game, rt, st, delta)
		_check_chorus_lures(game, rt, st)
	else:
		_capture_noises(game, rt, st)
		_capture_lights(game, rt, st, delta)

	_step_hub_hunters(game, rt, delta)

	var phase_t: float = float(rt.phase_time)
	var clock: float = float(rt.clock)
	for tid: String in rt.tree_order:
		var tree: Dictionary = rt.trees[tid]
		tree.capture_flash = maxf(0.0, float(tree.capture_flash) - delta * 2.4)
		_apply_tree_visuals(tree, phase_key, phase_t, clock)
	_sync_cache_visuals(game, rt, st, false)


static func interact(game, use := false) -> String:
	if game == null:
		return ""
	var root: Node3D = game.get("level_root")
	var player: Node3D = game.get("player")
	if not is_instance_valid(root) or not root.has_meta(META_KEY) or not is_instance_valid(player):
		return ""
	var rt: Dictionary = root.get_meta(META_KEY)
	var st: Dictionary = game._state()
	var p: Vector3 = player.global_position
	var phase_key: String = str(rt.phase)

	# 1. Check the 4 Echo Tree resonators.
	var best_tree: Dictionary = {}
	var best_dist := INF
	for tid: String in rt.tree_order:
		var tree: Dictionary = rt.trees[tid]
		var dy := absf(p.y - float(tree.pos.y))
		if dy > 2.2:
			continue
		var d_dev := _flat_dist(p, tree.device_pos)
		var d_trunk := _flat_dist(p, tree.pos)
		if d_dev <= INTERACT_REACH or d_trunk <= INTERACT_REACH + 0.25:
			if d_dev < best_dist:
				best_dist = d_dev
				best_tree = tree

	if not best_tree.is_empty():
		var label: String = str(best_tree.label)
		if phase_key == "chorus" and bool(best_tree.active_replay):
			return "%s SINGING   •   DRAWING SOUND HUNTERS" % label
		if bool(best_tree.primed):
			return "%s PRIMED   •   WILL SING AT CHORUS" % label
		var prompt: String
		if phase_key == "chorus":
			prompt = "[ E ] PRIME %s   •   NEXT CHORUS" % label
		elif bool(best_tree.mem_sound):
			prompt = "[ E ] LOCK %s ECHO   •   AMPLIFY DECOY" % label
		else:
			prompt = "[ E ] PRIME %s ECHO   •   DECOY AT CHORUS" % label
		if use:
			_prime_tree(game, rt, st, best_tree, phase_key == "chorus")
		return prompt

	# 2. Check the optional Listener's Cache in the NE courtyard corner.
	if absf(p.y - CACHE_POS.y) <= 2.2 and _flat_dist(p, CACHE_POS) <= INTERACT_REACH:
		if not bool(st.get("echo_cache_opened", false)):
			var progress := mini(LOCKS_REQUIRED, int(st.get("echo_lure_count", 0)))
			if use:
				_sound_at(game, "vo_chime_echo", CACHE_POS + Vector3.UP * 0.9, 0.72)
				_message(game, "PRIME OR FEED THE FOUR BOUGHS   •   DRAW HUNTERS AT CHORUS WITHOUT BLOODSHED", 3.6)
			return "LISTENER'S CACHE SEALED (%d / %d)   •   LURE HUNTERS WITH TREE ECHOES" % [progress, LOCKS_REQUIRED]
		if not bool(st.get("echo_cache_claimed", false)):
			if use:
				_claim_cache_blessing(game, rt, st)
			return "[ E ] DRAW THE ECHO-TUNER'S DRAUGHT"
	return ""


# =============================================================================
# Tree Devices, Cache & Hub Hunter Setup
# =============================================================================

static func _build_tree_device(game, holder: Node3D, spec: Dictionary, saved: Variant) -> Dictionary:
	var pos: Vector3 = spec.pos
	var inward := Vector3(-signf(pos.x), 0.0, -signf(pos.z)).normalized()
	var device_pos := pos + inward * DEVICE_OFFSET
	var m: Dictionary = game.mats

	var node := Node3D.new()
	node.name = "EchoTree_" + str(spec.id)
	holder.add_child(node)

	# Non-solid resonance collar encircling the parent's r=0.8 trunk cleanly.
	var collar_mat := _glow_material(COLOR_DORMANT, 0.35, 0.92)
	var collar := MeshInstance3D.new()
	collar.name = "collar_" + str(spec.id)
	var collar_mesh := TorusMesh.new()
	collar_mesh.inner_radius = 0.90
	collar_mesh.outer_radius = 1.04
	collar_mesh.rings = 20
	collar_mesh.ring_segments = 10
	collar.mesh = collar_mesh
	collar.material_override = collar_mat
	collar.position = pos + Vector3.UP * 0.09
	node.add_child(collar)

	# Expanding telegraph ring (warning pulse / chorus waves).
	var ring_mat := _glow_material(COLOR_WARNING, 2.2, 0.0, true)
	var ring := MeshInstance3D.new()
	ring.name = "telegraph_ring_" + str(spec.id)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.94
	ring_mesh.outer_radius = 1.08
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 8
	ring.mesh = ring_mesh
	ring.material_override = ring_mat
	ring.position = pos + Vector3.UP * 0.14
	ring.visible = false
	node.add_child(ring)

	# Rising chorus beacon beam (visible across the courtyard during replay).
	var beam_mat := _glow_material(COLOR_CHORUS, 2.6, 0.24, true)
	var beam := MeshInstance3D.new()
	beam.name = "chorus_beam_" + str(spec.id)
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.26
	beam_mesh.bottom_radius = 0.42
	beam_mesh.height = 5.4
	beam_mesh.radial_segments = 14
	beam.mesh = beam_mesh
	beam.material_override = beam_mat
	beam.position = device_pos + Vector3.UP * 2.7
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visible = false
	node.add_child(beam)

	# Non-solid brass listening post & sap-resonator orb on the inward side of the trunk.
	L.cylinder(node, "post_" + str(spec.id), device_pos + Vector3.UP * 0.52, 0.065, 1.04, m.iron, false, 8)
	L.cylinder(node, "dish_" + str(spec.id), device_pos + Vector3.UP * 1.08, 0.22, 0.14, m.brass, false, 12)
	var orb_mat := _glow_material(COLOR_DORMANT, 0.4, 0.96)
	var orb := MeshInstance3D.new()
	orb.name = "orb_" + str(spec.id)
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.18
	orb_mesh.height = 0.36
	orb_mesh.radial_segments = 12
	orb_mesh.rings = 6
	orb.mesh = orb_mesh
	orb.material_override = orb_mat
	orb.position = device_pos + Vector3.UP * 1.38
	node.add_child(orb)

	# Per-tree echo light (tagged so our own echo lights never self-capture).
	var light := OmniLight3D.new()
	light.name = "echo_light_" + str(spec.id)
	light.position = device_pos + Vector3.UP * 1.65
	light.light_color = COLOR_DORMANT
	light.light_energy = 0.25
	light.omni_range = 6.5
	light.set_meta("orchard_echo_light", true)
	light.set_meta("ignore_scavenger_light", true)
	node.add_child(light)

	# Project the board past the lit cylinder so the replay never washes out the status.
	var sign_lbl := _make_sign(node, device_pos + inward * .56 + Vector3.UP * 2.15, str(spec.label), COLOR_DORMANT)
	Signs.board(sign_lbl, atan2(inward.x, inward.z), m, {"room": str(spec.label) + "\n•   HARMONIC DECOY"})
	L.box(sign_lbl, "tree_bracket", Vector3(0, 0, -.71), Vector3(.16, .12, 1.32), m.iron, false)

	var mem: Dictionary = saved if saved is Dictionary else {}
	var light_hex := str(mem.get("light_hex", ""))
	var mem_light_col := Color.from_string(light_hex, COLOR_LIGHT) if not light_hex.is_empty() else COLOR_LIGHT

	return {
		"id": str(spec.id),
		"label": str(spec.label),
		"pos": pos,
		"device_pos": device_pos,
		"pitch": float(spec.pitch),
		"node": node,
		"collar_mat": collar_mat,
		"ring": ring,
		"ring_mat": ring_mat,
		"beam": beam,
		"beam_mat": beam_mat,
		"orb": orb,
		"orb_mat": orb_mat,
		"light": light,
		"sign": sign_lbl,
		"mem_sound": bool(mem.get("sound", false)),
		"primed": bool(mem.get("primed", false)),
		"mem_strength": float(mem.get("strength", 0.0)),
		"mem_kind": str(mem.get("kind", "")),
		"mem_light": bool(mem.get("light", false)),
		"mem_light_color": mem_light_col,
		"mem_light_energy": float(mem.get("light_energy", 0.0)),
		"active_replay": false,
		"replayed_this_chorus": false,
		"next_cycle": false,
		"pulse_timer": 0.0,
		"pulse_count": 0,
		"capture_flash": 0.0,
	}


static func _build_cache(game, holder: Node3D, st: Dictionary) -> Dictionary:
	var m: Dictionary = game.mats
	var node := Node3D.new()
	node.name = "ListenersCache"
	node.position = CACHE_POS
	holder.add_child(node)

	# Non-solid octagonal stone & brass reliquary plinth in the NE corner.
	L.cylinder(node, "cache_base", Vector3(0.0, 0.34, 0.0), 0.62, 0.68, m.stone, false, 8)
	L.cylinder(node, "cache_rim", Vector3(0.0, 0.70, 0.0), 0.68, 0.10, m.brass, false, 8)
	var lid := L.cylinder(node, "cache_lid", Vector3(0.0, 0.88, 0.0), 0.56, 0.28, m.iron, false, 8)
	var core_mat := _glow_material(COLOR_PRIMED, 2.2, 0.95)
	var core := MeshInstance3D.new()
	core.name = "cache_core"
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.22
	core_mesh.height = 0.44
	core.mesh = core_mesh
	core.material_override = core_mat
	core.position = Vector3(0.0, 0.92, 0.0)
	node.add_child(core)

	# Two tuning pins showing lock resonance progress (0/2, 1/2, 2/2).
	var pin_mats: Array[StandardMaterial3D] = []
	for i in LOCKS_REQUIRED:
		var side := -0.26 if i == 0 else 0.26
		var pmat := _glow_material(COLOR_DORMANT, 0.3, 0.95)
		var pin := MeshInstance3D.new()
		pin.name = "cache_pin_%d" % i
		var pmesh := CylinderMesh.new()
		pmesh.top_radius = 0.06
		pmesh.bottom_radius = 0.07
		pmesh.height = 0.38
		pmesh.radial_segments = 8
		pin.mesh = pmesh
		pin.material_override = pmat
		pin.position = Vector3(-0.34 + side, 0.86, 0.34 + side * 0.6)
		node.add_child(pin)
		pin_mats.append(pmat)

	var light := OmniLight3D.new()
	light.name = "cache_light"
	light.position = Vector3(0.0, 1.45, 0.0)
	light.light_color = COLOR_HARMONIC
	light.light_energy = 0.4
	light.omni_range = 7.5
	light.set_meta("orchard_echo_light", true)
	light.set_meta("ignore_scavenger_light", true)
	node.add_child(light)

	var sign_lbl := _make_sign(node, Vector3(-.48, .36, .48), "LISTENER'S CACHE", COLOR_CAPTURED)
	Signs.board(sign_lbl, -PI * .25, m, {"mat": m.iron, "room": "LISTENER'S CACHE\n•   0 / 2 ECHOES"})

	var cache := {
		"node": node,
		"lid": lid,
		"core": core,
		"core_mat": core_mat,
		"pin_mats": pin_mats,
		"light": light,
		"sign": sign_lbl,
		"pickups_spawned": false,
	}
	if bool(st.get("echo_cache_opened", false)):
		_spawn_cache_pickups(game, cache)
	return cache


static func _spawn_hub_hunters(game, st: Dictionary) -> Array[CharacterBody3D]:
	var hunters: Array[CharacterBody3D] = []
	var dead_list: Array = st.get("dead", []) if st.get("dead") is Array else []
	for spec: Dictionary in HUNTER_SPECS:
		var enemy_id: String = str(spec.id)
		if dead_list.has(enemy_id):
			continue
		var before_count: int = game.enemies.size()
		game._enemy(spec.pos, false, enemy_id, false, "stalker")
		if game.enemies.size() <= before_count:
			continue
		var enemy: CharacterBody3D = game.enemies.back()
		if not is_instance_valid(enemy) or str(enemy.get_meta("id", "")) != enemy_id:
			continue
		var route: Array = spec.route.duplicate()
		enemy.set_meta("orchard_hub_hunter", true)
		enemy.set_meta("home_pos", route[0])
		enemy.set_meta("patrol_points", route)
		enemy.set_meta("patrol_index", 1 % route.size())
		enemy.set_meta("patrol_dwell", 2.5 + float(hunters.size()) * 1.1)
		hunters.append(enemy)
	return hunters


# =============================================================================
# Phase Transitions & Chorus Decoy Replays
# =============================================================================

static func _on_phase_change(game, rt: Dictionary, st: Dictionary, prev_phase: String, next_phase: String) -> void:
	if next_phase == "warning":
		var armed_any := false
		for tid: String in rt.tree_order:
			var tree: Dictionary = rt.trees[tid]
			if _tree_has_memory(tree) and not bool(tree.next_cycle):
				armed_any = true
				_sound_at(game, "choir_whisper", tree.pos + Vector3.UP * 2.0, float(tree.pitch))
		if armed_any and not bool(rt.warning_shown):
			rt.warning_shown = true
			_message(game, "THE REMEMBERING BOUGHS HUM   •   CHORUS IN 3s", 2.6)
	elif next_phase == "chorus":
		rt.chorus_cycle = int(rt.chorus_cycle) + 1
		rt.cycle_lures.clear()
		var singing_sound_count := 0
		for tid: String in rt.tree_order:
			var tree: Dictionary = rt.trees[tid]
			if _tree_has_memory(tree) and not bool(tree.next_cycle):
				tree.active_replay = true
				tree.replayed_this_chorus = true
				tree.pulse_timer = REPLAY_INTERVAL
				tree.pulse_count = 0
				if bool(tree.mem_sound) or bool(tree.primed):
					singing_sound_count += 1
				_emit_tree_replay(game, rt, tree, true)
		# Acoustic Choir fallback: 3+ singing trees in one chorus always resonate the cache open (zero kills).
		if singing_sound_count >= 3 and not bool(st.get("echo_cache_opened", false)):
			st["echo_lure_count"] = maxi(int(st.get("echo_lure_count", 0)), LOCKS_REQUIRED)
			_unlock_cache(game, rt, st, "THE ORCHARD CHORD RESONATED THE CACHE OPEN")
	elif prev_phase == "chorus":
		var changed := false
		for tid: String in rt.tree_order:
			var tree: Dictionary = rt.trees[tid]
			if bool(tree.replayed_this_chorus):
				tree.mem_sound = false
				tree.primed = false
				tree.mem_strength = 0.0
				tree.mem_kind = ""
				tree.mem_light = false
				tree.mem_light_energy = 0.0
				tree.active_replay = false
				tree.replayed_this_chorus = false
				tree.pulse_count = 0
				changed = true
			if bool(tree.next_cycle):
				tree.next_cycle = false
		if changed:
			_persist_trees(rt, st)


static func _step_chorus_replays(game, rt: Dictionary, _st: Dictionary, delta: float) -> void:
	for tid: String in rt.tree_order:
		var tree: Dictionary = rt.trees[tid]
		if not bool(tree.active_replay):
			continue
		if bool(tree.mem_sound) or bool(tree.primed):
			tree.pulse_timer = float(tree.pulse_timer) - delta
			if float(tree.pulse_timer) <= 0.0 and int(tree.pulse_count) < 3:
				tree.pulse_timer = REPLAY_INTERVAL
				_emit_tree_replay(game, rt, tree, false)
		if bool(tree.mem_light):
			_apply_light_flare_dazzle(rt, tree)


static func _emit_tree_replay(game, rt: Dictionary, tree: Dictionary, initial: bool) -> void:
	var has_sound := bool(tree.mem_sound) or bool(tree.primed)
	var has_light := bool(tree.mem_light)
	var harmonic := has_sound and has_light
	var replay_pos: Vector3 = tree.device_pos + Vector3.UP * 0.1
	var col: Color = COLOR_HARMONIC if harmonic else (COLOR_PRIMED if bool(tree.primed) else (COLOR_CAPTURED if has_sound else tree.mem_light_color))

	if has_sound:
		var radius := 28.0 if (harmonic or bool(tree.primed)) else 24.0
		var strength := 2.8 if harmonic else (2.5 if bool(tree.primed) else maxf(2.3, float(tree.mem_strength)))
		PhysicsSandbox.emit_noise(game.noise_events, replay_pos, radius, strength)
		var ev: Dictionary = game.noise_events.back()
		ev["echo_replay"] = true
		ev["echo_tree"] = tree.id
		ev["harmonic"] = harmonic
		rt.replays_emitted = int(rt.replays_emitted) + 1
		tree.pulse_count = int(tree.pulse_count) + 1
		if game.has_method("_shockwave"):
			game._shockwave(tree.pos + Vector3.UP * 0.16, col, 6.2 if harmonic else 5.2)
		_sound_at(game, "resonance_wave" if initial else "vo_chime_echo", tree.pos + Vector3.UP * 1.8, float(tree.pitch))
	elif has_light and initial:
		# Light-only memory replays a radiant beacon flare without hijacking a sound decoy's lure.
		if game.has_method("_shockwave"):
			game._shockwave(tree.pos + Vector3.UP * 0.16, col, 4.6)
		_sound_at(game, "vo_chime_echo", tree.pos + Vector3.UP * 1.8, float(tree.pitch) * 1.15)
	if is_instance_valid(rt.root):
		_spawn_echo_flash(rt.root, tree.device_pos + Vector3.UP * 1.5, col, 4.2 if harmonic else 3.2, 9.5, 0.45)


static func _apply_light_flare_dazzle(rt: Dictionary, tree: Dictionary) -> void:
	for entry: Variant in rt.hunters:
		if not is_instance_valid(entry):
			continue
		var hunter := entry as CharacterBody3D
		if hunter.is_queued_for_deletion():
			continue
		if _flat_dist(hunter.global_position, tree.device_pos) <= 4.5:
			hunter.velocity.x *= 0.84
			hunter.velocity.z *= 0.84


# =============================================================================
# Sound & Light Memory Capture (Calm & Warning)
# =============================================================================

static func _capture_noises(game, rt: Dictionary, st: Dictionary) -> void:
	var events: Array = game.noise_events
	var seen: Array = rt.seen_noises
	# Prune expired noise references from seen tracking.
	for i in range(seen.size() - 1, -1, -1):
		var still_present := false
		for ev in events:
			if is_same(ev, seen[i]):
				still_present = true
				break
		if not still_present:
			seen.remove_at(i)

	if events.is_empty():
		return

	var changed := false
	for ev in events:
		if not ev is Dictionary:
			continue
		if bool(ev.get("echo_replay", false)):
			continue
		var already_seen := false
		for s in seen:
			if is_same(ev, s):
				already_seen = true
				break
		if already_seen:
			continue
		seen.append(ev)

		var strength := float(ev.get("strength", 0.0))
		var ttl := float(ev.get("ttl", 0.0))
		var ev_radius := float(ev.get("radius", 0.0))
		if (strength < LOUD_THRESHOLD and not ev.get("knock", false)) or ttl <= 0.0 or ev_radius <= 0.0:
			continue
		var ev_pos: Vector3 = ev.get("pos", Vector3.ZERO)
		if absf(ev_pos.y) > 4.0:
			continue
		var best_tree := _nearest_tree_for_sound(rt, ev_pos, ev_radius)
		if best_tree.is_empty():
			continue

		best_tree.mem_sound = true
		best_tree.mem_strength = clampf(maxf(float(best_tree.mem_strength), strength), 1.4, 3.0)
		if not bool(best_tree.primed):
			best_tree.mem_kind = _classify_sound(strength)
		best_tree.capture_flash = 1.0
		rt.sound_captures = int(rt.sound_captures) + 1
		changed = true

		_sound_at(game, "vo_chime_echo", best_tree.device_pos + Vector3.UP * 1.2, float(best_tree.pitch))
		if is_instance_valid(rt.root):
			_spawn_echo_flash(rt.root, best_tree.device_pos + Vector3.UP * 1.4, COLOR_CAPTURED, 2.8, 6.5, 0.32)

		if not bool(st.get("echo_learned_capture", false)):
			st["echo_learned_capture"] = true
			_story_event(
				game,
				"orchard_echo_capture",
				"THE LISTENING BOUGHS",
				"The four courtyard trees drink loud sounds—sprints, crashes, repulse blasts—and hold them in their sap until Chorus, when they sing them back as decoys.",
				"THE BOUGH DRANK YOUR SOUND   •   IT WILL REPLAY AT CHORUS"
			)

	if changed:
		_persist_trees(rt, st)


static func _nearest_tree_for_sound(rt: Dictionary, pos: Vector3, ev_radius: float) -> Dictionary:
	var reach := minf(CAPTURE_RADIUS, ev_radius)
	var best: Dictionary = {}
	var best_d := reach + 0.001
	for tid: String in rt.tree_order:
		var tree: Dictionary = rt.trees[tid]
		var d := _flat_dist(pos, tree.pos)
		if d <= reach and d < best_d:
			best_d = d
			best = tree
	return best


static func _capture_lights(game, rt: Dictionary, st: Dictionary, _delta: float) -> void:
	var clock: float = float(rt.clock)
	if clock - float(rt.light_cache_t) >= 0.45:
		rt.light_cache_t = clock
		rt.scene_lights = _collect_external_lights(game, rt)

	var changed := false
	for tid: String in rt.tree_order:
		var tree: Dictionary = rt.trees[tid]
		var sample := _sample_tree_light(game, rt, tree.pos + Vector3.UP * 1.2)
		if float(sample.intensity) < 0.25:
			continue
		var was_lit := bool(tree.mem_light)
		tree.mem_light = true
		tree.mem_light_color = sample.color
		tree.mem_light_energy = clampf(float(sample.intensity) * 3.5, 2.4, 5.5)
		if not was_lit:
			tree.capture_flash = maxf(float(tree.capture_flash), 0.9)
			rt.light_captures = int(rt.light_captures) + 1
			changed = true
			_sound_at(game, "vo_chime_echo", tree.device_pos + Vector3.UP * 1.2, float(tree.pitch) * 1.18)
			if is_instance_valid(rt.root):
				_spawn_echo_flash(rt.root, tree.device_pos + Vector3.UP * 1.4, sample.color, 2.8, 6.5, 0.32)
			if not bool(st.get("echo_learned_light", false)):
				st["echo_learned_light"] = true
				_story_event(
					game,
					"orchard_echo_light",
					"SAP AND LANTERN",
					"Bright flame or spell-light lingers in the orchard bark. When Chorus breaks, a lit bough flares back—and paired with sound, its harmonic call pulls hunters twice as hard.",
					"THE BOUGH HELD YOUR LIGHT   •   IT WILL FLARE AT CHORUS"
				)

	if changed:
		_persist_trees(rt, st)


static func _snapshot_baseline_lights(root: Node3D) -> Dictionary:
	var baseline := {}
	if not is_instance_valid(root):
		return baseline
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is OmniLight3D or node is SpotLight3D:
			baseline[node.get_instance_id()] = true
		for child in node.get_children():
			stack.append(child)
	return baseline


static func _collect_external_lights(game, rt: Dictionary) -> Array[Light3D]:
	var root: Node3D = rt.root
	var baseline: Dictionary = rt.get("baseline_lights", {})
	var lights: Array[Light3D] = []
	if is_instance_valid(root):
		var stack: Array[Node] = [root]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is OmniLight3D or node is SpotLight3D:
				var l := node as Light3D
				if not bool(l.get_meta("orchard_echo_light", false)):
					var explicit := bool(l.get_meta("echo_light_source", false)) or bool(l.get_meta("bright_light", false))
					if explicit or not baseline.has(l.get_instance_id()):
						var lname := l.name.to_lower()
						if not lname.contains("ambient") and not lname.contains("fill") and not lname.contains("sky") and not lname.contains("moon"):
							lights.append(l)
			for child in node.get_children():
				stack.append(child)
	var player: Node3D = game.get("player")
	if is_instance_valid(player):
		for child in player.find_children("*", "Light3D", true, false):
			if (child is OmniLight3D or child is SpotLight3D) and not lights.has(child):
				lights.append(child as Light3D)
	return lights


static func _sample_tree_light(game, rt: Dictionary, sample_pt: Vector3) -> Dictionary:
	var best_intensity := 0.0
	var best_color := COLOR_LIGHT

	# 1. Active fire patches (e.g. Cinder Thurible).
	var patches: Variant = game.get("active_fire_patches")
	if patches is Array:
		for patch in patches:
			if not patch is Dictionary or float(patch.get("time_left", 0.0)) <= 0.0:
				continue
			var node := patch.get("node") as Node3D
			if not is_instance_valid(node):
				continue
			var d := sample_pt.distance_to(node.global_position + Vector3.UP * 0.5)
			if d < LIGHT_CAPTURE_RADIUS:
				var val := (1.0 - d / LIGHT_CAPTURE_RADIUS) * 1.7
				if val > best_intensity:
					best_intensity = val
					best_color = Color("ff9a48")

	# 2. Flying player spell bolts.
	var bolts: Variant = game.get("bolts")
	if bolts is Array:
		for bolt in bolts:
			if not bolt is Dictionary:
				continue
			var node := bolt.get("node") as Node3D
			if not is_instance_valid(node):
				continue
			var d := sample_pt.distance_to(node.global_position)
			if d < LIGHT_CAPTURE_RADIUS:
				var val := (1.0 - d / LIGHT_CAPTURE_RADIUS) * 1.4
				if val > best_intensity:
					best_intensity = val
					var bkind := str(bolt.get("kind", ""))
					best_color = Color("ff9a48") if bkind == "fire" else COLOR_PRIMED

	# 3. Registered torches in game.torches.
	var torches: Variant = game.get("torches")
	if torches is Array:
		for item in torches:
			var l := item as OmniLight3D
			if not is_instance_valid(l) or not l.is_visible_in_tree() or l.light_energy < 0.8:
				continue
			if bool(l.get_meta("orchard_echo_light", false)):
				continue
			var r := minf(LIGHT_CAPTURE_RADIUS, maxf(l.omni_range, 4.5))
			var d := sample_pt.distance_to(l.global_position)
			if d < r:
				var val := (1.0 - d / r) * clampf(l.light_energy / 2.4, 0.4, 2.0)
				if val > best_intensity:
					best_intensity = val
					best_color = l.light_color

	# 4. External scene & player lights (excluding our own echo lights & broad room fill).
	var player: Node3D = game.get("player")
	for item in rt.scene_lights:
		if not is_instance_valid(item):
			continue
		var l := item as Light3D
		if not is_instance_valid(l) or not l.is_visible_in_tree() or l.light_energy < 0.9:
			continue
		if bool(l.get_meta("orchard_echo_light", false)):
			continue
		var on_player := is_instance_valid(player) and (l == player or player.is_ancestor_of(l))
		var val := 0.0
		if l is OmniLight3D:
			var om := l as OmniLight3D
			var tagged := on_player or bool(om.get_meta("echo_light_source", false)) or bool(om.get_meta("bright_light", false))
			if not tagged and om.omni_range > 13.0:
				continue
			var r := minf(LIGHT_CAPTURE_RADIUS, om.omni_range)
			var d := sample_pt.distance_to(om.global_position)
			if d < r and r > 0.1:
				val = (1.0 - d / r) * clampf(om.light_energy / 2.5, 0.4, 2.0)
		elif l is SpotLight3D:
			var sp := l as SpotLight3D
			var r := minf(LIGHT_CAPTURE_RADIUS + 2.0, sp.spot_range)
			var to_p := sample_pt - sp.global_position
			var d := to_p.length()
			if d < r and d > 0.01:
				var fwd := -sp.global_transform.basis.z
				var angle_deg := rad_to_deg(acos(clampf(fwd.dot(to_p / d), -1.0, 1.0)))
				if angle_deg <= sp.spot_angle + 10.0:
					val = (1.0 - d / r) * clampf(sp.light_energy / 2.2, 0.45, 2.0)
		if val > best_intensity:
			best_intensity = val
			best_color = l.light_color

	return {"intensity": best_intensity, "color": best_color}


# =============================================================================
# Deliberate Priming & Optional Listener's Cache Reward
# =============================================================================

static func _prime_tree(game, rt: Dictionary, st: Dictionary, tree: Dictionary, for_next: bool) -> void:
	tree.mem_sound = true
	tree.primed = true
	tree.mem_strength = maxf(float(tree.mem_strength), 2.5)
	tree.mem_kind = "primed"
	tree.capture_flash = 1.0
	if for_next:
		tree.next_cycle = true
	st["echo_primed_ever"] = true
	st["echo_prime_count"] = int(st.get("echo_prime_count", 0)) + 1
	_persist_trees(rt, st)

	# Quiet tactile tap — does NOT emit a loud noise_event so stealth stays intact.
	_sound_at(game, "vo_chime_echo", tree.device_pos + Vector3.UP * 1.2, float(tree.pitch))
	if is_instance_valid(rt.root):
		_spawn_echo_flash(rt.root, tree.device_pos + Vector3.UP * 1.4, COLOR_PRIMED, 3.0, 7.0, 0.35)
	var suffix := "NEXT CHORUS" if for_next else "CHORUS"
	_message(game, "%s PRIMED   •   WILL SING AT %s" % [str(tree.label), suffix], 2.6)
	if not bool(st.get("echo_prime_noted", false)):
		st["echo_prime_noted"] = true
		_story_event(
			game,
			"orchard_echo_prime",
			"THE TUNER'S TAP",
			"A quiet tap on a courtyard resonator arms the bough without alerting the sound hunters. Step clear before Chorus and the tree will draw them away.",
			""
		)
	_apply_tree_visuals(tree, str(rt.phase), float(rt.phase_time), float(rt.clock))


static func _check_chorus_lures(game, rt: Dictionary, st: Dictionary) -> void:
	var cycle_lures: Dictionary = rt.cycle_lures
	for entry: Variant in rt.hunters:
		if not is_instance_valid(entry):
			continue
		var hunter := entry as CharacterBody3D
		if hunter.is_queued_for_deletion():
			continue
		if float(hunter.get_meta("search_time", 0.0)) <= 0.0:
			continue
		var route: Variant = hunter.get_meta("sound_route", [])
		if not route is Array or route.is_empty():
			continue
		var dest: Vector3 = route.back()
		var hunter_id := str(hunter.get_meta("id", hunter.get_instance_id()))

		for tid: String in rt.tree_order:
			var tree: Dictionary = rt.trees[tid]
			if not bool(tree.active_replay) or not (bool(tree.mem_sound) or bool(tree.primed)):
				continue
			if _flat_dist(dest, tree.device_pos) > 1.45:
				continue
			if _flat_dist(hunter.global_position, tree.device_pos) > LURE_PROXIMITY:
				continue
			var lure_key := "%d:%s:%s" % [int(rt.chorus_cycle), tid, hunter_id]
			if cycle_lures.has(lure_key):
				continue
			cycle_lures[lure_key] = true
			_register_successful_lure(game, rt, st, tree)


static func _register_successful_lure(game, rt: Dictionary, st: Dictionary, tree: Dictionary) -> void:
	var harmonic := (bool(tree.mem_sound) or bool(tree.primed)) and bool(tree.mem_light)
	var delta_locks := 2 if harmonic else 1
	var prev_count := int(st.get("echo_lure_count", 0))
	var next_count := prev_count + delta_locks
	st["echo_lure_count"] = next_count

	var lured_trees: Array = []
	var existing: Variant = st.get("echo_lured_trees", [])
	if existing is Array:
		lured_trees = existing.duplicate()
	if not lured_trees.has(tree.id):
		lured_trees.append(tree.id)
	st["echo_lured_trees"] = lured_trees

	if is_instance_valid(rt.root):
		Visuals.spawn_lightning_arc(rt.root, tree.device_pos + Vector3.UP * 1.4, CACHE_POS + Vector3.UP * 1.0, COLOR_HARMONIC if harmonic else COLOR_PRIMED, 0.55)
	_sound_at(game, "bell", CACHE_POS + Vector3.UP * 1.0, 1.35 if harmonic else 1.18)

	if not bool(st.get("echo_cache_opened", false)):
		if next_count >= LOCKS_REQUIRED or lured_trees.size() >= LOCKS_REQUIRED:
			var reason := "HARMONIC DECOY UNSEALED THE LISTENER'S CACHE" if harmonic else "LISTENER'S CACHE UNSEALED   •   NORTH-EAST CORNER"
			_unlock_cache(game, rt, st, reason)
		else:
			_message(game, "HUNTER DRAWN TO %s   •   CACHE RESONANCE %d / %d" % [str(tree.label), mini(LOCKS_REQUIRED, next_count), LOCKS_REQUIRED], 3.0)
	_sync_cache_visuals(game, rt, st, true)


static func _unlock_cache(game, rt: Dictionary, st: Dictionary, banner_msg: String) -> void:
	if bool(st.get("echo_cache_opened", false)):
		return
	st["echo_cache_opened"] = true
	var cache: Dictionary = rt.cache
	_spawn_cache_pickups(game, cache)
	_sound_at(game, "iron_release", CACHE_POS + Vector3.UP * 0.9, 1.2)
	_sound_at(game, "bell", CACHE_POS + Vector3.UP * 1.2, 1.42)
	if is_instance_valid(rt.root):
		_spawn_echo_flash(rt.root, CACHE_POS + Vector3.UP * 1.3, COLOR_HARMONIC, 5.2, 11.0, 0.65)
	if game.has_method("_shockwave"):
		game._shockwave(CACHE_POS + Vector3.UP * 0.14, COLOR_HARMONIC, 4.5)
	var narrative: Node = game.get("narrative")
	if is_instance_valid(narrative) and narrative.has_method("show_style_banner"):
		narrative.show_style_banner("LISTENER'S CACHE UNSEALED", COLOR_HARMONIC)
	_story_event(
		game,
		"orchard_echo_cache",
		"THE LISTENER'S CACHE",
		"The orchard answers a clever voice faster than an axe. By drawing the hub hunters to the singing boughs during Chorus, I unsealed the keepers' reliquary in the north-east corner without spilling blood.",
		banner_msg
	)
	_sync_cache_visuals(game, rt, st, true)


static func _spawn_cache_pickups(game, cache: Dictionary) -> void:
	if bool(cache.get("pickups_spawned", false)):
		return
	cache.pickups_spawned = true
	if not game.has_method("_pickup"):
		return
	game._pickup(CACHE_POS + Vector3(-0.72, 0.72, 0.38), "flask", "orchard_echo_cache_flask")
	game._pickup(CACHE_POS + Vector3(0.0, 0.72, -0.62), "mana", "orchard_echo_cache_mana")
	game._pickup(CACHE_POS + Vector3(0.68, 0.72, 0.38), "green", "orchard_echo_cache_green")


static func _claim_cache_blessing(game, rt: Dictionary, st: Dictionary) -> void:
	if bool(st.get("echo_cache_claimed", false)):
		return
	st["echo_cache_claimed"] = true
	if "hp" in game and "max_hp" in game:
		game.hp = mini(int(game.max_hp), int(game.hp) + 25)
	if "mana" in game and "max_mana" in game:
		game.mana = mini(int(game.max_mana), int(game.mana) + 30)
	if "green_mana" in game and "max_mana" in game:
		game.green_mana = mini(int(game.max_mana), int(game.green_mana) + 30)
	_sound_at(game, "bell", CACHE_POS + Vector3.UP * 1.1, 1.5)
	var narrative: Node = game.get("narrative")
	if is_instance_valid(narrative) and narrative.has_method("say"):
		narrative.say("ILSE", "You didn't have to cut them down. The trees remember who listened.", 4.5)
	_message(game, "ECHO-TUNER'S DRAUGHT   •   VITALITY & MANA RESTORED", 3.4)
	_sync_cache_visuals(game, rt, st, true)


# =============================================================================
# Hub Sound Hunters Roaming Patrol (Reuses Native EnemyAI Stalker Hearing)
# =============================================================================

static func _step_hub_hunters(game, rt: Dictionary, delta: float) -> void:
	var hunters: Array = rt.hunters
	var player: Node3D = game.get("player")
	var player_pos := player.global_position if is_instance_valid(player) else Vector3(0.0, 0.0, 34.0)

	for i in range(hunters.size() - 1, -1, -1):
		var hunter: CharacterBody3D = hunters[i] if is_instance_valid(hunters[i]) else null
		if not is_instance_valid(hunter) or hunter.is_queued_for_deletion() or not game.enemies.has(hunter):
			hunters.remove_at(i)
			continue
		var route: Variant = hunter.get_meta("patrol_points", [])
		if not route is Array or route.is_empty():
			continue

		# Keep hub hunters out of approach (z > 14) and wing corridors if anything lures/pushes them out.
		var pos := hunter.global_position
		if absf(pos.x) > COURTYARD_HALF - 0.55 or absf(pos.z) > COURTYARD_HALF - 0.55:
			var nearest_wp := _nearest_waypoint(route, pos)
			hunter.set_meta("home_pos", nearest_wp)
			var sroute: Variant = hunter.get_meta("sound_route", [])
			if sroute is Array and not sroute.is_empty():
				var dest: Vector3 = sroute.back()
				if absf(dest.x) > COURTYARD_HALF - 0.4 or absf(dest.z) > COURTYARD_HALF - 0.4:
					hunter.set_meta("search_time", 0.0)
					hunter.set_meta("return_route", [nearest_wp])
			continue

		# Advance roaming patrol waypoint only when idle (not investigating sound, attacking, or fighting).
		var searching := float(hunter.get_meta("search_time", 0.0)) > 0.0
		var busy := float(hunter.get_meta("windup", 0.0)) > 0.0 or float(hunter.get_meta("stagger", 0.0)) > 0.0 or float(hunter.get_meta("rush_timer", 0.0)) > 0.0
		var near_player := _flat_dist(pos, player_pos) < 6.0
		if searching or busy or near_player:
			continue

		var dwell := maxf(0.0, float(hunter.get_meta("patrol_dwell", 4.0)) - delta)
		var home: Vector3 = hunter.get_meta("home_pos", route[0])
		if _flat_dist(pos, home) <= 3.1 or dwell <= 0.0:
			var idx: int = (int(hunter.get_meta("patrol_index", 0)) + 1) % route.size()
			hunter.set_meta("patrol_index", idx)
			hunter.set_meta("home_pos", route[idx])
			hunter.set_meta("return_route", [])
			hunter.set_meta("patrol_dwell", 5.2)
		else:
			hunter.set_meta("patrol_dwell", dwell)


static func _nearest_waypoint(route: Array, pos: Vector3) -> Vector3:
	var best: Vector3 = route[0]
	var best_d := INF
	for wp in route:
		var v: Vector3 = wp
		var d := _flat_dist(pos, v)
		if d < best_d:
			best_d = d
			best = v
	return best


# =============================================================================
# Visual Telegraphs & Persistence Helpers
# =============================================================================

static func _apply_tree_visuals(tree: Dictionary, phase_key: String, phase_t: float, clock: float) -> void:
	var has_sound := bool(tree.mem_sound) or bool(tree.primed)
	var has_light := bool(tree.mem_light)
	var harmonic := has_sound and has_light
	var armed := (has_sound or has_light) and not bool(tree.next_cycle)
	var flash := float(tree.capture_flash)

	var base_col := COLOR_DORMANT
	if harmonic:
		base_col = COLOR_HARMONIC
	elif bool(tree.primed):
		base_col = COLOR_PRIMED
	elif has_sound:
		base_col = COLOR_CAPTURED
	elif has_light:
		base_col = tree.mem_light_color

	var collar_mat: StandardMaterial3D = tree.collar_mat
	var orb_mat: StandardMaterial3D = tree.orb_mat
	var ring: MeshInstance3D = tree.ring
	var ring_mat: StandardMaterial3D = tree.ring_mat
	var beam: MeshInstance3D = tree.beam
	var beam_mat: StandardMaterial3D = tree.beam_mat
	var orb: MeshInstance3D = tree.orb
	var light: OmniLight3D = tree.light
	var sign_lbl: Label3D = tree.sign

	var pulse := 0.5 + 0.5 * sin(clock * (7.5 if phase_key == "warning" else 3.2) + float(tree.pitch) * 4.0)
	orb.position.y = 1.38 + sin(clock * 2.4 + float(tree.pitch) * 3.0) * 0.06

	if phase_key == "chorus" and bool(tree.active_replay):
		var wave_t := fposmod(phase_t * 1.15 + float(tree.pitch), 1.0)
		var energy := (5.8 if harmonic else (4.6 if has_light else 4.2)) * (0.85 + 0.25 * pulse)
		_set_mat(collar_mat, base_col, 3.2 + pulse * 1.4, 0.96)
		_set_mat(orb_mat, base_col, 4.0 + pulse * 1.6, 1.0)
		orb.scale = Vector3.ONE * (1.22 + 0.18 * pulse)
		ring.visible = true
		ring.scale = Vector3(1.0 + wave_t * 2.8, 1.0, 1.0 + wave_t * 2.8)
		_set_mat(ring_mat, base_col, 3.4, (1.0 - wave_t) * 0.78)
		beam.visible = true
		beam.scale = Vector3(1.0 + 0.22 * pulse, 1.0, 1.0 + 0.22 * pulse)
		_set_mat(beam_mat, base_col, 3.2 if harmonic else 2.5, 0.28 + 0.14 * pulse)
		light.light_color = base_col
		light.light_energy = energy
		light.omni_range = 14.0 if (harmonic or has_light) else 11.5
		sign_lbl.text = "%s\n•   %s" % [str(tree.label), "HARMONIC DECOY" if harmonic else ("SINGING DECOY" if has_sound else "LIGHT FLARE")]
		sign_lbl.modulate = base_col
	elif phase_key == "warning" and armed:
		var warn_frac := clampf(phase_t / PHASE_WARNING, 0.0, 1.0)
		var warn_col := base_col.lerp(COLOR_WARNING, 0.45 + 0.35 * pulse)
		_set_mat(collar_mat, warn_col, 2.2 + 1.8 * pulse, 0.95)
		_set_mat(orb_mat, warn_col, 2.8 + 2.0 * pulse, 1.0)
		orb.scale = Vector3.ONE * (1.1 + 0.14 * pulse)
		ring.visible = true
		var r_scale := 1.05 + warn_frac * 1.45 + 0.12 * pulse
		ring.scale = Vector3(r_scale, 1.0, r_scale)
		_set_mat(ring_mat, COLOR_WARNING, 3.0, 0.45 + 0.38 * pulse)
		beam.visible = false
		light.light_color = warn_col
		light.light_energy = 2.4 + 2.2 * pulse
		light.omni_range = 10.0
		sign_lbl.text = "%s\n•   WAKING" % str(tree.label)
		sign_lbl.modulate = COLOR_WARNING
	elif has_sound or has_light:
		var glow := (2.6 if harmonic else 2.0) + flash * 2.2 + pulse * 0.45
		_set_mat(collar_mat, base_col, glow, 0.94)
		_set_mat(orb_mat, base_col, glow + 0.6, 0.98)
		orb.scale = Vector3.ONE * (1.06 + flash * 0.25)
		ring.visible = flash > 0.08
		if ring.visible:
			ring.scale = Vector3.ONE * (1.0 + (1.0 - flash) * 1.4)
			_set_mat(ring_mat, base_col, 2.6, flash * 0.72)
		beam.visible = false
		light.light_color = base_col
		light.light_energy = 1.65 + flash * 2.0 + pulse * 0.35
		light.omni_range = 8.5
		var tag := "HARMONIC READY" if harmonic else ("PRIMED" if bool(tree.primed) else ("ECHO HELD" if has_sound else "LIGHT HELD"))
		sign_lbl.text = "%s\n•   %s" % [str(tree.label), tag]
		sign_lbl.modulate = base_col
	else:
		_set_mat(collar_mat, COLOR_DORMANT, 0.35 + pulse * 0.15, 0.88)
		_set_mat(orb_mat, COLOR_DORMANT, 0.45 + pulse * 0.18, 0.90)
		orb.scale = Vector3.ONE
		ring.visible = false
		beam.visible = false
		light.light_color = COLOR_DORMANT
		light.light_energy = 0.28 + pulse * 0.12
		light.omni_range = 5.5
		sign_lbl.text = str(tree.label)
		sign_lbl.modulate = Color("9ab8b5")


static func _sync_cache_visuals(_game, rt: Dictionary, st: Dictionary, _animate: bool) -> void:
	var cache: Dictionary = rt.cache
	var opened := bool(st.get("echo_cache_opened", false))
	var claimed := bool(st.get("echo_cache_claimed", false))
	var progress := mini(LOCKS_REQUIRED, int(st.get("echo_lure_count", 0)))
	if opened:
		progress = LOCKS_REQUIRED

	var pin_mats: Array = cache.pin_mats
	for i in pin_mats.size():
		var lit := i < progress
		_set_mat(pin_mats[i], COLOR_PRIMED if lit else COLOR_DORMANT, 2.8 if lit else 0.3, 0.95)

	var lid: Node3D = cache.lid
	var core: MeshInstance3D = cache.core
	var light: OmniLight3D = cache.light
	var sign_lbl: Label3D = cache.sign
	lid.visible = not opened
	core.visible = opened and not claimed
	if opened:
		light.light_color = COLOR_HARMONIC if not claimed else COLOR_PRIMED
		light.light_energy = 4.2 if not claimed else 1.4
		sign_lbl.text = "LISTENER'S CACHE\n•   CLAIMED" if claimed else "LISTENER'S CACHE\n•   UNSEALED"
		sign_lbl.modulate = COLOR_PRIMED if claimed else COLOR_HARMONIC
	else:
		light.light_color = COLOR_CAPTURED if progress > 0 else COLOR_DORMANT
		light.light_energy = 1.6 if progress > 0 else 0.4
		sign_lbl.text = "LISTENER'S CACHE\n•   %d / %d ECHOES" % [progress, LOCKS_REQUIRED]
		sign_lbl.modulate = COLOR_CAPTURED if progress > 0 else Color("9ab8b5")


static func _persist_trees(rt: Dictionary, st: Dictionary) -> void:
	var saved := {}
	for tid: String in rt.tree_order:
		var tree: Dictionary = rt.trees[tid]
		saved[tid] = {
			"sound": bool(tree.mem_sound),
			"primed": bool(tree.primed),
			"strength": float(tree.mem_strength),
			"kind": str(tree.mem_kind),
			"light": bool(tree.mem_light),
			"light_hex": (tree.mem_light_color as Color).to_html(false),
			"light_energy": float(tree.mem_light_energy),
		}
	st["echo_trees"] = saved


static func _tree_has_memory(tree: Dictionary) -> bool:
	return bool(tree.mem_sound) or bool(tree.primed) or bool(tree.mem_light)


static func _classify_sound(strength: float) -> String:
	if strength >= 2.2:
		return "crash"
	if strength >= 1.5:
		return "impact"
	return "footfall"


static func _norm_phase(phase: String) -> String:
	var key := phase.strip_edges().to_lower()
	if key in ["calm", "warning", "chorus"]:
		return key
	return "calm"


static func _glow_material(color: Color, emission_energy: float, alpha: float = 1.0, unshaded: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.roughness = 0.45
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = emission_energy
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 0.99 or unshaded:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func _set_mat(mat: StandardMaterial3D, color: Color, emission_energy: float, alpha: float) -> void:
	mat.albedo_color = Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))
	mat.emission = color
	mat.emission_energy_multiplier = emission_energy


static func _make_sign(parent: Node3D, pos: Vector3, words: String, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	label.text = words
	label.modulate = tint
	label.font_size = 34
	label.outline_size = 7
	label.pixel_size = .0033
	parent.add_child(label)
	return label


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _sound_at(game, cue: String, pos: Vector3, pitch: float = 1.0) -> void:
	if game.has_method("_sound_at"):
		game._sound_at(cue, pos, pitch)


static func _message(game, text: String, seconds: float = 3.0) -> void:
	if game.has_method("_message"):
		game._message(text, seconds)


static func _spawn_echo_flash(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float, duration: float) -> void:
	if not is_instance_valid(parent):
		return
	var light := OmniLight3D.new()
	light.name = "echo_flash_light"
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.set_meta("orchard_echo_light", true)
	light.set_meta("ignore_scavenger_light", true)
	parent.add_child(light)
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, duration)
	tw.tween_callback(light.queue_free)


static func _story_event(game, event_id: String, title: String, body: String, short_message: String) -> void:
	if game.has_method("_story_event"):
		game._story_event(event_id, title, body, short_message)
