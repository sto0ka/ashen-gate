extends Node3D

## The Archivist. Rest coordinates are in metres, with the face looking down -Z.
## The mesh is shared across appearances. Pose, light and story state are per actor.
const PORTRAIT := preload("res://art/seraphina.png")
const CLOTH := Color("345270")
const DARK := Color("172338")
const LINING := Color("122434")
const EDGE := Color("59809a")
const GOLD := Color("d89c50")
const BRASS := Color("855029")
const LEATHER := Color("603629")
const INK := Color("211a21")
const SKIN := Color("bd8265")
const PARCHMENT := Color("eac78b")
const LAMP := Color("72efff")
const TRIM := Color("8bcecc")
enum {
	ROOT,
	SPINE,
	HEAD,
	ARM_R,
	ELBOW_R,
	HAND_R,
	ARM_L,
	ELBOW_L,
	HAND_L,
	THIGH_R,
	KNEE_R,
	FOOT_R,
	THIGH_L,
	KNEE_L,
	FOOT_L,
	CLOAK,
	LANTERN
}
const JOINTS := [
	["Pelvis", -1, Vector3(0, .98, 0)],
	["Spine", ROOT, Vector3(0, 1.19, 0)],
	["Head", SPINE, Vector3(0, 1.72, 0)],
	["RightShoulder", SPINE, Vector3(.247, 1.58, 0)],
	["RightElbow", ARM_R, Vector3(.335, 1.26, -.025)],
	["RightHand", ELBOW_R, Vector3(.335, .945, -.025)],
	["LeftShoulder", SPINE, Vector3(-.247, 1.58, 0)],
	["LeftElbow", ARM_L, Vector3(-.335, 1.26, -.025)],
	["LeftHand", ELBOW_L, Vector3(-.335, .945, -.025)],
	["RightHip", ROOT, Vector3(.126, 1, 0)],
	["RightKnee", THIGH_R, Vector3(.126, .57, 0)],
	["RightBoot", KNEE_R, Vector3(.126, .115, 0)],
	["LeftHip", ROOT, Vector3(-.126, 1, 0)],
	["LeftKnee", THIGH_L, Vector3(-.126, .57, 0)],
	["LeftBoot", KNEE_L, Vector3(-.126, .115, 0)],
	["Mantle", SPINE, Vector3(0, 1.54, .17)],
	["Lantern", HAND_R, Vector3(.335, .895, -.025)]
]
static var shared_mesh: ArrayMesh
var skeleton := Skeleton3D.new()
var tool: SurfaceTool
var fabric_surface := true
var vertex_count := 0
var phase := 0.0
var gait := 0.0
var last_time := -1.0
var gesture_name := ""
var gesture_time := 0.0
var gaze := Vector2.ZERO
var stance_yaw := 0.0
var voice := 0.0
var lamp: OmniLight3D
var crouch := 0.0
var lift := 0.0
var reach := Vector3.ZERO


func _init() -> void:
	name = "seraphina"
	skeleton.name = "Skeleton3D"
	add_child(skeleton)
	for j in JOINTS:
		var index := skeleton.add_bone(j[0])
		var pos: Vector3 = j[2]
		if j[1] >= 0:
			skeleton.set_bone_parent(index, j[1])
			pos -= JOINTS[j[1]][2]
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, pos))
	skeleton.reset_bone_poses()
	if shared_mesh == null:
		shared_mesh = _build()
	var skin := MeshInstance3D.new()
	skin.name = "Archivist"
	skin.mesh = shared_mesh
	skin.skin = skeleton.create_skin_from_rest_transforms()
	skin.skeleton = NodePath("..")
	skin.custom_aabb = AABB(Vector3(-1.3, -.5, -1.4), Vector3(2.6, 3.2, 2.8))
	skeleton.add_child(skin)
	var hook := BoneAttachment3D.new()
	skeleton.add_child(hook)
	hook.bone_name = "Lantern"
	lamp = OmniLight3D.new()
	lamp.name = "lantern_light"
	lamp.position = Vector3(0, -.27, -.12)
	lamp.light_color = LAMP
	lamp.light_energy = 1.05
	lamp.omni_range = 2.65
	hook.add_child(lamp)
	set_meta("lantern_light", lamp)
	set_meta("lantern_energy", lamp.light_energy)
	set_meta("step_triggered", false)
	animate(0, false, 0, "")
	last_time = -1


