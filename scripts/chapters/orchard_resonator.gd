extends RefCounted

## CHAPTER V — ORCHARD VOICE-RESONATOR (optional, systemic).
## Once the Voice-Mill halts (ballast / shatter / answer), the voice still trapped
## in the East Voice-Silo can be drawn through one of the two wall speaking tubes
## as a physical positional lure. The tube re-emits a real noise event
## (strength >= 2.0) that the stalker AI already investigates, so enemies
## physically walk toward the tube mouth while the player slips past.
##
## The halting method colours the voice and its trail:
##   ballast -> clean rings clear and carries far (vo_chime_echo, wide reach)
##   shatter -> torn reeds hiss and shorten the trail (resonance_wave, narrow)
##   answer  -> the answered voice resonates loudest (choir_whisper, widest)
## Optional: no new objective, no new mandatory state, old saves load empty.

const L = preload("res://scripts/level_builder.gd")

const KEY := "mill_lure"
const LURE_PERIOD := 4.0
const REACH := 2.7


static func _profile(method: String) -> Dictionary:
	match method:
		"answer":
			return {"cue": "choir_whisper", "radius": 26.0, "strength": 2.8, "line": "THE ANSWERED VOICE HUMS DOWN THE TUBE"}
		"shatter":
			return {"cue": "resonance_wave", "radius": 16.0, "strength": 2.1, "line": "A BROKEN VOICE HISSES THROUGH TORN REEDS"}
		_:
			return {"cue": "vo_chime_echo", "radius": 24.0, "strength": 2.6, "line": "THE TRAPPED VOICE RINGS CLEAR DOWN THE TUBE"}


static func build(game, st: Dictionary, mill: Dictionary) -> void:
	if not st.has(KEY):
		st[KEY] = ""
	mill["lure"] = str(st.get(KEY, ""))
	mill["lure_t"] = 0.0


static func step(game, st: Dictionary, mill: Dictionary, dt: float) -> void:
	var side := str(st.get(KEY, ""))
	var done: bool = bool(st.get("mill_done", false))
	var halted: bool = bool(st.get("mill_halted", false)) or done
	if side == "" or done or not halted:
		return
	mill["lure_t"] = float(mill.get("lure_t", 0.0)) - dt
	if float(mill["lure_t"]) <= 0.0:
		mill["lure_t"] = LURE_PERIOD
		_emit(game, mill, side, _profile(str(st.get("mill_method", "ballast"))), false)


static func interact(game, st: Dictionary, mill: Dictionary, use: bool) -> String:
	var done: bool = bool(st.get("mill_done", false))
	var halted: bool = bool(st.get("mill_halted", false)) or done
	if not halted or done or not is_instance_valid(game.player):
		return ""
	var tube := _nearest(mill, game.player.global_position)
	if tube.is_empty():
		return ""
	if use:
		_redirect(game, st, mill, str(tube.side))
	return "[ E ] DRAW TRAPPED VOICE THROUGH TUBE"


static func _redirect(game, st: Dictionary, mill: Dictionary, side: String) -> void:
	var prev := str(st.get(KEY, ""))
	if prev != "" and prev != side:
		var old := _tube_by_side(mill, prev)
		if is_instance_valid(old):
			L.set_speaking_tube_active(old, false)
	st[KEY] = side
	mill["lure"] = side
	mill["lure_t"] = LURE_PERIOD
	var profile := _profile(str(st.get("mill_method", "ballast")))
	_emit(game, mill, side, profile, true)
	game._message(str(profile.line), 2.6)


static func _emit(game, mill: Dictionary, side: String, profile: Dictionary, audible: bool) -> void:
	var tube := _tube_by_side(mill, side)
	if not is_instance_valid(tube):
		return
	var mouth: Vector3 = _mouth(tube)
	game._emit_noise(mouth, float(profile.radius), float(profile.strength))
	if audible:
		L.set_speaking_tube_active(tube, true)
		game._sound_at(str(profile.cue), mouth, 1.0)


static func _nearest(mill: Dictionary, p: Vector3) -> Dictionary:
	for side: String in ["n", "s"]:
		var tube := _tube_by_side(mill, side)
		if not is_instance_valid(tube):
			continue
		var tp: Vector3 = tube.global_position
		if Vector2(p.x - tp.x, p.z - tp.z).length() < REACH and absf(p.y - tp.y) < 2.5:
			return {"side": side, "node": tube}
	return {}


static func _tube_by_side(mill: Dictionary, side: String) -> Node3D:
	for tube_v: Variant in mill.get("speaking_tubes", []):
		if is_instance_valid(tube_v):
			var tube := tube_v as Node3D
			if str(tube.get_meta("tube_id", "")).ends_with("_" + side):
				return tube
	return null


static func _mouth(tube: Node3D) -> Vector3:
	var origin: Variant = tube.get_meta("voice_origin")
	if origin is Node3D and is_instance_valid(origin):
		return (origin as Node3D).global_position
	return tube.global_position + Vector3.UP * 0.75
