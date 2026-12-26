extends RefCounted
## One cached mesh per moving part. Only the material's charge belongs to an individual rig.

const IRON := Color("485461")
const BLUED := Color("303840")
const CUT := Color("758791")
const EDGE := Color("c4cbc6")
const BRASS := Color("bb8545")
const GOLD := Color("e3b771")
const COPPER := Color("ac5d37")
const OAK := Color("69382299")
const HIDE := Color("462f2766")
const SEAM := Color("90604466")
const WOOL := Color("49505833")
const RUNE := Color("4dadb100")
const COAL := Color("ff691700")
const SAP := Color("92ca5300")

static var _parts := {}
static var _shader: Shader
static var _grain: ImageTexture

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


static func _finish() -> ShaderMaterial:
	if not _shader:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.08
		noise.fractal_octaves = 5
		var image := noise.get_seamless_image(256, 256)
		image.generate_mipmaps()
		_grain = ImageTexture.create_from_image(image)
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float charge = 0.0;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Vertex alpha selects the finish. Keep grain fixed to the moving part.
	vec2 p = local.xy + local.z * vec2(.61, -.74);
	float mottle = texture(grain, p * 1.9).r - .5;
	float pits = texture(grain, p * 10.0).r - .5;
	float lines = texture(grain, p * vec2(23., 1.4) + mottle * .11).r - .5;
	float metal = step(.8, COLOR.a);
	float wood = step(.5, COLOR.a) - metal;
	float ash = 1.0 - step(.3, COLOR.a);
	float fire = 1.0 - step(.1, COLOR.a);
	vec3 dye = COLOR.rgb * (.9 + mottle * .35 + pits * .16 + lines * (.06 + wood * .7));
	dye += vec3(.22, .19, .15) * smoothstep(.14, .35, pits + mottle) * ash;
	dye += metal * (smoothstep(.24, .36, lines) * .09 - smoothstep(.25, .38, pits) * .1);
	vec3 n = normalize(NORMAL + vec3(pits, mottle, lines) * (.09 + metal * .085));
	NORMAL = n;
	vec3 base = OUTPUT_IS_SRGB ? dye : pow(max(dye, vec3(.01)), vec3(2.2));
	ALBEDO = base;
	METALLIC = metal * .65;
	SPECULAR = .33;
	ROUGHNESS = .77 - metal * .38 + pits * .27;
	// Cool sky bounce keeps the silhouette legible in unlit passages.
	float sky = max(0., dot(n, normalize(vec3(-.45, .85, .5))));
	float glint = pow(max(0., dot(reflect(-VIEW, n), normalize(vec3(-.4, .63, .72)))), 8.);
	vec3 bounce = base * (.12 + sky * .49) + vec3(.13,.16,.19) * glint * metal;
	EMISSION = mix(bounce, base * (.68 + charge * 3.5), fire);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("grain", _grain)
	return mat


func build(root: Node3D, held: bool) -> void:
	var finish := _finish()
	root.set_meta("weapon_finish", finish)
	var grip := Transform3D.IDENTITY
	match root.name:
		&"axe":
			_part(root, "cleaver", _axe, finish)
			_part(root, "rune_glow", _rune, finish)
		&"arbalest":
			_part(root, "stock", _arbalest, finish)
			_part(root, "bolt_mesh", _bolt, finish)
		&"thurible":
			_part(root, "handle", _handle, finish)
			var eye := Node3D.new()
			eye.name = "censer_bowl"
			eye.position = Vector3(-.17, 0, 0)
			root.add_child(eye)
			_part(eye, "bowl_shell", _bowl, finish)
			grip.basis = Basis(Vector3.RIGHT, PI * .5) * Basis(Vector3.BACK, PI * .5)
		&"voltaic":
			_part(root, "tines", _fork, finish)
			_part(root, "spark_core", _spark, finish).position.y = .428
		_:
			return
	if held:
		_part(root, "glove", _glove, finish).transform = grip
		_part(root, "sleeve", _sleeve, finish).position = grip * Vector3(.063, -.035, .053)


