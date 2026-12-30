extends SceneTree
## Off-screen Medium walk. LEVELS=ch1_court,... OUT=/absolute/directory
## ./run.sh --resolution 640x360 --script tools/motion.gd
## Then node tools/motion.mjs /absolute/directory/ch1_court
## Set REFERENCE=1 to repeat with the former Medium fog and shadow atlas.
## START and COUNT select a shorter stretch. No saves or player input needed.

const SPEED := 8.5
const HZ := 30
# Feet, ordered from the entrance along the main street. The camera can pass
# closed gates. Do not use this survey to test whether a route is traversable.
const ROUTES := {
	"ch1_court": [[0,6,61],[0,0,48.5],[0,0,16],[4,0,8],[4,0,-4],[0,0,-14],[0,0,-45]],
	"ch2_tower": [[0,0,33],[0,0,17],[-11,0,8],[-11,3.5,-1.6],[-11,3.5,-4.4],[-11,6,-10],[0,6,-20],[0,6,-22.5],[0,9.5,-30],[0,9.5,-39]],
	"ch3_kiln": [[0,6,24.6],[-15,6,24.6],[-15,6,23],[-15,0,12.6],[-15,0,6],[-3,0,3],[-3,0,-10],[0,0,-22],[0,0,-39]],
	"bonaval": [[0,0,24],[0,0,6],[3,0,1],[3,0,-9],[0,0,-14],[0,0,-24]],
	"ch4_hollow": [[0,0,34],[0,0,9],[-3,0,4],[-3,0,-5],[0,0,-10],[0,0,-42]],
	"ch5_orchard": [[0,0,34],[0,0,13],[3,0,5],[3,0,-5],[0,0,-12],[0,0,-40]],
	"ch6_register": [[0,12,54],[0,12,35],[0,0,35],[0,0,10],[3,0,0],[0,0,-12],[0,0,-55]],
	"ch7_relay": [[0,0,80],[0,0,-22],[52,0,-22],[52,0,51]],
	"ch8_reach": [[0,0,47],[0,0,10],[-3,0,0],[0,0,-12],[0,0,-48]],
	"ch9_glass": [[0,0,42],[0,0,10],[3,0,1],[0,0,-15],[0,0,-45]],
	"ch10_breach": [[0,0,46],[0,0,15],[-2,0,3],[-2,0,-9],[0,0,-22],[0,0,-49]],
	"ch11_cathedral": [[0,0,45],[0,0,12],[4,0,3],[4,0,-4],[0,0,-15],[0,0,-45]],
	"ch12_house": [[0,0,38],[0,0,14],[4,0,6],[4,0,-5],[0,0,-14],[0,0,-35]],
	"ch13_iron": [[0,0,29],[0,0,7],[1,0,-4],[1,0,-22],[0,0,-32],[0,0,-58]],
	"ch14_flesh": [[0,0,32],[0,0,10],[-3,0,2],[-3,0,-4],[0,0,-13],[0,0,-49]],
	"ch15_watch": [[0,0,32],[0,0,14],[3,0,6],[3,0,-6],[0,0,-14],[0,0,-35]],
	"ch16_expedition": [[0,0,35],[0,0,6],[-3,0,-8],[-3,0,-20],[0,0,-29],[0,0,-59]],
	"ch17_briars": [[0,0,37],[0,0,12],[-3,0,0],[0,0,-12],[0,0,-62]],
	"ch18_isle": [[0,0,55],[0,0,34],[-3,0,17],[2,0,-8],[0,0,-29],[0,0,-56]],
}

var game
var cam: Camera3D
var folder := OS.get_environment("OUT")
var step := SPEED / HZ


func _initialize():
	call_deferred("_run")


