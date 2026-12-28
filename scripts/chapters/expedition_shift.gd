extends RefCounted
## One wage on the captain's hook. Only the signed hire goes into the save.
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const C = preload("res://scripts/chapters/house_court.gd")
const Signs = preload("res://scripts/signs.gd")
const Cast = preload("res://scripts/cast.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const Basin = preload("res://scripts/chapters/expedition_basin.gd")
const FieldSound = preload("res://scripts/physics_sandbox.gd")

const CALL := "expedition_shift"
const CORD := Vector3(-12.4,0,3.35)
const REELS := [Vector3(-18.7,0,5),Vector3(18.7,0,5)]
const LIMIT := 18.
const DESK := Vector3(-8.5, 0, 34.85)
const CREWS := ["sorters", "runners", "clerks"]
const JOBS := {"sorters":"RING RAIN FROM ROOT", "runners":"REEL A FALSE TRAIL", "clerks":"KEEP GOOD NOTES ON DISCORD"}


static func available(game, include_posted := false) -> Array:
	if Remembrance.fact(game, "line") == "":
		return []
	var crews := CREWS.duplicate()
	crews.erase(Remembrance.left_below(game))
	if not include_posted and Remembrance.fact(game, "relay_game") == "played":
		crews.erase("runners")  # Already on the Night Mail.
	return crews


static func build(game, st: Dictionary, rt: Dictionary, rain: Vector3) -> void:
	var m: Dictionary = rt.m
	m.wage_paper = game._material(Color("e2ceaa"))
	var desk := Node3D.new()
	game.level_root.add_child(desk)
	desk.position = DESK
	var crews := available(game)
	# You can go back to VII to play Statue after buying the line. The
	# children leave, but the reel stays rigged and the wage stays spent.
	if st.shift_crew != "" and not st.shift_crew in available(game,true):
		st.shift_crew = ""
	var job := {"desk":desk, "rain":rain, "crews":crews, "cards":{}, "armed":"", "token":null}
	rt.shift = job
	L.box(desk,"pay_counter",Vector3(0,.46,0),Vector3(3.8,.92,.68),m.timber)
	for x in [-1.85,1.85]:
		L.cylinder(desk,"awning_post",Vector3(x,1.22,-.26),.05,2.44,m.timber)
	L.box(desk,"awning",Vector3(0,2.45,-.51),Vector3(4.04,.09,1.52),m.rose,false).rotation.x = .12
	job.title = S.sign_at(desk,Vector3(0,2.24,-.17),"RELAY   •   ONE WAGE",0,.005)
	Signs.board(job.title,0,m,{"chain":.16})
	C._lamp(desk,Vector3(.55,2.04,.64),Color("ffd397"),4.)
	_phone(desk,m)
	if crews.is_empty():
		job.title.text = "FIELD TELEPHONE"
		return
	job.staff = Node3D.new()
	desk.add_child(job.staff)
	# Packed for the south cart. Its fare is the whole of a shift.
	L.box(job.staff,"mail_crate",Vector3(-1.42,1.16,-.04),Vector3(.77,.48,.47),m.timber,false)
	for x in [-1.69,-1.15]:
		L.box(job.staff,"strap",Vector3(x,1.16,-.04),Vector3(.06,.49,.49),m.dark,false)
	Signs.board(S.sign_at(job.staff,Vector3(-1.42,1.17,.28),"SOUTH CART\nFARE   1",0,.0027),0,m,{"hand":"hand","mat":m.iron})
	for i in crews.size():
		var crew: String = crews[i]
		var at := Vector3(card_x(i,crews.size()),.64,.405)
		var card := S.sign_at(desk,at,crew.to_upper(),0,.0034)
		Signs.board(card,0,m,{"hand":"hand","mat":m.iron})
		job.cards[crew] = card
	if st.notes == 3:
		finish(st,rt)
	elif st.shift_crew == "":
		job.token = L.cylinder(desk,"wage",Vector3(.67,1.27,.12),.126,.038,m.brass,false,24)
		job.token.rotation.x = PI/2
		S._ring(job.token,Vector3(0,.022,0),.094,m.sun,.012)
		S._ring(job.token,Vector3(0,0,-.15),.051,m.brass,.012)
	else:
		_employ(st,rt)


static func card_x(i: int, count: int) -> float:
	return (i - (count - 1) * .5) * 1.2


static func _phone(desk: Node3D, m: Dictionary) -> void:
	var p := Vector3(1.24,.92,0)
	L.box(desk,"field_telephone",p+Vector3.UP*.12,Vector3(.66,.24,.47),m.dark,false)
	L.cylinder(desk,"dial",p+Vector3.UP*.25,.18,.035,m.brass,false,20)
	for i in 10:
		L.cylinder(desk,"finger_hole",p+Vector3.UP*.27+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/10)*.128,.025,.01,m.iron)
	for x in [-.28,.28]:
		L.cylinder(desk,"rest",p+Vector3(x,.29,0),.05,.12,m.brass)
		L.cone(desk,"receiver",p+Vector3(x,.41,0),.105,.07,.15,m.iron,16)
	L.cylinder(desk,"handset",p+Vector3.UP*.46,.048,.58,m.dark).rotation.z = PI/2
	L.box(desk,"wage_post",Vector3(.67,1.2,-.1),Vector3(.064,.56,.064),m.iron,false)
	L.box(desk,"wage_hook",Vector3(.67,1.43,.04),Vector3(.035,.035,.34),m.brass,false)


