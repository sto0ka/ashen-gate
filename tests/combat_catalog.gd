extends SceneTree

const CombatCatalog = preload("res://scripts/depth/combat_catalog.gd")

const EXPECTED_ENEMIES := {
	"shrieker": {"hp": 65, "role": "rushdown", "armored": false},
	"executioner": {"hp": 125, "role": "guard", "armored": true},
	"acolyte": {"hp": 80, "role": "flanker", "armored": false},
	"stalker": {"hp": 110, "role": "ambusher", "armored": false},
	"ash_sentinel": {"hp": 165, "role": "denial", "armored": true},
}
const EXPECTED_SUPPLIES := {
	"mana": {"amount": 35, "label": "BLUE MANA"},
	"green": {"amount": 30, "label": "GREEN MANA"},
	"flask": {"amount": 1, "label": "ALCHEMICAL FLASK"},
}

var failures := 0


func _initialize() -> void:
	create_timer(30).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _run() -> void:
	CombatCatalog.clear_cache()
	_test_authored_api()
	_test_raw_data_files()
	_test_unknown_and_defensive_copies()
	_test_enemy_malformed()
	_test_enemy_overrides()
	_test_supply_malformed()
	_test_supply_overrides()
	_test_files()
	_test_cache_reset()
	if failures > 0:
		printerr("combat_catalog: %d check(s) failed" % failures)
		quit(1)
		return
	print("combat_catalog: all checks passed")
	quit()


# --- Checks -----------------------------------------------------------------


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("combat_catalog test failed: " + label)


func _same_enemy_catalog(actual: Variant, expected: Dictionary) -> bool:
	if not actual is Dictionary:
		return false
	var catalog: Dictionary = actual
	if catalog.size() != expected.size():
		return false
	for kind: String in expected:
		if not catalog.has(kind):
			return false
		var got: Variant = catalog[kind]
		var want: Dictionary = expected[kind]
		if not got is Dictionary:
			return false
		var entry: Dictionary = got
		if entry.size() != want.size():
			return false
		for field: String in want:
			if not entry.has(field) or entry[field] != want[field]:
				return false
		if not (entry.get("hp") is int) or not (entry.get("role") is String) or not (entry.get("armored") is bool):
			return false
	return true


func _same_supply_catalog(actual: Variant, expected: Dictionary) -> bool:
	if not actual is Dictionary:
		return false
	var catalog: Dictionary = actual
	if catalog.size() != expected.size():
		return false
	for kind: String in expected:
		if not catalog.has(kind):
			return false
		var got: Variant = catalog[kind]
		var want: Dictionary = expected[kind]
		if not got is Dictionary:
			return false
		var entry: Dictionary = got
		if entry.size() != want.size():
			return false
		for field: String in want:
			if not entry.has(field) or entry[field] != want[field]:
				return false
		if not (entry.get("amount") is int) or not (entry.get("label") is String):
			return false
	return true


func _check_enemy_fallback(text: String, label: String) -> void:
	_check(
		_same_enemy_catalog(CombatCatalog.parse_enemies(text), EXPECTED_ENEMIES),
		"enemy fallback: " + label
	)


func _check_enemy_override(text: String, kind: String, entry: Dictionary, label: String) -> void:
	var expected := EXPECTED_ENEMIES.duplicate(true)
	expected[kind] = entry
	_check(
		_same_enemy_catalog(CombatCatalog.parse_enemies(text), expected),
		"enemy override: " + label
	)


func _check_supply_fallback(text: String, label: String) -> void:
	_check(
		_same_supply_catalog(CombatCatalog.parse_supplies(text), EXPECTED_SUPPLIES),
		"supply fallback: " + label
	)


func _check_supply_override(text: String, kind: String, entry: Dictionary, label: String) -> void:
	var expected := EXPECTED_SUPPLIES.duplicate(true)
	expected[kind] = entry
	_check(
		_same_supply_catalog(CombatCatalog.parse_supplies(text), expected),
		"supply override: " + label
	)


func _enemy_json(hp: Variant, role: Variant, armored: Variant) -> String:
	return JSON.stringify({"shrieker": {"hp": hp, "role": role, "armored": armored}})


