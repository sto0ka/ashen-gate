extends SceneTree

## Drive the actual prompt, use and chapter dispatchers. Watch Count also
## uses these helpers to bring an earned, saved sheet up the optic lift.
const Count = preload("res://scripts/chapters/glass_count.gd")
const Glass = preload("res://scripts/chapters/chapter_9_glass.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Memory = preload("res://scripts/depth/remembrance.gd")
const Save = preload("res://scripts/save_system.gd")
const L = preload("res://scripts/level_builder.gd")
var g
var checks := 0
var failures := 0


func _initialize():
	create_timer(160.).timeout.connect(func(): quit(1))
	call_deferred("_run")


func check(ok: bool, why: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", why)


func setup():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	g.level_states.ch5_orchard.heart_choice = "caelen"
	g.story_flags.append("hesk_home")
	g.settings.reduced_effects = true
	g.settings.reduced_motion = true
	await physics_frame


func mount(id: String):
	g._load_chapter(id, true, false)
	await physics_frame
	g.narrative.clear_chapter()
	g._capture_chapter_entry()


func step(seconds := .05):
	for j in ceili(seconds / .05):
		g._update_puzzles(.05)
		g.narrative.tick(.05)


func place(p: Vector3):
	g.player.position = p + Vector3.UP*.07
	g.player.velocity = Vector3.ZERO


func prompt(p: Vector3, words: String, use := false):
	place(p)
	g._update_prompt()
	check(words in g.labels.prompt.text, "%s expected %s got %s" % [p, words, g.labels.prompt.text])
	if use:
		g._use()


func walk(route: Array):
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .4
	shape.height = 1.72
	q.shape = shape
	q.collision_mask = L.LAYER_WORLD
	for i in route.size()-1:
		q.transform = Transform3D(Basis.IDENTITY, route[i]+Vector3.UP*.95)
		q.motion = route[i+1]-route[i]
		check(space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= .999, "walk %s to %s" % [route[i], route[i+1]])


func reload_game():
	check(Save.write_save(g), "write actual save")
	g._load_game()
	await physics_frame
	for group in ["winter_clerk", "winter_cart", "winter_door"]:
		check(not g.narrative.is_group_live(group), "no repeated " + group)


func take_sheet():
	var at := Count.DESK + Vector3.BACK * 1.65
	place(at)
	step()
	g.narrative.clear_chapter()
	prompt(at, "READ THE STOVE SHEET", true)
	step()
	check(g.level_root.get_meta(Count.META).card.visible and not g._state().winter_taken, "form precedes consent")
	prompt(at+Vector3.LEFT*.64, "WHO ELSE", true)
	step(5.7)
	check(g.narrative.get_active_line().get("line") == "Everyone, dear. It's a form.", "honest reply")
	prompt(at+Vector3.RIGHT*.64, "TAKE THE STOVE", true)
	check(g._state().winter_taken, "sheet in hand")


func knock(i: int, x: float):
	var pos := Count.door(i)+Vector3(x, 0, 1.7)
	place(pos)
	step()
	prompt(pos, "KNOCK", true)
	step()
	check(g.level_root.get_meta(Count.META).doors[i].person.visible, "someone answers %d" % i)


func enter(i: int, x: float):
	var pos := Count.door(i)+Vector3(x, 0, 1.7)
	g.unpick_held = true
	prompt(pos, "LEAVE BLANK" if x>.33 else "WRITE %d" % (Count.HEADS[i] if x<-.33 else Count.HEADS[i]-1), true)
	step(.75)
	g.unpick_held = false
	var row := Count.heads(g._state())
	var d: Dictionary = g.level_root.get_meta(Count.META).doors[i]
	check(d.light.visible == (x<.33) and d.pane.visible == d.light.visible and d.stove.visible == d.light.visible, "stove matches entry")
	check(not d.person.visible and row[i] != "-", "door settled")
	for j in 4:
		g._use()
	check(Count.heads(g._state()) == row, "permanent stroke")


func done(label: String):
	g.free()
	print(label, " ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


func _run():
	await setup()
	g.level_states.ch8_reach.station_choice = "open"
	var old := Registry.default_state("ch9_glass")
	for key in Count.default_state():
		old.erase(key)
	g.level_states.ch9_glass = old
	await mount("ch9_glass")
	place(Vector3(-25, 0, 0))
	step()
	check(Memory.fact(g, "winter").is_empty() and not g._state().winter_taken, "old save / walk past")
	prompt(Count.DESK+Vector3.BACK, "HALLOWAY AT THE TUBE", true)
	check(not g.level_root.get_meta(Count.META).read, "arrival has the floor")
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 1.
	prompt(Count.DESK+Vector3.BACK, "AT THE TUBE", true)
	check(not g.level_root.get_meta(Count.META).read, "chapter title has the floor")
	g.narrative.chapter_timer = 0.
	walk([Vector3(-17,0,0), Count.DESK+Vector3.BACK*1.65, Vector3(-29,0,-2), Vector3(-29,0,-14),
		Vector3(-32,0,-15), Vector3(-32,0,-24.2), Count.door(0)+Vector3.BACK*1.7, Count.door(5)+Vector3.BACK*1.7])
	walk([Vector3(-32,0,-24.2), Vector3(-37,0,-24.2), Vector3(-37,0,-25), Vector3(-51,0,-25)])
	walk([Vector3(-37,0,-25), Vector3(-37,0,-29), Vector3(-19,0,-29)])
	walk([Vector3(-19,0,-28), Vector3(-24,0,-28), Vector3(-24,0,-50)])
	walk([Vector3(-22.6,0,-28), Vector3(-25.4,0,-50)])
	await take_sheet()
	await reload_game()
	knock(0,-.58)
	g.unpick_held = true
	g._use()
	step(.2)
	g.unpick_held = false
	step()
	check(Count.heads(g._state()) == Count.EMPTY, "release cancels")
	await reload_game()
	check(g.level_root.get_meta(Count.META).doors[0].person.visible, "open door restored")
	enter(0,-.58)
	await reload_game()
	check(g.level_root.get_meta(Count.META).doors[0].light.visible, "partial round saved")
	for i in [2,1,5,3,4]:
		var x: float = [0., .55, 0., -.55, .55, -.55][i]
		knock(i,x)
		enter(i,x)
	await reload_game()
	check(g._state().winter_heads == "503203" and Memory.fact(g, "winter") == "marked", "six exact entries")
	check(g.story_flags.count("winter_round") == 1 and not g.level_root.get_meta(Count.META).doors[1].pane.visible, "sickbed dark")
	g._restart_chapter()
	await physics_frame
	check(not g._state().winter_taken and not g.story_flags.has("winter_round"), "restart rolls back")
	g.level_states.ch5_orchard.heart_choice = "ilse"
	g.level_states.ch9_glass.merge({"clinic_done":true, "clinic_choice":"lend", "clinic_filed":true},true)
	await mount("ch9_glass")
	prompt(Glass.Checkpoint.STAND_STAFFED, "[ E ]")
	prompt(Glass.Checkpoint.STAND_READER, "[ E ]")
	await take_sheet()
	for i in 6:
		knock(i,.55)
		enter(i,.55)
	check(Memory.fact(g, "winter") == "blank" and g._state().winter_heads == "000000", "every line blank")
	done("GLASS COUNT")
