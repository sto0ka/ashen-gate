extends RefCounted

## Canonical Brand / bonded-stores world state, stored under `st.story_world`.
## Owns five keys and the invariants that bind them:
##   brand_trust    int    -1..1
##   brand_memory   String "" | "filed" | "broke"
##   bonded_stage   int    0..2
##   bonded_method  String "" | "weight" | "frost" | "force"
##   bonded_solved  bool
## Invariants: stage 0 -> empty method; stage 1/2 -> valid method; solved iff
## stage == 2. No load effects or rewards: this layer only validates and commits
## values. The caller checkpoints and emits world_changed after it sees a diff.

const TRUST_MIN := -1
const TRUST_MAX := 1
const STAGE_MIN := 0
const STAGE_MAX := 2
const MEMORY_VALUES := ["", "filed", "broke"]
const METHOD_VALUES := ["", "weight", "frost", "force"]
const WHITELIST := ["brand_trust", "brand_memory", "bonded_stage", "bonded_method", "bonded_solved"]


## Return st.story_world, creating it if missing, and repair every brand key to
## its canonical type plus the cross-field invariants above. Idempotent.
static func ensure(st: Dictionary) -> Dictionary:
	var world: Variant = st.get("story_world")
	if not world is Dictionary:
		world = {}
		st["story_world"] = world
	_repair(world)
	return world


## Apply a whitelisted patch atomically. Returns true iff the world actually
## changed. Any non-whitelisted key or invalid value rejects the whole patch
## (nothing is written). Values are coerced to canonical types and the
## invariants are re-enforced before the result is compared.
static func commit(st: Dictionary, patch: Dictionary) -> bool:
	var world := ensure(st)
	var candidate := world.duplicate(true)
	for key: Variant in patch:
		if not key is String or not WHITELIST.has(key) or not _valid(str(key), patch[key]):
			return false
		candidate[str(key)] = patch[key]
	_repair(candidate)
	if _same(world, candidate):
		return false
	for key: String in WHITELIST:
		world[key] = candidate[key]
	return true


static func _repair(world: Dictionary) -> void:
	var trust := 0
	if _valid_trust(world.get("brand_trust")):
		trust = int(world.get("brand_trust"))
	var memory := ""
	var raw_memory := str(world.get("brand_memory", ""))
	if MEMORY_VALUES.has(raw_memory):
		memory = raw_memory
	var stage := 0
	if _valid_stage(world.get("bonded_stage")):
		stage = int(world.get("bonded_stage"))
	var method := ""
	var raw_method := str(world.get("bonded_method", ""))
	if METHOD_VALUES.has(raw_method):
		method = raw_method
	if stage == STAGE_MIN:
		method = ""
	elif method.is_empty():
		stage = STAGE_MIN
	world["brand_trust"] = trust
	world["brand_memory"] = memory
	world["bonded_stage"] = stage
	world["bonded_method"] = method
	world["bonded_solved"] = stage == STAGE_MAX


static func _valid(key: String, value: Variant) -> bool:
	match key:
		"brand_trust":
			return _valid_trust(value)
		"brand_memory":
			return value is String and MEMORY_VALUES.has(value)
		"bonded_stage":
			return _valid_stage(value)
		"bonded_method":
			return value is String and METHOD_VALUES.has(value)
		"bonded_solved":
			return value is bool
	return false


static func _valid_trust(value: Variant) -> bool:
	return _is_int(value) and int(value) >= TRUST_MIN and int(value) <= TRUST_MAX


static func _valid_stage(value: Variant) -> bool:
	return _is_int(value) and int(value) >= STAGE_MIN and int(value) <= STAGE_MAX


static func _is_int(value: Variant) -> bool:
	if value is int:
		return true
	if value is float:
		return is_finite(value) and value == floorf(value)
	return false


static func _same(a: Dictionary, b: Dictionary) -> bool:
	for key: String in WHITELIST:
		if a.get(key) != b.get(key):
			return false
	return true