func _supply_json(amount: Variant, label: Variant) -> String:
	return JSON.stringify({"mana": {"amount": amount, "label": label}})


func _capped_root(total: int) -> Dictionary:
	var root := {"shrieker": {"hp": 70, "role": "rushdown", "armored": false}}
	for i in total - 1:
		root["extra_%d" % i] = 1
	return root


# --- Authored defaults via the public API -----------------------------------


func _test_authored_api() -> void:
	for kind: String in EXPECTED_ENEMIES:
		var got := CombatCatalog.enemy(kind)
		var want: Dictionary = EXPECTED_ENEMIES[kind]
		_check(got == want, "enemy(%s) matches authored spec" % kind)
		_check(got.size() == 3, "enemy(%s) has exactly three keys" % kind)
		_check(got.get("hp") is int, "enemy(%s).hp is int" % kind)
		_check(got.get("role") is String, "enemy(%s).role is String" % kind)
		_check(got.get("armored") is bool, "enemy(%s).armored is bool" % kind)
		var armored_ok := bool(want["armored"]) == (kind == "executioner" or kind == "ash_sentinel")
		_check(armored_ok, "enemy(%s) armor invariant" % kind)
	for kind: String in EXPECTED_SUPPLIES:
		var got := CombatCatalog.supply(kind)
		var want: Dictionary = EXPECTED_SUPPLIES[kind]
		_check(got == want, "supply(%s) matches authored spec" % kind)
		_check(got.size() == 2, "supply(%s) has exactly two keys" % kind)
		_check(got.get("amount") is int, "supply(%s).amount is int" % kind)
		_check(got.get("label") is String, "supply(%s).label is String" % kind)


func _test_raw_data_files() -> void:
	var enemy_text := FileAccess.get_file_as_string(CombatCatalog.ENEMIES_PATH)
	_check(not enemy_text.is_empty(), "enemies.json is present and non-empty")
	var enemy_raw: Variant = JSON.parse_string(enemy_text)
	_check(enemy_raw is Dictionary, "enemies.json parses as an object")
	if enemy_raw is Dictionary:
		var root: Dictionary = enemy_raw
		_check(root.size() == EXPECTED_ENEMIES.size(), "enemies.json has exactly the five kinds")
		for kind: String in EXPECTED_ENEMIES:
			var want: Dictionary = EXPECTED_ENEMIES[kind]
			_check(root.has(kind), "enemies.json contains " + kind)
			if not root.has(kind):
				continue
			var entry: Variant = root[kind]
			_check(entry is Dictionary, "enemies.json entry is object: " + kind)
			if not entry is Dictionary:
				continue
			var data: Dictionary = entry
			_check(data.size() == 3, "enemies.json entry has three fields: " + kind)
			_check(data.get("hp") is float and float(data.get("hp")) == float(want["hp"]), "enemies.json hp: " + kind)
			_check(data.get("role") is String and str(data.get("role")) == str(want["role"]), "enemies.json role: " + kind)
			_check(data.get("armored") is bool and bool(data.get("armored")) == bool(want["armored"]), "enemies.json armored: " + kind)
	var supply_text := FileAccess.get_file_as_string(CombatCatalog.SUPPLIES_PATH)
	_check(not supply_text.is_empty(), "supplies.json is present and non-empty")
	var supply_raw: Variant = JSON.parse_string(supply_text)
	_check(supply_raw is Dictionary, "supplies.json parses as an object")
	if supply_raw is Dictionary:
		var root: Dictionary = supply_raw
		_check(root.size() == EXPECTED_SUPPLIES.size(), "supplies.json has exactly the three kinds")
		for kind: String in EXPECTED_SUPPLIES:
			var want: Dictionary = EXPECTED_SUPPLIES[kind]
			_check(root.has(kind), "supplies.json contains " + kind)
			if not root.has(kind):
				continue
			var entry: Variant = root[kind]
			_check(entry is Dictionary, "supplies.json entry is object: " + kind)
			if not entry is Dictionary:
				continue
			var data: Dictionary = entry
			_check(data.size() == 2, "supplies.json entry has two fields: " + kind)
			_check(data.get("amount") is float and float(data.get("amount")) == float(want["amount"]), "supplies.json amount: " + kind)
			_check(data.get("label") is String and str(data.get("label")) == str(want["label"]), "supplies.json label: " + kind)


