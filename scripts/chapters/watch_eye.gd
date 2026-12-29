extends RefCounted

## Chapter XV — Through a rented eye (scripts/chapters/watch_eye.gd).
##
## Two street eyes carry a lamplighter's brass sighting tube at chest height:
##   * Toll Street Square: mounted on the east lamp standard at (4.25, 0, 6.0),
##     beside the main path north of the Cordon.
##   * Curfew Arsenal: mounted just inside the west door at (13.6, 0, 4.2),
##     clear of the yard patrol, overlooking the listener, boiler and gantry.
##
## Key route (ch14_flesh.core_choice == "key"):
##   Holding E switches cleanly to that eye's single Camera3D (~5 m up) while
##   Caelen stands still. Mouse turns the gimbal slowly within a limited cone
##   (±60° yaw, 35°+ down from neutral so he can look straight down at his own
##   empty spot). A cold, softly rounded lens overlay (honouring reduced_effects)
##   and clipped Watch ledger tags mark visible people and enemies — never Caelen,
##   never unmet names, never private Hesk names, and never people who have left.
##   On heart_choice == "caelen", Ilse stands visible beside his empty spot
##   tagged "UNLISTED  •  ALONE" and speaks one short teasing line once.
##   First use records one short journal entry in Caelen's voice.
##
## Blind route (core_choice != "key"):
##   Each eye is shuttered in tin and its eyepiece is capped with soldered tin:
##   one prompt, one dry message, nothing else.
##
## Any interrupt (releasing E, being hit, dying, pause/map/journal, transition,
## reload or moving away) restores Caelen's own camera and viewmodel at once.

const Controls = preload("res://scripts/controls.gd")
const Cloth = preload("res://scripts/cloth.gd")
const L = preload("res://scripts/level_builder.gd")
const Cast = preload("res://scripts/cast.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")

const CHAPTER := "ch15_watch"
const META_KEY := &"watch_eye"
const GROUP := "watch_eye"

const PROMPT_KEY := "[ E ] HOLD   •   LOOK THROUGH THE EYE"
const PROMPT_BLIND := "[ E ] TRY THE EYEPIECE"
const MSG_BLIND := "TIN CAP SOLDERED OVER THE GLASS  •  NOTHING TO SEE"

const JOURNAL_ID := "watch_rented_eye"
const JOURNAL_TITLE := "THROUGH A RENTED EYE"
const JOURNAL_BODY := "I looked down through a street eye at the place where I was standing. There was a brass tube, a lamp, and some wet stones. I waved."

const ILSE_LINE := "It's staring right at me, Caelen. You'd think I was the one on the posters."
const ILSE_COL := Color("e6d5ff")
const ILSE_TAG := "UNLISTED  •  ALONE"

const REACH := 1.85
const LEAVE_DIST := 2.65
const MAX_DY := 1.8
const EYE_FOV := 66.0
const EYE_FAR := 160.0

# Cone limits: ±60 deg yaw, neutral pitch -33 deg, down to -72 deg (straight down at post), up to +4 deg.
const YAW_LIMIT := deg_to_rad(60.0)
const REST_PITCH := deg_to_rad(-33.0)
const PITCH_MIN := deg_to_rad(-72.0)
const PITCH_MAX := deg_to_rad(4.0)
const TURN_WEIGHT := 5.4
const MOUSE_YAW := 0.0017
const MOUSE_PITCH := 0.0015
const TAG_RANGE := 38.0
const MAX_TAGS := 16

const SITES := {
	"square": {
		"post": Vector3(4.25, 0.0, 6.0),
		"existing_post": true,
		"eye_offset": Vector3(-0.34, 5.28, -0.40),
		"tube_offset": Vector3(-0.35, 1.38, -0.44),
		"stand": Vector3(3.45, 0.0, 4.85),
		"ilse_pos": Vector3(2.15, 0.0, 4.45),
		"base_yaw": 0.240,
		"label": "WATCH OPTIC  •  TOLL STREET",
		"tube_yaw": 0.65,
	},
	"arsenal": {
		"post": Vector3(17.9, 0.0, 4.2),
		"existing_post": false,
		"eye_offset": Vector3(0.42, 4.72, -0.15),
		"tube_offset": Vector3(0.46, 1.38, -0.18),
		"stand": Vector3(19.0, 0.0, 3.7),
		"ilse_pos": Vector3(19.45, 0.0, 5.05),
		"base_yaw": -1.240,
		"label": "WATCH OPTIC  •  ARSENAL YARD",
		"tube_yaw": -1.22,
	},
}

# Hidden rooftop detail in Toll Street Square: tucked on the north half of the Night Ferry
# awning deck behind its dark coping lip (y = 3.72..4.13, z = -9.6..-6.8), geometrically
# occluded from every street-level vantage and unobstructed from the Square eye.
const ROOF_DETAIL_POS := Vector3(-10.55, 3.72, -8.35)

const LENS_SHADER_CODE := """shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float warp_amount : hint_range(0.0, 0.15) = 0.075;
uniform float cold_amount : hint_range(0.0, 1.0) = 0.44;
uniform float vignette_amount : hint_range(0.0, 1.0) = 0.84;

void fragment() {
	vec2 d = SCREEN_UV - vec2(0.5);
	// Inward-safe mild barrel curve: stays strictly inside [0.002, 0.998] so edges never smear.
	float d2 = dot(d, d);
	float scale = mix(1.0, 0.955 + warp_amount * d2 * 1.10, step(0.001, warp_amount));
	vec2 uv = clamp(vec2(0.5) + d * scale, vec2(0.002), vec2(0.998));
	vec3 col = textureLod(screen_texture, uv, 0.0).rgb;

	// Cold rented-optic tint: desaturate slightly and pull toward pale slate-blue.
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 cold = mix(col, vec3(luma) * vec3(0.80, 0.94, 1.08), 0.72);
	col = mix(col, cold, cold_amount);

	// Softly rounded optical lens bezel darkening at the corners + subtle glass rim sheen.
	float er = length(d * vec2(1.04, 1.14));
	float vig = smoothstep(0.42, 0.74, er) * vignette_amount;
	col *= (1.0 - vig);
	float rim = smoothstep(0.51, 0.535, er) * (1.0 - smoothstep(0.535, 0.565, er));
	col += vec3(0.42, 0.58, 0.70) * rim * (0.09 * vignette_amount);
	COLOR = vec4(col, 1.0);
}
"""

