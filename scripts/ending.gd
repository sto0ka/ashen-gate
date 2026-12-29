extends CanvasLayer

## The crossing home, once the blade is settled. The ferry-keeper writes down
## everybody who gets home, and asks who the lamps are for. Each page of the
## passage book is somebody the player met, and what became of them. It states
## what happened and never says which way was better.
##
## Pages turn by themselves or with any button. Escape goes to the last one.
const Controls = preload("res://scripts/controls.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const FOLDER := "res://art/cast/%s.res"
const INK := Color("d5cabc")
const GOLD := Color("e8c186")
const MUTED := Color("a9a096")
const FADE := .7
## A page cannot be turned by the same press that opened it.
const LEAST := .45

var game
var on_done := Callable()
var pages: Array[Dictionary] = []
var page := -1
var clock := 0.0
var time := 0.0
var leaving := -1.0

var _sea: ColorRect
var _face: TextureRect
var _name: Label
var _line: Label
var _last: Control
var _hint: Label
var _cover: ColorRect
var _music: Node.ProcessMode


static func due(game) -> bool:
	var st: Dictionary = game.level_states.get("ch18_isle", {})
	return bool(st.get("isle_done", false)) and not bool(st.get("passage_book", false))


static func open(game, done: Callable) -> CanvasLayer:
	var layer: CanvasLayer = load("res://scripts/ending.gd").new()
	layer.game = game
	layer.on_done = done
	game.add_child(layer)
	return layer


## Everybody in the book, in the order the road met them.
static func book(game) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var mute: bool = Remembrance.mute(game)
	var hesk: String = Remembrance.hesk(game)
	var fact := func(key: String) -> String: return Remembrance.fact(game, key)
	var add := func(who: String, title: String, line: String, gone := false) -> void:
		out.append({"who": who, "title": title, "line": line, "gone": gone})
	add.call("ferry_keeper", "THE PASSAGE BOOK", "\"I write down everybody who gets home,\" the ferry-keeper says. \"Go on, then. Who are the lamps for?\"" + (
		" Ilse says the names. I nod at the ones she gets right." if mute else ""))
	match hesk:
		Hesk.PUBLIC:
			add.call("mother", "PIP HESK", "Present. Mara's youngest. The keeper asks for it twice, to get the spelling.")
		Hesk.PRIVATE:
			add.call("mother", "", "There's one name I keep at home. The keeper leaves a line empty for it and doesn't ask.")
	match fact.call("graft"):
		"free":
			add.call("", "ORRIN, TALLIS, MARLOW", "A song, a price and a raft. They each got to the end of it.")
		"keep":
			add.call("", "ORRIN, TALLIS, MARLOW", "Breathing. Nobody has heard them since, and that was me.")
	match fact.call("line"):
		"all_nell", "all_archive":
			add.call("marrit", "THE LONG RELAY", "Twelve up. The last cage came back empty, and that was the good news." + (
				" The archive went up the main as ash." if fact.call("line") == "all_archive" else ""))
		"left_sorters":
			add.call("marrit", "THE SORTERS", "Still below, all five. Osk had asked us to take them next.", true)
		"left_runners":
			add.call("jory", "TAM, JORY, BESS", "Still below. Jory can count lifts. So can I.", true)
		"left_clerks":
			add.call("lisk", "THE CLERKS", "Still below, all four. They were agreed. Lisk wasn't.", true)
	if "glass_shift" in game.story_flags:
		add.call("", "NINETEEN OF ME", "Gate hands. They wore my face on the night shift and walked apprentices home. Four of the apprentices are on this boat.")
	match fact.call("crown"):
		"remember":
			add.call("", "A MAN AT THE TURNSTILE", "His face is his own again. So is his daughter's.")
		"forgive":
			add.call("", "A MAN AT THE TURNSTILE", "Nobody asks him for a face now. Nobody has asked him for a name, either.")
		"hold":
			add.call("", "A MAN AT THE TURNSTILE", "He pays me now. He asked how much. I haven't told him.")
	match fact.call("hand"):
		"spared":
			var paper := ", a child's drawing in his right hand" if game.level_states.ch10_breach.get("notice_given", false) else ""
			add.call("closed_hand", "A MAN WITH ONE HAND SHUT", "He'd stopped, and then he'd gone. The keeper writes: seen walking%s." % paper)
		"fell":
			add.call("closed_hand", "A MAN WITH ONE HAND SHUT", "I never found out what was in it.", true)
	match fact.call("tide"):
		"keep":
			add.call("cantor_drowned", "MERROW", "Still under. Still singing, if you put your ear to the hull.")
		"rise":
			add.call("cantor_drowned", "MERROW", "Up. First washing day in seven hundred years.")
	match fact.call("house"):
		"keep":
			add.call("master_varrow", "MASTER VARROW", "In for the evening.")
		"burn":
			add.call("master_varrow", "MASTER VARROW", "He'd lost count of the evenings. That was the last one.", true)
	match fact.call("verdict"):
		"witness":
			add.call("orla", "ORLA DACE", "Home, on the word of forty-two neighbours. The Watch has all forty-two in its ledger.")
		"seal":
			add.call("orla", "ORLA DACE", "Home. Nobody had to swear to it, and nobody was asked.")
	# How far up her arm the map got.
	var north: Variant = game.level_states.get("ch16_expedition", {})
	var drawn: bool = north is Dictionary and float(north.get("palm_line", 0.0)) > .01
	var spared: bool = north is Dictionary and not drawn and str(north.get("palm_route", "")) == "long"
	match fact.call("signal"):
		"road":
			add.call("eda", "EDA", "Home by wagon. They copied the lines off her hands before breakfast." + (
				" For one of them she had to roll her sleeve up." if drawn else ""))
		"walk":
			add.call("eda", "EDA", "South. Just south." + (
				" With that cuff buttoned." if drawn else " With her sleeves rolled up." if spared else ""))
	match fact.call("briars"):
		"wear":
			add.call("", "A KNIGHT IN A RUSTED CROWN", "Relieved. The road's mine to keep.", true)
		"plant":
			add.call("", "A KNIGHT IN A RUSTED CROWN", "Relieved. It's flowering where he knelt, and nobody holds the road.", true)
	match fact.call("fourth"):
		"help":
			add.call("fishwife", "THE SAILOR", "I hauled up a sail. She got her crew out. There's a nick in the hook where the bolt sat.")
		"alone":
			add.call("fishwife", "THE SAILOR", "She went back alone for her crew. Brought them all home and the hook with a bend in it.")
		"first":
			add.call("fishwife", "THE SAILOR", "I got to the bolt before she did. She was still carrying the hook at the pier.")
	match fact.call("isle"):
		"mend":
			add.call("last_witness", "THE LAST WITNESS", "She kept the stone. I've got the sword. It only fits one hand.")
		"share":
			add.call("tamsin", "TAMSIN AND CORM", "Aboard. One of them has been arguing since the pier.")
	var register: Variant = game.level_states.get("ch6_register", {})
	match str(register.get("column_choice", "")) if register is Dictionary else "":
		"sign":
			add.call("seraphina", "SERAPHINA VANT", "At her desk. One line on her page is in my own hand.")
		"blank":
			add.call("seraphina", "SERAPHINA VANT", "At her desk, with one line empty. She knows whose.")
	match fact.call("heart"):
		"caelen":
			add.call("ilse_whole", "ILSE", "Here. She's been doing the talking.")
		"ilse":
			add.call("ilse", "ILSE", "In the Orchard. You can hear her from the road, when the wind drops.")
	var mine := "Locksmith. Present."
	if fact.call("offer") == "name":
		mine = "Given already, to a drum under the sea. The keeper writes it anyway."
	add.call("ferry_keeper", "\"AND YOU?\"", "CAELEN.  " + mine)
	return out


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	pages = book(game)
	get_tree().paused = true
	_music = game.audio_3d.process_mode
	game.audio_3d.process_mode = Node.PROCESS_MODE_ALWAYS
	_sea = _rect(Color.WHITE)
	var night := ShaderMaterial.new()
	night.shader = preload("res://shaders/night_crossing.gdshader")
	_sea.material = night
	_face = TextureRect.new()
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(_face, Vector4(.10, .17, .44, .93))
	var lantern := ShaderMaterial.new()
	lantern.shader = preload("res://shaders/passage_portrait.gdshader")
	_face.material = lantern
	add_child(_face)
	_name = _text(34, GOLD, true)
	_place(_name, Vector4(.47, .33, .94, .43))
	_name.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_line = _text(25, INK, false)
	_place(_line, Vector4(.47, .45, .92, .75))
	_hint = _text(16, MUTED, false)
	_place(_hint, Vector4(.47, .90, .94, .95))
	_hint.text = "ANY BUTTON  TURN THE PAGE" if Controls.last_device == "pad" else "ANY KEY  TURN THE PAGE      ESC  LAST PAGE"
	_build_last()
	_cover = _rect(Color.BLACK)
	turn()


func _rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(r)
	return r


func _text(size: int, color: Color, title: bool, parent: Node = self) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	if title:
		l.add_theme_font_override("font", game.title_font)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8))
	l.add_theme_constant_override("line_spacing", 7)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _place(c: Control, box: Vector4) -> void:
	c.anchor_left = box.x
	c.anchor_top = box.y
	c.anchor_right = box.z
	c.anchor_bottom = box.w
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0


