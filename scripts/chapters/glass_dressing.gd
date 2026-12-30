extends RefCounted

## Chapter IX's own finish: dressed Neo-Gothic masonry on perimeter canyon walls & tenements,
## leaded glass casement windows, Victorian checkpoint booth detailing, Mending House clinic
## wainscoting/specimen cabinets/instruments/layered coats, market awning brackets & newsstand,
## Skyrail pier capitals, rail-car brass coachwork & rose window, House of Accounts gothic
## buttresses, stone rose window, crocketed pinnacles, hooded glass tellers & Breach Gate arch.
## Nothing here collides or is read by the rules.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")
const LIT_WIN := preload("res://shaders/lit_window.gdshader")
const ROSE_WIN := preload("res://shaders/rose_window.gdshader")


static func build(game, root: Node3D) -> void:
	var holder := Node3D.new()
	holder.name = "glass_dressing"
	root.add_child(holder)
	var m: Dictionary = game.mats.duplicate()
	m.paint = Fittings.paint(.86)
	m.linen = Fittings.paint(.94)
	m.steel = _tint(m.iron, "8c96a4")
	m.aged_brass = _tint(m.brass, "c49d5a")
	m.trim_stone = _tint(m.stone, "8b8698")
	m.dark_stone = _tint(m.dark, "5b5c72")
	_walls(root, m)
	_perimeter_and_breach(holder, m)
	_market_and_courts(root, holder, m)
	_checkpoint(holder, m)
	_clinic(root, holder, m)
	_skyrail(root, holder, m)
	_crown(root, holder, m)


## Big basalt walls & tenements read as black nothing. Give them tinted coursed stonework.
static func _walls(root: Node3D, m: Dictionary) -> void:
	var looks := {
		"canyon": _tint(m.dark, "5d5c74"),
		"tenement": _tint(m.dark, "6c6378"),
		"counting": _tint(m.dark, "63667c"),
	}
	for visual: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if visual.material_override != m.basalt or not visual.mesh is BoxMesh:
			continue
		var size := (visual.mesh as BoxMesh).size
		if size.y < 2.5 or maxf(size.x, size.z) < 2.5:
			continue
		var p := visual.global_position
		if absf(p.x) > 58.0 or p.z < -56.5 or p.z > 46.5:
			visual.material_override = looks.canyon
		elif absf(p.x) < 12.0 and p.z > 18.0:
			visual.material_override = looks.counting
		else:
			visual.material_override = looks.tenement