func _part(parent: Node3D, id: String, sculpt: Callable, mat: Material) -> MeshInstance3D:
	if not _parts.has(id):
		sculpt.call()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vertices
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_COLOR] = _colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_parts[id] = mesh
		_vertices.clear()
		_normals.clear()
		_colors.clear()
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = _parts[id]
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.is_zero_approx():
		return
	_vertices.append(a)
	_vertices.append(b)
	_vertices.append(c)
	for i in 3:
		_normals.append(normal)
		_colors.append(color)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(a, b, c, color)
	_tri(c, d, a, color)


# Sweep elliptical sections along the centreline. A fixed transverse axis keeps bends from twisting.
func _sweep(path: Array, sizes: Array, color: Color, axis := Vector3.RIGHT, sides := 10) -> void:
	var prev := PackedVector3Array()
	for j in path.size():
		var at: Vector3 = path[j]
		var dir: Vector3 = path[mini(j + 1, path.size() - 1)] - path[maxi(j - 1, 0)]
		var back := axis.cross(dir).normalized()
		var right := dir.cross(back).normalized()
		var radius: Vector2 = sizes[j]
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * (i + .5) / sides
			ring.append(at + right * radius.x * cos(a) + back * radius.y * sin(a))
		for i in sides:
			var k := (i + 1) % sides
			if j == 0:
				_tri(at, ring[k], ring[i], color)
			else:
				_quad(prev[i], prev[k], ring[k], ring[i], color)
				if j == path.size() - 1:
					_tri(at, ring[i], ring[k], color)
		prev = ring


func _rod(a: Vector3, b: Vector3, radius: float, color: Color, end := -1.0, sides := 8) -> void:
	var axis := Vector3.RIGHT if absf((b - a).normalized().x) < .85 else Vector3.UP
	_sweep([a, b], [Vector2.ONE * radius, Vector2.ONE * (end if end >= 0 else radius)], color, axis, sides)


func _band(y: float, r: float, height: float, color: Color, ratio := 1.0) -> void:
	var a := Vector3.UP * (y - height * .5)
	var b := Vector3.UP * (y + height * .5)
	var lip := Vector3.UP * minf(.004, height * .25)
	var w := Vector2(r, r * ratio)
	_sweep([a, a + lip, b - lip, b], [w * .93, w, w, w * .93], color, Vector3.RIGHT, 12)


func _loop(at: Vector3, u: Vector3, v: Vector3, r: float, color: Color, count := 12) -> void:
	var path := []
	var radii := []
	for i in count + 1:
		var a := TAU * i / count
		path.append(at + u * cos(a) + v * sin(a))
		radii.append(Vector2.ONE * r)
	_sweep(path, radii, color, u.cross(v).normalized(), 5)


func _haft(top: float) -> void:
	_rod(Vector3.DOWN * .23, Vector3.UP * top, .035, OAK, .041, 12)
	_band(-.217, .048, .036, BLUED)
	_band(-.198, .045, .009, BRASS)
	_band(.0, .042, .32, HIDE)
	for i in 11:
		var y := -.14 + i * .029
		_loop(Vector3.UP * y, Vector3(.042, .01, 0), Vector3.BACK * .042, .003, SEAM)
	_band(.156, .048, .023, BLUED)
	_band(.168, .047, .007, BRASS)


func _sleeve() -> void:
	# The rolled cuff follows the wrist. The forearm points back towards the shoulder.
	_rod(Vector3.ZERO, Vector3.UP * .086, .056, HIDE, .08, 12)
	for i in 3:
		var y := .089 + .049 * i
		_band(y, .083 + i * .006, .05, HIDE if i != 1 else BLUED)
		_band(y - .021, .085 + i * .006, .007, BRASS if i else SEAM)
	for i in 10:
		var n := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 10)
		var p := Vector3.UP * .138 + n * .083
		_rod(p, p + n * .011, .009, GOLD, .006)
	_sweep([Vector3.UP * .2, Vector3.UP * .228, Vector3.UP * .251, Vector3.UP * .304, Vector3.UP * .34, Vector3.UP * .89],
		[Vector2(.08,.08), Vector2(.102,.098), Vector2(.09,.09), Vector2(.11,.114), Vector2(.103,.10), Vector2(.128,.13)],
		WOOL, Vector3.RIGHT, 12)


