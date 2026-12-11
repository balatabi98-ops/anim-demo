class_name HitFlinchModifier
extends SkeletonModifier3D
## Жеңіл соққыдан серпілу: әр сүйекке серіппе (spring-damper) бұрышы қосылады.
## Light-hit flinch: each listed bone gets a spring-damper rotation offset on top of the animation.
## Физикалық денелер қолданылмайды, сондықтан телефонға жеңіл. No rigid bodies, cheap on phones.

## Серіппенің қаттылығы (көп болса, тез орнына келеді). Spring stiffness.
@export var stiffness := 90.0
## Тербелістің сөнуі. Damping (lower = more wobble).
@export var damping := 11.0
## Ең үлкен бұрылу (градус). Max offset per bone, degrees.
@export var max_angle := 40.0
## Соққы күшін бұрыштық жылдамдыққа айналдыру. Impulse to angular speed gain.
@export var gain := 0.9

## Сүйек аты -> салмақ (0..1). Bone name -> weight.
var bone_weights: Dictionary = {}

var _ids: PackedInt32Array = []
var _weights: PackedFloat32Array = []
var _offset: PackedVector3Array = [] # model-space rotation vector (axis * angle)
var _velocity: PackedVector3Array = []
var _dirty := true


func set_bones(weights: Dictionary) -> void:
	bone_weights = weights
	_dirty = true


func _rebuild() -> void:
	_dirty = false
	_ids.clear()
	_weights.clear()
	var skel := get_skeleton()
	if skel == null:
		return
	for bone_name in bone_weights:
		var idx := skel.find_bone(bone_name)
		if idx >= 0:
			_ids.append(idx)
			_weights.append(float(bone_weights[bone_name]))
	# Ата-анасы алдымен келуі үшін сұрыптау. Parents first.
	var pairs := []
	for i in _ids.size():
		pairs.append([_ids[i], _weights[i]])
	pairs.sort_custom(func(a, b): return a[0] < b[0])
	_ids.clear()
	_weights.clear()
	for p in pairs:
		_ids.append(p[0])
		_weights.append(p[1])
	_offset.resize(_ids.size())
	_velocity.resize(_ids.size())
	_offset.fill(Vector3.ZERO)
	_velocity.fill(Vector3.ZERO)


## Соққы: нүкте мен импульс модель кеңістігінде. Point and impulse in skeleton space.
func add_hit(point: Vector3, impulse: Vector3, radius: float) -> void:
	if _dirty:
		_rebuild()
	var skel := get_skeleton()
	if skel == null:
		return
	for i in _ids.size():
		var bp := skel.get_bone_global_pose(_ids[i]).origin
		var r := point - bp
		var falloff := clampf(1.0 - bp.distance_to(point) / maxf(radius, 0.01), 0.25, 1.0)
		# r × J: денені соққы бағытына қарай бұратын ось. Torque axis that pushes the bone along J.
		var torque := r.cross(impulse)
		_velocity[i] += torque * gain * _weights[i] * falloff


func is_settled() -> bool:
	for i in _ids.size():
		if _offset[i].length() > 0.01 or _velocity[i].length() > 0.05:
			return false
	return true


func reset() -> void:
	_offset.fill(Vector3.ZERO)
	_velocity.fill(Vector3.ZERO)


func _process_modification_with_delta(delta: float) -> void:
	if _dirty:
		_rebuild()
	var skel := get_skeleton()
	if skel == null or _ids.is_empty():
		return
	var limit := deg_to_rad(max_angle)
	for i in _ids.size():
		var v := _velocity[i]
		var o := _offset[i]
		v += (-stiffness * o - damping * v) * delta
		o += v * delta
		if o.length() > limit:
			o = o.normalized() * limit
			v *= 0.5
		_velocity[i] = v
		_offset[i] = o
		var angle := o.length()
		if angle < 0.0001:
			continue
		var idx := _ids[i]
		# Модель кеңістігіндегі осьті сүйектің ата-анасының кеңістігіне ауыстырамыз.
		# Convert the model-space axis into the bone's parent space.
		var parent := skel.get_bone_parent(idx)
		var parent_basis := skel.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
		var axis_local := (parent_basis.inverse() * (o / angle)).normalized()
		var q := Quaternion(axis_local, angle) * skel.get_bone_pose_rotation(idx)
		skel.set_bone_pose_rotation(idx, q.normalized())
