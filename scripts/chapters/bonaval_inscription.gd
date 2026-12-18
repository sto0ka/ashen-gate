extends RefCounted

## Understated optional wall plaque inside Bonaval's west wall, just south of
## the diamond-point portal. Self-contained: builds the plaque under `abbey`
## and registers it with `game.inscriptions`.
const L = preload("res://scripts/level_builder.gd")

const PLAQUE_POS := Vector3(16.6, 1.45, 27.5)
const INSCRIPTION_ID := "bonaval_diamond_point_portal"
const TITLE := "THE DIAMOND-POINT PORTAL"
const HINT := "[ E ] READ THE DIAMOND-POINT PORTAL"
const WRITING := "In the rain, the sisters counted the diamond points by touch to keep their silence. I told the prioress they’d wear the edges smooth. “What else is a stone for, Caelen?” She put my hand on the first one."
const TINT := Color("e8d2a6")
const WARM := Color("ffd28a")


static func build(game, abbey: Node3D) -> void:
	if game == null or not is_instance_valid(abbey):
		return
	if abbey.get_node_or_null("bonaval_plaque") != null:
		return

	var mats_val: Variant = game.get("mats")
	var m: Dictionary = mats_val if mats_val is Dictionary else {}
	var stone_base := m.get("stone") as Material
	var stone: Material = stone_base
	if stone_base is StandardMaterial3D:
		var warm_stone := stone_base.duplicate() as StandardMaterial3D
		warm_stone.albedo_color = Color("dec7a1")
		stone = warm_stone
	var tablet_mat := m.get("basalt", m.get("dark", stone)) as Material
	var trim := m.get("brass", stone) as Material

	# Mounted flush on the inside west wall (wall inner face at x = 16.55), facing +X.
	var plaque := Node3D.new()
	plaque.name = "bonaval_plaque"
	plaque.position = PLAQUE_POS
	plaque.rotation.y = PI * 0.5
	abbey.add_child(plaque)

	L.box(plaque, "plaque_frame", Vector3(0.0, 0.0, -0.015), Vector3(1.16, 0.74, 0.07), stone, false)
	L.box(plaque, "plaque_face", Vector3(0.0, 0.0, 0.022), Vector3(1.02, 0.60, 0.022), tablet_mat, false)

	for y: float in [-0.31, 0.31]:
		L.box(plaque, "trim_h", Vector3(0.0, y, 0.027), Vector3(1.06, 0.024, 0.022), trim, false)
	for x: float in [-0.52, 0.52]:
		L.box(plaque, "trim_v", Vector3(x, 0.0, 0.027), Vector3(0.024, 0.64, 0.022), trim, false)
		for y: float in [-0.31, 0.31]:
			var boss := L.box(
				plaque, "diamond_boss", Vector3(x, y, 0.036), Vector3(0.062, 0.062, 0.028), trim, false
			)
			boss.rotation.z = PI * 0.25

	var label := Label3D.new()
	label.name = "plaque_label"
	label.position = Vector3(0.0, 0.0, 0.041)
	label.text = "SOUTH PORTAL\n—\nDIAMOND-POINT STONE"
	label.font_size = 26
	label.pixel_size = 0.0032
	label.modulate = TINT
	label.outline_size = 5
	label.double_sided = false
	plaque.add_child(label)

	var glow := OmniLight3D.new()
	glow.name = "plaque_glow"
	glow.position = Vector3(0.0, 0.32, 0.45)
	glow.light_color = WARM
	glow.light_energy = 0.65
	glow.omni_range = 2.6
	plaque.add_child(glow)

	# Target-only hitbox enables reticle hover hints without blocking movement.
	var hitbox := StaticBody3D.new()
	hitbox.name = "plaque_inspect_hitbox"
	hitbox.collision_layer = L.LAYER_TARGET
	hitbox.collision_mask = 0
	hitbox.position = Vector3(0.0, 0.0, 0.04)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.16, 0.74, 0.06)
	collider.shape = shape
	hitbox.add_child(collider)
	hitbox.set_meta("interact_hint", HINT)
	hitbox.set_meta("inscription_id", INSCRIPTION_ID)
	plaque.add_child(hitbox)

	# Floor-level anchor at world (17.35, 0.0, 27.5) because main.gd tests
	# player distance against `node.global_position + Vector3.UP` (< 2.4 m),
	# keeping the plaque comfortably readable inside Bonaval and unreachable
	# through the west wall from the nave.
	var anchor := Marker3D.new()
	anchor.name = "bonaval_plaque_anchor"
	anchor.position = Vector3(0.0, -PLAQUE_POS.y, 0.75)
	plaque.add_child(anchor)

	var entries: Variant = game.get("inscriptions")
	if entries is Array:
		(
			entries
			. append(
				{
					"id": INSCRIPTION_ID,
					"node": anchor,
					"plaque": plaque,
					"title": TITLE,
					"writing": WRITING,
					"interact_hint": HINT,
				}
			)
		)