# --- Unknown ids, defensive copies, cache -----------------------------------


func _test_unknown_and_defensive_copies() -> void:
	for kind: String in ["", "warden", "colossus", "Shrieker", " shrieker", "shrieker ", "boss", "executioner2", "x".repeat(64)]:
		var got := CombatCatalog.enemy(kind)
		_check(got.is_empty(), "unknown enemy id returns empty: '%s'" % kind)
	for kind: String in ["", "blue", "MANA", "flask ", " MANA", "health", "x".repeat(64)]:
		var got := CombatCatalog.supply(kind)
		_check(got.is_empty(), "unknown supply id returns empty: '%s'" % kind)

	var enemy_first := CombatCatalog.enemy("shrieker")
	enemy_first["hp"] = 1
	enemy_first["role"] = "hacked"
	enemy_first["armored"] = true
	enemy_first["extra"] = true
	var enemy_second := CombatCatalog.enemy("shrieker")
	_check(enemy_second == EXPECTED_ENEMIES["shrieker"], "mutating enemy result does not corrupt cache")
	_check(enemy_second.size() == 3, "enemy result has no leaked extra keys")

	var supply_first := CombatCatalog.supply("flask")
	supply_first["amount"] = 999
	supply_first["label"] = "HACKED"
	supply_first["extra"] = true
	var supply_second := CombatCatalog.supply("flask")
	_check(supply_second == EXPECTED_SUPPLIES["flask"], "mutating supply result does not corrupt cache")
	_check(supply_second.size() == 2, "supply result has no leaked extra keys")

	var a := CombatCatalog.enemy("acolyte")
	var b := CombatCatalog.enemy("acolyte")
	_check(not is_same(a, b), "enemy lookups return distinct dictionary instances")
	_check(not is_same(enemy_first, enemy_second), "repeated enemy lookups are distinct instances")
	var c := CombatCatalog.supply("green")
	var d := CombatCatalog.supply("green")
	_check(not is_same(c, d), "supply lookups return distinct dictionary instances")


# --- Enemy data validation --------------------------------------------------


