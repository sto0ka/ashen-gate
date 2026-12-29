extends Control

const Controls = preload("res://scripts/controls.gd")

const Survey = preload("res://scripts/survey.gd")
const PIN := Color("edaaec")
const Saves = preload("res://scripts/save_system.gd")
const REGISTRY_PATH := "res://scripts/chapters/chapter_registry.gd"
const DEFAULT_BOUNDS := Rect2(-32, -32, 64, 64)
const PORTAL := Color("c68ae3")
const WARD := Color("c68ae3")
const FONT := Color("73ded6")
const NPC := Color("dca3c6")
const SERAPHINA := Color("63d8ff")
const TORIN := Color("f0a85a")
const MALCOR := Color("a3809a")
const EXIT_OPEN := Color("f2c46b")
const EXIT_RIM := Color("fff0c2")
const EXIT_LOCKED := Color("6f6a5e")
const EXIT_OUTLINE := Color("111619")
const ARCH_OUTLINE := [
	Vector2(-7, 8), Vector2(-7, -1), Vector2(-6.3, -5), Vector2(-4.3, -8.4), Vector2(-2, -10.3), Vector2(0, -11.5),
	Vector2(2, -10.3), Vector2(4.3, -8.4), Vector2(6.3, -5), Vector2(7, -1), Vector2(7, 8),
]
const BOSS := Color("ef876f")
const OBJECTIVE := Color("ffd47f")
const PLAYER := Color("78eef1")

var game: Object
var _chapters: Dictionary
var _checked_registry := false
var _cursor := Vector2.ZERO


func center_cursor() -> void:
	_cursor = Vector2(game.player.position.x, game.player.position.z)


func move_cursor(stick: Vector2, delta: float) -> void:
	if stick == Vector2.ZERO:
		return
	var bounds := _map_bounds(_chapter_metadata(_chapter_id()))
	_cursor = (_cursor + stick * delta * 32.0).clamp(bounds.position, bounds.end)
	queue_redraw()


func mark_cursor(clear: bool) -> void:
	var state := _chapter_state(_chapter_id())
	if clear:
		state.erase("survey_pin")
	else:
		Survey.place_pin(state, Vector2i(_cursor.round()), game.player.global_position.y)
	queue_redraw()


func handle_click(button: int, local: Vector2) -> void:
	var id := _chapter_id()
	var state := _chapter_state(id)
	if button == MOUSE_BUTTON_RIGHT:
		state.erase("survey_pin")
	elif button == MOUSE_BUTTON_LEFT:
		var bounds := _map_bounds(_chapter_metadata(id))
		var area := _map_area(bounds)
		if not area.has_point(local):
			return
		var map_pos := bounds.position + (local - area.position) / area.size * bounds.size
		Survey.place_pin(state, Vector2i(map_pos.round()), game.player.global_position.y)
	queue_redraw()

func _draw_survey(bounds: Rect2, area: Rect2, state: Dictionary) -> void:
	if not state.get("survey") is Dictionary:
		return
	var unit := area.size / bounds.size
	var y: float = game.player.global_position.y
	var current := Survey.band(y)
	var tiles := {}
	for id: String in state.survey:
		var coords := id.split(",")
		if coords.size() != 2:
			continue
		var cell := Vector2i(int(coords[0]), int(coords[1]))
		if not bounds.has_point(Vector2(cell)):
			continue
		var floor_index := Survey.nearest(int(state.survey[id]), y)
		if floor_index >= 0:
			tiles[cell] = floor_index
	for cell: Vector2i in tiles:
		var rect := Rect2(area.position + (Vector2(cell) - bounds.position - Vector2(.5, .5)) * unit, unit)
		var level: int = tiles[cell]
		var tint := Color("527879") if level == current else (Color("756551") if level > current else Color("394d5c"))
		draw_rect(rect.grow(.15), tint)
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if tiles.has(cell + direction):
				continue
			var mid := rect.get_center() + Vector2(direction) * unit * .5
			var half := Vector2(direction).orthogonal() * unit * .5
			draw_line(mid - half, mid + half, tint.lightened(.32), 1.0)

