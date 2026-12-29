extends RefCounted

const Controls = preload("res://scripts/controls.gd")

## Chapter X — The Breach.
## Theme: Dark Messiah of Might and Magic. The environment is the weapon and
## Repulse (Q) is the hero verb. Spike palisades, drop-offs, forge vents and a
## falling capstone are the one-hit answers; the sword is always the fallback.

const L = preload("res://scripts/level_builder.gd")

const ARRIVAL := Vector3(0.0, 0.1, 46.0)
const Cathedral = preload("res://scripts/chapters/chapter_11_cathedral.gd")
const Hand = preload("res://scripts/chapters/breach_hand.gd")
const Wicket = preload("res://scripts/chapters/breach_wicket.gd")
const RETURN_EXIT := Vector3(0.0, 0.0, 52.0)

# --- Sable Gate (lower ward, south) ---
const GATE_LEVER := Vector3(6.0, 0.0, 26.0)
const PORTCULLIS := Vector3(0.0, 5.0, 18.0)
const PORTCULLIS_RAISED_Y := 5.0
const PORTCULLIS_LOWERED_Y := 1.5
const GATE_CRUSH_ZONE := Vector3(0.0, 0.0, 18.0)
# --- Weeping Foundry (inner wall, middle) ---
const FOUNDRY_LEVER := Vector3(0.0, 0.0, -2.0)
const FOUNDRY_VENT_ZS := [-10.0, -14.0, -18.0]
# The winch lets one lane go at a time. The fire starts at the far wall, walks
# to the winch, back, and to the winch once more: a lane glows, then burns whoever stands in it.
const FOUNDRY_WALK := [-18.0, -14.0, -10.0, -14.0, -18.0, -14.0, -10.0]
const FOUNDRY_GLOW := .8
const FOUNDRY_BURN := 1.0
const FOUNDRY_PURGE_DURATION := (FOUNDRY_GLOW + FOUNDRY_BURN) * 7
const FOUNDRY_LANE := 1.5 # half the width that burns the mob
const FOUNDRY_SCORCH := .8 # half the width that burns Caelen
# --- Last Rampart (crown of the wall, north) ---
const CAPSTONE_LEVER := Vector3(4.9, 0.0, -29.3)
const CAPSTONE := Vector3(0.0, 16.0, -36.0)
const CAPSTONE_LAND_Y := 1.5
const CAPSTONE_KILL_RADIUS := 3.2
const CAPSTONE_READY_Y := 15.85
const LORD_SPAWN := Vector3(0.0, 0.0, -40.0)
const DROP_KILL_Y := -8.0
const KILL_DAMAGE := 9999
const KICK_REFUND := 20

const CROWD_IDS := ["breach_crowd_1", "breach_crowd_2", "breach_crowd_3", "breach_crowd_4", "breach_crowd_5", "breach_crowd_6"]
const BREAKER_IDS := ["breach_breaker_1", "breach_breaker_2", "breach_breaker_3"]


static func default_state() -> Dictionary:
	return {
		"gate_flooded": false,
		"portcullis_settled": false,
		"foundry_done": false,
		"lord_dead": false,
		"lord_kill_kind": "",
		"rampart_done": false,
		"capstone_dropped": false,
		"capstone_settled": false,
		"spike_kills": 0,
		"drop_kills": 0,
		"crush_kills": 0,
		"ash_kills": 0,
		"hand_choice": "",
		"notice_taken": false,
		"notice_given": false,
		"hand_here": false,
		"hand_x": 0.0, "hand_y": 0.0, "hand_z": 0.0,
		"wicket_choice": "",
	}


static func build(game, st: Dictionary) -> void:
	var root: Node3D = game.level_root
	var m: Dictionary = game.mats

	# Repair legacy completed saves where the boss died before breach_held was
	# written to the checkpoint, and prevent mid-drop replays on reload.
	var lord_already_dead: bool = bool(st.get("lord_dead", false)) or bool(st.get("rampart_done", false)) or st.get("dead", []).has("breach_lord")
	if lord_already_dead:
		st.lord_dead = true
		st.rampart_done = true
		if str(st.get("lord_kill_kind", "")).is_empty():
			st["lord_kill_kind"] = "capstone" if (bool(st.get("capstone_settled", false)) or bool(st.get("capstone_dropped", false))) else "drop"
		if st.get("lord_kill_kind", "") == "capstone":
			st["capstone_settled"] = true
			st.capstone_dropped = true
		if not "breach_held" in game.story_flags:
			game._story_event(
				"breach_held",
				"THE BREACH IS HELD",
				"Some of them land on their feet and keep walking toward the city. The Hollow isn't consuming them. It's receiving them. The Gate never held it back — it kept it out. And now the city has invited it in. Far down on the seaward side, under the water, a bell has started to ring.",
				""
			)
	else:
		st.capstone_dropped = false
		st["capstone_settled"] = false
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = ARRIVAL
	game.story_director.register_arrival("from_parish", marker)

	# Return lift back to the Glass Parish (recessed south alcove supports both
	# physical walk-through and [E] interaction).
	var back := L.add_transition_zone(
		root, Transform3D(Basis(), RETURN_EXIT + Vector3.UP * 1.5), Vector3(4.0, 3.0, 2.4), "to_parish"
	)
	game.story_director.register_transition(
		back,
		back.get_meta("aperture"),
		{
			"id": "to_parish",
			"destination": "ch9_glass",
			"label": "THE GLASS PARISH",
			"arrival_id": "from_breach",
			"safe_return_id": "from_parish",
			"direction_local": Vector3.BACK
		}
	)

	_bell_landing(game, root, st)
	var env: Environment = game.world_env
	env.ambient_light_color = Color("6d708a")
	env.fog_light_color = Color("5a2430")
	env.fog_density = 0.008
	env.volumetric_fog_density = 0.010
	env.volumetric_fog_albedo = Color("8a3c46")
	var sky: ShaderMaterial = env.sky.sky_material
	sky.set_shader_parameter("zenith", Color("07060c"))
	sky.set_shader_parameter("horizon", Color("7a2e34"))

	_build_sable_gate(game, root, m, st)
	_build_foundry(game, root, m, st)
	_build_rampart(game, root, m, st)
	preload("res://scripts/chapters/breach_watch.gd").build(game, root, m)
	preload("res://scripts/chapters/breach_dressing.gd").build(game, root, m)
	Wicket.build(game, root, st)
	_sync_lever_feedback(root, st)

	# Full-width district checkpoints so flanking lanes never bypass saves.
	L.add_checkpoint_zone(game, Vector3(0, 3.0, 30), Vector3(28, 6, 4), "breach_gate", "The Sable Gate")
	L.add_checkpoint_zone(game, Vector3(0, 3.0, 2), Vector3(28, 6, 4), "breach_foundry", "The Weeping Foundry")
	L.add_checkpoint_zone(game, Vector3(0, 3.0, -26), Vector3(12, 6, 4), "breach_rampart", "The Last Rampart")

	_spawn_crowd(game, st)
	_spawn_breakers(game, st)
	_spawn_gatelord(game, st)

	if not "breach_arrival" in game.story_flags:
		var opening := _crown_opening(game)
		game._story_event(
			"breach_arrival",
			"THE BREACH",
			str(opening.journal),
			"REACH THE SABLE GATE"
		)
		game.narrative.say(
			"SERAPHINA",
			str(opening.sera),
			6.0,
			Color("ffcb93")
		)


