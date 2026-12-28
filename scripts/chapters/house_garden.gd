extends RefCounted

## CHAPTER XII — THE HOUSE OF YESTERDAY (EAST WING: THE CONSERVATORY)
##
## A vaulted glasshouse conservatory bridging two eras toggled at will by the
## parent via `st.yesterday`:
##   · Yesterday (`st.yesterday == true`): intact gilded-iron glasshouse bathed
##     in warm sunset rays, blooming rose parterres, flowing mirror fountain,
##     intact potting bench, unbroken upper sunset catwalk, and sealed vault.
##   · Today (`st.yesterday == false`): burnt moonlit ruin with shattered dome
##     glass, silver moonbeams, ash-choked fountain, collapsed gallery bridge,
##     fallen trusses, and a fire-blown breach into the north-west vault.
##
## Footprint: x = 14..54, z = -16..16, floor y = 0. West threshold x = 14,
## z = -3..3 (y = 0..4.2) stays open to the hub. All solid bodies remain
## strictly inside x = 14..54, z = -16..16.
##
## Traversal puzzle ("plant in past, climb in present"):
##   1. In Yesterday, take the Ironwood Cutting from the South Potting Bench
##      (`st.garden_has_seed = true`).
##   2. In Yesterday, plant the cutting in the Cistern Loam Bed
##      (`st.garden_planted = true`). A tender sapling takes root.
##   3. Shift to Today: a century of growth turns the sapling into a colossal
##      fire-hardened Ancient Ironwood whose sweeping bough bridges from y = 0
##      up to the South-East Gallery Landing (y = 4.2).
##   4. Climb the Ironwood bough to the South-East Landing (safe in both eras),
##      shift back to Yesterday to restore the collapsed center sunset bridge,
##      cross to the North-East Sanctuary, and claim the Living Key
##      (`st.garden_done = true`).
##
## Physical shortcut & secret:
##   · Shortcut (`st.garden_shortcut`): counterweight winch on the North-East
##     Sanctuary drops the permanent North Service Stair (y = 4.2 -> 0.0),
##     creating a bidirectional era-independent route back to the west hub.
##   · Secret (`st.garden_secret`): in Today, step through the fire-breached
##     north brick wall into the Cold-Frame Vault; shift to Yesterday inside
##     to materialize the Gardener's Keepsake chest.
##
## Persistent state uses `garden_` prefixes with JSON-safe defaults.
## Runtime node references live in `root` metadata under META_KEY with no
## reference cycles.

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Visuals = preload("res://scripts/visuals.gd")

const META_KEY := &"house_garden"

# Strict footprint boundaries (all StaticBody3D colliders stay inside).
const X_MIN := 14.0
const X_MAX := 54.0
const Z_MIN := -16.0
const Z_MAX := 16.0
const FLOOR_Y := 0.0
const GALLERY_Y := 4.2
const EAVE_Y := 7.6
const CROWN_Y := 11.4

# Key landmarks & interaction positions
const RETURN_GUIDE := Vector3(15.5, 0.0, 0.0)
const ALMANAC_POS := Vector3(18.5, 0.0, 4.8)
const SEED_POS := Vector3(24.0, 0.0, 12.2)
const PLANTER_POS := Vector3(31.6, 0.0, 10.6)
const PLANTER_CENTER := Vector3(35.0, 0.0, 11.0)
const TREE_BASE_POS := Vector3(32.8, 0.0, 7.6)
const TREE_TOP_POS := Vector3(44.0, GALLERY_Y, 7.6)
const SE_LANDING_POS := Vector3(46.5, GALLERY_Y, 7.6)
const KEY_POS := Vector3(49.5, GALLERY_Y, -7.5)
const SHORTCUT_POS := Vector3(44.8, GALLERY_Y, -12.0)
const SECRET_POS := Vector3(22.3, 0.0, -13.6)
const SECRET_SAFE_POS := Vector3(22.3, 0.0, -12.2)
const SECRET_BREACH_POS := Vector3(22.3, 0.0, -9.5)
const FOUNTAIN_POS := Vector3(29.0, 0.0, 0.0)
const Vessels = preload("res://scripts/vessels.gd")
const Small = preload("res://scripts/small_things.gd")
## The fountain, turned: how far from the middle and how high, from the outside in.
const BASIN: Array[Vector2] = [Vector2(2.30, 0), Vector2(2.30, .12), Vector2(2.16, .18), Vector2(2.10, .40), Vector2(2.24, .48), Vector2(2.30, .56),
	Vector2(2.28, .64), Vector2(2.18, .67), Vector2(2.04, .63), Vector2(2.00, .50), Vector2(1.96, .22), Vector2(0, .20)]
const STEM: Array[Vector2] = [Vector2(.62, .2), Vector2(.62, .56), Vector2(.48, .66), Vector2(.26, .84), Vector2(.20, 1.10), Vector2(.24, 1.30), Vector2(.36, 1.42), Vector2(.30, 1.50), Vector2(.22, 1.56), Vector2(0, 1.56)]
const DISH: Array[Vector2] = [Vector2(0, .0), Vector2(.30, .02), Vector2(.66, .10), Vector2(.96, .22), Vector2(1.04, .30), Vector2(.98, .31), Vector2(.88, .22), Vector2(.50, .11), Vector2(0, .08)]
const SPIRE: Array[Vector2] = [Vector2(.20, 0), Vector2(.12, .10), Vector2(.08, .34), Vector2(.13, .46), Vector2(.17, .62), Vector2(.12, .78), Vector2(.18, .88), Vector2(0, .88)]
const STUMP: Array[Vector2] = [Vector2(.62, .2), Vector2(.62, .56), Vector2(.48, .66), Vector2(.28, .82), Vector2(.17, .76), Vector2(0, .86)]
const FALLEN: Array[Vector2] = [Vector2(0, 0), Vector2(.24, .02), Vector2(.20, .30), Vector2(.24, .62), Vector2(.36, .74), Vector2(.30, .82), Vector2(.22, .90), Vector2(0, .90)]

# Palette — Sunset Conservatory (Yesterday) vs Moonlit Ruin (Today)
const SUNSET_GOLD := Color("ffb968")
const SUNSET_ROSE := Color("ff8c62")
const LEAF_GREEN := Color("3b7a4c")
const LIVING_EMERALD := Color("62f59a")
const MOON_SILVER := Color("88baff")
const MOON_ICE := Color("6892cc")
const ASH_EMBER := Color("ff6e38")
const CHAR_DARK := Color("2b2726")

# Player capsule sample offsets for exact destination collision checks in can_shift()
const SHIFT_SAMPLE_YS := [0.42, 0.62, 0.84, 1.06, 1.28, 1.46]
const SHIFT_SAMPLE_R := 0.33


# =============================================================================
# Public API
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	_ensure_defaults(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).queue_free()

	var holder := Node3D.new()
	holder.name = "HouseGardenConservatory"
	root.add_child(holder)

	var shared := _group(holder, "GardenShared")
	var past := _group(holder, "GardenYesterday")
	var past_sapling := _group(holder, "GardenYesterdaySapling")
	var today := _group(holder, "GardenToday")
	var today_tree := _group(holder, "GardenTodayIronwood")
	var shortcut_stowed := _group(holder, "GardenShortcutStowed")
	var shortcut_open := _group(holder, "GardenShortcutOpen")

	var m := _make_mats(game)
	var rt := {
		"holder": holder,
		"shared": shared,
		"past": past,
		"past_sapling": past_sapling,
		"today": today,
		"today_tree": today_tree,
		"shortcut_stowed": shortcut_stowed,
		"shortcut_open": shortcut_open,
		"mats": m,
		"time": 0.0,
		"past_particles": [],
		"today_particles": [],
		"past_lights": [],
		"today_lights": [],
	}
	root.set_meta(META_KEY, rt)

	_build_shell(shared, past, today, m)
	_build_dome_and_glass(shared, past, today, m, rt)
	_build_fountain_and_gardens(shared, past, today, m, rt)
	_build_almanac(shared, past, today, m)
	_build_potting_alcove(shared, past, today, m, rt)
	_build_planter_and_ironwood(shared, past, past_sapling, today, today_tree, m, rt)
	_build_east_gallery(shared, past, today, shortcut_stowed, shortcut_open, m, rt)
	_build_secret_vault(shared, past, today, m, rt)
	_build_atmosphere(past, today, m, rt)

	set_era(game, st)


static func set_era(game, st: Dictionary) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	var yesterday := bool(st.get("yesterday", false))
	var planted := bool(st.get("garden_planted", false))
	var has_seed := bool(st.get("garden_has_seed", false))
	var done := bool(st.get("garden_done", false))
	var shortcut := bool(st.get("garden_shortcut", false))
	var secret := bool(st.get("garden_secret", false))

	L.set_assembly_active(rt.past, yesterday, false)
	L.set_assembly_active(rt.past_sapling, yesterday and planted, false)
	L.set_assembly_active(rt.today, not yesterday, false)
	L.set_assembly_active(rt.today_tree, (not yesterday) and planted, false)
	L.set_assembly_active(rt.shortcut_stowed, not shortcut, false)
	L.set_assembly_active(rt.shortcut_open, shortcut, false)

	var seed_vis: Variant = rt.get("seed_visual")
	if is_instance_valid(seed_vis):
		(seed_vis as Node3D).visible = yesterday and (not has_seed) and (not planted)
	var seed_light: Variant = rt.get("seed_light")
	if is_instance_valid(seed_light):
		(seed_light as OmniLight3D).light_energy = 2.1 if (yesterday and not has_seed and not planted) else 0.0

	var key_vis: Variant = rt.get("key_visual")
	if is_instance_valid(key_vis):
		(key_vis as Node3D).visible = yesterday and (not done)
	var key_light: Variant = rt.get("key_light")
	if is_instance_valid(key_light):
		(key_light as OmniLight3D).light_energy = 3.2 if (yesterday and not done) else 0.35

	var secret_lid: Variant = rt.get("secret_lid")
	if is_instance_valid(secret_lid):
		(secret_lid as Node3D).rotation.x = -1.25 if secret else 0.0
	var secret_light: Variant = rt.get("secret_light")
	if is_instance_valid(secret_light):
		(secret_light as OmniLight3D).light_energy = 0.25 if secret else 2.4

	var latch_arm: Variant = rt.get("shortcut_latch_arm")
	if is_instance_valid(latch_arm):
		(latch_arm as Node3D).rotation.z = -0.75 if shortcut else 0.45
	var latch_light: Variant = rt.get("shortcut_light")
	if is_instance_valid(latch_light):
		(latch_light as OmniLight3D).light_color = LIVING_EMERALD if shortcut else SUNSET_GOLD

	for pnode: Variant in rt.past_particles:
		if is_instance_valid(pnode):
			(pnode as GPUParticles3D).emitting = yesterday
	for tnode: Variant in rt.today_particles:
		if is_instance_valid(tnode):
			(tnode as GPUParticles3D).emitting = not yesterday