func _draw_pin(bounds: Rect2, area: Rect2, state: Dictionary) -> void:
	var point: Variant = Survey.pin(state)
	if point == null:
		return
	var center := _point(point, bounds, area)
	var top := center - Vector2(0, 12)
	draw_line(center, top, Color.BLACK, 4)
	draw_line(center, top, PIN, 2)
	draw_circle(top, 6, Color("111619"))
	draw_circle(top, 4, PIN)


func _draw() -> void:
	if not is_instance_valid(game) or size.x < 100 or size.y < 150:
		return
	var chapter_id := _chapter_id()
	var chapter := _chapter_metadata(chapter_id)
	var bounds := _map_bounds(chapter)
	var state := _chapter_state(chapter_id)
	var area := _map_area(bounds)

	written.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color("111619"))
	draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color("8b7864"), false, 2)
	_print(str(chapter.get("title", "AUTOMAP")), Vector2(26, 31), size.x - 260, 22, Color("efd2aa"))
	var secrets := "SECRETS DISCOVERED  %d" % _secret_count(state)
	_print(secrets, Vector2(size.x - 230, 29), 208, 15, OBJECTIVE)
	var caption: Variant = "Survey   •   Teal here   /   Bronze above   /   Slate below      •      Click explored ground to pin   /   Right-click to clear"
	if Controls.last_device == "pad":
		caption = "Survey   •   Teal here   /   Bronze above   /   Slate below      •      LEFT STICK move   /   A pin explored ground   /   Y clear"
	if caption is String:
		_print(caption, Vector2(26, 54), size.x - 52, 16, Color("c2beb3"))

	_draw_grid(bounds, area)
	_draw_survey(bounds, area, state)
	_draw_landmarks(bounds, area, chapter_id, state)
	_draw_pin(bounds, area, state)
	_draw_markers(bounds, area, chapter_id, state)
	if Controls.last_device == "pad":
		var cursor := _point(Vector3(_cursor.x, 0, _cursor.y), bounds, area)
		draw_arc(cursor, 9, 0, TAU, 32, Color.BLACK, 4)
		draw_arc(cursor, 9, 0, TAU, 32, PIN, 2)
		draw_circle(cursor, 2, PIN)
	_print("%s CLOSE   •   CYAN ARROW YOU   •   GOLD RING OBJECTIVE   •   GOLD ARCH / SHAFT EXIT (DIM = LOCKED)   •   VIOLET WARD" % Controls.key_label(game.settings, "map"),
		Vector2(26, size.y - 34), size.x - 52, 13, Color("c2beb3"))
	_print("TEAL FONT   •   CYAN SERAPHINA   •   AMBER TORIN   •   BRONZE MALCOR   •   ROSE EVERYONE ELSE   •   RED GREAT ENEMY",
		Vector2(26, size.y - 16), size.x - 52, 13, Color("c2beb3"))

func _chapter_id() -> String:
	var current: Variant = game.get("chapter_id")
	if (current is String or current is StringName) and not str(current).is_empty():
		return str(current)
	var stage: Variant = game.get("stage")
	return Saves.chapter_id_for_stage(stage) if stage is int else ""

func _chapter_metadata(chapter_id: String) -> Dictionary:
	if not _checked_registry:
		_checked_registry = true
		if ResourceLoader.exists(REGISTRY_PATH):
			var registry := load(REGISTRY_PATH) as Script
			if registry != null and registry.can_instantiate():
				_chapters = registry.get_script_constant_map().get("CHAPTERS", {})
	return _chapters.get(chapter_id, {})

func _map_bounds(chapter: Dictionary) -> Rect2:
	var registry_bounds: Variant = chapter.get("map_bounds")
	if _valid_bounds(registry_bounds):
		return registry_bounds
	var game_bounds: Variant = game.get("map_bounds")
	if _valid_bounds(game_bounds):
		return game_bounds
	return DEFAULT_BOUNDS

func _valid_bounds(bounds: Variant) -> bool:
	return bounds is Rect2 and bounds.position.is_finite() and bounds.size.is_finite() and bounds.has_area()

func _chapter_state(chapter_id: String) -> Dictionary:
	var states: Variant = game.get("level_states")
	if states is Dictionary:
		var state: Variant = states.get(chapter_id, states.get(game.get("stage")))
		if state is Dictionary:
			return state
	return {}