func _build_last() -> void:
	_last = Control.new()
	_last.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_last.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_last)
	for row: Array in [
		[58, GOLD, true, .17, .29, "ASHEN GATE"],
		[24, INK, false, .33, .47, "This is as far as the road is built.\nIt goes on, to a city in the shadow of a fallen star."],
		[20, INK, false, .51, .61, "Everything behind you is still open, and the ferry runs both ways."],
		[17, MUTED, false, .69, .81, "A game by sto0ka\nSanta María de Bonaval rebuilt by javierb507"],
		[20, GOLD, false, .84, .89, "Thank you for walking it."],
		[17, INK, false, .92, .97, "[ E ]  STEP ASHORE"],
	]:
		var l := _text(row[0], row[1], row[2], _last)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text = Controls.format_text(str(row[5]), game.settings) if is_instance_valid(game) else str(row[5])
		_place(l, Vector4(.1, row[3], .9, row[4]))
	_last.modulate.a = 0.0


func finished() -> bool:
	return page >= pages.size()


func turn() -> void:
	page += 1
	clock = 0.0
	_hint.visible = not finished()
	if finished():
		return
	var p := pages[page]
	_name.text = p.title
	_line.text = p.line
	_face.texture = _portrait(p.who)
	(_face.material as ShaderMaterial).set_shader_parameter("gone", 1.0 if p.gone else 0.0)
	if page > 0:
		game.audio_3d.play_2d("step", .7, -16.0)


