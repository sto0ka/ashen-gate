extends RefCounted

## Chapter I — Flooded City Architecture, Streetscapes & Combat Cover.
##
## Transforms the Sunken Court's six main zones from sparse grey slabs into a
## lived-in drowned canal-city with overhanging tenement silhouettes, customs
## booths, refugee barricades, gothic colonnades, sunken civic monuments, dockyard
## cranes, and tactical waist-high combat/stealth cover.

const Cloth = preload("res://scripts/cloth.gd")
const SACKING := Color("7d6748")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const SD = preload("res://scripts/story_director.gd")

const AMBER := Color("ffbd70")
const CISTERN_LIGHT := Color("7ce5d0")
const CRYPT_LIGHT := Color("8adbee")


static func build_all(game, root: Node3D) -> void:
	var m: Dictionary = game.mats
	var holder := Node3D.new()
	holder.name = "court_city_architecture"
	root.add_child(holder)
	_approach_and_viaduct(game, holder, m)
	_gatehouse_guardroom(game, holder, m)
	_cloister_streetscape(game, holder, m)
	_court_civic_plaza(game, holder, m)
	_cistern_dockyard(game, holder, m)
	_ossuary_catacombs(game, holder, m)
	_causeway_skyline(game, holder, m)


# =============================================================================
# Z1a / Z1b: Drowned East Road, Iron Toll-Gantry & Lived-In Outer Viaduct
# =============================================================================

static func _approach_and_viaduct(game, root: Node3D, m: Dictionary) -> void:
	# Iron Toll-Gantry Arch framing the foot of the Approach Stair (clear of X -3.5..3.5).
	for side: float in [-1.0, 1.0]:
		L.box(root, "toll_gantry_post", Vector3(side * 4.55, 3.3, 48.25), Vector3(0.42, 6.6, 0.42), m.iron, false)
		L.box(root, "toll_gantry_brace", Vector3(side * 3.85, 5.75, 48.25), Vector3(1.5, 0.24, 0.24), m.iron, false).rotation.z = side * 0.48
		L.cone(root, "toll_gantry_finial", Vector3(side * 4.55, 7.1, 48.25), 0.3, 0.04, 1.05, m.brass, 6)
	L.box(root, "toll_gantry_lintel", Vector3(0.0, 6.35, 48.25), Vector3(9.6, 0.48, 0.55), m.iron, false)
	L.box(root, "toll_gantry_crest", Vector3(0.0, 6.82, 48.25), Vector3(5.6, 0.52, 0.22), m.timber, false)
	_chalk(root, "LOWER WARD TOLL-GATE  —  NAMES BY CROWN WRIT", Vector3(0.0, 6.82, 48.38), Vector3.ZERO, 30, Color(0.92, 0.84, 0.66, 0.9))
	L.hanging_chain_lamp(game, root, Vector3(0.0, 5.15, 48.25), 0.95, AMBER, 3.0, 10.5)
	# Flood-gauge obelisk on the east viaduct shoulder (clear of stair & player).
	var gauge := Node3D.new()
	gauge.name = "viaduct_flood_gauge"
	gauge.position = Vector3(4.65, 0.0, 46.65)
	root.add_child(gauge)
	L.box(gauge, "gauge_shaft", Vector3(0, 1.65, 0), Vector3(0.52, 3.3, 0.52), m.stone)
	L.cone(gauge, "gauge_cap", Vector3(0, 3.65, 0), 0.38, 0.05, 0.75, m.brass, 4)
	for i in 4:
		L.box(gauge, "gauge_band", Vector3(0, 0.65 + 0.55 * i, 0), Vector3(0.58, 0.06, 0.58), m.brass if i == 2 else m.iron, false)
	_chalk(gauge, "HIGH TIDE\nIII BELL", Vector3(-0.28, 2.05, 0.0), Vector3(0, -PI * 0.5, 0), 22, Color(0.95, 0.85, 0.62, 0.88))

	# West Customs Toll-Booth tucked flush against the west parapet (X: -5.2..-3.7, Z: 41.7..44.3).
	var booth := Node3D.new()
	booth.name = "viaduct_customs_booth"
	booth.position = Vector3(-4.55, 0.0, 43.0)
	root.add_child(booth)
	L.box(booth, "booth_counter", Vector3(0.0, 0.55, 0.0), Vector3(1.35, 1.1, 2.5), m.timber)
	L.box(booth, "booth_back", Vector3(-0.56, 1.55, 0.0), Vector3(0.24, 3.1, 2.55), m.dark, false)
	for z: float in [-1.15, 1.15]:
		L.box(booth, "booth_post", Vector3(0.58, 1.55, z), Vector3(0.16, 3.1, 0.16), m.timber, false)
	var roof := L.box(booth, "booth_roof", Vector3(0.08, 3.15, 0.0), Vector3(1.85, 0.2, 2.85), m.iron, false)
	roof.rotation.z = -0.18
	L.box(booth, "booth_ledger", Vector3(0.25, 1.14, 0.35), Vector3(0.36, 0.08, 0.46), m.blood, false)
	L.box(booth, "booth_cashbox", Vector3(0.22, 1.24, -0.45), Vector3(0.34, 0.28, 0.44), m.iron, false)
	var bags := L.box(booth, "booth_sandbag_n", Vector3(0.15, 0.34, -1.62), Vector3(1.05, 0.68, 0.62), m.clay)
	for child in bags.get_children():
		if child is MeshInstance3D:
			child.visible = false
	for i in 3:
		Cloth.soft(bags, "sandbag", Vector3(0.03 * (i - 1), -0.225 + 0.225 * i, 0.0), Vector3(1.09, 0.26, 0.66), SACKING, {"square": .62, "lumps": .05, "seed": i})
	var office := _chalk(booth, "TOLL OFFICE", Vector3(0.72, 2.68, 0.0), Vector3(0, PI * 0.5, 0), 26, Color(0.92, 0.82, 0.62, 0.85))
	Signs.board(office, PI * .5, m, {"chain": .27, "hand": "hand"})
	game._light(Vector3(-3.75, 2.35, 43.0), AMBER, 1.4, 6.2)

	# East Evacuee Handcart & Barricade tucked against east parapet (X: 3.7..5.1, Z: 40.4..43.2).
	var cart := Node3D.new()
	cart.name = "viaduct_evacuee_cart"
	cart.position = Vector3(4.42, 0.0, 41.8)
	root.add_child(cart)
	var bed := L.box(cart, "cart_bed", Vector3(0.0, 0.56, 0.0), Vector3(1.25, 0.52, 2.1), m.timber)
	bed.rotation.x = 0.08
	for side: float in [-1.0, 1.0]:
		var wheel := L.cylinder(cart, "cart_wheel", Vector3(side * 0.68, 0.44, 0.12), 0.44, 0.1, m.iron, false, 12)
		wheel.rotation.z = PI * 0.5
	L.box(cart, "cart_trunk_a", Vector3(-0.1, 1.04, -0.35), Vector3(0.82, 0.52, 0.72), m.dark, false).rotation.y = 0.2
	L.box(cart, "cart_trunk_b", Vector3(0.08, 1.0, 0.55), Vector3(0.74, 0.48, 0.66), m.clay, false).rotation.y = -0.15
	L.cylinder(cart, "cart_barrel", Vector3(0.18, 0.42, -1.45), 0.32, 0.84, m.timber, true, 10)
	L.box(cart, "cart_signpost", Vector3(-0.42, 1.2, 1.25), Vector3(0.1, 2.4, 0.1), m.timber, false)
	L.box(cart, "cart_signboard", Vector3(-0.48, 2.15, 1.25), Vector3(0.08, 0.4, 1.4), m.timber, false)
	_chalk(cart, "QUAY RAFTS ->", Vector3(-0.53, 2.15, 1.25), Vector3(0, -PI * 0.5, 0), 22, Color(0.95, 0.88, 0.7, 0.9))

	# Weathered drainage curb strips along the viaduct edges (visual only).
	for side: float in [-1.0, 1.0]:
		L.box(root, "viaduct_curb", Vector3(side * 3.5, 0.03, 42.5), Vector3(0.32, 0.06, 11.5), m.stone, false)

	# Bespoke Hero Flooded Tenements & Harbor Crane flanking the Approach & Viaduct (apparent from Frame 1!).
	_hero_drowned_tenements(game, root, m)