func _secret_count(state: Dictionary) -> int:
	var discovered: Variant = state.get("secrets_discovered", game.get("secrets_discovered"))
	if discovered is int or discovered is float:
		return maxi(0, int(discovered))
	if discovered is Array or discovered is Dictionary:
		return discovered.size()
	var count := 0
	var world: Variant = state.get("story_world")
	if world is Dictionary and world.get("bonded_solved", false) == true:
		count += 1
	# These optional discoveries persist in chapter state, including older saves.
	for key in ["shipyard_shortcut", "echo_cache_opened",
			"mill_shortcut", "index_secret_open", "exchange_shortcut", "pump_stash",
			"cache", "shift_paid", "clinic_secret", "rail_stash", "divers_cache", "works_secret", "quarter_secret", "iron_radio", "ward_secret", "arsenal_secret", "keep_secret", "barrow_secret", "briar_ember", "briar_message", "kite_flown", "isle_fox", "isle_strings", "village_secret", "forge_secret", "campfire", "watch_specs", "watch_gem", "hand_found", "eyes_paired", "lung_secret", "loom_secret", "house_keepsake", "garden_secret", "mark_found"]:
		if state.get(key, false) == true:
			count += 1
	var broken: Variant = state.get("broken")
	if broken is Array:
		for id: Variant in broken:
			# Two of these guard a find that is on the list above: one place, one mark.
			if id == "index_secret_wedge" and state.get("index_secret_open", false) == true \
					or id == "cathedral_secret_bar" and state.get("works_secret", false) == true:
				continue
			if str(id).contains("_secret_") or id == "hosp_linen_closet":
				count += 1
	return count

func _map_area(bounds: Rect2) -> Rect2:
	var available := Rect2(Vector2(26, 68), size - Vector2(52, 120))
	var ratio := minf(available.size.x / bounds.size.x, available.size.y / bounds.size.y)
	var map_size := bounds.size * ratio
	return Rect2(available.get_center() - map_size * 0.5, map_size)

func _draw_grid(bounds: Rect2, area: Rect2) -> void:
	draw_rect(area, Color("233139"))
	var grid := Color(0.65, 0.76, 0.71, 0.16)
	var step := maxf(6.0, maxf(bounds.size.x, bounds.size.y) / 20.0)
	var x := ceilf(bounds.position.x / step) * step
	while x < bounds.end.x:
		draw_line(_point(Vector3(x, 0, bounds.position.y), bounds, area), _point(Vector3(x, 0, bounds.end.y), bounds, area), grid)
		x += step
	var z := ceilf(bounds.position.y / step) * step
	while z < bounds.end.y:
		draw_line(_point(Vector3(bounds.position.x, 0, z), bounds, area), _point(Vector3(bounds.end.x, 0, z), bounds, area), grid)
		z += step
	draw_rect(area, Color("667875"), false, 2)

## The captions drawn so far on this map, so that the next one keeps clear of them.
var written: Array[Rect2] = []