static var _lens_shader: Shader


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"eye_seen": false,
		"eye_ilse_spoke": false,
	}


static func normalize(st: Dictionary) -> void:
	for key: String in ["eye_seen", "eye_ilse_spoke"]:
		var raw: Variant = st.get(key, false)
		st[key] = bool(raw) if (raw is bool or raw is int or raw is float) else false


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	var rt: Dictionary = game.level_root.get_meta(META_KEY)
	return rt if is_instance_valid(rt.get("holder")) else {}


static func is_key_route(game) -> bool:
	return Remembrance.fact(game, "core") == "key"


static func active(game) -> bool:
	var rt := runtime(game)
	return not rt.is_empty() and bool(rt.get("looking", false))


static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	normalize(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
		root.remove_meta(META_KEY)

	var holder := Node3D.new()
	holder.name = "WatchEye"
	root.add_child(holder)

	var key_mode := is_key_route(game)
	var rt := {
		"holder": holder,
		"key_mode": key_mode,
		"sites": {},
		"looking": false,
		"active_id": "",
		"target_yaw": 0.0,
		"target_pitch": REST_PITCH,
		"cur_yaw": 0.0,
		"cur_pitch": REST_PITCH,
		"sound_cd": 0.0,
		"eye_layer": null,
		"lens_rect": null,
		"lens_mat": null,
		"header_lbl": null,
		"footer_lbl": null,
		"tag_pool": [],
		"visible_tags": [],
	}
	root.set_meta(META_KEY, rt)

	# Belt-and-suspenders safety if level_root is ever freed while looking.
	holder.tree_exiting.connect(func() -> void:
		if is_instance_valid(game):
			var cam: Variant = game.get("camera")
			if is_instance_valid(cam):
				(cam as Camera3D).current = true
			var wh: Variant = game.get("weapon_holder")
			if is_instance_valid(wh):
				(wh as Node3D).visible = true
	)

	var mats := _make_mats(game)
	for site_id: String in SITES:
		rt.sites[site_id] = _build_site(game, holder, site_id, SITES[site_id], key_mode, mats)
	_build_square_roof_detail(game, holder, mats)
	_build_overlay(holder, rt)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	normalize(st)
	if str(game.chapter_id) != CHAPTER:
		release(game)
		return
	var dt := clampf(delta, 0.0, 0.1)
	rt.sound_cd = maxf(0.0, float(rt.sound_cd) - dt)

	if not bool(rt.looking):
		return

	# Check EVERY exit condition defensively every step.
	var site: Dictionary = rt.sites.get(str(rt.active_id), {})
	var p := _player_pos(game)
	var transitioning: bool = is_instance_valid(game.get("story_director")) and bool(game.story_director.is_transitioning())
	if site.is_empty() or not bool(rt.key_mode) or int(game.hp) <= 0 or _ui_paused(game) \
			or transitioning or not bool(game.get("unpick_held")) \
			or _flat(p, site.tube_world) > LEAVE_DIST or absf(p.y - float((site.post as Vector3).y)) > MAX_DY:
		release(game)
		return

	# Keep Caelen completely still while looking through the eye.
	if is_instance_valid(game.player):
		game.player.velocity.x = 0.0
		game.player.velocity.z = 0.0

	# Weighted gimbal turning (snaps immediately under reduced_motion).
	if _reduced_motion(game):
		rt.cur_yaw = float(rt.target_yaw)
		rt.cur_pitch = float(rt.target_pitch)
	else:
		var k := 1.0 - exp(-dt * TURN_WEIGHT)
		rt.cur_yaw = lerpf(float(rt.cur_yaw), float(rt.target_yaw), k)
		rt.cur_pitch = lerpf(float(rt.cur_pitch), float(rt.target_pitch), k)

	_apply_eye_pose(rt, site)
	_sync_lens(game, rt)
	_update_tags(game, st, rt, site)

	# On heart_choice == "caelen", queue Ilse's one short teasing line once when quiet.
	if not bool(st.eye_ilse_spoke) and Remembrance.fact(game, "heart") == "caelen" and _can_speak(game):
		st.eye_ilse_spoke = true
		_say_ilse(game, site.ilse_pos)


static func steer(game, delta_screen: Vector2) -> bool:
	var rt := runtime(game)
	if rt.is_empty() or not bool(rt.looking):
		return false
	rt.target_yaw = clampf(float(rt.target_yaw) - delta_screen.x * MOUSE_YAW, -YAW_LIMIT, YAW_LIMIT)
	rt.target_pitch = clampf(float(rt.target_pitch) - delta_screen.y * MOUSE_PITCH, PITCH_MIN, PITCH_MAX)
	return true


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return ""
	if int(game.hp) <= 0 or _ui_paused(game):
		return ""
	var site_id := _nearby_site(game, rt)
	if site_id.is_empty():
		return ""
	if not bool(rt.key_mode):
		if use and float(rt.sound_cd) <= 0.0:
			rt.sound_cd = 0.25
			var s: Dictionary = rt.sites[site_id]
			game._sound_at("hit", s.tube_world, 1.35)
			game._message(MSG_BLIND, 3.2)
		return PROMPT_BLIND
	if bool(rt.looking):
		return PROMPT_KEY
	if use:
		_enter_eye(game, rt, site_id)
	return PROMPT_KEY


static func release(game) -> void:
	if game == null or not is_instance_valid(game):
		return
	var rt := runtime(game)
	var was_looking := not rt.is_empty() and bool(rt.get("looking", false))
	if not rt.is_empty():
		rt.looking = false
		rt.active_id = ""
		(rt.visible_tags as Array).clear()
		for site: Dictionary in (rt.sites as Dictionary).values():
			var cam: Camera3D = site.get("cam")
			if is_instance_valid(cam):
				cam.current = false
			var ilse: Node3D = site.get("ilse_node")
			if is_instance_valid(ilse):
				ilse.visible = false
		var layer: CanvasLayer = rt.get("eye_layer")
		if is_instance_valid(layer):
			layer.visible = false
		for card: Control in rt.get("tag_pool", []):
			if is_instance_valid(card):
				card.visible = false
		if was_looking and float(rt.sound_cd) <= 0.0 and int(game.hp) > 0:
			rt.sound_cd = 0.14
			game._sound("key_turn", 0.86)
	# Always restore player's own camera & viewmodel when leaving eye view (or if camera wasn't current).
	if was_looking or (is_instance_valid(game.get("camera")) and not (game.camera as Camera3D).current):
		var cam: Variant = game.get("camera")
		if is_instance_valid(cam):
			(cam as Camera3D).current = true
		var wh: Variant = game.get("weapon_holder")
		if is_instance_valid(wh):
			(wh as Node3D).visible = true


# =============================================================================
# Enter eye & camera posing
# =============================================================================

static func _enter_eye(game, rt: Dictionary, site_id: String) -> void:
	if bool(rt.looking) or not bool(rt.key_mode):
		return
	if int(game.hp) <= 0 or _ui_paused(game):
		return
	if is_instance_valid(game.get("story_director")) and bool(game.story_director.is_transitioning()):
		return
	var site: Dictionary = rt.sites.get(site_id, {})
	if site.is_empty():
		return
	var cam: Camera3D = site.get("cam")
	if not is_instance_valid(cam):
		return
	cam.fov = EYE_FOV * _fov_scale(game)

	var st: Dictionary = game._state()
	normalize(st)
	rt.looking = true
	rt.active_id = site_id
	rt.target_yaw = 0.0
	rt.target_pitch = REST_PITCH
	rt.cur_yaw = 0.0
	rt.cur_pitch = REST_PITCH
	if is_instance_valid(game.player):
		game.player.velocity = Vector3.ZERO

	# Hide Caelen's viewmodel so no weapon, lantern or sleeve appears in the eye's view.
	var wh: Variant = game.get("weapon_holder")
	if is_instance_valid(wh):
		(wh as Node3D).visible = false
	var pcam: Variant = game.get("camera")
	if is_instance_valid(pcam):
		(pcam as Camera3D).current = false
	cam.current = true

	# Show Ilse beside his empty spot ONLY on heart_choice == "caelen".
	var show_ilse := Remembrance.fact(game, "heart") == "caelen"
	var ilse_node: Node3D = site.get("ilse_node")
	if is_instance_valid(ilse_node):
		ilse_node.visible = show_ilse

	var layer: CanvasLayer = rt.get("eye_layer")
	if is_instance_valid(layer):
		layer.visible = true
	var h_lbl: Label = rt.get("header_lbl")
	if is_instance_valid(h_lbl):
		h_lbl.text = str(site.label)

	_apply_eye_pose(rt, site)
	_sync_lens(game, rt)
	_update_tags(game, st, rt, site)

	if float(rt.sound_cd) <= 0.0:
		rt.sound_cd = 0.14
		game._sound_at("key_turn", site.tube_world, 1.18)

	# First use only: record Caelen's journal entry silently.
	if not bool(st.eye_seen):
		st.eye_seen = true
		game._story_event(JOURNAL_ID, JOURNAL_TITLE, JOURNAL_BODY, "")

	if not bool(st.eye_ilse_spoke) and show_ilse and _can_speak(game):
		st.eye_ilse_spoke = true
		_say_ilse(game, site.ilse_pos)


static func _apply_eye_pose(rt: Dictionary, site: Dictionary) -> void:
	var yaw_n: Node3D = site.get("yaw_node")
	var pitch_n: Node3D = site.get("pitch_node")
	if is_instance_valid(yaw_n):
		yaw_n.rotation.y = float(site.base_yaw) + float(rt.cur_yaw)
	if is_instance_valid(pitch_n):
		pitch_n.rotation.x = float(rt.cur_pitch)


static func _sync_lens(game, rt: Dictionary) -> void:
	if is_instance_valid(rt.footer_lbl):
		rt.footer_lbl.text = "LEFT STICK TURN   •   RELEASE X TO STEP BACK" if Controls.last_device == "pad" else Controls.format_text("MOUSE TURN   •   RELEASE [ E ] TO STEP BACK", game.settings)
	var lmat: ShaderMaterial = rt.get("lens_mat")
	if not is_instance_valid(lmat):
		return
	var r_fx := _reduced_effects(game)
	lmat.set_shader_parameter("warp_amount", 0.0 if r_fx else 0.075)
	lmat.set_shader_parameter("cold_amount", 0.24 if r_fx else 0.44)
	lmat.set_shader_parameter("vignette_amount", 0.42 if r_fx else 0.84)


# =============================================================================
# Clipped Watch ledger tags (live people & enemies; never Caelen, never unmet)
# =============================================================================

static func _update_tags(game, st: Dictionary, rt: Dictionary, site: Dictionary) -> void:
	var cam: Camera3D = site.get("cam")
	var pool: Array = rt.get("tag_pool", [])
	var out: Array = rt.visible_tags
	out.clear()
	for card: Control in pool:
		if is_instance_valid(card):
			card.visible = false
	if not is_instance_valid(cam) or not cam.is_inside_tree():
		return

	var vp := cam.get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	var origin := cam.global_position
	var world3d: World3D = cam.get_world_3d()
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state if world3d != null else null
	var candidates := _collect_subjects(game, st, site)

	var projected: Array[Dictionary] = []
	for entry: Dictionary in candidates:
		var pos: Vector3 = entry.pos
		var label_pos: Vector3 = entry.label_pos
		var dist := origin.distance_to(pos)
		if dist > TAG_RANGE or dist < 0.4:
			continue
		if cam.is_position_behind(label_pos):
			continue
		if space != null and not _los(space, origin, pos):
			continue
		var screen := cam.unproject_position(label_pos)
		if screen.x < 16.0 or screen.x > vp_size.x - 16.0 or screen.y < 16.0 or screen.y > vp_size.y - 16.0:
			continue
		projected.append({"text": str(entry.text), "pos": pos, "screen": screen})

	# Sort top-to-bottom so nearby tags stack cleanly without overlapping each other.
	projected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ay := float((a.screen as Vector2).y)
		var by := float((b.screen as Vector2).y)
		return ay < by if not is_equal_approx(ay, by) else float((a.screen as Vector2).x) < float((b.screen as Vector2).x)
	)

	var placed: Array[Rect2] = []
	var used := 0
	for item: Dictionary in projected:
		if used >= pool.size():
			break
		var text: String = str(item.text)
		var screen: Vector2 = item.screen
		var card: PanelContainer = pool[used]
		var lbl: Label = card.get_meta("lbl")
		lbl.text = text
		card.reset_size()
		var sz := card.get_combined_minimum_size()
		var cx := clampf(screen.x - sz.x * 0.5, 10.0, maxf(10.0, vp_size.x - sz.x - 10.0))
		var cy := clampf(screen.y - sz.y - 8.0, 48.0, maxf(48.0, vp_size.y - sz.y - 44.0))
		var rect := Rect2(Vector2(cx, cy), sz)
		for _pass in 6:
			var bumped := false
			for other: Rect2 in placed:
				if rect.grow(3.0).intersects(other):
					var up_y := other.position.y - sz.y - 5.0
					if up_y >= 48.0:
						rect.position.y = up_y
					else:
						rect.position.y = minf(other.end.y + 5.0, maxf(48.0, vp_size.y - sz.y - 44.0))
					bumped = true
			if not bumped:
				break
		placed.append(rect)
		card.position = rect.position
		card.visible = true
		out.append({"text": text, "world": item.pos, "screen": rect.position})
		used += 1


