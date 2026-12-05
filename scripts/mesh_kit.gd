class_name MeshKit
extends RefCounted
## Procedural surfaces for the cabinet hardware, built in table units.
## Profiles are 2D (side, up) for sweeps and (radius, height) for lathes, listed
## counterclockwise so the outside lies to the right of travel. Repeating a
## profile point makes a hard crease there; otherwise normals are smoothed.

# Godot treats clockwise triangles as front faces.
const FRONT := -1.0


static func _commit(verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, colors := PackedColorArray()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	if not indices.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Appends a triangle wound to face along its vertex normals.
static func _tri(indices: PackedInt32Array, verts: PackedVector3Array, normals: PackedVector3Array, a: int, b: int, c: int) -> void:
	var face := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	if face.length_squared() < 1e-12:
		return
	var facing := normals[a] + normals[b] + normals[c]
	if face.dot(facing) * FRONT >= 0.0:
		indices.append_array([a, b, c])
	else:
		indices.append_array([a, c, b])


static func _quad(indices: PackedInt32Array, verts: PackedVector3Array, normals: PackedVector3Array, a: int, b: int, c: int, d: int) -> void:
	_tri(indices, verts, normals, a, b, c)
	_tri(indices, verts, normals, a, c, d)


## Per-point outward normals of an open or closed 2D profile.
static func profile_normals(profile: PackedVector2Array, closed := false) -> PackedVector2Array:
	var count := profile.size()
	var result := PackedVector2Array()
	result.resize(count)
	for k in count:
		var before := Vector2.ZERO
		var after := Vector2.ZERO
		var prev := k - 1 if k > 0 else (count - 1 if closed else -1)
		var next := k + 1 if k < count - 1 else (0 if closed else -1)
		if prev >= 0 and profile[k].distance_squared_to(profile[prev]) > 1e-8:
			var e := profile[k] - profile[prev]
			before = Vector2(e.y, -e.x).normalized()
		if next >= 0 and profile[next].distance_squared_to(profile[k]) > 1e-8:
			var e := profile[next] - profile[k]
			after = Vector2(e.y, -e.x).normalized()
		# A repeated neighbor marks a crease, so each copy keeps its own face normal.
		if prev >= 0 and profile[k].distance_squared_to(profile[prev]) <= 1e-8:
			result[k] = after
		elif next >= 0 and profile[next].distance_squared_to(profile[k]) <= 1e-8:
			result[k] = before
		else:
			result[k] = (before + after).normalized()
	return result


## Sweeps a (side, up) profile along a 3D path. side follows the path tangent
## turned toward +orthogonal() in the table plane; up follows ups or world up.
static func sweep(path: PackedVector3Array, profile: PackedVector2Array, closed_path := false, caps := false, ups := PackedVector3Array(), closed_profile := false, mitre := true) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var n := path.size()
	if n < 2:
		return _commit(verts, normals, uvs, indices)
	var pn := profile_normals(profile, closed_profile)
	var p_count := profile.size()
	var v_along := PackedFloat32Array([0.0])
	for k in range(1, p_count):
		v_along.append(v_along[-1] + profile[k].distance_to(profile[k - 1]))
	var rings := n + (1 if closed_path else 0)
	var travelled := 0.0
	var frames: Array = []
	for i in n:
		var prev := path[i - 1] if i > 0 else (path[n - 1] if closed_path else path[i])
		var next := path[i + 1] if i < n - 1 else (path[0] if closed_path else path[i])
		var tangent := (next - prev).normalized()
		var up := ups[i] if not ups.is_empty() else Vector3.UP
		up = (up - tangent * up.dot(tangent)).normalized()
		var side := up.cross(tangent).normalized()
		var stretch := 1.0
		if mitre and (i > 0 or closed_path) and (i < n - 1 or closed_path):
			var seg := (path[i] - prev).normalized()
			var seg_side := up.cross(seg).normalized()
			stretch = 1.0 / maxf(0.45, side.dot(seg_side))
		frames.append([side, up, tangent, stretch])
	for ring in rings:
		var i := ring % n
		if ring > 0:
			travelled += path[i].distance_to(path[(ring - 1) % n])
		var side: Vector3 = frames[i][0]
		var up: Vector3 = frames[i][1]
		var stretch: float = frames[i][3]
		for k in p_count:
			verts.append(path[i] + side * profile[k].x * stretch + up * profile[k].y)
			normals.append((side * pn[k].x + up * pn[k].y).normalized())
			uvs.append(Vector2(travelled, v_along[k]))
	var spans := p_count if closed_profile else p_count - 1
	for ring in rings - 1:
		for k in spans:
			var k2 := (k + 1) % p_count
			if profile[k].distance_squared_to(profile[k2]) <= 1e-8:
				continue
			var a := ring * p_count + k
			var b := (ring + 1) * p_count + k
			_quad(indices, verts, normals, a, b, (ring + 1) * p_count + k2, ring * p_count + k2)
	if caps and not closed_path:
		var outline := PackedVector2Array()
		for k in p_count:
			if outline.is_empty() or outline[-1].distance_squared_to(profile[k]) > 1e-8:
				outline.append(profile[k])
		if outline.size() > 2 and outline[0].distance_squared_to(outline[-1]) <= 1e-8:
			outline.remove_at(outline.size() - 1)
		var fan := Geometry2D.triangulate_polygon(outline)
		for end in 2:
			var i := 0 if end == 0 else n - 1
			var side: Vector3 = frames[i][0]
			var up: Vector3 = frames[i][1]
			var facing: Vector3 = -frames[i][2] if end == 0 else frames[i][2]
			var base := verts.size()
			for point in outline:
				verts.append(path[i] + side * point.x + up * point.y)
				normals.append(facing)
				uvs.append(point)
			for t in range(0, fan.size(), 3):
				_tri(indices, verts, normals, base + fan[t], base + fan[t + 1], base + fan[t + 2])
	return _commit(verts, normals, uvs, indices)


## A round wire along a 3D path. Frames are parallel-transported, so loops
## and climbing helices keep a constant section.
static func tube(path: PackedVector3Array, radius: float, sides := 8, closed := false) -> ArrayMesh:
	var ups := PackedVector3Array()
	var n := path.size()
	if n < 2:
		return ArrayMesh.new()
	var t0 := (path[1] - path[0]).normalized()
	var ref := Vector3.UP if absf(t0.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var normal := (ref - t0 * ref.dot(t0)).normalized()
	var previous := t0
	for i in n:
		var prev := path[i - 1] if i > 0 else (path[n - 1] if closed else path[i])
		var next := path[i + 1] if i < n - 1 else (path[0] if closed else path[i])
		var tangent := (next - prev).normalized()
		var axis := previous.cross(tangent)
		if axis.length_squared() > 1e-10:
			normal = normal.rotated(axis.normalized(), previous.angle_to(tangent))
		normal = (normal - tangent * normal.dot(tangent)).normalized()
		ups.append(normal)
		previous = tangent
	return sweep(path, circle(radius, sides), closed, not closed, ups, true, false)


static func circle(radius: float, sides: int, start := 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for s in sides:
		var a := start + TAU * s / sides
		points.append(Vector2(cos(a), sin(a)) * radius)
	return points


## Revolves a (radius, height) profile around +Y.
static func lathe(profile: PackedVector2Array, segments := 32) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var pn := profile_normals(profile)
	var p_count := profile.size()
	var reach := 0.001
	for point in profile:
		reach = maxf(reach, point.x)
	for s in segments + 1:
		var a := TAU * s / segments
		var c := cos(a)
		var d := sin(a)
		for k in p_count:
			var r := profile[k].x
			verts.append(Vector3(c * r, profile[k].y, d * r))
			normals.append(Vector3(c * pn[k].x, pn[k].y, d * pn[k].x).normalized())
			# Flat faces map across the disc (for printed caps); sides wrap around.
			uvs.append(Vector2(c, d) * r / (2.0 * reach) + Vector2.ONE * 0.5 if absf(pn[k].y) > 0.7 else Vector2(float(s) / segments, profile[k].y))
	for s in segments:
		for k in p_count - 1:
			if profile[k].distance_squared_to(profile[k + 1]) <= 1e-8:
				continue
			var a := s * p_count + k
			var b := (s + 1) * p_count + k
			_quad(indices, verts, normals, a, b, b + 1, a + 1)
	return _commit(verts, normals, uvs, indices)


static func torus(major: float, minor: float, segments := 32, sides := 10) -> ArrayMesh:
	var ring := PackedVector2Array()
	for s in sides + 1:
		var a := -PI * 0.5 + TAU * s / sides
		ring.append(Vector2(major, 0) + Vector2(cos(a), sin(a)) * minor)
	return lathe(ring, segments)


## A slab extruded from a closed table-plane outline with a rounded top edge.
## Outline points are table (x, y); the slab spans bottom..top in elevation.
static func slab(outline: PackedVector2Array, bottom: float, top: float, bevel := 2.0, steps := 4, top_uv_scale := Vector2.ONE) -> ArrayMesh:
	var path := _outward(outline)
	var profile := PackedVector2Array([Vector2(0, bottom), Vector2(0, top - bevel)])
	for s in range(1, steps + 1):
		var a := PI * 0.5 * s / steps
		profile.append(Vector2(-bevel + bevel * cos(a), top - bevel + bevel * sin(a)))
	var path3 := PackedVector3Array()
	for p in path:
		path3.append(Vector3(p.x, 0, p.y))
	var walls := sweep(path3, profile, true, false)
	# Flat top, inset to meet the bevel.
	var inner := PackedVector2Array()
	for i in path.size():
		var prev := path[i - 1]
		var next := path[(i + 1) % path.size()]
		var t := (next - prev).normalized()
		var side := t.orthogonal()
		var seg_side := (path[i] - prev).normalized().orthogonal()
		inner.append(path[i] - side * bevel / maxf(0.45, side.dot(seg_side)))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var lo := Vector2(INF, INF)
	for p in inner:
		lo = lo.min(p)
	for p in inner:
		verts.append(Vector3(p.x, top, p.y))
		normals.append(Vector3.UP)
		uvs.append((p - lo) * top_uv_scale)
	var fan := Geometry2D.triangulate_polygon(inner)
	for t in range(0, fan.size(), 3):
		_tri(indices, verts, normals, fan[t], fan[t + 1], fan[t + 2])
	return merge([walls, _commit(verts, normals, uvs, indices)])


## Concatenates single-surface meshes into one surface.
static func merge(meshes: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for mesh: ArrayMesh in meshes:
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var arrays := mesh.surface_get_arrays(0)
		var base := verts.size()
		verts.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		var mesh_uvs = arrays[Mesh.ARRAY_TEX_UV]
		if mesh_uvs == null or mesh_uvs.size() != arrays[Mesh.ARRAY_VERTEX].size():
			mesh_uvs = PackedVector2Array()
			mesh_uvs.resize(arrays[Mesh.ARRAY_VERTEX].size())
		uvs.append_array(mesh_uvs)
		for index in arrays[Mesh.ARRAY_INDEX]:
			indices.append(base + index)
	return _commit(verts, normals, uvs, indices)


## Orders a closed outline so +orthogonal() of its travel points outward.
static func _outward(outline: PackedVector2Array) -> PackedVector2Array:
	var area := 0.0
	for i in outline.size():
		area += outline[i - 1].cross(outline[i])
	# In table coordinates (+y toward the player) orthogonal() points outward
	# for a positive shoelace sum.
	if area < 0.0:
		var reversed := outline.duplicate()
		reversed.reverse()
		return reversed
	return outline


## Outline grown by delta with round joins (negative shrinks), at fine arc resolution.
static func offset(outline: PackedVector2Array, delta: float, round_join := true) -> PackedVector2Array:
	var scale := 64.0
	var scaled := PackedVector2Array()
	for p in outline:
		scaled.append(p * scale)
	var shapes := Geometry2D.offset_polygon(scaled, delta * scale, Geometry2D.JOIN_ROUND if round_join else Geometry2D.JOIN_MITER)
	if shapes.is_empty():
		return PackedVector2Array()
	var best: PackedVector2Array = shapes[0]
	for shape in shapes:
		if shape.size() > best.size():
			best = shape
	var result := PackedVector2Array()
	for p in best:
		result.append(p / scale)
	return _resample_closed(result, clampf(absf(delta) * 0.3, 0.4, 2.0))


## Rounds every corner of a polygon with the given radius.
static func fillet(outline: PackedVector2Array, radius: float) -> PackedVector2Array:
	var inner := offset(outline, -radius, false)
	return offset(inner, radius, true) if inner.size() > 2 else outline


static func _resample_closed(points: PackedVector2Array, min_step: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in points:
		if result.is_empty() or result[-1].distance_to(p) >= min_step:
			result.append(p)
	if result.size() > 3 and result[-1].distance_to(result[0]) < min_step:
		result.remove_at(result.size() - 1)
	return result


## Lifts a table-plane polyline to a constant elevation.
static func lift(points: PackedVector2Array, height: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	for p in points:
		result.append(Vector3(p.x, height, p.y))
	return result


## Rounded rectangle centered at the origin of the table plane.
static func rounded_rect(size: Vector2, radius: float, steps := 5) -> PackedVector2Array:
	var points := PackedVector2Array()
	var half := size * 0.5 - Vector2.ONE * radius
	var corners := [Vector2(half.x, half.y), Vector2(-half.x, half.y), Vector2(-half.x, -half.y), Vector2(half.x, -half.y)]
	for c in 4:
		for s in steps + 1:
			var a := PI * 0.5 * (c + float(s) / steps)
			points.append(corners[c] + Vector2(cos(a), sin(a)) * radius)
	return points


## Flat polygon with UVs normalized across its bounds (for inserts and decals).
static func decal(outline: PackedVector2Array, height: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in outline:
		lo = lo.min(p)
		hi = hi.max(p)
	var span := (hi - lo).max(Vector2.ONE * 0.001)
	for p in outline:
		verts.append(Vector3(p.x, height, p.y))
		normals.append(Vector3.UP)
		uvs.append((p - lo) / span)
	var fan := Geometry2D.triangulate_polygon(outline)
	for t in range(0, fan.size(), 3):
		_tri(indices, verts, normals, fan[t], fan[t + 1], fan[t + 2])
	return _commit(verts, normals, uvs, indices)
