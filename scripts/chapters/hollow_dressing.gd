extends RefCounted

## Chapter IV's own finish: dressed stone courses on the big basalt walls, abyssal horizon mist
## and distant hanging spires, timber framing under the wharves and gantries, forged fittings
## on the Hesk raft, curved shipwright hulls on Bell-Slip IV and the inverted hulk, shrouded
## ash queuers and teller grilles in Customs, vaulted iron Lock-Arches, turned tumbler collars,
## workshop tools, and a monumental riveted wrought-iron Great Lock.
## Nothing here collides or is read by the rules.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")
const LIT_WIN := preload("res://shaders/lit_window.gdshader")


static func build(game, root: Node3D, q: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "hollow_dressing"
	root.add_child(holder)
	var m: Dictionary = game.mats.duplicate()
	m.paint = Fittings.paint(.88)
	m.linen = Fittings.paint(.96)
	m.steel = _tint(m.iron, "9ca5ad")
	m.aged_brass = _tint(m.brass, "b89352")
	_walls(root, m)
	_horizon_and_skyline(holder, m)
	_quay_and_wharves(root, holder, q, m)
	_hesk_raft(q, m)
	_customs(root, holder, m)
	_shipyard(root, holder, m)
	_lockyard(root, holder, m)
	_stores(root, holder, m)


## Big basalt walls read as flat purple-black nothing. Give them tinted coursed stonework.
static func _walls(root: Node3D, m: Dictionary) -> void:
	var looks := {
		"quay": _tint(m.dark, "7e8599"),
		"shipyard": _tint(m.dark, "768892"),
		"lockyard": _tint(m.dark, "7a7b94"),
		"stores": _tint(m.dark, "7b808c"),
	}
	for visual: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if visual.material_override != m.basalt or not visual.mesh is BoxMesh:
			continue
		var size := (visual.mesh as BoxMesh).size
		if size.y < 2.6 or maxf(size.x, size.z) < 2.4:
			continue
		var p := visual.global_position
		if p.x > 20.0:
			visual.material_override = looks.shipyard
		elif p.z < -20.0:
			visual.material_override = looks.lockyard
		elif p.z > 19.0 and p.x < -19.0:
			visual.material_override = looks.stores
		else:
			visual.material_override = looks.quay


## Close the bright pink horizon gap beneath the inverted sea with layered hazy silhouettes
## and a deep abyssal floor so sky never shows underneath the city.
static func _horizon_and_skyline(holder: Node3D, m: Dictionary) -> void:
	# Abyssal dark sea floor far below the catch net (unshaded: zero light cost).
	var abyss := StandardMaterial3D.new()
	abyss.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	abyss.albedo_color = Color("18162c")
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "abyssal_mist_floor"
	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(240.0, 240.0)
	floor_mesh.mesh = pmesh
	floor_mesh.position = Vector3(0.0, -5.8, -10.0)
	floor_mesh.material_override = abyss
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(floor_mesh)

	# Outer fogged sea-wall / mist shroud cylinder beyond the breakwater (y -8..32),
	# unshaded and front-culled (inside face only) so it blends cleanly at near-zero GPU cost.
	var shroud_mat := StandardMaterial3D.new()
	shroud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shroud_mat.albedo_color = Color("3c3258")
	shroud_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	var cyl := CylinderMesh.new()
	cyl.top_radius = 122.0
	cyl.bottom_radius = 122.0
	cyl.height = 40.0
	cyl.radial_segments = 24
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var shroud := MeshInstance3D.new()
	shroud.name = "horizon_mist_ring"
	shroud.mesh = cyl
	shroud.position = Vector3(0.0, 12.0, -10.0)
	shroud.material_override = shroud_mat
	shroud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(shroud)

	# Distant hanging cathedral spires & gables in the outer haze (unshaded, naturally fogged).
	var far_stone := StandardMaterial3D.new()
	far_stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	far_stone.albedo_color = Color("362d50")
	var far_roof := StandardMaterial3D.new()
	far_roof.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	far_roof.albedo_color = Color("2b2442")
	var out := Fittings.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4091
	for i in 28:
		var a := TAU * float(i) / 28.0 + rng.randf_range(-.04, .04)
		var r := rng.randf_range(78.0, 108.0)
		var x := cos(a) * r
		var z := sin(a) * r - 10.0
		var w := rng.randf_range(6.0, 11.0)
		var h := rng.randf_range(12.0, 25.0)
		out.box("stone", Vector3(x, 32.0 - h * .5, z), Vector3(w, h, w))
		out.rod("roof", Vector3(x, 32.0 - h, z), Vector3(x, 32.0 - h - w * 1.1, z), w * .56, 4, Color.WHITE, .15)
		if i % 4 == 0:
			out.rod("roof", Vector3(x, 32.0 - h - w * .8, z), Vector3(x, -4.0, z), .12, 4)
	out.build(holder, {"stone": far_stone, "roof": far_roof}, "far_hanging_spires", false, 165.0)


## Quay approach lanterns, high-wharf timber framing & knee braces, lock spandrel trim,
## and lock-seal gate plates.
static func _quay_and_wharves(root: Node3D, holder: Node3D, q: Dictionary, m: Dictionary) -> void:
	var out := Fittings.new()
	# Wind stair pile iron hoops & lantern cages around each glowing wick.
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var pos := Vector3(side * (3.6 + sin(float(i) * 1.8) * .67), 0.0, 29.5 - 3.0 * float(i))
			out.hoop("iron", pos + Vector3.UP * .88, .335, .09, .03, 12)
			out.hoop("iron", pos + Vector3.UP * .22, .335, .09, .03, 12)
			# Lantern mullions around the wick (y 0.95..1.42)
			for k in 4:
				var a := TAU * float(k) / 4.0 + PI * .25
				var o := Vector3(cos(a) * .24, 0.0, sin(a) * .24)
				out.rod("iron", pos + o + Vector3.UP * .94, pos + o + Vector3.UP * 1.44, .018, 4)
			out.rod("brass", pos + Vector3.UP * 1.51, pos + Vector3.UP * 1.72, .07, 6, Color.WHITE, .01)
		# High wharf & wharf_span heavy timber joists, cross-beams, iron tie-plates & diagonal knee-braces.
		# Keep all framing at y >= 3.25 or tight to the outer weigh-house piers so paths stay 100% open.
		var span_y := 3.92
		for dz: float in [-.88, .88]:
			out.box("timber", Vector3(side * 7.2, span_y - .16, dz), Vector3(8.4, .22, .18), Basis.IDENTITY, Color(.8, .75, .7))
		for ix in 6:
			var jx := side * (3.5 + float(ix) * 1.55)
			out.box("timber", Vector3(jx, span_y - .18, 0.0), Vector3(.18, .20, 2.35), Basis.IDENTITY, Color(.76, .72, .68))
			out.box("iron", Vector3(jx, span_y - .06, 1.12), Vector3(.24, .18, .05))
			out.box("iron", Vector3(jx, span_y - .06, -1.12), Vector3(.24, .18, .05))
		# Heavy diagonal struts bracing the high wharf deck down into the weigh-house piers (x = ±14.6).
		for dz: float in [-1.55, 1.55]:
			out.rod("timber", Vector3(side * 14.4, 2.35, dz), Vector3(side * 11.4, 3.82, dz), .14, 6)
			out.rod("iron", Vector3(side * 14.4, 2.65, dz * .65), Vector3(side * 12.2, 3.82, dz * .65), .05, 6)
		# High wharf outer rim timber & bollards
		for dz: float in [-1.95, 1.95]:
			out.box("timber", Vector3(side * 13.0, 4.18, dz), Vector3(4.1, .16, .16))
		# Coiled rope & barrel beside the high wharf wick stands (far outer corners)
		out.hoop("paint", Vector3(side * 14.2, 4.18, -1.35), .28, .09, .08, 12)
		out.hoop("paint", Vector3(side * 14.2, 4.26, -1.35), .22, .08, .07, 12)
		# Mooring rings on the four big stone mooring columns (x=±12, z=±12)
		for mz: float in [-12.0, 12.0]:
			out.hoop("iron", Vector3(side * 12.0, 1.15, mz), .74, .14, .05, 12, 6)
			out.hoop("iron", Vector3(side * 12.0, 3.6, mz), .74, .14, .05, 12, 6)
			# Lantern cage around mooring lamp (y 6.0..7.2)
			for k in 6:
				var a := TAU * float(k) / 6.0
				var o := Vector3(cos(a) * .66, 0.0, sin(a) * .66)
				out.rod("iron", Vector3(side * 12.0, 5.95, mz) + o, Vector3(side * 12.0, 7.22, mz) + o, .035, 5)
		# Quay stone bollards & stacked dockside crates near outer corners (well clear of walkways & patrols)
		for bz: float in [-14.2, 14.2]:
			out.rod("iron", Vector3(side * 14.4, 0.0, bz), Vector3(side * 14.4, .72, bz), .2, 8, Color.WHITE, .15)
			out.rod("brass", Vector3(side * 14.4, .72, bz), Vector3(side * 14.4, .82, bz), .22, 8, Color.WHITE, .18)
		# Lock spandrel blind arches, string course & plinth mouldings (at z = -18.1)
		out.box("stone", Vector3(side * 9.75, 3.6, -18.02), Vector3(13.4, .28, .24))
		out.box("stone", Vector3(side * 9.75, 6.65, -18.0), Vector3(13.4, .34, .32))
		out.box("stone", Vector3(side * 9.75, .35, -18.02), Vector3(13.4, .7, .26))
		# Breakwater stone buttresses along the inner face of the outer walls so they read as harbour walls.
		for bi in 9:
			var bz := -52.0 + float(bi) * 11.0
			out.box("stone", Vector3(side * 61.6, 1.0, bz), Vector3(1.1, 11.8, 1.4))
			out.box("aged_brass", Vector3(side * 61.5, 7.05, bz), Vector3(1.4, .28, 1.6))

	# Quay cover walls: timber fenders & iron corner brackets.
	for side: float in [-1.0, 1.0]:
		for x: float in [-6.0, 6.0]:
			for dx: float in [-1.45, 0.0, 1.45]:
				out.box("iron", Vector3(x + dx, .62, side * 9.0), Vector3(.12, 1.24, .92))
				out.rivet("aged_brass", Vector3(x + dx, 1.0, side * 9.46), Vector3(0, 0, side), .035)
				out.rivet("aged_brass", Vector3(x + dx, .3, side * 9.46), Vector3(0, 0, side), .035)

	# Heavy timber & iron headstock beam above the giant North Bell at (0, 14.6, -18.5).
	out.box("timber", Vector3(0.0, 14.75, -18.5), Vector3(7.6, .85, 1.15))
	for side: float in [-1.0, 1.0]:
		out.box("iron", Vector3(side * 2.2, 14.75, -18.5), Vector3(.32, 1.02, 1.32))
		out.rod("iron", Vector3(side * 3.6, 14.75, -18.5), Vector3(side * 12.0, 10.6, -18.5), .09, 6)
	out.build(holder, m, "quay_wharf_dressing", false, 68.0)

	# Lock seal gate: heavy riveted iron plates & horizontal cross-bars riding on q.lock.
	var lock_node := q.get("lock") as Node3D
	if is_instance_valid(lock_node):
		var gf := Fittings.new()
		for row in 3:
			var y := -1.8 + float(row) * 1.8
			gf.box("steel", Vector3(0.0, y, .35), Vector3(5.8, .28, .08))
			for k in 9:
				gf.rivet("aged_brass", Vector3(-2.4 + float(k) * .6, y, .40), Vector3.BACK, .048)
		for col in [-2.2, 0.0, 2.2]:
			gf.box("iron", Vector3(col, 0.0, .34), Vector3(.26, 5.8, .07))
		gf.build(lock_node, m, "lock_seal_plates")


## Dress the Hesk raft: bevelled forged name-iron with lifting ring, caged ship's lantern,
## brass rubbing strakes, and corner mooring cleats.
static func _hesk_raft(q: Dictionary, m: Dictionary) -> void:
	var boat := q.get("boat") as Node3D
	if is_instance_valid(boat):
		var out := Fittings.new()
		for side: float in [-1.0, 1.0]:
			out.box("timber", Vector3(side * 2.94, -.04, 0.0), Vector3(.14, .26, 5.95), Basis.IDENTITY, Color(.72, .68, .64))
			out.box("timber", Vector3(0.0, -.04, side * 2.94), Vector3(5.95, .26, .14), Basis.IDENTITY, Color(.72, .68, .64))
			for end: float in [-1.0, 1.0]:
				var c := Vector3(side * 2.65, .06, end * 2.65)
				out.box("iron", c, Vector3(.28, .08, .28))
				out.rod("aged_brass", c + Vector3(-.18, .06, 0.0), c + Vector3(.18, .06, 0.0), .035, 6)
		# Brass mast base collar & belaying pin ring
		out.hoop("aged_brass", Vector3(0.0, .09, -1.75), .16, .18, .06, 12)
		out.hoop("iron", Vector3(0.0, 1.05, -1.75), .13, .08, .04, 12)
		out.build(boat, m, "hesk_trim")

	var iron := q.get("iron") as Node3D
	if is_instance_valid(iron):
		var vis := _look(iron)
		if vis:
			vis.visible = false
		# Forged iron name-weight: tapered anvil-block with brass strap, rivets & lifting ring.
		var wf := Fittings.new()
		wf.box("steel", Vector3(0.0, -.12, 0.0), Vector3(.68, .68, .36))
		wf.box("iron", Vector3(0.0, -.44, 0.0), Vector3(.78, .12, .44))
		wf.box("iron", Vector3(0.0, .24, 0.0), Vector3(.56, .18, .30))
		wf.box("aged_brass", Vector3(0.0, -.08, 0.0), Vector3(.72, .11, .40))
		for sx: float in [-.22, .22]:
			for sy: float in [-.28, .08]:
				wf.rivet("aged_brass", Vector3(sx, sy, .19), Vector3.BACK, .032)
				wf.rivet("aged_brass", Vector3(sx, sy, -.19), Vector3.FORWARD, .032)
		# Top lifting loop
		wf.rod("aged_brass", Vector3(-.12, .33, 0.0), Vector3(-.12, .50, 0.0), .032, 6)
		wf.rod("aged_brass", Vector3(.12, .33, 0.0), Vector3(.12, .50, 0.0), .032, 6)
		wf.rod("aged_brass", Vector3(-.13, .50, 0.0), Vector3(.13, .50, 0.0), .035, 6)
		wf.build(iron, m, "forged_name_iron")

	var lantern := q.get("lantern") as Node3D
	if is_instance_valid(lantern):
		var lf := Fittings.new()
		lf.box("iron", Vector3(0.0, -.34, 0.0), Vector3(.52, .08, .52))
		lf.box("iron", Vector3(0.0, .34, 0.0), Vector3(.54, .08, .54))
		lf.rod("aged_brass", Vector3(0.0, .38, 0.0), Vector3(0.0, .58, 0.0), .24, 8, Color.WHITE, .04)
		for sx: float in [-.23, .23]:
			for sz: float in [-.23, .23]:
				lf.rod("iron", Vector3(sx, -.33, sz), Vector3(sx, .33, sz), .022, 5)
		lf.build(lantern, m, "hesk_lantern_cage")


## Customs House: shrouded ash figures, sagging velvet queue ropes + finials, pivoted barrier arm,
## teller brass grilles, counter clutter, open cage bars, and bonded wall shelving/crates.
static func _customs(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	# Replace crude cylinder-stack hollow_queuer bodies with lightweight draped ash silhouettes.
	var ash_cloth := _tint(m.stone, "9d958c")
	var shroud_mesh := _shroud_mesh()
	for node in root.get_children():
		if not node.has_meta("queuer"):
			continue
		var place: int = node.get_meta("queuer")
		var soul: String = ["queuer_d", "queuer_c", "queuer_d", "queuer_a", "queuer_b", "queuer_a"][place]
		if preload("res://scripts/cast.gd").swap(node, soul, 1.34 if place < 3 else 1.78) != null:
			continue
		for child in node.get_children():
			if child.name.begins_with("ash_"):
				var vis := _look(child)
				if vis:
					vis.visible = false
		var fig := MeshInstance3D.new()
		fig.name = "shrouded_queuer"
		fig.mesh = shroud_mesh
		fig.material_override = ash_cloth
		fig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fig.visibility_range_end = 36.0
		node.add_child(fig)

	var out := Fittings.new()
	# Queue posts: turned brass caps & sagging red velvet ropes between posts (-31, -28.5, -26).
	for z: float in [-12.0, -7.0, 7.0, 12.0]:
		for x: float in [-31.0, -28.5, -26.0]:
			out.rod("aged_brass", Vector3(x, .0, z), Vector3(x, .08, z), .18, 8, Color.WHITE, .12)
			out.rod("aged_brass", Vector3(x, .98, z), Vector3(x, 1.12, z), .10, 8, Color.WHITE, .04)
		for seg_x: float in [-31.0, -28.5]:
			var prev := Vector3(seg_x, .94, z)
			for s in range(1, 7):
				var f := float(s) / 6.0
				var sag := sin(f * PI) * .22
				var cur := Vector3(seg_x + f * 2.5, .94 - sag, z)
				out.rod("paint", prev, cur, .028, 6, Color("7c2824"))
				prev = cur

	# Pivoted Customs barrier boom (mounted on iron post at (-33.8, 0, -2.0) with counterweight!).
	out.rod("iron", Vector3(-33.8, 0.0, -2.1), Vector3(-33.8, 1.35, -2.1), .11, 8)
	out.box("iron", Vector3(-33.8, 1.32, -2.1), Vector3(.28, .26, .28))
	var pivot := Vector3(-33.8, 1.35, -2.1)
	var tip := Vector3(-33.8, 4.1, -.35)
	out.rod("timber", pivot, tip, .055, 6, Color(.82, .76, .7))
	# Red/white striped bands along the raised barrier arm
	for b in 6:
		var t0 := float(b) / 6.0
		var t1 := (float(b) + .5) / 6.0
		out.rod("paint", pivot.lerp(tip, t0), pivot.lerp(tip, t1), .06, 6, Color("8e2924") if b % 2 == 0 else Color("c8bca8"))
	# Counterweight iron box on the short tail end
	var tail := pivot + (pivot - tip).normalized() * .68
	out.rod("iron", pivot, tail, .045, 6)
	out.box("iron", tail, Vector3(.26, .32, .34))

	# Teller counter brass grilles, desk lamps, inkwells & stacked ledgers.
	for z: float in [-3.5, 3.5]:
		# Moulded counter plinth & overhang panels
		out.box("timber", Vector3(-33.36, .55, z), Vector3(.08, .92, 2.86), Basis.IDENTITY, Color(.72, .68, .64))
		out.box("aged_brass", Vector3(-33.4, 1.12, z), Vector3(1.28, .07, 3.08))
		# Vertical teller grille bars
		for k in 9:
			var gz := z - 1.2 + float(k) * .3
			out.rod("aged_brass", Vector3(-33.85, 1.15, gz), Vector3(-33.85, 4.05, gz), .018, 5)
		for gy: float in [1.9, 3.1]:
			out.box("aged_brass", Vector3(-33.85, gy, z), Vector3(.05, .05, 2.9))
		# Counter lamp hoods & open ledgers
		out.box("paint", Vector3(-33.6, 1.19, z + .55), Vector3(.38, .05, .52), Basis(Vector3.UP, .12), Color("887d6b"))
		out.rod("iron", Vector3(-33.55, 1.16, z - .8), Vector3(-33.55, 1.26, z - .8), .045, 6)

	# Wall shelving, bonded crates, archive boxes & pilasters along Customs north/south/office walls.
	# Keeps strictly against walls (within 0.75m of wall face) and clears doorways & inscriptions.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4119
	for sz: float in [-14.7, 14.7]:
		var inward := -signf(sz)
		for sx: float in [-30.0, -32.2, -37.2, -41.5, -46.0]:
			if sz > 0 and absf(sx + 37.0) < 1.5:
				continue
			# Timber archive rack with ledger stacks
			out.box("timber", Vector3(sx, 1.4, sz), Vector3(2.2, 2.8, .55), Basis.IDENTITY, Color(.78, .72, .68))
			for row in 4:
				var ry := .45 + float(row) * .68
				out.box("timber", Vector3(sx, ry, sz + inward * .26), Vector3(2.15, .06, .48))
				for k in 5:
					if rng.randf() < .78:
						var bx := sx - .85 + float(k) * .42
						var bh := rng.randf_range(.28, .44)
						out.box("paint", Vector3(bx, ry + .03 + bh * .5, sz + inward * .24), Vector3(.32, bh, .34), Basis(Vector3.UP, rng.randf_range(-.08, .08)), Color("6a4f3b") if k % 2 == 0 else Color("54433a"))
	# Office partition wall timber wainscot & pilasters (faces z = ±5.25; clear of door x = -42..-40).
	for wz: float in [-4.76, 4.76, -5.24, 5.24]:
		for px: float in [-49.0, -45.5, -42.2, -39.8, -35.5]:
			out.box("timber", Vector3(px, 3.4, wz), Vector3(.22, 6.8, .12), Basis.IDENTITY, Color(.7, .66, .64))
		# Split horizontal rails cleanly around the doorway at x = -42..-40
		out.box("timber", Vector3(-46.0, 1.15, wz), Vector3(7.6, .1, .08))
		out.box("timber", Vector3(-37.0, 1.15, wz), Vector3(5.6, .1, .08))
		out.box("timber", Vector3(-43.0, 3.58, wz), Vector3(13.0, .14, .10))

	# Bonded evidence barrels & tied crates along west evidence wall & hall corners.
	for spot: Vector3 in [Vector3(-58.2, 0.0, 9.2), Vector3(-58.2, 0.0, 10.3), Vector3(-58.2, 0.0, 13.8), Vector3(-35.2, 0.0, 13.8), Vector3(-35.2, 0.0, -13.8)]:
		out.rod("timber", spot, spot + Vector3.UP * .92, .36, 10)
		out.hoop("iron", spot + Vector3.UP * .22, .375, .07, .025, 10)
		out.hoop("iron", spot + Vector3.UP * .70, .375, .07, .025, 10)

	# Roof beam corbels & iron tie-rods overhead in Customs (y = 6.5..7.2).
	for x: float in [-56.0, -48.0, -40.0, -32.0, -25.0]:
		for sz: float in [-14.8, 14.8]:
			out.rod("timber", Vector3(x, 5.6, sz), Vector3(x, 7.0, sz - signf(sz) * 1.4), .14, 6)
			out.box("iron", Vector3(x, 7.05, sz - signf(sz) * .6), Vector3(.56, .24, .34))

	# Hanging chains from the Customs inverted rooftops up to the real sky_sea at y=32.
	for rpos: Vector3 in [Vector3(-54, 0, -10), Vector3(-45, 0, 9), Vector3(-36, 0, -6), Vector3(-28, 0, 11), Vector3(-50, 0, 2), Vector3(-30, 0, -12)]:
		out.rod("iron", rpos + Vector3.UP * 18.8, rpos + Vector3.UP * 32.0, .09, 6)

	out.build(holder, m, "customs_dressing", false, 44.0)


## Hanging Shipyard: curved clinker shipwright hull detailing on Bell-Slip IV & the inverted hulk,
## gantry timber joists & knee-braces, bulkhead iron strapping, and dockside timber/barrels.
static func _shipyard(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	# 1. Dress Bell-Slip IV directly on its moving ship node so all details launch & crash with it!
	var ship := root.get_node_or_null("bell_slip_vessel") as Node3D
	if is_instance_valid(ship):
		var sf := Fittings.new()
		# Clinker-stepped stern gallery, raked sternpost, carved oak rudder with brass pintles.
		sf.box("timber", Vector3(-6.95, .95, 0.0), Vector3(.55, 1.35, 2.75), Basis(Vector3.BACK, .14), Color(.76, .7, .65))
		sf.box("aged_brass", Vector3(-7.22, 1.55, 0.0), Vector3(.18, .16, 2.85))
		sf.box("aged_brass", Vector3(-7.05, .35, 0.0), Vector3(.18, .14, 2.8))
		# Stern mullioned gallery windows (dark frame + recessed warm leaded glass panes)
		for sz: float in [-.85, 0.0, .85]:
			sf.box("iron", Vector3(-7.18, .98, sz), Vector3(.08, .72, .62))
			sf.box("aged_brass", Vector3(-7.22, .98, sz), Vector3(.04, .70, .05))
			sf.box("aged_brass", Vector3(-7.22, .98, sz), Vector3(.04, .05, .60))
		# Stern rudder blade & pintle straps hanging below the transom
		sf.box("timber", Vector3(-6.2, -1.05, 0.0), Vector3(.95, 1.45, .18), Basis.IDENTITY, Color(.68, .62, .56))
		for ry: float in [-.65, -1.15, -1.55]:
			sf.box("iron", Vector3(-5.95, ry, 0.0), Vector3(.65, .10, .24))
		# Tapered clinker bow strakes & curved rubbing wales fairing into the ram-prow.
		for side: float in [-1.0, 1.0]:
			for tier in 3:
				var ty := -.55 + float(tier) * .48
				var tz := side * (1.28 + float(tier) * .28)
				sf.box("timber", Vector3(5.35, ty, tz * .76), Vector3(2.2, .38, .22), Basis(Vector3.UP, side * .38), Color(.82, .76, .7))
				sf.box("aged_brass", Vector3(0.0, ty + .15, tz), Vector3(11.2, .08, .08))
			# Lashed iron bow anchors on both flanks
			sf.rod("iron", Vector3(4.9, -.15, side * 1.65), Vector3(4.9, -1.15, side * 1.65), .07, 6)
			sf.rod("iron", Vector3(4.45, -.95, side * 1.65), Vector3(5.35, -.95, side * 1.65), .06, 6)
			sf.rod("aged_brass", Vector3(4.9, .0, side * 1.65), Vector3(4.9, .18, side * 1.65), .10, 6)
			# Curved wooden knees along the upper hull ribs
			for rx: float in [-4.5, -2.5, -0.5, 1.5, 3.5]:
				sf.rod("iron", Vector3(rx, -1.05, side * .62), Vector3(rx, .25, side * 1.88), .09, 6)
				sf.rivet("aged_brass", Vector3(rx, .85, side * 1.98), Vector3(0, 0, side), .045)
		# Lantern cages around bow_lamp_core & stern_lamp_core
		for lp: Vector3 in [Vector3(6.2, 1.35, 0.0), Vector3(-6.4, 1.9, 0.0)]:
			sf.rod("iron", lp - Vector3.UP * .25, lp - Vector3.UP * .32, .26, 8)
			sf.rod("aged_brass", lp + Vector3.UP * .24, lp + Vector3.UP * .46, .28, 8, Color.WHITE, .04)
			for k in 4:
				var a := TAU * float(k) / 4.0 + PI * .25
				var o := Vector3(cos(a) * .25, 0.0, sin(a) * .25)
				sf.rod("iron", lp + o - Vector3.UP * .25, lp + o + Vector3.UP * .25, .022, 4)
		sf.build(ship, m, "bell_slip_shipwright")
		# Warm leaded stern gallery windows on Bell-Slip IV
		var win_mat := _lit_window("ff9c42", 1.25)
		var wbox := BoxMesh.new()
		wbox.size = Vector3(.06, .62, .52)
		for sz: float in [-.85, 0.0, .85]:
			var w := MeshInstance3D.new()
			w.name = "stern_window"
			w.mesh = wbox
			w.material_override = win_mat
			w.position = Vector3(-7.20, .98, sz)
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ship.add_child(w)

	# 2. Dress the inverted hulk Tide-Wright so it reads as an inverted wooden ship hull.
	var hulk := root.get_node_or_null("inverted_hulk_tide_wright") as Node3D
	if is_instance_valid(hulk):
		var hf := Fittings.new()
		for side: float in [-1.0, 1.0]:
			for rx: float in [-3.5, -1.2, 1.2, 3.5]:
				hf.rod("iron", Vector3(rx, -.95, side * .52), Vector3(rx, .45, side * 1.68), .08, 6)
			hf.box("timber", Vector3(4.6, .0, side * 1.15), Vector3(2.0, .85, .24), Basis(Vector3.UP, side * .35), Color(.76, .72, .68))
		hf.box("timber", Vector3(-5.2, -.35, 0.0), Vector3(.85, 1.2, .16))
		hf.build(hulk, m, "hulk_shipwright")

	# 3. Gantry underside timber joists, knee-braces, wall pilasters, mooring rings & dockside stores.
	var out := Fittings.new()
	for side: float in [-1.0, 1.0]:
		var gz_min := -10.3 if side < 0.0 else 6.0
		var gz_max := -6.0 if side < 0.0 else 10.3
		var gz_mid := (gz_min + gz_max) * .5
		# Longitudinal girders & cross joists under gantry_deck (y = 2.86..3.04)
		for gx: float in [41.6, 43.2, 44.8, 46.4, 48.0]:
			out.box("timber", Vector3(gx, 2.88, gz_mid), Vector3(.22, .26, 4.4), Basis.IDENTITY, Color(.74, .68, .64))
		for gz: float in [gz_min + .25, gz_max - .25]:
			out.box("timber", Vector3(44.75, 2.74, gz), Vector3(7.4, .22, .22), Basis.IDENTITY, Color(.7, .65, .62))
		# Diagonal knee braces from the gantry posts up into the joists
		for cx: float in [41.4, 48.1]:
			var cz := -10.1 if side < 0.0 else 10.1
			out.rod("iron", Vector3(cx, 1.9, cz), Vector3(cx, 2.85, cz - side * 1.25), .075, 6)
			out.rod("iron", Vector3(cx, 1.9, cz), Vector3(cx + (1.1 if cx < 44.0 else -1.1), 2.85, cz), .075, 6)
		# Wall plinths, string courses & iron mooring rings along shipyard_wall_north & south
		var wz := side * 15.35
		out.box("stone", Vector3(41.0, .42, wz), Vector3(38.0, .84, .34))
		out.box("stone", Vector3(41.0, 5.4, wz), Vector3(38.0, .28, .28))
		out.box("stone", Vector3(41.0, 9.2, wz), Vector3(38.0, .28, .28))
		for mx: float in [29.0, 36.5, 44.0, 53.0]:
			out.box("iron", Vector3(mx, 1.25, wz - side * .18), Vector3(.34, .34, .08))
			out.hoop("aged_brass", Vector3(mx, 1.15, wz - side * .25), .16, .05, .05, 10)
	# Shipwright stacked timbers & coiled anchor chains tucked along south-west & east walls (clear of paths)
	for spot: Array in [
		[Vector3(24.5, 0.0, 14.2), 0.08], [Vector3(28.5, 0.0, 14.3), -0.05],
		[Vector3(58.4, 0.0, -8.5), 0.1], [Vector3(58.4, 0.0, 8.5), -0.1],
	]:
		var p: Vector3 = spot[0]
		var turn := Basis(Vector3.UP, float(spot[1]))
		for row in 2:
			for k in 3:
				out.box("timber", p + turn * Vector3(0.0, .18 + float(row) * .34, (float(k) - 1.0) * .36), Vector3(2.4, .30, .30), turn, Color(.76, .72, .68))
	out.build(holder, m, "shipyard_dressing", false, 52.0)


## Lockyard: monumental wrought-iron Great Lock escutcheon & boltwork, vaulted iron Lock-Arches,
## turned brass tumbler collars, carved key-bed anvil, panelled Orchard Door, Caelen's workshop
## tool-wall & drum cradle, and overhead iron storm-chains linking to the inverted ocean.
static func _lockyard(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()

	# 1. THE GREAT LOCK at (0, 4, -63.2) — monumental riveted iron plate, geared escutcheon,
	#    boltwork bars, gothic surround, and recessed keyhole collar.
	var lock_z := -62.90
	# Outer stepped gothic stone & iron surround pilasters
	for side: float in [-1.0, 1.0]:
		out.box("stone", Vector3(side * 6.3, 4.1, lock_z + .18), Vector3(1.1, 8.2, .65))
		out.box("aged_brass", Vector3(side * 6.3, 8.25, lock_z + .22), Vector3(1.3, .28, .8))
		out.pinnacle("stone", Vector3(side * 6.3, 8.38, lock_z + .18), .85, 2.2)
		# Heavy iron locking bolts shooting horizontally from the central escutcheon
		for by: float in [2.2, 4.1, 6.0]:
			out.box("steel", Vector3(side * 3.85, by, lock_z + .16), Vector3(4.2, .34, .22))
			out.box("iron", Vector3(side * 5.2, by, lock_z + .20), Vector3(.45, .52, .28))
			for rk in 5:
				out.rivet("aged_brass", Vector3(side * (2.2 + float(rk) * .68), by, lock_z + .28), Vector3.BACK, .055)
	# Moulded top cornice & arched hood over the Great Lock
	out.box("steel", Vector3(0.0, 7.95, lock_z + .18), Vector3(12.8, .42, .45))
	out.box("aged_brass", Vector3(0.0, 7.68, lock_z + .24), Vector3(12.2, .14, .22))
	# Border rivet frame around the entire 12x8 iron face
	for i in 15:
		var rx := -5.6 + float(i) * .8
		out.rivet("aged_brass", Vector3(rx, 7.55, lock_z + .04), Vector3.BACK, .055)
		out.rivet("aged_brass", Vector3(rx, .45, lock_z + .04), Vector3.BACK, .055)
	# Concentric geared brass & iron escutcheon wheel framing the keyhole at (0, 4.4, lock_z)
	var center := Vector3(0.0, 4.4, lock_z + .14)
	for i in 24:
		var a := TAU * float(i) / 24.0
		var dir := Vector3(cos(a), sin(a), 0.0)
		var turn := Basis(Vector3.BACK, a)
		out.box("aged_brass", center + dir * 2.15, Vector3(.26, .62, .22), turn)
		if i % 2 == 0:
			out.box("steel", center + dir * 2.48, Vector3(.28, .22, .18), turn)
		out.rivet("iron", center + dir * 2.15 + Vector3(0, 0, .12), Vector3.BACK, .045)
	# Inner bronze keyhole collar moulding (deep frame around the recessed glowing keyhole)
	for i in 16:
		var a := TAU * float(i) / 16.0
		if sin(a) < -.72:
			continue
		var p := Vector3(cos(a) * .96, 4.9 + sin(a) * .96, lock_z + .20)
		out.box("aged_brass", p, Vector3(.22, .42, .28), Basis(Vector3.BACK, a))
	for side: float in [-1.0, 1.0]:
		out.box("aged_brass", Vector3(side * .44, 3.25, lock_z + .20), Vector3(.20, 2.35, .28))
	out.box("aged_brass", Vector3(0.0, 2.12, lock_z + .20), Vector3(1.12, .22, .28))

	# 2. KEY BED anvil plinth at (0, 0, -59.7)
	var kb := Vector3(0.0, 0.0, -59.7)
	out.box("stone", kb + Vector3(0, .14, 0), Vector3(3.6, .28, 1.6))
	out.box("aged_brass", kb + Vector3(0, .92, 0), Vector3(3.32, .10, 1.32))
	for side: float in [-1.0, 1.0]:
		out.box("iron", kb + Vector3(side * 1.48, .52, 0.0), Vector3(.28, .92, 1.36))
		out.rivet("aged_brass", kb + Vector3(side * 1.48, .72, .69), Vector3.BACK, .045)
		out.box("aged_brass", kb + Vector3(side * .75, 1.02, 0.0), Vector3(.12, .12, 1.15))

	# 3. ORCHARD DOOR at (-11.5, 0, -63.3) — gothic pointed arch, panelled oak, iron hinges, knocker!
	var od := Vector3(-11.5, 0.0, -63.28)
	for side: float in [-1.0, 1.0]:
		out.box("stone", od + Vector3(side * 1.72, 2.2, .16), Vector3(.48, 4.4, .46))
		out.rod("stone", od + Vector3(side * 1.5, .0, .28), od + Vector3(side * 1.5, 4.2, .28), .11, 8)
		# Pointed gable trim above door
		out.box("aged_brass", od + Vector3(side * .92, 4.78, .24), Vector3(2.15, .18, .28), Basis(Vector3.BACK, side * -.46))
	out.rod("aged_brass", od + Vector3(0, 5.18, .24), od + Vector3(0, 5.75, .24), .10, 6, Color.WHITE, .01)
	var od_leaf := root.get_node_or_null("orchard_door") as Node3D
	if is_instance_valid(od_leaf):
		var df := Fittings.new()
		for px: float in [-.85, -.28, .28, .85]:
			df.box("timber", Vector3(px, 0.0, .12), Vector3(.50, 3.65, .05), Basis.IDENTITY, Color(.72, .66, .62))
		for hy: float in [-1.35, 0.0, 1.35]:
			df.box("iron", Vector3(0.0, hy, .16), Vector3(2.72, .16, .06))
			for rx: float in [-1.1, -.55, 0.0, .55, 1.1]:
				df.rivet("aged_brass", Vector3(rx, hy, .20), Vector3.BACK, .035)
		df.hoop("aged_brass", Vector3(.75, -.15, .21), .18, .05, .05, 12)
		df.build(od_leaf, m, "orchard_door_panels")

	# 4. THE FOUR LOCK-ARCH SHELTERS — plinth bases, curved arched iron braces, roof cornices,
	#    and caged marine lantern housings around each shelter_lens.
	for r: Rect2 in [Rect2(-7, -42, 4, 4), Rect2(3, -42, 4, 4), Rect2(-8, -57, 4, 4), Rect2(4, -57, 4, 4)]:
		var c := r.get_center()
		# Roof cornice & pyramidal hip cap so shelters aren't flat cardboard lids
		out.box("steel", Vector3(c.x, 3.92, c.y), Vector3(4.35, .14, 4.35))
		out.box("iron", Vector3(c.x, 4.12, c.y), Vector3(3.4, .28, 3.4))
		out.box("aged_brass", Vector3(c.x, 4.30, c.y), Vector3(2.2, .12, 2.2))
		# Caged lamp guard under shelter_lens (center c.x, 3.42, c.y)
		out.hoop("iron", Vector3(c.x, 3.42, c.y), .69, .20, .06, 12, 6)
		for k in 2:
			var turn := Basis(Vector3.UP, PI * .5 * float(k))
			out.box("iron", Vector3(c.x, 3.32, c.y), Vector3(1.36, .045, .055), turn)
		# Corner plinths, capitals & diagonal arched braces under the roof
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var px := c.x + corner.x * 1.8
			var pz := c.y + corner.y * 1.8
			out.box("stone", Vector3(px, .22, pz), Vector3(.52, .44, .52))
			out.box("aged_brass", Vector3(px, 3.42, pz), Vector3(.46, .16, .46))
			# Knee braces along both X and Z edges (all above y = 2.65)
			out.rod("iron", Vector3(px, 2.75, pz), Vector3(px - corner.x * .95, 3.52, pz), .06, 6)
			out.rod("iron", Vector3(px, 2.75, pz), Vector3(px, 3.52, pz - corner.y * .95), .06, 6)
		# Threshold kerb plates framing shelter_sill
		for side: float in [-1.0, 1.0]:
			out.box("iron", Vector3(c.x, .015, c.y + side * 2.0), Vector3(4.06, .03, .22))

	# 5. THE THREE GIANT TUMBLER SOCKETS & TURNED COLLARS ON THE PINS.
	for base: Vector3 in [Vector3(-10, 0, -44), Vector3(0, 0, -51), Vector3(10, 0, -44)]:
		out.hoop("aged_brass", base + Vector3(0, .82, 0), .93, .14, .09, 16, 8)
		out.hoop("iron", base + Vector3(0, .14, 0), 1.04, .28, .16, 16)
		for k in 4:
			var a := TAU * float(k) / 4.0 + PI * .25
			var d := Vector3(cos(a), 0.0, sin(a))
			out.box("steel", base + d * .92 + Vector3(0, .55, 0), Vector3(.26, .75, .26), Basis(Vector3.UP, -a))
	# Mount turned brass collars & key-notches directly on each tumbler_pin so they ride vertically!
	for node in root.get_children():
		if node.has_meta("tumbler_pin"):
			var pf := Fittings.new()
			for py: float in [-1.1, -.35, .45, 1.25]:
				pf.hoop("iron", Vector3(0, py, 0), .38, .12, .05, 14, 7)
			pf.rod("aged_brass", Vector3(0, 1.78, 0), Vector3(0, 2.08, 0), .42, 12, Color.WHITE, .16)
			pf.box("steel", Vector3(0, .1, .35), Vector3(.12, 2.4, .08))
			pf.build(node, m, "tumbler_pin_trim")

	# 6. CAELEN'S WORKSHOP (west, x = -15.4..-6.2, z = -35.8..-22.5) & EAST LAMP-ROOM.
	# Bench leg frame, vise screw handle, brass calipers, hanging key-rack & shelves on west wall.
	var bench := Vector3(-13.0, 0.0, -26.8)
	out.box("iron", bench + Vector3(-1.2, 1.12, .34), Vector3(.44, .18, .14))
	out.rod("aged_brass", bench + Vector3(-1.45, 1.12, .44), bench + Vector3(-.95, 1.12, .44), .024, 6)
	out.box("timber", bench + Vector3(0, 1.03, 0), Vector3(3.52, .08, 1.22), Basis.IDENTITY, Color(.82, .74, .66))
	# Workshop wall tool-board & hanging key-blanks along west wall (clear of Trial Piece board)
	out.box("timber", Vector3(-15.32, 1.95, -31.8), Vector3(.08, 1.55, 2.4), Basis.IDENTITY, Color(.68, .62, .56))
	for ki in 6:
		var kz := -32.8 + float(ki) * .40
		out.rod("aged_brass", Vector3(-15.22, 2.35, kz), Vector3(-15.22, 1.75 - float(ki % 3) * .12, kz), .024, 5)
		out.hoop("aged_brass", Vector3(-15.22, 2.42, kz), .07, .025, .025, 8)
		out.box("iron", Vector3(-15.22, 1.80 - float(ki % 3) * .12, kz + .06), Vector3(.02, .12, .09))
	# Shelves & oil bottles along north workshop wall (z = -35.6, x = -14.8..-7.5)
	for sy: float in [1.15, 2.05]:
		out.box("timber", Vector3(-10.2, sy, -35.42), Vector3(4.8, .08, .55))
	for bi in 7:
		var bx := -12.2 + float(bi) * .62
		out.rod("copper", Vector3(bx, 1.19, -35.4), Vector3(bx, 1.52 + float(bi % 3) * .08, -35.4), .09, 8)
		out.box("timber", Vector3(bx, 2.26, -35.4), Vector3(.42, .34, .38), Basis(Vector3.UP, float(bi) * .2), Color(.76, .7, .64))
	# Test ward drum iron A-frame cradle & hand-crank wheel at DRUM (-13.2, 0, -34.2)
	var dr := Vector3(-13.2, 0.0, -34.2)
	for sx: float in [-.68, .68]:
		out.box("iron", dr + Vector3(sx, .52, 0.0), Vector3(.12, 1.04, .76))
		out.hoop("aged_brass", dr + Vector3(sx * .92, 1.0, 0.0), .57, .08, .05, 14)
	# Crank wheel on +X side of drum
	out.rod("iron", dr + Vector3(.66, 1.0, 0.0), dr + Vector3(.96, 1.0, 0.0), .055, 8)
	for k in 6:
		var a := TAU * float(k) / 6.0
		out.rod("aged_brass", dr + Vector3(.92, 1.0, 0.0), dr + Vector3(.92, 1.0 + cos(a) * .36, sin(a) * .36), .022, 5)
	# Overhead timber rafters inside both workshops (y = 3.92)
	for side: float in [-1.0, 1.0]:
		for rz: float in [-24.5, -27.5, -30.5, -33.5]:
			out.box("timber", Vector3(side * 10.9, 3.88, rz), Vector3(9.4, .22, .22), Basis.IDENTITY, Color(.72, .66, .62))
	# East lamp-room winch wheel & oil feed pipes at BARGE_LINE (14.0, 0.7, -30.0)
	var wl := Vector3(14.0, .7, -30.0)
	out.rod("iron", wl + Vector3(-.65, .1, 0), wl + Vector3(-.92, .1, 0), .05, 8)
	for k in 8:
		var a := TAU * float(k) / 8.0
		out.rod("aged_brass", wl + Vector3(-.88, .1, 0), wl + Vector3(-.88, .1 + cos(a) * .48, sin(a) * .48), .025, 5)
	out.pipe("copper", [wl + Vector3(0, .7, .42), wl + Vector3(0, 3.85, .42), wl + Vector3(1.2, 3.85, .42)], .065, 8)

	# 7. OVERHEAD LOCKYARD IRON ARCH RIBS & STORM CHAINS linking the yard walls up to the sky_sea.
	for az: float in [-38.0, -46.0, -54.0]:
		# High wrought-iron tie-truss across the yard at y = 8.4 (clear above walls, framing the sea above)
		out.box("iron", Vector3(0.0, 8.6, az), Vector3(31.4, .34, .34))
		out.box("aged_brass", Vector3(0.0, 8.38, az), Vector3(31.4, .10, .40))
		for side: float in [-1.0, 1.0]:
			out.rod("iron", Vector3(side * 15.4, 5.8, az), Vector3(side * 10.8, 8.5, az), .14, 6)
			out.rod("iron", Vector3(side * 12.2, 8.6, az), Vector3(side * 12.2, 31.8, az), .09, 6)
	# Wall buttress ribs & plinths along lockyard west/east walls (y = 0..6)
	for side: float in [-1.0, 1.0]:
		for bz: float in [-38.0, -44.0, -50.0, -56.0, -61.0]:
			out.box("stone", Vector3(side * 15.25, 3.0, bz), Vector3(.55, 6.0, .65))
			out.box("aged_brass", Vector3(side * 15.22, 6.08, bz), Vector3(.72, .18, .82))
	# Cages around witness_lanterns
	for i in 8:
		var x := -13.0 if i % 2 == 0 else 13.0
		var z := -38.0 - float(i / 2) * 5.0
		out.rod("iron", Vector3(x, 3.18, z), Vector3(x, 3.36, z), .26, 8, Color.WHITE, .04)
		out.rod("iron", Vector3(x, 2.70, z), Vector3(x, 2.64, z), .24, 8)
		for k in 4:
			var a := TAU * float(k) / 4.0
			var o := Vector3(cos(a) * .22, 0.0, sin(a) * .22)
			out.rod("iron", Vector3(x, 2.70, z) + o, Vector3(x, 3.20, z) + o, .016, 4)

	out.build(holder, m, "lockyard_dressing", false, 58.0)


## Bonded Stores: damp plinths, barrel & crate racks along bare walls, ironwork on the weigh-house
## partition piers, and timber joists under the east upper balcony.
static func _stores(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	# North & south wall damp plinths & mid-height timber rail (x = -59.5..-20.5)
	for sz: float in [20.6, 37.4]:
		out.box("stone", Vector3(-40.0, .35, sz), Vector3(38.8, .70, .28))
		out.box("timber", Vector3(-40.0, 3.35, sz), Vector3(38.8, .18, .18))
	# Stacked bonded barrels & crates tucked cleanly along wall margins (clear of hatches, stairs, pan, winch)
	for spot: Vector3 in [
		Vector3(-54.8, 0.0, 21.5), Vector3(-53.6, 0.0, 21.5),
		Vector3(-50.8, 0.0, 36.4), Vector3(-49.6, 0.0, 36.4),
		Vector3(-21.6, 0.0, 21.6), Vector3(-21.6, 0.0, 36.2), Vector3(-23.0, 0.0, 36.2),
	]:
		out.rod("timber", spot, spot + Vector3.UP * .96, .38, 10)
		out.hoop("iron", spot + Vector3.UP * .22, .395, .07, .025, 10)
		out.hoop("iron", spot + Vector3.UP * .74, .395, .07, .025, 10)
	# Timber joists & iron brackets under the east balcony (y = 2.45..2.60)
	for bz: float in [23.8, 25.8, 27.8, 29.8, 31.8, 33.8]:
		out.box("timber", Vector3(-30.35, 2.48, bz), Vector3(2.5, .18, .18), Basis.IDENTITY, Color(.74, .7, .66))
	# Iron tie-plates & knee braces on Partition 1 piers (x = -47.0, z = 26.3 / 31.7)
	for pz: float in [26.3, 31.7]:
		out.box("iron", Vector3(-47.0, .35, pz), Vector3(.84, .70, .60))
		out.box("iron", Vector3(-47.0, 2.3, pz), Vector3(.80, .14, .56))
	out.build(holder, m, "stores_dressing", false, 38.0)


## Lightweight draped shrouded figure (~240 tris) for the waiting ash queuers in Customs.
static func _shroud_mesh() -> ArrayMesh:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [
		[0.0, .42, .38], [.28, .35, .32], [.72, .29, .26], [1.10, .31, .24],
		[1.26, .20, .18], [1.46, .18, .19], [1.62, .12, .13], [1.68, .01, .01],
	]
	var sides := 12
	for r in rings.size() - 1:
		for i in sides:
			var a0 := TAU * float(i) / float(sides)
			var a1 := TAU * float((i + 1) % sides) / float(sides)
			var f0 := 1.0 + (.08 if r < 3 else .02) * sin(a0 * 5.0)
			var f1 := 1.0 + (.08 if r < 3 else .02) * sin(a1 * 5.0)
			var p00 := Vector3(cos(a0) * rings[r][1] * f0, rings[r][0], sin(a0) * rings[r][2] * f0)
			var p10 := Vector3(cos(a1) * rings[r][1] * f1, rings[r][0], sin(a1) * rings[r][2] * f1)
			var p01 := Vector3(cos(a0) * rings[r + 1][1] * f0, rings[r + 1][0], sin(a0) * rings[r + 1][2] * f0)
			var p11 := Vector3(cos(a1) * rings[r + 1][1] * f1, rings[r + 1][0], sin(a1) * rings[r + 1][2] * f1)
			for v: Vector3 in [p00, p10, p01, p10, p11, p01]:
				out.add_vertex(v)
	out.index()
	out.generate_normals()
	return out.commit()


static func _lit_window(hex: String, strength := 1.35) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = LIT_WIN
	mat.set_shader_parameter("glow", Color(hex))
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("leaded", true)
	return mat


static func _tint(src: Material, hex: String) -> Material:
	if src is StandardMaterial3D:
		var mat: StandardMaterial3D = src.duplicate()
		mat.albedo_color = Color(hex)
		return mat
	return src


static func _look(part: Node) -> MeshInstance3D:
	if part is MeshInstance3D:
		return part
	for child in part.get_children():
		if child is MeshInstance3D:
			return child
	return null
