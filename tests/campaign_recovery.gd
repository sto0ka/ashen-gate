extends SceneTree

const Save = preload("res://scripts/save_system.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Nav = preload("res://scripts/navigation.gd")
const Combat = preload("res://scripts/combat_systems.gd")
var failures := 0
var g

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	if not ok:
		print("FAIL ", label)
		failures += 1

func run():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	await physics_frame
	for cid in Registry.get_chapter_ids():
		check(Save.chapter_id_for_stage(Registry.get_chapter_meta(cid).index) == cid, cid)
	g.hp = 0
	g.pause_menu.restart_chapter_requested.emit()
	check(g.hp > 0 and "arrival" in g.story_flags, "restart after death in the Court")
	g.story_flags.append("hesk_home")
	g.hp = 72
	g.flasks = 2
	g._load_chapter("ch3_kiln", true, false)
	g.has_ashen_key = true
	g._state().key_forged = true
	g.story_flags.append("late_choice")
	g.flasks = 0
	g._save_game()
	g._load_game(false)
	g.pause_menu.open_menu(g.settings)
	g.pause_menu._restart.pressed.emit()
	check(g.pause_menu._confirm_restart.visible and g.has_ashen_key, "first press only asks")
	g.pause_menu._cancel_restart.pressed.emit()
	check(g.has_ashen_key and not g.pause_menu._confirm_restart.visible, "cancel retains progress")
	for i in 2:
		g.hp = 0
		g.pause_menu.restart_chapter_requested.emit()
		check(g.hp == 72 and g.flasks == 2 and not g.has_ashen_key and not g._state().key_forged, "Kiln restart")
		check("hesk_home" in g.story_flags and "late_choice" not in g.story_flags, "flag rollback")
		var cp = Save.read_save(true)
		check(cp.hp == 72 and not cp.chapter_entry.has("chapter_entry"), "flat checkpoint")
		check(Save.read_save(false).has_ashen_key, "manual save preserved")
		g._load_game(true)
	var old = Save.serialize_game(g)
	Save._write_json(Save.QUICKSAVE_PATH, old)
	g._load_game(false)
	check(g.chapter_entry.is_empty(), "v2 without snapshot")
	g.pause_menu.open_menu(g.settings, not g.chapter_entry.is_empty())
	check(g.pause_menu._restart.disabled and not g.pause_menu._load_checkpoint.disabled, "legacy checkpoint fallback")
	g.pause_menu.close_menu()
	# A later visit starts from the unlocked world and preserves the earlier ending.
	g.level_states.ch4_hollow.lockyard_done = true
	g.story_flags.append("orchard_knock")
	g.level_states.ch5_orchard.heart_lead = true
	g.level_states.ch6_register.press_done = true
	g.story_flags.append("register_home")
	g.level_states.ch7_relay.relay_home = true
	for cid in ["ch4_hollow", "ch5_orchard", "ch6_register", "ch7_relay"]:
		g._load_chapter(cid, true, false)
		await physics_frame
		g.hp = 0
		g.pause_menu.restart_chapter_requested.emit()
		var guide = Nav.current(g)
		check(g.hp == 72 and guide.target is Vector3 and not guide.text.contains("RETURN"), cid + " forward after restart")
		check(g.level_states.ch4_hollow.lockyard_done and g.level_states.ch6_register.press_done, "completed routes")
	g._load_chapter("ch10_breach", true, false)
	await physics_frame
	check(not g._should_show_boss_hud(), "no distant boss bar")
	check(not Combat.damage_executioner_shield(g, g.boss, 999) and Combat.try_yank_shield(g, g.boss) == null, "immune shield")
	g.player.position = Vector3(0, .1, -26)
	check(g._should_show_boss_hud() and g._enemy_reticle_hint(g.boss).contains("CAPSTONE"), "boss hint")
	g.level_states.ch9_glass.crown_done = true
	g._state().rampart_done = true
	g._state().lord_dead = true
	check(Nav.current(g).target == Vector3(0,0,-50), "diving bell after the Breach")
	g.level_states.ch11_cathedral.cathedral_done = true
	check(Nav.current(g).target != null,"house still ahead")
	g.level_states.ch12_house.house_done = true
	check(Nav.current(g).target != null,"train still ahead")
	g.level_states.ch13_iron.engine_done = true
	check(Nav.current(g).target != null,"Fleshworks still ahead")
	g.level_states.ch14_flesh.core_done = true
	check(Nav.current(g).target != null,"City still ahead")
	g.level_states.ch15_watch.verdict_done = true
	check(Nav.current(g).target != null,"Expedition still ahead")
	g.level_states.ch16_expedition.expedition_done = true
	check(Nav.current(g).target != null,"Briars still ahead")
	g.level_states.ch17_briars.briars_done = true
	check(Nav.current(g).target != null,"Isle still ahead")
	g.level_states.ch18_isle.isle_done = true
	check(Nav.current(g).target == null, "exploration after completion")
	check(g.map_overlay._secret_count({"campfire":true}) == 1, "one discovery for the instrument")
	check(g.map_overlay._secret_count({"briar_message":true,"briar_ember":true,"keep_secret":true,"barrow_secret":true}) == 4, "briar discoveries")
	check(g.map_overlay._secret_count({"cache":true,"shift_paid":true,"clinic_secret":true,"rail_stash":true}) == 4, "optional discoveries")
	g.audio_3d.stop_all()
	g.free()
	await process_frame
	if not failures:
		print("CAMPAIGN RECOVERY PASS")
	quit(failures)
