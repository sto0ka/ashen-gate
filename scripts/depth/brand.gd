extends RefCounted

## Hollis Brand, Quartermaster of Customs, as a reactive depth actor. A per-tick
## routine reacts to threat and noise and speaks conditional gameplay hints from
## the deck (inventory and prior history), while trust is committed once after
## the filed vs broke routes and legacy saves are migrated silently. All durable
## state lives in st.story_world through WorldState; the caller (the parent)
## diffs story_world after step/interact and handles checkpoints + world_changed.

const WorldState = preload("res://scripts/depth/world_state.gd")
const DialogueNode = preload("res://scripts/depth/dialogue_node.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")

const META := "hollow_customs"
const QUARTERMASTER := Vector3(-49.2, 0, 0)
const HEARING := 24.0
const NOISE_STRENGTH := 2.0
const DISTRICT_EDGE := -22.0

static var _nodes: Array = []
static var _loaded := false


# --- State ------------------------------------------------------------------

## Migrate a pre-depth save's customs_way into brand_* once, silently (no
## events, no rewards). Idempotent: an already-canonical memory is left alone.
static func load_legacy(st: Dictionary) -> void:
	WorldState.ensure(st)
	var world: Dictionary = st.story_world
	if str(world.get("brand_memory", "")) != "":
		return
	match str(st.get("customs_way", "")):
		"filed":
			WorldState.commit(st, {"brand_memory": "filed", "brand_trust": 1})
		"broke":
			WorldState.commit(st, {"brand_memory": "broke", "brand_trust": -1})


## Once-only trust after a route resolves. Commit only; the parent diffs
## story_world after step/interact and checkpoints/emits.
static func resolve(st: Dictionary, way: String) -> void:
	match way:
		"filed":
			WorldState.commit(st, {"brand_memory": "filed", "brand_trust": 1})
		"broke":
			WorldState.commit(st, {"brand_memory": "broke", "brand_trust": -1})


# --- Routine ----------------------------------------------------------------

static func routine(game, st: Dictionary, delta: float, _phase: String) -> void:
	var room: Dictionary = game.level_root.get_meta(META, {})
	if room.is_empty():
		return
	var p: Vector3 = game.player.position
	if p.x > DISTRICT_EDGE or absf(p.z) > 16:
		return
	if not room.quartermaster.visible:
		if p.distance_to(room.hatch.position) < 3 and not room.get("brand_below", false):
			room.brand_below = true
			_deliver(game, DialogueNode.select(_deck(), {"brand_trust": -1}, {}))
		return
	var alarm := _threat(game)
	var clerk: Node3D = room.quartermaster
	room.brand_clock = float(room.get("brand_clock", 0)) + delta
	# Pace the shelves, come to the grille, or step back from a disturbance.
	var near := p.distance_to(QUARTERMASTER) < 5.5
	var goal := Vector3(-52.6, 0, sin(room.brand_clock * .7) * 1.3)
	if alarm:
		goal = Vector3(-54, 0, -.8)
	elif near:
		goal = Vector3(-51.2, 0, 0)
	clerk.position = clerk.position.move_toward(goal, delta * (2.8 if alarm else 1.0))
	if not near or not st.get("customs_met", false):
		return
	if game.message_time > 0 or room.brand_clock < room.get("brand_next", 0.0):
		return
	var context := {
		"threat": alarm,
		"carrying": bool(st.get("carrying", false)),
		"public_hesk": Hesk.result(game) == Hesk.PUBLIC,
	}
	var spoken: Dictionary = room.get_or_add("brand_spoken", {})
	if st.story_world.bonded_solved and spoken.has("bonded_solved"):
		return
	var node := DialogueNode.select(_deck(), st.story_world, context, spoken)
	if node.is_empty():
		return
	spoken[node.id] = true
	room.brand_next = room.brand_clock + 6.0
	_deliver(game, node)


static func reply(game, st: Dictionary) -> void:
	var room: Dictionary = game.level_root.get_meta(META)
	var options := []
	for node: Dictionary in _deck():
		if node.when.has("trust") and node.when.trust == st.story_world.brand_trust:
			options.append(node)
	if options.is_empty() or st.story_world.bonded_solved:
		_deliver(game, DialogueNode.select(_deck(), st.story_world, {}))
		return
	var index := int(room.get("brand_hint", 0)) % options.size()
	room.brand_hint = index + 1
	room.brand_next = float(room.get("brand_clock", 0)) + 6.0
	_deliver(game, options[index])


static func _threat(game) -> bool:
	var events: Array = game.noise_events
	for event in events:
		if float(event.strength) < NOISE_STRENGTH:
			continue
		if event.get("bonded_alarm", false) or not PhysicsSandbox.get_nearest_noise([event], QUARTERMASTER, HEARING).is_empty():
			return true
	return false


static func _deliver(game, node: Dictionary) -> void:
	var speaker := str(node.get("speaker", "Quartermaster Brand"))
	var line := str(node.get("line", ""))
	if line.is_empty():
		return
	var effects: Array = node.get("effects", [])
	if effects.has("hint"):
		game._message("%s  ·  %s" % [speaker, line], 8.0)
	else:
		game.narrative.say(speaker, line, 5.0)


static func _deck() -> Array:
	if not _loaded:
		_loaded = true
		_nodes = DialogueNode.load_nodes()
	return _nodes