func _begin() -> void:
	vertex_count = 0
	tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(mesh: ArrayMesh, metal := false, glow := false, face := false) -> void:
	if not (metal or glow or face):
		var fabric := ShaderMaterial.new()
		fabric.shader = preload("res://shaders/archivist.gdshader")
		tool.set_material(fabric)
		tool.commit(mesh)
		tool = null
		return
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.metallic = .68 if metal else 0.0
	mat.roughness = .36 if metal else .85
	if glow:
		mat.emission_enabled = true
		mat.emission = LAMP
		mat.emission_energy_multiplier = 1.6
	if face:
		mat.albedo_texture = PORTRAIT
		mat.albedo_color = Color(.45, .42, .40)
		mat.metallic_specular = .08
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_texture = PORTRAIT
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = .65
	tool.set_material(mat)
	tool.commit(mesh)
	tool = null


func _vertex(p: Vector3, normal: Vector3, color: Color, bone: int, uv := Vector2.ZERO) -> void:
	var blend := 0.0
	var secondary := bone
	if bone == CLOAK:
		secondary = SPINE
		blend = smoothstep(.65, 1.56, p.y)
	elif bone == SPINE:
		secondary = ROOT
		blend = 1.0 - smoothstep(1.10, 1.36, p.y)
	tool.set_bones(PackedInt32Array([bone, secondary, 0, 0]))
	tool.set_weights(PackedFloat32Array([1.0 - blend, blend, 0, 0]))
	tool.set_uv(uv if uv != Vector2.ZERO else Vector2(p.x, p.y))
	tool.set_uv2(Vector2(p.z, 0))
	tool.set_normal(normal.normalized())
	tool.set_color(color.srgb_to_linear() if fabric_surface else color)
	vertex_count += 1
	tool.add_vertex(p)


# Turn a profile of [height, half width, half depth, depth offset] into a
# garment. A partial arc leaves the front of the cloak open over the boots.
func _loft(
	bone: int, center: Vector3, rows: Array, color: Color, folds := 0.0, gap := 0.0, sides := 20
) -> void:
	var base := vertex_count
	for k in rows.size():
		var row: Array = rows[k]
		var prev: Array = rows[maxi(0, k - 1)]
		var next: Array = rows[mini(rows.size() - 1, k + 1)]
		for i in range(sides + 1):
			var a := gap + (TAU - 2 * gap) * i / sides
			var wave := sin(12 * a + row[0] * .9)
			var factor := 1.0 + folds * wave
			var p := Vector3(sin(a) * row[1] * factor, row[0], -cos(a) * row[2] * factor + row[3])
			if bone == CLOAK and k == 0:
				p.y += .055 * sin(7 * a) + .05 * wave
			var slope: float = (
				((prev[1] - next[1]) * sin(a) * sin(a) + (prev[2] - next[2]) * cos(a) * cos(a))
				/ maxf(.001, next[0] - prev[0])
			)
			var angle := a - folds * 6.0 * cos(12 * a + row[0] * .9)
			var normal := Vector3(sin(angle), slope, -cos(angle))
			var tint := color.lerp(Color.BLACK, folds * (1.0 - wave) * 1.9)
			_vertex(center + p, normal, tint, bone)
			if i > 0 and k > 0:
				var j := base + k * (sides + 1) + i
				_quad(j - sides - 2, j - sides - 1, j, j - 1)