static func _bell_landing(game, root: Node3D, st: Dictionary):
	var arrival := Marker3D.new()
	root.add_child(arrival)
	arrival.position = Vector3(0,.08,-45)
	arrival.rotation.y = PI
	game.story_director.register_arrival("from_cathedral",arrival)
	# Board deliberately with Use. The trigger sits beyond the parapet, so
	# dodging backwards during the fight never commits Caelen to a trip.
	var zone := L.add_transition_zone(root,Transform3D(Basis(),Vector3(0,1.5,-54)),Vector3(4,3,.5),"to_cathedral")
	game.story_director.register_transition(zone,zone.get_meta("aperture"),{
		"id":"to_cathedral","destination":"ch11_cathedral","label":"THE DROWNED CATHEDRAL",
		"arrival_id":"from_breach","safe_return_id":"from_cathedral",
		"direction_local":Vector3.FORWARD,"hears_out":true,"is_open":func():return bool(st.get("rampart_done",false))})
	var m: Dictionary = game.mats
	var lamp: Material = game._material(Color("52dfcb"),true)
	for side in [-1,1]:
		L.cylinder(root,"davit",Vector3(side*3,2.75,-53),.26,6,m.brass)
		L.hanging_chain(root,Vector3(side*1.75,5.5,-54.8),Vector3(side*1.75,3.6,-54.8),.15,m.iron)
		L.box(root,"jib",Vector3(side*3,5.7,-54),Vector3(.45,.43,2.4),m.iron,false)
	L.box(root,"windlass",Vector3(0,5.7,-54.8),Vector3(6.55,.48,.5),m.brass,false)
	var port := ShaderMaterial.new()
	port.shader = preload("res://shaders/bell_port.gdshader")
	L.cylinder(root,"bell_skirt",Vector3(0,.15,-55),2.56,1.9,m.copper,false,24)
	L.cylinder(root,"bell_glass",Vector3(0,1.95,-55),2.38,1.7,port,false,24)
	L.cone(root,"bell_crown",Vector3(0,3.42,-55),2.62,.86,1.26,m.brass,24)
	for i in 12:
		var a := i*TAU/12
		L.cylinder(root,"bell_frame",Vector3(sin(a)*2.41,1.92,-55+cos(a)*2.41),.14,2,m.iron)
	var plate := Cathedral.Crossing.sign_at(root,Vector3(0,4.64,-54.65),"DIVING BELL" if st.rampart_done else "BELL  •  LOCKED",0,.006)
	preload("res://scripts/signs.gd").board(plate, 0.0, m, {"mat": m.iron, "room": "BELL  •  LOCKED", "chain": 0.82, "glow": true})
	root.set_meta("bell_plate",plate)


static func _crown_opening(game) -> Dictionary:
	var glass_state: Dictionary = game.level_states.get("ch9_glass", {})
	var choice := str(glass_state.get("crown_choice", ""))
	match choice:
		"forgive":
			return {
				"journal": "With the Crown's ledger erased, the Wardens had no debt left to police — so they threw open the lower gates and let the Hollow's tide onto the wall. A displaced mob is battering at the Sable Gate. The city lies behind me. I do not have to kill them all. I only have to make the city fight for me.",
				"sera": "You burned the ledger. The Wardens left their keys in the locks. Pull the gate chain, Caelen."
			}
		"remember":
			return {
				"journal": "When the Parish gave back every stolen name, the ones cast into the Hollow remembered where they belonged — and the Wardens opened the lower gates rather than face them. A mob is battering at the Sable Gate, some still human, some not. The city lies behind me. I only have to make the city fight for me.",
				"sera": "They know their names again. They're marching home. Drop the portcullis before they reach the city."
			}
		"hold":
			return {
				"journal": "Word spread fast that someone new holds the Parish leases. The Wardens walked off the lower gates rather than serve a new master, and the debtors came up the wall to settle in person. A mob is battering at the Sable Gate. The city lies behind me. I only have to make the city fight for me.",
				"sera": "You kept the leases. Now they've come to settle up. The gate chain is on your right."
			}
		_:
			return {
				"journal": "The Wardens opened the lower gates and the tide came up the wall. A mob is battering at the Sable Gate — some still human, some not. The city lies behind me. I do not have to kill them all. I only have to make the city fight for me.",
				"sera": "That chain hasn't moved in seven years. Give it a pull before the gate gives way."
			}


static func _build_sable_gate(game, root: Node3D, m: Dictionary, st: Dictionary) -> void:
	# Non-overlapping gate ward floor: z in [-2, 52].
	L.slab(root, "breach_floor_gate", Rect2(-14.0, -2.0, 28.0, 54.0), 0.0, m.stone)
	# Recessed south return lift alcove: z in [52, 55], x in [-2.2, 2.2].
	L.slab(root, "breach_floor_return_alcove", Rect2(-2.2, 52.0, 4.4, 3.0), 0.0, m.stone)
	# Side walls of the lower ward: z in [-2, 52], y in [0, 8].
	L.box(root, "gate_wall_west", Vector3(-14.5, 4.0, 25.0), Vector3(1.0, 8.0, 54.0), m.dark)
	L.box(root, "gate_wall_east", Vector3(14.5, 4.0, 25.0), Vector3(1.0, 8.0, 54.0), m.dark)
	# Corner caps at south end so walls meet cleanly with zero overlap.
	L.box(root, "gate_corner_sw", Vector3(-14.5, 4.0, 52.5), Vector3(1.0, 8.0, 1.0), m.dark)
	L.box(root, "gate_corner_se", Vector3(14.5, 4.0, 52.5), Vector3(1.0, 8.0, 1.0), m.dark)
	# South wall split around the 4.4m return lift entrance.
	L.box(root, "gate_wall_south_w", Vector3(-8.1, 4.0, 52.5), Vector3(11.8, 8.0, 1.0), m.dark)
	L.box(root, "gate_wall_south_e", Vector3(8.1, 4.0, 52.5), Vector3(11.8, 8.0, 1.0), m.dark)
	L.box(root, "gate_wall_south_header", Vector3(0.0, 6.1, 52.5), Vector3(4.4, 3.8, 1.0), m.dark)
	# Return lift alcove enclosure (0 void edges, 0 sky leaks).
	L.box(root, "return_alcove_w", Vector3(-2.45, 2.1, 54.0), Vector3(0.5, 4.2, 2.0), m.dark)
	L.box(root, "return_alcove_e", Vector3(2.45, 2.1, 54.0), Vector3(0.5, 4.2, 2.0), m.dark)
	L.box(root, "return_alcove_back", Vector3(0.0, 2.1, 55.3), Vector3(5.4, 4.2, 0.6), m.dark)
	L.box(root, "return_alcove_roof", Vector3(0.0, 4.45, 54.3), Vector3(5.4, 0.5, 2.6), m.dark)
	# Brass lift framing and floor plate (non-overlapping, visual cues).
	L.box(root, "return_lift_plate", Vector3(0.0, 0.02, 53.5), Vector3(3.4, 0.04, 2.2), m.iron, false)
	L.box(root, "return_lift_trim_l", Vector3(-2.05, 1.98, 52.0), Vector3(0.24, 3.96, 0.24), m.brass, false)
	L.box(root, "return_lift_trim_r", Vector3(2.05, 1.98, 52.0), Vector3(0.24, 3.96, 0.24), m.brass, false)
	L.box(root, "return_lift_lintel", Vector3(0.0, 4.08, 52.0), Vector3(4.34, 0.22, 0.28), m.brass, false)
	game._light(Vector3(0.0, 3.3, 53.2), Color("ffd89a"), 2.2, 12.0)
	game._torch(Vector3(-3.2, 2.6, 51.6))
	game._torch(Vector3(3.2, 2.6, 51.6))

	# Gatehouse roof seated cleanly on top of y = 8.0 walls (zero overlap).
	L.box(root, "breach_gate_roof", Vector3(0.0, 8.35, 20.0), Vector3(28.0, 0.7, 12.0), m.dark, false)

	# Spike palisades south of the gatehouse chokepoint (z 34.0 down to 19.6).
	_add_spike_run(game, root, m, Vector3(-13.4, 0.0, 34.0), 10, Vector3.FORWARD, 1.6, "gate_spikes_west")
	_add_spike_run(game, root, m, Vector3(13.4, 0.0, 34.0), 10, Vector3.FORWARD, 1.6, "gate_spikes_east")

	# Fortified Sable Gate chokepoint at z = 18: solid side baffles tie the
	# archway into the east/west ward walls so nobody can simply flank around it.
	var arch := Node3D.new()
	arch.name = "sable_arch"
	arch.position = Vector3(0.0, 0.0, 18.0)
	root.add_child(arch)
	L.box(arch, "pier_l", Vector3(-4.0, 3.3, 0.0), Vector3(1.1, 6.6, 2.0), m.stone, true)
	L.box(arch, "pier_r", Vector3(4.0, 3.3, 0.0), Vector3(1.1, 6.6, 2.0), m.stone, true)
	L.box(arch, "lintel", Vector3(0.0, 7.1, 0.0), Vector3(9.1, 1.0, 2.2), m.stone, false)
	L.box(arch, "keystone", Vector3(0.0, 7.1, 0.0), Vector3(1.0, 1.24, 2.48), m.brass, false)
	L.box(root, "gate_baffle_w", Vector3(-9.275, 4.0, 18.0), Vector3(9.45, 8.0, 2.0), m.dark)
	L.box(root, "gate_baffle_e", Vector3(9.275, 4.0, 18.0), Vector3(9.45, 8.0, 2.0), m.dark)
	L.box(root, "gate_spandrel", Vector3(0.0, 7.8, 18.0), Vector3(9.1, 0.4, 2.0), m.dark)

	# Portcullis: hangs cleanly below the arch lintel (y = 5.0), crushes enemies
	# on descent, and shears open a solid-framed central breach when settled.
	# Saved in the middle of its fall, it hangs again and finishes the drop.
	var port_settled := bool(st.get("portcullis_settled", false))
	var port := _build_portcullis(root, m, port_settled)
	port.set_meta("breach_portcullis", true)
	port.set_meta("settled", port_settled)
	root.set_meta("breach_portcullis", port)

	var lever := L.lever(root, "gate_lever", GATE_LEVER, m.iron, m.brass, "GATE CHAIN — DROP THE PORTCULLIS [E]")
	root.set_meta("gate_lever", lever)
	var gate_beacon: OmniLight3D = game._light(GATE_LEVER + Vector3(0.0, 2.1, 0.0), Color("ffb96b"), 1.8, 8.5)
	root.set_meta("gate_lever_light", gate_beacon)

	# Sable Gate lighting, Grasp props, and sustain.
	L.focus_light(root, Vector3(0.0, 7.6, 23.0), Vector3(0.0, 0.0, 18.0), Color("ff9e58"), 2.5, 56.0)
	game._torch(Vector3(-13.6, 3.0, 40.0))
	game._torch(Vector3(13.6, 3.0, 40.0))
	game._torch(Vector3(-13.6, 3.0, 25.0))
	game._torch(Vector3(13.6, 3.0, 25.0))
	game._torch(Vector3(-5.2, 3.0, 15.2))
	game._torch(Vector3(5.2, 3.0, 15.2))
	game._pickup(Vector3(-8.0, 0.6, 36.0), "mana", "breach_mana_gate")
	L.add_pushable_block(game, Vector3(-6.0, 0.6, 32.0), "breach_plinth_w", Vector3(1.2, 1.0, 1.2), m.iron)
	L.add_alchemical_font(game, Vector3(-10.5, 0.0, 8.0))

	L.add_trigger_volume(
		# Ahead of the chain, or the note would come after the deed.
		game, Vector3(0.0, 2.0, 33.0), Vector3(28.0, 4.0, 4.0), "breach_gate_approach",
		"", "breach_gate_note", "THE SABLE GATE",
		"The mob is at the gate. Hold the mouth, then drop the portcullis on them.",
		"THE MOB IS AT THE GATE"
	)