# Label landmarks outside the grid so nearby markers and the player stay visible.
const BREACH_EXIT = preload("res://scripts/chapters/chapter_9_glass.gd").BREACH_EXIT
const LANDMARKS := {
	"ch9_glass": [["Breach gate",BREACH_EXIT.x,BREACH_EXIT.z],["Night lift",0,45],["Clinic",-39,-4],["Skyrail",39,-4],["House of Accounts",0,-44],["Glass Walk",0,9]],
	"ch17_briars": [["Mile road",0,41],["Cairn",5,15],["Hill keep",-22,0],["Barrows",22,0],["Thorn gate",0,-17],["Crown",0,-54],["Ferry",0,-63]],
	"ch18_isle": [["Ferry",0,59],["Reed Village",-25,30],["Cliff Forge",25,-8],["Pass",0,-31],["Last Witness",0,-55]],
	"ch16_expedition": [["Camp",0,31],["Survey lens",-22,16],["Rain",20,1],["Root",-16,1],["Sun",0,-16],["First Column",0,-35],["Last mile",0,-60]],
	"ch15_watch": [["North road",8,-14],["Optic lift",0,36],["Last Round",-7,25],["Cordon",0,15],["Ward",-34,0],["Arsenal",34,0],["Tribunal",0,-35]],
	"ch14_flesh": [["Optic lift",0,-51.5],["Feed pipe",0,36],["Lungs",-31,0],["Nerve Loom",31,0],["First Engine",0,-36]],
	"ch13_iron": [["Feed pipe",4,-61.65],["Rear mirror",0,32],["Sleeper",0,16],["Freight",0,-15],["Chapel",0,-49]],
	"ch12_house": [["Iron Line",7,42],["Merrow",0,42],["Clock Court",0,4],["Workshop",-34,0],["Conservatory",34,0],["Master’s rooms",0,-34]],
	"ch11_cathedral": [["Hour glass",8,-13],["Diving bell",0,45],["Crossing",0,0],["Pressure Works",-40,0],["Gillwrights",40,0],["Cathedral",0,-43]],
	"ch10_breach": [["Diving bell",0,-50],["Return lift",0,52],["Sable Gate",0,20],["Weeping Foundry",0,-6],["Last Rampart",0,-32]],
	"ch8_reach": [["Night lift",6,45],["Watch fire",-3,40],["Wreck",-32,-4],["Pump works",33,-4],["Listening station",0,-49],["Relay",0,52]],
	"ch7_relay": [["Mail",0,80],["Junction",0,52],["Dispatch",0,23],["Exchange",0,-21],["Last Line",52,-24],["Outfall",52,51]],
	"ch6_register": [["Garden",0,49],["Receiving",0,0],["Indexes",54,0],["Press",0,-53]],
	"ch5_orchard": [["Hospital", -40, 0], ["Windmill", 39, 0], ["Mother Tree", 0, -42], ["Bell Walk", 0, 4], ["Lockyard", 0, 34]],
	"ch4_hollow": [["Customs", -40, 0], ["Hesk raft", 0, 0], ["Bell-Slip", 40, 10], ["Lockyard", 0, -40], ["Wind stair", -5, 24], ["Tide cellar", -40, 29]],
	"ch1_court": [["West Cistern", -24, 4], ["East Ossuary", 22, -9], ["Portcullis", -1, -17], ["Gatehouse", 1, 34], ["Aqueduct Walk", 0, 5.7]],
	"bonaval": [["West portal",-25,0],["Cloister",-14,-18],["Chapter House",0,-20],["Sacristy",7,-12],["South portal",0,14]],
	"ch2_tower": [["Clockwork Gallery", -23, 1], ["Pendulum Foundry", 24, 3], ["Choir Loft", -8, -18], ["Belfry", 3, -35]],
	"ch3_kiln": [["Frozen Aqueduct", -23, -2], ["Deep Smeltery", 23, -11], ["Trip-hammer", 19, -1], ["Foundry Rim", 3, 17], ["Great Gate", -1, -38]],
}

