extends RefCounted
## The last page of the journal, written fresh each time it is opened. It is for someone
## who put the game down a month ago: why he came here, what is next, what he carries.
## Nothing on it is stored, and it says only what he knew when he arrived.
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const Navigation = preload("res://scripts/navigation.gd")
const Chapters = preload("res://scripts/chapters/chapter_registry.gd")

const WHY := {
	"ch1_court": "The writ called me home after seven years. The bell cracked the night I walked in, and now the Gate is taking names. The way to the bell is north, through the Court.",
	"ch2_tower": "Malcor rang the bell that cracked. He is at the top of the tower with it, and I went up to break his hold on it. Three wards: the Moon-Clock in the west, the old foundry in the east, the Choir.",
	"bonaval": "Santa María de Bonaval is on the old maps and off the new ones. The house stands at two hours, before its fire and after it, and the bell carries me between them.",
	"ch3_kiln": "The bell went down the shaft and I went after it. Below the Keep is the Kiln, where the Crown pours its iron. The Great Gate is at the far end. It wants a key that has to be poured here.",
	"ch4_hollow": "Past the Great Gate the quay hangs upside down over the Hollow. My old workshop is on it, behind two seals. Customs holds one, in the west. The Bell-Slip holds the other, in the east.",
	"ch5_orchard": "Ilse Vant answered my knock from the branches. The hospital in the west and the mill in the east both feed the roots of the Mother Tree. The bark won't part until both are settled.",
	"ch6_register": "Every line in Seraphina's ledger ends the same way. Present. The press in the north prints something else. The way to it is through the Red Indexes, in the east.",
	"ch7_relay": "The city's mail still runs under the Register. Three stations: Register, Junction, Outfall. Someone scratched BELOW into the plan where the line ends, and someone down here is still answering.",
	"ch8_reach": "The last working aerial tapped a list of addresses down the night line. The first was my old shop. I followed the wire out past the wall. The Listening Station is at the north end.",
	"ch9_glass": "My own face hangs on a board in the House of Accounts. Getting in takes two seals. The clinic in the west cuts one. The skyrail in the east carries the other.",
	"ch10_breach": "The lower gates are open, and what was below them came up the wall. The city lies behind me. The wall can still fight, if someone works it: the Sable Gate, then the Foundry, then the Last Rampart.",
	"ch11_cathedral": "Someone under the bay rang the salvage bell, so I went down to Merrow. The Cathedral is in the north. First the Pressure Works in the west, then the Gillwrights in the east.",
	"ch12_house": "The house where I learned to cut a key stands twice, burned tonight and whole yesterday. The master's rooms want two things: a living key from the conservatory and an escapement from the workshop.",
	"ch13_iron": "Master Varrow had a ticket for the Iron Line, one passage north to wherever the Hollow rose this time. I'm riding it for him. The way on is forward, car by car, to the engine.",
	"ch14_flesh": "The feed pipe let me out in the Fleshworks. The lungs in the west breathe for the First Engine and the loom in the east sees for it. It waits in the north, behind both.",
	"ch15_watch": "The City That Watches shuts its gates and rings its curfew. Tonight the Tribunal sits. To be heard there I need the witness list from the ward in the west and the command seal from the arsenal in the east.",
	"ch16_expedition": "The first column of the Black Expedition stopped answering in the spring. I walked north to see what the Watch wanted from cities nobody living built. The camp has a field book. It's the place to start.",
	"ch17_briars": "A knight in a rusted crown walked into the field and the hedge shut behind him. Its gate wants two thorns. The iron one is in the keep, in the west. The silver one is in the barrows, in the east.",
	"ch18_isle": "The west wind brought me to an island with two houses on it. Reed House has one half of a broken sword and Ash House the other. The north gate wants both.",
}


static func title(game) -> String:
	return str(Chapters.get_chapter_meta(game.chapter_id).get("title", "WHERE I AM"))


static func body(game) -> String:
	var parts := PackedStringArray()
	if WHY.has(game.chapter_id):
		parts.append(WHY[game.chapter_id])
	if Remembrance.mute(game):
		parts.append("The Mother Tree has my voice. Ilse speaks for me.")
	elif Remembrance.fact(game, "heart") == "ilse":
		parts.append("The Mother Tree has Ilse's voice. I kept mine.")
	var next := str(Navigation.current(game).get("text", "")).strip_edges()
	if not next.is_empty():
		parts.append("NEXT:  " + next)
	parts.append(carrying(game))
	return "\n\n".join(parts)


static func carrying(game) -> String:
	var things := PackedStringArray(["the axe"])
	for pair: Array in [["has_arbalest", "the arbalest"], ["has_thurible", "the thurible"],
			["has_voltaic", "the tuning fork"], ["has_ashen_key", "the Ashen Key"]]:
		if game.get(pair[0]) == true and (pair[0] != "has_ashen_key" or game.chapter_id == "ch3_kiln"):
			things.append(pair[1])
	var flasks: int = game.flasks
	things.append("no flasks" if flasks == 0 else "one flask" if flasks == 1 else "%d flasks" % flasks)
	var said := ", ".join(things.slice(0, -1)) + " and " + things[-1]
	return "I have " + said + "."
