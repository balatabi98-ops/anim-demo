@tool
class_name BalaFracture
extends RefCounted
## Voronoi fracture for Godot 4 meshes.
##
## Splits a mesh into convex pieces ("Voronoi cells"). The outside of every piece
## keeps the UVs of the original mesh where it can, and the new cut faces get
## their own surface so you can give them an "interior" material.
## [br][br]
## Works on the [b]convex hull[/b] of the mesh. Boxes, walls, planks, crates,
## pillars, barrels and rocks fracture perfectly. A concave mesh (an "L" shape,
## a chair) is filled in like it was wrapped in plastic: split such objects into
## several convex [BalaDestructible] nodes instead.
## [codeblock]
## var data := BalaFracture.fracture($Wall.mesh, 24, 1234)
## print(data.get_piece_count())
## [/codeblock]

## Largest number of pieces one call can make.
const MAX_PIECES := 128


## Fractures [param mesh] into about [param piece_count] pieces.
## [br][br]
## [param options] keys (all optional):[br]
## - [code]impact_point[/code] (Vector3, mesh space): put more, smaller pieces here.[br]
## - [code]impact_bias[/code] (float 0..1): share of seed points placed near [code]impact_point[/code].[br]
## - [code]impact_radius[/code] (float): spread of those points (default: 25% of the mesh size).[br]
## - [code]interior_uv_scale[/code] (float): UV scale of the cut faces (default 1.0).[br]
## - [code]max_hull_points[/code] (int): detail of the convex hull (default 96).[br]
## Returns [code]null[/code] when the mesh has no volume.
static func fracture(mesh: Mesh, piece_count: int, rng_seed: int = 0, options: Dictionary = {}) -> BalaFractureData:
	if mesh == null:
		push_error("BalaFracture: mesh is null.")
		return null
	piece_count = clampi(piece_count, 1, MAX_PIECES)
	var impact_point: Vector3 = options.get("impact_point", Vector3.INF)
	var impact_bias: float = clampf(float(options.get("impact_bias", 0.0)), 0.0, 1.0)
	var interior_uv_scale: float = float(options.get("interior_uv_scale", 1.0))
	var max_hull_points: int = maxi(int(options.get("max_hull_points", 96)), 8)

	var tri_pos := PackedVector3Array()
	var tri_uv := PackedVector2Array()
	_collect_triangles(mesh, tri_pos, tri_uv)
	if tri_pos.size() < 9:
		push_error("BalaFracture: mesh has no triangles.")
		return null

	var aabb := _points_aabb(tri_pos)
	var size := aabb.get_longest_axis_size()
	if size <= 0.0:
		push_error("BalaFracture: mesh has zero size.")
		return null
	var eps := maxf(size * 1e-4, 1e-5)

	var hull_points := _hull_input_points(tri_pos, mesh, max_hull_points, eps)
	var hull_planes := _convex_hull_planes(hull_points, eps)
	if hull_planes.size() < 4:
		push_error("BalaFracture: mesh is flat (no volume), cannot fracture it.")
		return null

	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var impact_radius: float = float(options.get("impact_radius", size * 0.25))
	var seeds := _make_seeds(hull_planes, _points_aabb(hull_points), piece_count, rng, impact_point, impact_bias, impact_radius, size, eps)

	var plane_tris := {}  # hull plane index -> matching original triangles (filled lazily)
	var hull_box := _points_aabb(hull_points).grow(size * 0.02 + eps)

	var data := BalaFractureData.new()
	data.source_aabb = aabb
	data.random_seed = rng_seed
	for i in seeds.size():
		var cell := _compute_cell(i, seeds, hull_planes, hull_box, eps)
		if cell.is_empty():
			continue
		_add_piece(data, cell[0], cell[1], cell[2], cell[3], plane_tris, tri_pos, tri_uv, size, eps, interior_uv_scale)
	if data.get_piece_count() == 0:
		push_error("BalaFracture: no pieces were made.")
		return null
	return data


# ----------------------------------------------------------------------------
# Mesh input
# ----------------------------------------------------------------------------