static func _collect_subjects(game, st: Dictionary, site: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var root: Node3D = game.level_root
	if not is_instance_valid(root):
		return list

	# 1. Ilse (heart_choice == "caelen" only — standing beside Caelen's empty spot).
	var ilse_node: Node3D = site.get("ilse_node")
	if is_instance_valid(ilse_node) and ilse_node.is_visible_in_tree():
		var ip := ilse_node.global_position
		list.append({
			"pos": ip + Vector3.UP * 1.1,
			"label_pos": ip + Vector3.UP * 1.92,
			"text": ILSE_TAG,
		})

	# 2. Dobbin & Pike (watch_bet — disappear after st.verdict_done; unnamed until met).
	if root.has_meta("watch_bet"):
		var bet_rt: Dictionary = root.get_meta("watch_bet")
		var people: Array = bet_rt.get("people", [])
		var known := str(st.get("bet", "")) in ["heard", "settled"]
		for i in people.size():
			var body: Variant = people[i]
			if not (body is Node3D) or not is_instance_valid(body) or not (body as Node3D).is_visible_in_tree():
				continue
			var bp := (body as Node3D).global_position
			var who := ("DOBBIN" if i == 0 else "PIKE") if known else ("WATCHMAN" if i == 0 else "PATROLMAN")
			list.append({
				"pos": bp + Vector3.UP * 1.1,
				"label_pos": bp + Vector3.UP * 2.08,
				"text": "%s  •  ON BREAK" % who,
			})

	# 3. Maren Holme (watch_account — disappears after st.verdict_done; unnamed until spoken to).
	if root.has_meta(&"watch_account"):
		var acc_rt: Dictionary = root.get_meta(&"watch_account")
		var wnode: Variant = acc_rt.get("witness_root")
		if wnode is Node3D and is_instance_valid(wnode) and (wnode as Node3D).is_visible_in_tree():
			var wp := (wnode as Node3D).global_position
			var mname := "MAREN HOLME" if bool(st.get("early_witness", false)) else "NEIGHBOUR"
			list.append({
				"pos": wp + Vector3.UP * 1.1,
				"label_pos": wp + Vector3.UP * 1.98,
				"text": "%s  •  CURFEW" % mname,
			})

	# 4. Square guard, Bookbinder & travellers, fleeing Ward witnesses (watch_square / watch_windows).
	if root.has_meta("watch_square"):
		var sq_rt: Dictionary = root.get_meta("watch_square")
		var guard: Variant = sq_rt.get("guard")
		if guard is Node3D and is_instance_valid(guard) and (guard as Node3D).is_visible_in_tree():
			var gp := (guard as Node3D).global_position
			var gstate := "INJURED" if bool(st.get("toll_met", false)) else "POSTED"
			list.append({
				"pos": gp + Vector3.UP * 1.1,
				"label_pos": gp + Vector3.UP * 2.05,
				"text": "GATE GUARD  •  %s" % gstate,
			})
		var seen_win := bool(st.get("windows_seen", false))
		var safe_win := bool(st.get("windows_safe", false))
		var crossing := bool(st.get("windows_crossing", false)) and not safe_win
		var walkers: Array = [] if safe_win else sq_rt.get("walkers", [])
		for i in walkers.size():
			var w: Dictionary = walkers[i]
			var body: Variant = w.get("body")
			if not (body is Node3D) or not is_instance_valid(body) or not (body as Node3D).is_visible_in_tree():
				continue
			var wp := (body as Node3D).global_position
			var role := ""
			if i == 0:
				role = "BOOKBINDER" if seen_win else "CITIZEN"
			elif i == 1:
				role = "PASSENGER" if seen_win else "CITIZEN"
			else:
				role = "CHILD"
			var state_s := "CROSSING" if crossing else ("WAITING" if seen_win else "AWNING")
			list.append({
				"pos": wp + Vector3.UP * 1.0,
				"label_pos": wp + Vector3.UP * (1.65 if i == 2 else 1.98),
				"text": "%s  •  %s" % [role, state_s],
			})
		for w: Variant in sq_rt.get("witnesses", []):
			if not (w is Dictionary):
				continue
			var body: Variant = (w as Dictionary).get("body")
			if not (body is Node3D) or not is_instance_valid(body) or not (body as Node3D).is_visible_in_tree():
				continue
			var wp := (body as Node3D).global_position
			list.append({
				"pos": wp + Vector3.UP * 1.0,
				"label_pos": wp + Vector3.UP * 1.95,
				"text": "NEIGHBOUR  •  IN STREET",
			})

	# 5. Live enemies (especially the Curfew Arsenal listener and depot armour).
	var enemies: Variant = game.get("enemies")
	if enemies is Array:
		for entry: Variant in (enemies as Array):
			if not (entry is CharacterBody3D) or not is_instance_valid(entry):
				continue
			var e := entry as CharacterBody3D
			if e.is_queued_for_deletion() or not e.is_visible_in_tree():
				continue
			if bool(e.get_meta("dormant", false)) or int(e.get_meta("hp", 1)) <= 0:
				continue
			var ep := e.global_position
			var eid := str(e.get_meta("id", ""))
			list.append({
				"pos": ep + Vector3.UP * 1.15,
				"label_pos": ep + Vector3.UP * 2.18,
				"text": _enemy_tag(e, eid),
			})

	return list


static func _enemy_tag(e: CharacterBody3D, eid: String) -> String:
	var striking := float(e.get_meta("windup", 0.0)) > 0.0 or float(e.get_meta("rush_timer", 0.0)) > 0.0
	var tracking := float(e.get_meta("sensed_time", 0.0)) > 0.0 or bool(e.get_meta("squad_alerted", false))
	var searching := float(e.get_meta("search_time", 0.0)) > 0.0
	var speed := Vector2(e.velocity.x, e.velocity.z).length()
	if eid == "arsenal_listener":
		if striking:
			return "LISTENER  •  STRIKING"
		if tracking:
			return "LISTENER  •  TRACKING"
		if searching:
			return "LISTENER  •  SEARCHING"
		return "LISTENER  •  PATROL" if speed > 0.35 else "LISTENER  •  LISTENING"
	if eid == "arsenal_enforcer":
		if striking or tracking:
			return "ARMOUR  •  ENGAGED"
		return "ARMOUR  •  AT DOOR"
	if striking or tracking:
		return "WATCH  •  ALERT"
	if searching:
		return "WATCH  •  SEARCHING"
	return "WATCH  •  PATROL"


static func _los(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var dir := to - from
	var dist := dir.length()
	if dist < 0.25:
		return true
	var n := dir / dist
	var q := PhysicsRayQueryParameters3D.create(from + n * 0.25, to - n * 0.20, L.LAYER_WORLD)
	return space.intersect_ray(q).is_empty()


# =============================================================================
# Builders — street eye housing, tin cap, sighting tube, rooftop detail, HUD
# =============================================================================

static func _build_site(game, holder: Node3D, site_id: String, spec: Dictionary, key_mode: bool, m: Dictionary) -> Dictionary:
	var post: Vector3 = spec.post
	var eye_pos: Vector3 = post + (spec.eye_offset as Vector3)
	var tube_world: Vector3 = post + (spec.tube_offset as Vector3)
	var site_root := Node3D.new()
	site_root.name = "StreetEye_" + site_id
	holder.add_child(site_root)

	# Build a matching iron lamp-post in the Curfew Arsenal (Square reuses the existing standard).
	var crown_top := 4.32
	if not bool(spec.existing_post):
		crown_top = 3.92
		L.cylinder(site_root, "eye_post_shaft", post + Vector3.UP * 1.65, 0.094, 3.3, m.iron, true, 10)
		L.cylinder(site_root, "eye_post_base", post + Vector3.UP * 0.25, 0.20, 0.50, m.iron, false, 8)
		for h: float in [0.30, 2.98, 3.84]:
			L.cylinder(site_root, "eye_post_crown", post + Vector3.UP * h, 0.30, 0.16, m.brass, false, 8)
		L.cylinder(site_root, "eye_post_gas", post + Vector3.UP * 3.41, 0.22, 0.72, m.gas, false, 8)
		var lmp := OmniLight3D.new()
		lmp.position = post + Vector3.UP * 3.40
		lmp.light_color = Color("ffbd78")
		lmp.light_energy = 1.9
		lmp.omni_range = 7.5
		lmp.shadow_enabled = false
		site_root.add_child(lmp)

	# Upper mounting neck & gimbal bracket carrying the rented eye (~4.6–5.3 m up).
	var neck_top := float((spec.eye_offset as Vector3).y) - 0.04
	var neck_bot := crown_top
	L.cylinder(site_root, "eye_neck", post + Vector3.UP * ((neck_top + neck_bot) * 0.5), 0.068, neck_top - neck_bot, m.iron, false, 8)
	var arm_from := post + Vector3.UP * neck_top
	var arm_dir := eye_pos - arm_from
	if arm_dir.length() > 0.02:
		var arm := L.cylinder(site_root, "eye_arm", (arm_from + eye_pos) * 0.5, 0.045, arm_dir.length(), m.brass, false, 8)
		arm.quaternion = Quaternion(Vector3.UP, arm_dir.normalized())

	# Gimbal pivot + eye Camera3D (single active camera at a time; never a SubViewport).
	var yaw_node := Node3D.new()
	yaw_node.name = "eye_yaw"
	yaw_node.position = eye_pos
	yaw_node.rotation.y = float(spec.base_yaw)
	site_root.add_child(yaw_node)

	var pitch_node := Node3D.new()
	pitch_node.name = "eye_pitch"
	pitch_node.rotation.x = REST_PITCH
	yaw_node.add_child(pitch_node)

	# Eye housing (visual only, positioned behind the camera near plane so it never occludes the lens).
	var housing := Node3D.new()
	housing.name = "eye_housing"
	housing.position = Vector3(0.0, 0.0, 0.14)
	pitch_node.add_child(housing)
	S._ring(housing, Vector3(0.0, 0.0, -0.02), 0.21, m.brass, 0.028).rotation.x = PI * 0.5
	var globe := MeshInstance3D.new()
	globe.name = "eye_globe"
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	globe.mesh = sm
	globe.material_override = m.sclera if key_mode else m.tin
	housing.add_child(globe)
	if key_mode:
		var iris := MeshInstance3D.new()
		iris.name = "eye_iris"
		var im := SphereMesh.new()
		im.radius = 0.085
		im.height = 0.17
		iris.mesh = im
		iris.material_override = m.iris
		iris.position = Vector3(0.0, 0.0, -0.13)
		housing.add_child(iris)
		var elight := OmniLight3D.new()
		elight.position = Vector3(0.0, -0.05, -0.35)
		elight.light_color = Color("84d4ff")
		elight.light_energy = 0.85
		elight.omni_range = 3.5
		elight.shadow_enabled = false
		housing.add_child(elight)
	else:
		# Riveted tin shutter hood over the blinded upper eye.
		L.box(housing, "eye_tin_shutter", Vector3(0.0, 0.0, -0.04), Vector3(0.40, 0.40, 0.40), m.tin, false)

	var cam := Camera3D.new()
	cam.name = "eye_cam_" + site_id
	cam.fov = EYE_FOV * _fov_scale(game)
	cam.far = EYE_FAR
	cam.near = 0.08
	cam.current = false
	pitch_node.add_child(cam)

	# Chest-height brass lamplighter's sighting tube running down the post shaft.
	var pipe_top := Vector3(eye_pos.x * 0.5 + post.x * 0.5, float((spec.eye_offset as Vector3).y) - 0.16, eye_pos.z * 0.5 + post.z * 0.5)
	var pipe_bot := Vector3(pipe_top.x, 1.38, pipe_top.z)
	L.cylinder(site_root, "sight_pipe", (pipe_top + pipe_bot) * 0.5, 0.028, pipe_top.y - pipe_bot.y, m.brass, false, 8)
	for clamp_y: float in [1.8, 2.9, 4.0]:
		var cp := Vector3(post.x, clamp_y, post.z)
		var pp := Vector3(pipe_top.x, clamp_y, pipe_top.z)
		var cd := pp - cp
		var strap := L.cylinder(site_root, "pipe_clamp", (cp + pp) * 0.5, 0.022, cd.length() + 0.06, m.iron, false, 6)
		strap.quaternion = Quaternion(Vector3.UP, cd.normalized())

	# Flared brass eyepiece elbow at chest height (y = 1.38 m) — capped in soldered tin on blind route.
	var elbow_dir := tube_world - pipe_bot
	var elbow := L.cylinder(site_root, "eyepiece_elbow", (pipe_bot + tube_world) * 0.5, 0.032, elbow_dir.length(), m.brass, false, 8)
	elbow.quaternion = Quaternion(Vector3.UP, elbow_dir.normalized())

	var cup := Node3D.new()
	cup.name = "eyepiece_cup"
	cup.position = tube_world
	cup.rotation.y = float(spec.tube_yaw)
	site_root.add_child(cup)
	var flare := L.cone(cup, "eyepiece_flare", Vector3.ZERO, 0.058, 0.030, 0.11, m.brass, 12)
	flare.rotation.x = PI * 0.5
	S._ring(cup, Vector3(0.0, 0.0, -0.058), 0.060, m.brass, 0.013).rotation.x = PI * 0.5
	if key_mode:
		# Recessed glossy blue-tinted optical glass sitting clearly visible at the mouth of the brass cup.
		var rim_dark := L.cylinder(cup, "eyepiece_recess", Vector3(0.0, 0.0, -0.056), 0.052, 0.008, m.dark, false, 12)
		rim_dark.rotation.x = PI * 0.5
		var lens_disk := L.cylinder(cup, "eyepiece_glass", Vector3(0.0, 0.0, -0.058), 0.044, 0.008, m.lens_glass, false, 12)
		lens_disk.rotation.x = PI * 0.5
		var cup_light := OmniLight3D.new()
		cup_light.position = Vector3(0.0, 0.12, -0.22)
		cup_light.light_color = Color("9cdbff")
		cup_light.light_energy = 0.55
		cup_light.omni_range = 2.0
		cup_light.shadow_enabled = false
		cup.add_child(cup_light)
	else:
		# Soldered tin cap clamped right over the brass eyepiece, with lead-solder seam & beads.
		var tin_cap := L.cylinder(cup, "eyepiece_tin_cap", Vector3(0.0, 0.0, -0.064), 0.068, 0.044, m.tin, false, 12)
		tin_cap.rotation.x = PI * 0.5
		S._ring(cup, Vector3(0.0, 0.0, -0.046), 0.071, m.solder, 0.014).rotation.x = PI * 0.5
		for a: float in [0.4, 2.3, 4.4]:
			var bead := MeshInstance3D.new()
			bead.name = "solder_bead"
			var bm := SphereMesh.new()
			bm.radius = 0.013
			bm.height = 0.026
			bead.mesh = bm
			bead.material_override = m.solder
			bead.position = Vector3(cos(a) * 0.067, sin(a) * 0.067, -0.048)
			cup.add_child(bead)
		var warm_cap_light := OmniLight3D.new()
		warm_cap_light.position = Vector3(0.0, 0.12, -0.24)
		warm_cap_light.light_color = Color("ffd099")
		warm_cap_light.light_energy = 0.45
		warm_cap_light.omni_range = 1.8
		warm_cap_light.shadow_enabled = false
		cup.add_child(warm_cap_light)

	# Painted Ilse sprite (shown ONLY while looking through the eye on heart_choice == "caelen").
	var ilse_node := Node3D.new()
	ilse_node.name = "eye_ilse_" + site_id
	ilse_node.position = spec.ilse_pos
	ilse_node.visible = false
	site_root.add_child(ilse_node)
	Cast.paint(ilse_node, "ilse_whole", 1.74)

	return {
		"id": site_id,
		"post": post,
		"eye_pos": eye_pos,
		"tube_world": tube_world,
		"stand": spec.stand,
		"ilse_pos": spec.ilse_pos,
		"base_yaw": float(spec.base_yaw),
		"label": str(spec.label),
		"root": site_root,
		"yaw_node": yaw_node,
		"pitch_node": pitch_node,
		"cam": cam,
		"cup": cup,
		"ilse_node": ilse_node,
	}


## One quiet rooftop detail on top of the Night Ferry awning (invisible from street level,
## visible by turning the Square eye left and up): an abandoned lamplighter's perch with a
## folded ochre coat, coiled rope, two green bottles, an ember-low hooded brass lantern and
## a low chalk mark tucked behind the awning's coping lip on the north half (clear of the
## LAMPLIGHTERS sign). Non-collectible.
static func _build_square_roof_detail(game, holder: Node3D, m: Dictionary) -> void:
	var roof := Node3D.new()
	roof.name = "SquareRoofDetail"
	roof.position = ROOF_DETAIL_POS
	holder.add_child(roof)
	# Low dark coping lip along the Night Ferry awning front (world z = -9.9..-4.9,
	# x = -9.68, top y = 3.84). From street eye-height (1.65 m) anywhere in Toll Street
	# or the Arsenal door, rays over y = 3.84 stay >= 4.00 at the back wall (x = -11.50),
	# completely hiding everything at y = 3.72..3.99; from the Square eye (y = 5.28) the
	# sightline drops to y = 3.65, revealing the entire deck and wall mark cleanly.
	L.box(roof, "awning_parapet", Vector3(0.86, 0.06, 0.95), Vector3(0.12, 0.12, 5.02), m.dark, false)
	# Folded ochre lamplighter's coat with russet scarf draped across it.
	Cloth.soft(roof, "folded_coat", Vector3(-0.38, 0.09, 0.88), Vector3(0.94, 0.20, 0.70), m.coat, {"layers": 3, "lumps": .05}).rotation.y = 0.22
	Cloth.soft(roof, "coat_scarf", Vector3(-0.32, 0.21, 0.84), Vector3(0.64, 0.07, 0.22), m.scarf, {"lumps": .10, "bands": 2}).rotation.y = -0.35
	# Lamp-black tin, brass lid, hooded ember lantern on its side, two green bottles & coiled rope.
	L.cylinder(roof, "lampblack_tin", Vector3(-0.55, 0.12, 0.18), 0.14, 0.24, m.tin, false, 10)
	L.cylinder(roof, "lampblack_lid", Vector3(-0.24, 0.03, 0.34), 0.14, 0.04, m.brass, false, 10)
	var lantern := L.cylinder(roof, "perch_lantern", Vector3(-0.48, 0.10, -0.32), 0.10, 0.26, m.brass, false, 10)
	lantern.rotation.z = PI * 0.5
	lantern.rotation.y = -0.4
	L.cylinder(roof, "perch_lantern_ember", Vector3(-0.37, 0.10, -0.27), 0.075, 0.10, m.gas, false, 8).rotation.z = PI * 0.5
	L.cylinder(roof, "roof_bottle_up", Vector3(-0.68, 0.12, -0.78), 0.065, 0.24, m.bottle, false, 10)
	var bottle := L.cylinder(roof, "roof_bottle_side", Vector3(-0.35, 0.065, -0.74), 0.065, 0.28, m.bottle, false, 10)
	bottle.rotation.z = PI * 0.5
	bottle.rotation.y = 0.55
	S._ring(roof, Vector3(-0.36, 0.06, -1.16), 0.32, m.rope, 0.052)
	S._ring(roof, Vector3(-0.36, 0.14, -1.16), 0.27, m.rope, 0.048)
	# Chalk mark tucked low on the back wall (world y = 3.79..3.98: strictly hidden from street
	# level y_sight >= 4.00, completely unclipped from Square eye y_sight = 3.65).
	var chalk := Label3D.new()
	chalk.name = "roof_chalk_mark"
	chalk.text = "7TH BELL  •  GAS"
	chalk.position = Vector3(-0.96, 0.17, -0.05)
	chalk.rotation.y = PI * 0.5
	chalk.font_size = 32
	chalk.pixel_size = 0.0062
	chalk.modulate = Color("f6eed6")
	chalk.outline_size = 0
	chalk.double_sided = false
	roof.add_child(chalk)
	# Warm ember lantern glow pooled solely on the hidden roof perch behind the coping lip.
	var rlight := OmniLight3D.new()
	rlight.position = Vector3(-0.32, 0.32, -0.10)
	rlight.light_color = Color("ffc882")
	rlight.light_energy = 1.05
	rlight.omni_range = 2.6
	rlight.shadow_enabled = false
	roof.add_child(rlight)


static func _build_overlay(holder: Node3D, rt: Dictionary) -> void:
	if _lens_shader == null:
		_lens_shader = Shader.new()
		_lens_shader.code = LENS_SHADER_CODE

	var layer := CanvasLayer.new()
	layer.name = "WatchEyeLayer"
	# Layer 0 sits above the 3D scene and strictly below main HUD (layer 1: subtitles, menus, map, journal).
	layer.layer = 0
	layer.visible = false
	holder.add_child(layer)
	rt.eye_layer = layer

	var rect := ColorRect.new()
	rect.name = "eye_lens_rect"
	rect.color = Color.WHITE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lmat := ShaderMaterial.new()
	lmat.shader = _lens_shader
	rect.material = lmat
	layer.add_child(rect)
	rt.lens_rect = rect
	rt.lens_mat = lmat

	# Clipped ledger header & minimal release hint.
	var hdr := Label.new()
	hdr.name = "eye_header"
	hdr.position = Vector2(28, 56)
	hdr.size = Vector2(460, 26)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color("cfe4f2"))
	hdr.add_theme_constant_override("outline_size", 5)
	hdr.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.08, 0.85))
	layer.add_child(hdr)
	rt.header_lbl = hdr

	var ftr := Label.new()
	ftr.name = "eye_footer"
	ftr.anchor_left = 0.5
	ftr.anchor_right = 0.5
	ftr.anchor_top = 1.0
	ftr.anchor_bottom = 1.0
	ftr.offset_left = -220
	ftr.offset_right = 220
	ftr.offset_top = -54
	ftr.offset_bottom = -28
	ftr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ftr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ftr.add_theme_font_size_override("font_size", 13)
	ftr.add_theme_color_override("font_color", Color("d8e6ee", 0.9))
	ftr.add_theme_constant_override("outline_size", 5)
	ftr.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.07, 0.85))
	layer.add_child(ftr)
	rt.footer_lbl = ftr

	# Pool of crisp cream paper ledger tags projected beside visible subjects.
	var style := StyleBoxFlat.new()
	style.bg_color = Color("efe4c8", 0.93)
	style.border_color = Color("2b241c", 0.95)
	style.set_border_width_all(1)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	style.corner_radius_top_left = 2
	style.corner_radius_top_right = 2
	style.corner_radius_bottom_left = 2
	style.corner_radius_bottom_right = 2

	for i in MAX_TAGS:
		var card := PanelContainer.new()
		card.name = "ledger_tag_%d" % i
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", style)
		card.visible = false
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color("1d1814"))
		card.add_child(lbl)
		card.set_meta("lbl", lbl)
		layer.add_child(card)
		(rt.tag_pool as Array).append(card)


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats if game != null and game.get("mats") is Dictionary else {}
	return {
		"iron": gm.get("iron", _mat(Color("343840"), 0.0, 0.45, 0.78)),
		"brass": gm.get("brass", _mat(Color("d6ab62"), 0.0, 0.30, 0.82)),
		"dark": gm.get("dark", _mat(Color("26282e"), 0.0, 0.82, 0.10)),
		"gas": _mat(Color("ffb960"), 1.6, 0.35, 0.0),
		"sclera": _mat(Color("dde4ea"), 0.35, 0.30, 0.0),
		"iris": _mat(Color("7fd4ff"), 1.4, 0.22, 0.10),
		"lens_glass": _mat(Color("3f89b8"), 0.75, 0.08, 0.25),
		"tin": _mat(Color("5b6169"), 0.0, 0.42, 0.85),
		"solder": _mat(Color("8a8f96"), 0.0, 0.28, 0.90),
		"coat": _mat(Color("b69760"), 0.0, 0.90, 0.0),
		"scarf": _mat(Color("8f3f38"), 0.0, 0.92, 0.0),
		"bottle": _mat(Color("4c8c68"), 0.12, 0.16, 0.10),
		"rag": _mat(Color("b6ab96"), 0.0, 0.95, 0.0),
		"rope": _mat(Color("b2986e"), 0.0, 0.92, 0.0),
	}


