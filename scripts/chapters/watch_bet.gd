extends RefCounted

## Two Watchmen on their break, by a notice board outside the Curfew Arsenal, in
## the middle of an argument about how tall the lock-smith is. They ask the next
## man who comes past to stand under the mark.
##
## bet: "" not heard to the end, "heard", "settled" (his own mark is on the board).
## They have gone by the time the Tribunal is over. The marks stay.

const L = preload("res://scripts/level_builder.gd")
const Cast = preload("res://scripts/cast.gd")
const Memory = preload("res://scripts/depth/remembrance.gd")

const META := "watch_bet"
const GROUP := "watch_bet"
const BOARD := Vector3(6.9, 0, -6.6)
## Faces the street, a little to the south: seen from the tram lines.
const YAW := -1.18
const STAND := Vector3(5.96, 0, -6.2)
const EARSHOT := 6.5
const TALL := 2.02
const HIS := 1.81

const DOBBIN := "DOBBIN"
const PIKE := "PIKE"
const COLOURS := {DOBBIN: Color("d9c49a"), PIKE: Color("a9c4d4")}

## The Watch's artist had a description and a grudge.
const SKETCH := '''<svg xmlns="http://www.w3.org/2000/svg" width="200" height="220">
<g fill="none" stroke="#241c17" stroke-linecap="round" stroke-linejoin="round">
<path stroke-width="8" d="M100 8 C58 14 34 60 34 108 C34 150 22 186 8 214 M100 8 C146 12 168 58 166 108 C166 150 178 188 194 214"/>
<path stroke-width="5" d="M100 34 C70 38 56 70 56 104 C56 128 60 146 68 158 M100 34 C132 36 146 70 144 104 C144 128 140 146 132 158"/>
<path stroke-width="9" d="M62 84 L92 96 M138 82 L110 96"/>
<path stroke-width="3" d="M70 100 Q80 94 90 102 Q80 108 70 100 M112 102 Q122 94 132 100 Q122 108 112 102"/>
<path stroke-width="7" fill="#a58c64" d="M97 90 C92 106 60 118 52 138 C50 150 66 152 76 146 C86 152 100 150 104 140"/>
<path stroke-width="2.4" d="M62 140 Q66 136 70 141 M58 126 L70 120 M64 131 L78 122 M72 134 L86 124"/>
<path stroke-width="4" d="M86 160 Q104 152 126 162"/>
<path stroke-width="4.5" d="M66 154 L62 184 M74 160 L70 194 M82 168 L80 202 M92 170 L91 208 M102 171 L103 211 M112 170 L115 207 M122 167 L127 200 M130 160 L138 190"/>
<path stroke-width="3" d="M44 92 L38 122 M50 70 L41 98 M160 92 L163 124 M153 68 L160 96 M46 118 L36 150 M158 122 L166 154 M40 168 L24 198 M162 170 L178 200"/>
</g>
<circle cx="80" cy="102" r="3.4" fill="#241c17"/><circle cx="122" cy="102" r="3.4" fill="#241c17"/></svg>'''
## Nobody who is looking for him has seen him.
const NOBODY := '''<svg xmlns="http://www.w3.org/2000/svg" width="200" height="220">
<g fill="none" stroke="#241c17" stroke-linecap="round" stroke-linejoin="round">
<path stroke-width="8" d="M100 8 C58 14 34 60 34 108 C34 150 22 186 8 214 M100 8 C146 12 168 58 166 108 C166 150 178 188 194 214"/>
<path stroke-width="3" stroke-dasharray="9 10" d="M100 36 C68 40 56 74 56 106 C56 148 76 176 100 178 C126 176 144 148 144 106 C144 74 132 40 100 36"/>
<path stroke-width="8" d="M86 88 C88 66 118 66 118 88 C118 104 101 104 101 124 M101 144 L101 146"/>
</g></svg>'''


static func default_state() -> Dictionary:
	return {"bet": ""}