func _test_enemy_malformed() -> void:
	for case: Array in [
		["", "empty text"],
		["not json", "garbage"],
		["{", "unclosed object"],
		["[]", "array root"],
		["null", "null root"],
		["true", "bool root"],
		["\"shrieker\"", "string root"],
		["65", "number root"],
		["{}", "empty object"],
		[" ".repeat(65537), "oversized text"],
	]:
		_check_enemy_fallback(str(case[0]), str(case[1]))

	_check_enemy_fallback(JSON.stringify(_capped_root(65)), "too many root entries")
	_check_enemy_override(
		JSON.stringify(_capped_root(64)),
		"shrieker",
		{"hp": 70, "role": "rushdown", "armored": false},
		"root at entry cap still accepted"
	)

	# Root entry is not an object.
	_check_enemy_fallback("{\"shrieker\": 5}", "entry is number")
	_check_enemy_fallback("{\"shrieker\": [65, \"rushdown\", false]}", "entry is array")
	_check_enemy_fallback("{\"shrieker\": null}", "entry is null")

	# hp failures: entry falls back as a whole to the default.
	_check_enemy_fallback(_enemy_json("65", "rushdown", false), "hp string")
	_check_enemy_fallback(_enemy_json(true, "rushdown", false), "hp bool")
	_check_enemy_fallback(_enemy_json(null, "rushdown", false), "hp null")
	_check_enemy_fallback(_enemy_json(0, "rushdown", false), "hp zero")
	_check_enemy_fallback(_enemy_json(-10, "rushdown", false), "hp negative")
	_check_enemy_fallback(_enemy_json(10000, "rushdown", false), "hp above max")
	_check_enemy_fallback(_enemy_json(65.5, "rushdown", false), "hp fractional")
	_check_enemy_fallback(_enemy_json(1e30, "rushdown", false), "hp huge float")
	_check_enemy_fallback("{\"shrieker\": {\"role\": \"rushdown\", \"armored\": false}}", "hp missing")

	# role failures.
	_check_enemy_fallback(_enemy_json(65, "", false), "role empty")
	_check_enemy_fallback(_enemy_json(65, "   ", false), "role whitespace")
	_check_enemy_fallback(_enemy_json(65, " rushdown", false), "role leading space")
	_check_enemy_fallback(_enemy_json(65, "rushdown\n", false), "role control char")
	_check_enemy_fallback(_enemy_json(65, "r".repeat(CombatCatalog.MAX_ROLE_LENGTH + 1), false), "role too long")
	_check_enemy_fallback(_enemy_json(65, 7, false), "role number")
	_check_enemy_fallback(_enemy_json(65, true, false), "role bool")
	_check_enemy_fallback(_enemy_json(65, null, false), "role null")
	_check_enemy_fallback("{\"shrieker\": {\"hp\": 65, \"armored\": false}}", "role missing")

	# armored failures.
	_check_enemy_fallback(_enemy_json(65, "rushdown", "true"), "armored string")
	_check_enemy_fallback(_enemy_json(65, "rushdown", 1), "armored int")
	_check_enemy_fallback(_enemy_json(65, "rushdown", null), "armored null")
	_check_enemy_fallback("{\"shrieker\": {\"hp\": 65, \"role\": \"rushdown\"}}", "armored missing")

	# Armor invariant: only executioner and ash_sentinel may be armored.
	for kind: String in ["shrieker", "acolyte", "stalker"]:
		_check_enemy_fallback(
			JSON.stringify({kind: {"hp": 99, "role": "rushdown", "armored": true}}),
			"armored true rejected for " + kind
		)

	# Extra or unknown fields cause the whole entry to fall back.
	_check_enemy_fallback(
		"{\"shrieker\": {\"hp\": 70, \"role\": \"rushdown\", \"armored\": false, \"speed\": 3}}",
		"extra field"
	)
	_check_enemy_fallback(
		"{\"warden\": {\"hp\": 520, \"role\": \"boss\", \"armored\": true}}",
		"unknown kind ignored"
	)
	var ignored := CombatCatalog.parse_enemies("{\"warden\": {\"hp\": 520, \"role\": \"boss\", \"armored\": true}}")
	_check(not ignored.has("warden"), "unknown kind absent from parsed catalog")

	# One corrupt entry does not poison valid siblings.
	_check_enemy_override(
		"{\"shrieker\": {\"hp\": -1, \"role\": \"rushdown\", \"armored\": false}, \"stalker\": {\"hp\": 111, \"role\": \"ambusher\", \"armored\": false}}",
		"stalker",
		{"hp": 111, "role": "ambusher", "armored": false},
		"sibling override with corrupt shrieker"
	)
	var mixed := CombatCatalog.parse_enemies(
		"{\"shrieker\": {\"hp\": -1, \"role\": \"rushdown\", \"armored\": false}, \"stalker\": {\"hp\": 111, \"role\": \"ambusher\", \"armored\": false}}"
	)
	_check(
		_same_enemy_entry(mixed, "shrieker", EXPECTED_ENEMIES["shrieker"]),
		"corrupt sibling falls back to default"
	)


func _same_enemy_entry(catalog: Dictionary, kind: String, expected: Dictionary) -> bool:
	if not catalog.has(kind) or not catalog[kind] is Dictionary:
		return false
	var entry: Dictionary = catalog[kind]
	if entry.size() != expected.size():
		return false
	for field: String in expected:
		if not entry.has(field) or entry[field] != expected[field]:
			return false
	return entry.get("hp") is int and entry.get("role") is String and entry.get("armored") is bool


# --- Enemy valid overrides --------------------------------------------------


