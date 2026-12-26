extends RefCounted

const Resonance = preload("res://scripts/chapters/orchard_resonance.gd")

# A shared crown of leaf sprigs. Keep the same mesh when the grafts
# wither or the Mother Tree changes colour.
static var _cluster: ArrayMesh


static func spray(parent: Node3D, radius: float, height: float, yaw: float) -> MeshInstance3D:
	if not _cluster:
		_cluster = load("res://scripts/foliage.gd").crown(80)
	var spray_node := MeshInstance3D.new()
	spray_node.mesh = _cluster
	spray_node.rotation.y = yaw
	spray_node.scale = Vector3(radius, height, radius)
	spray_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(spray_node)
	Resonance.attach_from_blossoms(parent, spray_node)
	return spray_node


## Optional explicit lifecycle callbacks for Chapter V Mother Tree rehearsal resonance.
## Safe and idempotent alongside automatic attachment via `spray()`.
static func build(game, root: Node3D, st: Dictionary = {}) -> void:
	Resonance.build(game, root, st)


static func step(game, st: Dictionary = {}, delta: float = 0.016, phase: String = "") -> void:
	Resonance.step(game, st, delta, phase)