static func _collect_triangles(mesh: Mesh, out_pos: PackedVector3Array, out_uv: PackedVector2Array) -> void:
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = PackedVector2Array()
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			uvs = arrays[Mesh.ARRAY_TEX_UV]
		var has_uv := uvs.size() == verts.size()
		var indices: PackedInt32Array = PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			for k in range(0, verts.size() - 2, 3):
				for m in 3:
					out_pos.append(verts[k + m])
					out_uv.append(uvs[k + m] if has_uv else Vector2.ZERO)
		else:
			for k in range(0, indices.size() - 2, 3):
				for m in 3:
					var idx := indices[k + m]
					out_pos.append(verts[idx])
					out_uv.append(uvs[idx] if has_uv else Vector2.ZERO)


static func _points_aabb(points: PackedVector3Array) -> AABB:
	if points.is_empty():
		return AABB()
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	return box


static func _dedupe_points(points: PackedVector3Array, eps: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var cell := eps * 4.0
	var grid := {}
	for p in points:
		var key := Vector3i((p / cell).round())
		var dup := false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					var k := key + Vector3i(dx, dy, dz)
					if grid.has(k):
						for q in grid[k]:
							if p.distance_to(q) <= eps:
								dup = true
								break
					if dup:
						break
				if dup:
					break
			if dup:
				break
		if not dup:
			out.append(p)
			if grid.has(key):
				grid[key].append(p)
			else:
				grid[key] = [p]
	return out


static func _hull_input_points(tri_pos: PackedVector3Array, mesh: Mesh, max_points: int, eps: float) -> PackedVector3Array:
	var pts := _dedupe_points(tri_pos, eps)
	if pts.size() <= max_points:
		return pts
	# Even spread of points over the surface keeps curved shapes round.
	return _farthest_point_sample(pts, max_points)


static func _farthest_point_sample(points: PackedVector3Array, count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var dist := PackedFloat32Array()
	dist.resize(points.size())
	dist.fill(INF)
	var current := 0
	for _n in count:
		out.append(points[current])
		var best := -1.0
		var best_i := 0
		for i in points.size():
			var d := points[i].distance_squared_to(points[current])
			if d < dist[i]:
				dist[i] = d
			if dist[i] > best:
				best = dist[i]
				best_i = i
		current = best_i
	return out


# ----------------------------------------------------------------------------
# Convex hull (incremental) -> outward planes
# ----------------------------------------------------------------------------

static func _convex_hull_planes(points: PackedVector3Array, eps: float) -> Array[Plane]:
	var result: Array[Plane] = []
	var n := points.size()
	if n < 4:
		return result
	# Initial tetrahedron from extreme points.
	var i0 := 0
	var i1 := -1
	var best := 0.0
	for i in n:
		var d := points[i].distance_squared_to(points[i0])
		if d > best:
			best = d
			i1 = i
	if i1 < 0 or best <= eps * eps:
		return result
	var i2 := -1
	best = 0.0
	var line_dir := (points[i1] - points[i0]).normalized()
	for i in n:
		var v := points[i] - points[i0]
		var d := (v - line_dir * v.dot(line_dir)).length_squared()
		if d > best:
			best = d
			i2 = i
	if i2 < 0 or best <= eps * eps:
		return result
	var i3 := -1
	best = 0.0
	var base_n := (points[i1] - points[i0]).cross(points[i2] - points[i0]).normalized()
	for i in n:
		var d := absf((points[i] - points[i0]).dot(base_n))
		if d > best:
			best = d
			i3 = i
	if i3 < 0 or best <= eps:
		return result

	var inside := (points[i0] + points[i1] + points[i2] + points[i3]) * 0.25
	var faces: Array[PackedInt32Array] = []
	for f in [[i0, i1, i2], [i0, i1, i3], [i0, i2, i3], [i1, i2, i3]]:
		faces.append(_oriented_face(points, f[0], f[1], f[2], inside))

	for p in n:
		if p == i0 or p == i1 or p == i2 or p == i3:
			continue
		var pt := points[p]
		var visible: Array[int] = []
		for f in faces.size():
			var face := faces[f]
			var pl := Plane(points[face[0]], points[face[1]], points[face[2]])
			if pl.distance_to(pt) > eps:
				visible.append(f)
		if visible.is_empty():
			continue
		# Directed edges of visible faces; horizon = edges whose twin is not visible.
		var edges := {}
		for f in visible:
			var face := faces[f]
			for k in 3:
				edges[Vector2i(face[k], face[(k + 1) % 3])] = true
		var horizon: Array[Vector2i] = []
		for e in edges.keys():
			if not edges.has(Vector2i(e.y, e.x)):
				horizon.append(e)
		visible.sort()
		for k in range(visible.size() - 1, -1, -1):
			faces.remove_at(visible[k])
		for e in horizon:
			faces.append(PackedInt32Array([e.x, e.y, p]))

	for face in faces:
		var a := points[face[0]]
		var b := points[face[1]]
		var c := points[face[2]]
		var cr := (b - a).cross(c - a)
		if cr.length_squared() <= 1e-20:
			continue
		var pl := Plane(a, b, c)
		var dup := false
		for q in result:
			if q.normal.dot(pl.normal) > 0.99999 and absf(q.d - pl.d) < eps:
				dup = true
				break
		if not dup:
			result.append(pl)
	return result


# Returns the face indices ordered so Plane(a, b, c) points away from [param inside].
static func _oriented_face(points: PackedVector3Array, a: int, b: int, c: int, inside: Vector3) -> PackedInt32Array:
	var pl := Plane(points[a], points[b], points[c])
	if pl.distance_to(inside) > 0.0:
		return PackedInt32Array([a, c, b])
	return PackedInt32Array([a, b, c])


# ----------------------------------------------------------------------------
# Seeds
# ----------------------------------------------------------------------------

static func _inside_hull(p: Vector3, planes: Array[Plane], margin: float) -> bool:
	for pl in planes:
		if pl.distance_to(p) > -margin:
			return false
	return true


static func _make_seeds(planes: Array[Plane], box: AABB, count: int, rng: RandomNumberGenerator, impact: Vector3, bias: float, impact_radius: float, size: float, eps: float) -> PackedVector3Array:
	var seeds := PackedVector3Array()
	var margin := eps * 10.0
	var min_dist := size * 0.02
	var use_impact := bias > 0.0 and impact.is_finite()
	if use_impact:
		# Pull the impact point inside the mesh so seeds can land around it.
		var center := box.get_center()
		for _k in 16:
			if _inside_hull(impact, planes, margin):
				break
			impact = impact.lerp(center, 0.25)
	var attempts := 0
	while seeds.size() < count and attempts < count * 200:
		attempts += 1
		var p: Vector3
		if use_impact and rng.randf() < bias:
			p = impact + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * impact_radius * 0.5
		else:
			p = box.position + Vector3(rng.randf(), rng.randf(), rng.randf()) * box.size
		if not _inside_hull(p, planes, margin):
			continue
		var too_close := false
		for q in seeds:
			if q.distance_to(p) < min_dist:
				too_close = true
				break
		if not too_close:
			seeds.append(p)
	if seeds.is_empty():
		seeds.append(box.get_center())
	return seeds



# ----------------------------------------------------------------------------
# Voronoi cell
# ----------------------------------------------------------------------------

const _KIND_BOX := 0
const _KIND_CUT := 1
const _KIND_HULL := 2

# Returns [points, planes, kinds, hull_index_of_plane] for seed i, or [] when empty.
# Starts from a box and the nearest neighbours, then only adds the planes that
# really cut the cell. Much faster than intersecting all planes at once.
static func _compute_cell(i: int, seeds: PackedVector3Array, hull_planes: Array[Plane], box: AABB, eps: float) -> Array:
	var si := seeds[i]
	var planes: Array[Plane] = []
	var kinds := PackedInt32Array()
	var refs := PackedInt32Array()
	for k in 6:
		var axis := k % 3
		var n := Vector3.ZERO
		n[axis] = 1.0 if k < 3 else -1.0
		var p := box.end if k < 3 else box.position
		planes.append(Plane(n, p))
		kinds.append(_KIND_BOX)
		refs.append(-1)
	# Neighbours sorted by distance.
	var order := []
	for j in seeds.size():
		if j != i and seeds[j].distance_squared_to(si) > eps * eps:
			order.append([seeds[j].distance_squared_to(si), j])
	order.sort_custom(func(a, b): return a[0] < b[0])
	var bisectors: Array[Plane] = []
	for o in order:
		var sj := seeds[o[1]]
		bisectors.append(Plane((sj - si).normalized(), (si + sj) * 0.5))
	var used := {}
	for k in mini(12, bisectors.size()):
		planes.append(bisectors[k])
		kinds.append(_KIND_CUT)
		refs.append(k)
		used[k] = true
	var pts := Geometry3D.compute_convex_mesh_points(planes)
	for _iter in 8:
		var added := false
		for k in bisectors.size():
			if used.has(k):
				continue
			if _plane_cuts(bisectors[k], pts, eps):
				planes.append(bisectors[k])
				kinds.append(_KIND_CUT)
				refs.append(k)
				used[k] = true
				added = true
		if not added:
			break
		pts = Geometry3D.compute_convex_mesh_points(planes)
	if pts.size() < 4:
		return []
	# Clip by the mesh hull.
	var hull_added := false
	for h in hull_planes.size():
		if _plane_cuts(hull_planes[h], pts, eps):
			planes.append(hull_planes[h])
			kinds.append(_KIND_HULL)
			refs.append(h)
			hull_added = true
	if hull_added:
		pts = Geometry3D.compute_convex_mesh_points(planes)
	pts = _dedupe_points(pts, eps)
	if pts.size() < 4:
		return []
	return [pts, planes, kinds, refs]


static func _plane_cuts(pl: Plane, pts: PackedVector3Array, eps: float) -> bool:
	for p in pts:
		if pl.distance_to(p) > eps:
			return true
	return false

# ----------------------------------------------------------------------------
# UV transfer
# ----------------------------------------------------------------------------

# The original triangles lying on (or close to) a hull plane.
static func _match_plane_to_triangles(pl: Plane, tri_pos: PackedVector3Array, size: float) -> PackedInt32Array:
	var list := PackedInt32Array()
	for t in tri_pos.size() / 3:
		var a := tri_pos[t * 3]
		var b := tri_pos[t * 3 + 1]
		var c := tri_pos[t * 3 + 2]
		var cr := (b - a).cross(c - a)
		if cr.length_squared() <= 1e-20:
			continue
		# Godot front faces wind clockwise, so the geometric normal points inward.
		if -cr.normalized().dot(pl.normal) > 0.7 and absf(pl.distance_to((a + b + c) / 3.0)) < size * 0.1:
			list.append(t)
	return list


static func _uv_from_triangles(p: Vector3, tris: PackedInt32Array, tri_pos: PackedVector3Array, tri_uv: PackedVector2Array, fallback: Vector2) -> Vector2:
	var best_score := INF
	var best_uv := fallback
	for t in tris:
		var a := tri_pos[t * 3]
		var b := tri_pos[t * 3 + 1]
		var c := tri_pos[t * 3 + 2]
		var v0 := b - a
		var v1 := c - a
		var v2 := p - a
		var d00 := v0.dot(v0)
		var d01 := v0.dot(v1)
		var d11 := v1.dot(v1)
		var d20 := v2.dot(v0)
		var d21 := v2.dot(v1)
		var denom := d00 * d11 - d01 * d01
		if absf(denom) < 1e-20:
			continue
		var v := (d11 * d20 - d01 * d21) / denom
		var w := (d00 * d21 - d01 * d20) / denom
		var u := 1.0 - v - w
		var outside := maxf(0.0, -minf(u, minf(v, w)))
		var n := v0.cross(v1).normalized()
		var score := absf(v2.dot(n)) + outside * sqrt(maxf(d00, d11))
		if score < best_score:
			best_score = score
			# Clamp to the triangle so far-away pieces of curved meshes stay sane.
			var cu := maxf(u, 0.0)
			var cv := maxf(v, 0.0)
			var cw := maxf(w, 0.0)
			if outside < 1e-4:
				cu = u
				cv = v
				cw = w
			var s := cu + cv + cw
			if s <= 0.0:
				continue
			best_uv = (tri_uv[t * 3] * cu + tri_uv[t * 3 + 1] * cv + tri_uv[t * 3 + 2] * cw) / s
	return best_uv


# ----------------------------------------------------------------------------
# Piece building
# ----------------------------------------------------------------------------

static func _plane_basis(n: Vector3) -> Array:
	var u: Vector3
	if absf(n.y) < 0.99:
		u = n.cross(Vector3.UP).normalized()
	else:
		u = n.cross(Vector3.RIGHT).normalized()
	var v := n.cross(u).normalized()
	return [u, v]


static func _add_piece(data: BalaFractureData, cell_pts: PackedVector3Array, planes: Array[Plane], kinds: PackedInt32Array, refs: PackedInt32Array, plane_tris: Dictionary, tri_pos: PackedVector3Array, tri_uv: PackedVector2Array, size: float, eps: float, interior_uv_scale: float) -> void:
	var pts := cell_pts
	var face_eps := eps * 4.0 + 1e-5
	# Faces: [plane_index, ordered points (counter-clockwise seen from outside)].
	var faces := []
	for k in planes.size():
		var pl := planes[k]
		var on := PackedVector3Array()
		for p in pts:
			if absf(pl.distance_to(p)) <= face_eps:
				on.append(p)
		if on.size() < 3:
			continue
		var c := Vector3.ZERO
		for p in on:
			c += p
		c /= on.size()
		var basis := _plane_basis(pl.normal)
		var u: Vector3 = basis[0]
		var v: Vector3 = basis[1]
		var order := []
		for idx in on.size():
			var d := on[idx] - c
			order.append([atan2(d.dot(v), d.dot(u)), idx])
		order.sort_custom(func(x, y): return x[0] < y[0])
		var poly := PackedVector3Array()
		for o in order:
			poly.append(on[o[1]])
		# Skip slivers.
		var area := 0.0
		for t in range(1, poly.size() - 1):
			area += (poly[t] - poly[0]).cross(poly[t + 1] - poly[0]).length() * 0.5
		if area <= eps * eps:
			continue
		faces.append([k, poly])
	if faces.size() < 4:
		return

	# Volume and center of mass.
	var origin := Vector3.ZERO
	for p in pts:
		origin += p
	origin /= pts.size()
	var volume := 0.0
	var centroid := Vector3.ZERO
	for f in faces:
		var poly: PackedVector3Array = f[1]
		for t in range(1, poly.size() - 1):
			var a := poly[0] - origin
			var b := poly[t] - origin
			var c := poly[t + 1] - origin
			var vol := a.dot(b.cross(c)) / 6.0
			volume += vol
			centroid += vol * (poly[0] + poly[t] + poly[t + 1] + origin) / 4.0
	if absf(volume) <= eps * eps * eps:
		return
	centroid /= volume
	volume = absf(volume)

	var outer := SurfaceTool.new()
	var inner := SurfaceTool.new()
	outer.begin(Mesh.PRIMITIVE_TRIANGLES)
	inner.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_count := 0
	var inner_count := 0
	for f in faces:
		var k: int = f[0]
		var poly: PackedVector3Array = f[1]
		var n := planes[k].normal
		var basis := _plane_basis(n)
		var bu: Vector3 = basis[0]
		var bv: Vector3 = basis[1]
		var is_outer := kinds[k] != _KIND_CUT
		var tris := PackedInt32Array()
		if kinds[k] == _KIND_HULL:
			if not plane_tris.has(refs[k]):
				plane_tris[refs[k]] = _match_plane_to_triangles(planes[k], tri_pos, size)
			tris = plane_tris[refs[k]]
		var uvs := PackedVector2Array()
		for p in poly:
			var planar := Vector2(p.dot(bu), p.dot(bv))
			if is_outer:
				uvs.append(_uv_from_triangles(p, tris, tri_pos, tri_uv, planar / size))
			else:
				uvs.append(planar * interior_uv_scale)
		var st := outer if is_outer else inner
		# Points are counter-clockwise seen from outside; Godot front faces are clockwise.
		for t in range(1, poly.size() - 1):
			for idx in [0, t + 1, t]:
				st.set_normal(n)
				st.set_uv(uvs[idx])
				st.add_vertex(poly[idx] - centroid)
		if is_outer:
			outer_count += 1
		else:
			inner_count += 1

	var mesh := ArrayMesh.new()
	var surface_kinds := PackedInt32Array()
	if outer_count > 0:
		outer.generate_tangents()
		outer.commit(mesh)
		surface_kinds.append(BalaFractureData.SURFACE_OUTER)
	if inner_count > 0:
		inner.generate_tangents()
		inner.commit(mesh)
		surface_kinds.append(BalaFractureData.SURFACE_INNER)

	var local_pts := PackedVector3Array()
	for p in pts:
		local_pts.append(p - centroid)
	var shape := ConvexPolygonShape3D.new()
	shape.points = local_pts
	data.add_piece(mesh, shape, centroid, volume, surface_kinds)