func _test_enemy_overrides() -> void:
	_check_enemy_override(
		"{\"shrieker\": {\"hp\": 70, \"role\": \"rushdown\", \"armored\": false}}",
		"shrieker",
		{"hp": 70, "role": "rushdown", "armored": false},
		"hp override"
	)
	_check_enemy_override(
		"{\"shrieker\": {\"hp\": 70.0, \"role\": \"rushdown\", \"armored\": false}}",
		"shrieker",
		{"hp": 70, "role": "rushdown", "armored": false},
		"integral float hp accepted"
	)
	_check_enemy_override(
		"{\"shrieker\": {\"hp\": 1, \"role\": \"rushdown\", \"armored\": false}}",
		"shrieker",
		{"hp": 1, "role": "rushdown", "armored": false},
		"hp at min"
	)
	_check_enemy_override(
		"{\"acolyte\": {\"hp\": 9999, \"role\": \"flanker\", \"armored\": false}}",
		"acolyte",
		{"hp": 9999, "role": "flanker", "armored": false},
		"hp at max"
	)
	_check_enemy_override(
		_enemy_json(65, "r".repeat(CombatCatalog.MAX_ROLE_LENGTH), false),
		"shrieker",
		{"hp": 65, "role": "r".repeat(CombatCatalog.MAX_ROLE_LENGTH), "armored": false},
		"role at max length"
	)
	_check_enemy_override(
		_enemy_json(65, "skirmisher", false),
		"shrieker",
		{"hp": 65, "role": "skirmisher", "armored": false},
		"custom role"
	)
	_check_enemy_override(
		"{\"executioner\": {\"hp\": 130, \"role\": \"guard\", \"armored\": false}}",
		"executioner",
		{"hp": 130, "role": "guard", "armored": false},
		"executioner may drop armor in data"
	)
	_check_enemy_override(
		"{\"ash_sentinel\": {\"hp\": 170, \"role\": \"denial\", \"armored\": true}}",
		"ash_sentinel",
		{"hp": 170, "role": "denial", "armored": true},
		"ash_sentinel may keep armor"
	)
	_check_enemy_override(
		"{\"shrieker\": {\"hp\": 70, \"role\": \"rushdown\", \"armored\": false}, \"metadata\": {\"version\": 1}}",
		"shrieker",
		{"hp": 70, "role": "rushdown", "armored": false},
		"unknown top-level key ignored"
	)


# --- Supply data validation -------------------------------------------------


func _test_supply_malformed() -> void:
	for case: Array in [
		["", "empty text"],
		["not json", "garbage"],
		["{", "unclosed object"],
		["[]", "array root"],
		["null", "null root"],
		["true", "bool root"],
		["\"mana\"", "string root"],
		["35", "number root"],
		["{}", "empty object"],
		[" ".repeat(65537), "oversized text"],
	]:
		_check_supply_fallback(str(case[0]), str(case[1]))

	var big := {"mana": {"amount": 40, "label": "BLUE MANA"}}
	for i in CombatCatalog.MAX_ENTRIES:
		big["extra_%d" % i] = 1
	_check_supply_fallback(JSON.stringify(big), "too many root entries")
	big.erase("extra_%d" % (CombatCatalog.MAX_ENTRIES - 1))
	_check_supply_override(
		JSON.stringify(big),
		"mana",
		{"amount": 40, "label": "BLUE MANA"},
		"root at entry cap still accepted"
	)

	_check_supply_fallback("{\"mana\": 5}", "entry is number")
	_check_supply_fallback("{\"mana\": [35, \"BLUE MANA\"]}", "entry is array")
	_check_supply_fallback("{\"mana\": null}", "entry is null")

	# amount failures.
	_check_supply_fallback(_supply_json("35", "BLUE MANA"), "amount string")
	_check_supply_fallback(_supply_json(true, "BLUE MANA"), "amount bool")
	_check_supply_fallback(_supply_json(null, "BLUE MANA"), "amount null")
	_check_supply_fallback(_supply_json(0, "BLUE MANA"), "amount zero")
	_check_supply_fallback(_supply_json(-5, "BLUE MANA"), "amount negative")
	_check_supply_fallback(_supply_json(10000, "BLUE MANA"), "amount above max")
	_check_supply_fallback(_supply_json(35.5, "BLUE MANA"), "amount fractional")
	_check_supply_fallback("{\"mana\": {\"label\": \"BLUE MANA\"}}", "amount missing")

	# label failures.
	_check_supply_fallback(_supply_json(35, ""), "label empty")
	_check_supply_fallback(_supply_json(35, "   "), "label whitespace")
	_check_supply_fallback(_supply_json(35, " BLUE MANA"), "label leading space")
	_check_supply_fallback(_supply_json(35, "BLUE\nMANA"), "label control char")
	_check_supply_fallback(_supply_json(35, "L".repeat(CombatCatalog.MAX_LABEL_LENGTH + 1)), "label too long")
	_check_supply_fallback(_supply_json(35, 7), "label number")
	_check_supply_fallback(_supply_json(35, true), "label bool")
	_check_supply_fallback(_supply_json(35, null), "label null")
	_check_supply_fallback("{\"mana\": {\"amount\": 35}}", "label missing")

	# Extra or unknown fields.
	_check_supply_fallback(
		"{\"mana\": {\"amount\": 50, \"label\": \"BLUE MANA\", \"color\": \"blue\"}}",
		"extra field"
	)
	_check_supply_fallback(
		"{\"health\": {\"amount\": 25, \"label\": \"HEALTH\"}}",
		"unknown kind ignored"
	)
	var ignored := CombatCatalog.parse_supplies("{\"health\": {\"amount\": 25, \"label\": \"HEALTH\"}}")
	_check(not ignored.has("health"), "unknown supply kind absent from parsed catalog")

	# One corrupt entry does not poison valid siblings.
	var mixed := CombatCatalog.parse_supplies(
		"{\"mana\": {\"amount\": 0, \"label\": \"BLUE MANA\"}, \"green\": {\"amount\": 45, \"label\": \"GREEN MANA\"}}"
	)
	_check(_same_supply_entry(mixed, "mana", EXPECTED_SUPPLIES["mana"]), "corrupt supply falls back to default")
	_check(_same_supply_entry(mixed, "green", {"amount": 45, "label": "GREEN MANA"}), "valid supply sibling kept")