func _draw_landmarks(bounds: Rect2, area: Rect2, chapter_id: String, state: Dictionary) -> void:
	var items: Array = LANDMARKS.get(chapter_id, []).duplicate()
	items.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	for item: Array in items:
		var point := _point(Vector3(item[1], 0, item[2]), bounds, area)
		# The two estate mirrors share a wall. Put their captions on opposite sides.
		if chapter_id == "ch12_house" and item[0] == "Iron Line" and not state.get("house_done",false):
			continue
		var left: bool = item[1] < 0 or (chapter_id == "ch12_house" and item[0] == "Merrow")
		var edge := Vector2(area.position.x - 14 if left else area.end.x + 14, point.y)
		edge.y = _free(item[0], Vector2(edge.x + (-190 if left else 8), edge.y + 5), 182, 15, left).y - 5
		draw_line(point, edge, Color("8da5a875"), 1.0, true)
		draw_circle(point, 2.5, Color("9fb6ba"))
		draw_string(ThemeDB.fallback_font, edge + Vector2(-190 if left else 8, 5), item[0],
			HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT, 182, 15, Color("c4d7d9"))
	if chapter_id == "ch17_briars":
		if state.get("keep_postern", false):
			const Keep = preload("res://scripts/chapters/briar_keep.gd")
			_draw_loop(bounds, area, [Vector2(Keep.STAIR_P1_A.x, Keep.STAIR_P1_A.z),
				Vector2(Keep.STAIR_P2_B.x, Keep.STAIR_P2_B.z)], "Keep postern", true)
		if state.get("barrow_shortcut", false):
			const Barrow = preload("res://scripts/chapters/briar_barrow.gd")
			# Place the two-line caption between the Crown and Thorn Gate labels.
			var shift := _point(Vector3(0, 0, -36), bounds, area).y - _point(Barrow.POSTERN_IN, bounds, area).y
			_draw_loop(bounds, area, [Vector2(Barrow.POSTERN_OUT.x, Barrow.POSTERN_OUT.z),
				Vector2(Barrow.POSTERN_IN.x, Barrow.POSTERN_IN.z)], "Mausoleum postern", true, true, shift)
	var flags: Variant = game.get("story_flags")
	if not flags is Array:
		return
	if chapter_id == "ch1_court" and "court_secret_bar_ward_vault" in state.get("broken", []):
		_draw_loop(bounds, area, [Vector2(16,-12.6), Vector2(13,-12.6), Vector2(13,-15.6), Vector2(9.8,-15.6)],
			"Inspection Vault", state.get("ward_vault_open", false), true, -42)
	if chapter_id == "ch1_court" and state.get("culvert_gate_open", false):
		var clear: bool = state.get("culvert_ossuary_open", false)
		_draw_loop(bounds, area, [Vector2(9.8,5.4),Vector2(14,5.4),Vector2(14,8.5),Vector2(15.8,8.5)],
			"Tide-Lock Culvert", clear, true, 24, "Ossuary flank open" if clear else "Grate pressurised")
	if chapter_id == "ch2_tower" and "bonaval_map" in flags:
		var opened: bool = state.get("bonaval_open", false)
		var hour := "First hour" if state.get("bonaval_past", false) else "After the fire"
		_draw_loop(bounds, area, [Vector2(16,23.5), Vector2(25,23.5), Vector2(25,12)],
			"Bonaval", opened, true, 38, "Foundry gate open" if opened else hour)
	if chapter_id == "ch3_kiln" and state.get("aqueduct_powered", false):
		var down := preload("res://scripts/chapters/kiln_works.gd").bridge_lowered(game.level_root)
		_draw_loop(bounds, area, [Vector2(-21.3,-7.1),Vector2(15.4,-7.1)],
			"Charging Bridge", down, false, -32, "Hopper drop east" if down else "Bridge raised")
	if chapter_id == "ch2_tower" and state.get("porters_lowered", false):
		_draw_loop(bounds, area, [Vector2(-18,-2.6), Vector2(-7,-2.6), Vector2(-7,3.5), Vector2(7,3.5), Vector2(7,-2.6), Vector2(18,-2.6)],
			"Porters’ Crossing", true, true, -31, "Bridge down")
	if chapter_id == "ch2_tower" and flags.has("stillhouse_map"):
		_draw_loop(bounds, area, [Vector2(-22, 12), Vector2(-22, 23.5), Vector2(-16, 23.5)],
			"Stillhouse", int(state.get("stillhouse_step", 0)) == 3)
	elif chapter_id == "ch3_kiln" and flags.has("post_map"):
		_draw_loop(bounds, area, [Vector2(-26, 18), Vector2(-26, 31), Vector2(-7, 31), Vector2(-7, 27)],
			"Blind Post", flags.has("post_diverted"))

