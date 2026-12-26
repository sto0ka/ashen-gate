extends SceneTree

## Isolated checks for the Chapter I gatehouse bar choice (Ware's lantern).
##
## Builds ch1_court, drives CourtWare directly (the parent wiring is simulated
## here), and verifies the handle positions, reachability, the three outcomes,
## that the bar and progress are never touched, and that the outcome survives a
## save/load round-trip.

const Ware = preload("res://scripts/chapters/court_ware.gd")
const Save = preload("res://scripts/save_system.gd")

var game
var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(90.0).timeout.connect(func() -> void: quit(1))
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game._load_chapter("ch1_court", true, false)
	await physics_frame
	await physics_frame

	var ctx: Dictionary = game.level_root.get_meta("court_ctx")
	var st: Dictionary = game._state()
	Ware.build(game, game.level_root, st, ctx)

	_defaults_and_positions(st)
	await _offer_and_outcomes(ctx)
	await _close_unseen(ctx)
	await _persistence()
	await _bar_and_progress()

	game.audio_3d.stop_all()
	game.free()
	await process_frame
	if failed == 0:
		print("COURT WARE PASS: gatehouse bar choice — handles, outcomes, traversal, persistence")
	quit(mini(failed, 1))


func _stand(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, 0.08, pos.z + 0.9)


func _defaults_and_positions(st: Dictionary) -> void:
	check(st.get("ware_outcome", "") == "unseen", "default outcome is unseen")
	check(game.level_root.has_meta("court_ware"), "machinery builds")
	# Both handles are on the player's side of the bar (south, z > BAR_Z).
	check(Ware.DRAW_POS.z > Ware.BAR_Z and Ware.BRACE_POS.z > Ware.BAR_Z, "handles are on the player side of the bar")
	check(Ware.DRAW_POS.distance_to(Ware.BRACE_POS) > 2.0, "handles are physically distinct")
	check(Ware.DRAW_POS.x != Ware.BRACE_POS.x, "handles differ in x")
	# Reachable without touching the bar's solid slab (z >= BAR_Z + clearance).
	check(Ware.DRAW_POS.z >= Ware.BAR_Z + 0.8 and Ware.BRACE_POS.z >= Ware.BAR_Z + 0.8, "handles clear the bar collision")
	# Inert before the fracture offers the choice.
	_stand(Ware.DRAW_POS)
	check(Ware.interact(game, false).is_empty(), "no hint before offer")
	check(Ware.interact(game, true).is_empty() and st.get("ware_outcome", "") == "unseen", "no action before offer")


func _fresh(st: Dictionary, ctx: Dictionary) -> void:
	st["ware_outcome"] = "unseen"
	Ware.build(game, game.level_root, st, ctx)


func _offer_and_outcomes(ctx: Dictionary) -> void:
	var st: Dictionary = game._state()
	_fresh(st, ctx)
	Ware.offer(game, st, ctx)
	check(bool(game.level_root.get_meta("court_ware").offered), "offer opens the choice")

	# Draw handle -> passed.
	_stand(Ware.DRAW_POS)
	check(Ware.interact(game, false).contains("PULL"), "draw hint is offered")
	Ware.interact(game, true)
	check(st.get("ware_outcome", "") == "passed", "draw resolves to passed")
	# After resolution the other handle goes inert.
	_stand(Ware.BRACE_POS)
	check(Ware.interact(game, false).is_empty(), "resolved choice closes both handles")

	# Step the slide to completion and confirm the cradle moved through.
	for i in 60:
		Ware.step(game, st, ctx, 1.0 / 60.0)
	var cradle: Node3D = game.level_root.get_meta("court_ware").cradle
	check(is_instance_valid(cradle) and cradle.position.z >= Ware.CRADLE_PASSED.z - 0.02, "cradle slides through on pass")

	# Brace handle -> braced (fresh build, idempotent + reload-safe).
	_fresh(st, ctx)
	Ware.offer(game, st, ctx)
	_stand(Ware.BRACE_POS)
	check(Ware.interact(game, false).contains("BRACE"), "brace hint is offered")
	Ware.interact(game, true)
	check(st.get("ware_outcome", "") == "braced", "brace resolves to braced")
	var arm: Node3D = game.level_root.get_meta("court_ware").arm
	for i in 60:
		Ware.step(game, st, ctx, 1.0 / 60.0)
	check(is_instance_valid(arm) and arm.rotation.z <= -0.85, "pawl clamps down on brace")


func _close_unseen(ctx: Dictionary) -> void:
	var st: Dictionary = game._state()
	_fresh(st, ctx)
	Ware.offer(game, st, ctx)
	Ware.close(game, st, ctx)
	check(st.get("ware_outcome", "") == "unseen", "no action resolves to unseen")
	check(not bool(game.level_root.get_meta("court_ware").offered), "close shuts the choice")
	_stand(Ware.DRAW_POS)
	check(Ware.interact(game, false).is_empty(), "no hint after close")


func _persistence() -> void:
	var st: Dictionary = game._state()
	for outcome: String in ["passed", "braced", "unseen"]:
		st["ware_outcome"] = outcome
		var data: Dictionary = Save.serialize_game(game)
		var states: Dictionary = data.get("level_states", {})
		check(states.get("ch1_court", {}).get("ware_outcome", "") == outcome, "serialize keeps '%s'" % outcome)
		var norm: Dictionary = Save.normalize_level_states(states, data.get("story_flags", []))
		check(norm.get("ch1_court", {}).get("ware_outcome", "") == outcome, "load keeps '%s'" % outcome)


func _bar_and_progress() -> void:
	var st: Dictionary = game._state()
	var bar: Node3D = game.level_root.get_node_or_null("gatehouse_bar")
	check(is_instance_valid(bar), "gatehouse bar still present")
	if is_instance_valid(bar):
		check(is_equal_approx(bar.position.y, 1.85), "bar height unchanged")
		check(bar.collision_layer != 0, "bar collision intact")
	check(not bool(st.get("gatehouse_open", false)), "no progress lock: gatehouse stays shut")
	# The mechanism is decorative only: nothing solid added to the scene tree.
	var holder: Node3D = game.level_root.get_meta("court_ware").root
	var solid := 0
	for child in holder.find_children("*", "StaticBody3D", true, false):
		solid += 1
	check(solid == 0, "machinery adds no collision")