func _quad(a: int, b: int, c: int, d: int) -> void:
	for idx in [a, b, c, a, c, d]:
		tool.add_index(idx)


func _oval(bone: int, center: Vector3, size: Vector3, color: Color, sides := 12) -> void:
	var rows := []
	for k in 9:
		var a := (k - 4) * PI / 8
		rows.append([sin(a) * size.y, cos(a) * size.x, cos(a) * size.z, 0.0])
	_loft(bone, center, rows, color, 0, 0, sides)


func _rod(bone: int, start: Vector3, end: Vector3, r: float, color: Color, tip := -1.0) -> void:
	var axis := (end - start).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < .9 else Vector3.RIGHT).normalized()
	var v := u.cross(axis)
	var base := vertex_count
	for i in 9:
		var n := u * cos(i * PI / 4) + v * sin(i * PI / 4)
		_vertex(start + n * r, n, color, bone)
		_vertex(end + n * (tip if tip >= 0 else r), n, color, bone)
		if i > 0:
			var j := base + 2 * i
			_quad(j - 2, j, j + 1, j - 1)


func _build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	_begin()
	_loft(
		SPINE,
		Vector3.ZERO,
		[
			[.78, .28, .20, 0],
			[1, .238, .18, 0],
			[1.18, .171, .135, 0],
			[1.46, .216, .178, -.015],
			[1.58, .25, .127, 0],
			[1.69, .104, .097, 0]
		],
		CLOTH,
		.035,
		0,
		36
	)
	_loft(
		CLOAK,
		Vector3.ZERO,
		[
			[.22, .55, .415, .115],
			[.69, .427, .32, .103],
			[1.24, .33, .234, .085],
			[1.59, .28, .175, .045],
			[1.68, .134, .118, .03]
		],
		DARK,
		.089,
		1.0,
		52
	)
	_loft(
		ROOT,
		Vector3.ZERO,
		[[.43, .33, .244, .01], [.79, .29, .228, 0], [1.14, .185, .149, 0]],
		CLOTH,
		.066,
		.54,
		44
	)
	_loft(
		ROOT,
		Vector3.ZERO,
		[[.35, .06, .012, -.236], [.62, .098, .024, -.235], [1.15, .089, .019, -.151]],
		EDGE,
		.025
	)
	_loft(ROOT, Vector3.ZERO, [[1.092, .207, .165, 0], [1.18, .197, .16, 0]], LEATHER)
	for i in 3:
		var y := 1.376 + .08 * i
		_loft(
			SPINE,
			Vector3.ZERO,
			[
				[y, .369 - .023 * i, .232, -.005],
				[y + .082, .296 - .022 * i, .198, 0],
				[1.717, .135, .122, .015]
			],
			CLOTH if i != 1 else DARK,
			.029,
			0,
			40
		)
		_loft(
			SPINE,
			Vector3.ZERO,
			[[y, .372 - .023 * i, .245, -.005], [y + .018, .355 - .023 * i, .234, -.005]],
			EDGE,
			.029,
			0,
			40
		)
	# A short shoulder mantle overlaps the cape and the joints of both sleeves.
	_loft(
		SPINE,
		Vector3.ZERO,
		[[1.416, .381, .25, .012], [1.58, .363, .20, .016], [1.68, .18, .15, .014], [1.723, .115, .112, 0]],
		DARK,
		.041,
		1.07,
		48
	)
	_loft(SPINE, Vector3.ZERO, [[1.419, .385, .255, .012], [1.443, .383, .25, .012]], EDGE, .041, 1.07, 48)
	_hood()
	for side in [-1, 1]:
		_limb(side)
	_satchel()
	_lamp_frame(false)
	_finish(mesh)
	_begin()
	fabric_surface = false
	_face()
	_finish(mesh, false, false, true)
	_begin()
	_lamp_frame(true)
	_hardware()
	_finish(mesh, true)
	_begin()
	_oval(LANTERN, Vector3(.335, .632, -.025), Vector3(.049, .093, .049), LAMP)
	_oval(SPINE, Vector3(0, 1.542, -.261), Vector3(.019, .024, .014), LAMP)
	_finish(mesh, false, true)
	return mesh