func _draw_loop(bounds: Rect2, area: Rect2, route: Array, title: String, opened: bool, right := false, shift := 0.0, status := "") -> void:
	var points := PackedVector2Array()
	for p: Vector2 in route:
		points.append(_point(Vector3(p.x, 0, p.y), bounds, area))
	var tint := FONT if opened else Color("b8a386")
	draw_polyline(points, Color(tint, .6), 3, true)
	var anchor := points[-1] if right else points[0]
	var caption := Vector2(area.end.x + 22 if right else area.position.x - 204, anchor.y + 4 + shift)
	var align := HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT
	var detail := status if status else ("Return open" if opened else "Return barred")
	var moved := _free(title, caption, 182, 15, not right, detail).y - caption.y
	caption.y += moved
	shift += moved
	draw_string(ThemeDB.fallback_font, caption, title, align, 182, 15, tint)
	draw_string(ThemeDB.fallback_font, caption + Vector2(0, 18), detail, align, 182, 12, tint)
	draw_line(Vector2(area.end.x + 14 if right else area.position.x - 14, anchor.y + shift), anchor, tint)
	_mark_exit(Vector3(route[0].x, 0, route[0].y), bounds, area, "arch", true, "")
	_mark_exit(Vector3(route[-1].x, 0, route[-1].y), bounds, area, "arch", opened, "")

func _draw_markers(bounds: Rect2, area: Rect2, chapter_id: String, state: Dictionary) -> void:
	for entry: Variant in _exits():
		if entry is Dictionary:
			_mark_exit(_position(entry), bounds, area, str(entry.get("kind", "arch")), _truthy(entry.get("active", true)), str(entry.get("label", "")))
	var ward_entries := _entries(game.get("wards"))
	for entry: Variant in ward_entries:
		_mark(_position(entry), bounds, area, WARD, "ward")
	for entry: Variant in _entries(game.get("fonts")):
		_mark(_position(entry), bounds, area, FONT, "font")
	var boss: Variant = game.get("boss")
	for entry: Variant in _entries(game.get("bosses")):
		_mark(_position(entry), bounds, area, BOSS, "boss")
	_mark(_position(boss), bounds, area, BOSS, "boss")

	var npcs: Variant = game.get("npc_nodes")
	if npcs == null:
		npcs = game.get("npcs")
	for entry: Variant in _entries(npcs):
		var label := str(entry.get("label", entry.get("name", entry.get("speaker", "")))) if entry is Dictionary else ""
		if entry is Dictionary and _truthy(entry.get("departed", false)):
			continue
		_mark(_position(entry), bounds, area, _npc_tint(entry, label), "npc", label)
	if npcs == null:
		var level_root: Node3D = game.get("level_root") as Node3D
		if is_instance_valid(level_root):
			for node: Node in level_root.get_children():
				var name_lower := String(node.name).to_lower()
				if name_lower.begins_with("memory_echo_echo_seraphina"):
					_mark(_position(node), bounds, area, SERAPHINA, "npc", "Seraphina")
				elif name_lower.begins_with("memory_echo_echo_malcor"):
					_mark(_position(node), bounds, area, MALCOR, "npc", "Malcor")
				elif name_lower.begins_with("memory_echo_echo_torin"):
					_mark(_position(node), bounds, area, TORIN, "npc", "Torin")

	var objective: Variant = game.get("objective_target")
	if game.has_method("get_objective_target"):
		objective = game.call("get_objective_target")
	elif objective == null:
		objective = _legacy_objective(chapter_id, state, ward_entries, boss)
	_mark(_position(objective), bounds, area, OBJECTIVE, "objective")

	var player: Node3D = game.get("player") as Node3D
	if is_instance_valid(player):
		var forward := -player.global_transform.basis.z
		var heading := Vector2(forward.x, forward.z).normalized()
		var center := _point(player.global_position, bounds, area).clamp(area.position, area.end)
		draw_circle(center, 7, Color("111619"))
		draw_circle(center, 5, PLAYER, true, -1.0, true)
		var tip := center + heading * 20
		var wing := heading.orthogonal() * 4.5
		draw_line(center, tip, PLAYER, 2, true)
		draw_polyline(PackedVector2Array([tip - heading * 7 + wing, tip, tip - heading * 7 - wing]), PLAYER, 2, true)

