extends SceneTree

## What the pages of the other chapters speak of is there, in reach of the eye, and
## in nobody's way.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")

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


func mount(id: String, over := {}) -> void:
	g._init_level_states()
	g.story_flags.clear()
	g.triggered_volumes.clear()
	var st := Registry.default_state(id)
	st.merge(over, true)
	g.level_states[id] = st
	g._load_chapter(id, true, false)
	g.pause_menu.hide()
	paused = false
	for i in 2:
		await physics_frame


func find(what: String) -> Array:
	return g.level_root.find_children(what + "*", "Node3D", true, false)


## There, shown, near where it is read about, and not a thing to bump into.
func there(what: String, at: Vector3, reach: float) -> void:
	var all := find(what)
	check(not all.is_empty(), what + " is there")
	for one: Node3D in all.slice(0, 1):
		check(one.is_visible_in_tree(), what + " can be seen")
		check(one.global_position.distance_to(at) < reach, "%s is where it is read about (%s)" % [what, one.global_position])
		check(one.find_children("*", "CollisionShape3D", true, false).is_empty(), what + " is in nobody's way")


func _run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	TestAudio.install(g)
	g.set_physics_process(false)

	await mount("ch2_tower")
	there("worn_hollow", Vector3(7.5, 7, -23.8), .3)
	await mount("ch4_hollow")
	there("tray_scratches", Vector3(-12, 5.1, 1.2), .3)
	await mount("ch7_relay")
	there("line_plan", g.player.position, 12.0)
	await mount("ch9_glass")
	there("faces_to_let", Vector3(-9, 5.5, -47.8), 1.0)
	var his := find("his_face")
	check(his.size() == 1 and his[0].texture != null, "one of the faces is his")
	await mount("ch11_cathedral")
	there("tide_gauge", Vector3(0, 0, -34), 1.2)
	await mount("ch16_expedition")
	for what: String in ["cold_fire", "camp_dial", "carved_sky"]:
		there(what, Vector3(-23, 0, 17), 1.6)
	check(find("coals").is_empty(), "the fire is out")
	await mount("ch17_briars")
	there("ember_script", Vector3(11, 0, 36), .3)
	check(find("ember_script")[0].text.to_lower().replace("\n", " ") == "a door, if struck", "the cuts say what he reads")
	there("dent", Vector3(11, 1.4, 32.2), 1.4)
	there("ember_seat", Vector3(-11, 0, 22), 1.8)

	await mount("ch18_isle")
	there("scratched_mountain", Vector3(-12.1, .5, -19), .8)
	var gift: Node3D = find("fox_gift")[0]
	check(not gift.visible, "nothing on the shrine before the copper")
	g.player.position = Vector3(11, .1, 43.6)
	preload("res://scripts/chapters/chapter_18_isle.gd")._discover(g, true)
	check(g._state().isle_fox and gift.visible, "the copper, the prints and the fish after it")
	check(find("muddy_print").size() == 1 and gift.get_children().filter(func(n: Node) -> bool: return n is Node3D and (n as Node3D).position.y < .01 and (n as Node3D).position.z > .2 and (n as Node3D).position.z < .4).size() >= 4, "four prints")
	await mount("ch18_isle", {"isle_fox": true})
	there("fox_gift", Vector3(11, .7, 42), .3)
	print("TOLD THINGS %s: %d checks, %d failed" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures else 0)