static func _hero_drowned_tenements(game, root: Node3D, m: Dictionary) -> void:
	var specs: Array = [
		[Vector3(-11.4, 0.0, 54.5), Vector3(6.2, 10.5, 7.6), 0.06, true],
		[Vector3(11.6, 0.0, 55.2), Vector3(6.4, 11.8, 7.2), -0.05, true],
		[Vector3(-12.2, 0.0, 45.2), Vector3(6.6, 9.2, 8.0), -0.04, true],
		[Vector3(12.4, 0.0, 44.4), Vector3(6.2, 10.8, 7.8), 0.07, true],
		[Vector3(-14.6, 0.0, 36.2), Vector3(6.8, 12.6, 7.4), 0.03, false],
		[Vector3(14.8, 0.0, 35.8), Vector3(6.8, 13.4, 7.4), -0.03, false],
	]
	for idx in specs.size():
		var sp: Array = specs[idx]
		var pos: Vector3 = sp[0]
		var sz: Vector3 = sp[1]
		var yaw: float = sp[2]
		var lit: bool = sp[3]
		var house := Node3D.new()
		house.name = "drowned_tenement_%d" % idx
		house.position = pos
		house.rotation.y = yaw
		root.add_child(house)
		# Submerged dark stone base rising out of the flooded lower ward (-14 -> +2.2).
		L.box(house, "base_masonry", Vector3(0, -5.9, 0), Vector3(sz.x, 16.2, sz.z), m.dark, false)
		# Cantilevered timber-framed upper story overhanging the water.
		var upper_h := sz.y - 2.2
		L.box(house, "upper_story", Vector3(0, 2.2 + upper_h * 0.5, 0), Vector3(sz.x + 0.85, upper_h, sz.z + 0.7), m.stone, false)
		# Half-timber corner posts & crossbeams.
		for sx: float in [-1.0, 1.0]:
			for sz_s: float in [-1.0, 1.0]:
				L.box(house, "timber_post", Vector3(sx * (sz.x * 0.5 + 0.44), 2.2 + upper_h * 0.5, sz_s * (sz.z * 0.5 + 0.36)),
					Vector3(0.24, upper_h + 0.1, 0.24), m.timber, false)
		L.box(house, "timber_belt", Vector3(0, 2.2, 0), Vector3(sz.x + 1.05, 0.34, sz.z + 0.9), m.timber, false)
		# Steep pitched roof + chimney flue.
		L._gable_prism(house, "tenement_gable", Vector3(0, sz.y, 0), sz.x * 0.5 + 0.75, 4.4, sz.z + 1.1, m.iron)
		L.box(house, "tenement_chimney", Vector3(sz.x * 0.25, sz.y + 3.2, -sz.z * 0.22), Vector3(0.85, 3.6, 0.85), m.dark, false)
		# Glowing amber attic windows facing the bridge.
		var face_x := (sz.x * 0.5 + 0.46) * (-1.0 if pos.x > 0.0 else 1.0)
		for wy: float in [4.6, sz.y - 1.6]:
			if wy < 3.4:
				continue
			for wz: float in [-1.6, 1.6]:
				L.box(house, "window_frame", Vector3(face_x, wy, wz), Vector3(0.14, 1.45, 1.02), m.timber, false)
				if lit and (idx + int(wz)) % 2 == 0:
					L.box(house, "window_pane", Vector3(face_x + (0.06 if pos.x < 0 else -0.06), wy, wz), Vector3(0.06, 1.18, 0.74), m.ember, false)
		# Flooded wooden wharf pilings beside the base.
		for pz: float in [-2.4, 0.0, 2.4]:
			L.cylinder(house, "wharf_piling", Vector3(face_x * 1.18, -7.2, pz), 0.22, 13.8, m.timber, false, 8)

	# Overhead weathered signal/lantern cables strung between tenements across the Approach sky!
	for z: float in [55.0, 44.8]:
		L.hanging_chain(root, Vector3(-9.2, 10.4, z), Vector3(9.2, 10.4, z), 0.045, m.iron)
		L.hanging_chain_lamp(game, root, Vector3(0.0, 8.7, z), 1.5, AMBER, 1.8, 9.0)

	# Leaning drowned harbor crane on the west quay silhouette.
	var crane := Node3D.new()
	crane.name = "west_harbor_crane"
	crane.position = Vector3(-9.4, -0.4, 49.5)
	crane.rotation.y = 0.55
	root.add_child(crane)
	L.box(crane, "crane_mast", Vector3(0, 1.8, 0), Vector3(0.45, 9.8, 0.45), m.timber, false)
	var boom := L.box(crane, "crane_boom", Vector3(2.3, 6.2, 0), Vector3(5.6, 0.32, 0.32), m.timber, false)
	boom.rotation.z = 0.34
	L.hanging_chain(crane, Vector3(4.6, 7.0, 0), Vector3(4.6, 2.1, 0), 0.05, m.iron)
	L.box(crane, "crane_crate", Vector3(4.6, 1.75, 0), Vector3(0.9, 0.75, 0.9), m.timber, false)