func _glove() -> void:
	var wrist := Vector3(.084, -.045, .076)
	_sweep([Vector3(.045,-.084,.026), Vector3(.049,-.056,.021), Vector3(.048,.047,.016), Vector3(.042,.079,.008)],
		[Vector2(.036,.047), Vector2(.057,.064), Vector2(.055,.068), Vector2(.034,.044)], HIDE)
	# Bent fingers wrap the far side and curl back into the palm.
	for i in 4:
		var p := Vector3(0, .06 - i * .039, 0)
		var scale := 1.0 - .044 * i
		var knuckle := p + Vector3(-.037, .002, -.049) * scale
		var curl := p + Vector3(-.064, .001, -.016) * scale
		var tip := p + Vector3(-.051, -.001, .034) * scale
		_sweep([p + Vector3(.05,0,-.034), knuckle, curl, tip, p + Vector3(-.015,-.007,.053), p + Vector3(.001,-.008,.048)],
			[Vector2(.022,.027), Vector2(.021,.025), Vector2(.021,.023), Vector2(.02,.022), Vector2(.018,.018), Vector2(.012,.011)], HIDE, Vector3.UP)
		_rod(curl.lerp(tip,.38), curl.lerp(tip,.48), .022, SEAM)
		_rod(knuckle.lerp(curl,.36), knuckle.lerp(curl,.54), .024, SEAM)
	_sweep([wrist, Vector3(.043,.017,.066), Vector3(.012,.067,.064), Vector3(-.03,.084,.039), Vector3(-.053,.07,.01), Vector3(-.058,.062,0)],
		[Vector2(.047,.047), Vector2(.04,.041), Vector2(.032,.034), Vector2(.028,.029), Vector2(.023,.022), Vector2(.013,.014)], HIDE, Vector3.BACK)
	_rod(Vector3(.004,.071,.059), Vector3(-.004,.075,.055), .033, SEAM)
	_rod(Vector3(.036,.043,.089), Vector3(.034,.046,.098), .011, BRASS, .007)