static func can_shift(game, st: Dictionary) -> bool:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return true
	var rt := runtime(game)
	if rt.is_empty():
		return true
	var p: Vector3 = game.player.global_position
	if not _in_bounds(p, 0.35):
		return true

	# Called BEFORE st.yesterday flips: validate the destination era.
	var target_yesterday := not bool(st.get("yesterday", false))
	var planted := bool(st.get("garden_planted", false))
	var dest_groups: Array[Node3D] = []
	if target_yesterday:
		dest_groups.append(rt.past as Node3D)
		if planted:
			dest_groups.append(rt.past_sapling as Node3D)
	else:
		dest_groups.append(rt.today as Node3D)
		if planted:
			dest_groups.append(rt.today_tree as Node3D)

	for grp: Node3D in dest_groups:
		if is_instance_valid(grp) and _capsule_hits_group(p, grp):
			return false
	return true


static func step(game, st: Dictionary, delta: float) -> void:
	if game == null or not is_instance_valid(game.level_root):
		return
	var rt := runtime(game)
	if rt.is_empty():
		return

	var dt := clampf(delta, 0.0, 0.1)
	var t := float(rt.time) + dt
	rt.time = t

	var yesterday := bool(st.get("yesterday", false))
	var done := bool(st.get("garden_done", false))
	var has_seed := bool(st.get("garden_has_seed", false))
	var planted := bool(st.get("garden_planted", false))

	var seed_vis: Variant = rt.get("seed_visual")
	if yesterday and not has_seed and not planted and is_instance_valid(seed_vis):
		var sv := seed_vis as Node3D
		sv.position.y = 1.18 + sin(t * 2.4) * 0.055
		sv.rotation.y = t * 0.85

	var key_vis: Variant = rt.get("key_visual")
	if yesterday and not done and is_instance_valid(key_vis):
		var kv := key_vis as Node3D
		kv.position.y = 1.38 + sin(t * 2.1) * 0.08
		kv.rotation.y = t * 1.1

	var sapling: Variant = rt.get("sapling_crown")
	if yesterday and planted and is_instance_valid(sapling):
		var sc := sapling as Node3D
		sc.rotation.z = sin(t * 1.7) * 0.045
		sc.rotation.x = cos(t * 1.3) * 0.035

	var vein_mat: Variant = (rt.mats as Dictionary).get("ironwood_vein")
	if not yesterday and planted and vein_mat is StandardMaterial3D:
		(vein_mat as StandardMaterial3D).emission_energy_multiplier = 1.45 + sin(t * 2.2) * 0.35

	var pulse := 0.92 + 0.08 * sin(t * 1.8)
	if yesterday:
		for item: Variant in rt.past_lights:
			if item is Dictionary and is_instance_valid(item.get("light")):
				(item.light as OmniLight3D).light_energy = float(item.base) * pulse
	else:
		var ember_flicker := 0.86 + 0.14 * sin(t * 5.3) * cos(t * 3.1)
		for item: Variant in rt.today_lights:
			if item is Dictionary and is_instance_valid(item.get("light")):
				(item.light as OmniLight3D).light_energy = float(item.base) * ember_flicker


static func interact(game, use := false) -> String:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return ""
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var p: Vector3 = game.player.global_position
	if not _in_bounds(p, 0.8):
		return ""

	var st: Dictionary = game._state()
	var yesterday := bool(st.get("yesterday", false))
	var has_seed := bool(st.get("garden_has_seed", false))
	var planted := bool(st.get("garden_planted", false))
	var done := bool(st.get("garden_done", false))
	var shortcut := bool(st.get("garden_shortcut", false))
	var secret := bool(st.get("garden_secret", false))

	# 1. Living Key Shrine — North-East Sanctuary (y = 4.2)
	if not done and p.y > GALLERY_Y - 1.2 and _flat_dist(p, KEY_POS) < 2.8:
		if not yesterday:
			if use:
				_sound(game, "hit", KEY_POS, 0.65)
				_msg(game, "SCORCHED SHRINE  ·  SHIFT TO YESTERDAY FOR THE LIVING KEY", 3.4)
			return "SCORCHED SHRINE  ·  SHIFT TO YESTERDAY"
		if use:
			_claim_living_key(game, st)
		return "[ E ] CLAIM THE LIVING KEY"

	# 2. North Service Stair Counterweight Winch — North-East Sanctuary (y = 4.2)
	if not shortcut and p.y > GALLERY_Y - 1.2 and _flat_dist(p, SHORTCUT_POS) < 2.7:
		if use:
			_release_shortcut(game, st)
		return "[ E ] RELEASE THE NORTH SERVICE STAIR"

	# 3. South Potting Bench — Ironwood Cutting (y = 0)
	if not has_seed and not planted and p.y < 2.0 and _flat_dist(p, SEED_POS) < 2.8:
		if not yesterday:
			if use:
				_sound(game, "rubble", SEED_POS, 0.85)
				_msg(game, "CHARRED SEED CASE  ·  SHIFT TO YESTERDAY TO TAKE THE CUTTING", 3.4)
			return "CHARRED SEED CASE  ·  SHIFT TO YESTERDAY"
		if use:
			_take_seed(game, st)
		return "[ E ] TAKE THE IRONWOOD CUTTING"

	# 4. Cistern Loam Bed — Plant the Ironwood Cutting (y = 0)
	if not planted and p.y < 2.0 and _flat_dist(p, PLANTER_POS) < 3.0:
		if not yesterday:
			if use:
				_sound(game, "hit", PLANTER_CENTER, 0.72)
				_msg(game, "CRACKED DRY CISTERN  ·  PLANT THE CUTTING IN YESTERDAY", 3.4)
			return "DRY CISTERN BED  ·  PLANT IN YESTERDAY"
		if not has_seed:
			if use:
				_sound(game, "step", PLANTER_CENTER, 0.9)
				_msg(game, "RICH LOAM BED  ·  FIND AN IRONWOOD CUTTING ON THE SOUTH POTTING BENCH", 3.4)
			return "DEEP LOAM BED  ·  NEEDS AN IRONWOOD CUTTING"
		if use:
			_plant_seed(game, st)
		return "[ E ] PLANT THE IRONWOOD CUTTING"

	# 5. Gardener's Cold-Frame Vault — Secret Keepsake (y = 0, z < -10)
	if not secret and p.y < 2.0 and p.z < -10.0 and _flat_dist(p, SECRET_POS) < 2.6:
		if not yesterday:
			if use:
				_sound(game, "hit", SECRET_POS, 0.7)
				_msg(game, "SCORCHED VAULT CASE  ·  SHIFT TO YESTERDAY INSIDE THE VAULT", 3.5)
			return "SCORCHED VAULT CASE  ·  SHIFT TO YESTERDAY"
		if use:
			_claim_secret(game, st)
		return "[ E ] OPEN THE GARDENER'S KEEPSAKE"

	# 6. Botanist's Almanac Podium — Vestibule lore & hints (y = 0)
	if p.y < 2.0 and _flat_dist(p, ALMANAC_POS) < 2.4:
		if use:
			_read_almanac(game, st, yesterday)
		return "[ E ] READ THE BOTANIST'S ALMANAC"

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("garden_done", false)):
		return {"text": "LIVING KEY CLAIMED · RETURN WEST", "target": RETURN_GUIDE}
	var yesterday := bool(st.get("yesterday", false))
	var has_seed := bool(st.get("garden_has_seed", false))
	var planted := bool(st.get("garden_planted", false))
	if not has_seed and not planted:
		if yesterday:
			return {"text": "TAKE IRONWOOD CUTTING · POTTING BENCH", "target": SEED_POS}
		return {"text": "SHIFT TO YESTERDAY · POTTING BENCH", "target": SEED_POS}
	if has_seed and not planted:
		if yesterday:
			return {"text": "PLANT CUTTING IN THE CISTERN BED", "target": PLANTER_POS}
		return {"text": "SHIFT TO YESTERDAY · PLANT CUTTING", "target": PLANTER_POS}
	if not yesterday:
		return {"text": "CLIMB IRONWOOD TO EAST GALLERY", "target": SE_LANDING_POS}
	return {"text": "CROSS BRIDGE · CLAIM THE LIVING KEY", "target": KEY_POS}


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game.level_root):
		return {}
	if game.level_root.has_meta(META_KEY):
		var rt: Dictionary = game.level_root.get_meta(META_KEY)
		if is_instance_valid(rt.get("holder")):
			return rt
	return {}


# =============================================================================
# State & Interactions
# =============================================================================

static func _ensure_defaults(st: Dictionary) -> void:
	if not st.has("yesterday"):
		st["yesterday"] = false
	var defaults := {
		"garden_done": false,
		"garden_has_seed": false,
		"garden_planted": false,
		"garden_shortcut": false,
		"garden_secret": false,
		"garden_almanac_read": false,
	}
	for k: String in defaults:
		if not st.has(k):
			st[k] = defaults[k]


static func _take_seed(game, st: Dictionary) -> void:
	st["garden_has_seed"] = true
	set_era(game, st)
	_sound(game, "pickup", SEED_POS, 1.08)
	_msg(game, "IRONWOOD CUTTING TAKEN  ·  PLANT IT IN THE SOUTH-EAST CISTERN BED", 3.6)


static func _plant_seed(game, st: Dictionary) -> void:
	st["garden_planted"] = true
	set_era(game, st)
	_sound(game, "splash", PLANTER_CENTER, 0.92)
	_sound(game, "bell", PLANTER_CENTER, 1.35)
	_banner(game, "IRONWOOD PLANTED IN YESTERDAY", LIVING_EMERALD)
	if game.has_method("_story_event"):
		game._story_event(
			"garden_ironwood_planted",
			"THE IRONWOOD CUTTING",
			"I pressed the living sprig into the warm cistern loam. Even in a single sunset its pale roots drank deep. A hundred winters from now, fire will not break what grows here.",
			"PLANTED IN YESTERDAY  ·  SHIFT TO TODAY TO CLIMB THE GROWN TREE"
		)
	else:
		_msg(game, "IRONWOOD PLANTED  ·  SHIFT TO TODAY TO CLIMB ITS BOUGH", 3.8)


static func _claim_living_key(game, st: Dictionary) -> void:
	st["garden_done"] = true
	set_era(game, st)
	_sound(game, "bell", KEY_POS, 1.15)
	_sound(game, "pickup", KEY_POS, 0.96)
	_banner(game, "LIVING KEY OBTAINED", LIVING_EMERALD)
	if game.has_method("_story_event"):
		game._story_event(
			"garden_living_key",
			"THE LIVING KEY",
			"Warm sap still moves inside the brass filigree. The house kept one lock that only a living branch could turn — and hid it above the only stair it ever burned.",
			"LIVING KEY OBTAINED  ·  RELEASE THE NORTH STAIR OR RETURN WEST"
		)
	else:
		_msg(game, "LIVING KEY OBTAINED  ·  RETURN TO THE HOUSE", 3.8)


