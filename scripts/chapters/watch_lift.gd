extends RefCounted
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const Lamp = preload("res://scripts/chapters/house_court.gd")
const LOWER := Vector3(0,0,-51.5)
const UPPER := Vector3(0,0,36)


static func build(game, st: Dictionary, above: bool):
	var root: Node3D = game.level_root
	var m: Dictionary = game.mats
	var pos := UPPER if above else LOWER
	var inward := Vector3.FORWARD if above else Vector3.BACK
	var lift := Node3D.new()
	root.add_child(lift)
	lift.position = pos
	lift.rotation.y = PI if above else 0.
	for i in range(-4,5):
		var p := Vector3(sin(i*.44),0,-cos(i*.44))*1.46
		L.cylinder(lift,"lift_rod",p+Vector3.UP*2.5,.065,5,m.brass,false)
	for h in [.055,3.45,4.55]:
		S._ring(lift,Vector3.UP*h,1.46,m.brass,.074)
	L.cylinder(lift,"drum",Vector3.UP*4.9,1.5,.56,m.iron,false,24)
	for x in [-.5,0,.5]:
		L.cylinder(lift,"optic_cable",Vector3(x,6.9,0),.19,3.5,m.copper,false)
	L.box(lift,"head",Vector3(0,3.2,.58),Vector3(3.2,.57,.17),m.dark,false)
	S.sign_at(lift,Vector3(0,3.2,.68),"XIV   •   FLESHWORKS" if above else "XV   •   THE CITY",0,.0055)
	var lamp := Lamp._lamp(lift,Vector3(0,2,0),Color("ffb548"),6)
	root.set_meta("optic_lamp",lamp)
	lamp.visible = above or st.get("core_done",false)
	var marker := Marker3D.new()
	root.add_child(marker)
	marker.position = pos + inward*4 + Vector3.UP*.08
	marker.rotation.y = 0. if above else PI
	var here := "from_flesh" if above else "from_watch"
	game.story_director.register_arrival(here,marker)
	var id := "to_flesh" if above else "to_watch"
	var zone := L.add_transition_zone(root,Transform3D(Basis(),pos+Vector3.UP),Vector3(2.38,2.2,.5),id)
	game.story_director.register_transition(zone,zone.get_meta("aperture"),{
		"id":id,"destination":"ch14_flesh" if above else "ch15_watch",
		"label":"THE FLESHWORKS" if above else "THE CITY THAT WATCHES",
		"arrival_id":"from_watch" if above else "from_flesh","safe_return_id":here,
		"direction_local":-inward,"hears_out":not above,"is_open":func(): return above or st.get("core_done",false)})


static func interact(game,use: bool,above: bool) -> String:
	if game.player.position.distance_to(UPPER if above else LOWER)>2.24:
		return ""
	if not above and not game._state().core_done:
		return "OPTIC LIFT  •  AWAITING THE MOTHER VALVE"
	if not above and game.story_director.must_wait("to_watch"):
		return "OPTIC LIFT  •  LET THEM FINISH"
	if use:
		game.story_director.request_transition("to_flesh" if above else "to_watch")
	return "[ E ] DESCEND TO THE FIRST ENGINE" if above else "[ E ] ASCEND TO THE CITY THAT WATCHES"