static func _build_portcullis(root: Node3D, m: Dictionary, settled: bool) -> Node3D:
	var port := Node3D.new()
	port.name = "sable_portcullis"
	port.position = Vector3(PORTCULLIS.x, PORTCULLIS_LOWERED_Y if settled else PORTCULLIS_RAISED_Y, PORTCULLIS.z)
	root.add_child(port)

	# Solid iron header beam (when lowered at y = 1.5, bottom clears 2.63m).
	L.box(port, "portcullis_header", Vector3(0.0, 1.30, 0.0), Vector3(6.8, 0.34, 0.44), m.iron, true)
	# Solid iron side grate wings (leave a clear 3.1m central passage).
	for side: float in [-1.0, 1.0]:
		var wing_name := "portcullis_wing_w" if side < 0.0 else "portcullis_wing_e"
		L.box(port, wing_name, Vector3(side * 2.475, -0.18, 0.0), Vector3(1.85, 2.62, 0.24), m.iron, true)
		for offset: float in [-0.62, 0.0, 0.62]:
			L.box(port, "%s_rib" % wing_name, Vector3(side * 2.475 + offset, -0.18, 0.0), Vector3(0.14, 2.46, 0.34), m.dark, false)
		L.cone(port, "%s_tooth" % wing_name, Vector3(side * 2.475, -1.52, 0.0), 0.14, 0.0, 0.32, m.iron, 5)

	# Center bars: visible while raised/falling, then shear open on landing so
	# the central breach is visually unmistakable and never ghosted through.
	var center_intact := Node3D.new()
	center_intact.name = "portcullis_center_intact"
	center_intact.visible = not settled
	port.add_child(center_intact)
	for bx: float in [-1.1, -0.55, 0.0, 0.55, 1.1]:
		L.box(center_intact, "center_bar", Vector3(bx, -0.18, 0.0), Vector3(0.16, 2.62, 0.24), m.iron, false)
	L.box(center_intact, "center_tie_mid", Vector3(0.0, -0.18, 0.0), Vector3(3.0, 0.18, 0.32), m.dark, false)
	L.box(center_intact, "center_tie_low", Vector3(0.0, -1.15, 0.0), Vector3(3.0, 0.20, 0.32), m.dark, false)

	var center_breached := Node3D.new()
	center_breached.name = "portcullis_center_breached"
	center_breached.visible = settled
	port.add_child(center_breached)
	for side: float in [-1.0, 1.0]:
		var stub := L.box(center_breached, "bent_bar_top", Vector3(side * 1.15, 0.94, 0.0), Vector3(0.14, 0.42, 0.22), m.iron, false)
		stub.rotation.z = side * 0.45
		var rubble := L.box(center_breached, "sheared_bar", Vector3(side * 1.95, -1.38, 0.58), Vector3(0.85, 0.14, 0.18), m.iron, false)
		rubble.rotation.y = side * 0.35

	port.set_meta("center_intact", center_intact)
	port.set_meta("center_breached", center_breached)
	return port


static func _build_foundry(game, root: Node3D, m: Dictionary, st: Dictionary) -> void:
	# Non-overlapping foundry floor: z in [-26, -2].
	L.slab(root, "breach_floor_foundry", Rect2(-14.0, -26.0, 28.0, 24.0), 0.0, m.stone)
	L.box(root, "foundry_wall_west", Vector3(-14.5, 4.0, -14.0), Vector3(1.0, 8.0, 24.0), m.dark)
	L.box(root, "foundry_wall_east", Vector3(14.5, 4.0, -14.0), Vector3(1.0, 8.0, 24.0), m.dark)
	# North corners enclose the foundry's east/west drop into the Hollow; the
	# middle (x -6..6) aligns cleanly with the rampart walkway.
	L.box(root, "foundry_nwall_w", Vector3(-10.5, 4.0, -26.5), Vector3(9.0, 8.0, 1.0), m.dark)
	L.box(root, "foundry_nwall_e", Vector3(10.5, 4.0, -26.5), Vector3(9.0, 8.0, 1.0), m.dark)

	var lever := L.lever(root, "foundry_lever", FOUNDRY_LEVER, m.iron, m.brass, "FOUNDRY WINCH — PURGE THE VENTS [E]")
	root.set_meta("foundry_lever", lever)
	var foundry_beacon: OmniLight3D = game._light(FOUNDRY_LEVER + Vector3(0.0, 2.2, 0.0), Color("ffb468"), 1.8, 9.0)
	root.set_meta("foundry_lever_light", foundry_beacon)

	# Forge vents: fire lanes the player can kick enemies into or purge via winch.
	var purge_beams: Array[Node3D] = []
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("ff6a1e")
	glow.emission_enabled = true
	glow.emission = Color("ff5a14")
	glow.emission_energy_multiplier = 1.8
	var wall := QuadMesh.new()
	wall.size = Vector2(21.0, 2.4)
	var fires: Array[ShaderMaterial] = []
	for i in 3:
		var fire := ShaderMaterial.new()
		fire.shader = preload("res://shaders/fx_fire_wall.gdshader")
		fire.set_shader_parameter("seed", float(i))
		fires.append(fire)
	root.set_meta("foundry_fires", fires)
	for vz: float in FOUNDRY_VENT_ZS:
		_add_forge_vent(game, root, m, Vector3(-11.0, 0.0, vz))
		_add_forge_vent(game, root, m, Vector3(11.0, 0.0, vz))
		# Inlaid brass lane markers telegraphing the winch purge paths.
		L.box(root, "vent_lane_%d" % int(absf(vz)), Vector3(0.0, 0.015, vz), Vector3(20.4, 0.03, 0.36), m.brass, false)
		var beam := Node3D.new()
		beam.name = "vent_purge_beam_%d" % int(absf(vz))
		beam.position = Vector3(0.0, 0.0, vz)
		beam.visible = false
		root.add_child(beam)
		L.box(beam, "lane_glow", Vector3(0.0, 0.035, 0.0), Vector3(20.4, 0.03, 0.3), glow, false)
		var flames := Node3D.new()
		flames.name = "lane_flames"
		beam.add_child(flames)
		for i in 3:
			var sheet := MeshInstance3D.new()
			sheet.mesh = wall
			sheet.material_override = fires[i]
			sheet.position = Vector3(0.0, 1.18, [-.4, 0.0, .4][i])
			sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flames.add_child(sheet)
		purge_beams.append(beam)
	root.set_meta("foundry_purge_beams", purge_beams)
	root.set_meta("foundry_purge_timer", 0.0)
	var purge_light: OmniLight3D = game._light(Vector3(0.0, 3.0, -14.0), Color("ff6a28"), 0.0, 22.0)
	root.set_meta("foundry_purge_light", purge_light)

	# Central forge lighting, chains, Grasp prop, and sustain pickup.
	L.focus_light(root, Vector3(0.0, 8.0, -14.0), Vector3(0.0, 0.0, -14.0), Color("ff7a3c"), 2.5, 62.0)
	game._light(Vector3(-10.5, 1.6, -14.0), Color("ff6a28"), 1.85, 11.5)
	game._light(Vector3(10.5, 1.6, -14.0), Color("ff6a28"), 1.85, 11.5)
	game._torch(Vector3(-6.8, 3.0, -25.4))
	game._torch(Vector3(6.8, 3.0, -25.4))
	L.hanging_chain(root, Vector3(0.0, 7.0, -12.0), Vector3(0.0, 2.6, -12.0), 0.08, m.iron)
	L.add_pushable_block(game, Vector3(6.5, 0.6, -6.0), "breach_plinth_f", Vector3(1.2, 1.0, 1.2), m.iron)
	game._pickup(Vector3(7.5, 0.6, -22.0), "mana", "breach_mana_foundry")


