extends SceneTree
## Turns the paintings in art/cast/src into lit sprites:
## godot --headless --path . --script scripts/tools/bake_cast.gd

const Models := preload("res://scripts/meshes_3d.gd")


func _init() -> void:
	var folder := "res://art/cast/src/"
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".png"):
			continue
		var out := "res://art/cast/%s.res" % file.get_basename()
		if FileAccess.file_exists(out) and FileAccess.get_modified_time(out) >= FileAccess.get_modified_time(folder + file):
			continue
		var image := Image.load_from_file(folder + file)
		image.convert(Image.FORMAT_RGBA8)
		var maps := Models._sculpt_sprite(image)
		image.fix_alpha_edges()
		image.generate_mipmaps()
		var baked := Resource.new()
		baked.set_meta("albedo", ImageTexture.create_from_image(image))
		baked.set_meta("normal", maps.normal)
		baked.set_meta("volume", maps.volume)
		baked.set_meta("bounds", maps.bounds)
		var error := ResourceSaver.save(baked, out, ResourceSaver.FLAG_COMPRESS)
		print("%s %s" % [file.get_basename(), "ok" if error == OK else error_string(error)])
	quit()
