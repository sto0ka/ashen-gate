class_name ChapterRegistry
extends RefCounted

const Court = preload("res://scripts/chapters/chapter_1_court.gd")
const Tower = preload("res://scripts/chapters/chapter_2_tower.gd")
const Kiln = preload("res://scripts/chapters/chapter_3_kiln.gd")

const CHAPTERS := {
	"ch1_court": {
		"id": "ch1_court", "index": 0, "chapter_num": "CHAPTER I",
		"title": "THE SUNKEN COURT", "subtitle": "The Night the Bell Cracked",
		"acoustics": "crypt", "music_profile": "ch1_court", "map_bounds": Rect2(-32, -50, 64, 113),
		"landmark_offset": Vector3.ZERO,
		"map_caption": "Gatehouse • West Cistern • East Ossuary • North Portcullis",
		"default_spawn": Vector3(0, 6.1, 61.0), "next_chapter": "ch2_tower", "script": Court,
	},
	"ch2_tower": {
		"id": "ch2_tower", "index": 1, "chapter_num": "CHAPTER II",
		"title": "THE BELL TOWER", "subtitle": "The Three Tolls of Malcor",
		"acoustics": "cathedral", "music_profile": "ch2_tower", "map_bounds": Rect2(-35, -57, 90, 95),
		"landmark_offset": Vector3(0, 0, 77),
		"map_caption": "Clockwork Gallery • Pendulum Foundry • Choir Loft • Belfry Sanctum",
		"default_spawn": Vector3(0, 0.1, 33.0), "next_chapter": "ch3_kiln", "script": Tower,
	},
	"ch3_kiln": {
		"id": "ch3_kiln", "index": 2, "chapter_num": "CHAPTER III",
		"title": "THE KILN OF ASH", "subtitle": "Where Names Become Iron",
		"acoustics": "furnace", "music_profile": "ch3_kiln", "map_bounds": Rect2(-33, -43, 66, 78),
		"landmark_offset": Vector3(0, 60, 143.6),
		"map_caption": "Frozen Aqueduct • Crucible Hall • Deep Smeltery • Great Ashen Gate",
		"default_spawn": Vector3(0, 6.1, 24.6), "next_chapter": "ch4_hollow", "script": Kiln,
	},
	"bonaval": {
		"id": "bonaval", "index": 3, "chapter_num": "INTERLUDE",
		"title": "SANTA MARÍA DE BONAVAL", "subtitle": "The Fourth Place at Table",
		"acoustics": "cathedral", "music_profile": "ch2_tower", "map_bounds": Rect2(-38,-36,67,69),
		"landmark_offset": Vector3.ZERO,
		"map_caption": "South portal • Nave • Cloister • Chapter House",
		"default_spawn": Vector3(0,.1,24), "next_chapter": "ch2_tower",
		"script": preload("res://scripts/chapters/monastery.gd"),
	},
	"ch4_hollow": {
		"id": "ch4_hollow", "index": 4, "chapter_num": "ACT II   •   CHAPTER IV",
		"title": "THE HOLLOW BEYOND", "subtitle": "The Inverted Quay",
		"acoustics": "cathedral", "music_profile": "ch1_court", "map_bounds": Rect2(-63, -67, 126, 108),
		"landmark_offset": Vector3.ZERO, "map_caption": "Customs • Hesk Raft • Bell-Slip • Lockyard",
		"default_spawn": Vector3(0, .08, 34), "next_chapter": "ch5_orchard",
		"script": preload("res://scripts/chapters/chapter_4_hollow.gd"),
	},
	"ch5_orchard": {
		"id": "ch5_orchard", "index": 5, "chapter_num": "ACT II   •   CHAPTER V",
		"title": "THE ORCHARD OF VOICES", "subtitle": "The fruit remembers",
		"acoustics": "cathedral", "music_profile": "ch2_tower", "map_bounds": Rect2(-65,-67,130,108),
		"landmark_offset": Vector3.ZERO, "map_caption": "Hospital • Windmill • Mother Tree",
		"default_spawn": Vector3(0,.08,34), "next_chapter": "ch6_register",
		"script": preload("res://scripts/chapters/chapter_5_orchard.gd"),
	},
	"ch6_register": {
		"id": "ch6_register", "index": 6, "chapter_num": "ACT II   •   CHAPTER VI",
		"title": "THE REGISTER", "subtitle": "Hell in Triplicate",
		"acoustics": "furnace", "music_profile": "ch6_register", "map_bounds": Rect2(-28,-90,114,154),
		"landmark_offset": Vector3.ZERO, "map_caption": "Receiving Floor • Red Indexes • Walking Press",
		"default_spawn": Vector3(0,12.08,54), "next_chapter": "ch7_relay",
		"script": preload("res://scripts/chapters/chapter_6_register.gd"),
	},
	"ch7_relay": {
		"id": "ch7_relay", "index": 7, "chapter_num": "ACT II   •   CHAPTER VII",
		"title": "THE LONG RELAY", "subtitle": "Someone is still answering",
		"acoustics": "cathedral", "music_profile": "ch7_relay", "map_bounds": Rect2(-30,-50,108,138),
		"landmark_offset": Vector3.ZERO, "map_caption": "Dispatch • Exchange • Outfall",
		"default_spawn": Vector3(0,.08,80), "next_chapter": "ch8_reach",
		"script": preload("res://scripts/chapters/chapter_7_relay.gd"),
	},
	"ch8_reach": {
		"id":"ch8_reach", "index":8, "chapter_num":"ACT II   •   CHAPTER VIII",
		"title":"THE GREY REACH", "subtitle":"The wire outside the wall",
		"acoustics":"cathedral", "music_profile":"ch8_reach", "map_bounds":Rect2(-57,-70,114,130),
		"landmark_offset":Vector3.ZERO,"map_caption":"Mail wreck • Pumps • Listening station",
		"default_spawn":Vector3(0,.08,47), "next_chapter":"ch9_glass",
		"script":preload("res://scripts/chapters/chapter_8_reach.gd"),
	},
	"ch9_glass": {
		"id":"ch9_glass", "index":9, "chapter_num":"ACT II   •   CHAPTER IX",
		"title":"THE GLASS PARISH", "subtitle":"One face, one fare",
		"acoustics":"cathedral", "music_profile":"ch9_glass", "map_bounds":Rect2(-65,-63,130,116),
		"landmark_offset":Vector3.ZERO,"map_caption":"Clinic • Skyrail • House of Accounts",
		"default_spawn":Vector3(0,.08,42), "next_chapter":"ch10_breach",
		"script":preload("res://scripts/chapters/chapter_9_glass.gd"),
	},
	"ch10_breach": {
		"id":"ch10_breach", "index":10, "chapter_num":"ACT III   •   CHAPTER X",
		"title":"THE BREACH", "subtitle":"The wall's last argument",
		"acoustics":"cathedral", "music_profile":"ch10_breach", "map_bounds":Rect2(-20,-56,40,112),
		"landmark_offset":Vector3.ZERO,"map_caption":"Sable Gate • Weeping Foundry • Last Rampart",
		"default_spawn":Vector3(0,.1,46), "next_chapter":"ch11_cathedral",
		"script":preload("res://scripts/chapters/chapter_10_breach.gd"),
	},
	"ch11_cathedral": {
		"id":"ch11_cathedral", "index":11, "chapter_num":"ACT III   •   CHAPTER XI",
		"title":"THE DROWNED CATHEDRAL", "subtitle":"Air between the bells",
		"acoustics":"cathedral", "music_profile":"ch11_cathedral", "map_bounds":Rect2(-65,-68,130,124),
		"landmark_offset":Vector3.ZERO,"map_caption":"Pressure Works • Gillwrights • Cathedral",
		"default_spawn":Vector3(0,14.08,45), "next_chapter":"ch12_house",
		"script":preload("res://scripts/chapters/chapter_11_cathedral.gd"),
	},
	"ch12_house": {
		"id":"ch12_house", "index":12, "chapter_num":"ACT III   •   CHAPTER XII",
		"title":"THE HOUSE OF YESTERDAY", "subtitle":"A waltz for an empty stair",
		"acoustics":"cathedral", "music_profile":"ch12_house", "map_bounds":Rect2(-58,-52,116,100),
		"landmark_offset":Vector3.ZERO,"map_caption":"Workshop • Clock Court • Conservatory",
		"default_spawn":Vector3(0,.08,38), "next_chapter":"ch13_iron",
		"script":preload("res://scripts/chapters/chapter_12_house.gd"),
	},
	"ch13_iron": {
		"id":"ch13_iron", "index":13, "chapter_num":"ACT III   •   CHAPTER XIII",
		"title":"THE IRON PILGRIMAGE", "subtitle":"Night mail for the uncounted",
		"acoustics":"cathedral", "music_profile":"ch13_iron", "map_bounds":Rect2(-32,-68,64,106),
		"landmark_offset":Vector3.ZERO, "map_caption":"Sleeper • Freight • Engine chapel",
		"default_spawn":Vector3(0,.08,29), "next_chapter":"ch14_flesh",
		"script":preload("res://scripts/chapters/chapter_13_iron.gd"),
	},
	"ch14_flesh": {
		"id":"ch14_flesh", "index":14, "chapter_num":"ACT III   •   CHAPTER XIV",
		"title":"THE FLESHWORKS", "subtitle":"The second sound",
		"acoustics":"cathedral", "music_profile":"ch14_flesh", "map_bounds":Rect2(-56,-58,112,100),
		"landmark_offset":Vector3.ZERO, "map_caption":"Lungs • Nerve Loom • First Engine",
		"default_spawn":Vector3(0,.08,32), "next_chapter":"ch15_watch",
		"script":preload("res://scripts/chapters/chapter_14_flesh.gd"),
	},
	"ch15_watch": {
		"id":"ch15_watch", "index":15, "chapter_num":"ACT III   •   CHAPTER XV",
		"title":"THE CITY THAT WATCHES", "subtitle":"Nine windows",
		"acoustics":"cathedral", "music_profile":"ch15_watch", "map_bounds":Rect2(-58,-58,116,100),
		"landmark_offset":Vector3.ZERO, "map_caption":"Ward • Curfew Arsenal • Tribunal",
		"default_spawn":Vector3(0,.08,32), "next_chapter":"ch16_expedition",
		"script":preload("res://scripts/chapters/chapter_15_watch.gd"),
	},
	"ch16_expedition": {
		"id":"ch16_expedition", "index":16, "chapter_num":"ACT III   •   CHAPTER XVI",
		"title":"THE BLACK EXPEDITION", "subtitle":"The fourth interval",
		"acoustics":"cathedral", "music_profile":"ch16_expedition", "map_bounds":Rect2(-34,-68,68,114),
		"landmark_offset":Vector3.ZERO, "map_caption":"Glass Basin • Listening Wall • First Column",
		"default_spawn":Vector3(0,.08,35), "next_chapter":"ch17_briars",
		"script":preload("res://scripts/chapters/chapter_16_expedition.gd"),
	},
	"ch17_briars": {
		"id":"ch17_briars", "index":17, "chapter_num":"ACT III   •   CHAPTER XVII",
		"title":"THE CROWN OF BRIARS", "subtitle":"The weight of iron",
		"acoustics":"cathedral", "music_profile":"ch17_briars", "map_bounds":Rect2(-62,-70,124,116),
		"landmark_offset":Vector3.ZERO, "map_caption":"Hill Keep • Wind Barrows • Thorn Gate",
		"default_spawn":Vector3(0,.08,37), "next_chapter":"ch18_isle",
		"script":preload("res://scripts/chapters/chapter_17_briars.gd"),
	},
	"ch18_isle": {
		"id":"ch18_isle", "index":18, "chapter_num":"ACT III   •   CHAPTER XVIII",
		"title":"THE ISLE OF TWO BLADES", "subtitle":"A Reed in Two Hands",
		"acoustics":"cathedral", "music_profile":"ch18_isle", "map_bounds":Rect2(-58,-78,116,142),
		"landmark_offset":Vector3.ZERO, "map_caption":"Reed Village • Cliff Forge • The Last Witness",
		"default_spawn":Vector3(0,.08,55), "next_chapter":"",
		"script":preload("res://scripts/chapters/chapter_18_isle.gd"),
	},
}

