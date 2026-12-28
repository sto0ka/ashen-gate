extends RefCounted
## Cloth that looks like cloth: hanging pieces that move in the wind, and soft folded
## or filled shapes. Nothing here is solid.

const SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform vec4 tint : source_color;
uniform vec4 band : source_color;
uniform int bands = 0;       // stripes across the length
uniform bool hung = false;   // a flat piece on a rail or a pole, not a folded one
uniform bool sideways = false; // held by one side, not by the top
uniform float wind = 0.0;
uniform float torn = 0.0;
uniform float fork = 0.0;
uniform vec2 size = vec2(1.0);
varying vec2 at;
varying vec3 here;
void vertex() {
	at = UV;
	here = VERTEX;
	if (hung) {
		float along = sideways ? UV.x : UV.y;
		float across = sideways ? UV.y : UV.x;
		float gust = TIME * 2.6 + MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z;
		float push = wind * along;
		VERTEX.z += (sin(gust - along * 6.0) + sin(gust * 1.7 + across * 5.0) * 0.35) * push;
		VERTEX.z += sin(across * 15.0 + along * 2.0) * min(0.018, 0.05 * size.x) * (sideways ? 0.3 : 1.0);
		VERTEX.y -= sideways ? along * along * size.y * 0.35 : 0.0;
		float slope = cos(gust - along * 6.0) * push * 3.5;
		float pleat = cos(across * 15.0 + along * 2.0) * 0.32 * (sideways ? 0.3 : 1.0);
		NORMAL = normalize(NORMAL + (sideways ? vec3(slope, pleat, 0.0) : vec3(-pleat, slope, 0.0)));
	}
}
float grain(vec2 p) { return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.55); }
void fragment() {
	vec3 c = tint.rgb;
	vec2 thread;
	float worn = 0.0;
	if (hung) {
		float along = sideways ? at.x : at.y;
		float across = sideways ? at.y : at.x;
		float hem = 1.0 - torn * (0.6 + 0.5 * sin(across * 19.0) * sin(across * 7.0 + 1.0) - 0.4 * step(0.62, fract(across * 3.3)));
		hem -= fork * (1.0 - abs(across - 0.5) * 2.0);
		if (along > hem) discard;
		thread = at * size * 95.0;
		worn = smoothstep(0.5, 1.0, along);
		for (int i = 0; i < bands; i++) {
			float y = 0.90 - float(i) * 0.09;
			c = mix(c, band.rgb, step(abs(along - y), 0.02));
		}
	} else {
		thread = vec2(here.x + here.y * 0.6, here.z + here.y * 0.6) * 95.0;
		for (int i = 0; i < bands; i++) {
			float x = size.x * (0.36 - float(i) * 0.12);
			c = mix(c, band.rgb, step(abs(here.x - x), size.x * 0.026));
		}
	}
	c *= 0.80 + 0.20 * mix(grain(thread), 0.5 + 0.5 * sin(thread.x * 3.14) * sin(thread.y * 3.14), 0.5);
	c *= mix(1.0, 0.72, worn);
	ALBEDO = c;
	ROUGHNESS = 0.97;
	BACKLIGHT = hung ? c * 0.25 : vec3(0.0);
}
"""

static var _shader: Shader


static func _dye(tint: Variant, opts: Dictionary) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	var colour: Color = tint.albedo_color if tint is BaseMaterial3D else tint
	mat.set_shader_parameter("tint", colour)
	mat.set_shader_parameter("band", opts.get("band", colour.darkened(.5)))
	mat.set_shader_parameter("bands", int(opts.get("bands", 0)))
	return mat


static func _place(parent: Node3D, title: String, centre: Vector3, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = centre
	return node


## A flat piece facing +Z. opts: sideways (held at its left edge), wind, torn, fork, band, bands.
static func hang(parent: Node3D, title: String, centre: Vector3, size: Vector2, tint: Variant, opts := {}) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.orientation = PlaneMesh.FACE_Z
	mesh.size = size
	mesh.subdivide_width = 10
	mesh.subdivide_depth = 10
	var mat := _dye(tint, opts)
	mat.set_shader_parameter("hung", true)
	mat.set_shader_parameter("size", size)
	for key in ["sideways", "wind", "torn", "fork"]:
		if opts.has(key):
			mat.set_shader_parameter(key, opts[key])
	return _place(parent, title, centre, mesh, mat)


## A filled or folded piece. opts: layers, square (0 round .. 1 boxy), lumps, seed, band, bands, mat.
static func soft(parent: Node3D, title: String, centre: Vector3, size: Vector3, tint: Variant, opts := {}) -> MeshInstance3D:
	var layers := int(opts.get("layers", 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opts.get("seed", hash(title)))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var tall := size.y / layers
	for i in layers:
		var shift := Vector3(rng.randf_range(-.03, .03) * size.x, 0, rng.randf_range(-.03, .03) * size.z) if layers > 1 else Vector3.ZERO
		var wide := Vector3(size.x * rng.randf_range(.94, 1.0), tall * 1.12, size.z * rng.randf_range(.94, 1.0)) if layers > 1 else size
		_lump(tool, shift + Vector3.UP * (tall * (i + .5) - size.y * .5), wide, float(opts.get("square", .8)), float(opts.get("lumps", .05)), rng.randf() * 9.0)
	tool.index()
	tool.generate_normals()
	var mat := _dye(tint, opts)
	mat.set_shader_parameter("size", Vector2(size.x, size.z))
	return _place(parent, title, centre, tool.commit(), opts.get("mat", mat))


static func _lump(tool: SurfaceTool, centre: Vector3, size: Vector3, square: float, lumps: float, phase: float) -> void:
	var e := lerpf(1.0, .22, square)
	var rows := 10
	var turns := 24
	var grid: Array[PackedVector3Array] = []
	for r in rows + 1:
		var lat := lerpf(-PI * .5, PI * .5, float(r) / rows)
		var ring := PackedVector3Array()
		for t in turns:
			var lon := TAU * t / turns
			var p := Vector3(_pow(cos(lat), e) * _pow(cos(lon), e), _pow(sin(lat), e), _pow(cos(lat), e) * _pow(sin(lon), e))
			var crease := sin(p.x * 5.0 + phase) * cos(p.z * 4.0 + phase * 1.7) + .5 * sin(p.x * 11.0 - p.z * 9.0 + phase)
			p *= 1.0 + crease * lumps * (.4 if p.y < -.6 else 1.0)
			ring.append(centre + p * size * .5)
		grid.append(ring)
	for r in rows:
		for t in turns:
			var n := (t + 1) % turns
			for v: Vector3 in [grid[r][t], grid[r + 1][n], grid[r + 1][t], grid[r][t], grid[r][n], grid[r + 1][n]]:
				tool.add_vertex(v)


static func _pow(value: float, e: float) -> float:
	return signf(value) * pow(absf(value), e)


## A coat on a peg at `peg`, its back to -Z: a body that hangs from one point, a
## collar and two empty sleeves. `tall` is collar to hem.
static func coat(parent: Node3D, title: String, peg: Vector3, tall: float, tint: Color) -> Node3D:
	var whole := Node3D.new()
	whole.name = title
	parent.add_child(whole)
	whole.position = peg
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const DOWN := 12
	const ROUND := 18
	# Down from the peg: how far, half as wide, half as deep.
	var cut := [[0.0, .015, .015], [.03, .05, .04], [.09, .15, .06], [.16, .185, .07], [.4, .17, .075], [.7, .20, .085], [1.0, .235, .095]]
	for r in DOWN + 1:
		var t := float(r) / DOWN
		var k := 0
		while k < cut.size() - 2 and t > cut[k + 1][0]:
			k += 1
		var w := (t - float(cut[k][0])) / (float(cut[k + 1][0]) - float(cut[k][0]))
		for i in ROUND:
			var a := TAU * i / ROUND
			var fold := 1.0 + .16 * t * sin(a * 5.0 + 1.0) + .05 * sin(a * 9.0)
			tool.add_vertex(Vector3(cos(a) * lerpf(cut[k][1], cut[k + 1][1], w), 0, sin(a) * lerpf(cut[k][2], cut[k + 1][2], w)) * tall * fold + Vector3(0, -t * tall + .012 * t * sin(a * 3.0), 0))
	for r in DOWN:
		for i in ROUND:
			var n := (i + 1) % ROUND
			for v: int in [r * ROUND + i, (r + 1) * ROUND + i, r * ROUND + n, r * ROUND + n, (r + 1) * ROUND + i, (r + 1) * ROUND + n]:
				tool.add_index(v)
	tool.generate_normals()
	_place(whole, "coat_body", Vector3.ZERO, tool.commit(), _dye(tint, {}))
	for side: float in [-1.0, 1.0]:
		var sleeve := soft(whole, "coat_sleeve", Vector3(side * .19, -.40, .02) * tall, Vector3(.10, .62, .10) * tall, tint.darkened(.12), {"square": .35, "lumps": .08})
		sleeve.rotation.z = side * .07
	soft(whole, "coat_collar", Vector3(0, -.075, .045) * tall, Vector3(.21, .07, .08) * tall, tint.darkened(.25), {"square": .4, "lumps": .1})
	return whole
