extends RefCounted

## Turns the thin glowing boxes that stand in for lit windows into rooms behind leaded glass.


static func dress(level: Node, ember: Material, glow := Color("ff9040"), strength := 1.5) -> int:
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/lit_window.gdshader")
	glass.set_shader_parameter("glow", glow)
	glass.set_shader_parameter("strength", strength)
	var count := 0
	for visual: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if visual.material_override != ember or not visual.mesh is BoxMesh:
			continue
		var size := (visual.mesh as BoxMesh).size
		if size.y < .8 or minf(size.x, size.z) > .1 or maxf(size.x, size.z) < .4 or maxf(size.x, size.z) > size.y * 1.3:
			continue
		visual.material_override = glass
		count += 1
	return count
