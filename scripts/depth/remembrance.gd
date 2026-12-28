extends RefCounted

## What earlier chapters left behind, as one read-only view.
##
## Nothing here is stored twice: every fact is derived on demand from the
## chapter that owns it, so reloads, chapter restarts and old saves cannot
## disagree with it. An unmade, unknown or malformed choice reads as "".
##
## Echoes in later chapters keep one kind of durable state: a story flag named
## "echo/<id>", written through claim(). Flags already persist in v2 saves and
## roll back with a chapter restart, together with whatever the echo handed out.

const Hesk = preload("res://scripts/hesk_vigil.gd")
const PREFIX := "echo/"

## fact: [chapter, state key, allowed values]
const FACTS := {
	"tithe_name": ["ch3_kiln", "tithe_name", ["Hart", "Hare"]],
	"customs": ["ch4_hollow", "customs_way", ["filed", "broke"]],
	"lock": ["ch4_hollow", "lk_choice", ["barge", "mark"]],
	"graft": ["ch5_orchard", "graft_choice", ["free", "keep"]],
	"heart": ["ch5_orchard", "heart_choice", ["caelen", "ilse"]],
	"column": ["ch6_register", "column_choice", ["sign", "blank"]],
	"line": ["ch7_relay", "line_choice", ["all_nell", "all_archive", "left_sorters", "left_runners", "left_clerks"]],
	"relay_game": ["ch7_relay", "relay_game", ["played"]],
	"station": ["ch8_reach", "station_choice", ["open", "private"]],
	"clinic": ["ch9_glass", "clinic_choice", ["copy", "lend"]],
	"plate": ["ch9_glass", "keyhole", ["posted"]],
	"winter": ["ch9_glass", "winter_sheet", ["marked", "blank"]],
	"crown": ["ch9_glass", "crown_choice", ["remember", "forgive", "hold"]],
	"hand": ["ch10_breach", "hand_choice", ["spared", "fell"]],
	"quarter": ["ch11_cathedral", "quarter_choice", ["spoken", "written"]],
	"offer": ["ch11_cathedral", "cathedral_offer", ["name", "roll"]],
	"tide": ["ch11_cathedral", "cathedral_tide", ["keep", "rise"]],
	"house": ["ch12_house", "house_choice", ["keep", "burn"]],
	"engine": ["ch13_iron", "engine_choice", ["ride", "burn"]],
	"core": ["ch14_flesh", "core_choice", ["blind", "key"]],
	"account": ["ch15_watch", "account_choice", ["file", "withhold"]],
	"verdict": ["ch15_watch", "verdict_choice", ["witness", "seal"]],
	"signal": ["ch16_expedition", "signal_choice", ["road", "walk"]],
	"briars": ["ch17_briars", "briars_choice", ["wear", "plant"]],
	"fourth": ["ch18_isle", "fourth", ["help", "alone", "first"]],
	"isle": ["ch18_isle", "isle_choice", ["mend", "share"]],
}

## Chronicle lines, in story order. Only choices the player has made appear.
## This is what the city remembers: a name kept at home, the empty pin in Merrow
## and the last words at the post-glass are private and stay off it.
const LEDGER := [
	["hesk", {"hesk_recorded": "Pip Hesk is on the record, by name."}],
	["tithe_name", {"Hart": "I wrote down Ida Hart.", "Hare": "I wrote down Ida Hare."}],
	["customs", {"filed": "Brand's dockets are filed. He calls it a kindness.", "broke": "Brand's cage is broken. He heard every slat go."}],
	["lock", {"barge": "The lantern barge is dark. The Great Lock holds.", "mark": "My mark is filed off the Great Lock."}],
	["graft", {"free": "The grafts are cut. The voices went home.", "keep": "The grafts are sealed. They live, and don't speak."}],
	["heart", {"caelen": "The Mother Tree has my voice.", "ilse": "The Mother Tree has Ilse's voice."}],
	["column", {"sign": "I signed the line Seraphina ruled for me.", "blank": "The line Seraphina ruled for me is still empty."}],
	["line", {"all_nell": "Everyone came up from the Relay. The archive is whole.", "all_archive": "Everyone came up from the Relay. The archive burned.", "left_sorters": "The sorters are still below the Relay.", "left_runners": "The runners are still below the Relay.", "left_clerks": "The clerks are still below the Relay."}],
	["relay_game", {"played": "I played Statue with the runners before they left the Relay."}],
	["station", {"open": "The road home was called in the clear.", "private": "The road home went round by knock."}],
	["clinic", {"copy": "There are two of Brannoc Tull.", "lend": "Brannoc Tull lent me his name."}],
	["plate", {"posted": "The Post Walk sent my photograph to the Palace. They got both hands in."}],
	["winter", {"marked": "I wrote figures on the stove sheet in Lamp Square.", "blank": "I left the stove sheet in Lamp Square blank."}],
	["crown", {"remember": "The Parish leases have their names back.", "forgive": "The Parish leases are blank.", "hold": "The Parish leases are payable to me."}],
	["hand", {"spared": "I lowered the axe in the Breach, and a man stopped to look at his hand.", "fell": "I killed a man in the Breach who never opened his left hand."}],
	["quarter", {"spoken": "Loras was named aloud in Merrow.", "written": "Loras was written down, and nobody heard."}],
	["tide", {"keep": "Merrow kept its sea.", "rise": "Merrow came up."}],
	["house", {"keep": "The House of Yesterday stands.", "burn": "The House of Yesterday is ash."}],
	["engine", {"ride": "The Iron Line rode on to the Halt.", "burn": "The Iron Line's ticket burned."}],
	["core", {"blind": "The First Engine is blind.", "key": "I hold the key to the First Engine's eyes."}],
	["account", {"file": "Rusk has Seraphina's account on file.", "withhold": "Rusk never got Seraphina's account from me."}],
	["verdict", {"witness": "Forty-two neighbours spoke for Orla.", "seal": "The city order is torn in two."}],
	["signal", {"road": "The wagons brought the Expedition home.", "walk": "The Expedition walked south."}],
	["briars", {"wear": "The road has a keeper. It's me.", "plant": "The crown has flowered in the ring of stones."}],
	["fourth", {"help": "I hauled up a sail on the isle, and a sailor got her crew out behind it.", "alone": "A sailor on the isle went back for her crew. She brought them all home.", "first": "I opened the Reed House before its fourth sailor could get back with a hook."}],
	["isle", {"mend": "The broken blade is whole again.", "share": "The broken blade became two knives."}],
]