# =============================================================================
# Z1b Interior: Bell-Watch Guardroom (Gatehouse East Half, clear of Guard/Torin)
# =============================================================================

static func _gatehouse_guardroom(game, root: Node3D, m: Dictionary) -> void:
	# East side of Gatehouse (X: 4.5..7.4, Z: 30.8..36.0) — leaves X: -3.8..+3.8 completely open.
	var room := Node3D.new()
	room.name = "gatehouse_guardroom"
	root.add_child(room)
	# Duty desk + ledger + mugs + stool.
	L.box(room, "watch_desk", Vector3(6.45, 0.44, 33.4), Vector3(1.25, 0.88, 2.45), m.timber)
	L.box(room, "watch_ledger", Vector3(6.18, 0.92, 33.1), Vector3(0.4, 0.08, 0.52), m.blood, false).rotation.y = 0.25
	L.cylinder(room, "watch_mug", Vector3(6.15, 0.96, 33.9), 0.07, 0.16, m.clay, false, 8)
	L.cylinder(room, "watch_stool", Vector3(5.45, 0.26, 33.3), 0.22, 0.52, m.timber, false, 8)
	# Cast-iron stove brazier + vertical flue into the ceiling.
	L.cylinder(room, "watch_stove", Vector3(6.55, 0.58, 31.35), 0.44, 1.16, m.iron, true, 10)
	L.cylinder(room, "watch_stove_coals", Vector3(6.55, 1.18, 31.35), 0.34, 0.08, m.ember, false, 10)
	L.cylinder(room, "watch_stove_flue", Vector3(6.55, 4.7, 31.35), 0.14, 6.8, m.iron, false, 8)
	game._light(Vector3(6.2, 1.65, 31.5), AMBER, 1.5, 5.5)
	# Wall-mounted halberd rack + watch shift roster chalked on east wall.
	L.box(room, "watch_weapon_rack", Vector3(7.32, 1.25, 34.85), Vector3(0.22, 2.2, 1.45), m.timber, false)
	for z: float in [34.4, 34.85, 35.3]:
		L.cylinder(room, "rack_halberd", Vector3(7.18, 1.35, z), 0.035, 2.35, m.iron, false, 6)
	_chalk(room, "NIGHT SHIFT\nWARE — INNER BAR\nTORIN — WICKET", Vector3(7.4, 2.55, 33.4), Vector3(0, -PI * 0.5, 0), 22, Color(0.9, 0.85, 0.72, 0.82))
	# Stacked ration crates tucked in south-east corner.
	L.box(room, "watch_crate_a", Vector3(6.4, 0.42, 35.65), Vector3(1.1, 0.84, 0.95), m.timber)
	L.box(room, "watch_crate_b", Vector3(6.55, 1.15, 35.75), Vector3(0.75, 0.62, 0.72), m.clay, false).rotation.y = 0.3
	# Overhead iron portcullis winch-drum in the Gatehouse roof vault (visual).
	var drum := L.cylinder(room, "gatehouse_winch_drum", Vector3(0.0, 6.95, 30.8), 0.38, 6.8, m.iron, false, 12)
	drum.rotation.z = PI * 0.5
	for x: float in [-2.6, 2.6]:
		L.hanging_chain(room, Vector3(x, 6.95, 30.8), Vector3(x, 3.8, 30.25), 0.055, m.iron)


