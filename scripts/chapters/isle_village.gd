extends RefCounted

## CHAPTER XVIII — THE ISLE OF TWO BLADES: the west fishing village on the
## windswept sword island. This module owns the whole west village district:
## x -56..-14, z 12..48, its own floor at y 0, its own enclosing walls, and the
## east opening at x -14, z 26..34, clear to y 5, opening onto the parent hub.
## The parent owns travel, checkpoints, music, tributes and the chapter frame.
##
## The village is a ring of tall golden reeds around a working fishing shore:
## pitched timber houses, sheltered courtyards, bamboo groves, a signal bell on
## a scaffold, and real villagers. Two men hold the ferry crew in a cage and
## guard the Reed House, which holds one half of a broken blade. The player can
## slip through the reeds while a gust bends them (stealth), or come loud:
## cut the alarm rope before the bell can summon the watch, or fight every
## guard outright.
##
## Freeing the ferry crew sets st.village_crew; taking the Reed House half of
## the broken blade sets st.village_done. An optional reed-wright's cache sets
## st.village_secret. Every other key and node id uses the village_ prefix.
## Shared phase st.gust 0..1 wraps every 12 s; gust >= .65 is the windy stretch
## during which the reeds hide the player. Runtime node references live in root
## metadata (META_KEY). No travel, no checkpoints, no music are touched here.

const More := preload("res://scripts/chapters/more_to_say.gd")
const L = preload("res://scripts/level_builder.gd")

const Fourth = preload("res://scripts/chapters/isle_fourth.gd")
const CHAPTER := "ch18_isle"
const META_KEY := &"isle_village"

# Strict footprint (all solids stay inside).
const X_MIN := -56.0
const X_MAX := -14.0
const Z_MIN := 12.0
const Z_MAX := 48.0
const FLOOR_Y := 0.0
const WALL_H := 6.0
const DOOR_Z_MIN := 26.0
const DOOR_Z_MAX := 34.0
const DOOR_H := 5.0

# Wind phase (shared): the parent advances st.gust 0..1 every 12 s; gust >=
# WINDY_AT is the windy stretch during which the reeds hide the player.
const WINDY_AT := 0.65
const DETECT := 14.0
const ALARM_DELAY := 2.0

const REACH := 1.6

# Landmark & interaction positions.
const ENTRY := Vector3(-14.0, 0.0, 30.0)
const BLADE := Vector3(-46.0, 0.6, 19.0)
const DOOR := Vector3(-46.0, 1.5, 14.5)
const CAGE := Vector3(-30.0, 0.0, 44.0)
const ROPE := Vector3(-34.0, 1.1, 41.0)
const SECRET := Vector3(-52.0, 0.0, 44.0)
const ELDER := Vector3(-20.0, 0.0, 30.0)
const BELL := Vector3(-34.0, 4.4, 41.0)

# The golden reed bands form a hiding ring around the open village centre.
const REED_BANDS := [
	Rect2(-24.0, 14.0, 10.0, 32.0),  # east
	Rect2(-56.0, 40.0, 36.0, 8.0),   # south
	Rect2(-56.0, 12.0, 36.0, 6.0),   # north
	Rect2(-56.0, 14.0, 8.0, 32.0),   # west
]

# Solid house footprints (reeds are not planted inside them).
const HOUSE_RECTS := [
	Rect2(-50.0, 14.5, 8.0, 7.0),    # Reed House (objective)
	Rect2(-30.5, 19.5, 5.0, 5.0),    # fisher house 1
	Rect2(-42.5, 31.5, 5.0, 5.0),    # fisher house 2
]

const GUARD_SPAWNS := [
	{"id": "village_guard_a", "pos": Vector3(-34.0, 0.05, 24.0), "kind": "acolyte"},
	{"id": "village_guard_b", "pos": Vector3(-28.0, 0.05, 32.0), "kind": "shrieker"},
	{"id": "village_guard_c", "pos": Vector3(-42.0, 0.05, 26.0), "kind": "shrieker"},
	{"id": "village_guard_d", "pos": Vector3(-31.5, 0.05, 39.2), "kind": "acolyte"},
]

const REINFORCEMENT_SPAWNS := [
	{"id": "village_guard_r1", "pos": Vector3(-28.0, 0.05, 28.0), "kind": "shrieker"},
	{"id": "village_guard_r2", "pos": Vector3(-40.0, 0.05, 30.0), "kind": "shrieker"},
]

