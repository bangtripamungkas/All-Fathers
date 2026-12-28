class_name HomeMeshKit
extends RefCounted
## Collects simple shapes (boxes, cylinders, spheres, quads) into ONE
## ArrayMesh with one surface per material, for the 1.1 home builder.
## Every shape can carry a vertex colour, so one material (plaster, wood,
## paint...) serves many colours: few surfaces = few draw calls on weak
## tablets. Positions are in the kit's local space; shapes can be placed
## with a transform (`push` / `pop` keep a stack, like a turtle).

var _groups := {}   # Material -> {v, n, uv, c, i}
var _order: Array[Material] = []
var _stack: Array[Transform3D] = [Transform3D.IDENTITY]


func is_empty() -> bool:
	return _order.is_empty()


## Starts a sub-space: following shapes are placed relative to `xf`.
func push(xf: Transform3D) -> void:
	_stack.append(_stack.back() * xf)


func push_at(pos: Vector3, yaw_deg: float = 0.0) -> void:
	push(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos))


func pop() -> void:
	if _stack.size() > 1:
		_stack.pop_back()


static func xform(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos)


# --- shapes -----------------------------------------------------------------

## Axis-aligned box (in the current space) of `size` centred at `pos`.
func box(mat: Material, size: Vector3, pos: Vector3, color: Color = Color.WHITE, rot_deg: Vector3 = Vector3.ZERO) -> void:
	_box(mat, size, xform(pos, rot_deg), color)


## Box between two corners (any order).
func box_mm(mat: Material, a: Vector3, b: Vector3, color: Color = Color.WHITE) -> void:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	if (hi - lo).x <= 0.0001 or (hi - lo).y <= 0.0001 or (hi - lo).z <= 0.0001:
		return
	_box(mat, hi - lo, Transform3D(Basis(), (lo + hi) * 0.5), color)


## A beam of square section `thick` from a to b (any direction).
func beam(mat: Material, a: Vector3, b: Vector3, thick: float, color: Color = Color.WHITE) -> void:
	var d: Vector3 = b - a
	var length: float = d.length()
	if length < 0.0001:
		return
	var y: Vector3 = d / length
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y).normalized()
	_box(mat, Vector3(thick, length, thick), Transform3D(Basis(x, y, z), (a + b) * 0.5), color)


func _box(mat: Material, size: Vector3, xf: Transform3D, color: Color) -> void:
	var h: Vector3 = size * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var c: Vector3 = n * h
		var hu: Vector3 = u * h
		var hv: Vector3 = v * h
		var hul: float = absf(hu.x + hu.y + hu.z)
		var hvl: float = absf(hv.x + hv.y + hv.z)
		quad(mat, xf * (c - hu - hv), xf * (c + hu - hv), xf * (c + hu + hv), xf * (c - hu + hv), color,
				Vector2(hul * 2.0, hvl * 2.0), true)


## Quad a-b-c-d (counter-clockwise seen from the front), in the current
## space unless `already_world` (used by _box after its own transform).
func quad(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color = Color.WHITE,
		uv_size: Vector2 = Vector2.ONE, already_local: bool = false) -> void:
	var top: Transform3D = _stack.back()
	if not already_local or top != Transform3D.IDENTITY:
		a = top * a
		b = top * b
		c = top * c
		d = top * d
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		n = (c - a).cross(d - a)
	n = n.normalized()
	var g := _group(mat)
	var base: int = (g.v as PackedVector3Array).size()
	for p in [a, b, c, d]:
		g.v.append(p)
		g.n.append(n)
		g.c.append(color)
	g.uv.append(Vector2(0, uv_size.y))
	g.uv.append(Vector2(uv_size.x, uv_size.y))
	g.uv.append(Vector2(uv_size.x, 0))
	g.uv.append(Vector2(0, 0))
	# Godot front faces are clockwise: a, c, b / a, d, c.
	for idx in [0, 2, 1, 0, 3, 2]:
		g.i.append(base + idx)


func tri(mat: Material, a: Vector3, b: Vector3, c: Vector3, color: Color = Color.WHITE) -> void:
	var top: Transform3D = _stack.back()
	a = top * a
	b = top * b
	c = top * c
	var n: Vector3 = (b - a).cross(c - a).normalized()
	var g := _group(mat)
	var base: int = (g.v as PackedVector3Array).size()
	for p in [a, b, c]:
		g.v.append(p)
		g.n.append(n)
		g.c.append(color)
		g.uv.append(Vector2(p.x, p.z))
	for idx in [0, 2, 1]:
		g.i.append(base + idx)


## Upright cylinder / cone (bottom radius r0, top radius r1) standing on
## `pos` (its base centre), optionally rotated.
func cyl(mat: Material, r0: float, r1: float, height: float, pos: Vector3, color: Color = Color.WHITE,
		segments: int = 10, rot_deg: Vector3 = Vector3.ZERO, caps: bool = true) -> void:
	var xf: Transform3D = _stack.back() * xform(pos, rot_deg)
	var g := _group(mat)
	var slope: float = (r0 - r1) / maxf(height, 0.0001)
	for s in segments:
		var a0: float = TAU * s / segments
		var a1: float = TAU * (s + 1) / segments
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		var n0: Vector3 = xf.basis * Vector3(d0.x, slope, d0.z)
		var n1: Vector3 = xf.basis * Vector3(d1.x, slope, d1.z)
		var base: int = (g.v as PackedVector3Array).size()
		var pts := [d0 * r0, d1 * r0, d1 * r1 + Vector3(0, height, 0), d0 * r1 + Vector3(0, height, 0)]
		var ns := [n0, n1, n1, n0]
		for k in 4:
			g.v.append(xf * (pts[k] as Vector3))
			g.n.append((ns[k] as Vector3).normalized())
			g.c.append(color)
		g.uv.append(Vector2(float(s) / segments, 1))
		g.uv.append(Vector2(float(s + 1) / segments, 1))
		g.uv.append(Vector2(float(s + 1) / segments, 0))
		g.uv.append(Vector2(float(s) / segments, 0))
		for idx in [0, 2, 1, 0, 3, 2]:
			g.i.append(base + idx)
		if caps:
			if r1 > 0.0001:
				_cap_tri(g, xf, Vector3(0, height, 0), d0 * r1 + Vector3(0, height, 0), d1 * r1 + Vector3(0, height, 0), Vector3.UP, color)
			if r0 > 0.0001:
				_cap_tri(g, xf, Vector3.ZERO, d1 * r0, d0 * r0, Vector3.DOWN, color)


