extends RefCounted
## Optional maker's joke. A three-leaf watch shows the opposite hour in miniature.
const L = preload("res://scripts/level_builder.gd")
const Court = preload("res://scripts/chapters/house_court.gd")
const SPOT := Vector3(-12.25,0,35.85)


static func build(game, rt: Dictionary, st: Dictionary):
	var m: Dictionary = game.mats
	var root: Node3D = game.level_root
	# The gardeners' screen hides the bench from the drive. The lane behind
	# the pillars is accessible from both ends, with no pin on the map.
	L.box(root,"coal_screen",Vector3(-10,1.15,36),Vector3(.37,2.3,4.6),m.stone)
	L.box(root,"coal_coping",Vector3(-10,2.35,36),Vector3(.51,.15,4.65),m.copper,false)
	L.box(root,"watchbench",SPOT+Vector3(-.53,.48,0),Vector3(.91,.96,1.9),m.timber)
	var watch := Node3D.new()
	root.add_child(watch)
	watch.position = SPOT+Vector3(-.25,1.28,0)
	watch.rotation.y = PI/2
	watch.name = "The Shortest Day"
	rt.watch = watch
	rt.leaves = []
	var glow: Material = game._material(Color("ffd16c"),true)
	for side: int in [-1,1]:
		var leaf := Node3D.new()
		watch.add_child(leaf)
		rt.leaves.append(leaf)
		leaf.position.x = side*.34
		L.box(leaf,"ivory_leaf",Vector3(side*.16,0,0),Vector3(.32,.49,.041),m.brass,false)
		L.box(leaf,"smoked_glass",Vector3(side*.16,0,.024),Vector3(.26,.42,.015),m.dark,false)
		# A pair of little brass whales, each diving towards the hour hand.
		L.cylinder(leaf,"whale",Vector3(side*.16,-.02,.05),.052,.011,m.brass,false,12).rotation.x = PI/2
		L.box(leaf,"fluke",Vector3(side*.245,.064,.052),Vector3(.094,.026,.013),m.brass,false).rotation.z = side*.76
		L.box(leaf,"eye",Vector3(side*.14,-.033,.06),Vector3.ONE*.013,glow,false)
	for r in [.32,.276,.236]:
		Court.Sign._ring(watch,Vector3.ZERO,r,m.brass,.015).rotation.x = PI/2
	L.cylinder(watch,"crystal",Vector3(0,0,-.04),.26,.028,m.dark,false,24).rotation.x = PI/2
	for era in ["past","ash"]:
		var scene := Node3D.new()
		watch.add_child(scene)
		rt["dial_"+era] = scene
		for i in range(-2,3):
			var h := .24 - absf(i)*.042 if era=="ash" else .053+.03*(i%2)
			L.box(scene,"dollhouse",Vector3(i*.068,h*.5-.114,0),Vector3(.06,h,.05),m.copper,false)
			L.box(scene,"window",Vector3(i*.068,h-.147,.031),Vector3(.018,.036,.012),glow if era=="ash" else m.dark,false)
	Court._lamp(root,watch.position+Vector3(.5,.5,0),Color("ffcd82"),2.3)
	rt.angle = .48 if st.get("house_keepsake",false) else 2.98
	pose(rt,st,0.)


static func pose(rt: Dictionary, st: Dictionary, dt: float):
	rt.dial_past.visible = st.yesterday
	rt.dial_ash.visible = not st.yesterday
	rt.angle = move_toward(rt.angle,.48 if st.get("house_keepsake",false) else 2.98,dt*3.5)
	for leaf: Node3D in rt.leaves:
		leaf.rotation.y = -signf(leaf.position.x)*rt.angle


## Yesterday it still goes, just loud enough to be noticed from the drive.
static func step(game, rt: Dictionary, st: Dictionary, dt: float):
	pose(rt,st,dt)
	if not st.yesterday or game.player.position.distance_to(SPOT)>14.0:
		rt.tick = 0.
		return
	rt.tick = rt.get("tick",0.)-dt
	if rt.tick<=0.:
		rt.tick += 1.
		rt.tock = not rt.get("tock",false)
		game._sound_at("tick",SPOT+Vector3.UP*1.28,.92 if rt.tock else 1.08,-8.0)


static func interact(game, st: Dictionary, use: bool) -> String:
	var p: Vector3 = game.player.position
	if p.distance_to(Court.MAIL)>1.9 and (p.x > -10.5 or p.distance_to(SPOT)>1.5):
		return ""
	if p.distance_to(Court.MAIL)<=1.9:
		if use:
			game._sound("page", 1.0, -17.0)
			game._story_event("house_dead_letter","THE UNCLAIMED PARCEL",
				"One parcel for a clockmaker from the southern isles. Leave behind the coal screen, west of the drive, before the lamps are lit. A second hand has written under it, 'If you miss him, try yesterday.'","A DEAD LETTER  •  JOURNAL")
		return "[ E ] READ THE UNCLAIMED PARCEL"
	if st.get("house_keepsake",false):
		return "A HOUSE IN ASH" if st.yesterday else "A HOUSE WITH EVERY WINDOW LIT"
	if not st.yesterday:
		if use:
			game._sound("key_turn", 0.8)
			game._message("THE HINGE MELTED IN THE FIRE.",2.)
		return "[ E ] EXAMINE THE FUSED WATCH"
	if use:
		st.house_keepsake = true
		game._sound_at("key_turn",SPOT,.78)
		game._story_event("house_shortest_day","THE SHORTEST DAY",
			"Two brass whales folded back. Through the little round window I saw this house in ashes. I turned the hour over and found it whole. Under the dial, scratched so small I had to hold it to the lamp: WHAT A DIFFERENCE A DAY MAKES.","SECRET  •  THE SHORTEST DAY")
		game._objective()
	return "[ E ] UNFOLD THE WHALE WATCH"