static func _build_rampart(game, root: Node3D, m: Dictionary, st: Dictionary) -> void:
	# Non-overlapping wall-top rampart: z in [-52, -26], x in [-6, 6].
	L.slab(root, "breach_floor_rampart", Rect2(-6.0, -52.0, 12.0, 26.0), 0.0, m.stone)

	# Battlement rails with two visibly broken 3m low-curb stretches (height 0.15m):
	# tall enough to stop a grounded walking/sprinting player, low enough that a
	# Repulse-launched enemy clears the curb into the Hollow. Outer face stays
	# inside ±6.42 / -52.42 so the 0.5m geometry-audit grid never steps onto rail tops.
	# East rail: south intact [-30.5..-27], broken [-33.5..-30.5], north intact [-52..-33.5].
	L.box(root, "rampart_rail_e_south", Vector3(6.22, 0.35, -28.75), Vector3(0.40, 0.70, 3.5), m.stone)
	L.box(root, "rampart_rail_e_breach", Vector3(6.22, 0.075, -32.0), Vector3(0.40, 0.15, 3.0), m.dark)
	L.box(root, "rampart_rail_e_north", Vector3(6.22, 0.35, -42.75), Vector3(0.40, 0.70, 18.5), m.stone)
	# West rail: south intact [-39.5..-27], broken [-42.5..-39.5], north intact [-52..-42.5].
	L.box(root, "rampart_rail_w_south", Vector3(-6.22, 0.35, -33.25), Vector3(0.40, 0.70, 12.5), m.stone)
	L.box(root, "rampart_rail_w_breach", Vector3(-6.22, 0.075, -41.0), Vector3(0.40, 0.15, 3.0), m.dark)
	L.box(root, "rampart_rail_w_north", Vector3(-6.22, 0.35, -47.25), Vector3(0.40, 0.70, 9.5), m.stone)
	# North rail: [-52.42..-52.02], full width including side rail corners.
	L.box(root, "rampart_rail_n", Vector3(0.0, 0.35, -52.22), Vector3(12.84, 0.70, 0.40), m.stone)
	# Broken parapet masonry markers (visual rubble outside edge + warning lanterns).
	for breach: Dictionary in [
		{"x": 6.22, "z": -32.0, "out": 1.0},
		{"x": -6.22, "z": -41.0, "out": -1.0},
	]:
		var bx: float = breach.x
		var bz: float = breach.z
		var out_sign: float = breach.out
		L.box(root, "rail_stub_s", Vector3(bx, 0.90, bz + 1.65), Vector3(0.46, 0.40, 0.30), m.brass, false)
		L.box(root, "rail_stub_n", Vector3(bx, 0.90, bz - 1.65), Vector3(0.46, 0.40, 0.30), m.brass, false)
		L.box(root, "rail_rubble", Vector3(bx + out_sign * 0.42, -0.18, bz), Vector3(0.32, 0.24, 0.85), m.dark, false)
		game._light(Vector3(bx - out_sign * 0.55, 1.35, bz), Color("a084ff"), 1.4, 7.5)

	# Overhead capstone iron gantry mounted cleanly on top of intact side rails.
	L.box(root, "capstone_gantry_w", Vector3(-6.22, 9.85, -36.0), Vector3(0.40, 18.3, 0.6), m.iron, false)
	L.box(root, "capstone_gantry_e", Vector3(6.22, 9.85, -36.0), Vector3(0.40, 18.3, 0.6), m.iron, false)
	L.box(root, "capstone_gantry_beam", Vector3(0.0, 19.3, -36.0), Vector3(12.84, 0.6, 0.6), m.iron, false)

	# Floor impact zone telegraph at (0, 0, -36) matching CAPSTONE_KILL_RADIUS.
	var zone_ring := _build_capstone_target_zone(root, m)
	root.set_meta("capstone_zone_ring", zone_ring)
	# Flanking circuit floor runners signalling the retry loop behind the boss.
	L.box(root, "flank_lane_w", Vector3(-4.2, 0.012, -38.93), Vector3(0.28, 0.024, 14.86), m.brass, false)
	L.box(root, "flank_lane_e", Vector3(4.2, 0.012, -38.93), Vector3(0.28, 0.024, 14.86), m.brass, false)
	L.box(root, "flank_lane_n", Vector3(0.0, 0.012, -46.5), Vector3(8.68, 0.024, 0.28), m.brass, false)

	# Capstone block: starts landed ONLY when the boss was felled by the capstone.
	var cap_landed: bool = bool(st.get("lord_dead", false)) and bool(st.get("capstone_settled", false))
	var cap_pos := Vector3(CAPSTONE.x, CAPSTONE_LAND_Y if cap_landed else CAPSTONE.y, CAPSTONE.z)
	var cap := L.box(root, "breach_capstone", cap_pos, Vector3(5.0, 3.0, 5.0), m.basalt if m.has("basalt") else m.dark, false)
	L.box(cap, "capstone_band", Vector3(0.0, 0.0, 0.0), Vector3(5.18, 0.36, 5.18), m.brass, false)
	cap.set_meta("settled", cap_landed)
	root.set_meta("breach_capstone", cap)

	# Dynamic hoist chain between capstone top and gantry beam.
	var hoist_chain := L.cylinder(root, "capstone_hoist_chain", Vector3(0.0, 18.25, -36.0), 0.14, 1.0, m.iron, false, 8)
	root.set_meta("capstone_hoist_chain", hoist_chain)
	# Visual control chain linking the gantry east pulley down to the lever.
	L.hanging_chain(root, Vector3(5.8, 18.8, -36.0), CAPSTONE_LEVER + Vector3(0.0, 1.2, 0.0), 0.06, m.iron)

	# Capstone lever grounded inside the east parapet on solid rampart stone.
	var lever := L.lever(root, "capstone_lever", CAPSTONE_LEVER, m.iron, m.brass, "CAPSTONE CHAIN — DROP [E]")
	root.set_meta("capstone_lever", lever)
	var cap_light: OmniLight3D = game._light(CAPSTONE_LEVER + Vector3(0.0, 2.2, 0.0), Color("ffc65c"), 2.2, 9.5)
	root.set_meta("capstone_lever_light", cap_light)

	# Overhead spotlight on impact zone + perimeter torches lighting the retry loop.
	var zone_spot: SpotLight3D = L.focus_light(root, Vector3(0.0, 14.0, -36.0), Vector3(0.0, 0.0, -36.0), Color("ffb96b"), 3.2, 46.0)
	root.set_meta("capstone_zone_spot", zone_spot)
	game._torch(Vector3(-5.6, 2.2, -30.0))
	game._torch(Vector3(-5.6, 2.2, -46.0))
	game._torch(Vector3(-3.2, 2.2, -51.4))
	game._torch(Vector3(3.2, 2.2, -51.4))
	game._torch(Vector3(5.6, 2.2, -46.0))

	L.add_trigger_volume(
		game, Vector3(0.0, 2.0, -24.5), Vector3(12.0, 4.0, 3.0), "breach_rampart_approach",
		"", "", "", "",
		"THE GATE-LORD   •   LURE HIM INTO THE MARKED DROP ZONE"
	)

	_sync_capstone_visuals(root, st)