# Palette (golden reeds over warm packed earth).
const GOLD := Color("d9b34a")
const REED := Color("e8c85a")
const BAMBOO := Color("5f8a46")
const TIMBER := Color("6b4f3a")
const THATCH := Color("a8783f")
const STONE := Color("6e6a5f")
const BRASS := Color("c9a15a")
const IRON := Color("2c2f36")
const EMBER := Color("ffcf80")
const DARK := Color("2b2930")
const SKIN := Color("c7986a")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"gust": 0.0,
		"village_done": false,
		"fourth": "", "fourth_pull": 0.0, "fourth_elder": false, "fourth_keeper": false, "fourth_pier": false,
		"village_seen": false,
		"village_crew": false,
		"village_rope": false,
		"village_alarm": false,
		"village_reinforced": false,
		"village_elder": false, "village_sent": false,
		"village_secret": false,
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	_defaults(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).queue_free()
	var holder := Node3D.new()
	holder.name = "IsleVillage"
	root.add_child(holder)
	var rt := {
		"holder": holder, "time": 0.0, "spot": 0.0, "mats": _make_mats(game),
		"reeds": [], "villagers": [], "crew": [],
		"door": null, "cage_gate": null,
		"blade": null, "blade_light": null, "blade_label": null,
		"rope": null, "bell": null,
		"secret_node": null, "secret_light": null,
	}
	root.set_meta(META_KEY, rt)
	_build_shell(holder, rt)
	_build_reed_house(holder, rt)
	_build_fisher_houses(holder, rt)
	_build_courtyards(holder, rt)
	_build_cage(holder, rt)
	_build_scaffold(holder, rt)
	_build_bamboo(holder, rt)
	_build_reeds(holder, rt)
	_build_villagers(holder, rt)
	_build_secret(holder, rt)
	_build_props(game, holder, rt)
	_build_enemies(game, st)
	Fourth.build(rt, st)
	_sync(st, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER or _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	# st.gust is a shared phase owned by the parent chapter — read it, never
	# write it. windy = gust >= WINDY_AT drives the reed concealment.
	var p := _player_pos(game)
	if _inside(p):
		if not bool(st.village_seen):
			_enter(game, st, rt)
	if Fourth.ready(game, st, rt, _windy(st), dt):
		_free_crew(game, st, rt)
	if st.fourth in ["help", "alone"] and not st.fourth_elder and _near(p, ELDER, 3.5) and game.hp > 0:
		st.fourth_elder = true
		_say(game, "THE VILLAGE ELDER", "She got them out with that hook. Borrowed it off me. Said she'd be five minutes.", 4.5, GOLD)
	elif bool(st.village_done) and not bool(st.village_sent) and not bool(st.get("forge_done", false)) and _near(p, ELDER, 6.0) and game.hp > 0:
		st.village_sent = true
		_say(game, "THE VILLAGE ELDER", "Ash House is east, over the road. Mind their fire.", 4.0, GOLD)
	_step_guards(game, st, rt, dt)
	_animate(st, rt, dt)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return ""
	var pl: Variant = game.get("player")
	if not (pl is Node3D) or not is_instance_valid(pl):
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	var p := _player_pos(game)
	if not _inside(p, 1.0):
		return Fourth.interact(game, st, rt, p, use, _windy(st))
	if _near(p, BLADE, 2.4):
		return _blade_prompt(game, st, rt, use)
	if not bool(st.village_crew) and _near(p, CAGE, 2.4):
		return _cage_prompt(game, st, rt, use)
	if not bool(st.village_rope) and _near(p, ROPE, 2.2):
		return _rope_prompt(game, st, rt, use)
	if not bool(st.village_secret) and _near(p, SECRET, 2.4):
		return _secret_prompt(game, st, rt, use)
	if not bool(st.village_elder) and _near(p, ELDER, 2.2):
		return _elder_prompt(game, st, rt, use)
	if bool(st.village_elder) and _near(p, ELDER, 2.2):
		if use:
			More.say(game, st, "elder_home" if bool(st.village_crew) else "elder", "THE VILLAGE ELDER", GOLD, [
				"They came in and sat down in their own chairs. Nobody said a word until the soup.",
				"I've cut reeds here since I was nine. They grow back. It's the only thing about them.",
			] if bool(st.village_crew) else [
				"Reeds when the wind blows. Rope before you fight. That's all I know, and I've told you both.",
				"They'll have heard you by now. They won't call out. They're not stupid.",
			])
		return "[ E ] TALK TO THE ELDER"
	if not bool(st.village_crew) and _near(p, DOOR, 1.6):
		return "THE REED HOUSE DOOR IS BARRED"
	return Fourth.interact(game, st, rt, p, use, _windy(st))


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("village_done", false)):
		return {"text": "THE BLADE-HALF IN HAND  •  RETURN EAST", "target": ENTRY}
	if bool(st.get("village_crew", false)):
		return {"text": "TAKE THE REED HOUSE BLADE-HALF", "target": BLADE}
	return {"text": "FREE THE FERRY CREW", "target": CAGE}


static func status(st: Dictionary) -> String:
	if bool(st.get("village_done", false)):
		return "THE REED HOUSE BLADE-HALF  •  TAKEN"
	if bool(st.get("village_crew", false)):
		return "THE REED HOUSE  •  THE BLADE-HALF"
	return "THE ISLE OF TWO BLADES  •  WEST VILLAGE"


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	var rt: Dictionary = game.level_root.get_meta(META_KEY)
	if is_instance_valid(rt.get("holder")):
		return rt
	return {}


# =============================================================================
# State helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k]
	for k: String in ["dead", "taken", "broken"]:
		if not st.get(k) is Array:
			st[k] = []
	for k: String in ["village_done", "village_seen", "village_crew", "village_rope", "village_alarm", "village_reinforced", "village_elder", "village_secret"]:
		st[k] = _flag(st[k])
	if not st.get("gust") is float and not st.get("gust") is int:
		st["gust"] = 0.0


static func _flag(v) -> bool:
	match typeof(v):
		TYPE_BOOL: return v
		TYPE_INT: return v != 0
		TYPE_FLOAT: return v != 0.0
		TYPE_STRING: return v != "" and v != "false" and v != "0"
	return false