static func _release_shortcut(game, st: Dictionary) -> void:
	st["garden_shortcut"] = true
	set_era(game, st)
	_sound(game, "iron_release", SHORTCUT_POS, 0.94)
	_sound(game, "gate_grind", Vector3(38.5, 2.0, -12.2), 1.05)
	_banner(game, "NORTH SERVICE STAIR LOWERED", SUNSET_GOLD)
	_msg(game, "SHORTCUT OPEN  ·  NORTH SERVICE STAIR CONNECTS GALLERY TO FLOOR", 3.4)


static func _claim_secret(game, st: Dictionary) -> void:
	st["garden_secret"] = true
	set_era(game, st)
	_sound(game, "pickup", SECRET_POS, 1.0)
	_sound(game, "bell", SECRET_POS, 1.42)
	_banner(game, "GARDENER'S KEEPSAKE  ·  VITALITY RESTORED", SUNSET_GOLD)
	if game.has_method("_story_event"):
		game._story_event(
			"garden_secret_vault",
			"THE GARDENER'S KEEPSAKE",
			"Sealed behind the north brick trellis before the night of ash: a copper phial of heartwood cordial and a pressed rose leaf. 'When the wall cracks in the fire, step inside and remember the evening before.'",
			"SECRET FOUND  ·  HEALTH AND MANA RESTORED"
		)
	else:
		_msg(game, "SECRET: GARDENER'S KEEPSAKE  ·  HEALTH & MANA RESTORED", 3.8)
	preload("res://scripts/supplies.gd").restore(game, true, true)


static func _read_almanac(game, st: Dictionary, yesterday: bool) -> void:
	st["garden_almanac_read"] = true
	_sound(game, "pickup", ALMANAC_POS, 0.84)
	var body := (
		"ENTRY XIV: The Living Key rests in the East Conservatory above the rose window. The old wooden stair was taken down for repairs, and the north service stair stays latched from above. Yet an Ironwood cutting from the south potting bench, planted in the south-east cistern bed while the glass still holds the sunset, will grow iron-hard through a century of ash — strong enough to walk straight to the upper landing. And if the north brick wall ever cracks, step through the ruin before you turn back the hour."
	)
	if game.has_method("_story_event"):
		game._story_event(
			"garden_almanac",
			"THE BOTANIST'S ALMANAC",
			body,
			"ALMANAC READ  ·  PLANT IN YESTERDAY, CLIMB IN TODAY" if yesterday else "CHARRED COPPER PLATE  ·  PLANT IN YESTERDAY, CLIMB IN TODAY"
		)
	else:
		_msg(game, "ALMANAC: PLANT IRONWOOD IN YESTERDAY, CLIMB IN TODAY", 3.6)


# =============================================================================
# Materials
# =============================================================================

static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats

	var floor_stone: StandardMaterial3D = gm.floor.duplicate()
	floor_stone.albedo_color = Color("999488")
	floor_stone.roughness = 0.56

	var marble: StandardMaterial3D = gm.stone.duplicate()
	marble.albedo_color = Color("dfd6c7")
	marble.roughness = 0.42

	var marble_gold: StandardMaterial3D = gm.stone.duplicate()
	marble_gold.albedo_color = Color("e8d2ab")
	marble_gold.roughness = 0.36
	marble_gold.metallic = 0.12

	var warm_brick: StandardMaterial3D = gm.clay.duplicate()
	warm_brick.albedo_color = Color("9c5d47")
	warm_brick.roughness = 0.76

	var char_stone: StandardMaterial3D = gm.basalt.duplicate()
	char_stone.albedo_color = Color("625e60")
	char_stone.roughness = 0.84

	var burnt_paving: StandardMaterial3D = gm.stone.duplicate()
	burnt_paving.albedo_color = Color("77726f")
	burnt_paving.roughness = 0.8

	var char_wood: StandardMaterial3D = gm.timber.duplicate()
	char_wood.albedo_color = CHAR_DARK
	char_wood.roughness = 0.92

	var loam_wet := StandardMaterial3D.new()
	loam_wet.albedo_color = Color("3c281b")
	loam_wet.roughness = 0.94

	var ash_bed := StandardMaterial3D.new()
	ash_bed.albedo_color = Color("525055")
	ash_bed.roughness = 0.96

	var glass_sunset := StandardMaterial3D.new()
	glass_sunset.albedo_color = Color(0.98, 0.76, 0.45, 0.28)
	glass_sunset.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_sunset.roughness = 0.08
	glass_sunset.metallic = 0.16
	glass_sunset.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_sunset.emission_enabled = true
	glass_sunset.emission = Color("ffae58")
	glass_sunset.emission_energy_multiplier = 0.42

	var glass_emerald := StandardMaterial3D.new()
	glass_emerald.albedo_color = Color(0.32, 0.78, 0.56, 0.36)
	glass_emerald.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_emerald.roughness = 0.10
	glass_emerald.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_emerald.emission_enabled = true
	glass_emerald.emission = Color("46b87a")
	glass_emerald.emission_energy_multiplier = 0.48

	var glass_rose := StandardMaterial3D.new()
	glass_rose.albedo_color = Color(0.95, 0.42, 0.38, 0.42)
	glass_rose.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_rose.roughness = 0.10
	glass_rose.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_rose.emission_enabled = true
	glass_rose.emission = Color("f0624c")
	glass_rose.emission_energy_multiplier = 0.52

	var glass_moon := StandardMaterial3D.new()
	glass_moon.albedo_color = Color(0.45, 0.62, 0.85, 0.24)
	glass_moon.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_moon.roughness = 0.14
	glass_moon.metallic = 0.22
	glass_moon.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_moon.emission_enabled = true
	glass_moon.emission = Color("3a5d96")
	glass_moon.emission_energy_multiplier = 0.32

	var foliage := StandardMaterial3D.new()
	foliage.albedo_color = LEAF_GREEN
	foliage.roughness = 0.76
	foliage.cull_mode = BaseMaterial3D.CULL_DISABLED

	var foliage_bright := StandardMaterial3D.new()
	foliage_bright.albedo_color = Color("52a85f")
	foliage_bright.roughness = 0.68
	foliage_bright.cull_mode = BaseMaterial3D.CULL_DISABLED

	var rose_bloom := StandardMaterial3D.new()
	rose_bloom.albedo_color = Color("d84654")
	rose_bloom.roughness = 0.55
	rose_bloom.emission_enabled = true
	rose_bloom.emission = Color("8f2030")
	rose_bloom.emission_energy_multiplier = 0.35

	var gold_bloom := StandardMaterial3D.new()
	gold_bloom.albedo_color = Color("f5b942")
	gold_bloom.roughness = 0.52
	gold_bloom.emission_enabled = true
	gold_bloom.emission = Color("c98222")
	gold_bloom.emission_energy_multiplier = 0.35

	var ironwood_bark: StandardMaterial3D = gm.timber.duplicate()
	ironwood_bark.albedo_color = Color("4a3b34")
	ironwood_bark.metallic = 0.24
	ironwood_bark.roughness = 0.74

	var ironwood_vein := StandardMaterial3D.new()
	ironwood_vein.albedo_color = LIVING_EMERALD
	ironwood_vein.emission_enabled = true
	ironwood_vein.emission = LIVING_EMERALD
	ironwood_vein.emission_energy_multiplier = 1.65

	var sunset_glow := StandardMaterial3D.new()
	sunset_glow.albedo_color = SUNSET_GOLD
	sunset_glow.emission_enabled = true
	sunset_glow.emission = SUNSET_GOLD
	sunset_glow.emission_energy_multiplier = 2.1

	var moon_glow := StandardMaterial3D.new()
	moon_glow.albedo_color = MOON_SILVER
	moon_glow.emission_enabled = true
	moon_glow.emission = MOON_SILVER
	moon_glow.emission_energy_multiplier = 1.6

	var water_mat: Material = null
	if gm.get("water") is Material:
		water_mat = (gm.water as Material).duplicate()
	else:
		water_mat = glass_emerald

	return {
		"floor_stone": floor_stone,
		"marble": marble,
		"marble_gold": marble_gold,
		"warm_brick": warm_brick,
		"burnt_paving": burnt_paving,
		"char_stone": char_stone,
		"char_wood": char_wood,
		"loam_wet": loam_wet,
		"ash_bed": ash_bed,
		"glass_sunset": glass_sunset,
		"glass_emerald": glass_emerald,
		"glass_rose": glass_rose,
		"glass_moon": glass_moon,
		"foliage": foliage,
		"foliage_bright": foliage_bright,
		"rose_bloom": rose_bloom,
		"gold_bloom": gold_bloom,
		"ironwood_bark": ironwood_bark,
		"ironwood_vein": ironwood_vein,
		"sunset_glow": sunset_glow,
		"moon_glow": moon_glow,
		"water": water_mat,
		"stone": gm.stone,
		"dark": gm.dark,
		"basalt": gm.basalt,
		"timber": gm.timber,
		"iron": gm.iron,
		"brass": gm.brass,
		"copper": gm.copper,
		"ember": gm.ember,
		"cinder": gm.cinder,
	}


# =============================================================================
# Builders — Shell, Walls & Open West Threshold (x = 14, z = -3..3)
# =============================================================================