func _hood() -> void:
	_oval(HEAD, Vector3(0, 1.86, .01), Vector3(.157, .205, .149), INK)
	_oval(SPINE, Vector3(0, 1.7, 0), Vector3(.13, .12, .115), DARK)
	# Sew concentric rings from the shadow inside the opening over the crown.
	var rings := [
		[.085, .116, -.158, INK],
		[.104, .143, -.196, LINING],
		[.117, .161, -.203, TRIM],
		[.123, .167, -.204, EDGE],
		[.143, .191, -.18, DARK],
		[.17, .21, -.165, CLOTH],
		[.191, .227, -.084, EDGE],
		[.182, .224, .067, CLOTH],
		[.153, .194, .148, CLOTH],
		[.094, .135, .205, DARK],
		[0, 0, .238, DARK]
	]
	var start := vertex_count
	for k in rings.size():
		var row: Array = rings[k]
		for i in 33:
			var a := TAU * i / 32
			var peak := pow(maxf(cos(a), 0), 12)
			var p := Vector3(
				row[0] * sin(a) * (1 - .12 * cos(a)),
				1.864 + row[1] * (cos(a) + .17 * peak),
				row[2] - .044 * cos(a)
			)
			var n := Vector3(sin(a), cos(a), clampf((k - 6) * .64, -1.8, 1.8))
			_vertex(p, n, row[3], HEAD)
			if k and i:
				var j := start + k * 33 + i
				_quad(j - 34, j - 1, j, j - 33)
	for side in [-1, 1]:
		_rod(HEAD, Vector3(.096 * side, 1.92, -.129), Vector3(.077 * side, 1.69, -.139), .029, INK, .008)


func _face() -> void:
	# Wrap the original painted features over the brow, nose and tapered jaw.
	for k in 21:
		var v := 1.0 - k / 20.0
		for i in 25:
			var angle := (i - 12) * .116
			var u := sin(angle)
			var nose := exp(-pow(u / .185, 2) - pow((v - .58) / .13, 2))
			var p := Vector3(
				u * .103 * (1 - .37 * smoothstep(.64, 1, v)),
				2.05 - .333 * v,
				-.084 - .104 * cos(angle) - .022 * nose + .044 * pow(2 * v - 1, 2)
			)
			_vertex(
				p,
				Vector3(u, .5 - v, -cos(angle)),
				Color.WHITE,
				HEAD,
				Vector2(129 - u * 16, 26 + 54 * v) / Vector2(256, 384)
			)
			if k and i:
				var j := k * 25 + i
				_quad(j - 26, j - 25, j, j - 1)