static func _build_capstone_target_zone(root: Node3D, m: Dictionary) -> Node3D:
	var zone := Node3D.new()
	zone.name = "capstone_target_zone"
	zone.position = Vector3(CAPSTONE.x, 0.0, CAPSTONE.z)
	root.add_child(zone)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color("d89b3c")
	ring_mat.emission_enabled = true
	ring_mat.emission = Color("ff9e38")
	ring_mat.emission_energy_multiplier = 1.6
	zone.set_meta("ring_mat", ring_mat)
	# Octagonal hazard ring at radius = CAPSTONE_KILL_RADIUS (3.2m): single torus
	# inlay framed by riveted dark-iron floor curb plates.
	var glow_torus := TorusMesh.new()
	glow_torus.inner_radius = CAPSTONE_KILL_RADIUS - 0.11
	glow_torus.outer_radius = CAPSTONE_KILL_RADIUS + 0.11
	glow_torus.rings = 8
	glow_torus.ring_segments = 4
	var glow_ring := MeshInstance3D.new()
	glow_ring.name = "target_glow_ring"
	glow_ring.mesh = glow_torus
	glow_ring.position = Vector3(0.0, 0.026, 0.0)
	glow_ring.rotation.y = PI / 8.0
	glow_ring.scale = Vector3(1.0, 0.22, 1.0)
	glow_ring.material_override = ring_mat
	glow_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.add_child(glow_ring)
	var sides := 8
	var curb_frames: Array[Transform3D] = []
	var rivet_frames: Array[Transform3D] = []
	for i in sides:
		var ang := TAU * float(i) / float(sides)
		var rot := Basis(Vector3.UP, -ang)
		for rad: float in [CAPSTONE_KILL_RADIUS - 0.20, CAPSTONE_KILL_RADIUS + 0.20]:
			var seg_len := 2.0 * rad * tan(PI / float(sides)) * 0.96
			var pos := Vector3(cos(ang) * rad, 0.020, sin(ang) * rad)
			curb_frames.append(Transform3D(rot * Basis.from_scale(Vector3(0.11, 0.040, seg_len)), pos))
		var corner_ang := ang + PI / float(sides)
		var cpos := Vector3(cos(corner_ang) * (CAPSTONE_KILL_RADIUS + 0.22), 0.032, sin(corner_ang) * (CAPSTONE_KILL_RADIUS + 0.22))
		rivet_frames.append(Transform3D(Basis.from_scale(Vector3(0.18, 0.064, 0.18)), cpos))
	var block := BoxMesh.new()
	L.instances(zone, "target_curbs", block, m.iron, curb_frames).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(zone, "target_rivets", block, m.brass, rivet_frames).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Center X crosshair bars slightly lower than the outer ring (no overlap).
	L.box(zone, "target_cross_x", Vector3(0.0, 0.018, 0.0), Vector3(3.6, 0.036, 0.18), m.brass, false)
	L.box(zone, "target_cross_z", Vector3(0.0, 0.022, 0.0), Vector3(0.18, 0.036, 3.6), m.brass, false)
	return zone


static func _add_spike_run(game, root: Node3D, m: Dictionary, origin: Vector3, count: int, dir: Vector3, pitch: float, name: String) -> void:
	# A run of inward-facing iron spikes bolted onto a wall-mounted timber and
	# iron palisade rack grounded to the courtyard floor.
	var inward_z_rot := -PI * 0.5 if origin.x < 0 else PI * 0.5
	var side := -1.0 if origin.x < 0 else 1.0
	for i in count:
		var pos := origin + dir * (i * pitch)
		var spike := L.cone(root, "%s_%d" % [name, i], pos + Vector3(0.0, 0.85, 0.0), 0.22, 0.0, 1.1, m.iron, 5)
		spike.rotation.z = inward_z_rot
		spike.set_meta("breach_spike", true)
	var z_start := origin.z
	var z_end := origin.z + dir.z * float(maxi(0, count - 1)) * pitch
	var z_mid := (z_start + z_end) * 0.5
	var z_len := absf(z_end - z_start) + 1.0
	# Backing rail embeds 4 cm into the wall face (±14.0) and encloses spike bases (±13.95).
	L.box(root, "%s_rail" % name, Vector3(side * 13.90, 0.85, z_mid), Vector3(0.28, 0.44, z_len), m.timber if m.has("timber") else m.dark, false)
	L.box(root, "%s_strap" % name, Vector3(side * 13.75, 0.85, z_mid), Vector3(0.06, 0.14, z_len + 0.04), m.iron, false)
	# Grounded iron stanchions anchoring the palisade rack to y = 0.0 (zero coplanar faces).
	for i in range(0, count, 2):
		var pz := origin.z + dir.z * (float(i) * pitch)
		L.box(root, "%s_post_%d" % [name, i], Vector3(side * 13.84, 0.52, pz), Vector3(0.22, 1.04, 0.24), m.iron, false)
	var zones: Array = root.get_meta("breach_spike_zones", [])
	zones.append({"x": origin.x, "z0": minf(z_start, z_end) - 0.4, "z1": maxf(z_start, z_end) + 0.4})
	root.set_meta("breach_spike_zones", zones)


static func _add_forge_vent(game, root: Node3D, m: Dictionary, pos: Vector3) -> void:
	# Raised rim sitting cleanly on top of y = 0.0 (zero coplanar z-fighting).
	L.box(root, "vent_%d_%d" % [int(pos.x), int(pos.z)], pos + Vector3(0.0, 0.04, 0.0), Vector3(1.2, 0.08, 1.2), m.dark, false)
	L.cylinder(root, "vent_pipe_%d_%d" % [int(pos.x), int(pos.z)], pos + Vector3(0.0, 0.23, 0.0), 0.4, 0.30, m.iron, false, 8)
	L.add_steam_jet(root, pos + Vector3(0.0, 0.55, 0.0), Vector3.UP, Color(1.0, 0.55, 0.3, 0.5))
	var vents: Array = root.get_meta("breach_vent_zones", [])
	vents.append(pos)
	root.set_meta("breach_vent_zones", vents)


static func _spawn_crowd(game, st: Dictionary) -> void:
	# crowd_3 and crowd_4 press right into the Sable Gate mouth (inside the
	# 3.5m portcullis crush zone), while crowd_5 and crowd_6 occupy the -10m
	# last Foundry lane the walking fire reaches: by then they have moved.
	var spots := [
		Vector3(-8.0, 0.0, 22.0), Vector3(8.0, 0.0, 22.0),
		Vector3(-1.8, 0.0, 18.5), Vector3(1.8, 0.0, 18.5),
		Vector3(-6.0, 0.0, -10.0), Vector3(6.0, 0.0, -10.0),
	]
	for i in CROWD_IDS.size():
		if CROWD_IDS[i] == Hand.ID:
			Hand.build(game, st, spots[i])
		elif not st.dead.has(CROWD_IDS[i]):
			game._enemy(spots[i], false, CROWD_IDS[i], false, "shrieker")


static func _spawn_breakers(game, st: Dictionary) -> void:
	var spots := [Vector3(-9.0, 0.0, 2.0), Vector3(9.0, 0.0, 2.0), Vector3(0.0, 0.0, -24.0)]
	for i in BREAKER_IDS.size():
		if not st.dead.has(BREAKER_IDS[i]):
			game._enemy(spots[i], true, BREAKER_IDS[i], false, "executioner")


static func _spawn_gatelord(game, st: Dictionary) -> void:
	if st.lord_dead or st.dead.has("breach_lord"):
		return
	# Executioner-kind boss: a tanky wall-breaker with a shield. Deliberately NOT
	# "warden"/"colossus" so its death uses the generic handler. The env_only meta
	# is enforced in main.gd:_damage_enemy, so only environmental kills (env_hit)
	# can harm it.
	game._enemy(LORD_SPAWN, true, "breach_lord", true, "executioner")
	var b: CharacterBody3D = game.boss
	if is_instance_valid(b):
		b.set_meta("display_name", "THE GATE-LORD")
		b.set_meta("env_only", true)


