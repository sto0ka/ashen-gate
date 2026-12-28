extends RefCounted

## The east flank of the mob. He fights with the usual crowd AI until the
## gesture. Afterwards only a painting remains, for as long as we watch him.
const L = preload("res://scripts/level_builder.gd")
const Cast = preload("res://scripts/cast.gd")
const Witness = preload("res://scripts/chapters/isle_witness.gd")
const DRAWING = preload("res://art/breach_family.res")
const ID := "breach_crowd_2"
const META := &"breach_hand"
const BOARD := Vector3(-2.25, 1.54, 42.7)
const HINT := "HIS LEFT HAND STAYS SHUT  •  LOOK DOWN AND HOLD STILL"


static func build(game, st: Dictionary, spot: Vector3) -> void:
	var root: Node3D = game.level_root
	_notice(root, game.mats, st.get("notice_taken", false))
	if st.get("hand_choice", "") not in ["spared", "fell"]:
		st["hand_choice"] = ""
	if st.hand_choice == "spared":
		if st.get("hand_here", false):
			_stopped(root, st)
		return
	if st.dead.has(ID) or st.hand_choice == "fell":
		return

	game._enemy(spot, false, ID, false, "shrieker")
	var man: CharacterBody3D = game.enemies.back()
	# Keep stock telegraphs, parry, hit reactions and footsteps. The shader
	# winds up on the side of weapon_uv (his right, on the viewer's left).
	man.get_meta("rig").free()
	var rig := Cast.paint(man, "closed_hand", 2.15)
	rig.set_process(false)
	var paint: ShaderMaterial = rig.get_meta("sprite_mat")
	paint.set_shader_parameter("self_idle", 0.0)
	paint.set_shader_parameter("weapon_uv", Vector2(.27, .14))
	man.set_meta("rig", rig)
	man.set_meta("interact_hint", HINT)
	root.set_meta(META, {"man": man, "held": 0.0})


static func step(game, st: Dictionary, delta: float, gate: Vector3) -> void:
	var root: Node3D = game.level_root
	if not root.has_meta(META):
		return
	var rt: Dictionary = root.get_meta(META)
	# He may have fallen and been freed since the last step.
	if not is_instance_valid(rt.man) or rt.man.is_queued_for_deletion():
		root.remove_meta(META)
		return
	var man: Node3D = rt.man
	var p: Vector3 = game.player.global_position
	var offset := man.global_position - p
	var forward: Vector3 = -game.player.global_basis.z
	if st.hand_choice == "spared":
		# No destination or reunion implied. Lose sight of him on the way
		# through the yard, never pop him back in on a return journey.
		if st.get("notice_given", false):
			man.rotation.y = atan2(-offset.x, -offset.z)
		if offset.dot(forward) < -2.0 and offset.length() > 8.0:
			st.hand_here = false
			man.queue_free()
			root.remove_meta(META)
		return
	if not game.enemies.has(man):
		return
	# Even if led back to the mouth, he skirts the falling teeth. He can
	# still be kicked into the spikes or killed like any other attacker.
	if not st.get("portcullis_settled", false):
		var radial := man.global_position - gate
		radial.y = 0
		if radial.is_zero_approx():
			man.global_position += Vector3.BACK * 3.6
		elif radial.length() < 3.6:
			man.global_position += radial.normalized() * (3.6 - radial.length())
	if not _lowered(game, man, forward, man.global_position - p):
		rt.held = 0.0
		return
	rt.held += clampf(delta, 0.0, .1)
	if rt.held < Witness.LOWER_TIME:
		return

	st.hand_choice = "spared"
	st.hand_here = true
	st.hand_x = man.global_position.x
	st.hand_y = man.global_position.y
	st.hand_z = man.global_position.z
	# Retire the entire combat actor, including elemental ticks and cues.
	# Do not put a spare in dead, grant a kill or leave a solid in the lane.
	game.enemies.erase(man)
	man.collision_layer = 0
	man.collision_mask = 0
	man.hide()
	man.queue_free()
	_stopped(root, st)
	game._message("HE STOPS AND LOOKS AT HIS HAND", 2.6)


