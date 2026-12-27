extends RefCounted

# Keep chapter palettes as ordinary, duplicable materials. Their base maps also
# cover curved objects, loose rubble and meshes with their own surface passes.
const MASONRY := preload("res://shaders/surface_masonry.gdshader")
const JOINERY := preload("res://shaders/surface_joinery.gdshader")
const GRID := 64
const PIGMENTS := {
	"stone": "858680", "dark": "505a5d", "floor": "596062", "basalt": "37343b",
	"clay": "a18a79", "timber": "60442e", "iron": "495058", "brass": "c69b5a", "copper": "a36541",
}
static var _maps := {}
static var _courses := {}
static var _weather: Texture2D


static func setup(mats: Dictionary, rng: RandomNumberGenerator) -> void:
	# Preserve the level generator's stream, including on cache hits. The old
	# stone, basalt, plank and two metal generators drew these values.
	for count in [32, 32, 7 * 7 * 3]:
		rng.randi_range(0, 2147483647)
		for i in count:
			rng.randf()
	for i in 128 * 128 + 2 * 64 * 64:
		rng.randf()
	if _maps.is_empty():
		_bake()
	mats.stone = _material("stone", "c8cecb", 0.76, 0.0, 0.32)
	mats.dark = _material("dark", "7d8b8c", 0.81, 0.0, 0.32)
	mats.basalt = _material("basalt", "897f88", 0.74, 0.0, 0.28)
	mats.floor = _material("floor", "989e9c", 0.56, 0.0, 0.30)
	mats.timber = _material("timber", "cdb7a0", 0.78, 0.0, 0.48)
	mats.iron = _material("iron", "9ea9b3", 0.49, 0.78, 0.62)
	mats.brass = _material("brass", "e6be82", 0.40, 0.84, 0.73)
	mats.copper = _material("copper", "b5c6ac", 0.51, 0.67, 0.65)
	mats.clay = _material("clay", "ba8064", 0.83, 0.0, 0.55)