static func step(game, st: Dictionary, delta: float) -> void:
	# Safety net: if the boss died by any path, finish the chapter.
	if st.dead.has("breach_lord") and not st.lord_dead:
		_complete(game, st, "THE BREACH IS HELD!", str(st.get("lord_kill_kind", "capstone")))
	_detect_spike_kills(game, st)
	_detect_drop_kills(game, st)
	_detect_vent_kills(game, st)
	_detect_player_hazards(game)
	Hand.step(game, st, delta, GATE_CRUSH_ZONE)
	_update_portcullis(game, st, delta)
	_update_foundry_purge(game, st, delta)
	_update_capstone(game, st, delta)
	_sync_lever_feedback(game.level_root, st)
	Wicket.step(game, st, delta)


static func _complete(game, st: Dictionary, banner: String, kill_kind: String = "capstone") -> void:
	if bool(st.get("lord_dead", false)) and bool(st.get("rampart_done", false)) and game.story_flags.has("breach_held"):
		return
	st.lord_dead = true
	st.rampart_done = true
	st["lord_kill_kind"] = kill_kind
	st["capstone_settled"] = (kill_kind == "capstone")
	game.boss = null
	game.narrative.show_style_banner(banner, Color("ffd35a"))
	# Record breach_held BEFORE writing the completion checkpoint so reloading
	# preserves both the dead boss and the journal ending.
	game._story_event(
		"breach_held",
		"THE BREACH IS HELD",
		"Some of them land on their feet and keep walking toward the city. The Hollow isn't consuming them. It's receiving them. The Gate never held it back — it kept it out. And now the city has invited it in. Far down on the seaward side, under the water, a bell has started to ring.",
		"CHAPTER X COMPLETE   •   THE BREACH"
	)
	game.narrative.say("SERAPHINA", "Sable Gate, held. Foundry, held. Rampart, held. ...Caelen, there's a bell ringing. It isn't one of mine.", 6.0, Color("ffcb93"))
	_sync_lever_feedback(game.level_root, st)
	_sync_capstone_visuals(game.level_root, st)
	game.level_root.get_meta("bell_plate").text = "DIVING BELL"
	game._on_checkpoint_reached("breach_rampart_done", "The Breach is held")
	game._objective()


static func _refund(game, _st: Dictionary, kind: String, color: Color) -> void:
	game.mana = mini(game.max_mana, game.mana + KICK_REFUND)
	game._refresh_hud_numbers()
	game.narrative.show_style_banner(kind, color)


static func _detect_spike_kills(game, st: Dictionary) -> void:
	var zones: Array = game.level_root.get_meta("breach_spike_zones", [])
	if zones.is_empty():
		return
	for e in game.enemies.duplicate():
		if not is_instance_valid(e) or e.get_meta("boss", false):
			continue
		var p: Vector3 = e.global_position
		for z: Dictionary in zones:
			if absf(p.x - float(z.x)) < 0.55 and p.z >= float(z.z0) and p.z <= float(z.z1) and p.y < 1.8:
				game._damage_enemy(e, KILL_DAMAGE)
				if not game.enemies.has(e):
					st.spike_kills += 1
					_refund(game, st, "IMPALED!", Color("ff5a4a"))
				break


static func _detect_drop_kills(game, st: Dictionary) -> void:
	for e in game.enemies.duplicate():
		if not is_instance_valid(e):
			continue
		if e.global_position.y < DROP_KILL_Y:
			if e.get_meta("boss", false):
				# The Gate-Lord can also be answered by the Hollow.
				e.set_meta("env_hit", true)
				game._damage_enemy(e, KILL_DAMAGE)
				if not game.enemies.has(e):
					st.drop_kills += 1
					st.capstone_dropped = false
					st["capstone_settled"] = false
					_complete(game, st, "OVER THE WALL!", "drop")
			else:
				game._damage_enemy(e, KILL_DAMAGE)
				if not game.enemies.has(e):
					st.drop_kills += 1
					_refund(game, st, "OVER THE WALL!", Color("8a6bff"))


static func _detect_vent_kills(game, st: Dictionary) -> void:
	var vents: Array = game.level_root.get_meta("breach_vent_zones", [])
	if vents.is_empty():
		return
	for e in game.enemies.duplicate():
		if not is_instance_valid(e) or e.get_meta("boss", false):
			continue
		var p: Vector3 = e.global_position
		for v: Vector3 in vents:
			if Vector2(p.x - v.x, p.z - v.z).length() < 1.1 and p.y < 1.5:
				game._damage_enemy(e, KILL_DAMAGE)
				if not game.enemies.has(e):
					st.ash_kills += 1
					_refund(game, st, "ASHED!", Color("ff8c42"))
				break


static func _detect_player_hazards(game) -> void:
	if not is_instance_valid(game.player) or game.hp <= 0 or game.hurt_cooldown > 0.0:
		return
	var p: Vector3 = game.player.global_position
	var zones: Array = game.level_root.get_meta("breach_spike_zones", [])
	for z: Dictionary in zones:
		var sx: float = float(z.x)
		if absf(p.x - sx) < 0.45 and p.z >= float(z.z0) and p.z <= float(z.z1) and p.y < 1.2:
			game._hurt(10, Vector3(sx, p.y, p.z), Color(0.85, 0.16, 0.12), null, 1)
			game._message("WATCH THE SPIKES!", 1.2)
			return
	var vents: Array = game.level_root.get_meta("breach_vent_zones", [])
	for v: Vector3 in vents:
		if Vector2(p.x - v.x, p.z - v.z).length() < 0.75 and p.y < 1.0:
			game._hurt(10, v, Color(0.95, 0.35, 0.10), null, 1)
			game._message("SCORCHED BY FORGE VENT!", 1.2)
			return


## Which lane the fire is in, and whether it already burns: {} once it is out.
static func foundry_fire(root: Node3D) -> Dictionary:
	var timer := float(root.get_meta("foundry_purge_timer", 0.0))
	if timer <= 0.0:
		return {}
	var gone := FOUNDRY_PURGE_DURATION - timer
	var turn := FOUNDRY_GLOW + FOUNDRY_BURN
	var i := mini(int(gone / turn), FOUNDRY_WALK.size() - 1)
	return {"i": i, "z": FOUNDRY_WALK[i], "burning": gone - i * turn >= FOUNDRY_GLOW}


static func _burn_lane(game, st: Dictionary, z: float) -> void:
	for e in game.enemies.duplicate():
		if not is_instance_valid(e) or e.get_meta("boss", false):
			continue
		var p: Vector3 = e.global_position
		if absf(p.x) > 11.0 or p.y > 2.2 or absf(p.z - z) > FOUNDRY_LANE:
			continue
		game._damage_enemy(e, KILL_DAMAGE)
		if not game.enemies.has(e):
			st.ash_kills += 1
			_refund(game, st, "ASHED!", Color("ff8c42"))
	if not is_instance_valid(game.player) or game.hp <= 0 or game.hurt_cooldown > 0.0:
		return
	var me: Vector3 = game.player.global_position
	if absf(me.x) < 11.0 and me.y < 1.2 and absf(me.z - z) < FOUNDRY_SCORCH:
		game._hurt(10, Vector3(me.x, me.y, z), Color(0.95, 0.35, 0.10), null, 1)
		game._message("THE FIRE WALKS  •  STAND BETWEEN THE LANES", 1.8)


static func _update_foundry_purge(game, st: Dictionary, delta: float) -> void:
	var root: Node3D = game.level_root
	var before := foundry_fire(root)
	var timer := maxf(0.0, float(root.get_meta("foundry_purge_timer", 0.0)) - delta)
	root.set_meta("foundry_purge_timer", timer)
	var fire := foundry_fire(root)
	var beams: Array = root.get_meta("foundry_purge_beams", [])
	for k in beams.size():
		if is_instance_valid(beams[k]):
			beams[k].visible = not fire.is_empty() and FOUNDRY_VENT_ZS[k] == fire.z
			beams[k].get_node("lane_flames").visible = beams[k].visible and fire.burning
	var light: OmniLight3D = root.get_meta("foundry_purge_light", null)
	if is_instance_valid(light):
		light.light_energy = 0.0 if fire.is_empty() else (8.0 if fire.burning else 2.0)
		if not fire.is_empty():
			light.position.z = fire.z
	if fire.is_empty():
		return
	var middle := Vector3(0.0, 0.4, fire.z)
	if before.is_empty() or before.i != fire.i or delta <= 0.0:
		game._sound_at("valve_breath", middle, 1.2)
	elif fire.burning and not before.burning:
		game._sound_at("steam_ram", middle, .8)
	for sheet: ShaderMaterial in root.get_meta("foundry_fires", []):
		sheet.set_shader_parameter("u_time", FOUNDRY_PURGE_DURATION - timer)
		sheet.set_shader_parameter("motion_scale", .3 if game.settings.get("reduced_motion", false) else 1.0)
	if fire.burning:
		_burn_lane(game, st, fire.z)


