extends RefCounted

const Resonance = preload("res://scripts/chapters/orchard_resonance.gd")

# A shared spray of folded leaves. Keep the same mesh when the grafts
# wither or the Mother Tree changes colour.
static var _cluster: ArrayMesh


static func spray(parent: Node3D, radius: float, height: float, yaw: float) -> MeshInstance3D:
	if not _cluster:
		_cluster = _grow()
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


static func _grow() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 816
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for branch in 54:
		var az := branch * 2.39996
		var y := rng.randf_range(-.88, .96)
		var outward := Vector3(cos(az), 0, sin(az)) * sqrt(1.0 - y * y) + Vector3.UP * y
		var axis := Vector3(-sin(az), 0, cos(az))
		var length := rng.randf_range(.57, 1.12)
		for i in 10:
			var base := outward * length * (.26 + i * .072)
			var side := axis.rotated(outward, i * 2.4)
			var tip := base + (outward + side - Vector3.UP * .46) * rng.randf_range(.17, .31)
			var width := outward.cross(side) * rng.randf_range(.055, .104)
			var mid := base.lerp(tip, .42)
			var fold := mid + side * .05
			var tone := rng.randf_range(.48, 1.0)
			surface.set_color(Color(tone, tone, tone))
			for v in [
				base,
				mid - width,
				fold,
				fold,
				mid - width,
				tip,
				base,
				fold,
				mid + width,
				fold,
				tip,
				mid + width
			]:
				surface.add_vertex(v)
	surface.generate_normals()
	surface.index()
	return surface.commit()