# =============================================================================
# Z2: South Cloister — Gothic Arcade, Refugee Shelter & Breach Cover
# =============================================================================

static func _cloister_streetscape(game, root: Node3D, m: Dictionary) -> void:
	# Longitudinal arcade ribs + dark timber hammerbeam roof trusses overhead.
	for x: float in [-9.5, 7.5]:
		L.box(root, "cloister_arcade_beam", Vector3(x, 5.45, 23.25), Vector3(0.75, 0.7, 9.6), m.stone, false)
		for z: float in [21.0, 25.25]:
			L.box(root, "cloister_arcade_spandrel", Vector3(x, 6.25, z), Vector3(0.55, 1.15, 3.2), m.dark, false)
			L.vestment(root, Vector3(x + (0.42 if x < 0 else -0.42), 4.05, z), Vector2(0.88, 2.4), Color("5b2430"))
	for z: float in [19.0, 23.0, 27.5]:
		L.box(root, "cloister_tie_beam", Vector3(-1.0, 8.75, z), Vector3(19.6, 0.42, 0.45), m.timber, false)
		for side: float in [-1.0, 1.0]:
			var strut := L.box(root, "cloister_hammer_strut", Vector3(-1.0 + side * 6.8, 7.65, z), Vector3(3.2, 0.32, 0.32), m.timber, false)
			strut.rotation.z = -side * 0.62

	# Flood seepage drain strip along the west aisle (visual only).
	L.box(root, "cloister_rain_gutter", Vector3(-7.65, 0.015, 23.4), Vector3(0.95, 0.03, 11.4), m.water, false)
	for z: float in [18.8, 23.2, 27.2]:
		L.iron_grate_floor(root, Vector3(-7.65, 0.03, z), Vector2(0.9, 1.2), m.iron)

	# Lived-in shelter framing Torin's camp (clear of (6.2,0,25.6), (5.0,0.1,25.6), (6.6,0,21.0)).
	var camp := Node3D.new()
	camp.name = "torin_camp_shelter"
	root.add_child(camp)
	for z: float in [24.6, 28.4]:
		L.cylinder(camp, "camp_pole", Vector3(7.45, 1.35, z), 0.06, 2.7, m.timber, false, 6)
	var tarp := L.box(camp, "camp_canopy", Vector3(8.05, 2.55, 26.5), Vector3(1.85, 0.08, 4.1), m.clay, false)
	tarp.rotation.z = -0.28
	# Simmering stew pot over glowing coals beside the east pier.
	L.cylinder(camp, "camp_hearth", Vector3(7.75, 0.14, 24.45), 0.38, 0.28, m.stone, false, 10)
	L.cylinder(camp, "camp_embers", Vector3(7.75, 0.3, 24.45), 0.28, 0.08, m.ember, false, 8)
	L.cylinder(camp, "camp_kettle", Vector3(7.75, 0.56, 24.45), 0.22, 0.32, m.iron, false, 10)
	game._light(Vector3(7.6, 0.85, 24.45), AMBER, 1.1, 4.2)
	_chalk(camp, "WATCH POST — SOUTH CLOISTER\nCISTERN W. / OSSUARY E.", Vector3(8.76, 1.95, 26.4), Vector3(0, -PI * 0.5, 0), 22, Color(0.9, 0.86, 0.74, 0.78))

	# Tactical waist-high combat cover for the cloister_breach fight (clear of Torin's paths, font, slate, ROOM_SEED (0,0,24)).
	_sandbag_barricade(root, "cloister_cover_sw", Vector3(-3.0, 0.0, 25.9), 2.35, 0.22, m)
	_sandbag_barricade(root, "cloister_cover_nw", Vector3(-7.2, 0.0, 19.6), 1.9, -0.32, m)
	_sandbag_barricade(root, "cloister_cover_e", Vector3(3.15, 0.0, 22.35), 1.85, -0.18, m)


