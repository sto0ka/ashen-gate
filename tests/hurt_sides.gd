extends SceneTree

## A blow from out of sight leaves a mark on its side of the view, and the mark follows
## the turn of the head.
var g
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _blow(from: Vector3) -> void:
	g.hp = 100
	g.hurt_cooldown = 0.0
	g.parry_active_timer = 0.0
	g._hurt(12, g.player.global_position + from)


func _run() -> void:
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	g._load_chapter("ch1_court", true, false)
	g.pause_menu.hide()
	paused = false
	var marks = g.hurt_sides
	g.player.rotation.y = 0.0  # facing north, -z

	_blow(Vector3(0.4, 0, -3))
	check(marks.blows.is_empty(), "a blow from ahead needs no mark")
	_blow(Vector3(3, 0, 0))
	check(marks.blows.size() == 1 and absf(marks.side(marks.blows[0].from) - PI / 2) < .1, "east is on the right")
	_blow(Vector3(3, 0, .3))
	check(marks.blows.size() == 1, "the same enemy renews its mark")
	_blow(Vector3(-3, 0, 0))
	check(marks.blows.size() == 2 and marks.side(marks.blows[1].from) < -1.4, "west is on the left")
	g.player.rotation.y = -PI / 2  # turned to the east
	check(absf(marks.side(marks.blows[0].from)) < .15, "turning there brings it to the top")
	marks._process(.5)
	check(marks.blows.size() == 2, "it stays for a moment")
	marks._process(2.0)
	check(marks.blows.is_empty(), "and goes")

	marks.clear()
	g.hp = 100
	g.hurt_cooldown = 0.0
	g._hurt(5)
	check(marks.blows.is_empty(), "poison and falls have no side")
	for i in 7:
		_blow(Vector3(0, 0, 3).rotated(Vector3.UP, i * .5 - 1.5))
	check(marks.blows.size() <= 4, "never a whole ring of them")
	marks.clear()
	check(marks.blows.is_empty(), "a new life starts clean")
	_blow(Vector3(.4, 0, .2))
	check(marks.blows.is_empty(), "spikes under the feet have no side")
	_blow(Vector3(3, 0, 0))
	g._load_chapter("ch2_tower", true, false)
	check(marks.blows.is_empty(), "nor does a mark travel to the next chapter")

	g.audio_3d.stop_all()
	g.free()
	await process_frame
	print("%s hurt_sides: %d checks, %d failures" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures else 0)