static func _portrait(who: String) -> Texture2D:
	if who == "seraphina":
		return load("res://art/seraphina.png")
	if who.is_empty() or not ResourceLoader.exists(FOLDER % who):
		return null
	var baked := load(FOLDER % who)
	var crop := AtlasTexture.new()
	crop.atlas = baked.get_meta("albedo")
	crop.region = Rect2(baked.get_meta("bounds"))
	return crop


static func reading_time(line: String) -> float:
	return clampf(2.6 + line.length() * .052, 4.0, 9.5)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	time += delta
	clock += delta
	var night: ShaderMaterial = _sea.material
	night.set_shader_parameter("t", time)
	var size := get_viewport().get_visible_rect().size
	night.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	if leaving >= 0.0:
		leaving += delta
		_cover.color.a = clampf(leaving / FADE, 0.0, 1.0)
		if leaving >= FADE + .1:
			_finish()
		return
	_cover.color.a = clampf(1.0 - time / 1.4, 0.0, 1.0)
	_last.modulate.a = clampf(clock / 1.5, 0.0, 1.0) if finished() else 0.0
	var a := 0.0
	if not finished():
		var stay := reading_time(pages[page].line)
		a = minf(clampf(clock / FADE, 0.0, 1.0), clampf((stay - clock) / FADE, 0.0, 1.0))
		if clock >= stay:
			turn()
			a = 0.0
	_name.modulate.a = a
	_line.modulate.a = clampf(a * 1.6 - .6, 0.0, 1.0)
	(_face.material as ShaderMaterial).set_shader_parameter("shown", a)


## Any key, click or pad button turns the page. Escape skips to the end.
func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) or (event is InputEventJoypadButton and event.pressed)
	Controls.pad_event(event)
	if event is InputEventKey and event.keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if not pressed or leaving >= 0.0 or clock < LEAST:
		return
	if event is InputEventKey and event.keycode == KEY_ESCAPE and not finished():
		page = pages.size() - 1
	if finished():
		leaving = 0.0
	else:
		turn()


func _finish() -> void:
	if is_queued_for_deletion():
		return
	var st: Dictionary = game.level_states.get("ch18_isle", {})
	st["passage_book"] = true
	_release()
	queue_free()
	if on_done.is_valid():
		on_done.call()


func _release() -> void:
	if is_instance_valid(game) and is_instance_valid(game.audio_3d):
		game.audio_3d.process_mode = _music
	if is_inside_tree():
		get_tree().paused = false


func _exit_tree() -> void:
	# After _finish the game runs again, so this only catches a book torn away.
	if get_tree().paused:
		_release()
