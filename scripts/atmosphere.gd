extends RefCounted

# In registry order for the zero-based stage API. Key angles are pitch and
# yaw in degrees. Haze is the distance in metres to 1/e transmission.
const GRADES := {
	"ch1_court": {
		"angle": Vector2(-33, -151), "key": "badcff", "power": 1.15, "fill": "97abc6", "energy": .62,
		"fog": "567391", "haze": 89., "mist": .005, "exposure": 1.19, "contrast": 1.01,
		"zenith": "0d1934", "horizon": "91a7c8", "corona": "dbf4ff", "disc": 1.0,
	},
	"ch2_tower": {
		"angle": Vector2(-26, 74), "key": "eed3bc", "power": 1.28, "fill": "baaed6", "energy": .69,
		"fog": "78628c", "haze": 94., "mist": .006, "exposure": 1.22, "contrast": .995,
		"zenith": "191436", "horizon": "c88385", "corona": "ffdeb1", "disc": .82,
	},
	"ch3_kiln": {
		"angle": Vector2(-39, 137), "key": "a5cfff", "power": 1.20, "fill": "b4bfdc", "energy": .84,
		"fog": "6a3c38", "haze": 112., "mist": .005, "exposure": 1.29, "contrast": .99,
		"zenith": "251b30", "horizon": "e37842", "corona": "ffa44c", "disc": 0.,
	},
	"bonaval": {
		"angle": Vector2(-29, -49), "key": "ffcf96", "power": 1.58, "fill": "adbdd8", "energy": .73,
		"fog": "b1aba0", "haze": 154., "mist": .004, "exposure": 1.12, "contrast": 1.015,
		"zenith": "233353", "horizon": "f8bd87", "corona": "ffe8c6", "disc": .7,
	},
	"ch4_hollow": {
		"angle": Vector2(-42, -124), "key": "9bddff", "power": 1.16, "fill": "acafda", "energy": .81,
		"fog": "544675", "haze": 88., "mist": .005, "exposure": 1.21, "contrast": 1.0,
		"zenith": "191843", "horizon": "bc83ab", "corona": "c2f8ff", "disc": .67,
	},
	"ch5_orchard": {
		"angle": Vector2(-24, 145), "key": "ffe1ac", "power": 1.19, "fill": "a3c9c4", "energy": .56,
		"fog": "3d655f", "haze": 122., "mist": .004, "exposure": 1.07, "contrast": 1.01,
		"zenith": "081e30", "horizon": "ffae76", "corona": "fff1b4", "disc": .55,
	},
	"ch6_register": {
		"angle": Vector2(-31, -116), "key": "ffcb9c", "power": 1.04, "fill": "b5bedb", "energy": .82,
		"fog": "884340", "haze": 78., "mist": .004, "exposure": 1.22, "contrast": .985,
		"zenith": "241526", "horizon": "d85730", "corona": "ff8c38", "disc": 0.,
	},
	"ch7_relay": {
		"angle": Vector2(-37, 122), "key": "bfe6fa", "power": 1.12, "fill": "9fc5d5", "energy": .66,
		"fog": "487580", "haze": 92., "mist": .005, "exposure": 1.18, "contrast": .99,
		"zenith": "071627", "horizon": "d48751", "corona": "d5eeff", "disc": .52,
	},
	"ch8_reach": {
		"angle": Vector2(-22, -143), "key": "ffdbb0", "power": 1.35, "fill": "aec6ce", "energy": .58,
		"fog": "88999b", "haze": 111.11, "mist": .004, "exposure": 1.10, "contrast": 1.016,
		"zenith": "263d49", "horizon": "daa875", "corona": "fff1ce", "disc": 0.,
	},
	"ch9_glass": {
		"angle": Vector2(-50, 42), "key": "a7c7ff", "power": .88, "fill": "9a9fca", "energy": .70,
		"fog": "655080", "haze": 108., "mist": .003, "exposure": 1.08, "contrast": .99,
		"zenith": "090820", "horizon": "703c70", "corona": "d7cfff", "disc": .48,
	},
	"ch10_breach": {
		"angle": Vector2(-28, 53), "key": "ffa696", "power": 1.08, "fill": "adb4dc", "energy": .75,
		"fog": "87414f", "haze": 83., "mist": .004, "exposure": 1.29, "contrast": .98,
		"zenith": "171024", "horizon": "a14142", "corona": "ff9b6c", "disc": .42,
	},
	"ch11_cathedral": {
		"angle": Vector2(-68, -134), "key": "95f3fc", "power": 1.28, "fill": "91c4ce", "energy": .70,
		"fog": "256879", "haze": 61., "mist": .005, "exposure": 1.18, "contrast": .99,
		"zenith": "0f7885", "horizon": "021723", "corona": "93dce9", "disc": 0.,
	},
	"ch12_house": {
		"angle": Vector2(-32, 127), "key": "93bbff", "power": .63, "fill": "a9cdec", "energy": .70,
		"fog": "435777", "haze": 111.11, "mist": .0035, "exposure": 1.21, "contrast": .995,
		# The House animates moon_strength with the hour and draws its own disc.
		"zenith": "0c193a", "horizon": "545781", "corona": "000000", "disc": 0.,
	},
	"ch13_iron": {
		"angle": Vector2(-36, -111), "key": "c6dbff", "power": 1.15, "fill": "adc2e9", "energy": .63,
		"fog": "788db0", "haze": 155., "mist": .002, "exposure": 1.15, "contrast": 1.0,
		"zenith": "080e30", "horizon": "778db8", "corona": "c2d6ff", "disc": 0.,
	},
	"ch14_flesh": {
		"angle": Vector2(-41, 65), "key": "ffbe9f", "power": .96, "fill": "c7b5d4", "energy": .82,
		"fog": "633954", "haze": 88., "mist": .003, "exposure": 1.18, "contrast": .99,
		"zenith": "140910", "horizon": "452539", "corona": "ffa788", "disc": 0.,
	},
	"ch15_watch": {
		"angle": Vector2(-48, -55), "key": "b3cfff", "power": 1.11, "fill": "afc1e0", "energy": .73,
		"fog": "5c7190", "haze": 115., "mist": .003, "exposure": 1.22, "contrast": .985,
		"zenith": "0c152a", "horizon": "a8725b", "corona": "cde6ff", "disc": .71,
	},
	"ch16_expedition": {
		"angle": Vector2(-25, -132), "key": "ffbc92", "power": 1.27, "fill": "b6acda", "energy": .73,
		"fog": "806686", "haze": 99., "mist": .004, "exposure": 1.15, "contrast": .995,
		"zenith": "231638", "horizon": "ffa568", "corona": "ffc284", "disc": 0.,
	},
	"ch17_briars": {
		"angle": Vector2(-19, 158), "key": "ffcd86", "power": 1.54, "fill": "bbb5d6", "energy": .68,
		"fog": "ae806c", "haze": 140., "mist": .003, "exposure": 1.10, "contrast": 1.005,
		"zenith": "251a35", "horizon": "ffad60", "corona": "ffdc87", "disc": 0.,
	},
	"ch18_isle": {
		"angle": Vector2(-38, 104), "key": "ffe4ac", "power": 1.39, "fill": "c2d3e2", "energy": .69,
		"fog": "adcbda", "haze": 245., "mist": .002, "exposure": .99, "contrast": 1.015,
		"zenith": "3775a3", "horizon": "ffda91", "corona": "fff1c8", "disc": 0.,
	},
}


