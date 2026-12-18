extends SceneTree


# Run after tools/bonaval.mjs with ./run.sh --headless --script tools/bonaval_import.gd
func _initialize() -> void:
	var source := "monastery" if "--monastery" in OS.get_cmdline_user_args() else "bonaval"
	var parts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://.tools/%s.json" % source))
	for part in parts:
		var mesh := ArrayMesh.new()
		for key in parts[part]:
			var s: Dictionary = parts[part][key]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = PackedFloat32Array(s.v).to_byte_array().to_vector3_array()
			arrays[Mesh.ARRAY_NORMAL] = PackedFloat32Array(s.n).to_byte_array().to_vector3_array()
			arrays[Mesh.ARRAY_TEX_UV] = PackedFloat32Array(s.uv).to_byte_array().to_vector2_array()
			arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(s.indices)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_name(mesh.get_surface_count() - 1, key)
		print(part, mesh.get_aabb())
		var err := ResourceSaver.save(mesh, "res://assets/bonaval/%s.res" % part, ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			quit(1)
			return
	quit()
