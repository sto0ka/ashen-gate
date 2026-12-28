extends RefCounted

## What the people of a room are busy with until they notice Caelen: a sound of
## their work, and now and then a word about it. It never helps or hurts anyone.
## Nobody says who they are. They go on with what their hands remember.
const HEARD := 24.0
const WORDS := 2          # how often one of them speaks before only the work is heard
const HUSH := 7.0         # seconds between two voices, whoever they belong to
const TASKS := {
	"tower_west_exec": ["A VOICE BY THE CLOCK", ["Wind it. It has to strike.", "It was late yesterday too."], "gear_grind", 6.0],
	"tower_east_exec": ["A VOICE IN THE FOUNDRY", ["Hit it again. It still rings false.", "Who poured this one?"], "knock_metal", 3.4],
	"kiln_crucible_exec": ["A VOICE AT THE CRUCIBLE", ["Don't look in. Just pour.", "One more, then bread."], "quench_hiss", 7.0],
	"kiln_bridge_aco": ["A VOICE ON THE BRIDGE", ["Pour it slow. Slow.", "Mind the lip."], "quench_hiss", 8.0],
	"hollow_shipyard_exec_1": ["A VOICE ON THE SLIP", ["This one goes down tonight.", "Knock the wedge out when I say."], "knock_wood", 3.0],
	"orchard_mill_exec_1": ["A VOICE IN THE MILL", ["It's still singing. Press harder.", "Mind your sleeve."], "timber_groan", 6.5],
	"index_balcony_ranged_1": ["A VOICE ON THE BALCONY", ["Column four. One short.", "Count them again."], "page", 4.0],
	"relay_hollow_1": ["A VOICE AT THE TUBES", ["Line's dead. Try the other.", "Hello? ...No. Try the other."], "knock_metal", 5.0],
	"reach_pump_exe_0": ["A VOICE AT THE PUMP", ["Sand in the valve. It's always sand.", "Give it a kick."], "valve_breath", 6.0],
	"parish_guard_1": ["A VOICE AT THE BARRIER", ["Look at the face. Then look at the fare.", "He's been through twice already."], "", 9.0],
	"glass_rail_exe_0": ["A VOICE ON THE PLATFORM", ["Nobody rides for nothing.", "Stand back from the edge."], "knock_metal", 6.0],
	"breach_breaker_3": ["A VOICE AT THE WALL", ["Put your back in it.", "It gave a little. Again."], "knock_stone", 2.6],
	"cathedral_aco_0": ["A VOICE ON THE RAFT", ["Hold the brine. Hold it.", "Water's a hand higher than this morning."], "valve_breath", 6.0],
	"house_aco_0": ["A VOICE IN THE WORKSHOP", ["Wind it back. Slow now.", "You've lost a tooth. Look under the bench."], "gear_grind", 6.0],
	"iron_freight_aco_0": ["A VOICE BY THE BOILER", ["Keep her hot. She'll hold.", "Who had the good shovel?"], "valve_breath", 6.0],
	"flesh_lung_aco_0": ["A VOICE IN THE LUNGS", ["Breathe in. And hold.", "And out. That's it."], "valve_breath", 5.0],
	"arsenal_enforcer": ["A VOICE IN THE ARSENAL", ["Forty on the rack. Thirty-nine in the book.", "Then the book's wrong."], "page", 5.0],
	"keep_rampart_acolyte_0": ["A VOICE ON THE RAMPART", ["Nothing on the road.", "Nothing since the snow."], "", 12.0],
	"barrow_cantor_0": ["A VOICE AMONG THE STONES", ["Third stone. Then the wind.", "Did you hear that one answer?"], "knock_stone", 4.0],
	"village_guard_d": ["A VOICE BY THE BELL", ["Rope's sound. Bell's sound.", "Wind's getting up. Watch the reeds."], "knock_wood", 5.0],
	"forge_acolyte_0": ["A VOICE AT THE FORGE", ["Too cold. Back in with it.", "She used to do this in three blows."], "quench_hiss", 7.0],
}


static func step(game, enemy: CharacterBody3D, delta: float) -> void:
	var task: Array = TASKS.get(str(enemy.get_meta("id", "")), [])
	if task.is_empty():
		return
	var gap: Vector3 = enemy.global_position - game.player.global_position
	if Vector2(gap.x, gap.z).length() > HEARD or absf(gap.y) > 9.0:
		return
	var wait := float(enemy.get_meta("work_in", 1.0)) - delta
	if wait > 0.0:
		enemy.set_meta("work_in", wait)
		return
	enemy.set_meta("work_in", float(task[3]))
	if task[2] != "":
		game._sound_at(task[2], enemy.global_position + Vector3.UP, .94, -11.0)
	var said := int(enemy.get_meta("work_said", 0))
	if said >= WORDS or game.narrative.is_speaking() or game.narrative.chapter_timer > 0.0:
		return
	if game.elapsed - float(game.level_root.get_meta("work_voice", -HUSH)) < HUSH:
		return
	if game.narrative.submit_bark("", task[0], task[1][said], enemy.global_position + Vector3.UP * 1.8, 2.2, 0.0):
		enemy.set_meta("work_said", said + 1)
		game.level_root.set_meta("work_voice", game.elapsed)
