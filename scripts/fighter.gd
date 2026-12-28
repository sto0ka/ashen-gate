extends Node3D
## A painted champion with a real sword: the painting turns to the eye like every
## other character, the blade swings from the painted fist.

const Cast := preload("res://scripts/cast.gd")
const Models := preload("res://scripts/meshes_3d.gd")

var body: Node3D
var hand: Node3D
var looks: Array[Node3D] = []
var _fists: Array[Vector3] = []
var _worn := 0
var _shown := -1.0


## `paintings`: [[who, where the empty fist is (0 to 1 across and down)], ...]
static func make(title: String, height: float, paintings: Array, sword: Node3D) -> Node3D:
	var fighter: Node3D = load("res://scripts/fighter.gd").new()
	fighter.name = title
	fighter.body = Node3D.new()
	fighter.body.name = "body_pivot"
	fighter.add_child(fighter.body)
	var texel := 0.0
	for p: Array in paintings:
		var look := Cast.paint(fighter.body, p[0], height)
		var art: Dictionary = Models._sprite_assets[Cast.FOLDER % p[0]]
		# The first painting sets the scale: a bowed head makes nobody bigger.
		if texel == 0.0:
			texel = height / art.bounds.size.y
		look.scale = Vector3.ONE * texel * art.bounds.size.y / height
		var size: Vector2 = art.albedo.get_size()
		# Just behind the painted surface: the fingers close over the grip.
		fighter._fists.append(Vector3((.5 - p[1].x) * size.x * texel, (art.bounds.end.y - p[1].y * size.y) * texel, .24))
		look.visible = fighter.looks.is_empty()
		fighter.looks.append(look)
	fighter.hand = Node3D.new()
	fighter.hand.name = "sword_pivot"
	fighter.body.add_child(fighter.hand)
	fighter.hand.position = fighter._fists[0]
	fighter.hand.add_child(sword)
	fighter.set_meta("body_pivot", fighter.body)
	fighter.set_meta("sword_pivot", fighter.hand)
	return fighter


func wear(which: int) -> void:
	if which == _worn or which >= looks.size():
		return
	looks[_worn].visible = false
	looks[which].visible = true
	_worn = which


func _process(delta: float) -> void:
	hand.position = hand.position.lerp(_fists[_worn], minf(1.0, delta * 9.0))
	var hit := clampf(float(get_parent().get_meta("hit_flash", 0.0)), 0.0, 1.0)
	if hit != _shown:
		_shown = hit
		for look in looks:
			look.look.set_shader_parameter("hit_flash", hit * .5)
			look.look.set_shader_parameter("hit_recoil", hit)
	var touched: Variant = get_parent().get_meta("elemental") if get_parent().has_meta("elemental") else null
	if is_instance_valid(touched):
		looks[_worn].look.set_shader_parameter("frost_amount", 1.0 if touched.is_solid_frozen() else (.55 if touched.is_frozen() else 0.0))
		looks[_worn].look.set_shader_parameter("burn_amount", 1.0 if touched.is_burning() else 0.0)


## Puts painting `which` on a boss, if it is a painted one.
static func change(boss: Node, which: int) -> void:
	var rig: Variant = boss.get_meta("rig") if boss.has_meta("rig") else null
	if is_instance_valid(rig) and rig.has_method("wear"):
		rig.wear(which)