func _limb(side: int) -> void:
	var thigh := THIGH_R if side > 0 else THIGH_L
	var arm := ARM_R if side > 0 else ARM_L
	var leg := Vector3(.126 * side, 0, 0)
	_rod(thigh, leg + Vector3.UP, leg + Vector3.UP * .54, .116, DARK, .085)
	_loft(
		thigh + 1,
		leg,
		[[.08, .08, .087, 0], [.23, .077, .083, 0], [.45, .093, .098, 0], [.59, .087, .09, 0]],
		INK
	)
	for y in [.17, .46, .52]:
		_loft(thigh + 1, leg, [[y, .099, .103, 0], [y + .036, .098, .103, 0]], LEATHER)
	_loft(
		thigh + 2,
		leg,
		[[0, .088, .16, -.062], [.054, .099, .171, -.063], [.116, .09, .15, -.05], [.17, .076, .08, 0]],
		LEATHER
	)
	_loft(thigh + 2, leg, [[0, .09, .163, -.064], [.032, .1, .175, -.062]], INK)
	_loft(thigh + 2, leg, [[.094, .097, .156, -.05], [.126, .093, .138, -.046]], BRASS)
	var shoulder: Vector3 = JOINTS[arm][2]
	var elbow: Vector3 = JOINTS[arm + 1][2]
	var hand: Vector3 = JOINTS[arm + 2][2]
	_oval(arm, shoulder, Vector3(.102, .094, .105), DARK)
	# Two overlapping folds cover the joint as the sleeve rises.
	for i in 2:
		var y := 1.475 + .083 * i
		var width := .149 - .012 * i
		var axis := Vector3((.274 - .027 * i) * side, 0, 0)
		_loft(
			arm,
			axis,
			[[y, width, .177, 0], [y + .061, width - .015, .165, 0], [1.684, .041, .06, 0]],
			CLOTH if i else DARK,
			.032,
			0,
			32
		)
		_loft(arm, axis, [[y, width + .002, .179, 0], [y + .014, width, .178, 0]], EDGE, .032, 0, 32)
	_rod(arm, shoulder, elbow, .109, CLOTH, .078)
	_oval(arm + 1, elbow, Vector3(.082, .09, .085), DARK)
	_rod(arm + 1, elbow, hand, .084, DARK, .053)
	for i in 4:
		var p := hand + Vector3.UP * (.026 + i * .052)
		_rod(arm + 1, p, p + Vector3.UP * .04, .063 + i * .005, LEATHER if i == 0 else CLOTH)
	_oval(arm + 2, hand + Vector3.DOWN * .042, Vector3(.05, .072, .058), LEATHER)
	for i in 4:
		var knuckle := hand + Vector3(-side * .016, -.076, (i - 1.5) * .023)
		_rod(
			arm + 2,
			knuckle,
			knuckle + Vector3(-side * .015, -.032 if side > 0 else -.067, .003),
			.014,
			SKIN,
			.011
		)
	_oval(arm + 2, hand + Vector3(-side * .041, -.049, -.032), Vector3(.023, .038, .021), SKIN)


func _satchel() -> void:
	_rod(SPINE, Vector3(-.19, 1.571, -.231), Vector3(-.173, 1.676, -.099), .034, LEATHER)
	_rod(SPINE, Vector3(-.173, 1.676, -.099), Vector3(-.16, 1.664, .097), .034, LEATHER)
	_oval(SPINE, Vector3(-.042, 1.378, -.256), Vector3(.035, .034, .034), LEATHER)
	_rod(SPINE, Vector3(-.19, 1.571, -.231), Vector3(-.042, 1.378, -.256), .034, LEATHER)
	_rod(SPINE, Vector3(-.042, 1.378, -.256), Vector3(.091, 1.215, -.18), .034, LEATHER)
	_rod(ROOT, Vector3(.091, 1.215, -.18), Vector3(.24, 1.024, -.185), .034, LEATHER)
	_loft(
		ROOT,
		Vector3(.232, 0, -.19),
		[[.764, .097, .053, 0], [.8, .134, .078, 0], [1.01, .128, .08, 0], [1.055, .11, .045, 0]],
		LEATHER
	)
	_oval(ROOT, Vector3(.232, .989, -.242), Vector3(.139, .081, .042), BRASS)
	for side in [-1, 1]:
		var x: float = .232 + side * .078
		_rod(ROOT, Vector3(x, .81, -.251), Vector3(x, 1.025, -.268), .014, INK)
		_oval(ROOT, Vector3(x, .91, -.268), Vector3(.018, .023, .012), GOLD)
	for i in 2:
		var end := Vector3(.225 + i * .087, 1.229 - i * .054, -.169)
		_rod(ROOT, end + Vector3(-.052, -.237, 0), end, .034, PARCHMENT)
		_oval(ROOT, end, Vector3(.033, .008, .033), BRASS)