func _legacy_objective(chapter_id: String, state: Dictionary, wards: Array, boss: Variant) -> Variant:
	match chapter_id:
		"ch1_court":
			if game.get("gate_open") == true:
				return _portal_to("ch2_tower", "tower")
			if game.get("has_arbalest") != true:
				return _pickup_of_kind("arbalest")
			if not state.get("has_lever", false):
				return _pickup_of_kind("iron_lever")
			if not state.get("lever_inserted", false):
				return game.get("switch_node")
			for plate: Variant in _entries(game.get("pressure_plates")):
				if plate is Dictionary and not plate.get("pressed", false):
					return plate
		"ch2_tower":
			if state.get("boss_dead", false):
				return _portal_to("ch3_kiln", "kiln")
			for ward: Variant in wards:
				if _position(ward) != null:
					return ward
			return boss
		"ch3_kiln":
			if state.get("great_gate_open", false):
				return null
			if game.get("has_ashen_key") == true:
				var left: Variant = _position(game.get("great_gate_left"))
				var right: Variant = _position(game.get("great_gate_right"))
				if left is Vector3 and right is Vector3:
					return (left + right) * 0.5
				return Vector3(0, 0, -21.5)
			if not state.get("trough_flooded", false):
				return game.get("aqueduct_valve")
			if not state.get("dam_broken", false):
				return game.get("ore_cart")
			return _pickup_of_kind("ashen_key") if state.get("key_forged", false) else game.get("hoist_lever")
	return null

func _portal_to(destination: String, legacy_destination: String) -> Variant:
	for entry: Variant in _exits():
		if entry is Dictionary and entry.get("destination") in [destination, legacy_destination] and _truthy(entry.get("active", true)):
			return entry
	return null

# Live physical routes from StoryDirector.get_exits() ({id, label, kind,
# destination, position, active}), else the legacy portal list.
func _exits() -> Array:
	var director: Variant = game.get("story_director")
	if is_instance_valid(director) and director.has_method("get_exits"):
		var exits: Variant = director.call("get_exits")
		if exits is Array:
			return exits
	var fallback: Array = []
	for entry: Variant in _entries(game.get("portal_nodes")):
		if entry is Dictionary:
			var exit: Dictionary = entry.duplicate()
			exit["kind"] = entry.get("kind", "arch")
			exit["active"] = entry.get("active", true)
			fallback.append(exit)
	return fallback

func _truthy(value: Variant) -> bool:
	if value is bool:
		return value
	return (value is int or value is float) and value != 0

func _npc_tint(entry: Variant, label: String) -> Color:
	var keys := label
	if entry is Dictionary:
		keys += " %s %s %s" % [entry.get("id", ""), entry.get("kind", ""), entry.get("speaker", "")]
	keys = keys.to_lower()
	if keys.contains("seraphina"):
		return SERAPHINA
	if keys.contains("torin"):
		return TORIN
	if keys.contains("malcor"):
		return MALCOR
	return NPC

func _pickup_of_kind(kind: String) -> Variant:
	for entry: Variant in _entries(game.get("pickups")):
		if entry is Dictionary and entry.get("kind") == kind:
			return entry
	return null

func _entries(entries: Variant) -> Array:
	if entries is Array:
		return entries
	if entries is Dictionary:
		return entries.values()
	return []

func _position(entry: Variant) -> Variant:
	var target: Variant = entry
	if entry is Dictionary:
		for key: String in ["node", "marker", "position", "pos"]:
			var found: Variant = _position(entry.get(key)) if entry.has(key) and not entry.get(key) is Dictionary else null
			if found != null:
				return found
		return null
	if target is Vector3 and target.is_finite():
		return target
	if typeof(target) == TYPE_OBJECT and is_instance_valid(target) and target is Node3D and target.is_inside_tree():
		if not target.is_queued_for_deletion() and target.is_visible_in_tree():
			return target.global_position
	return null

func _point(world_pos: Vector3, bounds: Rect2, area: Rect2) -> Vector2:
	return area.position + (Vector2(world_pos.x, world_pos.z) - bounds.position) / bounds.size * area.size