# Schema v2 nested story state (ENGINE_STORY_SYSTEMS_PLAN §5). Every chapter
# also carries "completed_sequences": {sequence_id: true}.
const STORY_WORLD_DEFAULTS := {
	"ch1_court": {"gatehouse_arch_collapsed": false, "seraphina_mark": "gatehouse_grate"},
	"ch2_tower": {"nave_chandelier_fallen": false, "malcor_departed": false, "belfry_shaft_open": false},
	"ch3_kiln": {"seraphina_mark": "kiln_observation"},
}

static func get_chapter_ids() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(CHAPTERS.keys())
	return ids

func _init() -> void:
	for chapter_id in get_chapter_ids():
		set_meta(StringName(chapter_id), get_chapter_meta(chapter_id))

# RefCounted inherits Object.get_meta(). Instances expose chapter metadata
# through that API. This accessor also supports static, typed lookup.

static func get_chapter_meta(chapter_id: String) -> Dictionary:
	var meta: Dictionary = CHAPTERS.get(chapter_id, {}).duplicate()
	meta.erase("script")
	return meta

static func default_state(chapter_id: String) -> Dictionary:
	if not CHAPTERS.has(chapter_id):
		return {}
	var state := {"dead": [], "taken": [], "broken": [], "checkpoint_id": ""}
	var chapter: GDScript = CHAPTERS[chapter_id].script
	state.merge(chapter.default_state())
	var world := default_story_world(chapter_id)
	var chapter_world: Variant = state.get("story_world")
	if chapter_world is Dictionary:
		world.merge(chapter_world.duplicate(true), true)
		if not world.get("completed_sequences") is Dictionary:
			world["completed_sequences"] = {}
	state["story_world"] = world
	return state

