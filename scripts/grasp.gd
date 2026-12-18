extends RefCounted

## Grasp has one hand. A captured spell uses that hand until it is aimed
## and fired, released or spent. Repulse remains the answer to a whole volley.
const HOLD_SECONDS := 4.0
const BLOCKERS := 1 | 4  # Solid world and pushable objects.
var distance := 2.55
var charge: Node3D
var remaining := 0.0


func incoming(game) -> Dictionary:
	var eye: Vector3 = game.camera.global_position
	var forward: Vector3 = -game.camera.global_basis.z
	var best := {}
	var nearest := 8.0
	for bolt: Dictionary in game.enemy_bolts:
		var node: Node3D = bolt.node
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var offset := node.global_position - eye
		var depth := offset.dot(forward)
		if depth <= .1 or depth > nearest or offset.dot(bolt.direction) >= 0:
			continue
		if (offset - forward * depth).length() > .42 + .105 * depth:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, node.global_position, BLOCKERS)
		if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			best = bolt
			nearest = depth
	return best


func catch_spell(game) -> bool:
	if is_instance_valid(charge) or is_instance_valid(game.held_body):
		return false
	var bolt := incoming(game)
	if bolt.is_empty():
		return false
	game.enemy_bolts.erase(bolt)
	bolt.node.queue_free()
	remaining = HOLD_SECONDS
	charge = game._spell_orb(game.camera.global_position, "reflected")
	charge.scale = Vector3.ONE * .33
	charge.get_child(2).light_energy = .25
	step(game, 0)
	game._sound("parry", 1.3)
	return true


func clear() -> void:
	if is_instance_valid(charge):
		charge.queue_free()
	charge = null
	remaining = 0.0
	distance = 2.55


func fire(game) -> void:
	if not is_instance_valid(charge):
		return
	var dir: Vector3 = -game.camera.global_basis.z
	# Start at the eye. The held visual sits to one side and can be behind
	# cover, so using it as the origin would let players fire through corners.
	charge.global_position = game.camera.global_position
	charge.scale = Vector3.ONE
	charge.get_child(2).light_energy = .8
	game.bolts.append(
		{
			"node": charge,
			"kind": "reflected",
			"direction": dir,
			"velocity": dir * 32,
			"life": 1.8,
			"gravity": 0.0
		}
	)
	charge = null
	remaining = 0
	game.cooldown = maxf(game.cooldown, .35)
	game._sound("repulse", 1.15)


func step(game, delta: float) -> void:
	if is_instance_valid(charge):
		remaining -= delta
		if remaining <= 0 or game.hp <= 0:
			clear()
			return
		charge.global_position = (
			game.camera.global_transform * Vector3(-.34, -.21 + .016 * sin(8 * game.elapsed), -.84)
		)
		charge.scale = Vector3.ONE * (.23 + .1 * remaining / HOLD_SECONDS)
		return
	var body: RigidBody3D = game.held_body
	if not is_instance_valid(body):
		return
	var eye: Vector3 = game.camera.global_position
	var forward: Vector3 = -game.camera.global_basis.z
	var end := eye + forward * distance
	var query := PhysicsRayQueryParameters3D.create(eye, end, BLOCKERS, [body.get_rid()])
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		end = eye + forward * maxf(1.05, eye.distance_to(hit.position) - .42)
	# Limit the pull at long reach, especially when bringing a weight down
	# onto a scale. A distant pickup must not become a high-speed missile.
	body.linear_velocity = ((end - body.global_position) * 14.0).limit_length(16.0)
	body.angular_velocity *= exp(-9.75 * delta)
