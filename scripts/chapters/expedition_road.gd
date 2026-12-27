extends RefCounted
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const CITY := Vector3(8,0,-14)
const CAMP := Vector3(0,0,39)


static func build(game, field: bool):
	var root: Node3D = game.level_root
	var m: Dictionary = game.mats
	var p := CAMP if field else CITY
	var inward := Vector3.FORWARD if field else Vector3.BACK
	var gate := Node3D.new()
	root.add_child(gate)
	gate.position = p
	gate.rotation.y = PI if field else 0.
	for x in [-2,2]:
		L.box(gate,"spar",Vector3(x,2,0),Vector3(.32,4,.32),m.timber)
		L.cylinder(gate,"beacon",Vector3(x,4.3,0),.19,.55,game._material(Color("ffae52"),true))
	L.box(gate,"board",Vector3(0,3.5,0),Vector3(4.5,.75,.4),m.dark)
	S.sign_at(gate,Vector3(0,3.5,.22),"XV   •   CITY" if field else "XVI   •   BLACK EXPEDITION",0,.006)
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = p + inward*4 + Vector3.UP*.08
	marker.rotation.y = 0. if field else PI
	var here := "from_city" if field else "from_expedition"
	game.story_director.register_arrival(here,marker)
	var id := "to_city" if field else "to_expedition"
	var zone := L.add_transition_zone(root,Transform3D(Basis(),p+Vector3.UP),Vector3(3,2.2,.5),id)
	game.story_director.register_transition(zone,zone.get_meta("aperture"),{
		"id":id,"destination":"ch15_watch" if field else "ch16_expedition",
		"label":"THE CITY THAT WATCHES" if field else "THE BLACK EXPEDITION",
		"arrival_id":"from_expedition" if field else "from_city","safe_return_id":here,
		"direction_local":-inward,"hears_out":not field,"is_open":func(): return field or game._state().get("verdict_done",false)})


static func interact(game,use: bool,field: bool) -> String:
	if game.player.position.distance_to(CAMP if field else CITY)>2.35:
		return ""
	if not field and not game._state().verdict_done:
		return "NORTH ROAD  •  AWAITING THE VERDICT"
	if not field and game.story_director.must_wait("to_expedition"):
		return "NORTH ROAD  •  LET THEM FINISH"
	if use:
		game.story_director.request_transition("to_city" if field else "to_expedition")
	return "[ E ] RETURN TO THE CITY" if field else "[ E ] FOLLOW THE BLACK EXPEDITION"
