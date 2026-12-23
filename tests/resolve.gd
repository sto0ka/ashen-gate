extends SceneTree

const Resolve = preload("res://scripts/depth/resolve.gd")
const Elemental = preload("res://scripts/elemental.gd")
const Combat = preload("res://scripts/combat_systems.gd")

var failures := 0
var _spawned: Array[CharacterBody3D] = []


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)


func approx(a: float, b: float) -> bool:
	return is_equal_approx(a, b)


## A bare enemy with the real ElementalComponent attached, mirroring main._enemy.
func make_enemy(boss: bool = false, env_only: bool = false) -> CharacterBody3D:
	var e := CharacterBody3D.new()
	e.set_meta("boss", boss)
	e.set_meta("env_only", env_only)
	e.set_meta("kind", "shrieker")
	e.set_meta("stagger", 0.0)
	e.set_meta("windup", 0.0)
	e.set_meta("pending", "")
	e.set_meta("rush_timer", 0.0)
	var elem := Elemental.new()
	e.add_child(elem)
	e.set_meta("elemental", elem)
	_spawned.append(e)
	return e


func run() -> void:
	_test_falloff()
	_test_reset()
	_test_independence()
	_test_eligibility()
	_test_real_elemental_and_stagger()
	for e in _spawned:
		if is_instance_valid(e):
			e.free()
	_spawned.clear()
	if failures == 0:
		print("RESOLVE PASS")
	quit(failures)


func _test_falloff() -> void:
	var e := make_enemy()
	check(approx(Resolve.duration(e, "frost", 5.0), 5.0), "first frost is full base")
	check(approx(Resolve.duration(e, "frost", 5.0), 2.5), "second frost halves")
	check(approx(Resolve.duration(e, "frost", 5.0), 1.25), "third frost quarters")
	check(approx(Resolve.duration(e, "frost", 5.0), 1.25), "floor holds at a quarter")
	check(Resolve.duration(e, "frost", 5.0) > 0.0, "frost never reaches zero (no immunity)")


func _test_reset() -> void:
	var e := make_enemy()
	Resolve.duration(e, "frost", 5.0)  # stacks = 1
	Resolve.duration(e, "frost", 5.0)  # stacks = 2
	Resolve.step(e, Resolve.RESET_AFTER + 0.01)
	check(approx(Resolve.duration(e, "frost", 5.0), 5.0), "reset after time restores first control")

	var partial := make_enemy()
	Resolve.duration(partial, "frost", 5.0)  # stacks = 1
	Resolve.step(partial, 3.0)
	check(approx(Resolve.duration(partial, "frost", 5.0), 2.5), "partial wait does not reset")


func _test_independence() -> void:
	var e := make_enemy()
	# Shock is its own channel: frost progress never feeds it.
	Resolve.duration(e, "frost", 5.0)
	Resolve.duration(e, "frost", 5.0)  # frost stacks = 2
	check(approx(Resolve.duration(e, "shock", 1.4), 1.4), "shock unaffected by frost stacks")
	check(approx(Resolve.duration(e, "shock", 1.4), 0.7), "second shock halves independently")
	check(approx(Resolve.duration(e, "shock", 1.4), 0.35), "third shock quarters")
	check(approx(Resolve.duration(e, "shock", 1.4), 0.35), "shock floor holds")

	# And shock progress never feeds frost's reset.
	var e2 := make_enemy()
	Resolve.duration(e2, "frost", 5.0)  # frost stacks = 1
	Resolve.duration(e2, "shock", 1.4)  # a shock application
	check(approx(Resolve.duration(e2, "frost", 5.0), 2.5), "shock application does not reset frost")


func _test_eligibility() -> void:
	var boss := make_enemy(true)
	check(approx(Resolve.duration(boss, "frost", 5.0), 5.0), "boss frost is unmodified")
	check(approx(Resolve.duration(boss, "shock", 1.4), 1.4), "boss shock is unmodified")
	Resolve.step(boss, 1.0)
	check(not boss.has_meta(Resolve.META_KEY), "boss leaves no resolve state behind")

	var env := make_enemy(false, true)
	check(approx(Resolve.duration(env, "frost", 5.0), 5.0), "env_only enemy frost is unmodified")
	check(not env.has_meta(Resolve.META_KEY), "env_only enemy leaves no resolve state behind")

	var e := make_enemy()
	check(approx(Resolve.duration(e, "burn", 5.0), 5.0), "unknown kind returns base")
	check(approx(Resolve.duration(e, "frost", 0.0), 0.0), "non-positive base returns unchanged")
	check(approx(Resolve.duration(null, "frost", 5.0), 5.0), "invalid enemy returns base")


func _test_real_elemental_and_stagger() -> void:
	# Real ElementalComponent: falloff actually shortens the freeze.
	var e := make_enemy()
	var elem: Elemental = e.get_meta("elemental")
	var d1 := Resolve.duration(e, "frost", 5.0)
	check(approx(d1, 5.0), "real elemental: first frost duration full")
	elem.apply_frost(d1)
	check(approx(elem.frozen_time, 5.0), "real elemental freezes for the full base")
	check(elem.is_frozen(), "real elemental reports frozen")
	elem.clear_all()

	var d2 := Resolve.duration(e, "frost", 5.0)
	check(approx(d2, 2.5), "real elemental: second frost duration halved")
	elem.apply_frost(d2)
	check(approx(elem.frozen_time, 2.5), "real elemental freeze shortened by falloff")
	elem.clear_all()

	var d3 := Resolve.duration(e, "frost", 5.0)
	elem.apply_frost(d3)
	check(approx(elem.frozen_time, 1.25), "real elemental freeze quartered")

	# Real CombatSystems._stagger: falloff shortens the shock stagger.
	var s := make_enemy()
	var sd1 := Resolve.duration(s, "shock", 1.4)
	check(approx(sd1, 1.4), "real stagger: first shock full")
	Combat._stagger(s, sd1)
	check(approx(float(s.get_meta("stagger")), 1.4), "real stagger applies full shock")
	s.set_meta("stagger", 0.0)
	var sd2 := Resolve.duration(s, "shock", 1.4)
	Combat._stagger(s, sd2)
	check(approx(float(s.get_meta("stagger")), 0.7), "real stagger applies halved shock")