static func _player_pos(game) -> Vector3:
	var pl: Variant = game.get("player")
	if pl is Node3D and is_instance_valid(pl):
		return (pl as Node3D).global_position
	return Vector3(0, -100, 0)


static func _inside(p: Vector3, margin := 0.0) -> bool:
	return p.x >= X_MIN - margin and p.x <= X_MAX + margin and p.z >= Z_MIN - margin and p.z <= Z_MAX + margin and p.y > -2.0


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.4


static func _windy(st: Dictionary) -> bool:
	return float(st.get("gust", 0.0)) >= WINDY_AT


static func _is_hidden(game, st: Dictionary) -> bool:
	if not _windy(st):
		return false
	var rt := runtime(game)
	if rt.is_empty():
		return false
	var p := _player_pos(game)
	for band: Dictionary in rt.reeds:
		if p.x >= float(band.min.x) and p.x <= float(band.max.x) and p.z >= float(band.min.y) and p.z <= float(band.max.y):
			return true
	return false


static func _guards(game) -> Array:
	var out := []
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")).begins_with("village_guard"):
			out.append(e)
	return out


static func _los_clear(game, from: Vector3, to: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, L.LAYER_WORLD)
	if is_instance_valid(game.player):
		q.exclude = [game.player.get_rid()]
	return space.intersect_ray(q).is_empty()


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _banner(game, text: String, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("show_style_banner"):
		(n as Object).call("show_style_banner", text, color)


static func _say(game, speaker: String, line: String, seconds: float, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


# =============================================================================
# Story beats
# =============================================================================

static func _enter(game, st: Dictionary, rt: Dictionary) -> void:
	st.village_seen = true
	game._sound_at("valve_breath", ENTRY, 0.7)
	var body := "The Isle of Two Blades. A fishing village huddled inside a ring of golden reeds, where every gust of wind bends the whole shore sideways. The watch has the ferry crew in a cage and the Reed House is barred. One half of a broken blade is said to wait inside it."
	body += " The wind will hide me in the reeds, if I move with it."
	game._story_event("village_arrival", "THE ISLE OF TWO BLADES", body, "THE ISLE OF TWO BLADES  •  JOURNAL")


static func _blade_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.village_done):
		return "THE PEDESTAL  •  THE BLADE-HALF IS GONE"
	if not bool(st.village_crew):
		if use:
			_say(game, "THE REED HOUSE", "The blade-half is held fast in the floor — some trick of the house. The ferry crew know it. Free them first.", 4.5, GOLD)
			return ""
		return "THE BLADE-HALF IS HELD FAST  •  FREE THE CREW"
	if use:
		_take_blade(game, st, rt)
		return ""
	return "[ E ] TAKE THE REED HOUSE BLADE-HALF"


static func _take_blade(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.village_done):
		return
	st.village_done = true
	_sync(st, rt)
	game._sound_at("key_turn", BLADE + Vector3.UP, 1.0)
	_banner(game, "THE REED HOUSE BLADE-HALF", REED)
	var body := "The blade-half lifts out of the floor once the ferry crew's trick is done — a twist, and the old catch lets go. It is the upper half of a broken sword, cut clean across the middle, and cold as the wind off the water. Somewhere on this isle is the other half."
	game._story_event("village_blade", "THE REED HOUSE BLADE-HALF", body, "THE REED HOUSE BLADE-HALF  •  TAKEN")
	_say(game, "ONE OF THE CREW", "Two blades, one island. You carry half the answer now.", 4.0, GOLD)


static func _cage_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if use:
		_free_crew(game, st, rt)
		return ""
	return "[ E ] FREE THE FERRY CREW"


static func _free_crew(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.village_crew):
		return
	st.village_crew = true
	if st.fourth in ["met", "haul", "solo"]:
		game.narrative.cancel_group(Fourth.PLAN)
		st.fourth = "first"
	Fourth.sync(st, rt)
	_sync(st, rt)
	game._sound_at("iron_release", CAGE + Vector3.UP, 1.0)
	_banner(game, "THE FERRY CREW IS FREE", GOLD)
	var body := "The cage gate groans open and the ferry crew spill out, rubbing their wrists. They say the Reed House blade-half is locked by a catch in the floor that only a free crew would think to twist. The door is unbarred now."
	if st.fourth in ["help", "alone"]:
		body = "They lifted the gate an inch. She drew the bolt with the crook of her boat hook. The ferryman showed me how to twist the catch under the Reed House blade."
		game._story_event("village_crew", "THE FERRY CREW", body, "THE FERRY CREW  •  FREED")
		_say(game, "ONE OF THE CREW", "She got us out. Bent the hook doing it. Give the blade a twist and it'll come free too.", 5, GOLD)
		return
	game._story_event("village_crew", "THE FERRY CREW", body, "THE FERRY CREW  •  FREED")
	_say(game, "ONE OF THE CREW", "The Reed House door — lift the bar and the half-blade is yours. The watch won't thank you.", 4.5, GOLD)


static func _rope_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if use:
		_cut_rope(game, st, rt)
		return ""
	return "[ E ] CUT THE ALARM ROPE"


static func _cut_rope(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.village_rope):
		return
	st.village_rope = true
	_sync(st, rt)
	game._sound_at("iron_release", ROPE, 1.0)
	_banner(game, "THE ALARM ROPE IS CUT", REED)
	game._story_event("village_rope", "THE ALARM ROPE", "One clean cut and the bell rope falls slack. Whatever happens next, the isle will not hear it — the signal bell can only ring if someone climbs up and strikes it by hand.", "THE ALARM ROPE  •  CUT")


static func _elder_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if use:
		_read_elder(game, st, rt)
		return ""
	return "[ E ] LISTEN TO THE ELDER"


static func _read_elder(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.village_elder):
		return
	st.village_elder = true
	game._sound_at("pickup", ELDER + Vector3.UP, 0.8)
	var advice := "Move through the golden reeds when the wind gusts — the watch cannot see you then. "
	if bool(st.village_crew):
		advice = "The crew's out, then. I was going to tell you how the reeds hide a man when the wind bends them. You managed."
	elif bool(st.village_rope):
		advice += "I heard the bell rope drop. That was the other thing I was going to say."
	else:
		advice += "And before you fight, cut the bell rope, or the whole isle comes running."
	_say(game, "THE VILLAGE ELDER", advice, 5.5, GOLD)
	game._story_event("village_elder", "THE VILLAGE ELDER", "An old reed-cutter by the gate shares the island's two rules: the reeds hide you while the gust bends them, and the signal bell on its scaffold will call every watchman if the rope is left whole.", "THE VILLAGE ELDER  •  ADVICE")


static func _secret_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if int(game.flasks) >= 5:
		return "YOUR FLASKS ARE FULL  •  THE CACHE WILL KEEP"
	if use:
		_claim_secret(game, st, rt)
		return ""
	return "[ E ] OPEN THE REED-WRIGHT'S CACHE"


static func _claim_secret(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.village_secret):
		return
	st.village_secret = true
	_sync(st, rt)
	game.mana = mini(int(game.max_mana), int(game.mana) + 40)
	game.flasks = mini(5, int(game.flasks) + 1)
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	game._sound_at("pickup", SECRET + Vector3.UP * 0.4, 1.0)
	_banner(game, "A REED-WRIGHT'S CACHE  •  +1 FLASK", GOLD)
	game._story_event("village_secret", "A REED-WRIGHT'S CACHE", "A little basket lashed into the bamboo held a flask, a coil of waxed cord and a folded knife. Whoever wove it kept it against a bad winter and never came back. The reeds have it now, and I have the flask.", "SECRET  •  A REED-WRIGHT'S CACHE")


# =============================================================================
# Stealth / alarm logic
# =============================================================================

static func _step_guards(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var p := _player_pos(game)
	var inside := _inside(p, 1.0)
	var hidden := inside and _is_hidden(game, st)
	var spotted := false
	for g in _guards(game):
		if not is_instance_valid(g):
			continue
		if st.fourth == "haul" and g.get_meta("id", "") == "village_guard_d" and g.position.distance_to(Vector3(-30, 0, 39.8)) < 4:
			g.set_meta("dormant", true)
			continue
		if bool(st.village_alarm) or int(g.get_meta("hp", 1)) < int(g.get_meta("max_hp", 1)):
			g.set_meta("dormant", false)
			continue
		if hidden or not inside:
			g.set_meta("dormant", true)
			continue
		var d := Vector2(g.global_position.x - p.x, g.global_position.z - p.z).length()
		if d < DETECT and _los_clear(game, g.global_position + Vector3.UP * 1.2, p + Vector3.UP * 1.2):
			g.set_meta("dormant", false)
			spotted = true
		else:
			g.set_meta("dormant", true)
	# The bell rings only after the player stays visible for a breath — long
	# enough to dive into the reeds, kill the watcher, or cut the rope.
	if bool(st.village_alarm) or bool(st.village_rope):
		rt.spot = 0.0
	elif spotted:
		rt.spot = float(rt.spot) + dt
		if float(rt.spot) >= ALARM_DELAY:
			_begin_alarm(game, st, rt)
	else:
		rt.spot = maxf(0.0, float(rt.spot) - dt * 2.0)


static func _begin_alarm(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.village_alarm) or bool(st.village_rope):
		return
	st.village_alarm = true
	_sync(st, rt)
	game._sound_at("iron_release", BELL, 1.0)
	_banner(game, "THE SIGNAL BELL RINGS", EMBER)
	_say(game, "THE WATCH", "The bell! Every watchman on the isle is running this way. Cut the rope next time, or be ready for them all.", 4.5, REED)
	_spawn_reinforcements(game, st, rt)


static func _spawn_reinforcements(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.village_reinforced):
		return
	st.village_reinforced = true
	for spec: Dictionary in REINFORCEMENT_SPAWNS:
		game._enemy(spec.pos, false, str(spec.id), false, str(spec.kind))
	for g in _guards(game):
		if str(g.get_meta("id", "")).begins_with("village_guard_r"):
			g.set_meta("dormant", false)


# =============================================================================
# Runtime visuals
# =============================================================================

static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var t := float(rt.time)
	var gust := float(st.get("gust", 0.0))
	var windy := gust >= WINDY_AT
	var straw: ShaderMaterial = rt.straw
	straw.set_shader_parameter("clock", t)
	straw.set_shader_parameter("swing", 0.52 if windy else 0.15)
	var bell: Node3D = rt.get("bell")
	if is_instance_valid(bell):
		bell.rotation.z = sin(t * 0.9) * (0.08 + (0.30 if bool(st.get("village_alarm", false)) else 0.0))
	var rope: Node3D = rt.get("rope")
	if is_instance_valid(rope):
		rope.visible = not bool(st.get("village_rope", false))
	var blade: Node3D = rt.get("blade")
	if is_instance_valid(blade):
		blade.visible = not bool(st.get("village_done", false))
	var blight: OmniLight3D = rt.get("blade_light")
	if is_instance_valid(blight):
		blight.light_energy = 0.0 if bool(st.get("village_done", false)) else 2.2 + 0.6 * sin(t * 3.0)
	for v: Dictionary in rt.villagers:
		var node: Node3D = v.node
		if is_instance_valid(node):
			node.rotation.y = sin(t * 0.5 + float(v.phase)) * 0.4
	for c: Dictionary in rt.crew:
		var node: Node3D = c.node
		if is_instance_valid(node):
			node.rotation.y = sin(t * 0.7 + float(c.phase)) * 0.5


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var door: Node3D = rt.get("door")
	if is_instance_valid(door):
		var open := bool(st.get("village_crew", false))
		door.visible = not open
		door.collision_layer = 0 if open else L.LAYER_WORLD
		door.collision_mask = 0
	var gate: Node3D = rt.get("cage_gate")
	if is_instance_valid(gate):
		var freed := bool(st.get("village_crew", false))
		gate.visible = not freed
		gate.collision_layer = 0 if freed else L.LAYER_WORLD
		gate.collision_mask = 0
	var secret: Node3D = rt.get("secret_node")
	if is_instance_valid(secret):
		secret.visible = not bool(st.get("village_secret", false))
	var slight: OmniLight3D = rt.get("secret_light")
	if is_instance_valid(slight):
		slight.light_energy = 0.0 if bool(st.get("village_secret", false)) else 2.4
	var blabel: Label3D = rt.get("blade_label")
	if is_instance_valid(blabel):
		blabel.text = "THE REED HOUSE BLADE-HALF  •  GONE" if bool(st.get("village_done", false)) else "THE REED HOUSE BLADE-HALF"


# =============================================================================
# Materials & small builders
# =============================================================================

static func _mat(color: Color, glow := 0.0, alpha := 1.0, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(color, alpha)
	mt.roughness = rough
	mt.metallic = metal
	if glow > 0.0:
		mt.emission_enabled = true
		mt.emission = color
		mt.emission_energy_multiplier = glow
	if alpha < 1.0:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mt


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats if game != null and game.get("mats") is Dictionary else {}
	return {
		"sand": _sand(),
		"stone": gm.get("stone", _mat(STONE)),
		"timber": gm.get("timber", _mat(TIMBER)),
		"thatch": preload("res://scripts/chapters/isle_dressing.gd").thatch(gm.timber) if gm.has("timber") else _mat(THATCH),
		"gold": _mat(GOLD, 1.4),
		"bamboo": _mat(BAMBOO),
		"brass": gm.get("brass", _mat(BRASS, 0.0, 1.0, 0.8, 0.3)),
		"iron": gm.get("iron", _mat(IRON)),
		"dark": gm.get("dark", _mat(DARK)),
		"ember": _mat(EMBER, 1.2),
		"skin": _mat(SKIN),
		"cloth": _mat(Color("7a6a55")),
		"hat": _mat(Color("5f5340")),
	}


static func _sand() -> ShaderMaterial:
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://shaders/isle_sand.gdshader")
	return ground


static func _omni(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = color
	lt.light_energy = energy
	lt.omni_range = reach
	lt.shadow_enabled = false
	parent.add_child(lt)
	return lt


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 30) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.rotation.y = rot_y
	lb.font_size = size
	lb.pixel_size = 0.006
	lb.modulate = color
	lb.outline_size = 8
	parent.add_child(lb)
	return lb


static func _in_house(pos: Vector3) -> bool:
	for r: Rect2 in HOUSE_RECTS:
		if pos.x >= r.position.x - 0.2 and pos.x <= r.end.x + 0.2 and pos.z >= r.position.y - 0.2 and pos.z <= r.end.y + 0.2:
			return true
	return false


# A simple gabled roof: two sloped boxes meeting at a ridge along the z axis.
static func _pitched_roof(parent: Node3D, node_name: String, cx: float, cz: float, w: float, d: float, wall_h: float, rise: float, mat: Material) -> void:
	var hw := w * 0.5
	var slope_len := sqrt(hw * hw + rise * rise)
	var angle := atan2(rise, hw)
	for side: float in [-1.0, 1.0]:
		var slope := L.box(parent, node_name, Vector3(cx + side * hw * 0.5, wall_h + rise * 0.5, cz), Vector3(slope_len, 0.26, d), mat, false)
		slope.rotation.z = -side * angle
	L.box(parent, node_name + "_ridge", Vector3(cx, wall_h + rise + 0.05, cz), Vector3(0.5, 0.28, d + 0.2), mat, false)


# A stylised hooded villager built from primitives (no sprite dependency).
static func _villager(parent: Node3D, pos: Vector3, idx: int, m: Dictionary) -> Dictionary:
	var node := Node3D.new()
	node.name = "village_villager_%d" % idx
	node.position = pos
	parent.add_child(node)
	L.cone(node, "body", Vector3(0, 0.6, 0), 0.4, 0.24, 1.2, m.cloth, 8)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.2
	sph.height = 0.4
	head.mesh = sph
	head.material_override = m.skin
	head.position = Vector3(0, 1.42, 0)
	node.add_child(head)
	L.cone(node, "hat", Vector3(0, 1.72, 0), 0.3, 0.06, 0.5, m.hat, 8)
	preload("res://scripts/cast.gd").swap(node, ["islander_a", "islander_b", "islander_c"][idx % 3], [1.82, 1.68, 1.72][idx % 3])
	return {"node": node, "phase": float(idx) * 2.1}


# =============================================================================
# Builders
# =============================================================================

static func _build_shell(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var cx := (X_MIN + X_MAX) * 0.5
	var cz := (Z_MIN + Z_MAX) * 0.5
	var xl := X_MAX - X_MIN
	var zl := Z_MAX - Z_MIN
	L.slab(holder, "village_floor", Rect2(X_MIN, Z_MIN, xl, zl), FLOOR_Y, m.sand, 0.6)
	L.box(holder, "village_west_wall", Vector3(X_MIN + 0.25, WALL_H * 0.5, cz), Vector3(0.5, WALL_H, zl), m.stone)
	L.box(holder, "village_north_wall", Vector3(cx, WALL_H * 0.5, Z_MIN + 0.25), Vector3(xl, WALL_H, 0.5), m.stone)
	L.box(holder, "village_south_wall", Vector3(cx, WALL_H * 0.5, Z_MAX - 0.25), Vector3(xl, WALL_H, 0.5), m.stone)
	# East wall with the opening to the parent hub at z 26..34, clear to y 5.
	var door_zc := (DOOR_Z_MIN + DOOR_Z_MAX) * 0.5
	var leaf := (DOOR_Z_MIN - Z_MIN)
	L.box(holder, "village_east_north", Vector3(X_MAX - 0.25, WALL_H * 0.5, Z_MIN + leaf * 0.5), Vector3(0.5, WALL_H, leaf), m.stone)
	L.box(holder, "village_east_south", Vector3(X_MAX - 0.25, WALL_H * 0.5, DOOR_Z_MAX + leaf * 0.5), Vector3(0.5, WALL_H, leaf), m.stone)
	L.box(holder, "village_east_lintel", Vector3(X_MAX - 0.25, (DOOR_H + WALL_H) * 0.5, door_zc), Vector3(0.5, WALL_H - DOOR_H, DOOR_Z_MAX - DOOR_Z_MIN), m.stone)
	_label(holder, Vector3(X_MAX - 0.55, DOOR_H + 0.7, door_zc), -PI * 0.5, "THE ISLE OF TWO BLADES  •  WEST VILLAGE", GOLD, 30)


static func _build_reed_house(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var hx := -46.0
	var hz := 18.0
	L.slab(holder, "village_rh_floor", Rect2(-50.0, 14.5, 8.0, 7.0), 0.02, m.timber, 0.1)
	L.box(holder, "village_rh_west", Vector3(-50.0, 1.5, hz), Vector3(0.4, 3.0, 7.0), m.timber)
	L.box(holder, "village_rh_east", Vector3(-42.0, 1.5, hz), Vector3(0.4, 3.0, 7.0), m.timber)
	L.box(holder, "village_rh_south", Vector3(hx, 1.5, 21.5), Vector3(8.0, 3.0, 0.4), m.timber)
	# North wall carries the (barred) door opening x -47.5..-44.5.
	L.box(holder, "village_rh_nw", Vector3(-48.75, 1.5, 14.5), Vector3(2.5, 3.0, 0.4), m.timber)
	L.box(holder, "village_rh_ne", Vector3(-43.25, 1.5, 14.5), Vector3(2.5, 3.0, 0.4), m.timber)
	_pitched_roof(holder, "village_rh_roof", hx, hz, 8.0, 7.0, 3.0, 1.4, m.thatch)
	# The barred door (opens when the crew is freed).
	var door := L.box(holder, "village_rh_door", DOOR, Vector3(3.0, 3.0, 0.5), m.timber)
	rt.door = door
	# The blade-half pedestal and the broken half itself.
	L.cylinder(holder, "village_blade_pedestal", BLADE + Vector3(0, -0.3, 0), 0.5, 0.6, m.dark, true, 12)
	var blade := Node3D.new()
	blade.name = "village_blade_half"
	blade.position = BLADE + Vector3(0, 0.95, 0)
	holder.add_child(blade)
	L.box(blade, "half_blade", Vector3(0, 0.5, 0), Vector3(0.12, 1.0, 0.05), m.iron, false)
	L.box(blade, "half_guard", Vector3(0, 1.03, 0), Vector3(0.5, 0.08, 0.12), m.brass, false)
	var tip := L.box(blade, "half_broken_tip", Vector3(0.06, 1.28, 0), Vector3(0.12, 0.34, 0.05), m.iron, false)
	tip.rotation.z = 0.7
	rt.blade = blade
	rt.blade_light = _omni(holder, BLADE + Vector3(0, 2.2, 0), REED, 2.2, 6.0)
	rt.blade_label = _label(holder, BLADE + Vector3(0, 2.7, 0), 0.0, "THE REED HOUSE BLADE-HALF", REED, 28)


static func _build_fisher_houses(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# Two closed pitched timber houses around the courtyard.
	L.box(holder, "village_house1", Vector3(-28.0, 1.5, 22.0), Vector3(5.0, 3.0, 5.0), m.timber)
	_pitched_roof(holder, "village_house1_roof", -28.0, 22.0, 5.0, 5.0, 3.0, 1.2, m.thatch)
	L.box(holder, "village_house2", Vector3(-40.0, 1.5, 34.0), Vector3(5.0, 3.0, 5.0), m.timber)
	_pitched_roof(holder, "village_house2_roof", -40.0, 34.0, 5.0, 5.0, 3.0, 1.2, m.thatch)
	# A low timber lean-to on the west side.
	L.box(holder, "village_lean_to", Vector3(-44.0, 1.2, 24.0), Vector3(2.4, 2.4, 3.0), m.timber)
	_pitched_roof(holder, "village_lean_to_roof", -44.0, 24.0, 2.4, 3.0, 2.4, 0.7, m.thatch)


static func _build_courtyards(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	# A paved, sheltered courtyard between the houses.
	L.slab(holder, "village_courtyard", Rect2(-36.0, 22.0, 10.0, 8.0), 0.02, m.stone, 0.1)
	for dx: float in [-4.0, 4.0]:
		for dz: float in [-3.0, 3.0]:
			L.cylinder(holder, "village_pergola_post", Vector3(-31.0 + dx, 1.6, 26.0 + dz), 0.12, 3.2, m.timber, true, 8)
	L.slab(holder, "village_pergola_roof", Rect2(-36.0, 22.0, 10.0, 8.0), 3.3, m.thatch, 0.14)
	# Low decorative border stones (non-solid).
	for i in 4:
		L.box(holder, "village_court_stone", Vector3(-40.0 - i * 2.0, 0.4, 20.0), Vector3(1.4, 0.8, 0.5), m.stone, false)


static func _build_cage(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var p := CAGE + Vector3(0, 0, 2.0)
	for dx: float in [-1.8, 1.8]:
		for dz: float in [-1.6, 1.6]:
			L.cylinder(holder, "village_cage_post", p + Vector3(dx, 1.3, dz), 0.1, 2.6, m.iron, true, 8)
	for i in 6:
		var a := TAU * float(i) / 6.0
		L.cylinder(holder, "village_cage_bar", p + Vector3(cos(a) * 1.8, 1.3, sin(a) * 1.6), 0.05, 2.6, m.iron, false, 6)
	var gate := L.box(holder, "village_cage_gate", CAGE + Vector3(0, 1.3, 0), Vector3(3.0, 2.6, 0.3), m.iron)
	# Keep the gate's collision, but let the crew be counted through it.
	(gate.get_child(0) as MeshInstance3D).mesh = L._railing(Vector3(3, 2.6, .11))
	rt.bolt = L.box(gate, "bolt", Vector3(1.2, -.26, -.17), Vector3(.9, .08, .09), m.brass, false)
	rt.cage_gate = gate
	rt.crew = []
	for i in 3:
		rt.crew.append(_villager(holder, p + Vector3(-0.9 + i * 0.9, 0, 0.2), i, m))
	_label(holder, CAGE + Vector3(0, 2.9, 0), PI, "THE FERRY CREW", GOLD, 26)


static func _build_scaffold(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var p := Vector3(-34.0, 0.0, 41.0)
	for dx: float in [-1.0, 1.0]:
		for dz: float in [-0.8, 0.8]:
			L.cylinder(holder, "village_bell_post", p + Vector3(dx, 1.8, dz), 0.14, 3.6, m.timber, true, 8)
	L.slab(holder, "village_bell_platform", Rect2(-35.0, 40.2, 2.0, 1.6), 3.6, m.timber, 0.3)
	var bell := L.cone(holder, "village_bell", p + Vector3(0, 4.4, 0), 0.7, 0.42, 0.9, m.brass, 12)
	for dx: float in [-0.88, 0.88]:
		L.box(holder, "village_bell_upright", p + Vector3(dx, 4.35, 0), Vector3(0.14, 1.5, 0.14), m.timber, false)
	L.box(holder, "village_bell_yoke", p + Vector3(0, 4.95, 0), Vector3(2.1, 0.22, 0.18), m.timber, false)
	rt.bell = bell
	rt.rope = L.cylinder(holder, "village_alarm_rope", ROPE, 0.05, 2.2, m.timber, false, 6)
	_label(holder, p + Vector3(0, 5.4, 0), 0.0, "SIGNAL BELL", BRASS, 24)


static func _build_bamboo(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	for clump: Vector3 in [Vector3(-52.0, 0.0, 44.0), Vector3(-52.0, 0.0, 16.0), Vector3(-50.0, 0.0, 44.0)]:
		for i in 6:
			var a := randf_range(0.0, TAU)
			var r := randf_range(0.3, 1.3)
			var h := randf_range(3.0, 4.5)
			var pos := clump + Vector3(cos(a) * r, 0, sin(a) * r)
			L.cylinder(holder, "village_bamboo", pos + Vector3(0, h * 0.5, 0), 0.07, h, m.bamboo, false, 6)


static func _build_reeds(holder: Node3D, rt: Dictionary) -> void:
	const Foliage = preload("res://scripts/foliage.gd")
	var straw := Foliage.reed_material()
	rt.reeds = []
	rt.straw = straw
	for bi in REED_BANDS.size():
		var band: Rect2 = REED_BANDS[bi]
		var entry := {"min": Vector2(band.position.x, band.position.y), "max": Vector2(band.end.x, band.end.y)}
		var plots := {}
		var rng := RandomNumberGenerator.new()
		rng.seed = 1742 + bi * 977
		var step := 1.15
		var x := band.position.x + 0.6
		while x < band.end.x - 0.5:
			var z := band.position.y + 0.6
			while z < band.end.y - 0.5:
				var pos := Vector3(x + rng.randf_range(-0.2, 0.2), 0, z + rng.randf_range(-0.2, 0.2))
				if not _in_house(pos):
					var h := rng.randf_range(2.2, 3.2)
					# Leaves spread a metre, so the outer rows stand clear of the walls.
					var foot := Vector3(clampf(pos.x, X_MIN + 1.6, X_MAX - 1.1), 0, clampf(pos.z, Z_MIN + 1.6, Z_MAX - 1.6))
					# Trampled reeds along the sightline from the sail line to the bolt.
					if foot.z > 40 and foot.x > -32.3 and foot.x < -24.6:
						h *= .14
					var plot := Vector2i(floori(foot.x / 7.0), floori(foot.z / 7.0))
					if not plots.has(plot):
						plots[plot] = []
					# The shader bends each clump: lean, phase, height over width.
					plots[plot].append([Transform3D(Basis.from_scale(Vector3(1.5, h, 1.5)), foot), Color(rng.randf_range(-0.22, 0.22), rng.randf() * TAU, h / 1.5)])
				z += step
			x += step
		for plot: Vector2i in plots:
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.use_custom_data = true
			batch.mesh = Foliage.reed_clump()
			batch.instance_count = plots[plot].size()
			var room := AABB(plots[plot][0][0].origin, Vector3.ZERO)
			for i in batch.instance_count:
				var foot: Vector3 = plots[plot][i][0].origin
				room = room.merge(AABB(foot - Vector3(.6, 0, .6), Vector3(1.2, plots[plot][i][0].basis.y.length(), 1.2)))
				batch.set_instance_transform(i, plots[plot][i][0])
				batch.set_instance_custom_data(i, plots[plot][i][1])
			var bed := MultiMeshInstance3D.new()
			bed.name = "village_reeds"
			bed.multimesh = batch
			bed.material_override = straw
			bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bed.custom_aabb = room
			bed.set_meta("dresses_walls", true)
			bed.extra_cull_margin = 2.0
			bed.visibility_range_end = 44.0
			holder.add_child(bed)
		rt.reeds.append(entry)


static func _build_villagers(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	rt.villagers = []
	var spots := [Vector3(-24.0, 0.0, 24.0), Vector3(-38.0, 0.0, 36.0), Vector3(-44.0, 0.0, 30.0), Vector3(-20.0, 0.0, 30.0)]
	for i in spots.size():
		rt.villagers.append(_villager(holder, spots[i], i, m))


static func _build_secret(holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var secret := Node3D.new()
	secret.name = "village_reedwright_cache"
	secret.position = SECRET
	holder.add_child(secret)
	rt.secret_node = secret
	L.box(secret, "village_cache_body", Vector3(0, 0.22, 0), Vector3(0.8, 0.44, 0.6), m.dark)
	L.box(secret, "village_cache_lid", Vector3(0, 0.46, 0), Vector3(0.86, 0.08, 0.66), m.brass, false)
	rt.secret_light = _omni(holder, SECRET + Vector3(0, 0.9, 0), GOLD, 2.2, 5.0)


static func _build_props(game, holder: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	for i in 3:
		L.cylinder(holder, "village_barrel", Vector3(-26.0 - i * 2.0, 0.55, 38.0), 0.4, 1.1, m.dark, false, 8)
		L.box(holder, "village_crate", Vector3(-28.0 - i * 2.0, 0.45, 36.0), Vector3(0.9, 0.9, 0.9), m.timber, false)
	# A few drying fish racks along the south shore.
	for z: float in [43.0, 45.0]:
		L.box(holder, "village_rack", Vector3(-44.0, 0.6, z), Vector3(2.4, 1.2, 0.2), m.timber, false)
	# Pickups and warmth.
	game._pickup(Vector3(-16.0, 0.6, 40.0), "mana", "village_mana_0")
	game._pickup(Vector3(-48.0, 0.6, 30.0), "green", "village_green_0")
	game._torch(Vector3(-20.0, 2.2, 26.0))
	_omni(holder, Vector3(-24.0, 2.2, 30.0), EMBER, 1.4, 6.0)


static func _build_enemies(game, st: Dictionary) -> void:
	for spec: Dictionary in GUARD_SPAWNS:
		game._enemy(spec.pos, false, str(spec.id), false, str(spec.kind))
	if bool(st.village_alarm):
		for spec: Dictionary in REINFORCEMENT_SPAWNS:
			game._enemy(spec.pos, false, str(spec.id), false, str(spec.kind))
	for g in _guards(game):
		g.set_meta("dormant", true)