static func _update_portcullis(game, st: Dictionary, delta: float) -> void:
	var port: Node3D = game.level_root.get_meta("breach_portcullis", null)
	if not is_instance_valid(port):
		return
	if port.get_meta("settled", false):
		return
	if st.gate_flooded:
		port.position.y = move_toward(port.position.y, PORTCULLIS_LOWERED_Y, delta * 6.0)
		# Crush only while the portcullis is actually falling.
		if port.position.y > PORTCULLIS_LOWERED_Y + 0.05:
			for e in game.enemies.duplicate():
				if is_instance_valid(e) and not e.get_meta("boss", false) and e.global_position.distance_to(GATE_CRUSH_ZONE) < 3.5 and e.global_position.y < 1.8:
					game._damage_enemy(e, KILL_DAMAGE)
					if not game.enemies.has(e):
						st.crush_kills += 1
						_refund(game, st, "CRUSHED!", Color("ffb35a"))
		else:
			port.position.y = PORTCULLIS_LOWERED_Y
			port.set_meta("settled", true)
			st["portcullis_settled"] = true
			var center_intact: Node3D = port.get_meta("center_intact", null)
			var center_breached: Node3D = port.get_meta("center_breached", null)
			if is_instance_valid(center_intact):
				center_intact.visible = false
			if is_instance_valid(center_breached):
				center_breached.visible = true
			game._sound("iron_release", 0.75)
			game.camera_shake = maxf(game.camera_shake, 0.22)


# The painted lane stays fixed when the player steps aside. The charge must
# run over the brass cross, not just graze the edge of the drop zone.
static func _charge_at_mark(game, st: Dictionary) -> bool:
	var lord: CharacterBody3D = game.boss
	if not is_instance_valid(lord) or not st.gate_flooded or not st.foundry_done or not _capstone_ready(game.level_root, st):
		return false
	var winding: bool = lord.get_meta("pending", "") == "shield_charge"
	var rushing: bool = lord.get_meta("rush_kind", "") == "shield_charge" and float(lord.get_meta("rush_timer", 0.0)) > 0.0
	if not winding and not rushing:
		return false
	var dir: Vector3 = lord.get_meta("rush_direction", Vector3.ZERO)
	var mark := Vector3(CAPSTONE.x, 0, CAPSTONE.z)
	var closest := Geometry3D.get_closest_point_to_segment(mark, lord.position, lord.position + dir * 8.2)
	if closest.distance_to(mark) > 1.8:
		return false
	if rushing and _lord_in_ring(game) and absf(dir.cross(game.player.position - lord.position).y) > 1.65:
		CombatSystems._stagger(lord, 1.0)
		lord.velocity = Vector3.ZERO
		st.capstone_dropped = true
		game._sound_at("iron_release", mark)
	return true


static func _update_capstone(game, st: Dictionary, delta: float) -> void:
	var cap: Node3D = game.level_root.get_meta("breach_capstone", null)
	if not is_instance_valid(cap):
		return
	if st.lord_dead:
		if bool(st.get("capstone_settled", false)):
			cap.position.y = CAPSTONE_LAND_Y
			cap.set_meta("settled", true)
		else:
			cap.position.y = move_toward(cap.position.y, CAPSTONE.y, delta * 12.0)
		_sync_capstone_visuals(game.level_root, st)
		return

	var lined_up := _charge_at_mark(game, st)
	if lined_up and not cap.get_meta("lined_up", false):
		cap.set_meta("dim_ring", game.settings.get("reduced_effects", false))
		game._sound_at("chain_strain", Vector3(CAPSTONE.x, 0, CAPSTONE.z), 0.7)
	cap.set_meta("lined_up", lined_up)
	if st.capstone_dropped:
		cap.position.y = move_toward(cap.position.y, CAPSTONE_LAND_Y, delta * 24.0)
		if cap.position.y <= CAPSTONE_LAND_Y:
			cap.position.y = CAPSTONE_LAND_Y
			# Landing frame: check once, then either kill or re-hoist for a retry.
			if _lord_in_ring(game):
				var b: CharacterBody3D = game.boss
				b.set_meta("env_hit", true)
				game._damage_enemy(b, KILL_DAMAGE)
				st.crush_kills += 1
				cap.set_meta("settled", true)
				_complete(game, st, "THE CAPSTONE FALLS!", "capstone")
			else:
				st.capstone_dropped = false
				cap.set_meta("rehoist_notified", false)
				game._sound("iron_release", 0.65)
				game.camera_shake = maxf(game.camera_shake, 0.26)
				game._message("THE CAPSTONE MISSED   •   FROST [RMB] CAN HOLD HIM IN THE RING", 3.6)
	else:
		var was_hoisting: bool = cap.position.y < CAPSTONE_READY_Y
		cap.position.y = move_toward(cap.position.y, CAPSTONE.y, delta * 12.0 * Wicket.hoist_multiplier(st))
		if was_hoisting and cap.position.y >= CAPSTONE_READY_Y and not cap.get_meta("rehoist_notified", true):
			cap.set_meta("rehoist_notified", true)
			game._sound("lever", 1.25)
			game._message("CAPSTONE RAISED   •   CHAIN READY", 1.8)
	_sync_capstone_visuals(game.level_root, st)


static func _capstone_ready(root: Node3D, st: Dictionary) -> bool:
	if bool(st.get("lord_dead", false)) or bool(st.get("capstone_dropped", false)):
		return false
	var cap: Node3D = root.get_meta("breach_capstone", null)
	if not is_instance_valid(cap):
		return false
	return cap.position.y >= CAPSTONE_READY_Y


static func _sync_capstone_visuals(root: Node3D, st: Dictionary) -> void:
	var cap: Node3D = root.get_meta("breach_capstone", null)
	if not is_instance_valid(cap):
		return
	var chain: Node3D = root.get_meta("capstone_hoist_chain", null)
	if is_instance_valid(chain):
		var cap_top := cap.position.y + 1.5
		var gantry_bot := 19.0
		var span := maxf(0.2, gantry_bot - cap_top)
		chain.position = Vector3(CAPSTONE.x, cap_top + span * 0.5, CAPSTONE.z)
		chain.scale = Vector3(1.0, span, 1.0)
	var ready := _capstone_ready(root, st)
	var falling := bool(st.get("capstone_dropped", false)) and not bool(st.get("lord_dead", false))
	var cap_light: OmniLight3D = root.get_meta("capstone_lever_light", null)
	if is_instance_valid(cap_light):
		if bool(st.get("lord_dead", false)):
			cap_light.light_color = Color("6e7a8a")
			cap_light.light_energy = 0.6
		elif falling:
			cap_light.light_color = Color("ff4422")
			cap_light.light_energy = 3.4
		elif ready and bool(st.get("foundry_done", false)) and bool(st.get("gate_flooded", false)):
			cap_light.light_color = Color("ffc65c")
			cap_light.light_energy = 2.4
		else:
			cap_light.light_color = Color("5a84b8")
			cap_light.light_energy = 1.2
	var zone_ring: Node3D = root.get_meta("capstone_zone_ring", null)
	if is_instance_valid(zone_ring):
		var ring_mat: StandardMaterial3D = zone_ring.get_meta("ring_mat", null)
		if ring_mat != null:
			if bool(st.get("lord_dead", false)):
				ring_mat.emission = Color("505868")
				ring_mat.emission_energy_multiplier = 0.4
			elif falling:
				ring_mat.emission = Color("ff3b22")
				ring_mat.emission_energy_multiplier = 3.2
			elif ready and cap.get_meta("lined_up", false):
				ring_mat.emission = Color("81edff")
				ring_mat.emission_energy_multiplier = 0.9 if cap.get_meta("dim_ring", false) else 1.8
			elif ready:
				ring_mat.emission = Color("ffae3c")
				ring_mat.emission_energy_multiplier = 1.8
			else:
				ring_mat.emission = Color("5a84b8")
				ring_mat.emission_energy_multiplier = 0.9


static func _set_lever_visual(lever: Node3D, pulled: bool, hint: String) -> void:
	if not is_instance_valid(lever):
		return
	lever.set_meta("interact_hint", hint)
	var ped := lever.get_node_or_null("lever_pedestal")
	if is_instance_valid(ped):
		ped.set_meta("interact_hint", hint)
	var arm: Node3D = lever.get_meta("lever_arm", null)
	if is_instance_valid(arm):
		arm.rotation.x = -0.45 if pulled else 0.4