static func build(game, root: Node3D, st: Dictionary) -> void:
	st.merge(default_state())
	var m: Dictionary = game.mats
	var blind: bool = Memory.fact(game, "core") != "key"
	var paper: Material = game._material(Color("957e5a"))
	var board := Node3D.new()
	board.name = "bet_board"
	root.add_child(board)
	board.position = BOARD
	board.rotation.y = YAW
	L.box(board, "bet_planks", Vector3(0, 1.32, 0), Vector3(1.3, 1.96, .09), m.timber)
	for x: float in [-.7, .7]:
		L.box(board, "bet_post", Vector3(x, 1.2, 0), Vector3(.1, 2.4, .13), m.dark, false)
	L.box(board, "bet_hood", Vector3(0, 2.44, .05), Vector3(1.66, .08, .42), m.copper, false)
	L.box(board, "bet_sheet", Vector3(-.13, 1.4, .05), Vector3(.86, 1.3, .012), paper, false)
	var face := Sprite3D.new()
	face.name = "likeness"
	var image := Image.new()
	image.load_svg_from_string(SKETCH if blind else NOBODY, 2.5)
	image.generate_mipmaps()
	face.texture = ImageTexture.create_from_image(image)
	face.pixel_size = .8 / image.get_height()
	face.position = Vector3(-.13, 1.42, .062)
	face.double_sided = false
	face.shaded = true
	board.add_child(face)
	var filed: bool = st.get("account_choice", "") == "file"
	_print(board, "WANTED", Vector3(-.13, 1.9, .062), 88, .0021)
	_print(board, "CAELEN" if filed else "THE NOTCHER", Vector3(-.13, .96, .062), 50, .0021)
	_print(board, "TALL", Vector3(-.13, .84, .062), 46, .0021)
	# A ruled edge with a mark on it at the height the Watch has decided on.
	for i in 9:
		L.box(board, "bet_tick", Vector3(.6, 1.2 + i*.1, .051), Vector3(.07 if i%2 else .11, .012, .008), m.brass, false)
	_mark(board, TALL, "HIM")
	var rt := {"board": board, "people": [], "playing": false, "his": _mark(board, HIS, "NOT HIM")}
	for who: Array in [["watch_guard", Vector3(6.55, 0, -4.98), 1.88], ["watch_patrol", Vector3(5.72, 0, -7.85), 1.68]]:
		var body := Node3D.new()
		body.name = "bet_" + who[0]
		root.add_child(body)
		body.position = who[1]
		Cast.paint(body, who[0], who[2])
		rt.people.append(body)
	root.set_meta(META, rt)
	var lamp: OmniLight3D = game._light(BOARD + Vector3(-1.1, 2.7, .5), Color("ffc88c"), 1.5, 4.2)
	lamp.name = "bet_lamp"
	_sync(st, rt)


static func _print(board: Node3D, text: String, at: Vector3, size: int, pixel: float) -> void:
	var words := Label3D.new()
	words.text = text
	words.font_size = size
	words.pixel_size = pixel
	words.outline_size = 0
	words.modulate = Color("401414")
	words.position = at
	words.double_sided = false
	board.add_child(words)


## A chalk line across the edge of the board, and what somebody wrote beside it.
static func _mark(board: Node3D, height: float, text: String) -> Node3D:
	var mark := Node3D.new()
	board.add_child(mark)
	mark.position = Vector3(.49, height, .056)
	var chalk := StandardMaterial3D.new()
	chalk.albedo_color = Color("f1eee2")
	chalk.emission_enabled = true
	chalk.emission = Color("8a877c")
	L.box(mark, "chalk", Vector3.ZERO, Vector3(.3, .022, .006), chalk, false)
	var words := Label3D.new()
	words.text = text
	words.font_size = 40
	words.pixel_size = .0017
	words.outline_size = 0
	words.modulate = Color("f1eee2")
	words.position = Vector3(0, .055, .006)
	words.double_sided = false
	mark.add_child(words)
	return mark


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	rt.his.visible = st.bet == "settled"
	for body: Node3D in rt.people:
		body.visible = not st.verdict_done