## Neo-Gothic perimeter canyon pilasters, string courses, leaded casement windows (batched
## into two MultiMeshes instead of 220 bare emissive boxes), and Breach Gate stonework.
static func _perimeter_and_breach(holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	var win_warm: Array[Transform3D] = []
	var win_neon: Array[Transform3D] = []

	# Perimeter walls: moulded plinth, mid-height string course, top cornice, and Gothic lancet frames.
	for side: float in [-1.0, 1.0]:
		var wx := side * 59.52
		out.box("trim_stone", Vector3(wx, .45, -5.0), Vector3(.32, .90, 105.0))
		out.box("trim_stone", Vector3(wx, 5.2, -5.0), Vector3(.28, .28, 105.0))
		out.box("trim_stone", Vector3(wx, 10.4, -5.0), Vector3(.28, .28, 105.0))
		out.box("aged_brass", Vector3(wx, 13.75, -5.0), Vector3(.48, .32, 105.0))
		for i in 18:
			var wz := -52.25 + float(i) * 5.5
			for h: float in [2.9, 7.8, 11.9]:
				var at := Vector3(wx - side * .12, h, wz)
				out.box("iron", at + Vector3(0, -1.05, 0), Vector3(.26, .12, 2.2))
				out.box("iron", at + Vector3(0, 1.05, 0), Vector3(.26, .12, 2.2))
				var xform := Transform3D(Basis.from_scale(Vector3(.08, 1.9, 1.85)), at)
				if (i + int(h)) % 3 == 0:
					win_warm.append(xform)
				else:
					win_neon.append(xform)

		var ez := 47.52 if side > 0.0 else -57.52
		out.box("trim_stone", Vector3(0.0, .45, ez), Vector3(119.0, .90, .32))
		out.box("trim_stone", Vector3(0.0, 5.2, ez), Vector3(119.0, .28, .28))
		out.box("trim_stone", Vector3(0.0, 10.4, ez), Vector3(119.0, .28, .28))
		out.box("aged_brass", Vector3(0.0, 13.75, ez), Vector3(119.0, .32, .48))
		for i in 19:
			var ex := float(i) * 6.0 - 54.0
			# Keep Breach Gate (-29..-19) and House of Accounts (-15..15) and Night Lift (-4..4) clear!
			if side < 0.0 and ((ex > -29.5 and ex < -18.5) or absf(ex) < 15.5):
				continue
			if side > 0.0 and absf(ex) < 5.0:
				continue
			# Vertical stone buttress rib every bay
			out.box("dark_stone", Vector3(ex - 3.0, 6.8, ez - side * .16), Vector3(.58, 13.6, .48))
			for h: float in [2.9, 7.8, 11.9]:
				var at := Vector3(ex, h, ez - side * .12)
				out.box("iron", at + Vector3(0, -1.05, 0), Vector3(2.2, .12, .26))
				out.box("iron", at + Vector3(0, 1.05, 0), Vector3(2.2, .12, .26))
				var xform := Transform3D(Basis.from_scale(Vector3(1.85, 1.9, .08)), at)
				if (i + int(h)) % 4 == 0:
					win_warm.append(xform)
				else:
					win_neon.append(xform)

	# THE BREACH GATE at (-24, 0, -57.15): Gothic stone voussoirs, pointed hood, riveted lintel,
	# sign plaque surround, and flanking wall lanterns.
	var bx := -24.0
	var bz := -56.58
	for side: float in [-1.0, 1.0]:
		out.box("trim_stone", Vector3(bx + side * 2.65, .45, bz - .52), Vector3(1.42, .90, 1.42))
		out.box("aged_brass", Vector3(bx + side * 2.65, 6.32, bz - .52), Vector3(1.36, .22, 1.36))
		out.pinnacle("trim_stone", Vector3(bx + side * 2.65, 7.02, bz - .52), .92, 2.5)
		# Wall lantern bracket beside the gate
		out.rod("iron", Vector3(bx + side * 3.55, 3.6, bz - .92), Vector3(bx + side * 3.55, 3.6, bz + .15), .05, 6)
		out.rod("iron", Vector3(bx + side * 3.55, 2.9, bz - .92), Vector3(bx + side * 3.55, 3.55, bz - .1), .035, 5)
		out.rod("aged_brass", Vector3(bx + side * 3.55, 3.32, bz + .15), Vector3(bx + side * 3.55, 3.55, bz + .15), .20, 8, Color.WHITE, .04)
	# Riveted iron lintel & dark sign backing plate behind "THE BREACH"
	out.box("iron", Vector3(bx, 7.58, bz - .12), Vector3(5.8, 1.15, .18))
	out.box("aged_brass", Vector3(bx, 8.18, bz - .08), Vector3(5.96, .12, .24))
	out.box("aged_brass", Vector3(bx, 6.98, bz - .08), Vector3(5.96, .12, .24))
	for k in 9:
		out.rivet("aged_brass", Vector3(bx - 2.6 + float(k) * .65, 6.70, bz + .03), Vector3.BACK, .05)

	out.build(holder, m, "canyon_breach_dressing", false, 130.0)

	var warm_mat := _lit_window("ff9d4a", 1.15)
	var neon_mat := _lit_window("c868d8", 1.05)
	var pane := BoxMesh.new()
	if not win_warm.is_empty():
		var wmi := L.instances(holder, "canyon_windows_warm", pane, warm_mat, win_warm)
		wmi.visibility_range_end = 92.0
	if not win_neon.is_empty():
		var nmi := L.instances(holder, "canyon_windows_neon", pane, neon_mat, win_neon)
		nmi.visibility_range_end = 92.0


## Market street brackets, stall front panelling, Exchange brass piping, Room 41 phone canopies,
## and cable-house pilasters & insulators.
static func _market_and_courts(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	# Market street counting-house awnings: iron scrollwork brackets, stall front panels & crates.
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var z := 25.5 + float(i) * 7.0
			var sx := side * 4.34
			# Stall recessed panels & brass counter lip
			out.box("aged_brass", Vector3(sx - side * .64, 1.04, z), Vector3(.08, .08, 5.85))
			for k in 4:
				var pz := z - 2.1 + float(k) * 1.4
				out.box("timber", Vector3(sx - side * .642, .52, pz), Vector3(.05, .78, 1.18), Basis.IDENTITY, Color(.74, .68, .64))
			# Awning iron support struts into the building wall
			for az: float in [z - 2.6, z, z + 2.6]:
				out.rod("iron", Vector3(side * 5.65, 2.35, az), Vector3(side * 3.7, 3.25, az), .045, 5)
			# Counting-house vertical stone pilasters between bays
			out.box("trim_stone", Vector3(side * 5.62, 6.0, z - 3.38), Vector3(.32, 12.0, .42))
		# Night Lift arch surround at z = 47
		out.box("iron", Vector3(side * 2.25, 2.7, 47.0), Vector3(.44, 5.4, .56))
		out.box("aged_brass", Vector3(side * 2.25, 5.35, 47.0), Vector3(.56, .22, .68))
	out.box("iron", Vector3(0.0, 5.42, 47.0), Vector3(4.9, .48, .58))

	# West & East Boarding Courts (Room 41): Victorian telephone kiosk canopies, cable house
	# pilasters & roof insulators, and brick_flats window hoods/sills.
	for side: float in [-1.0, 1.0]:
		var post := Vector3(35.0 * side, 0.0, 33.0)
		# Ornate ribbed copper canopy & iron brackets on the Room 41 booth
		out.rod("iron", post + Vector3(0, .0, 0), post + Vector3(0, .55, 0), .44, 10, Color.WHITE, .36)
		out.rod("copper", post + Vector3(0, 3.18, 0), post + Vector3(0, 3.92, 0), 1.72, 12, Color.WHITE, .14)
		out.rod("aged_brass", post + Vector3(0, 3.92, 0), post + Vector3(0, 4.32, 0), .12, 8, Color.WHITE, .02)
		for k in 6:
			var a := TAU * float(k) / 6.0
			var d := Vector3(cos(a), 0.0, sin(a))
			out.rod("iron", post + Vector3(0, 2.25, 0) + d * .34, post + Vector3(0, 3.05, 0) + d * 1.55, .04, 5)
		# Cable houses at x = ±24, ±48, z = 26: stone pilasters, cornice, arched iron door
		for cx: float in [24.0, 48.0]:
			var p := Vector3(side * cx, 0.0, 26.0)
			out.box("trim_stone", p + Vector3(0, .4, 0), Vector3(7.3, .8, 6.3))
			out.box("trim_stone", p + Vector3(0, 6.95, 0), Vector3(7.45, .36, 6.45))
			for dx: float in [-3.4, 0.0, 3.4]:
				for dz: float in [-2.95, 2.95]:
					out.box("dark_stone", p + Vector3(dx, 3.5, dz), Vector3(.46, 6.8, .32))
			# Riveted substation door facing the court (+Z)
			out.box("iron", p + Vector3(0, 1.4, 3.04), Vector3(1.8, 2.8, .12))
			out.box("aged_brass", p + Vector3(0, 2.82, 3.08), Vector3(2.05, .16, .18))
		# Tenement brick_flats top cornices & ground plinths
		for i in 6:
			var fp := Vector3((22.5 + float(i) * 6.6) * side, 0.0, 41.0)
			var h := 12.0 + float((i * 7) % 11)
			out.box("trim_stone", fp + Vector3(0, h + .14, -6.58), Vector3(6.65, .32, .56))
			out.box("dark_stone", fp + Vector3(0, .42, -6.54), Vector3(6.65, .84, .34))

	# Glass Walk bridge trusses & underside ribs (z = 9, y = 3.6)
	for gx: float in [-11.0, -7.0, -3.0, 3.0, 7.0, 11.0]:
		out.box("iron", Vector3(gx, 3.52, 9.0), Vector3(.24, .22, 3.55))
	out.box("aged_brass", Vector3(0.0, 3.55, 7.3), Vector3(26.0, .14, .14))
	out.box("aged_brass", Vector3(0.0, 3.55, 10.7), Vector3(26.0, .14, .14))

	out.build(holder, m, "market_courts_dressing", false, 80.0)


## Glass Checkpoint (x -26..-20.4, z -10.6..-4.2): turn the plain grey exterior walls—especially
## the prominent east wall facing the plaza—into a dressed Victorian customs pavilion.
static func _checkpoint(holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	var cx := -23.2
	var cz := -7.4
	# Pitched copper mansard roof & bracketed cornice overhang (y = 2.75..3.75)
	out.box("iron", Vector3(cx, 2.74, cz), Vector3(6.1, .16, 6.9))
	out.box("copper", Vector3(cx, 3.12, cz), Vector3(5.2, .62, 6.0))
	out.box("aged_brass", Vector3(cx, 3.46, cz), Vector3(4.3, .14, 5.1))
	# East wall (x = -20.32, facing the central plaza!) — recessed timber & iron panelling,
	# vertical pilasters, brass string course, riveted notice board & conduit pipes!
	out.box("dark_stone", Vector3(-20.28, .42, cz), Vector3(.22, .84, 6.5))
	out.box("aged_brass", Vector3(-20.28, 1.42, cz), Vector3(.16, .10, 6.5))
	for pz: float in [-10.5, -8.95, -7.4, -5.85, -4.3]:
		out.box("iron", Vector3(-20.26, 1.35, pz), Vector3(.20, 2.68, .22))
	for pz: float in [-9.72, -8.17, -6.62, -5.07]:
		out.box("timber", Vector3(-20.28, .92, pz), Vector3(.08, .78, 1.18), Basis.IDENTITY, Color(.72, .68, .64))
		out.box("timber", Vector3(-20.28, 2.02, pz), Vector3(.08, .92, 1.18), Basis.IDENTITY, Color(.68, .64, .60))
	# Official brass-framed parish notice case on the east wall
	out.box("aged_brass", Vector3(-20.20, 1.88, -7.4), Vector3(.08, .98, 1.65))
	out.box("paint", Vector3(-20.16, 1.88, -7.4), Vector3(.03, .82, 1.48), Basis.IDENTITY, Color("2e2a28"))
	# North & south wall pilasters & plinths
	for sz: float in [-10.64, -4.16]:
		out.box("dark_stone", Vector3(cx, .42, sz), Vector3(5.8, .84, .18))
		for px: float in [-25.9, -24.1, -22.3, -20.5]:
			out.box("iron", Vector3(px, 1.35, sz), Vector3(.22, 2.68, .18))
	out.build(holder, m, "checkpoint_dressing", false, 58.0)


## Mending House Clinic & Seal Market: interior timber wainscot, apothecary specimen cabinets,
## brass frames, ceiling joists, layered Victorian outfits for mannequins, market stall brackets,
## confessional gothic portico, and Parisian newsstand roof on news_kiosk.
static func _clinic(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()

	# 1. CLINIC INTERIOR (x -54..-38, z -24..-10, y 0..4.7)
	# Dark timber wainscoting (y 0..1.15), dado rail, baseboard, and ceiling beams across waiting
	# room, fitting room, and recovery ward so walls never look like bare flat plaster!
	for px: float in [-41.78, -42.22, -49.78]:
		# Split around doorways: x=-42 has gap z=-13.6..-12.0; x=-50 has gap z=-21.6..-20.0
		if absf(px + 42.0) < .4:
			out.box("timber", Vector3(px, .56, -18.8), Vector3(.08, 1.12, 10.2), Basis.IDENTITY, Color(.64, .56, .52))
			out.box("aged_brass", Vector3(px, 1.14, -18.8), Vector3(.10, .06, 10.2))
			out.box("timber", Vector3(px, .56, -11.0), Vector3(.08, 1.12, 1.8), Basis.IDENTITY, Color(.64, .56, .52))
			out.box("aged_brass", Vector3(px, 1.14, -11.0), Vector3(.10, .06, 1.8))
			out.box("timber", Vector3(px, 4.46, -17.0), Vector3(.14, .18, 13.4))
		else:
			out.box("timber", Vector3(px, .56, -15.0), Vector3(.08, 1.12, 9.8), Basis.IDENTITY, Color(.64, .56, .52))
			out.box("aged_brass", Vector3(px, 1.14, -15.0), Vector3(.10, .06, 9.8))
	# Waiting room specimen & apothecary wall cabinet behind the clerk (x = -41.68, z = -19.2..-14.6)
	out.box("timber", Vector3(-41.68, 2.35, -16.8), Vector3(.26, 2.3, 3.6), Basis.IDENTITY, Color(.62, .54, .48))
	out.box("aged_brass", Vector3(-41.54, 3.52, -16.8), Vector3(.32, .10, 3.74))
	for row in 4:
		var sy := 1.48 + float(row) * .52
		out.box("timber", Vector3(-41.60, sy, -16.8), Vector3(.22, .05, 3.45))
		for k in 9:
			var bz := -18.3 + float(k) * .37
			var col := Color("5ba8b8") if (k + row) % 3 == 0 else (Color("b87042") if (k + row) % 3 == 1 else Color("7c4a6b"))
			out.rod("paint", Vector3(-41.58, sy + .03, bz), Vector3(-41.58, sy + .26 + float((k + row) % 3) * .05, bz), .055, 6, col)
			out.rod("aged_brass", Vector3(-41.58, sy + .28 + float((k + row) % 3) * .05, bz), Vector3(-41.58, sy + .33 + float((k + row) % 3) * .05, bz), .03, 5)
	# Framed medical hand-and-seal charts on the waiting room wall above the wainscot
	for cz: float in [-21.2, -19.6]:
		out.box("aged_brass", Vector3(-41.74, 2.65, cz), Vector3(.05, 1.15, .86))
		out.box("paint", Vector3(-41.71, 2.65, cz), Vector3(.02, .98, .72), Basis.IDENTITY, Color("cfc3ab"))
	# Brass desk banker's lamp & inkwell on the clinic waiting counter (-40.7, 1.16, -15.4)
	out.rod("aged_brass", Vector3(-40.6, 1.16, -16.25), Vector3(-40.6, 1.54, -16.25), .028, 6)
	out.box("paint", Vector3(-40.6, 1.58, -16.25), Vector3(.18, .12, .32), Basis.IDENTITY, Color("246b5a"))
	# Interior timber ceiling beams running north-south across the clinic (y = 4.55)
	for cx: float in [-52.0, -48.0, -44.0, -40.0]:
		out.box("timber", Vector3(cx, 4.58, -17.0), Vector3(.28, .26, 13.6), Basis.IDENTITY, Color(.62, .56, .52))

	# 2. DRESS THE CRUDE MANNEQUIN FIGURES IN CLINIC & MARKET (give them collars, hats, capes!)
	var clinic_holder := root.get_node_or_null("GlassClinic") as Node3D
	if is_instance_valid(clinic_holder):
		for node in clinic_holder.get_children():
			if node.name in ["imre", "kett", "wenna", "vey", "eye_seller", "yard_smoker"]:
				var mf := Fittings.new()
				# Layered shoulder capelet, collar & Victorian peaked hat/bonnet
				mf.rod("paint", Vector3(0, 1.38, 0), Vector3(0, 1.60, 0), .30, 10, Color("3c2836") if node.name == "imre" else Color("34363e"), .16)
				mf.hoop("aged_brass", Vector3(0, 1.58, 0), .13, .05, .04, 10)
				if node.name == "imre":
					# Dark hair cap & neat nurse/clerk cap
					mf.rod("paint", Vector3(0, 1.80, -.02), Vector3(0, 1.92, -.02), .165, 10, Color("261c20"), .13)
					mf.box("linen", Vector3(0, 1.93, .02), Vector3(.22, .08, .12), Basis.IDENTITY, Color("dcd6cc"))
				else:
					mf.rod("paint", Vector3(0, 1.84, 0), Vector3(0, 1.89, 0), .24, 10, Color("26222a"), .22)
					mf.rod("paint", Vector3(0, 1.89, 0), Vector3(0, 2.04, 0), .15, 10, Color("26222a"), .12)
				mf.build(node, m, "figure_attire")
				preload("res://scripts/cast.gd").swap(node, "patient_a" if node.name == "yard_smoker" else str(node.name), 1.86 if node.name in ["kett", "eye_seller", "yard_smoker"] else 1.74)

	# 3. CONFESSIONAL PORTICO ("CONFESSIONS • HALF A CROWN") at (-51.4, 0, 4.3)
	out.box("aged_brass", Vector3(-51.32, 3.08, 4.3), Vector3(.22, .24, 3.7))
	for sz: float in [2.62, 5.98]:
		out.box("timber", Vector3(-51.34, 1.5, sz), Vector3(.24, 3.0, .24), Basis.IDENTITY, Color(.66, .58, .54))
		out.box("aged_brass", Vector3(-51.32, .22, sz), Vector3(.30, .44, .30))
		out.box("aged_brass", Vector3(-51.32, 2.86, sz), Vector3(.30, .18, .30))
	# Hanging velvet curtain pleats framing the mirror booth entrance
	for k in 5:
		out.rod("paint", Vector3(-51.36, 1.95, 5.0 + float(k) * .18), Vector3(-51.36, 2.95, 5.0 + float(k) * .18), .055, 6, Color("5a1c3d"))

	# 4. MARKET STALLS (Kett, Wenna, Fingers, Voices): iron knee brackets, scalloped valence & goods.
	for sp: Vector3 in [Vector3(-44.0, 0.0, 8.4), Vector3(-31.0, 0.0, 10.4), Vector3(-46.0, 0.0, 14.6), Vector3(-25.0, 0.0, 14.6)]:
		for side: float in [-1.0, 1.0]:
			out.rod("iron", sp + Vector3(side * 1.25, 2.15, -1.0), sp + Vector3(side * .72, 2.68, -1.0), .03, 5)
			out.rod("iron", sp + Vector3(side * 1.25, 2.15, .8), sp + Vector3(side * 1.25, 2.75, .25), .03, 5)
		out.box("aged_brass", sp + Vector3(0, 1.12, -.8), Vector3(2.48, .06, .68))
		# Small crates & ledger boxes on stall counter
		out.box("timber", sp + Vector3(-.65, 1.26, -.8), Vector3(.42, .24, .32), Basis(Vector3.UP, .18), Color(.72, .66, .60))
		out.box("paint", sp + Vector3(.58, 1.22, -.8), Vector3(.36, .16, .28), Basis(Vector3.UP, -.15), Color("523a2c"))

	# 5. NEWS KIOSK at (-22.0, 0, -13.0) — Parisian pitched copper cupola roof, shuttered counter,
	#    cornice & broadsheet stacks so it isn't a plain timber cube in before_3.jpg!
	var nk := Vector3(-22.0, 0.0, -13.0)
	out.box("iron", nk + Vector3(0, 2.46, 0), Vector3(1.88, .16, 1.88))
	out.rod("copper", nk + Vector3(0, 2.54, 0), nk + Vector3(0, 3.35, 0), 1.15, 8, Color.WHITE, .18)
	out.rod("aged_brass", nk + Vector3(0, 3.35, 0), nk + Vector3(0, 3.72, 0), .09, 6, Color.WHITE, .01)
	out.box("aged_brass", nk + Vector3(0, 1.08, -.88), Vector3(1.76, .08, .32))
	for sx: float in [-.78, .78]:
		for sz: float in [-.78, .78]:
			out.box("iron", nk + Vector3(sx, 1.2, sz), Vector3(.14, 2.4, .14))

	out.build(holder, m, "clinic_market_dressing", false, 56.0)


## Skyrail / Glass Viaduct: stone pier plinths & gothic arch spandrels, brass coachwork on
## NeonRailCar, stained-glass North Terminus rose window, and Vesper kiosk brackets.
static func _skyrail(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	# 1. West Entry Arch & five Viaduct Portal Arches: stepped plinths, gothic capitals, diagonal spandrels.
	for side: float in [-1.0, 1.0]:
		var pz := side * 5.2
		out.box("aged_brass", Vector3(20.2, 6.2, pz), Vector3(1.38, .24, 1.38))
		out.rod("iron", Vector3(20.2, 4.8, pz - side * .58), Vector3(20.2, 6.18, pz - side * 1.9), .11, 6)
		out.pinnacle("trim_stone", Vector3(20.2, 6.42, pz), .96, 2.4)
	for az: float in [6.2, 1.2, -3.8, -8.8, -13.8]:
		for side: float in [-1.0, 1.0]:
			var px := 38.5 + side * 4.3
			out.box("trim_stone", Vector3(px, .38, az), Vector3(1.06, .76, 1.14))
			out.box("aged_brass", Vector3(px, 8.72, az), Vector3(.98, .24, 1.06))
			out.rod("iron", Vector3(px - side * .38, 7.1, az), Vector3(px - side * 1.75, 8.85, az), .10, 6)

	# 2. Brass housings framing South & North Rail Switches (so the glowing face sits inside a brass bezel).
	for sp: Vector3 in [Vector3(35.2, 4.2, 9.2), Vector3(35.2, 4.2, -16.8)]:
		out.box("aged_brass", sp + Vector3(0, 1.12, 0), Vector3(.76, .12, .76))
		out.box("iron", sp + Vector3(0, .14, 0), Vector3(.84, .28, .84))

	# 3. North Terminus rose window stone surround ring at (38.5, 7.4, -23.38)
	for i in 24:
		var a := TAU * float(i) / 24.0
		out.box("trim_stone", Vector3(38.5 + cos(a) * 2.02, 7.4 + sin(a) * 2.02, -23.36), Vector3(.26, .52, .34), Basis(Vector3.BACK, a))

	out.build(holder, m, "skyrail_dressing", false, 68.0)

	# Replace flat pink/cyan cylinders on North Terminus with real stained-glass rose_window.gdshader!
	var rail_holder := root.get_node_or_null("GlassRailDistrict") as Node3D
	if is_instance_valid(rail_holder):
		var term := rail_holder.get_node_or_null("NorthTerminus") as Node3D
		if is_instance_valid(term):
			for nm: String in ["rose_window_outer", "rose_window_inner", "rose_mullion_v", "rose_mullion_h"]:
				var old := term.get_node_or_null(nm)
				if old:
					old.visible = false
			var rose_mat := ShaderMaterial.new()
			rose_mat.shader = ROSE_WIN
			var rose_disc := MeshInstance3D.new()
			rose_disc.name = "terminus_stained_rose"
			var cm := CylinderMesh.new()
			cm.top_radius = 1.92
			cm.bottom_radius = 1.92
			cm.height = .10
			cm.radial_segments = 24
			rose_disc.mesh = cm
			rose_disc.material_override = rose_mat
			rose_disc.position = Vector3(38.5, 7.4, -23.38)
			rose_disc.rotation.x = PI * .5
			rose_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			term.add_child(rose_disc)

		# 4. Ornate Victorian-cyberpunk brass coachwork directly on NeonRailCar (rides with the car!).
		var car := rail_holder.get_node_or_null("NeonRailCar") as Node3D
		if is_instance_valid(car):
			var cf := Fittings.new()
			for side: float in [-1.0, 1.0]:
				var sx := side * 2.13
				# Ornate brass window mullions & arched upper transom frames
				for wz: float in [-1.7, -.85, 0.0, .85, 1.7]:
					cf.rod("aged_brass", Vector3(sx, 1.08, wz), Vector3(sx, 2.42, wz), .032, 6)
				cf.box("aged_brass", Vector3(sx, 2.40, 0.0), Vector3(.12, .10, 5.2))
				# Riveted lower waist belt & side running footboard
				cf.box("steel", Vector3(sx + side * .06, .08, 0.0), Vector3(.14, .10, 5.1))
				for rz: float in [-2.2, -1.1, 0.0, 1.1, 2.2]:
					cf.rivet("aged_brass", Vector3(sx + side * .09, .62, rz), Vector3(side, 0, 0), .032)
			# Iron buffer beams & brass lamp bezels around both headlights (recessed behind glow)
			for ez: float in [-2.68, 2.68]:
				cf.box("iron", Vector3(0.0, .14, ez), Vector3(4.1, .24, .18))
				cf.box("aged_brass", Vector3(0.0, .52, ez), Vector3(1.26, .30, .10))
			cf.build(car, m, "rail_car_coachwork")


## House of Accounts (ch9 climax): Gothic stepped buttresses, pointed portal architrave,
## carved stone rose window with rose_window.gdshader, crocketed corner pinnacles, fluted
## interior nave piers, hooded glass tellers, and faceted crystal Glass Crown!
static func _crown(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	var y0 := 3.0
	var y1 := 12.0
	var z1 := -40.0

	# 1. SOUTH FACADE (z = -39.7): stepped gothic buttresses, pointed portal architrave,
	#    moulded string courses, plinth frieze, and crocketed corner pinnacles!
	for side: float in [-1.0, 1.0]:
		# Flanking stepped buttresses on facade (x = ±4.2, ±8.8)
		for bx: float in [4.2, 8.8]:
			out.box("trim_stone", Vector3(side * bx, y0 + 2.4, z1 + .45), Vector3(.88, 4.8, .72))
			out.box("trim_stone", Vector3(side * bx, y0 + 6.4, z1 + .32), Vector3(.72, 3.6, .48))
			out.box("aged_brass", Vector3(side * bx, y0 + 4.85, z1 + .48), Vector3(1.02, .18, .86))
			out.pinnacle("trim_stone", Vector3(side * bx, y1 + .05, z1 + .28), .74, 2.5)
		# Corner crocketed pinnacles on all four corners of the Nave (replacing plain boxes)
		for cz: float in [-50.0, -40.0]:
			out.pinnacle("trim_stone", Vector3(side * 10.0, y1 + .1, cz), 1.1, 4.4)
		# Pointed gothic portal gable & door shafts framing the main entrance (x = ±3.05, y = 3..8.5)
		for di in 2:
			var dx := side * (3.22 + float(di) * .28)
			var dz := z1 + .36 + float(di) * .08
			out.rod("trim_stone", Vector3(dx, y0, dz), Vector3(dx, y0 + 5.5, dz), .11, 8)
			out.rod("aged_brass", Vector3(dx, y0 + 5.45, dz), Vector3(dx, y0 + 5.75, dz), .18, 8, Color.WHITE, .11)
		out.box("trim_stone", Vector3(side * 2.35, y0 + 6.95, z1 + .40), Vector3(2.85, .24, .34), Basis(Vector3.BACK, side * -.40))
		# Facade horizontal string courses
		out.box("trim_stone", Vector3(side * 6.5, y0 + 5.55, z1 + .36), Vector3(6.6, .26, .34))
		out.box("trim_stone", Vector3(side * 6.5, y1 - .18, z1 + .38), Vector3(7.2, .34, .44))
		# Plinth south face pilasters flanking the inscriptions (clear of x = ±10.25!)
		for px: float in [5.4, 15.1]:
			out.box("trim_stone", Vector3(side * px, 1.5, -37.92), Vector3(.62, 3.0, .36))
			out.box("aged_brass", Vector3(side * px, 2.95, -37.9), Vector3(.76, .16, .46))
		# Caged bronze lantern caps on the two ramp-head pylons (x = ±5.2, y = 6.5, z = -38.4)
		var py := Vector3(side * 5.2, 6.5, -38.4)
		out.box("aged_brass", py - Vector3.UP * .38, Vector3(.62, .10, .62))
		out.rod("iron", py + Vector3.UP * .36, py + Vector3.UP * .78, .38, 8, Color.WHITE, .04)
		for cx: float in [-.26, .26]:
			for cz: float in [-.26, .26]:
				out.rod("iron", py + Vector3(cx, -.36, cz), py + Vector3(cx, .36, cz), .024, 4)

	# Carved stone ring surround for the Rose Window at (0, 10.6, -39.66)
	for i in 28:
		var a := TAU * float(i) / 28.0
		out.box("trim_stone", Vector3(cos(a) * 1.48, 10.6 + sin(a) * 1.48, z1 + .38), Vector3(.24, .38, .34), Basis(Vector3.BACK, a))

	# 2. INTERIOR NAVE GOTHIC PIERS, ARCHED RIBS & SANCTUM PORTAL MOULDINGS.
	for side: float in [-1.0, 1.0]:
		for nz: float in [-41.6, -44.2, -46.8, -49.2]:
			out.box("trim_stone", Vector3(side * 9.55, y0 + 4.5, nz), Vector3(.48, 9.0, .52))
			out.box("aged_brass", Vector3(side * 9.5, y0 + .32, nz), Vector3(.62, .64, .64))
			out.box("aged_brass", Vector3(side * 9.5, y1 - .32, nz), Vector3(.62, .24, .64))
		# Sanctum ward pillar bases & capitals (x = ±4.5, z = -46.2)
		out.box("aged_brass", Vector3(side * 4.5, y0 + .32, -46.2), Vector3(1.04, .64, 1.04))
		out.box("aged_brass", Vector3(side * 4.5, y0 + 6.28, -46.2), Vector3(1.04, .28, 1.04))
	out.box("aged_brass", Vector3(0.0, y0 + 6.32, -46.2), Vector3(9.8, .26, .92))

	out.build(holder, m, "crown_dressing", false, 95.0)

	# 3. Replace cheap stick-spoke rose_window, plain box pinnacles, glass_teller capsules, and
	#    boxy glass_crown prisms with crafted meshes inside GlassParish!
	var parish := root.get_node_or_null("GlassParish") as Node3D
	if not is_instance_valid(parish):
		return
	var nave := parish.get_node_or_null("Nave") as Node3D
	if is_instance_valid(nave):
		# Replace plain box pinnacles with our Fittings.pinnacle() already built above
		for child in nave.get_children():
			if child.has_meta("old_pinnacle"):
				child.visible = false
		# Replace the 16-stick rose_window with rose_window.gdshader tracery disc!
		var old_rose := nave.get_node_or_null("rose_window") as Node3D
		if is_instance_valid(old_rose):
			for c in old_rose.get_children():
				c.visible = false
			var rose_mat := ShaderMaterial.new()
			rose_mat.shader = ROSE_WIN
			var disc := MeshInstance3D.new()
			disc.name = "stained_rose_glass"
			var cm := CylinderMesh.new()
			cm.top_radius = 1.40
			cm.bottom_radius = 1.40
			cm.height = .08
			cm.radial_segments = 24
			disc.mesh = cm
			disc.material_override = rose_mat
			disc.rotation.x = PI * .5
			disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			old_rose.add_child(disc)

	# Upgrade the Glass Crown centerpiece with faceted L.Bells.crystal() points!
	var sanctum := parish.get_node_or_null("Sanctum") as Node3D
	if is_instance_valid(sanctum):
		var mount := sanctum.get_node_or_null("crown_mount") as Node3D
		if is_instance_valid(mount):
			var crown := mount.get_node_or_null("glass_crown") as Node3D
			if is_instance_valid(crown):
				var crystal := MeshInstance3D.new()
				crystal.name = "crown_crystal_cluster"
				crystal.mesh = L.Bells.crystal(Vector3(.72, .76, .72))
				var cmat := ShaderMaterial.new()
				cmat.shader = preload("res://shaders/ward_crystal.gdshader")
				crystal.material_override = cmat
				crystal.position = Vector3(0, .38, 0)
				crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				crown.add_child(crystal)


static func _lit_window(hex: String, strength := 1.2) -> ShaderMaterial:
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
		mat.remove_meta(&"surface_kind")
		return mat
	return src