static func default_story_world(chapter_id: String) -> Dictionary:
	var world := {"completed_sequences": {}}
	var authored: Dictionary = STORY_WORLD_DEFAULTS.get(chapter_id, {})
	world.merge(authored.duplicate(true), true)
	return world

# Fill missing keys in place (existing values win) and repair story_world.
static func ensure_state_defaults(chapter_id: String, state: Dictionary) -> Dictionary:
	var defaults := default_state(chapter_id)
	var world: Variant = state.get("story_world")
	state.merge(defaults)
	if world is Dictionary:
		world.merge(defaults.get("story_world", {}))
		if not world.get("completed_sequences") is Dictionary:
			world["completed_sequences"] = {}
	elif defaults.has("story_world"):
		state["story_world"] = defaults.story_world
	return state

static func build(game, chapter_id: String) -> void:
	if not CHAPTERS.has(chapter_id):
		push_error("Unknown chapter '%s'" % chapter_id)
		return
	var states: Dictionary = game.level_states
	var index: int = CHAPTERS[chapter_id].index
	var state_key: Variant = index if states.has(index) and not states.has(chapter_id) else chapter_id
	var state: Dictionary = states.get(state_key, {})
	ensure_state_defaults(chapter_id, state)
	states[state_key] = state
	game.level_root.set_meta("chapter_id", chapter_id)
	var chapter: GDScript = CHAPTERS[chapter_id].script
	chapter.build(game, state)