static func _employ(st: Dictionary, rt: Dictionary) -> void:
	var job: Dictionary = rt.shift
	for crew: String in job.cards:
		job.cards[crew].visible = crew == st.shift_crew
	if is_instance_valid(job.token):
		# Payment has already checkpointed. Nothing in the tween can spend it again.
		var wage: Node3D = job.token
		job.token = null
		var slide := wage.create_tween()
		slide.tween_property(wage,"position",Vector3(.38,.96,.18),.2)
		slide.parallel().tween_property(wage,"rotation:x",0.,.2)
		slide.tween_property(wage,"position",Vector3(-.08,.96,.05),.24)
		if st.shift_crew == "clerks":
			slide.tween_interval(1.2)
		slide.tween_property(wage,"position",Vector3(-.29,.96,-.2),.24)
		slide.tween_callback(wage.hide)
	job.tackle = Node3D.new()
	job.desk.get_parent().add_child(job.tackle)
	match st.shift_crew:
		"sorters":
			_return_line(job,rt.m)
		"runners":
			_clothesline(job,rt.m,st)
			if not "runners" in job.crews:
				job.staff.visible = false
				job.title.text = "LINE PAID"
				return
		"clerks":
			var sheet := L.box(job.staff,"correction",Vector3(0,.928,.04),Vector3(.51,.012,.43),rt.m.wage_paper,false)
			var name := S.sign_at(sheet,Vector3(0,.012,.08),"Crewe",0,.0025)
			name.rotation.x = -PI/2
			name.modulate = Color("39251a")
			name.outline_size = 0
			Signs.letter(name,"hand")
			L.cylinder(sheet,"pencil",Vector3(.16,.02,-.1),.014,.32,rt.m.timber,false,6).rotation = Vector3(PI/2,0,1.25)
	var who: String = {"sorters":"marrit","runners":"tam","clerks":"crewe"}[st.shift_crew]
	var operator := Cast.paint(job.staff,who,{"marrit":1.54,"tam":1.5,"crewe":1.8}[who])
	operator.position = Vector3(-.31,0,-.75)
	if who == "crewe":
		Cast.paint(job.staff,"lisk",1.62).position = Vector3(.46,0,-.73)


# The crate is gone when Caelen comes back south. The carter has left
# the counterfoil in the slot where the crew put their name.
const RECEIPTS := {
	"sorters":"SOUTH   •   FIVE SORTERS   •   NO CHARGE FOR THE TROLLEY",
	"runners":"SOUTH   •   THREE RUNNERS   •   SIX BOOTS",
	"clerks":"SOUTH   •   FOUR CLERKS   •   FOUR SEPARATE SIGNATURES",
}


static func finish(st: Dictionary, rt: Dictionary) -> void:
	var job: Dictionary = rt.shift
	if job.crews.is_empty():
		return
	job.armed = ""
	job.staff.visible = false
	if job.has("tackle"):
		job.tackle.visible = false
	if is_instance_valid(job.token):
		job.token.visible = false
	job.title.text = "SHIFT OVER" if st.shift_crew == "" else "SOUTH   •   PAID"
	for crew: String in job.cards:
		job.cards[crew].visible = crew == st.shift_crew
	st.boot_to = st.boot_x


static func _near(p: Vector3) -> bool:
	return absf(p.x)<2.05 and absf(p.y)<1.1 and p.z>0 and p.z<2.25


static func step(game, st: Dictionary, rt: Dictionary, delta: float) -> void:
	if rt.shift.armed != "" and not _near(game.player.position-DESK):
		game.narrative.cancel_group(CALL)
		rt.shift.armed = ""
	if st.notes < 3 and st.shift_crew == "runners" and st.boot_x != st.boot_to:
		_draw(game,rt.shift,st,delta)