func _same_supply_entry(catalog: Dictionary, kind: String, expected: Dictionary) -> bool:
	if not catalog.has(kind) or not catalog[kind] is Dictionary:
		return false
	var entry: Dictionary = catalog[kind]
	if entry.size() != expected.size():
		return false
	for field: String in expected:
		if not entry.has(field) or entry[field] != expected[field]:
			return false
	return entry.get("amount") is int and entry.get("label") is String


# --- Supply valid overrides -------------------------------------------------


func _test_supply_overrides() -> void:
	_check_supply_override(
		"{\"mana\": {\"amount\": 50, \"label\": \"AZURE MANA\"}}",
		"mana",
		{"amount": 50, "label": "AZURE MANA"},
		"amount and label override"
	)
	_check_supply_override(
		"{\"mana\": {\"amount\": 50.0, \"label\": \"BLUE MANA\"}}",
		"mana",
		{"amount": 50, "label": "BLUE MANA"},
		"integral float amount accepted"
	)
	_check_supply_override(
		"{\"green\": {\"amount\": 1, \"label\": \"GREEN MANA\"}}",
		"green",
		{"amount": 1, "label": "GREEN MANA"},
		"amount at min"
	)
	_check_supply_override(
		"{\"flask\": {\"amount\": 9999, \"label\": \"ALCHEMICAL FLASK\"}}",
		"flask",
		{"amount": 9999, "label": "ALCHEMICAL FLASK"},
		"amount at max"
	)
	_check_supply_override(
		_supply_json(35, "L".repeat(CombatCatalog.MAX_LABEL_LENGTH)),
		"mana",
		{"amount": 35, "label": "L".repeat(CombatCatalog.MAX_LABEL_LENGTH)},
		"label at max length"
	)
	_check_supply_override(
		"{\"mana\": {\"amount\": 50, \"label\": \"AZURE MANA\"}, \"metadata\": {\"version\": 1}}",
		"mana",
		{"amount": 50, "label": "AZURE MANA"},
		"unknown top-level key ignored"
	)


# --- File loader: missing, malformed, oversized, valid ----------------------


