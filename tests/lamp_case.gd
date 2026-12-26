extends SceneTree

const L = preload("res://scripts/level_builder.gd")
const LampCase = preload("res://scripts/lamp_case.gd")
const Foliage = preload("res://scripts/foliage.gd")
var failures := 0


func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", description)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var level := Node3D.new()
	root.add_child(level)
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	var plain := StandardMaterial3D.new()
	var size := Vector3(.3, .4, .3)
	var lamp: MeshInstance3D = L.box(level, "lamp", Vector3.ZERO, size, glow, false).get_child(0)
	var twin: MeshInstance3D = L.box(level, "lamp", Vector3.ONE, size, glow, false).get_child(0)
	var drum: MeshInstance3D = L.cylinder(level, "ward_lantern", Vector3.ZERO, .2, .4, glow, false).get_child(0)
	check(lamp.material_overlay and lamp.material_overlay == twin.material_overlay, "matching lamps share a case")
	check(lamp.material_override == glow, "the glow itself stays under the chapter's control")
	check(drum.material_overlay and drum.material_overlay.get_shader_parameter("round_case"), "drums get a round case")
	check(not L.box(level, "lamp", Vector3.ZERO, size, plain, false).get_child(0).material_overlay, "an unlit box stays plain")
	check(not L.box(level, "lamp", Vector3.ZERO, Vector3(3, .4, .3), glow, false).get_child(0).material_overlay, "a light strip stays plain")
	for label: String in ["clamp_tip", "lamp_flame", "brazier_coals", "seal_prism", "headlamp", "vent_warning_lamp"]:
		check(not LampCase.is_lamp(label), label + " is not a lantern")
	var crown := Foliage.crown()
	check(crown == Foliage.crown() and crown.get_aabb().size.length() < 5.0, "crowns share one mesh of the expected size")
	check(crown.surface_get_array_len(0) <= 64 * 6, "a crown stays cheap")
	level.free()
	if failures == 0:
		print("LAMP CASE PASS")
	quit(mini(failures, 1))