# =============================================================================
# Z3: Court of Seals — Sunken Civic Plaza, Urban Skyline Ring & Siege Cover
# =============================================================================

static func _court_civic_plaza(game, root: Node3D, m: Dictionary) -> void:
	# Colonnade entablatures + guild standards linking the 6 existing Court columns (X = ±7.2).
	for side: float in [-1.0, 1.0]:
		var x := side * 7.2
		L.box(root, "court_entablature_n", Vector3(x, 5.75, -5.05), Vector3(1.15, 0.65, 16.9), m.stone, false)
		L.box(root, "court_entablature_s", Vector3(x, 5.75, 6.9), Vector3(1.15, 0.65, 8.6), m.stone, false)
		for z: float in [-9.2, -1.0, 7.0]:
			L.vestment(root, Vector3(x - side * 0.62, 4.15, z), Vector2(0.95, 2.55), Color("702431"))
		# Flood-line silt band along the lower walls.
		L.box(root, "court_gutter_strip", Vector3(side * 8.85, 0.015, 0.0), Vector3(0.65, 0.03, 28.0), m.water, false)

	# Central Sunken Civic Bell-Fountain at (0, 0, 5.2) — dramatic 360-degree cover right under the High Aqueduct Bridge!
	var fountain := Node3D.new()
	fountain.name = "court_sunken_fountain"
	fountain.position = Vector3(0.0, 0.0, 5.2)
	root.add_child(fountain)
	# Solid octagonal waist-high basin rim (provides clean combat cover without obstructing surrounding lanes).
	L.cylinder(fountain, "fountain_step", Vector3(0, 0.14, 0), 1.95, 0.28, m.stone, true, 8)
	L.cylinder(fountain, "fountain_basin", Vector3(0, 0.56, 0), 1.62, 0.84, m.dark, true, 8)
	L.cylinder(fountain, "fountain_water", Vector3(0, 0.94, 0), 1.36, 0.06, m.water, false, 8)
	L.cylinder(fountain, "fountain_pedestal", Vector3(0, 1.28, 0), 0.42, 1.15, m.stone, false, 8)
	L.cone(fountain, "fountain_bell_finial", Vector3(0, 2.08, 0), 0.46, 0.14, 0.72, m.brass, 10)
	_chalk(fountain, "COURT OF SEALS — GUILD BENCHMARK 0", Vector3(0, 0.68, 1.65), Vector3.ZERO, 22, Color(0.9, 0.86, 0.76, 0.8))

	# South Court Watch Checkpoints (chest-high cover flanking the south entry, clear of East Stair & spawns).
	_sandbag_barricade(root, "court_cover_sw", Vector3(-4.5, 0.0, 10.55), 2.15, 0.24, m)
	_sandbag_barricade(root, "court_cover_se", Vector3(4.5, 0.0, 10.55), 2.15, -0.24, m)

	# North-West & North-East Siege Flank Cover (clear of plates, blocks, cage, Ward Vault, spawns, and ROOM_SEED (0,0,-9)).
	_crate_plinth_cover(root, "court_cover_nw", Vector3(-7.0, 0.0, -3.4), m)
	_crate_plinth_cover(root, "court_cover_ne", Vector3(7.0, 0.0, -9.8), m)

	# Waterlogged moored skiff tucked in the south-west corner (clear of Tithe plaque at (-8,0,14.6)).
	var skiff := Node3D.new()
	skiff.name = "court_moored_skiff"
	skiff.position = Vector3(-8.2, 0.0, 12.1)
	skiff.rotation.y = 0.45
	root.add_child(skiff)
	L.box(skiff, "skiff_hull", Vector3(0, 0.22, 0), Vector3(1.05, 0.44, 2.35), m.timber)
	L.box(skiff, "skiff_thwart", Vector3(0, 0.46, 0), Vector3(0.95, 0.08, 0.34), m.timber, false)
	L.cylinder(skiff, "skiff_oar", Vector3(0.28, 0.48, 0.1), 0.04, 1.9, m.timber, false, 6).rotation.x = PI * 0.5

	# Towering Drowned Guildhouse Skyline Ring rising ABOVE the Court's perimeter walls (visual only).
	_court_skyline_ring(root, m)


