extends Node3D
## The painted people of Ashen Gate: townsfolk drawn by hand and lit like every
## other character in the game. `swap` puts a painting in place of a plain figure.
## The paintings are in art/cast/src; scripts/tools/bake_cast.gd turns them into
## the lit sprites in art/cast.

const Models := preload("res://scripts/meshes_3d.gd")
const FOLDER := "res://art/cast/%s.res"

var look: ShaderMaterial
var _last := Vector3.INF
var _pace := 0.0
var _phase := 0.0
var _tilt := 0.0


static func has(who: String) -> bool:
	return ResourceLoader.exists(FOLDER % who)


## Paints `who` at the parent's origin, `height` metres tall from sole to crown.
## opts: wash (tint, alpha is its weight), ghost (0 to 1), lift (metres off the floor).
static func paint(parent: Node3D, who: String, height: float, opts := {}) -> Node3D:
	if not has(who):
		return null
	var path := FOLDER % who
	if not Models._sprite_assets.has(path):
		var baked := load(path)
		Models._sprite_assets[path] = {"albedo": baked.get_meta("albedo"), "normal": baked.get_meta("normal"),
			"volume": baked.get_meta("volume"), "bounds": baked.get_meta("bounds")}
	var rig := Models._sprite_rig(who, path, height, Vector2(.5, .5), Color("ffb866"), 0.0, 1.0)
	rig.name = "painted"
	# The lamp a person stands by lights them: they carry no light of their own.
	var glow: Node3D = rig.get_meta("eye_glow")
	glow.get_node("glow_light").free()
	rig.set_script(load("res://scripts/cast.gd"))
	parent.add_child(rig)
	Models._tag_actor_layers(rig)
	rig.position.y = float(opts.get("lift", 0.0))
	rig.look = rig.get_meta("sprite_mat")
	rig.look.set_shader_parameter("self_idle", 1.0)
	rig.look.set_shader_parameter("idle_time", float(hash(str(parent.get_path() if parent.is_inside_tree() else parent.name)) % 100) * .13)
	if opts.has("wash"):
		rig.look.set_shader_parameter("wash", opts.wash)
	var ghost := float(opts.get("ghost", 0.0))
	if ghost > 0.0:
		rig.look.set_shader_parameter("ghost", ghost)
		(rig.get_meta("sprite_mesh") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if ghost > 0.0 or rig.position.y > .05:
		(rig.get_meta("contact_shadow") as Node3D).visible = false
	return rig


## Hides the plain figure built under `figure` and paints `who` in its place.
## Anything named in `keep` stays: props held in the hand, lamps, labels.
static func swap(figure: Node3D, who: String, height: float, keep: Array = [], opts := {}) -> Node3D:
	if not has(who):
		return null
	for part: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if not _kept(part, figure, keep):
			part.visible = false
	return paint(figure, who, height, opts)


static func _kept(part: Node, figure: Node, keep: Array) -> bool:
	while part != figure:
		for word: String in keep:
			if str(part.name).contains(word):
				return true
		part = part.get_parent()
	return false


## A painting always turns to the eye, so a body that tips over tips sideways.
func _lean() -> void:
	var up: Vector3 = get_parent_node_3d().global_basis.y.normalized()
	var tilt := acos(clampf(up.y, -1.0, 1.0))
	if absf(tilt - _tilt) < .005:
		return
	_tilt = tilt if tilt > .02 else 0.0
	if _tilt == 0.0:
		basis = Basis.IDENTITY
	else:
		global_basis = Basis(Vector3.BACK, _tilt).scaled(get_parent_node_3d().global_basis.get_scale())


## People who are moved by their chapter walk there.
func _process(delta: float) -> void:
	if delta <= 0.0 or not is_visible_in_tree():
		_last = Vector3.INF
		return
	var at := global_position
	var speed := 0.0 if _last == Vector3.INF else Vector2(at.x - _last.x, at.z - _last.z).length() / delta
	_last = at
	_lean()
	# A jump is a scene change, not a stride.
	var pace := move_toward(_pace, 0.0 if speed > 12.0 else clampf(speed / 2.2, 0.0, 1.0), delta * 5.0)
	if pace == 0.0 and _pace == 0.0:
		return
	_pace = pace
	_phase = fmod(_phase + delta * (4.0 + 5.0 * pace), TAU)
	look.set_shader_parameter("walk_speed", _pace)
	look.set_shader_parameter("walk_phase", _phase)
