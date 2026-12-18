extends SceneTree

## Regression for the optional Torin rhyme choice (Chapter I) and its echoes in the
## siege and at Torin's name-vessel in the Kiln (Chapter III).
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Court = preload("res://scripts/chapters/chapter_1_court.gd")
const SaveSystem = preload("res://scripts/save_system.gd")
const Rhyme = preload("res://scripts/torin_rhyme.gd")

var game
var lines: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	create_timer(40.0).timeout.connect(func() -> void: quit(1))
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	game.narrative.line_started.connect(func(id: String) -> void: lines.append(id))
	await _frames(3)
	TestAudio.install(game)

	assert(_offer_waits_for_torin())
	assert(await _chalk_the_words())
	assert(await _choice_survives_save())
	assert(_kiln_answers(Rhyme.CHALKED))
	assert(_hum_the_tune())
	assert(_kiln_answers(Rhyme.HUMMED))
	assert(_offer_expires_when_torin_leaves())
	assert(_silence_is_a_choice_too())
	assert(game.story_director.get_diagnostics().is_empty(), str(game.story_director.get_diagnostics()))

	game.audio_3d.stop_all()
	await _frames(6)
	game.free()
	game = null
	await _frames(3)
	print("TORIN RHYME PASS: 8/8 choice and consequence checks")
	quit()

func _offer_waits_for_torin() -> bool:
	_reset_flags()
	_mount_court(false)
	var beat: Node = _beat()
	assert(beat != null and not beat.is_offered(), "No choice before Torin asks")
	_at(Rhyme.SLATE + Vector3(0, 0.1, -1.0))
	game._update_prompt()
	assert(not game.labels.prompt.text.contains("RHYME"))
	assert(game.story_director.start_sequence(Court.SEQ + "torin_rhyme"))
	_advance(6.0)
	assert(lines.has("c1.tor.15"))
	beat.refresh()
	assert(beat.is_offered(), "Torin asked; both answers are offered")
	# The two answers sit at different places, so each prompt is unambiguous.
	_at(Rhyme.SLATE + Vector3(0, 0.1, -1.0))
	game._update_prompt()
	assert(game.labels.prompt.text.contains("CHALK THE REST"), game.labels.prompt.text)
	_at(Rhyme.CAMP + Vector3(-1.2, 0.1, 0))
	game._update_prompt()
	assert(game.labels.prompt.text.contains("HUM THE TUNE"), game.labels.prompt.text)
	return true

func _chalk_the_words() -> bool:
	lines.clear()
	var beat: Node = _beat()
	var slate: Node3D = game.level_root.get_node("torin_rhyme_slate")
	var ray := PhysicsRayQueryParameters3D.create(slate.global_position + Vector3.UP * 0.4, slate.global_position + Vector3.DOWN * 0.4, game.LAYER_WORLD)
	await _frames(2)
	assert(not game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "Slate stands on the cloister floor")
	_at(Rhyme.SLATE + Vector3(0, 0.1, -1.0))
	game._use()
	assert(Rhyme.choice(game) == Rhyme.CHALKED)
	assert(game.story_flags.has("inscription_" + Rhyme.CHALK_TITLE.to_lower().replace(" ", "_")))
	assert(_journal_has(Rhyme.CHALK_TITLE) and not _journal_has(Rhyme.HUM_TITLE))
	assert(not beat.is_offered(), "One answer closes the other")
	assert(slate.get_node("slate_chalk").text.contains("skull that paid it"))
	_advance(13.0)
	assert(lines.has("c1.tor.rhyme_a1") and lines.has("c1.tor.rhyme_a3") and not lines.has("c1.tor.rhyme_b1"), str(lines))
	# The answer returns during the siege, when Torin can no longer finish the rhyme.
	game.story_director.sequence_finished.emit(Court.SEQ + "siege_skull")
	game.story_director.sequence_finished.emit(Court.SEQ + "siege_skull")
	_advance(4.0)
	assert(lines.count("c1.tor.rhyme_a4") == 1 and game.story_flags.has(Rhyme.SIEGE_ECHO))
	# Interacting at camp afterwards still reaches Torin's ordinary dialogue path.
	_at(Rhyme.CAMP + Vector3(-1.2, 0.1, 0))
	game._update_prompt()
	assert(not game.labels.prompt.text.contains("HUM THE TUNE"))
	return true

func _choice_survives_save() -> bool:
	assert(SaveSystem.write_save(game, false))
	game.story_flags.clear()
	game._load_game(false)
	await _frames(2)
	assert(Rhyme.choice(game) == Rhyme.CHALKED and _journal_has(Rhyme.CHALK_TITLE))
	var slate: Node3D = game.level_root.get_node("torin_rhyme_slate")
	assert(slate.get_node("slate_chalk").text.contains("moon that saw it"))
	assert(not _beat().is_offered())
	return true