func _test_files() -> void:
	for path: String in ["", "res://data/depth/__missing__.json"]:
		_check(_same_enemy_catalog(CombatCatalog.load_enemies(path), EXPECTED_ENEMIES), "missing enemy file defaults: '%s'" % path)
		_check(_same_supply_catalog(CombatCatalog.load_supplies(path), EXPECTED_SUPPLIES), "missing supply file defaults: '%s'" % path)

	_check(_same_enemy_catalog(CombatCatalog.load_enemies(), EXPECTED_ENEMIES), "default enemy loader matches spec")
	_check(_same_supply_catalog(CombatCatalog.load_supplies(), EXPECTED_SUPPLIES), "default supply loader matches spec")

	var paths: Array[String] = [
		"user://combat_catalog_bad.json",
		"user://combat_catalog_empty.json",
		"user://combat_catalog_oversize.json",
		"user://combat_catalog_good_enemies.json",
		"user://combat_catalog_good_supplies.json",
	]
	_cleanup(paths)

	var bad := paths[0]
	_check(_write_file(bad, "{not json"), "write malformed file")
	_check(_same_enemy_catalog(CombatCatalog.load_enemies(bad), EXPECTED_ENEMIES), "malformed enemy file defaults")
	_check(_same_supply_catalog(CombatCatalog.load_supplies(bad), EXPECTED_SUPPLIES), "malformed supply file defaults")

	var empty := paths[1]
	_check(_write_file(empty, ""), "write empty file")
	_check(_same_enemy_catalog(CombatCatalog.load_enemies(empty), EXPECTED_ENEMIES), "empty enemy file defaults")
	_check(_same_supply_catalog(CombatCatalog.load_supplies(empty), EXPECTED_SUPPLIES), "empty supply file defaults")

	var oversize := paths[2]
	_check(_write_file(oversize, "{" + " ".repeat(CombatCatalog.MAX_FILE_BYTES) + "}"), "write oversized file")
	_check(_same_enemy_catalog(CombatCatalog.load_enemies(oversize), EXPECTED_ENEMIES), "oversized enemy file defaults")
	_check(_same_supply_catalog(CombatCatalog.load_supplies(oversize), EXPECTED_SUPPLIES), "oversized supply file defaults")

	var good_enemies := paths[3]
	_check(
		_write_file(good_enemies, JSON.stringify({"shrieker": {"hp": 70, "role": "rushdown", "armored": false}})),
		"write valid enemy file"
	)
	var loaded_enemies := CombatCatalog.load_enemies(good_enemies)
	_check(_same_enemy_entry(loaded_enemies, "shrieker", {"hp": 70, "role": "rushdown", "armored": false}), "valid enemy file override loaded")
	_check(_same_enemy_entry(loaded_enemies, "stalker", EXPECTED_ENEMIES["stalker"]), "valid enemy file keeps defaults for absent kinds")

	var good_supplies := paths[4]
	_check(
		_write_file(good_supplies, JSON.stringify({"flask": {"amount": 2, "label": "ALCHEMICAL FLASK"}})),
		"write valid supply file"
	)
	var loaded_supplies := CombatCatalog.load_supplies(good_supplies)
	_check(_same_supply_entry(loaded_supplies, "flask", {"amount": 2, "label": "ALCHEMICAL FLASK"}), "valid supply file override loaded")
	_check(_same_supply_entry(loaded_supplies, "mana", EXPECTED_SUPPLIES["mana"]), "valid supply file keeps defaults for absent kinds")

	# A valid enemy file is not a valid supply catalog, and vice versa.
	_check(_same_supply_catalog(CombatCatalog.load_supplies(good_enemies), EXPECTED_SUPPLIES), "enemy file does not populate supplies")
	_check(_same_enemy_catalog(CombatCatalog.load_enemies(good_supplies), EXPECTED_ENEMIES), "supply file does not populate enemies")

	_cleanup(paths)


func _write_file(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true


func _cleanup(paths: Array[String]) -> void:
	for path: String in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# --- Cache reset ------------------------------------------------------------


func _test_cache_reset() -> void:
	CombatCatalog.clear_cache()
	_check(CombatCatalog.enemy("ash_sentinel") == EXPECTED_ENEMIES["ash_sentinel"], "enemy reloads after clear_cache")
	_check(CombatCatalog.supply("green") == EXPECTED_SUPPLIES["green"], "supply reloads after clear_cache")
	CombatCatalog.clear_cache()
	_check(CombatCatalog.enemy("warden").is_empty(), "unknown id still empty after clear_cache")
	_check(CombatCatalog.supply("health").is_empty(), "unknown supply still empty after clear_cache")
	_check(CombatCatalog.enemy("executioner") == EXPECTED_ENEMIES["executioner"], "cache repopulates cleanly")