static func _court_skyline_ring(root: Node3D, m: Dictionary) -> void:
	# East upper guildhouses (seated above Ossuary/Vault roofs at Y >= 6.4).
	var east_specs: Array = [
		[Vector3(13.8, 6.4, -14.2), Vector3(6.8, 7.6, 7.4), true],
		[Vector3(14.2, 6.4, -4.5), Vector3(6.4, 9.2, 8.2), true],
		[Vector3(13.6, 6.4, 6.2), Vector3(6.8, 8.4, 8.6), false],
		[Vector3(13.9, 6.4, 15.8), Vector3(6.4, 7.8, 7.2), true],
	]
	for idx in east_specs.size():
		var sp: Array = east_specs[idx]
		_skyline_guildhouse(root, "court_east_sky_%d" % idx, sp[0], sp[1], -1.0, sp[2], m)

	# South upper tenement gables rising above the Cloister roof (Y >= 10.65).
	for sx: float in [-7.6, 0.0, 7.4]:
		_skyline_guildhouse(root, "court_south_sky_%d" % int(sx + 10), Vector3(sx, 10.65, 22.8), Vector3(6.4, 6.2, 6.8), 0.0, sx != 0.0, m)

	# West upper harbor warehouses rising behind the Cistern outer wall (X = -33.8, Y >= 4.0).
	for wz: float in [-10.0, 0.5, 11.5]:
		_skyline_guildhouse(root, "cistern_west_sky_%d" % int(wz + 20), Vector3(-34.2, 4.0, wz), Vector3(6.6, 11.4, 8.8), 1.0, wz != 0.5, m)


static func _skyline_guildhouse(root: Node3D, node_name: String, base_pos: Vector3, sz: Vector3, face_dir_x: float, lit: bool, m: Dictionary) -> void:
	var g := Node3D.new()
	g.name = node_name
	g.position = base_pos
	root.add_child(g)
	L.box(g, "wall", Vector3(0, sz.y * 0.5, 0), sz, m.dark, false)
	L._gable_prism(g, "roof", Vector3(0, sz.y, 0), sz.x * 0.5 + 0.5, 3.6, sz.z + 0.8, m.iron)
	L.box(g, "chimney", Vector3(0, sz.y + 2.8, sz.z * 0.24), Vector3(0.75, 3.2, 0.75), m.stone, false)
	if face_dir_x != 0.0:
		var fx := face_dir_x * (sz.x * 0.5 + 0.08)
		for wz: float in [-sz.z * 0.24, sz.z * 0.24]:
			L.box(g, "frame", Vector3(fx, sz.y * 0.56, wz), Vector3(0.14, 1.5, 1.0), m.timber, false)
			if lit:
				L.box(g, "glow", Vector3(fx + face_dir_x * 0.06, sz.y * 0.56, wz), Vector3(0.06, 1.2, 0.72), m.ember, false)
	else:
		for wx: float in [-1.5, 1.5]:
			L.box(g, "frame", Vector3(wx, sz.y * 0.52, -sz.z * 0.5 - 0.08), Vector3(1.0, 1.45, 0.14), m.timber, false)
			if lit:
				L.box(g, "glow", Vector3(wx, sz.y * 0.52, -sz.z * 0.5 - 0.14), Vector3(0.72, 1.15, 0.06), m.ember, false)


# =============================================================================
# Z4: West Cistern — Flood-Line Marks, Quay Bollards, Harbor Crane & Weir Cover
# =============================================================================

