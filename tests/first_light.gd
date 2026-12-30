extends SceneTree

## The glow waits for a chapter's real shaders, then comes back to exactly its own strength.
const FirstLight = preload("res://scripts/first_light.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _run() -> void:
	var env := Environment.new()
	env.glow_enabled = true
	env.glow_intensity = .53
	var light = FirstLight.new(env)
	root.add_child(light)
	check(light.is_settled(), "nothing to do before a chapter")

	# Keep every worker busy: the same as shaders still being made.
	var gate := {"shut": true}
	var jobs: Array[int] = []
	for i in OS.get_processor_count() + 2:
		jobs.append(WorkerThreadPool.add_task(func() -> void:
			while gate.shut:
				OS.delay_msec(2)))
	light.arrive()
	check(not env.glow_enabled, "no glow on the first picture")
	paused = true
	for i in 30:
		await process_frame
	check(not env.glow_enabled, "no glow while the shaders are being made")
	light.arrive()  # the next chapter, before this one had settled
	for i in 10:
		await process_frame
	check(not env.glow_enabled, "still none after a second arrival")
	gate.shut = false
	for id in jobs:
		WorkerThreadPool.wait_for_task_completion(id)
	var last := -1.0
	var smooth := true
	for i in 2000:
		await process_frame
		if env.glow_enabled:
			smooth = smooth and env.glow_intensity >= last and (last >= 0.0 or env.glow_intensity < .2)
			last = env.glow_intensity
		if light.is_settled():
			break
	check(light.is_settled(), "it settles, also while paused")
	check(env.glow_enabled and is_equal_approx(env.glow_intensity, .53), "the glow is back at its own strength")
	check(smooth, "it comes up gently")

	# Arriving half way up must not take the half for the whole.
	light.arrive()
	while not env.glow_enabled:
		await process_frame
	light.arrive()
	for i in 2000:
		await process_frame
		if light.is_settled():
			break
	check(is_equal_approx(env.glow_intensity, .53), "the strength survives two quick arrivals")

	# Whatever happens to the workers, the glow returns.
	light.arrive()
	light._waited = FirstLight.LIMIT
	light._process(.01)
	check(env.glow_enabled, "the limit holds")
	while not light.is_settled():
		await process_frame

	var main := FileAccess.get_file_as_string("res://scripts/main.gd")
	check(main.contains("first_light.arrive()"), "a chapter load asks for it")
	paused = false
	light.free()
	print("%s first_light: %d checks, %d failures" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures else 0)