func _axe() -> void:
	_haft(.51)
	# Hooped eye and a short flared hammer poll.
	_band(.399, .068, .158, BLUED, .92)
	for y: float in [.321, .476]:
		_band(y, .071, .018, IRON, .93)
		_band(y, .069, .005, BRASS, .97)
	_band(.489, .048, .012, BRASS)
	_band(.504, .042, .013, OAK)
	_rod(Vector3(-.027,.51,0), Vector3(.025,.51,0), .006, CUT)
	_sweep([Vector3(.043,.4,0), Vector3(.102,.406,0), Vector3(.14,.411,0), Vector3(.147,.412,0)],
		[Vector2(.066,.053), Vector2(.037,.032), Vector2(.054,.046), Vector2(.048,.04)], IRON, Vector3.UP, 8)
	_rod(Vector3(.122,.408,0), Vector3(.13,.409,0), .049, BRASS, .051)
	# A convex edge with two nicks. The last two lands thin to less than a millimetre.
	var edge := PackedVector2Array([
		Vector2(-.35,.576), Vector2(-.384,.51), Vector2(-.401,.452), Vector2(-.403,.44),
		Vector2(-.394,.431), Vector2(-.406,.426), Vector2(-.41,.39), Vector2(-.408,.34),
		Vector2(-.398,.287), Vector2(-.392,.269), Vector2(-.384,.264), Vector2(-.39,.262),
		Vector2(-.369,.217), Vector2(-.331,.161), Vector2(-.284,.119)])
	var shoulder := PackedVector2Array()
	for i in edge.size():
		var t := (.576 - edge[i].y) / .457
		shoulder.append(Vector2(-.296 + t * .067 - sin(t * PI) * .084, edge[i].y + .038 - .077 * (1.0 - t)))
	var face := PackedVector2Array([Vector2(-.02,.46), Vector2(-.136,.46), Vector2(-.229,.49)])
	face.append_array(shoulder)
	face.append_array(PackedVector2Array([Vector2(-.245,.234), Vector2(-.221,.293), Vector2(-.17,.327), Vector2(-.09,.344), Vector2(-.02,.342)]))
	var tris := Geometry2D.triangulate_polygon(face)
	for sign_z: float in [-1, 1]:
		var surface := PackedVector3Array()
		for pt in face:
			surface.append(Vector3(pt.x, pt.y, sign_z * (.054 + pt.x * .101)))
		for i in range(0, tris.size(), 3):
			var a := surface[tris[i]]
			var b := surface[tris[i+1]]
			var c := surface[tris[i+2]]
			if sign_z > 0:
				_tri(a,c,b,IRON)
			else:
				_tri(a,b,c,IRON)
		for i in face.size():
			var a := surface[i]
			var b := surface[(i + 1) % face.size()]
			var bevel := Vector3.BACK * sign_z * .006
			var mid_a := Vector3(a.x, a.y, 0)
			var mid_b := Vector3(b.x, b.y, 0)
			if i >= 3 and i < 3 + edge.size() - 1:
				var left := edge[i - 3]
				var right := edge[i - 2]
				mid_a = Vector3(left.x,left.y,0)
				mid_b = Vector3(right.x,right.y,0)
				var l := a.lerp(mid_a,.87) + Vector3.BACK * .0015 * sign_z
				var r := b.lerp(mid_b,.87) + Vector3.BACK * .0015 * sign_z
				_land(a,b,r,l,CUT if i % 5 else Color("87959c"),sign_z)
				_land(l,r,mid_b,mid_a,EDGE,sign_z)
			else:
				var l := a + Vector3(a.x + .18, a.y - .4, 0).normalized() * .005 - bevel
				var r := b + Vector3(b.x + .18, b.y - .4, 0).normalized() * .005 - bevel
				_land(a,b,r,l,CUT,sign_z)
				_land(l,r,mid_b,mid_a,BLUED,sign_z)
		# Engraved borders trace the swept cheek.
		for line in [[Vector2(-.057,.444),Vector2(-.142,.445),Vector2(-.23,.472),Vector2(-.292,.511)],
				[Vector2(-.057,.357),Vector2(-.156,.35),Vector2(-.226,.32),Vector2(-.27,.273),Vector2(-.265,.214)]]:
			for i in line.size() - 1:
				_etch(line[i], line[i+1], .0024, BRASS, sign_z)
		for i in 16:
			var a := TAU * i / 16
			var center := Vector2(-.235,.397)
			_etch(center + Vector2.from_angle(a) * .068, center + Vector2.from_angle(a + TAU/16) * .068, .0025, BRASS, sign_z)
		for x: float in [0, -.102]:
			var p := Vector3(x,.4,sign_z * (.058 if x == 0 else .043))
			var n := Vector3.BACK * sign_z
			_rod(p,p+n*.006,.025,BRASS,.021)
			_rod(p+n*.006,p+n*.01,.016,BLUED,.013)
			_rod(p+n*.01,p+n*.013,.008,GOLD,.005,6)


func _land(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, side: float) -> void:
	if side > 0:
		_quad(a,b,c,d,color)
	else:
		_quad(d,c,b,a,color)


func _etch(a: Vector2, b: Vector2, radius: float, color: Color, side: float) -> void:
	var p := Vector3(a.x,a.y,side * (.054 + a.x * .101))
	var q := Vector3(b.x,b.y,side * (.054 + b.x * .101))
	var inset := Vector3.BACK * side * radius
	_rod(p - inset * .66, q - inset * .66, radius * 1.72, BLUED)
	_rod(p + inset * .51, q + inset * .51, radius, color)


func _rune() -> void:
	# A warded key cut through a lozenge.
	var strokes := [Vector2(-.235,.455),Vector2(-.267,.413),Vector2(-.235,.39),Vector2(-.203,.413),Vector2(-.235,.455),
		Vector2(-.235,.344),Vector2(-.216,.355)]
	for side: float in [-1,1]:
		for i in strokes.size() - 1:
			_etch(strokes[i], strokes[i+1], .0048, RUNE, side)
		_etch(Vector2(-.235,.373),Vector2(-.252,.366),.0045,RUNE,side)
		_etch(Vector2(-.14,.4),Vector2(-.182,.4),.003,RUNE,side)
		_etch(Vector2(-.29,.4),Vector2(-.313,.4),.003,RUNE,side)