static func _build_shell(shared: Node3D, past: Node3D, today: Node3D, m: Dictionary) -> void:
	# Main floor slab strictly covering x = 14..54, z = -16..16, top y = 0.0
	L.slab(shared, "garden_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, Z_MAX - Z_MIN), FLOOR_Y, m.floor_stone, 0.7)

	# Decorative inlaid floor runners along the main conservatory axes
	L.box(past, "walkway_main_past", Vector3(31.0, 0.015, 0.0), Vector3(30.0, 0.03, 3.8), m.marble_gold, false)
	L.box(past, "walkway_cross_past", Vector3(29.0, 0.015, 0.0), Vector3(3.8, 0.03, 24.0), m.marble_gold, false)
	L.box(today, "walkway_main_today", Vector3(31.0, 0.012, 0.0), Vector3(30.0, 0.025, 3.8), m.burnt_paving, false)

	# West perimeter wall (x = 14.0..14.6) with open threshold at z = -3..3, y = 0..4.2
	var wx := X_MIN + 0.3
	L.box(shared, "wall_west_north", Vector3(wx, EAVE_Y * 0.5, -9.5), Vector3(0.6, EAVE_Y, 13.0), m.dark, true)
	L.box(shared, "wall_west_south", Vector3(wx, EAVE_Y * 0.5, 9.5), Vector3(0.6, EAVE_Y, 13.0), m.dark, true)
	L.box(shared, "wall_west_header", Vector3(wx, 5.9, 0.0), Vector3(0.6, 3.4, 6.0), m.dark, true)

	# Conservatory threshold arch trim (stays inside x >= 14.05, clear of z = -3..3)
	for sz: float in [-3.15, 3.15]:
		L.box(shared, "threshold_jamb", Vector3(X_MIN + 0.65, 2.2, sz), Vector3(0.42, 4.4, 0.28), m.iron, false)
		L.box(shared, "threshold_cap", Vector3(X_MIN + 0.65, 4.3, sz), Vector3(0.54, 0.24, 0.42), m.brass, false)
	L.box(shared, "threshold_lintel", Vector3(X_MIN + 0.65, 4.3, 0.0), Vector3(0.36, 0.22, 6.6), m.brass, false)
	_sign(past, Vector3(X_MIN + 0.85, 4.95, 0.0), "THE CONSERVATORY  ·  YESTERDAY", SUNSET_GOLD, PI * 0.5)
	_sign(today, Vector3(X_MIN + 0.85, 4.95, 0.0), "THE CONSERVATORY  ·  ASH & MOON", MOON_SILVER, PI * 0.5)

	# North & South glasshouse curtain walls (solid boundary inside z = ±15.4..±16.0)
	var span_x := (X_MAX - 0.6) - (X_MIN + 0.6)
	var mid_x := (X_MIN + X_MAX) * 0.5
	for side: float in [-1.0, 1.0]:
		var wz := side * (Z_MAX - 0.3)
		var tag := "north" if side < 0.0 else "south"
		# Low stone plinth (solid) + invisible upper glazing collider
		L.box(shared, "wall_%s_plinth" % tag, Vector3(mid_x, 1.1, wz), Vector3(span_x, 2.2, 0.6), m.stone, true)
		_invisible_collider(shared, "wall_%s_glass_col" % tag, Vector3(mid_x, 4.9, wz), Vector3(span_x, 5.4, 0.5))
		L.box(shared, "wall_%s_cornice" % tag, Vector3(mid_x, EAVE_Y, wz), Vector3(span_x + 0.2, 0.38, 0.6), m.iron, false)

		# Glass bays along the north/south walls
		for i in 6:
			var bx := 17.8 + float(i) * 6.4
			var in_z := side * (Z_MAX - 0.55)
			L.box(shared, "mullion_%s_%d" % [tag, i], Vector3(bx - 3.2, 4.85, in_z), Vector3(0.24, 5.5, 0.32), m.iron, false)
			L.box(past, "pane_%s_past_%d" % [tag, i], Vector3(bx, 4.85, in_z), Vector3(6.1, 5.1, 0.08), m.glass_sunset, false)
			L.box(past, "transom_%s_past_%d" % [tag, i], Vector3(bx, 6.8, in_z), Vector3(6.1, 0.8, 0.1), m.glass_emerald if i % 2 == 0 else m.glass_rose, false)
			# Today: alternate broken openings and jagged dark moonlit glass
			if i % 2 == 0:
				L.box(today, "pane_%s_today_%d" % [tag, i], Vector3(bx - 1.4, 3.6, in_z), Vector3(2.4, 2.5, 0.08), m.glass_moon, false)
			else:
				L.box(today, "pane_%s_today_%d" % [tag, i], Vector3(bx + 1.1, 5.6, in_z), Vector3(2.8, 2.2, 0.08), m.glass_moon, false)

	# East apse wall (x = 53.4..54.0, full height to vault crown)
	var ex := X_MAX - 0.3
	L.box(shared, "wall_east_lower", Vector3(ex, 2.2, 0.0), Vector3(0.6, 4.4, 32.0), m.dark, true)
	L.box(shared, "wall_east_north", Vector3(ex, 6.4, -10.5), Vector3(0.6, 4.2, 11.0), m.dark, true)
	L.box(shared, "wall_east_south", Vector3(ex, 6.4, 10.5), Vector3(0.6, 4.2, 11.0), m.dark, true)
	_invisible_collider(shared, "wall_east_rose_col", Vector3(ex, 7.6, 0.0), Vector3(0.5, 6.6, 10.0))
	L.box(shared, "wall_east_gable", Vector3(ex, 10.4, 0.0), Vector3(0.6, 1.8, 30.0), m.dark, false)

	# Grand East Rose Window above the East Gallery (x = 53.35, y = 7.4, z = 0)
	_build_rose_window(shared, past, today, m, Vector3(X_MAX - 0.65, 7.4, 0.0))


static func _build_rose_window(shared: Node3D, past: Node3D, today: Node3D, m: Dictionary, center: Vector3) -> void:
	for i in 12:
		var ang := TAU * float(i) / 12.0
		var spoke := L.box(shared, "rose_spoke_%d" % i, center + Vector3(0.0, cos(ang) * 1.4, sin(ang) * 1.4), Vector3(0.10, 2.8, 0.1), m.brass, false)
		spoke.rotation.x = ang
		var past_mat: Material = m.glass_sunset if i % 3 == 0 else (m.glass_rose if i % 3 == 1 else m.glass_emerald)
		var pane_p := L.box(past, "rose_pane_p_%d" % i, center + Vector3(0.04, cos(ang) * 1.75, sin(ang) * 1.75), Vector3(0.07, 1.35, 0.72), past_mat, false)
		pane_p.rotation.x = ang
		if i % 3 != 1:
			var pane_t := L.box(today, "rose_pane_t_%d" % i, center + Vector3(0.04, cos(ang) * 1.65, sin(ang) * 1.65), Vector3(0.07, 1.0, 0.55), m.glass_moon, false)
			pane_t.rotation.x = ang
	L.cylinder(past, "rose_oculus_p", center, 0.68, 0.16, m.sunset_glow, false, 16).rotation.z = PI * 0.5
	L.cylinder(today, "rose_oculus_t", center, 0.64, 0.14, m.moon_glow, false, 16).rotation.z = PI * 0.5


# =============================================================================
# Builders — Ribbed Glasshouse Vault & Central Octagonal Cupola
# =============================================================================

static func _build_dome_and_glass(shared: Node3D, past: Node3D, today: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# 7 transverse arched wrought-iron conservatory ribs across z = -15.4..15.4
	var rib_xs := [17.5, 23.0, 28.5, 34.0, 39.5, 45.0, 50.5]
	for idx in rib_xs.size():
		var rx: float = rib_xs[idx]
		for side: float in [-1.0, 1.0]:
			# Outer pier column along wall
			L.cylinder(shared, "rib_col_%d_%d" % [idx, int(side)], Vector3(rx, EAVE_Y * 0.5, side * 14.9), 0.24, EAVE_Y, m.iron, false, 10)
			# Lower sloped arch segment (z = ±15.2 -> ±8.2, y = 7.6 -> 10.3)
			var seg1 := L.box(shared, "rib_lo_%d_%d" % [idx, int(side)], Vector3(rx, 8.95, side * 11.7), Vector3(0.28, 0.28, 7.6), m.iron, false)
			seg1.rotation.x = side * 0.37
			# Upper sloped arch segment (z = ±8.2 -> 0.0, y = 10.3 -> 11.35)
			var seg2 := L.box(shared, "rib_hi_%d_%d" % [idx, int(side)], Vector3(rx, 10.82, side * 4.1), Vector3(0.26, 0.24, 8.4), m.iron, false)
			seg2.rotation.x = side * 0.13
			# Brass filigree bracket
			L.box(past, "rib_brass_%d_%d" % [idx, int(side)], Vector3(rx, 7.3, side * 14.3), Vector3(0.16, 0.75, 1.1), m.brass, false)

			# Roof glass bays (Yesterday intact golden glass; Today partially shattered)
			if idx < rib_xs.size() - 1:
				var bay_x := rx + 2.75
				var p1 := L.box(past, "roof_lo_p_%d_%d" % [idx, int(side)], Vector3(bay_x, 9.05, side * 11.7), Vector3(5.3, 0.06, 7.4), m.glass_sunset, false)
				p1.rotation.x = side * 0.37
				var p2 := L.box(past, "roof_hi_p_%d_%d" % [idx, int(side)], Vector3(bay_x, 10.92, side * 4.1), Vector3(5.3, 0.06, 8.2), m.glass_sunset, false)
				p2.rotation.x = side * 0.13
				if (idx + int(side > 0.0)) % 2 == 0:
					var t1 := L.box(today, "roof_lo_t_%d_%d" % [idx, int(side)], Vector3(bay_x, 9.05, side * 11.7), Vector3(4.1, 0.06, 5.2), m.glass_moon, false)
					t1.rotation.x = side * 0.37

	# Longitudinal ridge spine & purlins
	L.box(shared, "roof_ridge", Vector3(34.0, CROWN_Y, 0.0), Vector3(39.0, 0.30, 0.36), m.iron, false)
	for pz: float in [-8.2, 8.2]:
		L.box(shared, "roof_purlin", Vector3(34.0, 10.35, pz), Vector3(39.0, 0.22, 0.24), m.iron, false)

	# Central Octagonal Glass Lantern Cupola above the Mirror Fountain (x = 29.0, z = 0.0)
	var cup := Vector3(FOUNTAIN_POS.x, 11.4, 0.0)
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var next_ang := TAU * float(i + 1) / 8.0
		var mid_ang := (ang + next_ang) * 0.5
		var p_post := cup + Vector3(cos(ang) * 4.2, 1.35, sin(ang) * 4.2)
		L.cylinder(shared, "cupola_post_%d" % i, p_post, 0.16, 2.7, m.brass, false, 8)
		var rib := L.box(shared, "cupola_rib_%d" % i, cup + Vector3(cos(ang) * 2.1, 3.3, sin(ang) * 2.1), Vector3(4.5, 0.18, 0.18), m.iron, false)
		rib.rotation.y = -ang
		rib.rotation.z = -0.32
		# Cupola glass drum walls
		var face := cup + Vector3(cos(mid_ang) * 3.95, 1.35, sin(mid_ang) * 3.95)
		var pane_p := L.box(past, "cupola_glass_p_%d" % i, face, Vector3(0.08, 2.4, 3.1), m.glass_sunset if i % 2 == 0 else m.glass_emerald, false)
		pane_p.rotation.y = -mid_ang
		if i % 3 == 0:
			var pane_t := L.box(today, "cupola_glass_t_%d" % i, face, Vector3(0.08, 1.8, 2.2), m.glass_moon, false)
			pane_t.rotation.y = -mid_ang
	L.cylinder(past, "cupola_finial_p", cup + Vector3(0.0, 4.15, 0.0), 0.48, 1.1, m.brass, false, 12)
	L.cylinder(past, "cupola_crown_glow", cup + Vector3(0.0, 3.6, 0.0), 0.9, 0.25, m.sunset_glow, false, 12)

	# Hanging gilded chandelier (intact in Yesterday; fallen iron ring in Today)
	L.hanging_chain(past, cup + Vector3(0.0, 3.4, 0.0), Vector3(FOUNTAIN_POS.x, 7.2, 0.0), 0.06, m.brass)
	L.cylinder(past, "chandelier_ring", Vector3(FOUNTAIN_POS.x, 7.1, 0.0), 1.65, 0.16, m.brass, false, 16)
	for i in 6:
		var ang := TAU * float(i) / 6.0
		var lp := Vector3(FOUNTAIN_POS.x + cos(ang) * 1.55, 7.35, sin(ang) * 1.55)
		L.cylinder(past, "chandelier_lamp_%d" % i, lp, 0.12, 0.34, m.sunset_glow, false, 8)
	_track_light(rt.past_lights, _light(past, Vector3(FOUNTAIN_POS.x, 6.9, 0.0), SUNSET_GOLD, 4.4, 18.0), 4.4)
	_track_light(rt.today_lights, _light(today, Vector3(FOUNTAIN_POS.x, 8.2, 0.0), MOON_SILVER, 3.4, 20.0), 3.4)


# =============================================================================
# Builders — Central Mirror Fountain, Lush Parterres & Today's Ruins
# =============================================================================

static func _build_fountain_and_gardens(shared: Node3D, past: Node3D, today: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Shared stone basin with a rolled rim; it stops him like a full disc.
	var curb := L.cylinder(shared, "fountain_curb", FOUNTAIN_POS + Vector3(0.0, 0.28, 0.0), 2.25, 0.56, m.marble, true, 12)
	(curb.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).visible = false
	var one := Vector2.ONE
	Vessels._look(shared, "fountain_basin", Vessels.turned("house_basin", BASIN, one, 16), m.marble, FOUNTAIN_POS + Vector3.UP * .5)

	# Yesterday: a stem, a wide dish, and water running over its lip.
	# Not the blue of a healing font: this one is only to look at.
	var pool: ShaderMaterial = Vessels._shader("res://shaders/font_water.gdshader").duplicate()
	pool.set_shader_parameter("deep", Color("16242f"))
	pool.set_shader_parameter("light", Color("4c6474"))
	L.cylinder(past, "fountain_water", FOUNTAIN_POS + Vector3(0.0, 0.48, 0.0), 1.99, 0.05, pool, false, 24)
	Vessels._look(past, "fountain_pedestal", Vessels.turned("house_stem", STEM, one, 14), m.marble_gold, FOUNTAIN_POS + Vector3.UP * .5)
	Vessels._look(past, "fountain_bowl", Vessels.turned("house_dish", DISH, one, 18), m.brass, FOUNTAIN_POS + Vector3.UP * 2.0)
	L.cylinder(past, "fountain_dish_water", FOUNTAIN_POS + Vector3(0.0, 1.73, 0.0), 0.92, 0.03, m.water, false, 18)
	var falling := StandardMaterial3D.new()
	falling.albedo_color = Color(.95, .90, .82, .34)
	falling.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	falling.roughness = .15
	for i in 14:
		var out := Vector3(cos(TAU * i / 14.0), 0.0, sin(TAU * i / 14.0))
		L.cylinder(past, "fountain_fall", FOUNTAIN_POS + out * 1.03 + Vector3.UP * 1.12, 0.022, 1.24, falling, false, 6)
	Vessels._look(past, "fountain_spire", Vessels.turned("house_spire", SPIRE, one, 12), m.brass, FOUNTAIN_POS + Vector3.UP * 2.2)
	Small.ball(past, "fountain_pearl", FOUNTAIN_POS + Vector3(0.0, 2.72, 0.0), 0.16, m.sunset_glow)
	_track_light(rt.past_lights, _light(past, FOUNTAIN_POS + Vector3(0.0, 2.4, 0.0), SUNSET_ROSE, 2.2, 10.0), 2.2)

	# Today: ash drifted to the rim, the stem broken off, the dish face down against it.
	L.cylinder(today, "fountain_ash", FOUNTAIN_POS + Vector3(0.0, 0.40, 0.0), 1.99, 0.08, m.ash_bed, false, 20)
	Vessels._look(today, "fountain_drift", Vessels.heap(Vector3(2.6, .34, 2.2), 3), m.ash_bed, FOUNTAIN_POS + Vector3(-0.5, 0.57, 0.3))
	Vessels._look(today, "fountain_stump", Vessels.turned("house_stump", STUMP, one, 9), m.char_stone, FOUNTAIN_POS + Vector3.UP * .5)
	var fallen := Vessels._look(today, "fountain_toppled", Vessels.turned("house_fallen", FALLEN, one, 14), m.char_stone, FOUNTAIN_POS + Vector3(0.95, 0.66, -0.75))
	fallen.rotation = Vector3(PI * .5 - .06, 0.7, 0.0)
	var dish := Vessels._look(today, "fountain_fallen_dish", Vessels.turned("house_dish", DISH, one, 18), m.char_stone, FOUNTAIN_POS + Vector3(-1.1, 0.95, -1.15))
	dish.rotation = Vector3(-2.2, 0.75, 0.2)
	for at: Array in [[Vector3(-0.55, 0.70, 0.45), .34, 1], [Vector3(-0.95, 0.60, 0.15), .22, 2], [Vector3(-0.15, 0.62, 0.75), .20, 4], [Vector3(0.45, 0.47, 0.9), .16, 5]]:
		Vessels._look(today, "fountain_ember", Vessels.heap(Vector3(at[1], at[1] * .35, at[1] * .8), at[2]), m.ember, FOUNTAIN_POS + at[0])
	_track_light(rt.today_lights, _light(today, FOUNTAIN_POS + Vector3(0.0, 1.2, 0.0), ASH_EMBER, 1.2, 6.5), 1.2)

	# Botanical Parterre Beds (decorative lush rose hedges in Yesterday vs charred thorns in Today)
	var leaves: Array[Transform3D] = []
	var roses: Array[Transform3D] = []
	var golds: Array[Transform3D] = []
	var thorns: Array[Transform3D] = []
	var shards: Array[Transform3D] = []
	var bed_centers := [
		Vector3(23.2, 0.0, -4.8), Vector3(36.2, 0.0, -4.8),
		Vector3(23.2, 0.0, 4.8), Vector3(36.2, 0.0, 3.4),
	]
	for b_idx in bed_centers.size():
		var bc: Vector3 = bed_centers[b_idx]
		L.box(past, "parterre_curb_p_%d" % b_idx, bc + Vector3(0.0, 0.16, 0.0), Vector3(4.6, 0.32, 2.4), m.marble, false)
		L.box(past, "parterre_soil_p_%d" % b_idx, bc + Vector3(0.0, 0.30, 0.0), Vector3(4.2, 0.08, 2.0), m.loam_wet, false)
		L.box(today, "parterre_curb_t_%d" % b_idx, bc + Vector3(0.0, 0.14, 0.0), Vector3(4.6, 0.28, 2.4), m.char_stone, false)
		L.box(today, "parterre_ash_t_%d" % b_idx, bc + Vector3(0.0, 0.27, 0.0), Vector3(4.2, 0.06, 2.0), m.ash_bed, false)
		for k in 18:
			var ang := float(k) * 2.399 + float(b_idx) * 1.7
			var ox := sin(ang) * 1.85
			var oz := cos(ang * 1.3) * 0.78
			var h := 0.45 + absf(sin(ang * 2.1)) * 0.55
			var leaf_b := Basis.from_euler(Vector3(0.25 * sin(ang), ang, 0.35 * cos(ang)))
			leaves.append(Transform3D(leaf_b.scaled_local(Vector3(0.42, h, 0.38)), bc + Vector3(ox, 0.32 + h * 0.5, oz)))
			if k % 3 == 0:
				roses.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.18, 0.16, 0.18)), bc + Vector3(ox, 0.42 + h, oz)))
			elif k % 5 == 0:
				golds.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.16, 0.16, 0.16)), bc + Vector3(ox, 0.40 + h, oz)))
			var thorn_b := Basis.from_euler(Vector3(0.3 * sin(ang), ang * 1.5, 0.3 * cos(ang)))
			thorns.append(Transform3D(thorn_b.scaled_local(Vector3.ONE * (0.6 + h * 0.6)), bc + Vector3(ox, 0.28, oz)))

	# Hanging ivy drapes along the colonnade piers in Yesterday
	for rx: float in [23.0, 28.5, 34.0, 39.5]:
		for side: float in [-1.0, 1.0]:
			for j in 8:
				var y := 7.1 - float(j) * 0.42
				var pos := Vector3(rx + sin(float(j) * 1.2) * 0.25, y, side * 14.55)
				var b := Basis.from_euler(Vector3(0.2, float(j) * 0.7, side * 0.3))
				leaves.append(Transform3D(b.scaled_local(Vector3(0.32, 0.44, 0.14)), pos))

	# Scattered moonlit glass shards across the conservatory flagstones in Today
	for s in 32:
		var sx := 17.5 + fmod(float(s) * 4.73, 31.0)
		var sz := -11.5 + fmod(float(s) * 7.19, 23.0)
		var sb := Basis.from_euler(Vector3(0.0, float(s) * 1.13, 0.0))
		shards.append(Transform3D(sb.scaled_local(Vector3(0.32, 0.02, 0.18)), Vector3(sx, 0.02, sz)))

	const Foliage = preload("res://scripts/foliage.gd")
	L.instances(past, "garden_foliage", Foliage.crown(12), Foliage.material(Color("7d9a48"), Color("213a22")), leaves)
	var bloom := SphereMesh.new()
	bloom.radial_segments = 12
	bloom.rings = 5
	L.instances(past, "garden_roses", bloom, m.rose_bloom, roses)
	L.instances(past, "garden_golds", bloom, m.gold_bloom, golds)
	var brambles := L.instances(today, "garden_thorns", Foliage.snag(1, true), m.char_wood, thorns)
	brambles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	brambles.visibility_range_end = 34.0
	L.instances(today, "garden_glass_shards", BoxMesh.new(), m.glass_moon, shards)

	# Era-specific solid spatial obstacles (for real tactile contrast & can_shift testing):
	# Today: two fallen cupola stone-and-iron trusses resting off the main walk
	L.box(today, "fallen_truss_south", Vector3(30.5, 0.65, 5.8), Vector3(2.4, 1.3, 1.5), m.char_stone, true)
	L.box(today, "fallen_truss_north", Vector3(31.0, 0.65, -5.8), Vector3(2.4, 1.3, 1.5), m.char_stone, true)
	# Yesterday: two intact marble conservatory benches flanking the fountain
	L.box(past, "marble_bench_west", Vector3(25.2, 0.42, 0.0), Vector3(0.95, 0.84, 2.2), m.marble, true)
	L.box(past, "marble_bench_east", Vector3(33.2, 0.42, 0.0), Vector3(0.95, 0.84, 2.2), m.marble, true)


