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


## Lays a painting made from straight above on the floor, head toward -z. The sheet
## is raised a little under the body, so it has thickness at a low angle.
static func lay(parent: Node3D, who: String, length: float) -> MeshInstance3D:
	if not has(who):
		return null
	var key := "laid_" + who
	if not Models._sprite_assets.has(key):
		var baked := load(FOLDER % who)
		var albedo: Texture2D = baked.get_meta("albedo")
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = albedo
		mat.albedo_color = Color(.74, .73, .74)
		mat.normal_enabled = true
		mat.normal_texture = baked.get_meta("normal")
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = .45
		mat.roughness = .9
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		Models._sprite_assets[key] = {"mat": mat, "mesh": _sheet(albedo)}
	var laid := MeshInstance3D.new()
	laid.name = "painted"
	laid.mesh = Models._sprite_assets[key].mesh
	laid.material_override = Models._sprite_assets[key].mat
	laid.scale = Vector3.ONE * length
	laid.position.y = .015
	parent.add_child(laid)
	return laid


static func _sheet(albedo: Texture2D) -> ArrayMesh:
	const ACROSS := 14
	const ALONG := 28
	var small := albedo.get_image()
	if small.is_compressed():
		small.decompress()
	small.clear_mipmaps()
	var wide := float(small.get_width()) / small.get_height()
	small.resize(ACROSS + 1, ALONG + 1, Image.INTERPOLATE_TRILINEAR)
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in ALONG + 1:
		for x in ACROSS + 1:
			# Average the neighbours: full height only well inside the outline.
			var sum := 0.0
			for step: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var at := Vector2i(x, y) + step
				if at.x >= 0 and at.y >= 0 and at.x <= ACROSS and at.y <= ALONG:
					sum += small.get_pixelv(at).a
			var uv := Vector2(float(x) / ACROSS, float(y) / ALONG)
			out.set_uv(uv)
			out.add_vertex(Vector3((uv.x - .5) * wide, .085 * smoothstep(.25, 1.0, sum / 5.0), uv.y - .5))
	for y in ALONG:
		for x in ACROSS:
			var i := y * (ACROSS + 1) + x
			for k: int in [i, i + 1, i + ACROSS + 1, i + 1, i + ACROSS + 2, i + ACROSS + 1]:
				out.add_index(k)
	out.generate_normals()
	out.generate_tangents()
	return out.commit()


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
