extends SceneTree
## Headless, --fixed-fps 10 (six real physics ticks per render). Pass room names
## after -- to split a run. The driver never sees a roster or a victory flag.
const Driver = preload("driver.gd")
const Court = preload("res://scripts/chapters/chapter_1_court.gd")
const Tower = preload("res://scripts/chapters/chapter_2_tower.gd")
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
const Lock = preload("res://scripts/chapters/hollow_lockyard.gd")
const FloorRoom = preload("res://scripts/chapters/register_floor.gd")
const Pad = preload("res://scripts/controls.gd")
const SEEDS := [17, 43, 91]
# Chapter, start, facing in degrees, required dead IDs or a chapter flag.
const ROOMS := {
	"ossuary": ["ch1_court", Vector3(23, -.6, -8), 0, ["court_stalker"] + Court.AMBUSH_IDS],
	"siege": ["ch1_court", Vector3(0, .1, -4), 180, Court.WAVE_IDS[1] + Court.WAVE_IDS[2] + Court.WAVE_IDS[3]],
	"ladle": ["ch3_kiln", Vector3(0, .1, -22.5), 0, "colossus_dead"],
	"root1": ["ch5_orchard", Vector3(-3, .1, -54), 145, ["heart_w0_0", "heart_w0_1"]],
	"root2": ["ch5_orchard", Vector3(5, .1, -51), -55, ["heart_w1_0", "heart_w1_1", "heart_w1_2"]],
	"echo": ["ch5_orchard", Vector3(0, .1, -39), 0, ["heart_echo"]],
	"hand": ["ch10_breach", Vector3(0, .1, 30), 0, ["breach_crowd_1", "breach_crowd_2", "breach_crowd_3", "breach_crowd_4"]],
	"lord": ["ch10_breach", Vector3(0, .05, -30.9), 0, "lord_dead"],
	"works": ["ch11_cathedral", Vector3(-28.8, .1, 0), 90, ["cathedral_shr_0", "cathedral_shr_1", "cathedral_exe_0", "cathedral_aco_0"]],
	"knight": ["ch17_briars", Vector3(0, .05, -30), 0, "duel_done"],
	"witness": ["ch18_isle", Vector3(0, .05, -40), 0, "witness_done"],
	"warden": ["ch2_tower", Vector3(0, 9.6, -33), 0, "boss_dead"],
	"gallery": ["ch2_tower", Vector3(-16, .1, 2.4), 90, ["tower_west_exec", "tower_west_aco", "tower_west_shr_a", "tower_west_shr_b"]],
	"lift": ["ch2_tower", Vector3(0, 3.24, -6.57), 0, ["tower_liftamb_aco_a", "tower_liftamb_aco_b", "tower_liftamb_aco_c", "tower_liftamb_aco_d", "tower_liftamb_shr_a", "tower_liftamb_shr_b"]],
	"aqueduct": ["ch3_kiln", Vector3(-15, .1, 10.2), 0, ["kiln_aq_shr", "kiln_aq_walkway_shr_n", "kiln_aq_walkway_shr_s", "kiln_aq_aco_1"]],
	"lockyard": ["ch4_hollow", Vector3(10, .1, -44), 0, ["lk_hollow_2_0", "lk_hollow_2_1", "lk_hollow_2_2", "lk_keeper"]],
	"rush": ["ch6_register", Vector3(0, .1, 10), 0, "floor_rush_cleared"],
	"return": ["ch6_register", Vector3(15, .1, 0), 90, "floor_ambush_cleared"],
	"press": ["ch6_register", Vector3(0, .1, -36), 0, "press_w0_"],
	"foundry": ["ch10_breach", Vector3(0, .1, -2), 0, ["breach_crowd_5", "breach_crowd_6", "breach_breaker_3"]],
	"village": ["ch18_isle", Vector3(-33, .1, 31), 90, "village_guard_"],
	"forge": ["ch18_isle", Vector3(32, 2.5, 4), -90, "forge_"],
}

var g
var st: Dictionary
var goals: Array
var flag: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	var rooms := OS.get_cmdline_user_args()
	for room: String in ROOMS:
		if not rooms.is_empty() and room not in rooms:
			continue
		for trial: int in SEEDS:
			for fast: bool in ([false] if OS.get_environment("SOLO") else [false, true]):
				await _fight(room, trial, fast)
	g.free()
	quit()