func _lamp_frame(metal: bool) -> void:
	var c := Vector3(.335, 0, -.025)
	if metal:
		for i in 6:
			var a := TAU * i / 6
			var p := c + Vector3(.07 * sin(a), .538, .07 * cos(a))
			_rod(LANTERN, p, p + Vector3.UP * .189, .007, GOLD)
		for side in [-1, 1]:
			_rod(LANTERN, c + Vector3(0, .895, 0), c + Vector3(side * .061, .755, 0), .008, GOLD)
		for y in [.524, .724]:
			_loft(LANTERN, c, [[y, .088, .088, 0], [y + .016, .088, .088, 0]], GOLD, 0, 0, 8)
	else:
		_loft(LANTERN, c, [[.452, 0, 0, 0], [.529, .088, .088, 0], [.54, 0, 0, 0]], BRASS, 0, 0, 8)
		_loft(
			LANTERN,
			c,
			[[.725, 0, 0, 0], [.734, .089, .089, 0], [.794, .026, .026, 0], [.803, 0, 0, 0]],
			BRASS,
			0,
			0,
			8
		)


func _hardware() -> void:
	_oval(SPINE, Vector3(-.176, 1.553, -.258), Vector3(.036, .037, .015), GOLD)
	_oval(SPINE, Vector3(-.176, 1.553, -.27), Vector3(.022, .022, .008), BRASS)
	_oval(SPINE, Vector3(0, 1.542, -.235), Vector3(.048, .056, .024), GOLD)
	_oval(ROOT, Vector3(.231, .946, -.283), Vector3(.021, .028, .01), GOLD)
	# The narrow gilt border follows the hanging tabard.
	for side in [-1.0, 1.0]:
		var tip := Vector3(.048 * side, .375, -.244)
		var fold := Vector3(.073 * side, .62, -.253)
		_rod(ROOT, tip, fold, .005, BRASS)
		_rod(ROOT, fold, Vector3(.064 * side, 1.10, -.174), .005, BRASS)
		_rod(ROOT, tip, Vector3(0, .365, -.249), .005, GOLD)
	_oval(ROOT, Vector3(0, 1.137, -.17), Vector3(.057, .043, .023), GOLD)
	for side in [-1, 1]:
		if side > 0:
			_oval(SPINE, Vector3(.169 * side, 1.52, -.207), Vector3(.035, .038, .023), GOLD)
		_rod(SPINE, Vector3(.17 * side, 1.52, -.213), Vector3(0, 1.478, -.255), .006, GOLD)


