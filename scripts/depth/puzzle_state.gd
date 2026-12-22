class_name PuzzleState
extends RefCounted

## The two bridge alarms share a single player action. Only the winch
## checkpoints the shortcut, after the journal and before notifying listeners.

const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")
const WorldState = preload("res://scripts/depth/world_state.gd")

const CHAPTER := "ch4_hollow"
const PUZZLE_ID := "bonded"
const SOLVE_ACTION := "winch"
const RULES_PATH := "res://data/depth/bonded.json"

const DEFAULT_RULES := {
	"weight": [0, 1],
	"frost": [0, 1],
	"force": [0, 1],
	"winch": [1],
}

## Force rattles both gangplanks; a single noise event is announced on the bus.
const FORCE_NOISE := [Vector3(-15, 0, 0), Vector3(15, 0, 0)]
const FORCE_RADIUS := 24.0
const FORCE_STRENGTH := 3.0


static func apply(game, action: String) -> bool:
	if not game is Object or game.get("chapter_id") != CHAPTER:
		return false
	var rules := _rules()
	if not DEFAULT_RULES.has(action) or not rules.get(action) is Array:
		return false
	var st: Dictionary = game._state()
	var world := WorldState.ensure(st)
	var stage := int(world.get("bonded_stage", 0))
	var method := str(world.get("bonded_method", ""))
	var solved := bool(world.get("bonded_solved", false))

	# Solved is immutable.
	if solved or stage >= 2:
		return false
	# The action must be legal from the current stage.
	if not _allows(rules[action], stage) or (action == SOLVE_ACTION and stage != 1):
		return false

	var next_stage := stage
	var next_method := method
	var next_solved := solved
	if action == SOLVE_ACTION:
		next_stage = 2
		next_solved = true
	else:
		# Duplicate: already engaged in this exact method.
		if stage == 1 and method == action:
			return false
		next_stage = 1
		next_method = action

	# Commit once: all three bonded keys, atomically.
	var patch := {
		"bonded_stage": next_stage,
		"bonded_method": next_method,
		"bonded_solved": next_solved,
	}
	if not WorldState.commit(st, patch):
		return false

	if next_solved:
		game._story_event(
			"bonded_shortcut",
			"BONDED STORES OPENED",
			"I turned Brand’s winch. Beneath the soldiers’ boots a dry road runs from Customs to Bell-Slip. The locks above still want their seals.",
			"BONDED STORES OPEN — CUSTOMS ⇄ BELL-SLIP"
		)
		game._on_checkpoint_reached("bonded_solved", "Bonded Stores")

	if next_stage != stage:
		game.depth_bus.world_changed.emit("bonded_stage", next_stage)
	if next_method != method:
		game.depth_bus.world_changed.emit("bonded_method", next_method)
	if next_solved:
		game.depth_bus.world_changed.emit("bonded_solved", true)
		game.depth_bus.puzzle_solved.emit(PUZZLE_ID)
	elif action == "force":
		for pos: Vector3 in FORCE_NOISE:
			PhysicsSandbox.emit_noise(game.noise_events, pos, FORCE_RADIUS, FORCE_STRENGTH)
			game.noise_events.back()["bonded_alarm"] = true
		game.depth_bus.noise_emitted.emit(FORCE_NOISE[0], FORCE_RADIUS, FORCE_STRENGTH)
	return true


static func _rules() -> Dictionary:
	var text := FileAccess.get_file_as_string(RULES_PATH)
	if not text.is_empty():
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary:
			return parsed
	return DEFAULT_RULES.duplicate(true)


static func _allows(allowed: Array, stage: int) -> bool:
	for s: Variant in allowed:
		if int(s) == stage:
			return true
	return false