static func _sync_lever_feedback(root: Node3D, st: Dictionary) -> void:
	var gate_lever: Node3D = root.get_meta("gate_lever", null)
	var gate_done := bool(st.get("gate_flooded", false))
	_set_lever_visual(gate_lever, gate_done, "" if gate_done else "GATE CHAIN — DROP THE PORTCULLIS [E]")
	var gate_light: OmniLight3D = root.get_meta("gate_lever_light", null)
	if is_instance_valid(gate_light):
		gate_light.light_energy = 0.5 if gate_done else 2.0

	var foundry_lever: Node3D = root.get_meta("foundry_lever", null)
	var foundry_done := bool(st.get("foundry_done", false))
	var foundry_hint := "" if foundry_done else ("FOUNDRY WINCH — PURGE THE VENTS [E]" if gate_done else "FOUNDRY WINCH — HOLD THE SABLE GATE FIRST")
	_set_lever_visual(foundry_lever, foundry_done, foundry_hint)
	var foundry_light: OmniLight3D = root.get_meta("foundry_lever_light", null)
	if is_instance_valid(foundry_light):
		foundry_light.light_energy = 0.5 if foundry_done else (2.0 if gate_done else 0.9)

	var cap_lever: Node3D = root.get_meta("capstone_lever", null)
	var lord_dead := bool(st.get("lord_dead", false))
	var cap_ready := _capstone_ready(root, st)
	var cap_pulled := lord_dead or bool(st.get("capstone_dropped", false)) or not cap_ready
	var cap_hint := ""
	if not lord_dead:
		if not gate_done:
			cap_hint = "CAPSTONE CHAIN — HOLD THE SABLE GATE FIRST"
		elif not foundry_done:
			cap_hint = "CAPSTONE CHAIN — PURGE THE FOUNDRY FIRST"
		elif bool(st.get("capstone_dropped", false)):
			cap_hint = "CAPSTONE FALLING..."
		elif not cap_ready:
			cap_hint = "CAPSTONE CHAIN — RE-HOISTING..."
		else:
			cap_hint = "CAPSTONE CHAIN — READY [E]"
	_set_lever_visual(cap_lever, cap_pulled, cap_hint)


static func guide(game, st: Dictionary) -> Dictionary:
	if st.rampart_done:
		return {"text": "WALL HELD  •  BOARD THE DIVING BELL", "target": Cathedral.BOARD}
	if not st.gate_flooded:
		return {"text": "SABLE GATE  •  DROP THE PORTCULLIS", "target": GATE_LEVER}
	if not st.foundry_done:
		return {"text": "PURGE THE FOUNDRY  •  PULL THE WINCH", "target": FOUNDRY_LEVER}
	if not foundry_fire(game.level_root).is_empty() and game.player.position.z > -20.0:
		return {"text": "DRAW THEM INTO THE FIRE  •  STAND BETWEEN THE LANES", "target": Vector3(0.0, 0.0, -12.0)}
	var cap: Node3D = game.level_root.get_meta("breach_capstone", null)
	if is_instance_valid(cap) and not st.capstone_dropped and cap.position.y < CAPSTONE_READY_Y:
		return {"text": "CIRCLE BEHIND HIM WHILE THE STONE RISES", "target": Vector3(-4.0, 0.0, -45.0)}
	if st.capstone_dropped:
		return {"text": "CAPSTONE FALLING", "target": Vector3(CAPSTONE.x, 0, CAPSTONE.z)}
	if is_instance_valid(cap) and cap.get_meta("lined_up", false):
		return {"text": "STEP ASIDE  •  LET HIM STRIKE THE MARK", "target": Vector3(CAPSTONE.x, 0, CAPSTONE.z)}
	if _lord_in_ring(game):
		return {"text": "HE STANDS IN THE RING  •  DROP THE CAPSTONE", "target": CAPSTONE_LEVER}
	return {"text": "LURE THE GATE-LORD INTO THE RING", "target": Vector3(CAPSTONE.x, 0.0, CAPSTONE.z)}


static func _lord_in_ring(game) -> bool:
	var lord: Variant = game.boss
	return is_instance_valid(lord) and lord.global_position.distance_to(Vector3(CAPSTONE.x, 0.0, CAPSTONE.z)) < CAPSTONE_KILL_RADIUS


static func interact(game, use: bool = false) -> String:
	var wicket_prompt: String = Wicket.interact(game, use)
	if not wicket_prompt.is_empty():
		return wicket_prompt
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.position
	if p.distance_to(Cathedral.BOARD) < 2.6:
		if not st.rampart_done:
			return "DIVING BELL  •  HOLD THE RAMPART FIRST"
		if game.story_director.must_wait("to_cathedral"):
			return "DIVING BELL  •  LET THEM FINISH"
		if use:
			game.story_director.request_transition("to_cathedral")
		return "[ E ] DESCEND TO THE DROWNED CATHEDRAL"
	if p.distance_to(RETURN_EXIT) < 2.8:
		if use:
			game.story_director.request_transition("to_parish")
		return "[ E ] LIFT BACK TO THE GLASS PARISH"
	if p.distance_to(GATE_LEVER) < 2.8 and not st.gate_flooded:
		if use:
			st.gate_flooded = true
			game._sound("lever")
			game.narrative.show_style_banner("THE PORTCULLIS FALLS!", Color("ffb35a"))
			_sync_lever_feedback(game.level_root, st)
			game._on_checkpoint_reached("breach_gate_done", "Gate held")
			game._objective()
		return "[ E ] DROP THE PORTCULLIS ON THE MOB"
	if p.distance_to(FOUNDRY_LEVER) < 2.8 and not st.foundry_done:
		if not st.gate_flooded:
			if use:
				game._message("HOLD THE SABLE GATE FIRST", 2.0)
				game._sound("hit", 0.6)
			return "FOUNDRY WINCH   •   HOLD THE SABLE GATE FIRST"
		if use:
			st.foundry_done = true
			game.level_root.set_meta("foundry_purge_timer", FOUNDRY_PURGE_DURATION)
			game._sound("lever")
			game._sound("iron_release", 0.9)
			game.narrative.show_style_banner("THE FIRE WALKS!", Color("ff8c42"))
			_update_foundry_purge(game, st, 0.0)
			_sync_lever_feedback(game.level_root, st)
			game._on_checkpoint_reached("breach_foundry_done", "Foundry purged")
			game._objective()
		return "[ E ] PURGE THE FOUNDRY VENTS"
	if p.distance_to(CAPSTONE_LEVER) < 2.8 and not st.lord_dead:
		if not st.gate_flooded:
			if use:
				game._message("HOLD THE SABLE GATE FIRST", 2.0)
				game._sound("hit", 0.6)
			return "CAPSTONE CHAIN   •   HOLD THE SABLE GATE FIRST"
		if not st.foundry_done:
			if use:
				game._message("PURGE THE WEEPING FOUNDRY FIRST", 2.0)
				game._sound("hit", 0.6)
			return "CAPSTONE CHAIN   •   PURGE THE WEEPING FOUNDRY FIRST"
		var cap: Node3D = game.level_root.get_meta("breach_capstone", null)
		if st.capstone_dropped:
			return "CAPSTONE FALLING..."
		if is_instance_valid(cap) and cap.position.y < CAPSTONE_READY_Y:
			var pct := clampi(roundi(((cap.position.y - CAPSTONE_LAND_Y) / maxf(0.1, CAPSTONE.y - CAPSTONE_LAND_Y)) * 100.0), 0, 99)
			if use:
				game._message("CAPSTONE RE-HOISTING (%d%%)   •   HOLD ON" % pct, 1.4)
				game._sound("hit", 0.7)
			return "CAPSTONE RE-HOISTING (%d%%)" % pct
		if use:
			st.capstone_dropped = true
			game._sound("iron_release")
			_sync_lever_feedback(game.level_root, st)
			_sync_capstone_visuals(game.level_root, st)
		return "[ E ] DROP THE CAPSTONE"
	return Hand.interact(game, st, use)


static func status(game) -> String:
	var st: Dictionary = game._state()
	if st.lord_dead:
		return "THE BREACH IS HELD"
	var kick := Controls.key_label(game.settings, "repulse")
	return "[ %s ] KICK   •   SPIKES %d   •   CRUSH %d   •   WALL %d   •   ASH %d" % [kick, st.spike_kills, st.crush_kills, st.drop_kills, st.ash_kills]