func _mark(world_pos: Variant, bounds: Rect2, area: Rect2, tint: Color, kind: String, label: String = "") -> void:
	if not world_pos is Vector3 or not bounds.has_point(Vector2(world_pos.x, world_pos.z)):
		return
	var point := _point(world_pos, bounds, area)
	match kind:
		"portal":
			draw_circle(point, 8, tint, false, 2, true)
			draw_circle(point, 3, tint)
		"ward":
			_diamond(point, 6, tint)
		"font":
			draw_line(point - Vector2(5, 0), point + Vector2(5, 0), tint, 3, true)
			draw_line(point - Vector2(0, 5), point + Vector2(0, 5), tint, 3, true)
		"boss":
			_diamond(point, 9, tint)
		"objective":
			draw_circle(point, 12, tint, false, 2, true)
			draw_circle(point, 2, tint)
		"npc":
			draw_circle(point, 5, tint, true, -1.0, true)
			if not label.is_empty():
				var left := point.x < area.get_center().x
				draw_string(ThemeDB.fallback_font, point + Vector2(-178 if left else 10, 4), label,
					HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT, 168, 13, tint)

func _mark_exit(world_pos: Variant, bounds: Rect2, area: Rect2, kind: String, open: bool, label: String) -> void:
	if not world_pos is Vector3 or not bounds.has_point(Vector2(world_pos.x, world_pos.z)):
		return
	var point := _point(world_pos, bounds, area)
	var rim := EXIT_RIM if open else EXIT_LOCKED.lightened(0.2)
	var fill := EXIT_OPEN if open else EXIT_LOCKED
	if kind in ["drop", "shaft", "stair_down"]:
		var mouth := Rect2(point - Vector2(8, 8), Vector2(16, 16))
		draw_rect(mouth.grow(1.5), EXIT_OUTLINE)
		draw_rect(mouth, Color(fill, 0.22 if open else 0.12))
		draw_rect(mouth, rim, false, 2.0)
		draw_line(point + Vector2(0, -5), point + Vector2(0, 3), fill, 2.0, true)
		draw_polyline(PackedVector2Array([point + Vector2(-4.5, -0.5), point + Vector2(0, 4), point + Vector2(4.5, -0.5)]), fill, 2.4, true)
	else:
		var outline := PackedVector2Array()
		for vertex: Vector2 in ARCH_OUTLINE:
			outline.append(point + vertex)
		draw_polyline(outline, EXIT_OUTLINE, 5.0, true)
		draw_polyline(outline, fill, 3.0, true)
		draw_polyline(outline, rim, 1.0, true)
		draw_line(point + Vector2(-9, 8), point + Vector2(9, 8), rim, 2.0, true)
		if open:
			draw_circle(point + Vector2(0, 2), 2.4, fill)
	if not open:
		draw_line(point + Vector2(-6, 0), point + Vector2(6, 0), Color(EXIT_LOCKED, 0.9), 2.0, true)
	if not label.is_empty():
		_print(label, _free(label, point + Vector2(12, 4), 290, 12), 290, 12, fill if open else EXIT_LOCKED.lightened(.4))

## Where a caption can stand without covering one already written: here, or a little lower.
func _free(caption: String, at: Vector2, width: float, font_size: int, to_right := false, under := "") -> Vector2:
	var font := ThemeDB.fallback_font
	var wide := minf(width, maxf(font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x,
		font.get_string_size(under, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if under else 0.0))
	var rect := Rect2(at.x + (width - wide if to_right else 0.0), at.y - font.get_ascent(font_size),
		wide, font.get_height(font_size) + (15.0 if under else 0.0))
	var spot := _clear(rect, 1)
	# The key stands at the foot of the map. Down there the caption moves up instead.
	if spot.end.y > size.y - 48:
		rect.position.y = minf(rect.position.y, size.y - 48 - rect.size.y)
		spot = _clear(rect, -1)
	written.append(spot)
	return Vector2(at.x, spot.position.y + font.get_ascent(font_size))


func _clear(rect: Rect2, way: int) -> Rect2:
	var clear := false
	while not clear:
		clear = true
		for other: Rect2 in written:
			if other.intersects(rect):
				rect.position.y = other.end.y + 1.0 if way > 0 else other.position.y - rect.size.y - 1.0
				clear = false
	return rect


func _diamond(point: Vector2, radius: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		point + Vector2(0, -radius), point + Vector2(radius, 0),
		point + Vector2(0, radius), point + Vector2(-radius, 0),
	]), tint)

func _print(caption: String, point: Vector2, width: float, font_size: int, tint: Color) -> void:
	draw_string(ThemeDB.fallback_font, point, caption, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, tint)