static func interact(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	var p: Vector3 = game.player.position-DESK
	if not _near(p):
		return _basin(game,st,rt.shift,use)
	var job: Dictionary = rt.shift
	if job.crews.is_empty():
		return "FIELD TELEPHONE   •   DEAD LINE"
	if st.notes == 3:
		if st.shift_crew == "":
			return "FIELD TELEPHONE   •   SHIFT OVER"
		if use:
			game._sound("page",1.,-17.)
			var receipt: String = RECEIPTS[st.shift_crew] if st.shift_crew in job.crews else "CITY POST   •   ONE BOOT   •   CARRIAGE PAID"
			game._message(receipt,5.)
		return "[ E ] READ THE CARTER'S RECEIPT"
	if st.shift_crew != "":
		return st.shift_crew.to_upper()+"   •   "+JOBS[st.shift_crew]
	var count: int = job.crews.size()
	var i := clampi(roundi((p.x-card_x(0,count))/1.2),0,count-1)
	var crew: String = job.crews[i]
	var confirm: bool = job.armed == crew
	if use:
		if confirm:
			_hire(game,st,rt,crew)
		else:
			job.armed = crew
			_call(game,crew)
			game._sound("key_turn")
			game._message("ONE WAGE   •   STEP ALONG THE COUNTER TO CHANGE CREW" if count>1 else "ONE WAGE   •   ONE CREW",3.)
	return "[ E ] "+("PAY " if confirm else "CALL ")+crew.to_upper()+"   •   "+JOBS[crew]


static func _say(game, who: String, words: String) -> void:
	game.narrative.submit_line({"speaker":who, "line":words, "group_id":CALL,
		"world_origin":DESK+Vector3(1.24,1.38,0), "color":Color("ffda98")})


static func _call(game, crew: String) -> void:
	game.narrative.cancel_group(CALL)
	match crew:
		"sorters":
			_say(game,"MARRIT","Ring Rain yourself the first time. After that, pull the cord by Root.")
			_say(game,"MARRIT","The cord's free. I'm not.")
		"runners":
			_say(game,"TAM","One boot on a washing line. Turn either reel and off it goes.")
			_say(game,"JORY","We want the boot back.")
		"clerks":
			_say(game,"CREWE","One paid position. The clerks have agreed to take it.")
			_say(game,"LISK","You've agreed to take it.")


static func _entry(game, crew: String) -> String:
	match crew:
		"sorters":
			return "I slid the coin across. Marrit bit it. Once I've sounded Rain, the brass pull beside Root will ring it again across the basin."
		"runners":
			return "I slid the coin across. Tam put it in the other boot. A reel at either end of the line runs a lead sole between the east path and the west stairs. The hunters follow it."
	var sheet := " Lisk turned over the sheet." if Remembrance.fact(game,"line") != "all_archive" else " Lisk took a clean sheet and dictated the entry."
	return "I pushed the coin halfway across. It stopped against a fingernail."+sheet+" Crewe signed for the wrong notes. Lisk took her finger off the coin. The good notes stand. The hunters still get help."


static func _hire(game, st: Dictionary, rt: Dictionary, crew: String) -> void:
	if game.hp <= 0 or st.shift_crew != "" or not crew in available(game):
		return
	st.shift_crew = crew
	game._story_event("relay_wage","ONE WAGE",_entry(game,crew))
	game._on_checkpoint_reached("relay_wage","The second column")
	if st.checkpoint_id != "relay_wage":
		game.story_flags.erase("relay_wage")
		game.journal_entries.pop_back()
		st.shift_crew = ""
		return
	rt.shift.armed = ""
	_employ(st,rt)
	if crew == "clerks":
		var fresh := Remembrance.fact(game,"line") == "all_archive"
		_say(game,"LISK","Fresh sheet. Put down ‘Correction held’. Who signs for a wrong note?" if fresh else "Who signs for a wrong note?")
		_say(game,"CREWE","Pass me the pencil.")
	game._message(crew.to_upper()+"   •   "+JOBS[crew],4.)


static func _basin(game, st: Dictionary, job: Dictionary, use: bool) -> String:
	if st.notes == 3 or st.shift_crew == "":
		return ""
	var p: Vector3 = game.player.position
	if st.shift_crew == "sorters" and p.distance_to(CORD) < 1.8:
		if st.notes == 0:
			return "RETURN LINE   •   SOUND RAIN FIRST"
		if use:
			game._sound_at("lever",CORD)
			game._sound_at("bell",job.rain,.85)
			game._sound_at("vo_chime_echo",CORD,.85,-16.)
			Basin.decoy(game,st,game.level_root.get_meta("expedition"),job.rain,"CORD")
		return "[ E ] PULL THE CORD   •   RING RAIN"
	if st.shift_crew == "runners":
		for reel: Vector3 in REELS:
			if p.distance_to(reel) < 1.8:
				var west: bool = st.boot_to > 0
				if use:
					st.boot_to = -LIMIT if west else LIMIT
					job.beat = 0.
					game._sound_at("lever",reel)
				return "[ E ] REEL THE BOOT   •   "+("WEST STAIRS" if west else "EAST PATH")
	return ""


static func _wire(root: Node3D, a: Vector3, b: Vector3, mat: Material) -> void:
	var cord := L.cylinder(root,"wire",(a+b)*.5,.025,a.distance_to(b),mat,false,6)
	cord.quaternion = Quaternion(Vector3.UP,(b-a).normalized())


static func _return_line(job: Dictionary, m: Dictionary) -> void:
	var root: Node3D = job.tackle
	var high := CORD+Vector3.UP*2.28
	L.cylinder(root,"return_post",CORD+Vector3.UP*1.2,.076,2.4,m.timber)
	_wire(root,high,job.rain+Vector3.UP*1.83,m.brass)
	L.box(root,"gallows",high+Vector3.LEFT*.29,Vector3(.72,.09,.09),m.timber,false)
	var pull := high+Vector3.LEFT*.54
	_wire(root,pull,pull+Vector3.DOWN*.88,m.brass)
	S._ring(root,pull+Vector3.DOWN*1.06,.19,m.sun,.036).rotation.x = PI/2
	Signs.board(S.sign_at(root,CORD+Vector3(0,1.88,.14),"RAIN",0,.0045),0,m,{"hand":"hand","mat":m.iron})


static func _clothesline(job: Dictionary, m: Dictionary, st: Dictionary) -> void:
	var root: Node3D = job.tackle
	for reel: Vector3 in REELS:
		L.cylinder(root,"line_post",reel+Vector3.UP*1.35,.088,2.7,m.timber)
		L.cylinder(root,"windlass",reel+Vector3(0,1.16,.16),.21,.27,m.brass).rotation.x = PI/2
		S._ring(root,reel+Vector3(0,1.16,.32),.32,m.sun,.031).rotation.x = PI/2
		L.box(root,"crank",reel+Vector3(0,1.16,.32),Vector3(.65,.07,.06),m.iron,false)
		L.cylinder(root,"grip",reel+Vector3(.29,1.16,.43),.05,.2,m.timber).rotation.x = PI/2
		Signs.board(S.sign_at(root,reel+Vector3(0,1.87,.14),"REEL",0,.005),0,m,{"hand":"hand","mat":m.iron,"both":true})
	_wire(root,REELS[0]+Vector3.UP*2.57,REELS[1]+Vector3.UP*2.57,m.brass)
	var boot := Node3D.new()
	root.add_child(boot)
	st.boot_x = clampf(st.boot_x,-LIMIT,LIMIT)
	st.boot_to = -LIMIT if st.boot_to < 0 else LIMIT
	job.boot = boot
	job.beat = 0.
	boot.position = Vector3(st.boot_x,2.57,REELS[0].z)
	S._ring(boot,Vector3.ZERO,.095,m.sun,.026).rotation.z = PI/2
	_wire(boot,Vector3.ZERO,Vector3.DOWN*1.93,m.brass)
	L.cone(boot,"boot",Vector3.DOWN*2.15,.125,.16,.51,m.timber,12)
	L.cylinder(boot,"cuff",Vector3.DOWN*1.93,.175,.11,m.rose,false,12)
	L.cylinder(boot,"buckle",Vector3.DOWN*2.25,.15,.05,m.brass)
	L.box(boot,"instep",Vector3(-.09,-2.38,0),Vector3(.34,.2,.26),m.timber,false).rotation.z = .21
	L.cone(boot,"toe",Vector3(-.25,-2.41,0),.15,.116,.16,m.timber,12)
	L.box(boot,"lead_sole",Vector3(-.12,-2.5,0),Vector3(.5,.07,.295),m.iron,false)
	L.cylinder(boot,"toe_cap",Vector3(-.25,-2.5,0),.154,.07,m.iron,false,12)
	L.box(boot,"heel",Vector3(.043,-2.55,0),Vector3(.167,.04,.29),m.iron,false)


static func _draw(game, job: Dictionary, st: Dictionary, delta: float) -> void:
	st.boot_x = move_toward(st.boot_x,st.boot_to,delta*4.8)
	job.boot.position.x = st.boot_x
	job.beat -= delta
	if job.beat <= 0. or st.boot_x == st.boot_to:
		job.beat = .43
		var at: Vector3 = job.boot.position - Vector3.UP*2.57
		game._sound_at("step",at,.75)
		FieldSound.emit_noise(game.noise_events,at,24.,2.8)
	job.boot.rotation.z = sin(PI*job.beat/.43)*.31*signf(st.boot_to-st.boot_x)