static func _lowered(game, man: CharacterBody3D, forward: Vector3, offset: Vector3) -> bool:
	if game.hp <= 0 or game.swing_time > 0.0 or game.pitch >= Witness.LOWER_PITCH:
		return false
	if absf(offset.y) > 1.4 or absf(man.velocity.y) > .5:
		return false
	offset.y = 0
	if offset.length() >= Witness.LOWER_RANGE or forward.dot(offset.normalized()) < .55:
		return false
	var ray := PhysicsRayQueryParameters3D.create(game.player.global_position + Vector3.UP * 1.5,
		man.global_position + Vector3.UP, L.LAYER_WORLD | L.LAYER_PUSHABLE)
	return man.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func _stopped(root: Node3D, st: Dictionary) -> void:
	var man := Node3D.new()
	man.name = "looking_at_hand"
	man.position = Vector3(float(st.hand_x), float(st.hand_y), float(st.hand_z))
	root.add_child(man)
	Cast.paint(man, "closed_look", 2.14)
	root.set_meta(META, {"man": man})
	if st.get("notice_given", false):
		_in_hand(man)


static func interact(game, st: Dictionary, use: bool) -> String:
	var root: Node3D = game.level_root
	var p: Vector3 = game.player.position
	if not st.get("notice_taken", false):
		var board: Node3D = root.get_node("lift_notices")
		var at := board.to_local(p)
		if at.z > 0 and Vector2(at.x, at.z).length() < 2.2 and absf(p.y) < 1.4:
			if use:
				st.notice_taken = true
				board.get_node("family_drawing").hide()
				game._sound("page")
			return "[ E ] TAKE THE DRAWING"
	elif not st.get("notice_given", false) and st.hand_choice == "spared" and st.get("hand_here", false):
		var man := root.get_node_or_null("looking_at_hand") as Node3D
		if man and man.is_inside_tree() and p.distance_to(man.position) < 1.8 and game._interact_in_view(man, man.global_position + Vector3.UP):
			if use:
				st.notice_given = true
				game._sound("page")
				man.rotation.y = atan2(p.x - man.position.x, p.z - man.position.z)
				_in_hand(man, true)
			return "[ E ] HOLD OUT THE DRAWING"
	return ""


static func _in_hand(man: Node3D, offer := false) -> void:
	var paper := _sheet(man)
	paper.pixel_size = .00065
	paper.rotation.z = -.3
	paper.position = Vector3(-.61, .73, -.09)
	if offer:
		var give := paper.create_tween().set_trans(Tween.TRANS_SINE)
		give.tween_property(paper, "position", paper.position, .65).from(Vector3(-.16, 1.18, .55))


## Pinned at the lift where the guided arrivals wait.
static func _notice(root: Node3D, m: Dictionary, taken: bool) -> void:
	var board := L.box(root, "lift_notices", BOARD, Vector3(2.02, 1.4, .14), m.timber)
	board.rotation.y = .54
	for side in [-1, 1]:
		L.box(board, "notice_post", Vector3(.79 * side, -.85, -.14), Vector3(.14, 1.38, .14), m.dark)
		L.box(board, "bracket", Vector3(0, .64 * side, .08), Vector3(2.06, .075, .055), m.iron, false)
		L.cylinder(board, "tack", Vector3(.78 * side, .48, .093), .033, .028, m.brass).rotation.x = PI / 2
	var sheet := _sheet(board)
	sheet.visible = not taken
	sheet.double_sided = false
	sheet.pixel_size = .0029
	sheet.position.z = .079


static func _sheet(parent: Node3D) -> Sprite3D:
	var sheet := Sprite3D.new()
	sheet.name = "family_drawing"
	sheet.texture = DRAWING
	sheet.modulate = Color("d6bc95")
	parent.add_child(sheet)
	return sheet