static func step(game, st: Dictionary, _delta: float) -> void:
	if not game.level_root.has_meta(META):
		return
	var rt: Dictionary = game.level_root.get_meta(META)
	_sync(st, rt)
	if st.verdict_done or game.hp <= 0:
		return
	var away: float = game.player.position.distance_to(BOARD)
	if rt.playing:
		if away > EARSHOT + 5.0:
			game.narrative.cancel_group(GROUP)
			rt.playing = false
		elif not game.narrative.is_group_live(GROUP):
			rt.playing = false
			if st.bet == "":
				st.bet = "heard"
	elif st.bet == "" and away < EARSHOT and not game.narrative.is_busy() and game.narrative.chapter_timer <= 0.0 \
			and not game.story_director.is_transitioning() and not _trouble(game):
		_play(game, rt, _argument(game))


## Nobody chats with a fight going on.
static func _trouble(game) -> bool:
	for enemy in game.enemies:
		if is_instance_valid(enemy) and int(enemy.get_meta("hp", 0)) > 0 \
				and enemy.global_position.distance_to(game.player.global_position) < 9.0:
			return true
	return false


static func _play(game, rt: Dictionary, lines: Array) -> void:
	var said := []
	for line: Array in lines:
		said.append({"speaker": line[0], "line": line[1], "duration": line[2], "color": COLOURS[line[0]]})
	rt.playing = true
	game.narrative.play_sequence(said, GROUP)


static func _argument(game) -> Array:
	var blind: bool = Memory.fact(game, "core") != "key"
	return [
		[DOBBIN, "Taller. Look at the shoulders on him." if blind else "Taller. It says so. \"Tall.\"", 3.0],
		[PIKE, "Shorter.", 1.5],
		[DOBBIN, "Why would they put tall if he isn't?", 2.8],
		[PIKE, "Morale.", 1.8],
		[DOBBIN, "...Penny on it?", 2.0],
		[PIKE, "Penny on it.", 1.8],
		[DOBBIN, "You, sir. You're about the size. Stand under the mark a minute.", 4.0],
	]


static func _verdict(game, st: Dictionary) -> Array:
	var blind: bool = Memory.fact(game, "core") != "key"
	var lines := [
		[DOBBIN, "Shorter. A good hand shorter.", 2.8],
		[PIKE, "Penny.", 1.5],
		[DOBBIN, "It's a wonder nobody's caught him.", 2.8],
		[PIKE, "It's the nose. Nobody's got a nose like that." if blind else "It's the face. There isn't one.", 3.2],
	]
	if st.arsenal_done:
		lines.append_array([
			[DOBBIN, "Sergeant's lost the command seal.", 2.8],
			[PIKE, "Lost it where?", 1.8],
			[DOBBIN, "If he knew that, Pike.", 2.4],
		])
	elif st.arsenal_boiler:
		lines.append_array([
			[DOBBIN, "Somebody's bled the boiler again. The big armour's sat down.", 3.8],
			[PIKE, "That'll be Cook. Bath night.", 2.6],
		])
	else:
		lines.append_array([
			[DOBBIN, "Mind the big armour if you're going in there, sir. It runs off the boiler by the north wall.", 5.0],
			[PIKE, "Cook bled it once for his bath. Sat down like my dad after supper.", 4.2],
		])
	return lines


static func interact(game, use := false) -> String:
	if not game.level_root.has_meta(META):
		return ""
	var st: Dictionary = game._state()
	var rt: Dictionary = game.level_root.get_meta(META)
	var p: Vector3 = game.player.position
	if st.verdict_done or st.bet != "heard" or Vector2(p.x - STAND.x, p.z - STAND.z).length() > 1.5:
		return ""
	if use:
		st.bet = "settled"
		_sync(st, rt)
		game.narrative.cancel_group(GROUP)
		_play(game, rt, _verdict(game, st))
		game._sound_at("step", BOARD + Vector3.UP * HIS, 1.8)
		game._message("DOBBIN DRAWS A LINE OVER YOUR HEAD", 3.0)
		game._story_event("watch_bet", "A PENNY ON IT",
			"Two Watchmen had a penny on how tall I am. I stood under the mark for them, next to my own %s. The one who said shorter won. They told me to mind how I go." % ("face" if Memory.fact(game, "core") != "key" else "name"))
	return "[ E ] STAND UNDER THE MARK"