static func _mat(col: Color, glow := 0.0, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = col
	mt.roughness = rough
	mt.metallic = metal
	if glow > 0.0:
		mt.emission_enabled = true
		mt.emission = col
		mt.emission_energy_multiplier = glow
	return mt


# =============================================================================
# Small helpers
# =============================================================================

static func _nearby_site(game, rt: Dictionary) -> String:
	var p := _player_pos(game)
	for site_id: String in rt.sites:
		var s: Dictionary = rt.sites[site_id]
		var post: Vector3 = s.post
		if absf(p.y - post.y) <= MAX_DY and (_flat(p, s.tube_world) <= REACH or _flat(p, s.stand) <= REACH):
			return site_id
	return ""


static func _say_ilse(game, origin: Vector3) -> void:
	var n: Variant = game.get("narrative")
	if not is_instance_valid(n):
		return
	if n.has_method("submit_line"):
		n.submit_line({
			"id": "watch_eye_ilse",
			"group_id": GROUP,
			"speaker_id": "ilse",
			"speaker": "ILSE",
			"line": ILSE_LINE,
			"duration": 4.2,
			"color": ILSE_COL,
			"priority": NarrativeSystem.Priority.DIALOGUE,
			"interrupt": NarrativeSystem.Interrupt.QUEUE,
			"world_origin": origin + Vector3.UP * 1.5,
		})
	elif n.has_method("say"):
		n.say("ILSE", ILSE_LINE, 4.2, ILSE_COL)


static func _can_speak(game) -> bool:
	var n: Variant = game.get("narrative")
	if not is_instance_valid(n):
		return false
	if float(n.chapter_timer) > 0.0:
		return false
	if n.has_method("is_act_banner_visible") and bool(n.is_act_banner_visible()):
		return false
	if n.has_method("is_busy") and bool(n.is_busy()):
		return false
	return true


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _reduced_motion(game) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get("reduced_motion", false))


static func _reduced_effects(game) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get("reduced_effects", false))


## The eye narrows the view like the player's camera; keep that ratio at any setting.
static func _fov_scale(game) -> float:
	var s: Variant = game.get("settings")
	if not s is Dictionary:
		return 1.0
	var raw: Variant = (s as Dictionary).get("fov")
	if not (raw is float or raw is int):
		return 1.0
	return clampf(float(raw), 70.0, 110.0) / 82.0


static func _player_pos(game) -> Vector3:
	var pl: Variant = game.get("player")
	return (pl as Node3D).global_position if (pl is Node3D and is_instance_valid(pl)) else Vector3(0.0, -100.0, 0.0)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
