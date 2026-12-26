extends SceneTree

const Surfaces := preload("res://scripts/surfaces.gd")
const Level := preload("res://scripts/level_builder.gd")
var failed := false


func _check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FAIL ", what)
		failed = true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	var mats := {}
	var cached := {}
	for palette in [mats, cached]:
		rng.seed = 91475
		Surfaces.setup(palette, rng)
		_check(rng.state == 5073986322154216348, "level RNG at end of material setup")
	for key in ["stone", "floor", "dark", "basalt", "clay", "timber", "iron", "brass", "copper"]:
		var mat: StandardMaterial3D = mats[key]
		_check(mat != cached[key], "independent tint " + key)
		_check(mat.albedo_texture == cached[key].albedo_texture, "reuse baked map " + key)
		_check(mat.normal_texture.get_image().has_mipmaps(), "mipmapped relief " + key)
		_check(mat.albedo_texture.get_image().has_mipmaps(), "mipmapped colour " + key)
	var level := Node3D.new()
	root.add_child(level)
	var tinted: StandardMaterial3D = mats.stone.duplicate()
	tinted.albedo_color = Color("c89a72")
	tinted.uv1_scale = Vector3.ONE * 0.43
	var paving: StandardMaterial3D = mats.floor.duplicate()
	paving.next_pass = ShaderMaterial.new()
	var wall := Level.box(level, "wall", Vector3.ZERO, Vector3(9, 4, 1), tinted)
	var other := Level.box(level, "return", Vector3.ZERO, Vector3(1, 4, 9), tinted)
	var post := Level.cylinder(level, "post", Vector3.ZERO, 0.25, 1.0, mats.stone)
	var altar := Level.box(level, "altar", Vector3.ZERO, Vector3.ONE, paving)
	var plank := Level.box(level, "plank", Vector3.ZERO, Vector3(1, 4, 1), mats.timber)
	Surfaces.dress_boxes(level)
	var dressed := wall.get_child(0).material_override as ShaderMaterial
	_check(dressed != null, "chapter stone duplicates keep their surface identity")
	if dressed:
		_check(dressed.get_shader_parameter("tint") == tinted.albedo_color, "chapter tint")
		_check(is_equal_approx(dressed.get_shader_parameter("scale_uv"), 0.43), "chapter scale")
		_check(dressed.get_shader_parameter("flags") != dressed.get_shader_parameter("courses"), "distinct top and side layouts")
		_check(other.get_child(0).material_override == dressed, "shared box material")
	_check(post.get_child(0).material_override == mats.stone, "no courses on cylinders")
	_check(altar.get_child(0).material_override == paving, "preserve special passes")
	_check(plank.get_child(0).material_override.shader == Surfaces.JOINERY, "orient plank grain")
	level.free()
	if not failed:
		print("SURFACES PASS")
	quit(int(failed))
