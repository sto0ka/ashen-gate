extends RefCounted

## Loads, validates and selects the Brand dialogue deck authored at
## res://data/depth/brand.json. Each node is:
##   {id:String, speaker:String, line:String, when:Dictionary, effects:Array}
## `when` predicates: trust:int, threat:bool, carrying:bool, public_hesk:bool,
## solved:bool. `effects` is [] or ["hint"] — "hint" is a non-reward hint.
## Selection is first-match over the authored order; a missing or malformed deck
## simply yields no nodes.

const PATH := "res://data/depth/brand.json"

const FIELD_TYPES := {
	"id": "String",
	"speaker": "String",
	"line": "String",
	"when": "Dictionary",
	"effects": "Array",
}
const PREDICATE_TYPES := {
	"trust": "int",
	"threat": "bool",
	"carrying": "bool",
	"public_hesk": "bool",
	"solved": "bool",
}
const ALLOWED_EFFECTS := ["hint"]


## Read and validate the deck. Returns [] when the file is absent or unreadable.
static func load_nodes(path: String = PATH) -> Array:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return []
	return parse(file.get_as_text())


## Parse and validate a JSON array, dropping any entry that fails the whitelist.
static func parse(text: String) -> Array:
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return []
	var data: Variant = parser.data
	if not data is Array:
		return []
	var nodes: Array = []
	for entry: Variant in data:
		if entry is Dictionary and valid(entry):
			nodes.append(entry)
	return nodes


## Whitelist: exact typed fields, a non-empty id and line, allowed predicates,
## and effects restricted to [] or ["hint"].
static func valid(node: Dictionary) -> bool:
	for field: String in FIELD_TYPES:
		if not _typed(node.get(field), FIELD_TYPES[field]):
			return false
	if str(node.get("id", "")).is_empty() or str(node.get("line", "")).is_empty():
		return false
	var when: Dictionary = node.get("when")
	for pred: Variant in when:
		if not pred is String or not PREDICATE_TYPES.has(pred):
			return false
		if not _typed(when[pred], PREDICATE_TYPES[pred]):
			return false
	var effects: Array = node.get("effects")
	for effect: Variant in effects:
		if not ALLOWED_EFFECTS.has(effect):
			return false
	return true


## First-match selection against world (brand_trust, bonded_solved) and context
## (threat, carrying, public_hesk). Returns {} when nothing matches.
static func select(nodes: Array, world: Dictionary, context: Dictionary, spoken := {}) -> Dictionary:
	for node: Variant in nodes:
		if node is Dictionary and not spoken.has(node.id) and _matches(node, world, context):
			return node
	return {}


static func _matches(node: Dictionary, world: Dictionary, context: Dictionary) -> bool:
	var when: Variant = node.get("when", {})
	if not when is Dictionary:
		return false
	var w: Dictionary = when
	if w.has("trust") and int(world.get("brand_trust", 0)) != int(w["trust"]):
		return false
	if w.has("threat") and bool(context.get("threat", false)) != bool(w["threat"]):
		return false
	if w.has("carrying") and bool(context.get("carrying", false)) != bool(w["carrying"]):
		return false
	if w.has("public_hesk") and bool(context.get("public_hesk", false)) != bool(w["public_hesk"]):
		return false
	if w.has("solved") and bool(world.get("bonded_solved", false)) != bool(w["solved"]):
		return false
	return true


static func _typed(value: Variant, tag: String) -> bool:
	match tag:
		"String":
			return value is String
		"Dictionary":
			return value is Dictionary
		"Array":
			return value is Array
		"int":
			return value is int or (value is float and value == floorf(value))
		"bool":
			return value is bool
	return false
