extends SceneTree

## Bosses last long enough to show what they do: plain blows count for less, the answers
## to their moves keep their weight, and one shatter can't be followed by the next.
const Combat = preload("res://scripts/combat_systems.gd")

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


func _foe(kind: String, boss := true) -> CharacterBody3D:
	for e in g.enemies.duplicate():
		g.enemies.erase(e)
		e.queue_free()
	g.bosses.clear()
	g.wards.clear()
	g.boss_phase = 0
	g._enemy(g.player.position + Vector3(0, 0, -2.2), false, "qa_%s_%d" % [kind, checks], boss, kind)
	var foe: CharacterBody3D = g.enemies.back()
	foe.set_meta("hp", foe.get_meta("max_hp"))
	return foe


## One cleave from the front; returns what it took.
func _cleave(foe: CharacterBody3D, counter := false) -> int:
	foe.position = g.player.position + Vector3(0, 0, -2.2)
	foe.velocity = Vector3.ZERO
	await physics_frame
	await physics_frame
	var before: int = foe.get_meta("hp")
	g.axe_combo_step = 0
	g.parry_window = 1.0 if counter else 0.0
	g._axe_contact()
	return before - int(foe.get_meta("hp"))


func _freeze(foe: CharacterBody3D) -> bool:
	g._apply_frost_to_enemy(foe)
	g._apply_frost_to_enemy(foe)
	return foe.get_meta("elemental").is_solid_frozen()


func _run() -> void:
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	g._load_chapter("ch3_kiln", true, false)
	g.pause_menu.hide()
	paused = false
	g.player.rotation.y = 0.0
	g.camera.rotation.x = 0.0

	var foe := _foe("shrieker", false)
	check(Combat.blunted(foe, 46.0) == 46, "an ordinary enemy takes the whole blow")
	foe = _foe("colossus")
	var plain := await _cleave(foe)
	check(plain > 0 and plain < 46, "a plain cleave counts for less against the Ladle (%d)" % plain)
	check(await _cleave(foe, true) == 78, "a counter keeps its weight")
	check(not _freeze(foe), "the Ladle still can't be frozen")

	foe = _foe("warden")
	await _cleave(foe)
	var chipped: float = Combat.AEGIS_HP - float(foe.get_meta("aegis_hp"))
	check(chipped > 0.0 and chipped <= 12.0, "plain cleaves only scratch the bell-shield (%.1f)" % chipped)
	await _cleave(foe, true)
	check(Combat.AEGIS_HP - chipped - float(foe.get_meta("aegis_hp")) >= 100.0, "a counter breaks into it")

	# The old end of chapter II: frost, frost, axe, and the same again.
	foe = _foe("warden")
	foe.set_meta("aegis_hp", 0.0)
	foe.set_meta("aegis_exposed_timer", 6.5)
	check(_freeze(foe), "a boss can be frozen once")
	var shatter := await _cleave(foe)
	check(shatter > 0 and shatter < 100, "a shatter doesn't take half of him (%d)" % shatter)
	check(not _freeze(foe), "he won't freeze again straight after")
	g.elapsed += Combat.BOSS_THAW_GUARD + .1
	foe.get_meta("elemental").clear_all()
	check(_freeze(foe), "later he will")
	foe = _foe("shrieker", false)
	foe.set_meta("hp", 1000)
	_freeze(foe)
	await _cleave(foe)
	check(_freeze(foe) or foe.get_meta("elemental").is_frozen(), "the guard is for bosses only")

	# The Gate-Lord is held by frost and hurt by nothing: an axe must not free him.
	foe = _foe("executioner")
	foe.set_meta("env_only", true)
	_freeze(foe)
	await _cleave(foe)
	check(foe.get_meta("elemental").is_solid_frozen(), "an axe that can't hurt him leaves the ice alone")

	# A shield half broken is still half broken after a save.
	g._state()["boss_aegis"] = Combat.AEGIS_HP
	foe = _foe("warden")
	await _cleave(foe, true)
	var left := float(foe.get_meta("aegis_hp"))
	check(left < Combat.AEGIS_HP and is_equal_approx(float(g._state().boss_aegis), left), "the save knows what is left of the bell-shield")
	check(is_equal_approx(float(_foe("warden").get_meta("aegis_hp")), left), "and he comes back with that")

	# What the room does isn't blunted.
	foe = _foe("colossus")
	g._damage_enemy(foe, 160)
	check(int(foe.get_meta("hp")) == 480, "the room hits in full")

	g.audio_3d.stop_all()
	g.free()
	await process_frame
	print("%s boss_weight: %d checks, %d failures" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures else 0)