func _kiln_answers(picked: String) -> bool:
	lines.clear()
	_mount_kiln()
	var beat: Node = _beat()
	assert(beat != null and beat.is_offered())
	var listen: Node3D = game.level_root.get_node("torin_rhyme_vessel")
	var vessel: Node3D = game.story_director._resolve_node("torin_vessel")
	assert(listen.global_position.distance_to(vessel.global_position - Vector3.UP) < 0.01)
	_at(listen.global_position + Vector3(1.0, 0, 0))
	game._update_prompt()
	assert(game.labels.prompt.text.contains("LISTEN AT TORIN"), game.labels.prompt.text)
	game._use()
	assert(game.story_flags.has(Rhyme.KILN_HEARD) and not beat.is_offered())
	var chalked := picked == Rhyme.CHALKED
	assert(_journal_has(Rhyme.KILN_CHALK_TITLE) == chalked and _journal_has(Rhyme.KILN_HUM_TITLE) != chalked)
	_advance(12.0)
	assert(lines.has("c3.tor.rhyme_a1") == chalked and lines.has("c3.tor.rhyme_b1") != chalked, str(lines))
	# Heard once; the prompt does not return on a later visit.
	_mount_kiln()
	assert(not _beat().is_offered())
	return true

func _hum_the_tune() -> bool:
	lines.clear()
	_reset_flags()
	_mount_court(true)
	var beat: Node = _beat()
	beat.refresh()
	assert(beat.is_offered())
	_at(Rhyme.CAMP + Vector3(-1.2, 0.1, 0))
	game._use()
	assert(Rhyme.choice(game) == Rhyme.HUMMED and _journal_has(Rhyme.HUM_TITLE) and not _journal_has(Rhyme.CHALK_TITLE))
	assert(game.level_root.get_node("torin_rhyme_slate/slate_chalk").text.is_empty())
	_advance(9.0)
	assert(lines.has("c1.tor.rhyme_b1") and lines.has("c1.tor.rhyme_b2") and not lines.has("c1.tor.rhyme_a3"), str(lines))
	game.story_director.sequence_finished.emit(Court.SEQ + "siege_skull")
	_advance(4.0)
	assert(lines.has("c1.tor.rhyme_b3"))
	return true

func _offer_expires_when_torin_leaves() -> bool:
	_reset_flags()
	_mount_court(true)
	var beat: Node = _beat()
	beat.refresh()
	assert(beat.is_offered())
	game._state().has_lever = true
	Court.step(game, 0.05)
	assert(game.story_director.is_sequence_running(Court.SEQ + "torin_relocates"))
	beat.refresh()
	assert(not beat.is_offered(), "Torin walking to the gearbox withdraws the offer")
	assert(Rhyme.choice(game).is_empty())
	return true

func _silence_is_a_choice_too() -> bool:
	_mount_kiln()
	assert(not _beat().is_offered() and not game.level_root.has_node("torin_rhyme_slate"))
	return true

func _beat() -> Node:
	return game.level_root.get_node_or_null("torin_rhyme")

func _reset_flags() -> void:
	for flag: String in [Rhyme.CHALKED, Rhyme.HUMMED, Rhyme.SIEGE_ECHO, Rhyme.KILN_HEARD]:
		game.story_flags.erase(flag)
	var kept: Array[Dictionary] = []
	for entry: Dictionary in game.journal_entries:
		if not str(entry.get("title", "")) in [Rhyme.CHALK_TITLE, Rhyme.HUM_TITLE, Rhyme.KILN_CHALK_TITLE, Rhyme.KILN_HUM_TITLE]:
			kept.append(entry)
	game.journal_entries.assign(kept)
	for flag: String in game.story_flags.duplicate():
		if flag.begins_with("inscription_") and (flag.contains("rhyme") or flag.contains("tune") or flag.contains("filed") or flag.contains("two_notes")):
			game.story_flags.erase(flag)

func _mount_court(rhyme_asked: bool) -> void:
	var st := Registry.default_state("ch1_court")
	st.coldopen_done = true
	var done: Dictionary = st.story_world.completed_sequences
	for seq: String in ["torin_camp", "cloister_breach"] + (["torin_rhyme"] as Array[String] if rhyme_asked else [] as Array[String]):
		done[Court.SEQ + seq] = true
	game.level_states["ch1_court"] = st
	game._load_chapter("ch1_court", true, false)
	for enemy: CharacterBody3D in game.enemies.duplicate():
		game._damage_enemy(enemy, 999)

func _mount_kiln() -> void:
	var st := Registry.default_state("ch3_kiln")
	st.trough_flooded = true
	st.dam_broken = true
	game.level_states["ch3_kiln"] = st
	game._load_chapter("ch3_kiln", true, false)
	for enemy: CharacterBody3D in game.enemies.duplicate():
		game._damage_enemy(enemy, 999)

func _journal_has(title: String) -> bool:
	for entry: Dictionary in game.journal_entries:
		if str(entry.get("title", "")) == title:
			return true
	return false

func _at(p: Vector3) -> void:
	game.player.global_position = p
	game.player.velocity = Vector3.ZERO

func _advance(seconds: float) -> void:
	var remaining := seconds
	while remaining > 0.000001:
		var delta := minf(0.05, remaining)
		remaining -= delta
		game.elapsed += delta
		game.story_director.step_physics(delta)
		game.narrative.tick(delta)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