# =============================================================================
# Builders — Vestibule Botanist's Almanac
# =============================================================================

static func _build_almanac(shared: Node3D, past: Node3D, today: Node3D, m: Dictionary) -> void:
	L.cylinder(shared, "almanac_pedestal", ALMANAC_POS + Vector3(0.0, 0.55, 0.0), 0.36, 1.1, m.stone, true, 10)
	var desk_p := L.box(past, "almanac_book_past", ALMANAC_POS + Vector3(0.0, 1.16, 0.0), Vector3(0.68, 0.14, 0.52), m.timber, false)
	desk_p.rotation.z = 0.22
	L.box(past, "almanac_pages", ALMANAC_POS + Vector3(0.0, 1.24, 0.0), Vector3(0.54, 0.05, 0.42), m.marble, false).rotation.z = 0.22
	var desk_t := L.box(today, "almanac_plate_today", ALMANAC_POS + Vector3(0.0, 1.15, 0.0), Vector3(0.64, 0.08, 0.48), m.copper, false)
	desk_t.rotation.z = 0.22
	var alm_lbl := _sign(shared, ALMANAC_POS + Vector3(-0.41, 0.65, 0.0), "BOTANIST'S ALMANAC", SUNSET_GOLD, -PI * 0.5)
	alm_lbl.pixel_size = 0.0036
	Signs.board(alm_lbl, -PI * 0.5, m, {"mat": m.iron})


