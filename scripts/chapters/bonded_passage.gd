extends RefCounted

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Skyline = preload("res://scripts/chapters/hollow_skyline.gd")
const WEST := Vector3(-19,0,1.65)
const EAST := Vector3(19,0,1.65)
const RETURN := Vector3(-58,0,29)
const EXIT := Vector3(-22,0,29)
const BAY := Rect2(-60,20,40,18)
const GRATE_LABELS := {
	WEST: ["BONDED STORES   •   TIDE CELLAR", "PASSAGE TO BELL-SLIP"],
	EAST: ["BARRED BELOW", "PASSAGE TO CUSTOMS"],
	RETURN: ["CUSTOMS BRIDGE", "CUSTOMS BRIDGE"],
	EXIT: ["LOCKED   •   RING THE WINCH", "BELL-SLIP BRIDGE"],
}


static func inside(p: Vector3) -> bool:
	return BAY.has_point(Vector2(p.x,p.z))


static func build(game, root: Node3D, st: Dictionary) -> void:
	var doors := {}
	for point: Vector3 in GRATE_LABELS:
		var hatch := L.box(root,"stores_grate",point+Vector3.UP*.025,Vector3(1.65,.05,1.65),game.mats.dark,false)
		for i in range(-3,4):
			L.box(hatch,"grating",Vector3(i*.23,.036,0),Vector3(.09,.034,1.6),game.mats.brass,false)
		var tag := Skyline.sign(hatch, Vector3.UP * .113, "")
		tag.visibility_range_end = 12.
		tag.visibility_range_end_margin = 2.
		tag.pixel_size = .0022
		var room: String = GRATE_LABELS[point][1 if point == EAST else 0]
		var from_east := point == WEST or point == RETURN
		Signs.board(tag, PI * .5 if from_east else -PI * .5, game.mats, {"mat": game.mats.iron, "room": room})
		tag.rotation.x = -PI * .5
		doors[point] = tag
	root.set_meta("stores_doors",doors)
	refresh(root,st)


static func refresh(root: Node3D, st: Dictionary) -> void:
	var doors: Dictionary = root.get_meta("stores_doors")
	var open := bool(st.story_world.bonded_solved)
	for point: Vector3 in doors:
		doors[point].text = GRATE_LABELS[point][int(open)]


static func interact(game, st: Dictionary, use: bool) -> String:
	var doors: Dictionary = game.level_root.get_meta("stores_doors")
	for point: Vector3 in doors:
		if game.player.position.distance_to(point)>1.55:
			continue
		if (point==EAST or point==EXIT) and not st.story_world.bonded_solved:
			return "BARRED   •   WINCH IN THE BONDED STORES"
		var label: String = doors[point].text
		if use:
			if point == WEST or point == EAST:
				st.stores_from_east = point == EAST
			var target: Vector3 = {WEST:RETURN, RETURN:WEST, EAST:EXIT, EXIT:EAST}[point]
			var toward := 1 if target==RETURN or target==EAST else -1
			if is_instance_valid(game.held_body):
				game._toggle_grasp()
			game._reset_arrival_motion()
			game.player.position = target+Vector3(2*toward,.08,0)
			game.player.rotation.y = -toward*PI/2
			game._sound("iron_release")
			game._message(label,2.)
			game._objective()
		return "[ E ] "+label
	return ""
