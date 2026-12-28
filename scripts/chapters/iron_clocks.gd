extends RefCounted

## The clocks aboard the Night Mail. They all say twenty to seven, his evening. If the
## house burned they have lost it, each in its own way, until the regulator is set.
const L = preload("res://scripts/level_builder.gd")
const Trim = preload("res://scripts/chapters/cathedral_crossing.gd")
const META := "iron_clocks"
const EVENING := 400.0      # minutes on a dial of twelve hours
const PLACES := [
	{"at": Vector3(-3.75, 4.35, .42), "radius": .46, "lost": 133.0},
	{"at": Vector3(0, 2.46, -60.18), "radius": .4, "lost": 611.0},
]


## Every car hangs its own; the level knows them all.
static func hang(level: Node3D, car: Node3D, which: int, m: Dictionary) -> void:
	var face := StandardMaterial3D.new()
	face.albedo_color = Color("e6d9bc")
	face.emission_enabled = true
	face.emission = Color("e6d9bc")
	face.emission_energy_multiplier = .3
	var dark: Material = m.get("dark_iron", m.get("dark"))
	var clock := Node3D.new()
	clock.name = "clock"
	clock.position = PLACES[which].at
	clock.scale = Vector3.ONE * PLACES[which].radius
	car.add_child(clock)
	L.cylinder(clock, "case", Vector3(0, 0, -.12), 1.06, .24, dark, false, 28).rotation.x = PI / 2
	L.cylinder(clock, "dial", Vector3(0, 0, .02), .97, .05, face, false, 28).rotation.x = PI / 2
	Trim._ring(clock, Vector3(0, 0, .05), 1.0, m.brass, .06).rotation.x = PI / 2
	for i in 12:
		var mark := L.box(clock, "hour", Vector3(sin(TAU * i / 12), cos(TAU * i / 12), 0) * .82 + Vector3.BACK * .055, Vector3(.045, .2 if i % 3 == 0 else .1, .02), dark, false)
		mark.rotation.z = -TAU * i / 12
	var pair := []
	for long: bool in [false, true]:
		var arm := Node3D.new()
		arm.position.z = .08 if long else .07
		clock.add_child(arm)
		var length := .74 if long else .48
		L.box(arm, "hand", Vector3(0, length * .5 - .08, 0), Vector3(.05 if long else .08, length, .015), dark, false)
		pair.append(arm)
	var all: Dictionary = level.get_meta(META, {})
	all[which] = pair
	level.set_meta(META, all)


static func show(level: Node3D, lost: bool) -> void:
	var all: Dictionary = level.get_meta(META, {})
	for which: int in all:
		var minutes: float = PLACES[which].lost if lost else EVENING
		all[which][0].rotation.z = -TAU * minutes / 720.0
		all[which][1].rotation.z = -TAU * fmod(minutes, 60.0) / 60.0