func _run():
	if not folder.is_absolute_path() or RenderingServer.get_current_rendering_method() != "forward_plus":
		printerr("Set OUT to an absolute path and run with Forward+")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	load("res://scripts/save_system.gd").set_graphics_preset(game.settings, "Medium")
	game.settings.graphics_auto = false
	game.set_physics_process(false)
	game.player.set_physics_process(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	cam = Camera3D.new()
	cam.fov = game.BASE_FOV
	cam.far = game.camera.far
	root.add_child(cam)
	for id in OS.get_environment("LEVELS").split(",", false):
		seed(21)
		game._load_chapter(id, true, false)
		for i in 4:
			await physics_frame
		for layer in game.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		game.weapon_holder.visible = false
		cam.current = true
		# The engine draws with stand-in shaders at first; see first_light.gd.
		var start_at: Array = ROUTES[id][0]
		cam.global_position = Vector3(start_at[0], start_at[1] + 1.55, start_at[2])
		await create_timer(1.0).timeout
		while not game.first_light.is_settled():
			await process_frame
		paused = true
		Engine.time_scale = 0.0
		for particles in game.find_children("*", "GPUParticles3D", true, false):
			particles.speed_scale = 0
		await _walk(id, false)
		if OS.get_environment("REFERENCE") == "1":
			RenderingServer.environment_set_volumetric_fog_volume_size(48, 48)
			RenderingServer.directional_shadow_atlas_set_size(2048, false)
			await _walk(id, true)
		Engine.time_scale = 1.0
		paused = false
	game.audio_3d.stop_all()
	quit()


func _walk(id: String, old: bool):
	var path := Curve3D.new()
	for p in ROUTES[id]:
		path.add_point(Vector3(p[0], p[1] + 1.55, p[2]))
	var length := path.get_baked_length()
	var start := OS.get_environment("START").to_int()
	var end := floori(length / step)
	if OS.has_environment("COUNT"):
		end = mini(end, start + OS.get_environment("COUNT").to_int() - 1)
	var prefix := folder.path_join(id) + (".old" if old else "")
	var frames := FileAccess.open(prefix + ".rgb", FileAccess.WRITE)
	var log_file := FileAccess.open(prefix + ".jsonl", FileAccess.WRITE)
	var cuts := _cuts() if not old else []
	var t := Time.get_ticks_msec()
	for n in range(start, end + 1):
		var d := n * step
		var eye := path.sample_baked(d)
		var forward := path.sample_baked(minf(length, d + 6)) - path.sample_baked(maxf(0, d - 6))
		var yaw := atan2(-forward.x, -forward.z) + .48 * sin(d * TAU / 46)
		cam.global_transform = Transform3D(Basis(Vector3.UP, yaw), eye)
		game.player.global_position = eye - Vector3.UP * 1.55
		if n == start:
			for i in 14:
				await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		frames.store_buffer(frame.get_data())
		var row := {"n": n, "eye": [eye.x,eye.y,eye.z], "yaw": yaw, "fov": cam.fov,
			"w": frame.get_width(), "h": frame.get_height()}
		var crossing := []
		for cut in cuts:
			var distance := eye.distance_to(cut.at)
			if (distance < cut.limit) != cut.inside and cam.is_position_in_frustum(cut.at) and n > start:
				crossing.append(cut)
			cut.inside = distance < cut.limit
		if not crossing.is_empty():
			row.cuts = await _probe(crossing, prefix + ".%d" % n)
		log_file.store_line(JSON.stringify(row))
	frames.close()
	log_file.close()
	print("WALK ", prefix, " frames ", end - start + 1, " ms ", Time.get_ticks_msec() - t)


# Margin without fade is hysteresis. On approach the instance first appears
# at end - margin. Smooth fades are covered by the ordinary frame comparison.
func _cuts() -> Array:
	var cuts := []
	for v: GeometryInstance3D in game.level_root.find_children("*", "GeometryInstance3D", true, false):
		var limit := v.visibility_range_end - v.visibility_range_end_margin
		if v.is_visible_in_tree() and limit > 0 and limit <= 41 and v.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
			cuts.append({"node": v, "at": v.to_global(v.get_aabb().get_center()), "limit": limit, "inside": false})
	for l: Light3D in game.level_root.find_children("*", "Light3D", true, false):
		if l.is_visible_in_tree() and l.distance_fade_enabled and l.distance_fade_length < step and l.distance_fade_begin <= 41:
			cuts.append({"node": l, "at": l.global_position, "limit": l.distance_fade_begin, "inside": false})
	return cuts


# Difference at the very same pose isolates even a small pop from parallax.
func _probe(cuts: Array, prefix: String) -> Array:
	var names := []
	for c in cuts:
		names.append("%s %s" % [c.node.name, c.at])
		c.node.hide()
	for show_node in [false, true]:
		if show_node:
			for c in cuts:
				c.node.show()
				if c.node is Light3D:
					c.node.distance_fade_enabled = false
				else:
					c.end = c.node.visibility_range_end
					c.node.visibility_range_end = 0
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		var file := FileAccess.open(prefix + (".on" if show_node else ".off"), FileAccess.WRITE)
		file.store_buffer(frame.get_data())
		file.close()
	for c in cuts:
		if c.node is Light3D:
			c.node.distance_fade_enabled = true
		else:
			c.node.visibility_range_end = c.end
	return names
