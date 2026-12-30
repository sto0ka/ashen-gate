extends RefCounted

# Keep dimensions in the mesh. Collision, local UVs and transforms stay independent.
static var _boxes: Dictionary[Vector3, BoxMesh] = {}
static var _rounds: Dictionary[Vector4, CylinderMesh] = {}


static func box(node_name: String, size: Vector3) -> BoxMesh:
	# The press resizes one warning lane after construction.
	var shared := node_name != "punch_lane"
	if shared and _boxes.has(size):
		return _boxes[size]
	var mesh := BoxMesh.new()
	mesh.size = size
	if shared:
		_boxes[size] = mesh
	return mesh


static func cylinder(node_name: String, bottom: float, top: float, height: float, sides: int, mat: Material) -> CylinderMesh:
	# Builders open the mouth of each horn. Vertex shaders may need the extra rings.
	var deform := mat is ShaderMaterial
	var shared := not deform and node_name not in ["tube_horn", "receiver_horn", "horn_bell", "fallen_horn"]
	var key := Vector4(bottom, top, height, sides)
	if shared and _rounds.has(key):
		return _rounds[key]
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = sides
	if not deform:
		mesh.rings = 0
	if shared:
		_rounds[key] = mesh
	return mesh


static func fade_detail(visual: MeshInstance3D, node_name: String) -> void:
	# Use the builder's name before Godot renames duplicate siblings.
	if node_name not in ["gear_cog", "plate_rivet", "pan_rivet", "lamp_hood", "crate_strap", "wheel_spoke"]:
		return
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		visual.visibility_range_end = 42.0
		visual.visibility_range_end_margin = 8.0
		visual.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## `fine` is for High: the bigger map costs a laptop up to 15 ms, and only a side by
## side comparison shows it.
static func configure_shadows(viewport: Viewport, upscale: bool, fine := true) -> void:
	var moon := viewport.find_child("Moonlight", true, false) as DirectionalLight3D
	if not moon:
		return
	# One near shadow map avoids drawing the entire canopy twice on laptops.
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if upscale else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 26.0 if upscale else 46.0
	moon.directional_shadow_fade_start = 0.75 if upscale else 0.8
	# Medium keeps both cascades and their resolution, with half the depth storage.
	var half_depth := not fine and not upscale
	RenderingServer.directional_shadow_atlas_set_size(4096 if fine and not upscale else 2048, half_depth)


## Corner shading, mist and glow at half the care: about a tenth of a frame on a
## laptop, and frozen pictures side by side look the same. High keeps the engine's own.
static func configure_effects(fine: bool) -> void:
	RenderingServer.environment_set_ssao_quality(
		RenderingServer.ENV_SSAO_QUALITY_MEDIUM if fine else RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, .5, 2, 50.0, 300.0)
	# The 45 m mist holds up at 32 cells even among the closely spaced kiln lamps.
	var cells := 64 if fine else 32
	RenderingServer.environment_set_volumetric_fog_volume_size(cells, cells)
	RenderingServer.environment_glow_set_use_bicubic_upscale(fine)


static func finish_chapter(level: Node3D, chapter: String) -> void:
	# Instances hold their own references once the build finishes.
	_boxes.clear()
	_rounds.clear()
	for light: Light3D in level.find_children("*", "Light3D", true, false):
		if light.distance_fade_enabled or light is DirectionalLight3D:
			continue
		# Patrols and echo puzzles read the authored ranges for gameplay.
		var reach: float = light.omni_range if light is OmniLight3D else light.spot_range
		light.distance_fade_begin = 24.0 + reach * 1.6
		light.distance_fade_length = 18.0 + reach
		light.distance_fade_shadow = 12.0 + reach
		light.distance_fade_enabled = true

	for visual: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		# Small, smooth bulbs otherwise have over four thousand triangles each.
		var sphere := visual.mesh as SphereMesh
		if sphere and sphere.radial_segments == 64 and sphere.rings == 32 and visual.material_override is StandardMaterial3D:
			var size := visual.get_aabb().size * visual.global_basis.get_scale().abs()
			if size[size.max_axis_index()] > 2.0:
				continue
			sphere.radial_segments = 24
			sphere.rings = 12

	if chapter in ["ch1_court", "ch3_kiln"]:
		preload("res://scripts/static_batch.gd").apply(level)