# =============================================================================
# Builders — South Potting Alcove & Ironwood Cutting
# =============================================================================

static func _build_potting_alcove(shared: Node3D, past: Node3D, today: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Side garden walls framing the South Potting Alcove (x = 19.5..28.5, z = 9.0..15.4)
	L.box(shared, "potting_wall_w", Vector3(19.5, 1.6, 12.2), Vector3(0.5, 3.2, 6.4), m.warm_brick, true)
	L.box(shared, "potting_wall_e", Vector3(28.5, 1.6, 12.2), Vector3(0.5, 3.2, 6.4), m.warm_brick, true)
	L.box(shared, "potting_lintel", Vector3(24.0, 3.1, 9.2), Vector3(9.0, 0.38, 0.5), m.iron, false)

	# Potting Bench at z = 14.0 (player stands safely at SEED_POS z = 12.2)
	L.box(past, "potting_bench_past", Vector3(24.0, 0.48, 14.0), Vector3(4.6, 0.96, 1.3), m.timber, true)
	L.box(past, "potting_top_past", Vector3(24.0, 0.99, 14.0), Vector3(4.8, 0.08, 1.45), m.marble, false)
	for ox: float in [-1.6, 1.6]:
		L.cylinder(past, "cloche_base", Vector3(24.0 + ox, 1.15, 14.0), 0.32, 0.24, m.brass, false, 10)
		L.cylinder(past, "cloche_glass", Vector3(24.0 + ox, 1.52, 14.0), 0.28, 0.56, m.glass_sunset, false, 12)

	# Ironwood Cutting inside central crystal bell jar (Yesterday)
	var seed_holder := Node3D.new()
	seed_holder.name = "IronwoodCuttingVisual"
	seed_holder.position = Vector3(24.0, 1.18, 14.0)
	past.add_child(seed_holder)
	L.cylinder(seed_holder, "cutting_stem", Vector3(0.0, 0.14, 0.0), 0.05, 0.44, m.ironwood_bark, false, 8)
	L.box(seed_holder, "cutting_leaf_l", Vector3(-0.14, 0.26, 0.0), Vector3(0.24, 0.14, 0.06), m.ironwood_vein, false).rotation.z = 0.55
	L.box(seed_holder, "cutting_leaf_r", Vector3(0.14, 0.30, 0.0), Vector3(0.24, 0.14, 0.06), m.ironwood_vein, false).rotation.z = -0.55
	L.cylinder(past, "cutting_belljar", Vector3(24.0, 1.42, 14.0), 0.38, 0.82, m.glass_emerald, false, 14)
	rt["seed_visual"] = seed_holder
	rt["seed_light"] = _light(past, Vector3(24.0, 1.9, 13.6), LIVING_EMERALD, 2.1, 7.5)
	var cut_lbl := _sign(past, Vector3(24.0, 0.62, 13.30), "IRONWOOD CUTTING", LIVING_EMERALD, PI)
	cut_lbl.pixel_size = 0.004
	Signs.board(cut_lbl, PI, m, {"mat": m.iron})

	# Today: charred wreckage of the potting bench
	L.box(today, "potting_bench_today", Vector3(24.0, 0.36, 14.0), Vector3(4.2, 0.72, 1.2), m.char_wood, true)
	L.box(today, "potting_ash_today", Vector3(24.0, 0.76, 14.0), Vector3(1.6, 0.10, 0.85), m.ash_bed, false)


# =============================================================================
# Builders — Cistern Loam Bed, Yesterday Sapling & Today Colossal Ironwood
# =============================================================================

static func _build_planter_and_ironwood(
	shared: Node3D,
	past: Node3D,
	past_sapling: Node3D,
	today: Node3D,
	today_tree: Node3D,
	m: Dictionary,
	rt: Dictionary
) -> void:
	# Shared low carved stone cistern planter box at (35.0, 0, 11.0), x = 33.2..36.8, z = 9.6..12.4
	var pc := PLANTER_CENTER
	L.box(shared, "cistern_curb_n", pc + Vector3(0.0, 0.25, -1.25), Vector3(3.6, 0.5, 0.3), m.marble, true)
	L.box(shared, "cistern_curb_s", pc + Vector3(0.0, 0.25, 1.25), Vector3(3.6, 0.5, 0.3), m.marble, true)
	L.box(shared, "cistern_curb_w", pc + Vector3(-1.65, 0.25, 0.0), Vector3(0.3, 0.5, 2.2), m.marble, true)
	L.box(shared, "cistern_curb_e", pc + Vector3(1.65, 0.25, 0.0), Vector3(0.3, 0.5, 2.2), m.marble, true)
	L.box(past, "cistern_loam_past", pc + Vector3(0.0, 0.28, 0.0), Vector3(3.0, 0.44, 2.2), m.loam_wet, false)
	L.box(today, "cistern_soil_today", pc + Vector3(0.0, 0.24, 0.0), Vector3(3.0, 0.38, 2.2), m.ash_bed, false)
	var loam_p := _sign(past, pc + Vector3(-1.72, 1.05, 0.0), "CISTERN LOAM BED", SUNSET_GOLD, -PI * 0.5)
	loam_p.pixel_size = 0.0042
	Signs.board(loam_p, -PI * 0.5, m, {"mat": m.iron, "post": 0.55})
	var loam_t := _sign(today, pc + Vector3(-1.72, 1.05, 0.0), "CISTERN BED", MOON_SILVER, -PI * 0.5)
	loam_t.pixel_size = 0.0042
	Signs.board(loam_t, -PI * 0.5, m, {"mat": m.iron, "post": 0.55})

	# Yesterday sapling (shown when yesterday and garden_planted)
	var sap_root := Node3D.new()
	sap_root.name = "SaplingCrown"
	sap_root.position = pc + Vector3(0.0, 0.48, 0.0)
	past_sapling.add_child(sap_root)
	L.cylinder(sap_root, "sapling_trunk", Vector3(0.0, 0.55, 0.0), 0.09, 1.1, m.ironwood_bark, false, 8)
	for i in 6:
		var ang := TAU * float(i) / 6.0
		var bough := L.box(sap_root, "sapling_leaf_%d" % i, Vector3(cos(ang) * 0.32, 0.85 + float(i % 2) * 0.22, sin(ang) * 0.32), Vector3(0.45, 0.16, 0.26), m.foliage_bright, false)
		bough.rotation = Vector3(0.25, -ang, 0.35)
	L.cylinder(sap_root, "sapling_bud", Vector3(0.0, 1.22, 0.0), 0.14, 0.22, m.ironwood_vein, false, 8)
	_light(past_sapling, pc + Vector3(0.0, 1.6, 0.0), LIVING_EMERALD, 1.9, 6.0)
	rt["sapling_crown"] = sap_root

	# Today Colossal Ancient Ironwood (shown when not yesterday and garden_planted)
	var trunk_pos := Vector3(35.2, 0.0, 11.2)
	L.cylinder(today_tree, "ironwood_trunk", trunk_pos + Vector3(0.0, 3.8, 0.0), 0.92, 7.6, m.ironwood_bark, true, 12)
	# Fluted root buttresses & glowing living-sap veins along the trunk
	for i in 5:
		var ang := TAU * float(i) / 5.0
		var butt := L.box(today_tree, "ironwood_buttress_%d" % i, trunk_pos + Vector3(cos(ang) * 1.15, 0.95, sin(ang) * 1.15), Vector3(0.55, 2.2, 0.45), m.ironwood_bark, false)
		butt.rotation = Vector3(0.0, -ang, 0.45)
		var vein := L.box(today_tree, "ironwood_vein_%d" % i, trunk_pos + Vector3(cos(ang) * 0.92, 3.2, sin(ang) * 0.92), Vector3(0.09, 5.4, 0.09), m.ironwood_vein, false)
		vein.rotation.y = -ang

	# Overhead twisted canopy boughs piercing through the broken dome
	for i in 5:
		var ang := -0.4 + float(i) * 0.72
		var limb := L.box(today_tree, "ironwood_canopy_%d" % i, trunk_pos + Vector3(cos(ang) * 2.4, 7.6 + float(i % 2) * 0.5, sin(ang) * 2.2), Vector3(4.8, 0.48, 0.52), m.ironwood_bark, false)
		limb.rotation = Vector3(0.18 * sin(ang), -ang, 0.32)

	# Sweeping walkable Root-Bough Ramp: (33.2, 0.0, 7.6) -> (44.2, 4.2, 7.6), slope 20.9°
	_build_ironwood_bough_ramp(today_tree, m, TREE_BASE_POS, TREE_TOP_POS)
	# Thick organic root-arm visibly connecting the main trunk to the sweeping bough ramp
	var root_join := L.box(today_tree, "ironwood_bough_elbow", Vector3(36.4, 1.55, 9.4), Vector3(1.15, 0.95, 3.8), m.ironwood_bark, false)
	root_join.rotation = Vector3(-0.22, -0.35, 0.26)
	_light(today_tree, Vector3(38.5, 3.4, 7.6), LIVING_EMERALD, 2.4, 11.0)
	_light(today_tree, trunk_pos + Vector3(0.0, 5.2, 0.0), MOON_SILVER, 2.0, 10.0)


static func _build_ironwood_bough_ramp(parent: Node3D, m: Dictionary, a: Vector3, b: Vector3) -> void:
	var dx := b.x - a.x
	var dy := b.y - a.y
	var seg_len := sqrt(dx * dx + dy * dy)
	var angle := atan2(dy, dx) # +Z rotation raises +X toward +Y
	var thickness := 0.56
	var width := 2.6
	var up_n := Vector3(-sin(angle), cos(angle), 0.0)
	var center := (a + b) * 0.5 - Vector3(0.0, thickness * 0.5, 0.0)

	# Continuous smooth solid walk deck overlapping cleanly into y = 0 floor and y = 4.2 landing
	var body := StaticBody3D.new()
	body.name = "ironwood_bough_ramp"
	body.position = center
	body.rotation = Vector3(0.0, 0.0, angle)
	body.collision_layer = L.LAYER_WORLD
	body.collision_mask = 0
	var mesh_inst := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(seg_len + 0.55, thickness, width)
	mesh_inst.mesh = bm
	mesh_inst.material_override = m.ironwood_bark
	body.add_child(mesh_inst)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(seg_len + 0.55, thickness, width)
	col.shape = bs
	body.add_child(col)
	parent.add_child(body)

	# Visual gnarled root side-flanges and glowing emerald stepping veins along the bough
	for side: float in [-1.0, 1.0]:
		var rail := L.box(parent, "ironwood_rail_%d" % int(side), center + up_n * 0.34 + Vector3(0.0, 0.0, side * (width * 0.5 + 0.12)), Vector3(seg_len + 0.3, 0.36, 0.28), m.ironwood_bark, false)
		rail.rotation.z = angle
	for i in 7:
		var frac := (float(i) + 0.5) / 7.0
		var pt := a.lerp(b, frac) + up_n * 0.03
		var rib := L.box(parent, "ironwood_step_vein_%d" % i, pt, Vector3(0.18, 0.04, width * 0.78), m.ironwood_vein, false)
		rib.rotation.z = angle


# =============================================================================
# Builders — East High Gallery, Sunset Bridge, Living Key Shrine & Shortcut
# =============================================================================

static func _build_east_gallery(
	shared: Node3D,
	past: Node3D,
	today: Node3D,
	shortcut_stowed: Node3D,
	shortcut_open: Node3D,
	m: Dictionary,
	rt: Dictionary
) -> void:
	# South-East Gallery Landing (shared, safe shift platform in both eras)
	L.slab(shared, "gallery_se_landing", Rect2(44.0, 3.0, 9.4, 11.5), GALLERY_Y, m.marble, 0.55)
	# North-East Sanctuary (shared, safe shift platform in both eras)
	L.slab(shared, "gallery_ne_sanctuary", Rect2(44.0, -14.5, 9.4, 11.5), GALLERY_Y, m.marble, 0.55)

	# Supporting wrought-iron conservatory columns beneath both landings
	for cz: float in [-13.6, -9.0, -3.8, 3.8, 9.8, 13.6]:
		L.cylinder(shared, "gallery_col_%d" % int(cz * 10.0), Vector3(44.6, GALLERY_Y * 0.5 - 0.25, cz), 0.30, GALLERY_Y - 0.4, m.iron, true, 10)
		L.box(shared, "gallery_cap_%d" % int(cz * 10.0), Vector3(44.6, GALLERY_Y - 0.55, cz), Vector3(0.85, 0.26, 0.85), m.brass, false)

	# Safety balustrades on outer edges (keeping ramp entry z = 6.0..9.2 and stair entry z = -13.6..-10.8 open!)
	L.box(shared, "rail_se_north_west", Vector3(44.15, GALLERY_Y + 0.52, 4.5), Vector3(0.22, 1.04, 2.8), m.iron, true)
	L.box(shared, "rail_se_south_west", Vector3(44.15, GALLERY_Y + 0.52, 11.9), Vector3(0.22, 1.04, 5.0), m.iron, true)
	L.box(shared, "rail_ne_center_west", Vector3(44.15, GALLERY_Y + 0.52, -6.8), Vector3(0.22, 1.04, 7.4), m.iron, true)

	# Center Sunset Catwalk Bridge — INTACT in Yesterday, COLLAPSED in Today
	L.slab(past, "gallery_bridge_past", Rect2(44.8, -3.0, 7.8, 6.0), GALLERY_Y, m.marble_gold, 0.45)
	L.box(past, "bridge_rail_w", Vector3(44.95, GALLERY_Y + 0.52, 0.0), Vector3(0.18, 1.04, 6.0), m.brass, true)
	L.box(past, "bridge_rail_e", Vector3(52.45, GALLERY_Y + 0.52, 0.0), Vector3(0.18, 1.04, 6.0), m.brass, true)
	for bz: float in [-2.6, 2.6]:
		L.cylinder(past, "bridge_lamp_post", Vector3(45.0, GALLERY_Y + 1.15, bz), 0.10, 1.1, m.brass, false, 8)
		L.cylinder(past, "bridge_lamp_orb", Vector3(45.0, GALLERY_Y + 1.80, bz), 0.18, 0.28, m.sunset_glow, false, 10)
	_track_light(rt.past_lights, _light(past, Vector3(48.5, GALLERY_Y + 2.4, 0.0), SUNSET_GOLD, 3.2, 12.0), 3.2)

	# Today: broken jagged stubs at bridge ends + collapsed bridge rubble on the floor below
	L.box(today, "bridge_stub_s", Vector3(48.6, GALLERY_Y - 0.15, 2.85), Vector3(6.8, 0.35, 0.45), m.char_stone, false)
	L.box(today, "bridge_stub_n", Vector3(48.6, GALLERY_Y - 0.15, -2.85), Vector3(6.8, 0.35, 0.45), m.char_stone, false)
	L.box(today, "bridge_wreck_floor", Vector3(48.5, 0.65, 0.0), Vector3(4.2, 1.3, 4.0), m.char_stone, true)
	var bent_rail := L.box(today, "bridge_bent_iron", Vector3(47.4, 1.45, 0.5), Vector3(0.22, 0.22, 4.4), m.iron, false)
	bent_rail.rotation = Vector3(0.32, 0.45, -0.25)
	Signs.board(
		_sign(today, Vector3(51.2, GALLERY_Y + 1.35, 3.35), "COLLAPSED BRIDGE  ·  YESTERDAY", MOON_SILVER, 0.0),
		0.0,
		m,
		{"mat": m.iron, "post": 1.35}
	)

	# Living Key Sanctuary Pedestal (North-East Sanctuary, KEY_POS)
	L.cylinder(shared, "shrine_plinth", KEY_POS + Vector3(0.0, 0.42, 0.0), 1.15, 0.84, m.marble, true, 12)
	# Canopy gazebo pillars (Yesterday intact gilded arch; Today cracked dark pillars)
	for i in 4:
		var ang := PI * 0.25 + float(i) * PI * 0.5
		var pp := KEY_POS + Vector3(cos(ang) * 1.35, 1.75, sin(ang) * 1.35)
		L.cylinder(past, "shrine_pillar_p_%d" % i, pp, 0.12, 3.5, m.brass, false, 8)
		L.cylinder(today, "shrine_pillar_t_%d" % i, pp - Vector3(0.0, 0.5, 0.0), 0.12, 2.4, m.char_stone, false, 8)
	L.cylinder(past, "shrine_crown_p", KEY_POS + Vector3(0.0, 3.55, 0.0), 1.55, 0.24, m.brass, false, 16)
	L.cylinder(past, "shrine_dome_p", KEY_POS + Vector3(0.0, 3.85, 0.0), 1.32, 0.55, m.glass_emerald, false, 16)

	# Living Key animated visual (Yesterday only)
	var key_node := Node3D.new()
	key_node.name = "LivingKeyVisual"
	key_node.position = KEY_POS + Vector3(0.0, 1.38, 0.0)
	past.add_child(key_node)
	L.cylinder(key_node, "key_bow", Vector3(0.0, 0.28, 0.0), 0.26, 0.09, m.brass, false, 12).rotation.x = PI * 0.5
	L.cylinder(key_node, "key_gem", Vector3(0.0, 0.28, 0.0), 0.15, 0.13, m.ironwood_vein, false, 10)
	L.cylinder(key_node, "key_shaft", Vector3(0.0, -0.14, 0.0), 0.055, 0.62, m.brass, false, 8)
	L.box(key_node, "key_bit_1", Vector3(0.14, -0.32, 0.0), Vector3(0.24, 0.10, 0.06), m.ironwood_vein, false)
	L.box(key_node, "key_bit_2", Vector3(0.11, -0.18, 0.0), Vector3(0.18, 0.08, 0.06), m.brass, false)
	rt["key_visual"] = key_node
	rt["key_light"] = _light(past, KEY_POS + Vector3(0.0, 1.9, 0.0), LIVING_EMERALD, 3.2, 11.0)
	var key_p := _sign(past, KEY_POS + Vector3(0.0, 0.46, 1.21), "THE LIVING KEY", LIVING_EMERALD, 0.0)
	key_p.pixel_size = 0.004
	Signs.board(key_p, 0.0, m, {"mat": m.iron})
	var key_t := _sign(today, KEY_POS + Vector3(0.0, 0.46, 1.21), "SCORCHED SHRINE  ·  YESTERDAY", MOON_SILVER, 0.0)
	key_t.pixel_size = 0.004
	Signs.board(key_t, 0.0, m, {"mat": m.iron})

	# Counterweight Winch for North Service Stair (SHORTCUT_POS, usable in either era)
	L.box(shared, "winch_frame", SHORTCUT_POS + Vector3(0.0, 0.55, 0.0), Vector3(0.75, 1.1, 0.65), m.iron, true)
	var arm_pivot := Node3D.new()
	arm_pivot.name = "ShortcutLatchArm"
	arm_pivot.position = SHORTCUT_POS + Vector3(0.0, 0.95, 0.0)
	shared.add_child(arm_pivot)
	L.cylinder(arm_pivot, "latch_handle", Vector3(0.0, 0.35, 0.0), 0.06, 0.72, m.brass, false, 8)
	L.cylinder(arm_pivot, "latch_knob", Vector3(0.0, 0.72, 0.0), 0.13, 0.16, m.sunset_glow, false, 10)
	rt["shortcut_latch_arm"] = arm_pivot
	rt["shortcut_light"] = _light(shared, SHORTCUT_POS + Vector3(0.0, 1.8, 0.0), SUNSET_GOLD, 1.8, 7.0)
	var winch_lbl := _sign(shared, SHORTCUT_POS + Vector3(0.43, 0.62, 0.0), "NORTH SERVICE STAIR WINCH", SUNSET_GOLD, PI * 0.5)
	winch_lbl.pixel_size = 0.0036
	Signs.board(winch_lbl, PI * 0.5, m, {"mat": m.iron})

	# Stowed North Service Stair (hoisted high out of the way until winch is pulled)
	var stowed_beam := L.box(shortcut_stowed, "stowed_stair_frame", Vector3(38.8, 5.45, -12.2), Vector3(9.8, 0.36, 2.5), m.iron, false)
	stowed_beam.rotation.z = 0.24
	L.hanging_chain(shortcut_stowed, Vector3(34.5, 7.5, -12.2), Vector3(34.5, 4.4, -12.2), 0.06, m.brass)

	# Lowered North Service Stair (permanent walkable shortcut between y = 4.2 and y = 0.0!)
	L.staircase(
		shortcut_open,
		"north_service_stair",
		Vector3(33.2, FLOOR_Y, -12.2),
		Vector3(44.0, GALLERY_Y, -12.2),
		2.6,
		m.timber,
		m.iron
	)


# =============================================================================
# Builders — North-West Secret Cold-Frame Vault
# =============================================================================

static func _build_secret_vault(shared: Node3D, past: Node3D, today: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Shared vault enclosure: x = 18.0..26.5, z = -15.4..-9.5, height = 4.6
	L.box(shared, "vault_wall_w", Vector3(18.0, 2.3, -12.45), Vector3(0.5, 4.6, 6.1), m.warm_brick, true)
	L.box(shared, "vault_wall_e", Vector3(26.5, 2.3, -12.45), Vector3(0.5, 4.6, 6.1), m.warm_brick, true)
	L.slab(shared, "vault_roof", Rect2(18.02, -15.38, 8.46, 6.14), 4.6, m.dark, 0.45)

	# South partition wall at z = -9.5 with a 2.6m doorway bay (x = 21.0..23.6, y = 0..2.8)
	L.box(shared, "vault_south_w", Vector3(19.5, 2.3, -9.5), Vector3(3.0, 4.6, 0.6), m.warm_brick, true)
	L.box(shared, "vault_south_e", Vector3(25.05, 2.3, -9.5), Vector3(2.9, 4.6, 0.6), m.warm_brick, true)
	L.box(shared, "vault_south_hdr", Vector3(22.3, 3.7, -9.5), Vector3(2.6, 1.8, 0.6), m.warm_brick, true)

	# Yesterday: INTACT brick-and-trellis wall seals the bay; warm light glows through high grate
	L.box(past, "vault_seal_past", Vector3(22.3, 1.4, -9.5), Vector3(2.6, 2.8, 0.6), m.warm_brick, true)
	L.box(past, "vault_trellis_past", Vector3(22.3, 1.5, -9.12), Vector3(2.2, 2.5, 0.08), m.timber, false)
	L.box(past, "vault_transom_glow", Vector3(22.3, 3.45, -9.16), Vector3(1.6, 0.55, 0.08), m.sunset_glow, false)

	# Today: fire-blown BREACH open at x = 21.0..23.6, z = -9.5! Framed by scorched bricks.
	L.box(today, "vault_breach_l", Vector3(21.05, 1.2, -9.5), Vector3(0.24, 2.4, 0.68), m.char_stone, false)
	L.box(today, "vault_breach_r", Vector3(23.55, 1.2, -9.5), Vector3(0.24, 2.4, 0.68), m.char_stone, false)
	L.box(today, "vault_breach_rubble", Vector3(20.4, 0.22, -8.8), Vector3(0.85, 0.44, 0.65), m.char_stone, false)
	_track_light(rt.today_lights, _light(today, Vector3(22.3, 2.2, -11.5), MOON_SILVER, 1.6, 8.0), 1.6)

	# Inside Vault (SECRET_POS = (22.3, 0.0, -13.6)): Keepsake chest in Yesterday, scorched box in Today
	L.box(shared, "secret_plinth", SECRET_POS + Vector3(0.0, 0.32, 0.0), Vector3(1.5, 0.64, 1.0), m.marble, true)
	L.box(past, "secret_chest_body", SECRET_POS + Vector3(0.0, 0.88, 0.0), Vector3(1.15, 0.52, 0.72), m.brass, false)
	var lid_pivot := Node3D.new()
	lid_pivot.name = "SecretChestLid"
	lid_pivot.position = SECRET_POS + Vector3(0.0, 1.14, -0.34)
	past.add_child(lid_pivot)
	L.box(lid_pivot, "secret_lid_slab", Vector3(0.0, 0.06, 0.34), Vector3(1.18, 0.14, 0.74), m.marble_gold, false)
	rt["secret_lid"] = lid_pivot
	rt["secret_light"] = _light(past, SECRET_POS + Vector3(0.0, 1.75, 0.3), SUNSET_GOLD, 2.4, 8.5)
	Signs.board(
		_sign(past, SECRET_POS + Vector3(0.0, 1.75, -0.68), "GARDENER'S KEEPSAKE", SUNSET_GOLD, 0.0),
		0.0,
		m,
		{"mat": m.iron, "post": 1.75}
	)

	L.box(today, "secret_scorched_box", SECRET_POS + Vector3(0.0, 0.84, 0.0), Vector3(1.05, 0.42, 0.66), m.char_wood, false)
	Signs.board(
		_sign(today, SECRET_POS + Vector3(0.0, 1.75, -0.68), "SCORCHED VAULT  ·  YESTERDAY", MOON_SILVER, 0.0),
		0.0,
		m,
		{"mat": m.iron, "post": 1.75}
	)


# =============================================================================
# Builders — Godrays, Ambient Conservatory Lamps & Particles
# =============================================================================

static func _build_atmosphere(past: Node3D, today: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Slanting golden sunset godrays (Yesterday)
	var sun_beams := [
		{"pos": Vector3(22.5, 6.2, -1.5), "rot": Vector3(-22.0, 0.0, 18.0), "r": 1.9, "len": 11.5},
		{"pos": Vector3(29.0, 6.6, 0.0), "rot": Vector3(-16.0, 0.0, 14.0), "r": 2.4, "len": 12.2},
		{"pos": Vector3(24.0, 5.4, 11.5), "rot": Vector3(-24.0, 0.0, 16.0), "r": 1.6, "len": 10.2},
		{"pos": Vector3(36.0, 6.2, 8.5), "rot": Vector3(-20.0, 0.0, 18.0), "r": 1.8, "len": 11.2},
		{"pos": Vector3(48.5, 8.0, -6.5), "rot": Vector3(-18.0, 0.0, 24.0), "r": 1.9, "len": 9.0},
		{"pos": Vector3(48.5, 7.8, 6.0), "rot": Vector3(-18.0, 0.0, 22.0), "r": 1.7, "len": 8.6},
	]
	for sb: Dictionary in sun_beams:
		Visuals.spawn_godray(past, sb.pos, sb.rot, float(sb.r), float(sb.len), Color(1.0, 0.72, 0.36, 0.24))

	# Slanting silver-blue moonbeams through shattered glass (Today)
	var moon_beams := [
		{"pos": Vector3(29.0, 6.8, -0.5), "rot": Vector3(14.0, 0.0, -18.0), "r": 2.2, "len": 12.4},
		{"pos": Vector3(38.5, 6.4, 8.0), "rot": Vector3(16.0, 0.0, -20.0), "r": 2.0, "len": 11.8},
		{"pos": Vector3(22.3, 5.6, -7.8), "rot": Vector3(18.0, 0.0, -15.0), "r": 1.5, "len": 10.0},
		{"pos": Vector3(48.5, 8.2, 0.0), "rot": Vector3(14.0, 0.0, -24.0), "r": 1.9, "len": 9.8},
	]
	for mb: Dictionary in moon_beams:
		Visuals.spawn_godray(today, mb.pos, mb.rot, float(mb.r), float(mb.len), Color(0.55, 0.76, 1.0, 0.18))

	# Warm sunset conservatory lamps along the nave (Yesterday) vs cool moonlit washes (Today)
	var warm_spots := [
		Vector3(18.5, 4.6, 0.0),
		Vector3(24.0, 4.5, 10.8),
		Vector3(35.0, 4.8, 9.6),
		Vector3(38.0, 4.8, -9.2),
		Vector3(48.5, 7.2, 8.0),
		Vector3(48.5, 7.2, -8.0),
	]
	for wp: Vector3 in warm_spots:
		L.cylinder(past, "sunset_lantern", wp + Vector3(0.0, 0.4, 0.0), 0.14, 0.38, m.sunset_glow, false, 8)
		_track_light(rt.past_lights, _light(past, wp, SUNSET_GOLD, 2.5, 13.5), 2.5)

	var cool_spots := [
		Vector3(18.5, 5.0, 0.0),
		Vector3(36.0, 5.4, 8.0),
		Vector3(38.0, 5.4, -9.2),
		Vector3(48.5, 7.6, 6.5),
		Vector3(48.5, 7.6, -7.5),
	]
	for cp: Vector3 in cool_spots:
		_track_light(rt.today_lights, _light(today, cp, MOON_ICE, 2.0, 14.5), 2.0)

	# Floating golden pollen motes (Yesterday) & drifting ash embers (Today)
	var pollen := _make_mote_particles(past, "PollenMotes", Vector3(33.0, 3.8, 0.0), Vector3(16.0, 3.2, 12.0), Color(1.0, 0.85, 0.45, 0.75), 0.14)
	rt.past_particles.append(pollen)
	var ash := _make_mote_particles(today, "MoonlitAsh", Vector3(33.0, 4.2, 0.0), Vector3(16.0, 3.6, 12.0), Color(0.75, 0.85, 1.0, 0.55), -0.22)
	rt.today_particles.append(ash)


static func _make_mote_particles(parent: Node3D, node_name: String, pos: Vector3, extents: Vector3, col: Color, vy: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.position = pos
	p.amount = 48
	p.lifetime = 5.5
	p.preprocess = 2.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.gravity = Vector3(0.0, vy, 0.0)
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.18
	pm.scale_min = 0.04
	pm.scale_max = 0.09
	pm.color = col
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	var qm := StandardMaterial3D.new()
	qm.albedo_color = col
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	p.draw_pass_1 = quad
	parent.add_child(p)
	return p


# =============================================================================
# Geometry & Collision Safety Helpers
# =============================================================================

static func _capsule_hits_group(player_pos: Vector3, grp: Node3D) -> bool:
	for node: Node in grp.find_children("*", "StaticBody3D", true, false):
		var sb := node as StaticBody3D
		if sb.has_meta("no_shift_block"):
			continue
		for child: Node in sb.get_children():
			if not child is CollisionShape3D:
				continue
			var cs := child as CollisionShape3D
			var shape := cs.shape
			if shape == null:
				continue
			var inv := cs.global_transform.affine_inverse()
			if shape is BoxShape3D:
				var half := (shape as BoxShape3D).size * 0.5
				for sy: float in SHIFT_SAMPLE_YS:
					var q := inv * (player_pos + Vector3(0.0, sy, 0.0))
					var clamped := q.clamp(-half, half)
					if q.distance_squared_to(clamped) < SHIFT_SAMPLE_R * SHIFT_SAMPLE_R:
						return true
			elif shape is CylinderShape3D:
				var cyl := shape as CylinderShape3D
				var hh := cyl.height * 0.5
				var rad := cyl.radius
				for sy: float in SHIFT_SAMPLE_YS:
					var q := inv * (player_pos + Vector3(0.0, sy, 0.0))
					var dy := maxf(0.0, absf(q.y) - hh)
					var dr := maxf(0.0, Vector2(q.x, q.z).length() - rad)
					if dy * dy + dr * dr < SHIFT_SAMPLE_R * SHIFT_SAMPLE_R:
						return true
	return false


static func _invisible_collider(parent: Node3D, node_name: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = L.LAYER_WORLD
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func _group(parent: Node3D, node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	parent.add_child(n)
	return n


static func _light(parent: Node3D, pos: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	parent.add_child(l)
	return l


static func _track_light(arr: Array, l: OmniLight3D, base_energy: float) -> void:
	arr.append({"light": l, "base": base_energy})


static func _sign(parent: Node3D, pos: Vector3, words: String, col: Color, yaw: float = INF) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	if is_inf(yaw):
		label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	else:
		label.rotation.y = yaw
		label.double_sided = true
	label.text = words
	label.modulate = col
	label.font_size = 38
	label.outline_size = 8
	label.pixel_size = 0.0055
	parent.add_child(label)
	return label


static func _in_bounds(p: Vector3, margin: float = 0.0) -> bool:
	return p.x >= X_MIN - margin and p.x <= X_MAX + margin and p.z >= Z_MIN - margin and p.z <= Z_MAX + margin


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _sound(game, sname: String, pos: Vector3, pitch: float = 1.0) -> void:
	if game.has_method("_sound_at"):
		game._sound_at(sname, pos, pitch)


static func _msg(game, text: String, secs: float = 3.0) -> void:
	if game.has_method("_message"):
		game._message(text, secs)


static func _banner(game, text: String, col: Color) -> void:
	var nar: Variant = game.get("narrative")
	if is_instance_valid(nar) and nar.has_method("show_style_banner"):
		nar.show_style_banner(text, col)
