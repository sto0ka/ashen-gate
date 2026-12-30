extends SceneTree
## The model's walls carry an underside that also spans every doorway, exactly level with the paving,
## so the two flicker. Keeps the paving and drops whatever else lies in that plane over it.
## ./run.sh --headless --script tools/clear_church_floor.gd
const PATH := "res://assets/bonaval/monastery.res"

func _initialize() -> void:
	var old: ArrayMesh = load(PATH)
	var paving := -1
	for i in old.get_surface_count():
		if old.surface_get_name(i) == "flagstone": paving = i
	var over := AABB()
	for v: Vector3 in old.surface_get_arrays(paving)[Mesh.ARRAY_VERTEX]:
		over = over.expand(v) if over.size != Vector3.ZERO else AABB(v, Vector3.ONE * .0001)
	over = over.grow(.01)
	var fresh := ArrayMesh.new()
	fresh.resource_name = old.resource_name
	var dropped := 0
	for i in old.get_surface_count():
		var arrays := old.surface_get_arrays(i)
		if i != paving:
			var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var kept := PackedInt32Array()
			for k in range(0, index.size(), 3):
				var flat := true
				for n in 3:
					var p := at[index[k + n]]
					flat = flat and absf(p.y) < .002 and over.has_point(p)
				if flat: dropped += 1
				else: kept.append_array(index.slice(k, k + 3))
			arrays[Mesh.ARRAY_INDEX] = kept
		fresh.add_surface_from_arrays(old.surface_get_primitive_type(i), arrays)
		fresh.surface_set_name(i, old.surface_get_name(i))
		fresh.surface_set_material(i, old.surface_get_material(i))
	print("dropped %d faces, %d surfaces kept, bounds %s -> %s" % [dropped, fresh.get_surface_count(), old.get_aabb(), fresh.get_aabb()])
	fresh.take_over_path(PATH)
	print("saved: ", ResourceSaver.save(fresh, PATH, ResourceSaver.FLAG_COMPRESS) == OK)
	quit()