func _rotate(id: int, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	skeleton.set_bone_pose_rotation(id, Quaternion.from_euler(Vector3(pitch, yaw, roll)))


func animate(t: float, speaking: bool, speed: float, gesture: String) -> void:
	var dt := clampf(t - last_time, 0, .08) if last_time >= 0 else .016
	last_time = t
	var blend := 1.0 - exp(-dt * 9)
	gait = lerpf(gait, clampf(speed * .72, 0, 1), blend)
	voice = lerpf(voice, float(speaking), blend)
	var old_phase := phase
	phase += dt * minf(speed, 3.2) * 3.85
	set_meta("step_triggered", floori(phase / PI) != floori(old_phase / PI))
	if gesture != gesture_name:
		gesture_name = gesture
		gesture_time = 0
	var beat := floori(gesture_time * 3.2 / TAU)
	gesture_time += dt
	set_meta("gesture_beat", gesture == "winch" and floori(gesture_time * 3.2 / TAU) != beat)
	var swing := sin(phase) * gait
	var breath := sin(t * 2.15)
	var crank := gesture_time * 3.2
	var target := Vector3(.07 - .32 * swing, .14, 0)
	match gesture:
		"winch":
			target = Vector3(1.02 + .44 * sin(crank), .74 + .53 * cos(crank), 0)
		"unlock":
			target = Vector3(.83, .78 + .26 * sin(crank), -.11)
		"point":
			target = Vector3(1.48, .13, -.19)
		"beckon":
			target = Vector3(1.18, 1.01 + .62 * sin(gesture_time * 6), 0)
		"clutch_head":
			target = Vector3(1.64, 2.22, .51)
	reach = reach.lerp(target, blend)
	lift = lerpf(lift, float(gesture in ["lantern_raise", "lantern_wave"]), blend)
	crouch = lerpf(crouch, float(gesture == "kneel"), blend * .54)
	skeleton.set_bone_pose_position(ROOT, Vector3(.025 * swing, .98 - .05 * absf(swing) - .39 * crouch, 0))
	_rotate(SPINE, -.04 * gait - .21 * crouch + .012 * breath, .086 * swing, .018 * breath)
	skeleton.set_bone_pose_scale(CLOAK, Vector3(1 + .12 * crouch, 1 - .25 * crouch, 1 + .2 * crouch))
	_rotate(CLOAK, -.09 * gait - .05 * absf(swing), .052 * swing)
	for leg in [THIGH_R, THIGH_L]:
		var stride := swing if leg == THIGH_R else -swing
		var bend := maxf(0, gait * cos(phase) * (1 if leg == THIGH_R else -1)) * .48
		var pitch := .45 * stride + .56 * bend + crouch * (1.38 if leg == THIGH_R else .12)
		var knee := -bend - crouch * (1.5 if leg == THIGH_R else 1.61)
		_rotate(leg, pitch)
		_rotate(leg + 1, knee)
		_rotate(leg + 2, -pitch - knee - .23 * bend)
	var shoulder := .27 + .94 * lift + .068 * swing
	var elbow := 1.51 - .24 * lift + .025 * breath
	_rotate(ARM_R, shoulder, 0, .12)
	_rotate(ELBOW_R, elbow)
	_rotate(ARM_L, reach.x, 0, reach.z)
	_rotate(ELBOW_L, reach.y)
	# The handle swings freely under gravity even while she raises her arm.
	var parent := skeleton.get_bone_global_pose(HAND_R).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(
		LANTERN, parent.inverse() * Quaternion(Vector3.RIGHT, .096 * swing + .04 * sin(t * 2.6))
	)
	lamp.light_energy = 1.05 + .075 * sin(t * 7.4) + .45 * lift
	var look := Vector2.ZERO
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	# Her mark faces the Bell on the rim. Turn to address a player behind
	# her, leaving the director's world transform and scripted aims intact.
	if speed > .05 or gesture in ["winch", "unlock", "point", "kneel"]:
		stance_yaw = 0
	elif camera and speaking:
		var offset := to_local(camera.global_position)
		if offset.length_squared() < 64 and Vector2(offset.x, offset.z).length_squared() > .09:
			var yaw := atan2(-offset.x, -offset.z)
			# Measure against the holder so a scripted look-at takes precedence.
			var relative := wrapf(rotation.y + yaw, -PI, PI)
			if absf(relative) < .55:
				stance_yaw = 0
			elif absf(yaw) > .72:
				stance_yaw = relative - signf(relative) * .32
	rotation.y = rotate_toward(rotation.y, stance_yaw, dt * (6.0 if speed > .05 else 3.4))
	if camera:
		var eye := to_local(camera.global_position) - Vector3(0, 1.86 - .39 * crouch, 0)
		if eye.z < 0 and eye.length_squared() < 49:
			look = Vector2(
				clampf(atan2(eye.y, Vector2(eye.x, eye.z).length()), -.34, .24),
				clampf(atan2(-eye.x, -eye.z), -.68, .68)
			)
	gaze = gaze.lerp(look, 1 - exp(-dt * 5))
	_rotate(HEAD, gaze.x + .045 * voice * sin(t * 8) - .15 * crouch, gaze.y, .028 * sin(t * 1.3))