func _prepare(room: String, trial: int) -> void:
	var spec: Array = ROOMS[room]
	Pad.forget_input()
	seed(trial)
	g.rng.seed = trial
	g._init_level_states()
	g.story_flags.clear()
	g.triggered_volumes.clear()
	g.journal_entries.clear()
	g.hp = 100
	g.mana = 75
	g.green_mana = 45
	g.flasks = 2
	g.has_arbalest = true
	g.has_voltaic = spec[0] != "ch1_court" and room != "gallery"
	g.has_voltaic = g.has_voltaic and room not in ["ladle", "warden", "lift", "aqueduct", "lockyard"]
	g.has_thurible = spec[0] != "ch1_court" and room != "gallery"
	g.mode = 0
	g.elapsed = 0
	g.cooldown = 0
	g.parry_cooldown = 0
	g.parry_window = 0
	g.parry_active_timer = 0
	g.hitstop_time = 0
	g.heal_anim_time = 0
	g.hurt_cooldown = 0
	g.camera_shake = 0
	g.camera.rotation.x = 0
	g.player.position = spec[1]
	st = g.level_states[spec[0]]
	match room:
		"ossuary", "siege":
			st.has_lever = true
			st.dead.append_array(Court.COLDOPEN_IDS + Court.CLOISTER_IDS + ["court_east_1", "court_east_aco"])
			if room == "siege":
				st.lever_inserted = true
				st.cistern_raised = true
				st.siege_stage = 1
				st.dead.append_array(Court.AMBUSH_IDS + ["court_west_1", "court_west_2", "court_cistern_exec", "court_cistern_risen_1", "court_cistern_risen_2", "court_stalker", "court_entry_shr", "court_shrieker_1", "court_north_exec", "court_basin_aco", "court_watchwalk_aco"])
		"ladle":
			st.gauntlet_triggered = true
			st.dead.append_array(["kiln_ash_1", "kiln_crucible_exec"])
		"root1", "root2", "echo":
			st.hospital_done = true
			st.mill_done = true
			st.heart_knots = ["root1", "root2", "echo"].find(room) + 1
			for i in st.heart_knots - 1:
				st.dead.append_array(Heart._wave_ids(i))
		"lord", "foundry":
			st.gate_flooded = true
			st.dead.append_array(ROOMS.hand[3] + ["breach_breaker_1", "breach_breaker_2"])
			if room == "lord":
				st.foundry_done = true
				st.dead.append_array(ROOMS.foundry[3])
		"knight":
			st.keep_done = true
			st.barrow_done = true
		"witness":
			st.village_done = true
			st.forge_done = true
		"warden":
			st.wards = ["ward_1", "ward_2", "ward_3"]
			st.lift_completed = true
			st.dead.append_array(["tower_choir_stalker", "tower_choir_exec"])
		"lift":
			st.lift_powered = true
			st.lift_height = .52
			st.lift_ambush_done = true
			st.dead.append("tower_lift_aco")
		"lockyard":
			st.lk_tumblers = 3
			st.dead.append_array(Lock._wave_ids(0) + Lock._wave_ids(1))
		"rush", "return", "press":
			st.word_taken = true
			st.floor_rush_started = true
			if room != "rush":
				st.index_done = true
				st.floor_rush_reinforce = true
				st.floor_ambush_started = true
				for enemy in FloorRoom.RUSH_INITIAL + FloorRoom.RUSH_REINFORCE:
					st.dead.append(enemy.id)
			if room == "press":
				st.press_awake = true
				st.floor_ambush_reinforce = true
				for enemy in FloorRoom.AMBUSH_INITIAL + FloorRoom.AMBUSH_REINFORCE:
					st.dead.append(enemy.id)
		"village":
			st.village_alarm = true
			st.village_reinforced = true
	g._load_chapter(spec[0], true, false)
	g.player.position = spec[1]
	g.player.rotation.y = deg_to_rad(spec[2])
	if room == "warden":
		Tower._spawn_warden(g)
		g.triggered_volumes["belfry_sanctum"] = true
	goals = []
	flag = ""
	if spec[3] is Array:
		goals = spec[3]
	elif spec[3].ends_with("_"):
		for enemy in g.enemies:
			if str(enemy.get_meta("id")).begins_with(spec[3]):
				goals.append(enemy.get_meta("id"))
		assert(goals.size() == (9 if room == "press" else 6))
	else:
		flag = spec[3]


func _won() -> bool:
	if flag != "":
		return st.get(flag, false)
	for id in goals:
		if id not in st.dead:
			return false
	return true


func _fight(room: String, trial: int, fast: bool) -> void:
	_prepare(room, trial)
	await physics_frame
	await physics_frame
	var driver := Driver.new(g, trial, fast)
	driver.clumsy = OS.get_environment("CLUMSY") != ""
	var damage := 0
	var limit := 90 if room in ["siege", "ladle", "warden", "knight"] else 35
	for tick in limit * Driver.HZ:
		driver.step()
		var hp: int = g.hp
		g._physics_process(1.0 / Driver.HZ)
		damage += maxi(0, hp - g.hp)
		if g.hp <= 0 or _won():
			break
		await physics_frame
	driver.release()
	var result := "dead" if g.hp <= 0 else "win" if _won() else "timeout"
	print("RUN %s %d %s %s %.2f %d %.2f %.2f" % [room, trial, "fast" if fast else "pad",
		result, driver.frames / 60.0, damage, driver.searching / 60.0, driver.turning / 60.0])
	if result != "win":
		print("  End ", g.player.position, " presses ", driver.presses)
		for e in g.enemies:
			if e.get_meta("id") in goals or (flag != "" and e.position.distance_to(g.player.position) < 28):
				print("  ", e.get_meta("id"), " ", e.position, " hp ", e.get_meta("hp"))
