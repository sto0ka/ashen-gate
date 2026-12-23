extends RefCounted

## Static combat catalog for the depth slice: enemy archetypes and supply
## pickups. Authored data lives at res://data/depth/enemies.json and
## res://data/depth/supplies.json. The catalog is loaded once, validated against
## bounded rules, and cached; missing, oversized or malformed data (as a whole
## or per entry) silently falls back to the baked defaults below. Every lookup
## returns a fresh defensive copy so callers cannot mutate the cache.

const ENEMIES_PATH := "res://data/depth/enemies.json"
const SUPPLIES_PATH := "res://data/depth/supplies.json"

const DEFAULT_ENEMIES := {
	"shrieker": {"hp": 65, "role": "rushdown", "armored": false},
	"executioner": {"hp": 125, "role": "guard", "armored": true},
	"acolyte": {"hp": 80, "role": "flanker", "armored": false},
	"stalker": {"hp": 110, "role": "ambusher", "armored": false},
	"ash_sentinel": {"hp": 165, "role": "denial", "armored": true},
}
const DEFAULT_SUPPLIES := {
	"mana": {"amount": 35, "label": "BLUE MANA"},
	"green": {"amount": 30, "label": "GREEN MANA"},
	"flask": {"amount": 1, "label": "ALCHEMICAL FLASK"},
}

## Armor may only ever be true for these archetypes.
const ARMORED_KINDS := ["executioner", "ash_sentinel"]

const ENEMY_FIELDS := ["hp", "role", "armored"]
const SUPPLY_FIELDS := ["amount", "label"]

const MAX_FILE_BYTES := 65536
const MAX_ENTRIES := 64
const MAX_KEY_LENGTH := 32
const MAX_ROLE_LENGTH := 32
const MAX_LABEL_LENGTH := 64
const MIN_HP := 1
const MAX_HP := 9999
const MIN_AMOUNT := 1
const MAX_AMOUNT := 9999

static var _enemies: Dictionary = {}
static var _supplies: Dictionary = {}


static func enemy(kind: String) -> Dictionary:
	if _enemies.is_empty():
		_enemies = load_enemies(ENEMIES_PATH)
	return _enemies.get(kind, {}).duplicate()


static func supply(kind: String) -> Dictionary:
	if _supplies.is_empty():
		_supplies = load_supplies(SUPPLIES_PATH)
	return _supplies.get(kind, {}).duplicate()


static func clear_cache() -> void:
	_enemies.clear()
	_supplies.clear()


static func load_enemies(path: String = ENEMIES_PATH) -> Dictionary:
	return parse_enemies(_read_text(path))


static func load_supplies(path: String = SUPPLIES_PATH) -> Dictionary:
	return parse_supplies(_read_text(path))


static func parse_enemies(text: String) -> Dictionary:
	return _parse(text, DEFAULT_ENEMIES, _validate_enemy)


static func parse_supplies(text: String) -> Dictionary:
	return _parse(text, DEFAULT_SUPPLIES, _validate_supply)


# Only replace valid, known entries. A malformed entry cannot discard its peers.
static func _parse(text: String, defaults: Dictionary, validate: Callable) -> Dictionary:
	var catalog := defaults.duplicate(true)
	if text.is_empty() or text.to_utf8_buffer().size() > MAX_FILE_BYTES:
		return catalog
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary or parser.data.size() > MAX_ENTRIES:
		return catalog
	for kind: String in defaults:
		if parser.data.has(kind):
			var entry: Dictionary = validate.call(parser.data[kind], kind)
			if not entry.is_empty():
				catalog[kind] = entry
	return catalog


static func _read_text(path: String) -> String:
	if path.is_empty():
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var length := file.get_length()
	if length <= 0 or length > MAX_FILE_BYTES:
		file.close()
		return ""
	var text := file.get_as_text()
	file.close()
	return text


static func _validate_enemy(entry: Variant, kind: String) -> Dictionary:
	if not entry is Dictionary:
		return {}
	var data: Dictionary = entry
	if not _exact_fields(data, ENEMY_FIELDS):
		return {}
	if not _int_in_range(data["hp"], MIN_HP, MAX_HP):
		return {}
	if not _valid_text(data["role"], MAX_ROLE_LENGTH):
		return {}
	var armored: Variant = data["armored"]
	if not armored is bool:
		return {}
	if bool(armored) and not ARMORED_KINDS.has(kind):
		return {}
	return {
		"hp": int(data["hp"]),
		"role": str(data["role"]),
		"armored": bool(armored),
	}


static func _validate_supply(entry: Variant, _kind: String) -> Dictionary:
	if not entry is Dictionary:
		return {}
	var data: Dictionary = entry
	if not _exact_fields(data, SUPPLY_FIELDS):
		return {}
	if not _int_in_range(data["amount"], MIN_AMOUNT, MAX_AMOUNT):
		return {}
	if not _valid_text(data["label"], MAX_LABEL_LENGTH):
		return {}
	return {
		"amount": int(data["amount"]),
		"label": str(data["label"]),
	}


static func _exact_fields(data: Dictionary, fields: Array) -> bool:
	for key: Variant in data:
		if not key is String or not fields.has(key):
			return false
	for field: String in fields:
		if not data.has(field):
			return false
	return true


## JSON numbers arrive as floats; accept only finite integral values in range.
static func _int_in_range(value: Variant, lo: int, hi: int) -> bool:
	if value is int:
		var number: int = value
		return number >= lo and number <= hi
	if value is float:
		var number_f: float = value
		return (
			is_finite(number_f)
			and number_f == floorf(number_f)
			and number_f >= float(lo)
			and number_f <= float(hi)
		)
	return false


## Bounded single-line text: non-empty, no surrounding whitespace or control
## characters, and no longer than max_length.
static func _valid_text(value: Variant, max_length: int) -> bool:
	if not value is String:
		return false
	var text: String = value
	if text.is_empty() or text.length() > max_length:
		return false
	if text != text.strip_edges():
		return false
	for index in text.length():
		var code := text.unicode_at(index)
		if code < 32 or code == 127:
			return false
	return true
