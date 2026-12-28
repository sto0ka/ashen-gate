extends RefCounted

## What the people of a room are busy with until they notice Caelen: a sound of
## their work, and now and then a word about it. It never helps or hurts anyone.
## Nobody says who they are. They go on with what their hands remember.
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const HEARD := 30.0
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
	"keep_rampart_acolyte_0": ["A VOICE ON THE RAMPART", ["Nothing on the road.", "Nothing since dusk."], "", 12.0],
	"barrow_cantor_0": ["A VOICE AMONG THE STONES", ["Third stone. Then the wind.", "Did you hear that one answer?"], "knock_stone", 4.0],
	"village_guard_d": ["A VOICE BY THE BELL", ["Rope's sound. Bell's sound.", "Wind's getting up. Watch the reeds."], "knock_wood", 5.0],
	"forge_acolyte_0": ["A VOICE AT THE FORGE", ["Too cold. Back in with it.", "She used to do this in three blows."], "quench_hiss", 7.0],
}

## News travels. Where Caelen settled something earlier, the first word is about that.
const NEWS := {
	"kiln_crucible_exec": ["hesk", {"hesk_recorded": "Careful with this one. It has a name now.", "hesk_home": "One short again. Don't write it down."}],
	"orchard_mill_exec_1": ["customs", {"filed": "This crate's been stamped. Properly.", "broke": "No stamp on this crate. The cage was open."}],
	"index_balcony_ranged_1": ["graft", {"free": "Orrin. Tallis. Marlow. Rule them off.", "keep": "Orrin. Tallis. Marlow. Leave the line open."}],
	"relay_hollow_1": ["column", {"sign": "This one's for Caelen. Who's Caelen?", "blank": "No name on this one. Just a line."}],
	"reach_pump_exe_0": ["line", {"all_nell": "They all came up from the Relay. Every one.", "all_archive": "They all came up from the Relay. Black to the elbows.",
		"left_sorters": "Somebody's still knocking, down under the Relay.", "left_runners": "Somebody's still knocking, down under the Relay.", "left_clerks": "Somebody's still knocking, down under the Relay."}],
	"parish_guard_1": ["lock", {"barge": "No lantern barge tonight. Not since the lock.", "mark": "Somebody filed the maker's mark off the big lock."}],
	"glass_rail_exe_0": ["station", {"open": "I heard the road home on the wire. Plain as day.", "private": "Knocking on the wire again. No words. Just knocking."}],
	"breach_breaker_3": ["crown", {"remember": "They've got names on the doors again, in the Parish.", "forgive": "Nobody owes anything in the Parish. Nobody.", "hold": "One man holds the whole Parish now. One man."}],
	"house_aco_0": ["tide", {"keep": "Merrow kept its water. Good. Let it lie.", "rise": "There's roofs in the bay this morning. Wet ones."}],
	"iron_freight_aco_0": ["house", {"keep": "There's a light on in Varrow's house.", "burn": "That smoke's not ours. That's Varrow's house."}],
	"flesh_lung_aco_0": ["engine", {"ride": "The train came in. It never comes in.", "burn": "The pipe's gone cold. Nobody's stoking."}],
	"arsenal_enforcer": ["core", {"blind": "The big eyes are shut tonight. Count by hand.", "key": "The big eyes are open. They're not looking at us."}],
	"keep_rampart_acolyte_0": ["signal", {"road": "Wagons on the road. Going home, full.", "walk": "People on the road. Walking south, all of them."}],
	"village_guard_d": ["briars", {"wear": "They say the hedge has a keeper again.", "plant": "Smell that? Flowers. On the west wind."}],
}


static func word(game, id: String, said: int) -> String:
	if said == 0 and NEWS.has(id):
		var key: String = NEWS[id][0]
		var known: String = Remembrance.hesk(game) if key == "hesk" else Remembrance.fact(game, key)
		if NEWS[id][1].has(known):
			return NEWS[id][1][known]
	return TASKS[id][1][said]


static func step(game, enemy: CharacterBody3D, delta: float) -> void:
	var task: Array = TASKS.get(str(enemy.get_meta("id", "")), [])
	if task.is_empty():
		return
	var gap: Vector3 = enemy.global_position - game.player.global_position
	if Vector2(gap.x, gap.z).length() > HEARD or absf(gap.y) > 9.0:
		return
	var wait := float(enemy.get_meta("work_in", .2)) - delta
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
	if game.narrative.submit_bark("", task[0], word(game, str(enemy.get_meta("id")), said), enemy.global_position + Vector3.UP * 1.8, 2.2, 0.0):
		enemy.set_meta("work_said", said + 1)
		game.level_root.set_meta("work_voice", game.elapsed)