func _arbalest() -> void:
	_haft(.126)
	_sweep([Vector3(0,.049,.36), Vector3(0,.109,.145), Vector3(0,.12,-.13), Vector3(0,.13,-.47), Vector3(0,.13,-.55)],
		[Vector2(.071,.099), Vector2(.06,.066), Vector2(.058,.054), Vector2(.073,.05), Vector2(.055,.041)], OAK)
	_rod(Vector3(0,.061,.294), Vector3(0,.058,.319), .088, BLUED, .09, 10)
	for z: float in [.16, .05, -.34, -.48]:
		_rod(Vector3(0,.116,z),Vector3(0,.116,z-.022),.073,BRASS,.073,10)
	_loop(Vector3(0,.12,-.599),Vector3.RIGHT*.068,Vector3.FORWARD*.093,.011,IRON)
	for side: float in [-1,1]:
		var x := Vector3.RIGHT * side
		var rail := x * .029 + Vector3.UP * .178
		_rod(rail + Vector3.BACK*.18,rail + Vector3.FORWARD*.54,.014,BLUED)
		_rod(rail + Vector3(0,.012,.15),rail + Vector3(0,.012,-.54),.004,CUT)
		# Recurved spring steel, with a brass spine and thorn-shaped nocks.
		var limb := [Vector3(0,.15,-.46), x*.122 + Vector3(0,.15,-.482), x*.241 + Vector3(0,.17,-.43),
			x*.36 + Vector3(0,.184,-.311), x*.428 + Vector3(0,.19,-.271), x*.485 + Vector3(0,.2,-.29)]
		_sweep(limb, [Vector2(.036,.038), Vector2(.033,.028), Vector2(.026,.024), Vector2(.02,.017),
			Vector2(.018,.014), Vector2(.012,.01)], IRON, Vector3.UP, 8)
		for i in limb.size() - 1:
			var p: Vector3 = limb[i] + Vector3.UP * (.033 - i*.004)
			var q: Vector3 = limb[i+1] + Vector3.UP * (.029 - i*.004)
			_rod(p,q,.006,BRASS)
			if i > 0:
				_rod(p,p + x * .043 + Vector3(0,.017,-.052),.013,BRASS,.001)
			if i == 1 or i == 3:
				_rod(limb[i],limb[i].lerp(limb[i+1],.22),.039-i*.004,HIDE)
		_rod(limb[4],limb[5],.021,BRASS,.004)
		_rod(limb[4],Vector3(0,.197,.108),.0038,Color("bba68866"))
		var latch := x*.056 + Vector3(0,.121,.106)
		_rod(latch,latch+Vector3.UP*.084,.013,BRASS)
		_rod(latch+Vector3.UP*.084,latch+Vector3.UP*.091,.011,SAP)
		for i in 5:
			var p := x*.056 + Vector3(0,.122,-i*.064)
			_rod(p,p+Vector3(0,.031,-.039),.006,BRASS,.002)


func _bolt() -> void:
	var p := Vector3.UP*.2
	_rod(p+Vector3.BACK*.14,p+Vector3.FORWARD*.54,.012,OAK)
	_rod(p+Vector3.FORWARD*.5,p+Vector3.FORWARD*.555,.016,BRASS)
	_rod(p+Vector3.FORWARD*.54,p+Vector3.FORWARD*.679,.036,SAP,.001,5)
	for side: float in [-1,1]:
		_sweep([p+Vector3(0,0,.123), p+Vector3(.015*side,.016,.094),p+Vector3(.003*side,.003,-.057)],
			[Vector2(.008,.004),Vector2(.032,.004),Vector2(.009,.002)], Color("71884666"), Vector3(side,1,0), 6)


func _handle() -> void:
	_rod(Vector3(-.195,0,0),Vector3(.14,0,0),.037,OAK)
	_rod(Vector3(-.113,0,0),Vector3(.101,0,0),.043,HIDE)
	for x: float in [-.173,-.117,.102]:
		_rod(Vector3(x-.012,0,0),Vector3(x+.012,0,0),.053,BRASS)
	_loop(Vector3(-.17,-.039,0),Vector3.RIGHT*.035,Vector3.UP*.043,.01,BRASS)