static func _material(kind: String, tint: String, rough: float, metal: float, scale: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.albedo_texture = _maps[kind].albedo
	mat.normal_enabled = true
	mat.normal_texture = _maps[kind].normal
	mat.metallic = metal
	mat.roughness = rough
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * scale
	mat.uv1_world_triplanar = kind in ["stone", "dark", "floor", "basalt"]
	mat.set_meta(&"surface_kind", kind)
	return mat


## The grain of a palette entry on a material of one flat colour, which keeps
## that colour. With `courses` its boxes are also laid in blocks or boards.
static func grain(mat: StandardMaterial3D, kind: String, scale := .4, courses := false) -> StandardMaterial3D:
	if _maps.is_empty():
		_bake()
	var want := mat.albedo_color.srgb_to_linear()
	var pigment := Color(PIGMENTS[kind]).srgb_to_linear()
	mat.albedo_color = Color(want.r / pigment.r, want.g / pigment.g, want.b / pigment.b).linear_to_srgb()
	mat.albedo_texture = _maps[kind].albedo
	mat.normal_enabled = true
	mat.normal_texture = _maps[kind].normal
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * scale
	mat.uv1_world_triplanar = courses and _courses.has(kind)
	if courses:
		mat.set_meta(&"surface_kind", kind)
	return mat


# Run once after chapter construction. Share one shader material per palette
# entry and leave special effects, two-sided meshes and custom passes intact.
static func dress_boxes(level: Node) -> void:
	var shared := {}
	for mesh: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh is BoxMesh:
			continue
		var mat := mesh.material_override as StandardMaterial3D
		if not mat or not mat.has_meta(&"surface_kind"):
			continue
		if mat.next_pass or mat.cull_mode != BaseMaterial3D.CULL_BACK or mat.emission_enabled or mat.transparency:
			continue
		if not shared.has(mat):
			var kind: String = mat.get_meta(&"surface_kind")
			var surface := ShaderMaterial.new()
			if _courses.has(kind):
				surface.shader = MASONRY
				surface.set_shader_parameter("courses", _courses[kind])
				surface.set_shader_parameter("flags", _courses.floor)
				surface.set_shader_parameter("weather", _weather)
				surface.set_shader_parameter("rubble", kind == "dark")
				surface.set_shader_parameter("brick", kind == "clay")
			else:
				surface.shader = JOINERY
				surface.set_shader_parameter("timber", kind == "timber")
			surface.set_shader_parameter("tint", mat.albedo_color)
			surface.set_shader_parameter("base_map", mat.albedo_texture)
			surface.set_shader_parameter("relief", mat.normal_texture)
			surface.set_shader_parameter("scale_uv", mat.uv1_scale.x)
			surface.set_shader_parameter("rough", mat.roughness)
			surface.set_shader_parameter("metal", mat.metallic)
			shared[mat] = surface
		mesh.material_override = shared[mat]


## The same stones on a mesh that is a whole building, seen from both sides.
static func whole(kind: String, tint: Color, scale := 0.32) -> ShaderMaterial:
	if _maps.is_empty():
		_bake()
	var shader := Shader.new()
	shader.code = MASONRY.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;\n#define WHOLE")
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for spec: Array in [["courses", _courses[kind]], ["flags", _courses.floor], ["weather", _weather], ["rubble", kind == "dark"], ["brick", kind == "clay"],
			["tint", tint], ["base_map", _maps[kind].albedo], ["relief", _maps[kind].normal], ["scale_uv", scale], ["rough", .8], ["metal", 0.0]]:
		mat.set_shader_parameter(spec[0], spec[1])
	return mat


static func _noise(seed_value: int, frequency: float, size: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = 5
	return noise.get_seamless_image(size, size, false, false, 0.2)


static func _bake() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4003
	for kind in ["stone", "dark", "floor", "clay"]:
		_courses[kind] = _layout(kind, rng)
	var cloud := _noise(364, 0.023, 256)
	var grit := _noise(581, 0.14, 256)
	var grain := _noise(479, 0.067, 256)
	var stains := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			stains.set_pixel(x, y, Color(cloud.get_pixel(x, y).r, grain.get_pixel(x, y).r,
					cloud.get_pixel(y, x).r, grit.get_pixel(x, y).r))
	stains.generate_mipmaps()
	_weather = ImageTexture.create_from_image(stains)
	for kind in ["stone", "dark", "floor", "basalt", "clay", "timber", "iron", "brass", "copper"]:
		_maps[kind] = _finish(kind, stains)


# Each texel gives the offset and size of the block containing this cell.
# The shader can resolve millimetre joints without large baked wall maps.
static func _layout(kind: String, rng: RandomNumberGenerator) -> Texture2D:
	var layout := Image.create(GRID, GRID, false, Image.FORMAT_RGBA8)
	var y := 0
	while y < GRID:
		var height := rng.randi_range(4, 6)
		var x := rng.randi_range(-12, 0)
		var width_range := Vector2i(6, 13)
		match kind:
			"dark":
				height = rng.randi_range(3, 5)
				width_range = Vector2i(3, 9)
			"floor":
				height = rng.randi_range(6, 10)
				width_range = Vector2i(4, 10)
			"clay":
				height = 2
				x = y % 4
				width_range = Vector2i(4, 4)
		height = mini(height, GRID - y)
		if GRID - y - height < 3 and kind != "clay":
			height = GRID - y
		var end := x + GRID
		while x < end:
			var width := mini(end - x, rng.randi_range(width_range.x, width_range.y))
			if end - x - width < 3:
				width = end - x
			var split := height
			if kind == "floor" and rng.randf() < 0.62:
				split = rng.randi_range(3, height - 3)
			elif kind == "dark" and height >= 4 and rng.randf() < 0.32:
				split = 2
			for v in height:
				for u in width:
					var top := v < split
					layout.set_pixel(posmod(x + u, GRID), y + v, Color8(u, v if top else v - split,
							width, split if top else height - split))
			x += width
		y += height
	return ImageTexture.create_from_image(layout)


static func _fractures(size: int) -> Image:
	var lava := FastNoiseLite.new()
	lava.seed = 745
	lava.noise_type = FastNoiseLite.TYPE_CELLULAR
	lava.frequency = 6.0 / size
	lava.fractal_octaves = 1
	lava.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	lava.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	return lava.get_seamless_image(size, size, false, false, 0.12)


static func _finish(kind: String, noise: Image) -> Dictionary:
	var size := 256 if kind in ["stone", "dark", "floor", "timber", "basalt"] else 128
	var base := Image.create(size, size, false, Image.FORMAT_RGB8)
	var bump := Image.create(size, size, false, Image.FORMAT_RF)
	var pigment := Color(PIGMENTS[kind])
	var is_metal := kind in ["iron", "brass", "copper"]
	var patina := Color("56847a") if kind == "copper" else Color("695344")
	var strength := 0.54 if is_metal else 1.45
	var fractures := _fractures(size) if kind == "basalt" else null
	var fibers: Image
	if is_metal or kind == "timber":
		var streaks := FastNoiseLite.new()
		streaks.seed = 117
		streaks.frequency = 0.3
		fibers = streaks.get_seamless_image(size / 8, size)
		fibers.resize(size, size, Image.INTERPOLATE_CUBIC)
	for y in size:
		for x in size:
			var n := noise.get_pixel(x * 256 / size, y * 256 / size)
			var grain := n.a - 0.5
			var broad := n.r - 0.5
			var vein := n.g - 0.5
			var value := 1.0 + broad * 0.235 + vein * 0.17 + grain * 0.21
			var height := broad * 0.26 + vein * 0.18 + grain * 0.10
			var color := pigment * value
			if kind == "timber":
				# Bow the annual rings around occasional eyes in the grain.
				var v := float(y) / size
				var bend := noise.get_pixel(x, y).b - 0.5
				var rings := sin(TAU * (v * 32.0 + bend * 1.1 + broad * 0.48))
				var fiber := fibers.get_pixel(x, y).r - 0.5
				var oak := rings * 0.067 + fiber * 0.47 - pow(maxf(0.0, rings), 8.0) * 0.18
				color = pigment * (value + oak + broad * 0.28)
				height = oak * 0.26 + grain * 0.046
			elif is_metal:
				var scratch := fibers.get_pixel(x, y).r - 0.5
				var tarnish := smoothstep(0.04, 0.29, broad + vein * 0.3 + grain * 0.3)
				color = pigment.lerp(patina, tarnish * (0.94 if kind == "copper" else 0.41))
				color *= value + scratch * 0.22
				height = vein * 0.36 + grain * 0.15 + scratch * 0.085
			elif kind == "basalt":
				var seam := fractures.get_pixel(posmod(x + roundi(vein * 4.0), size),
						posmod(y + roundi(broad * 5.0), size)).r
				var fault := 1.0 - smoothstep(0.0, 0.083, seam + grain * 0.049)
				color = pigment.lerp(Color("59443c"), smoothstep(0.06, 0.29, broad) * 0.46)
				color *= value - fault * 0.29 + seam * 0.08
				height += vein * 0.28 - fault * 0.22
			elif kind == "clay":
				height = grain * 0.054 + broad * 0.2
			base.set_pixel(x, y, color)
			bump.set_pixel(x, y, Color(0.5 + height, 0, 0))
	bump.bump_map_to_normal_map(strength)
	base.generate_mipmaps()
	bump.generate_mipmaps(true)
	return {"albedo": ImageTexture.create_from_image(base), "normal": ImageTexture.create_from_image(bump)}