func _cap_tri(g: Dictionary, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, n: Vector3, color: Color) -> void:
	var base: int = (g.v as PackedVector3Array).size()
	var wn: Vector3 = (xf.basis * n).normalized()
	for p in [a, b, c]:
		g.v.append(xf * (p as Vector3))
		g.n.append(wn)
		g.c.append(color)
		g.uv.append(Vector2((p as Vector3).x, (p as Vector3).z))
	# Winding so the face points along n.
	var wa: Vector3 = xf * a
	var wb: Vector3 = xf * b
	var wc: Vector3 = xf * c
	if (wb - wa).cross(wc - wa).dot(wn) > 0.0:
		for idx in [0, 2, 1]:
			g.i.append(base + idx)
	else:
		for idx in [0, 1, 2]:
			g.i.append(base + idx)


## A horizontal cylinder from a to b.
func rod(mat: Material, a: Vector3, b: Vector3, radius: float, color: Color = Color.WHITE, segments: int = 8) -> void:
	var d: Vector3 = b - a
	var length: float = d.length()
	if length < 0.0001:
		return
	var y: Vector3 = d / length
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y).normalized()
	push(Transform3D(Basis(x, y, z), a))
	cyl(mat, radius, radius, length, Vector3.ZERO, color, segments)
	pop()


## Ellipsoid: a sphere of radius 1 scaled by `scale`, centred at `pos`.
func sphere(mat: Material, pos: Vector3, scale: Vector3, color: Color = Color.WHITE, segments: int = 10, rings: int = 6) -> void:
	var xf: Transform3D = _stack.back() * Transform3D(Basis(), pos)
	var g := _group(mat)
	var base: int = (g.v as PackedVector3Array).size()
	for r in rings + 1:
		var phi: float = PI * r / rings
		for s in segments + 1:
			var th: float = TAU * s / segments
			var unit := Vector3(sin(phi) * sin(th), cos(phi), sin(phi) * cos(th))
			g.v.append(xf * (unit * scale))
			g.n.append((xf.basis * (unit / scale)).normalized())
			g.c.append(color)
			g.uv.append(Vector2(float(s) / segments, float(r) / rings))
	for r in rings:
		for s in segments:
			var i0: int = base + r * (segments + 1) + s
			var i1: int = i0 + segments + 1
			for idx in [i0, i0 + 1, i1, i1, i0 + 1, i1 + 1]:
				g.i.append(idx)


## Hip roof (four slopes) over the rectangle (x0,z0)-(x1,z1) at eave height
## `y`, rising `rise` to a ridge along the longer side.
func hip_roof(mat: Material, x0: float, z0: float, x1: float, z1: float, y: float, rise: float, color: Color = Color.WHITE) -> void:
	var w: float = x1 - x0
	var d: float = z1 - z0
	var a := Vector3(x0, y, z0)
	var b := Vector3(x1, y, z0)
	var c := Vector3(x1, y, z1)
	var e := Vector3(x0, y, z1)
	if w >= d:
		var inset: float = d * 0.5
		var r0 := Vector3(x0 + inset, y + rise, (z0 + z1) * 0.5)
		var r1 := Vector3(x1 - inset, y + rise, (z0 + z1) * 0.5)
		quad(mat, e, c, r1, r0, color)       # south slope (+z)
		quad(mat, b, a, r0, r1, color)       # north slope
		tri(mat, a, e, r0, color)            # west hip
		tri(mat, c, b, r1, color)            # east hip
	else:
		var inset2: float = w * 0.5
		var s0 := Vector3((x0 + x1) * 0.5, y + rise, z0 + inset2)
		var s1 := Vector3((x0 + x1) * 0.5, y + rise, z1 - inset2)
		quad(mat, c, b, s0, s1, color)       # east slope
		quad(mat, a, e, s1, s0, color)       # west slope
		tri(mat, b, a, s0, color)            # north hip
		tri(mat, e, c, s1, color)            # south hip
	# Underside so the eaves are not see-through from below.
	quad(mat, a, b, c, e, color * Color(0.6, 0.6, 0.6, 1))


# --- output -----------------------------------------------------------------

func _group(mat: Material) -> Dictionary:
	if not _groups.has(mat):
		_groups[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
				"c": PackedColorArray(), "i": PackedInt32Array()}
		_order.append(mat)
	return _groups[mat]


## Builds the ArrayMesh (one surface per material, in first-use order).
func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat in _order:
		var g: Dictionary = _groups[mat]
		if (g.i as PackedInt32Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		arrays[Mesh.ARRAY_NORMAL] = g.n
		arrays[Mesh.ARRAY_TEX_UV] = g.uv
		arrays[Mesh.ARRAY_COLOR] = g.c
		arrays[Mesh.ARRAY_INDEX] = g.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh


func get_aabb() -> AABB:
	var first := true
	var box := AABB()
	for mat in _order:
		for p in (_groups[mat].v as PackedVector3Array):
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	return box
