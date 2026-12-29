extends RefCounted

## What the player moved or left lying about, so a save keeps it: flasks dropped
## by the dead, pushed blocks, and firm ground to stand on after a load.

var _firm := Vector3.ZERO
var _carried := false


# --- Footing: a lift that is back at its start after a load "carries", and a save
# --- made on it remembers where the player got on. Chapter II keeps its own height.

func watch_footing(player: CharacterBody3D) -> void:
	if not player.is_on_floor():
		return
	# A rider held down by floor snap reports no collision, so look at what is below.
	var from := player.global_position + Vector3.UP * 0.4
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.9, player.collision_mask, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	if bool((hit.collider as Object).get_meta(&"carries", false)):
		_carried = _firm != Vector3.ZERO
		return
	_carried = false
	_firm = player.position


func forget_footing() -> void:
	_carried = false
	_firm = Vector3.ZERO


func safe_spot(player: Node3D) -> Vector3:
	return _firm if _carried else player.position


# --- Flasks dropped by the dead

func drop(game, pos: Vector3, id: String) -> void:
	var st: Dictionary = game._state()
	var drops: Dictionary = st.get_or_add("drops", {})
	if drops.has(id) or (st.taken as Array).has(id):
		return
	drops[id] = [pos.x, pos.y, pos.z]
	game._pickup(pos, "flask", id)


func lay_drops(game) -> void:
	var st: Dictionary = game._state()
	var drops: Variant = st.get("drops")
	if not drops is Dictionary:
		return
	for id: String in (drops as Dictionary).keys():
		var at: Variant = _spot(drops[id])
		if at == null or (st.taken as Array).has(id):
			(drops as Dictionary).erase(id)
		else:
			game._pickup(at, "flask", id)


# --- Pushed blocks. They are written into the save alone: leaving a chapter and
# --- coming back still sets every block where it began.

func note_blocks(game, saved: Dictionary) -> void:
	var blocks := {}
	for block: Variant in game.pushable_blocks:
		if not is_instance_valid(block) or (block as RigidBody3D).freeze:
			continue
		var key := _key(block)
		var at: Vector3 = block.position
		if key.is_empty() or not at.is_finite() or at.y < game._chapter_kill_y():
			continue
		blocks[key] = [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001), snappedf(block.rotation.y, 0.001)]
	if blocks.is_empty():
		saved.erase("blocks")
	else:
		saved.blocks = blocks


func put_back(game) -> void:
	var st: Dictionary = game._state()
	var blocks: Variant = st.get("blocks")
	st.erase("blocks")
	if not blocks is Dictionary:
		return
	for block: Variant in game.pushable_blocks:
		if not is_instance_valid(block) or (block as RigidBody3D).freeze:
			continue
		var kept: Variant = (blocks as Dictionary).get(_key(block))
		var at: Variant = _spot(kept)
		# A block its own room has put out of the way stays there.
		if at == null or block.position.y < game._chapter_kill_y() or not game.map_bounds.grow(12.0).has_point(Vector2(at.x, at.z)):
			continue
		block.position = at
		if (kept as Array).size() > 3:
			block.rotation.y = float(kept[3])
		block.reset_physics_interpolation()


func _key(block: Node) -> String:
	if block.has_meta("ore_cart"):
		return "ore_cart"
	if block.name.begins_with("weighted_block_"):
		return str(block.name).trim_prefix("weighted_block_")
	return str(block.get_meta("id", ""))


func _spot(v: Variant) -> Variant:
	if not v is Array or (v as Array).size() < 3:
		return null
	for i in 3:
		if not (v[i] is float or v[i] is int):
			return null
	var at := Vector3(float(v[0]), float(v[1]), float(v[2]))
	return at if at.is_finite() else null
