class_name StaticMeshBatcher
extends RefCounted
## Draw-call saver for static scenery (Android 1.0.1).
##
## Scenery prefabs (trees, bamboo, reeds, rocks...) are built from a few
## shared primitive meshes, so a lake with ~100 trees has ~1000 MeshInstances
## = ~1000 draw calls (twice that with shadows), far too many for a weak
## tablet. batch() replaces every group of identical parts (same mesh, same
## material, same shadow / layer settings, same area chunk) with ONE
## MultiMeshInstance3D: one draw call per group. The original nodes stay in
## the tree but are hidden, so node positions (e.g. lily pads for their
## underwater stems) still work. Looks identical; chunks keep culling.
##
## Only for nodes that never move or change material at runtime. Parts
## scaled unevenly (e.g. squashed sphere mounds) stay as they are: for
## MultiMesh instances the Compatibility renderer does not correct normals
## for non-uniform scale, so they would shade darker.


## Batches the MeshInstance3D descendants of each root. Returns how many
## MeshInstances were replaced. Groups smaller than min_instances stay.
static func batch(roots: Array, chunk_size: float = 40.0, min_instances: int = 3) -> int:
	var replaced := 0
	for r in roots:
		var root := r as Node3D
		if root == null or not root.is_inside_tree():
			continue
		replaced += _batch_root(root, chunk_size, min_instances)
	return replaced


static func _batch_root(root: Node3D, chunk_size: float, min_instances: int) -> int:
	var groups := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.get_script() != null:
			continue
		if mi.mesh.get_surface_count() != 1 or mi.material_overlay != null or mi.skin != null:
			continue
		if not _uniform_scale(mi.global_basis):
			continue  # MultiMesh normals would shade it wrongly (see below)
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.get_surface_override_material(0)
		var pos: Vector3 = mi.global_position
		var cell := Vector2i(floori(pos.x / chunk_size), floori(pos.z / chunk_size))
		var key: Array = [mi.mesh.get_rid().get_id(), mat.get_instance_id() if mat != null else 0,
				mi.cast_shadow, mi.layers, mi.visibility_range_end, mi.transparency, cell]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(mi)
	var replaced := 0
	var inverse: Transform3D = root.global_transform.affine_inverse()
	var index := 0
	for key in groups:
		var members: Array = groups[key]
		if members.size() < min_instances:
			continue
		var first := members[0] as MeshInstance3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = first.mesh
		mm.instance_count = members.size()
		# The batch sits at the centre of its parts, so visibility ranges
		# measure from there (like RiverBanks' chunks).
		var locals: Array[Transform3D] = []
		var center := Vector3.ZERO
		for m in members:
			var t: Transform3D = inverse * (m as MeshInstance3D).global_transform
			locals.append(t)
			center += t.origin
		center /= members.size()
		for i in locals.size():
			mm.set_instance_transform(i, Transform3D(locals[i].basis, locals[i].origin - center))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Batch%d_%s" % [index, first.name]
		mmi.multimesh = mm
		mmi.position = center
		mmi.material_override = first.material_override if first.material_override != null else first.get_surface_override_material(0)
		mmi.cast_shadow = first.cast_shadow
		mmi.layers = first.layers
		mmi.visibility_range_end = first.visibility_range_end
		mmi.transparency = first.transparency
		root.add_child(mmi)
		for m in members:
			(m as MeshInstance3D).visible = false
		replaced += members.size()
		index += 1
	return replaced


## Largest allowed ratio between a part's biggest and smallest scale axis.
static var max_scale_ratio: float = 1.02


static func _uniform_scale(basis: Basis) -> bool:
	var sc: Vector3 = basis.get_scale().abs()
	var lo: float = minf(sc.x, minf(sc.y, sc.z))
	var hi: float = maxf(sc.x, maxf(sc.y, sc.z))
	return lo > 0.0001 and hi / lo < max_scale_ratio