func _bowl() -> void:
	var center := Vector3.DOWN * .435
	for i in 3:
		var a := TAU * i / 3
		var n := Vector3(cos(a),0,sin(a))
		var start := Vector3.DOWN * .068
		var end := center + n*.138 + Vector3.UP*.056
		var link := (end - start) / 10
		for j in 10:
			var cross_axis := n.cross(Vector3.UP).rotated(link.normalized(),j * PI * .5)
			_loop(start + link * (j+.5), link*.67, cross_axis*.012, .004, BRASS, 8)
	_rod(center+Vector3.DOWN*.083,center+Vector3.UP*.083,.099,COAL,.084,12)
	for side: float in [-1,1]:
		var axis := Vector3.UP * side
		_sweep([center+axis*.049,center+axis*.076,center+axis*.124,center+axis*.14],
			[Vector2.ONE*.143, Vector2.ONE*.132, Vector2.ONE*.074, Vector2.ONE*.028], BLUED, Vector3.RIGHT, 12)
		_band(center.y+side*.053,.147,.017,BRASS)
		_band(center.y+side*.078,.131,.006,GOLD)
		_band(center.y+side*.131,.056,.011,BRASS)
		_rod(center+axis*.135,center+axis*.189,.03,BRASS,.004)
	for i in 12:
		var a := TAU * i / 12
		var n := Vector3(cos(a),0,sin(a))
		var p := center+n*.142
		_rod(p-Vector3.UP*.057,p+Vector3.UP*.057,.009,IRON)
		_loop(p, n.cross(Vector3.UP)*.036,Vector3.UP*.06,.006,BRASS,4)
		_rod(p,p+n*.014,.013,BRASS,.008)
		_rod(center+n*.126+Vector3.UP*.078,center+n*.078+Vector3.UP*.119,.008,COAL,.004)


func _fork() -> void:
	_haft(.246)
	_band(.195,.068,.052,BLUED)
	for i in 5:
		_band(.173+i*.012,.073,.007,COPPER)
	_band(.236,.084,.024,BRASS)
	for side: float in [-1,1]:
		var x := Vector3.RIGHT * side
		var path := [x*.022+Vector3.UP*.203,x*.099+Vector3.UP*.26,x*.128+Vector3.UP*.326,
			x*.128+Vector3.UP*.538,x*.117+Vector3.UP*.579]
		_sweep(path,[Vector2(.05,.043),Vector2(.043,.037),Vector2(.034,.031),Vector2(.027,.026),Vector2(.009,.008)],CUT,Vector3.BACK,8)
		var base: Vector3 = path[2]
		_rod(base,base+Vector3.UP*.078,.039,BLUED)
		for i in 6:
			var p := base+Vector3.UP*(.002+i*.013)
			_rod(p,p+Vector3.UP*.008,.041,COPPER)
		_rod(base+Vector3(0,.077,.028),base+Vector3(0,.192,.023),.008,BLUED)
		_rod(base+Vector3(0,.077,.034),base+Vector3(0,.192,.029),.004,RUNE)
		_rod(path[3]-Vector3.UP*.031,path[3],.033,BRASS,.036)
		_rod(path[3],path[3]-x*.047,.019,GOLD,.009)
		var terminal: Vector3 = path[3] - x * .047
		var bend := terminal - x * .043 - Vector3.UP * .039
		_rod(terminal, bend, .0028, RUNE)
		_rod(bend, bend + x * .016, .0028, RUNE)
		_rod(bend + x * .016, Vector3.UP * .437, .0028, RUNE)
	_rod(Vector3.UP*.233,Vector3.UP*.32,.029,IRON,.003)
	_loop(Vector3.UP*.27,Vector3.RIGHT*.047,Vector3.UP*.049,.008,BRASS)


func _spark() -> void:
	_sweep([Vector3.DOWN * .059, Vector3.DOWN * .008, Vector3.UP * .018, Vector3.UP * .061],
		[Vector2.ONE * .002, Vector2.ONE * .024, Vector2.ONE * .021, Vector2.ONE * .002], RUNE, Vector3.RIGHT, 6)
	_loop(Vector3.ZERO, Vector3.RIGHT * .041, Vector3(.012,.008,.041), .003, BRASS)
	_loop(Vector3.ZERO, Vector3(.032,.025,0), Vector3.BACK * .047, .002, RUNE)