static func fact(game, key: String) -> String:
	var spec: Array = FACTS.get(key, [])
	if spec.is_empty() or game == null:
		return ""
	var states: Variant = game.get("level_states")
	if not states is Dictionary or not (states as Dictionary).get(spec[0]) is Dictionary:
		return ""
	var value: Variant = states[spec[0]].get(spec[1], "")
	return value if value is String and spec[2].has(value) else ""


## Brand's opinion: 1 trusted, -1 wronged, 0 never settled. Derived from the
## Customs route so saves made before Brand had a memory still answer.
static func brand_trust(game) -> int:
	return {"filed": 1, "broke": -1}.get(fact(game, "customs"), 0)


static func stores_open(game) -> bool:
	var states: Variant = game.get("level_states")
	var quay: Variant = states.get("ch4_hollow") if states is Dictionary else null
	var world: Variant = quay.get("story_world") if quay is Dictionary else null
	return world is Dictionary and world.get("bonded_solved", false) == true


## Which wells were sealed: "sorters", "runners", "clerks" or "".
static func left_below(game) -> String:
	var line := fact(game, "line")
	return line.trim_prefix("left_") if line.begins_with("left_") else ""


## Whom the menders' west or east line saved: "infirmary", "lockhouse" or "".
static func menders(game) -> String:
	if game.story_flags.has("menders_infirmary"):
		return "infirmary"
	return "lockhouse" if game.story_flags.has("menders_lockhouse") else ""


## "hesk_recorded", "hesk_home" or "". Name the child only when recorded.
static func hesk(game) -> String:
	return Hesk.result(game)


## Caelen has no voice after giving it to the Mother Tree. Ilse speaks.
static func mute(game) -> bool:
	return fact(game, "heart") == "caelen"


static func claimed(game, id: String) -> bool:
	return game.story_flags.has(PREFIX + id)


## True exactly once per playthrough. Hand out the reward only when it is.
static func claim(game, id: String) -> bool:
	if claimed(game, id):
		return false
	game.story_flags.append(PREFIX + id)
	game.depth_bus.npc_remembered.emit("echo", id)
	return true


## False when the player is full. Leave the reward where it is, unclaimed.
static func room_for(game, kind: String) -> bool:
	match kind:
		"mana": return game.mana < game.max_mana
		"green": return game.green_mana < game.max_mana
		"flask": return game.flasks < 5
		"health": return game.hp < game.max_hp
	return false


## Add a supply within its cap and return what the player actually gained.
static func give(game, kind: String, amount: int) -> int:
	var gained := 0
	match kind:
		"mana":
			gained = clampi(game.max_mana - game.mana, 0, amount)
			game.mana += gained
		"green":
			gained = clampi(game.max_mana - game.green_mana, 0, amount)
			game.green_mana += gained
		"flask":
			gained = clampi(5 - game.flasks, 0, amount)
			game.flasks += gained
		"health":
			gained = clampi(game.max_hp - game.hp, 0, amount)
			game.hp += gained
	game._refresh_hud_numbers()
	return gained


static func ledger(game) -> PackedStringArray:
	var lines := PackedStringArray()
	for row: Array in LEDGER:
		var value := hesk(game) if row[0] == "hesk" else fact(game, row[0])
		if row[1].has(value):
			lines.append(row[1][value])
	return lines