static func _cistern_dockyard(_game, root: Node3D, m: Dictionary) -> void:
	# Painted high-water flood band along the cistern masonry at Y = 1.45 (visually telegraphs the sluice rise!).
	L.box(root, "cistern_tide_mark_w", Vector3(-29.46, 1.45, 2.0), Vector3(0.08, 0.26, 30.8), m.moss, false)
	L.box(root, "cistern_tide_mark_n", Vector3(-20.0, 1.45, -13.46), Vector3(18.6, 0.26, 0.08), m.moss, false)
	L.box(root, "cistern_tide_mark_s", Vector3(-20.0, 1.45, 17.46), Vector3(18.6, 0.26, 0.08), m.moss, false)
	_chalk(root, "HIGH WATER — 1.45m", Vector3(-29.4, 1.85, 2.0), Vector3(0, PI * 0.5, 0), 28, Color(0.75, 0.92, 0.88, 0.78))

	# Cast-iron mooring bollards along the Quay of Bundles (visual / low edge trim, clear of bundles & stairs).
	for z: float in [-6.8, -3.2, 1.8]:
		L.cylinder(root, "quay_bollard", Vector3(-12.65, 0.32, z), 0.18, 0.64, m.iron, false, 8)
		L.cylinder(root, "quay_bollard_cap", Vector3(-12.65, 0.66, z), 0.24, 0.1, m.brass, false, 8)

	# Leaning Timber Dockyard Jib-Crane anchored at the north end of the entry quay (-12.2, 0, -7.2).
	var crane := Node3D.new()
	crane.name = "cistern_quay_crane"
	crane.position = Vector3(-12.15, 0.0, -7.35)
	crane.rotation.y = 2.45
	root.add_child(crane)
	L.box(crane, "jib_base", Vector3(0, 0.35, 0), Vector3(0.95, 0.7, 0.95), m.stone)
	L.box(crane, "jib_mast", Vector3(0, 2.85, 0), Vector3(0.34, 5.2, 0.34), m.timber, false)
	var jib := L.box(crane, "jib_arm", Vector3(2.2, 4.9, 0), Vector3(4.8, 0.24, 0.24), m.timber, false)
	jib.rotation.z = 0.24
	L.hanging_chain(crane, Vector3(4.2, 5.4, 0), Vector3(4.2, 2.6, 0), 0.045, m.iron)
	L.box(crane, "jib_sling_bundle", Vector3(4.2, 2.35, 0), Vector3(0.7, 0.52, 0.7), m.clay, false)

	# Broken flooded stone weir piers & timber pilings in the cistern bed (cover + depth, clear of rafts, steps, spawns, seeds).
	for pos: Vector3 in [Vector3(-19.2, -0.8, -8.2), Vector3(-18.6, -0.8, 5.2)]:
		L.box(root, "cistern_weir_pier", pos + Vector3(0, 0.52, 0), Vector3(1.5, 1.04, 1.15), m.stone)
		L.box(root, "cistern_weir_cap", pos + Vector3(0, 1.08, 0), Vector3(1.66, 0.12, 1.3), m.dark, false)
	for pos: Vector3 in [Vector3(-15.0, -0.8, -11.4), Vector3(-16.2, -0.8, -10.8), Vector3(-14.8, -0.8, -9.2)]:
		L.cylinder(root, "cistern_piling", pos + Vector3(0, 1.15, 0), 0.18, 2.3, m.timber, false, 8)
	# Shipping crates tucked neatly along the south wall of sluice_causeway (clear of Z=8..10.5 lane & sluice lever).
	L.box(root, "sluice_crate_a", Vector3(-17.8, 0.42, 11.45), Vector3(1.1, 0.84, 0.88), m.timber)
	L.box(root, "sluice_crate_b", Vector3(-19.0, 0.34, 11.55), Vector3(0.85, 0.68, 0.78), m.clay)


# =============================================================================
# Z5: East Ossuary — Gothic Vault Ribs, Stealth Cenotaphs & Seepage Detail
# =============================================================================

static func _ossuary_catacombs(_game, root: Node3D, m: Dictionary) -> void:
	# Vaulted Gothic crypt ribs & side pilasters breaking up the flat shoebox ceiling.
	for z: float in [-14.5, -9.5, -2.5, 2.5, 9.5, 14.5]:
		L.vaulted_rib(root, Vector3(22.9, 2.4, z), 13.0, 3.35, m.stone, m.brass)
		for side: float in [-1.0, 1.0]:
			var px := 16.4 if side < 0.0 else 29.35
			L.box(root, "ossuary_pilaster", Vector3(px, 2.4, z), Vector3(0.45, 6.2, 0.55), m.stone, false)

	# Standing seepage puddles along the flooded crypt edges (visual only).
	for pos: Vector3 in [Vector3(18.2, -0.685, -13.6), Vector3(25.2, -0.685, 0.2), Vector3(22.4, -0.685, 8.8)]:
		L.box(root, "ossuary_seepage", pos, Vector3(2.8, 0.03, 3.4), m.water, false)

	# Low carved stealth cenotaphs for crouching & breaking LOS against Keeper Avun
	# (strictly clear of avun_hearing.gd path (25.5,-10)->(26.5,-6)->(19,-2)/(25,1), ambush spawns, and Ward Vault mouth).
	for spec: Array in [
		[Vector3(18.1, -0.7, -9.4), 0.12],
		[Vector3(20.2, -0.7, 2.6), -0.15],
		[Vector3(24.0, -0.7, 10.6), 0.08],
	]:
		var pos: Vector3 = spec[0]
		var yaw: float = spec[1]
		var tomb := Node3D.new()
		tomb.name = "ossuary_stealth_cenotaph"
		tomb.position = pos
		tomb.rotation.y = yaw
		root.add_child(tomb)
		L.box(tomb, "cenotaph_base", Vector3(0, 0.48, 0), Vector3(1.25, 0.96, 1.65), m.stone)
		L.box(tomb, "cenotaph_lid", Vector3(0, 1.02, 0), Vector3(1.38, 0.14, 1.78), m.dark, false)
		L.box(tomb, "cenotaph_trim", Vector3(0, 0.52, 0), Vector3(1.3, 0.08, 1.7), m.brass, false)


