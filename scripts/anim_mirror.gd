class_name AnimMirror
## Анимацияны сол-оң айналдырады (айна). Builds a left-right mirrored copy of a clip.
## Жұп сүйектер (_l / _r) орын ауыстырады, дене X осі бойынша айналады.
## Paired bones (_l / _r) swap and the pose is reflected across the body's X axis.
## Works in skeleton space, so bones whose left and right axes differ still mirror right.

const SAMPLE_FPS := 30.0
const M := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))


static func _twin(n: String) -> String:
	if n.ends_with("_l"):
		return n.left(-2) + "_r"
	if n.ends_with("_r"):
		return n.left(-2) + "_l"
	return n


static func _reflect(t: Transform3D) -> Transform3D:
	return Transform3D(M * t.basis * M, M * t.origin)


## [param skel_path] is the track prefix, for example "Armature/Skeleton3D".
static func mirror(src: Animation, sk: Skeleton3D, skel_path: String) -> Animation:
	var n := sk.get_bone_count()
	var pos_t := {}
	var rot_t := {}
	var scl_t := {}
	for t in src.get_track_count():
		var p := str(src.track_get_path(t))
		if not p.begins_with(skel_path + ":"):
			continue
		var b := sk.find_bone(p.substr(skel_path.length() + 1))
		if b < 0:
			continue
		match src.track_get_type(t):
			Animation.TYPE_POSITION_3D: pos_t[b] = t
			Animation.TYPE_ROTATION_3D: rot_t[b] = t
			Animation.TYPE_SCALE_3D: scl_t[b] = t
	var twin := PackedInt32Array()
	var rest_g: Array[Transform3D] = []
	for b in n:
		var c := sk.find_bone(_twin(sk.get_bone_name(b)))
		twin.append(c if c >= 0 else b)
		rest_g.append(sk.get_bone_global_rest(b))
	# Түзету: тыныш күйде айнадан кейін де сүйек өз орнында тұрсын.
	# Correction so that the mirrored rest pose equals the real rest pose.
	var fix: Array[Basis] = []
	for b in n:
		fix.append((M * rest_g[twin[b]].basis * M).inverse() * rest_g[b].basis)

	var out := Animation.new()
	out.length = src.length
	out.loop_mode = src.loop_mode
	var new_pos := {}
	var new_rot := {}
	for b in n:
		var tb := twin[b]
		var path := NodePath(skel_path + ":" + sk.get_bone_name(b))
		if rot_t.has(tb) or rot_t.has(b):
			new_rot[b] = out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(new_rot[b], path)
		if pos_t.has(tb) or pos_t.has(b):
			new_pos[b] = out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(new_pos[b], path)

	var frames := maxi(int(ceil(src.length * SAMPLE_FPS)), 1)
	for f in frames + 1:
		var time := minf(f / SAMPLE_FPS, src.length)
		# Бастапқы анимацияның жергілікті және жалпы позалары. Source local and skeleton-space poses.
		var g: Array[Transform3D] = []
		g.resize(n)
		for b in n:
			var rest := sk.get_bone_rest(b)
			var pos := rest.origin
			var rot := rest.basis.get_rotation_quaternion()
			var scl := rest.basis.get_scale()
			if pos_t.has(b):
				pos = src.position_track_interpolate(pos_t[b], time)
			if rot_t.has(b):
				rot = src.rotation_track_interpolate(rot_t[b], time)
			if scl_t.has(b):
				scl = src.scale_track_interpolate(scl_t[b], time)
			var local := Transform3D(Basis(rot).scaled(scl), pos)
			var par := sk.get_bone_parent(b)
			g[b] = local if par < 0 else g[par] * local
		# Айналған жалпы позалар. Mirrored skeleton-space poses.
		var mg: Array[Transform3D] = []
		mg.resize(n)
		for b in n:
			var r := _reflect(g[twin[b]])
			mg[b] = Transform3D(r.basis * fix[b], r.origin)
		for b in n:
			var par := sk.get_bone_parent(b)
			var local := mg[b] if par < 0 else mg[par].affine_inverse() * mg[b]
			if new_rot.has(b):
				out.rotation_track_insert_key(new_rot[b], time, local.basis.get_rotation_quaternion())
			if new_pos.has(b):
				out.position_track_insert_key(new_pos[b], time, local.origin)
	return out