static func profile(stage: Variant) -> Dictionary:
	if stage is int and stage >= 0 and stage < GRADES.size():
		return GRADES.values()[stage]
	return GRADES.get(stage, GRADES.ch1_court)


static func apply_grade(env: Environment, grade: Dictionary, moon: DirectionalLight3D = null) -> void:
	var angles := Vector3(grade.angle.x, grade.angle.y, 0.0)
	var sky_mat := env.sky.sky_material as ShaderMaterial
	sky_mat.set_shader_parameter("zenith", Color(grade.zenith))
	sky_mat.set_shader_parameter("horizon", Color(grade.horizon))
	sky_mat.set_shader_parameter("corona", Color(grade.corona))
	sky_mat.set_shader_parameter("moon_strength", grade.disc)
	sky_mat.set_shader_parameter("moon_axis", Basis.from_euler(angles * (PI / 180.0)).z)
	if moon != null:
		moon.rotation_degrees = angles
		moon.light_color = Color(grade.key)
		moon.light_energy = grade.power
	env.ambient_light_color = Color(grade.fill)
	env.ambient_light_energy = grade.energy
	env.fog_light_color = Color(grade.fog)
	env.fog_density = 1.0 / grade.haze
	env.volumetric_fog_albedo = Color(grade.fog).lerp(Color(grade.fill), .28)
	env.volumetric_fog_density = grade.mist
	env.tonemap_exposure = grade.exposure
	env.adjustment_contrast = grade.contrast


# Tint the toe with skylight. Keep the midtones neutral for painted actors
# and ease the brightest lamps away from display white.
static func color_curve(grade: Dictionary) -> GradientTexture1D:
	var fill := Color(grade.fill)
	var toe := Color(.012, .020, .045).lerp(Color(fill * .05, 1.0), .45)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0., .14, .42, .82, 1.])
	ramp.colors = PackedColorArray([toe, Color(.132, .14, .15), Color(.405, .41, .42),
		Color(.82, .815, .805), Color(.985, .976, .958)])
	var texture := GradientTexture1D.new()
	texture.width = 256
	texture.gradient = ramp
	return texture