# =============================================================================
# Z6: Bell Causeway — Monumental Flying-Buttress Spans, Flank Cover & Spires
# =============================================================================

static func _causeway_skyline(game, root: Node3D, m: Dictionary) -> void:
	# Overarching stone flying-buttress spans framing the Bell Keep's rose window (center X -2.6..2.6 completely open!).
	for z: float in [-24.5, -34.5]:
		for side: float in [-1.0, 1.0]:
			L.box(root, "causeway_arch_pier", Vector3(side * 5.2, 3.1, z), Vector3(1.1, 6.2, 1.35), m.stone, false)
			L.cone(root, "causeway_arch_pinnacle", Vector3(side * 5.2, 7.1, z), 0.56, 0.06, 1.85, m.dark, 6)
			L.vestment(root, Vector3(side * 4.55, 3.45, z), Vector2(0.82, 2.35), Color("702431"))
		L.vaulted_rib(root, Vector3(0.0, 4.9, z), 10.4, 3.4, m.stone, m.brass)
		L.hanging_chain_lamp(game, root, Vector3(0.0, 5.55, z), 2.35, AMBER, 3.0, 11.0)

	# Ruined sentinel cover blocks tucked cleanly against the parapets (leaves X -3.2..3.2 wide open!).
	for spec: Array in [
		[Vector3(-4.25, 0.0, -22.8), 0.15],
		[Vector3(4.25, 0.0, -31.2), -0.18],
		[Vector3(-4.25, 0.0, -37.8), 0.1],
	]:
		var pos: Vector3 = spec[0]
		var yaw: float = spec[1]
		var cover := Node3D.new()
		cover.name = "causeway_flank_cover"
		cover.position = pos
		cover.rotation.y = yaw
		root.add_child(cover)
		L.box(cover, "masonry_block", Vector3(0, 0.52, 0), Vector3(1.15, 1.04, 1.7), m.stone)
		L.box(cover, "cap_slab", Vector3(0, 1.08, 0), Vector3(1.25, 0.12, 1.82), m.dark, false)

	# Drowned chasm tenements & ruined piers flanking the Bell Causeway abyss (visual silhouettes).
	for side: float in [-1.0, 1.0]:
		for z: float in [-23.0, -32.0, -39.5]:
			var sx := side * (14.2 + (2.4 if z == -32.0 else 0.0))
			var h := 13.5 if z == -32.0 else 10.5
			L.box(root, "chasm_tower", Vector3(sx, -14.0 + h * 0.5 + 5.0, z), Vector3(5.6, h + 10.0, 6.2), m.dark, false)
			L._gable_prism(root, "chasm_gable", Vector3(sx, h - 9.0, z), 3.2, 3.8, 6.6, m.iron)
			L.box(root, "chasm_window", Vector3(sx - side * 2.86, h - 11.2, z), Vector3(0.08, 1.15, 0.7), m.ember, false)


# =============================================================================
# Shared Prop Builders
# =============================================================================

static func _sandbag_barricade(root: Node3D, node_name: String, pos: Vector3, width: float, yaw: float, m: Dictionary) -> void:
	var b := Node3D.new()
	b.name = node_name
	b.position = pos
	b.rotation.y = yaw
	root.add_child(b)
	L.box(b, "barricade_core", Vector3(0, 0.5, 0), Vector3(width, 1.0, 0.62), m.timber)
	for i in 3:
		var ox := -width * 0.34 + float(i) * (width * 0.34)
		Cloth.soft(b, "sandbag", Vector3(ox, 1.09, 0.04 if i % 2 == 0 else -0.04), Vector3(width * 0.34, 0.23, 0.48), SACKING, {"square": .6, "lumps": .05, "seed": i + 3})
	for side: float in [-1.0, 1.0]:
		L.box(b, "iron_brace", Vector3(side * (width * 0.44), 0.5, 0.0), Vector3(0.12, 1.04, 0.72), m.iron, false)


static func _crate_plinth_cover(root: Node3D, node_name: String, pos: Vector3, m: Dictionary) -> void:
	var c := Node3D.new()
	c.name = node_name
	c.position = pos
	root.add_child(c)
	L.box(c, "stone_plinth", Vector3(0, 0.5, 0), Vector3(1.15, 1.0, 1.4), m.stone)
	L.box(c, "cargo_crate", Vector3(0.12, 1.24, -0.22), Vector3(0.68, 0.48, 0.68), m.timber, false).rotation.y = 0.25


static func _chalk(parent: Node3D, text: String, pos: Vector3, rot: Vector3, font_size: int = 40, color: Color = Color(0.9, 0.88, 0.8, 0.85)) -> Label3D:
	var label := Label3D.new()
	label.name = "chalk_" + text.left(12).validate_node_name()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.006
	label.modulate = color
	label.outline_size = 0
	label.double_sided = true
	label.shaded = true
	label.position = pos
	label.rotation = rot
	parent.add_child(label)
	return label
