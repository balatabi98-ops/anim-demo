class_name TraversalVault
extends Node
## Аласа кедергіден секіріп өту (vault) және кедергі үстіне шығу (mantle).
## Vault over thin low obstacles and mantle onto higher ones, for any CharacterBody3D.
##
## Қолдану / Usage:
##   1. Бұл түйінді CharacterBody3D-ның баласы етіп қосыңыз (or set [member character]).
##   2. Секіру басылғанда [method try_start] шақырыңыз. true қайтарса, әдеттегі
##      секіруді жасамаңыз. ([method try_start] returns true when a traversal began.)
##   3. [method is_active] true болғанда кейіпкерді өзіңіз қозғамаңыз:
##      бұл түйін денені өзі жылжытады. (Skip your own movement while active.)
##   4. [signal traversal_started] сигналынан анимацияны қосыңыз.

## Өту басталды. kind: "vault" немесе "mantle". duration: секундпен.
signal traversal_started(kind: StringName, duration: float, info: Dictionary)
## Өту аяқталды. (Traversal finished.)
signal traversal_finished(kind: StringName)

const VAULT := &"vault"
const MANTLE := &"mantle"

@export var character: CharacterBody3D
@export_group("Shape")
## Кейіпкер капсуласының радиусы мен биіктігі (бос орынды тексеру үшін).
@export var capsule_radius := 0.3
@export var capsule_height := 1.8
@export_group("Detection")
## Кедергіні қаншалықты алыстан іздейді (метр). (How far ahead to look.)
@export var reach_distance := 1.0
## Бұдан аласа нәрсе жай баспалдақ саналады. (Lower than this = just a step.)
@export var min_height := 0.35
## Vault үшін ең биік кедергі. (Max obstacle height for a vault.)
@export var max_vault_height := 1.35
## Vault үшін кедергінің ең үлкен қалыңдығы. (Max obstacle depth for a vault.)
@export var max_vault_depth := 1.1
## Mantle үшін ең биік кедергі. (Max ledge height for a mantle.)
@export var max_mantle_height := 2.25
## Mantle жасағанда кедергі үстінде қанша орын керек. (Room needed on top.)
@export var mantle_landing_depth := 0.45
@export_flags_3d_physics var collision_mask := 1
@export_group("Timing")
@export var vault_duration := 0.9
## Жүгіріп келгенде vault тезірек өтеді: осы жылдамдықта (м/с) уақыт
## [member vault_duration_fast] болады. A running vault is quicker: at this approach
## speed the vault takes [member vault_duration_fast].
@export var vault_fast_speed := 7.0
@export var vault_duration_fast := 0.55
@export var mantle_duration_low := 0.75
@export var mantle_duration_high := 1.15
## Vault-тан кейін кейіпкер сақтайтын жылдамдық. (Exit speed after vault.)
@export var vault_exit_speed := 3.5
@export_group("Path shape")
## Жолдың пішінін анимацияға сәйкестендіру үшін (0..1, өту уақытының үлесі).
## Match the motion path to your animation (fractions of the traversal time).
## Vault: ең биік нүктеге жететін сәт. (Moment the body is over the obstacle.)
@export_range(0.1, 0.9) var vault_apex_time := 0.5
## Vault: аяқ жерге тиетін сәт. Қалған уақытта дене орнында қалады (қону анимациясы).
## Moment the feet touch down; the body then stays put while the landing plays.
@export_range(0.2, 1.0) var vault_land_time := 1.0
## Vault: ең биік нүктеде денеңің (CharacterBody3D origin) кедергі үстінен биіктігі.
## Тізе көтерілетін анимация үшін теріс мән қойыңыз (мысалы -0.5).
## Body origin height above the obstacle top at the apex. Use a negative value
## for tuck-jump animations where the feet are pulled up high.
@export var vault_clearance := 0.12
## Mantle: қабырғаға жетіп, асылатын сәт. (Moment the hands reach the ledge.)
@export_range(0.05, 0.8) var mantle_reach_time := 0.3
## Mantle: дене жиектен асатын сәт. (Moment the body passes over the edge.)
@export_range(0.1, 0.95) var mantle_over_time := 0.62
@export_group("Debug")
@export var debug_draw := false

var _active := false
var _kind: StringName = &""
var _time := 0.0
var _duration := 1.0
var _keys: Array[Vector4] = [] # xyz = position, w = normalized time
var _dir := Vector3.FORWARD
var _exit_speed := 0.0
var _start_vel := Vector3.ZERO
var _end_vel := Vector3.ZERO
var _last_info := {}
var _debug_mesh: MeshInstance3D
var _debug_points: PackedVector3Array = []


func _ready() -> void:
	if character == null and get_parent() is CharacterBody3D:
		character = get_parent()
	set_physics_process(false)


## Өту жүріп жатыр ма. (Is a traversal running?)
func is_active() -> bool:
	return _active


## Қазіргі өту түрі: "vault", "mantle" немесе бос.
func get_kind() -> StringName:
	return _kind


## 0..1 аралығындағы прогресс. (Normalized progress.)
func get_progress() -> float:
	return clampf(_time / _duration, 0.0, 1.0) if _active else 0.0


## Өту бағыты (қабырғаға перпендикуляр). (Facing direction during traversal.)
func get_direction() -> Vector3:
	return _dir


## Соңғы тексерудің нәтижесі (биіктік, қалыңдық т.б.). Debug HUD үшін.
func get_last_info() -> Dictionary:
	return _last_info


## Берілген бағытта кедергі бар-жоғын ғана тексереді, өтуді бастамайды.
## reach: іздеу қашықтығы (теріс болса, [member reach_distance]).
## airborne: секіріп бара жатқанда (аяқ жерден жоғары) тексеру.
## Analyze without starting. Returns {} when nothing usable is ahead.
## reach overrides [member reach_distance]; airborne checks from a body already in
## the air, measuring the obstacle from the ground under it.
func analyze(direction: Vector3, reach := -1.0, airborne := false) -> Dictionary:
	if character == null:
		return {}
	var dir := Vector3(direction.x, 0.0, direction.z)
	if dir.length_squared() < 0.0001:
		return {}
	dir = dir.normalized()
	var space := character.get_world_3d().direct_space_state
	var origin := character.global_position
	_debug_points.clear()
	var air_lift := 0.0
	if airborne:
		# Жердің биіктігін аяқ астынан табамыз. Measure from the ground below.
		var ground := _ray(space, origin + Vector3.UP * 0.1, origin + Vector3.DOWN * 1.6)
		if ground.is_empty():
			return {}
		air_lift = origin.y - (ground.position as Vector3).y
		origin.y = (ground.position as Vector3).y
	var reach_d := reach_distance if reach < 0.0 else reach

	# 1) Алдыңғы қабырғаны табу (тізе биіктігінде). Find the wall face at knee height.
	var probe_h := maxf(min_height + 0.05, air_lift + 0.1)
	var wall := _ray(space, origin + Vector3.UP * probe_h, origin + Vector3.UP * probe_h + dir * (reach_d + capsule_radius))
	if wall.is_empty():
		return {}
	var n: Vector3 = wall.normal
	if absf(n.y) > 0.35:
		return {} # бұл қабырға емес, еңіс (slope, not a wall)
	var face_dir := -Vector3(n.x, 0.0, n.z).normalized()
	var hit: Vector3 = wall.position
	_debug_points.append(hit)

	# 2) Үстіңгі бетті табу. Find the top surface just behind the face.
	var top_probe_x := hit + face_dir * 0.12
	var top := _ray(space, Vector3(top_probe_x.x, origin.y + max_mantle_height + 0.25, top_probe_x.z), Vector3(top_probe_x.x, origin.y + 0.05, top_probe_x.z))
	if top.is_empty():
		return {} # тым биік (too tall: ray started inside it)
	var top_y: float = top.position.y
	var height := top_y - origin.y
	if height < min_height or height > max_mantle_height:
		return {}
	if (top.normal as Vector3).y < 0.7:
		return {}
	_debug_points.append(top.position)

	# 3) Басымыздың үстінде кедергі жоқ па? Is the path above the obstacle open?
	var clear_h := maxf(top_y + 0.25, character.global_position.y + 0.25)
	if not _ray(space, Vector3(origin.x, clear_h, origin.z), Vector3(top_probe_x.x, clear_h, top_probe_x.z)).is_empty():
		return {}

	# 4) Қалыңдығын өлшеу. Measure depth by stepping across the top.
	var edge := Vector3(hit.x, top_y, hit.z)
	var depth := -1.0
	var far_ground_y := origin.y
	var step := 0.1
	var d := step
	while d <= max_vault_depth + 0.2:
		var p := edge + face_dir * d
		var r := _ray(space, Vector3(p.x, top_y + 0.3, p.z), Vector3(p.x, origin.y - 1.5, p.z))
		if r.is_empty() or (r.position as Vector3).y < top_y - 0.3:
			depth = d
			if not r.is_empty():
				far_ground_y = (r.position as Vector3).y
			break
		d += step

	var info := {
		"height": height,
		"depth": depth,
		"top_y": top_y,
		"edge": edge,
		"direction": face_dir,
		"kind": &"",
	}

	# 5) Vault: жұқа әрі аласа. Thin and low enough to hop over.
	if depth > 0.0 and height <= max_vault_height:
		var land := edge + face_dir * (depth + capsule_radius + 0.35)
		land.y = far_ground_y
		if _capsule_free(space, land):
			info.kind = VAULT
			info.target = land
			_debug_points.append(land)
			return info

	# 6) Mantle: үстіне шығу. Climb on top.
	var stand := edge + face_dir * mantle_landing_depth
	stand.y = top_y + 0.02
	var support := _ray(space, stand + Vector3.UP * 0.3, stand + Vector3.DOWN * 0.25)
	if not support.is_empty() and _capsule_free(space, stand):
		info.kind = MANTLE
		info.target = stand
		_debug_points.append(stand)
		return info
	return {}


## Бағытта кедергі болса, өтуді бастайды. Starts a traversal if possible.
## speed: келу жылдамдығы (жүгіргенде vault тезірек әрі екпінін сақтайды).
## only_vault: тек vault (мысалы, жүгіріп келіп өздігінен секіру үшін).
## speed = approach speed: a running vault is quicker and keeps its momentum.
## only_vault = start nothing but a vault (for automatic running vaults).
func try_start(direction: Vector3, speed := 0.0, reach := -1.0, airborne := false, only_vault := false) -> bool:
	if _active:
		return false
	var info := analyze(direction, reach, airborne)
	_last_info = info
	_update_debug()
	if info.is_empty() or info.kind == &"":
		return false
	if only_vault and info.kind != VAULT:
		return false
	info.speed = speed
	_begin(info)
	return true


func _begin(info: Dictionary) -> void:
	_active = true
	_kind = info.kind
	_dir = info.direction
	_time = 0.0
	var start := character.global_position
	_start_vel = character.velocity
	var edge: Vector3 = info.edge
	var top_y: float = info.top_y
	var target: Vector3 = info.target
	var height: float = info.height
	_keys.clear()
	# Қабырғаға тиіп тұратын нүкте. Point right in front of the wall.
	var at_wall := edge - _dir * (capsule_radius + 0.05)
	if _kind == VAULT:
		var speed: float = info.get("speed", 0.0)
		var fast := clampf(inverse_lerp(vault_exit_speed, vault_fast_speed, speed), 0.0, 1.0)
		_duration = lerpf(vault_duration, vault_duration_fast, fast)
		_exit_speed = maxf(vault_exit_speed, speed * 0.9)
		_end_vel = _dir * _exit_speed
		var approach := at_wall
		approach.y = start.y
		# Бастапқы нүкте қабырғадан алыс болса, алдымен жақындаймыз.
		var mid := edge + _dir * ((target - edge).length() * 0.35)
		var apex_t := vault_apex_time
		var land_t := maxf(vault_land_time, apex_t + 0.1)
		var apex_y := maxf(top_y + vault_clearance, start.y + height * 0.4)
		_keys.append(Vector4(start.x, start.y, start.z, 0.0))
		_keys.append(Vector4(lerpf(start.x, approach.x, 0.8), start.y + maxf(apex_y - start.y, 0.0) * 0.35, lerpf(start.z, approach.z, 0.8), apex_t * 0.4))
		_keys.append(Vector4(mid.x, apex_y, mid.z, apex_t))
		var down := target.lerp(mid, 0.35)
		_keys.append(Vector4(down.x, lerpf(target.y, apex_y, 0.45), down.z, lerpf(apex_t, land_t, 0.5)))
		_keys.append(Vector4(target.x, target.y, target.z, land_t))
		if land_t < 1.0:
			# Қонғанда екпінмен алға жүре береді (орын болса). Keep running on after
			# touch-down when there is room, so a fast vault does not stop dead.
			var run_on := target + _dir * (_exit_speed * _duration * (1.0 - land_t) * 0.8)
			if not _capsule_free(space_state(), run_on) or not _ray(space_state(), target + Vector3.UP * 0.9, run_on + Vector3.UP * 0.9).is_empty():
				run_on = target
				_end_vel = Vector3.ZERO
			_keys.append(Vector4(run_on.x, run_on.y, run_on.z, 1.0))
	else:
		var hf := clampf(inverse_lerp(min_height, max_mantle_height, height), 0.0, 1.0)
		_duration = lerpf(mantle_duration_low, mantle_duration_high, hf)
		var hang_y := maxf(start.y, top_y - 1.0)
		var over := edge + _dir * 0.1
		_keys.append(Vector4(start.x, start.y, start.z, 0.0))
		var reach_t := mantle_reach_time
		var over_t := maxf(mantle_over_time, reach_t + 0.05)
		_keys.append(Vector4(at_wall.x, hang_y, at_wall.z, reach_t))
		_keys.append(Vector4(over.x, top_y - 0.2, over.z, over_t))
		_keys.append(Vector4(target.x, target.y, target.z, 1.0))
	character.velocity = Vector3.ZERO
	set_physics_process(true)
	traversal_started.emit(_kind, _duration, info)


func _physics_process(delta: float) -> void:
	if not _active:
		set_physics_process(false)
		return
	_time += delta
	var t := clampf(_time / _duration, 0.0, 1.0)
	character.global_position = _sample(t)
	if t >= 1.0:
		_finish()


func _sample(t: float) -> Vector3:
	for i in range(1, _keys.size()):
		var a := _keys[i - 1]
		var b := _keys[i]
		if t <= b.w:
			var span := b.w - a.w
			var local := 0.0 if span <= 0.0 else (t - a.w) / span
			var pa := Vector3(a.x, a.y, a.z)
			var pb := Vector3(b.x, b.y, b.z)
			if _kind != VAULT or span <= 0.0:
				return pa.lerp(pb, smoothstep(0.0, 1.0, local))
			# Vault: үздіксіз жылдамдықпен тегіс қисық (Hermite), кілттерде тоқтамайды.
			# Vault: a smooth curve with continuous speed (Hermite), no stop at each key.
			var ma := _tangent(i - 1) * (span * _duration)
			var mb := _tangent(i) * (span * _duration)
			var u := local
			var u2 := u * u
			var u3 := u2 * u
			var p := pa * (2.0 * u3 - 3.0 * u2 + 1.0) + ma * (u3 - 2.0 * u2 + u) + pb * (-2.0 * u3 + 3.0 * u2) + mb * (u3 - u2)
			p.y = maxf(p.y, minf(pa.y, pb.y) - 0.02) # жерге батпайды (no dipping)
			return p
	var last := _keys[_keys.size() - 1]
	return Vector3(last.x, last.y, last.z)


## Кілттегі жылдамдық (м/с). Velocity at a key: the start keeps the approach speed,
## the end leaves at the exit speed, keys in between use their neighbours.
func _tangent(i: int) -> Vector3:
	var n := _keys.size()
	if i == 0:
		return _start_vel
	if i == n - 1:
		return _end_vel
	var a := _keys[i - 1]
	var b := _keys[i + 1]
	var dt := (b.w - a.w) * _duration
	if dt <= 0.0001:
		return Vector3.ZERO
	return Vector3(b.x - a.x, b.y - a.y, b.z - a.z) / dt


func _finish() -> void:
	var kind := _kind
	_active = false
	_kind = &""
	set_physics_process(false)
	character.velocity = _dir * _exit_speed if kind == VAULT else Vector3.ZERO
	traversal_finished.emit(kind)


## Өтуді бірден тоқтату. (Abort immediately; the body stays where it is.)
func cancel() -> void:
	if _active:
		_finish()


func space_state() -> PhysicsDirectSpaceState3D:
	return character.get_world_3d().direct_space_state


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, collision_mask, [character.get_rid()])
	return space.intersect_ray(q)


func _capsule_free(space: PhysicsDirectSpaceState3D, feet: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = capsule_radius * 0.95
	shape.height = capsule_height * 0.95
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = collision_mask
	q.exclude = [character.get_rid()]
	q.transform = Transform3D(Basis(), feet + Vector3.UP * (capsule_height * 0.5 + 0.06))
	return space.intersect_shape(q, 1).is_empty()


func _update_debug() -> void:
	if not debug_draw or character == null:
		return
	if _debug_mesh == null:
		_debug_mesh = MeshInstance3D.new()
		_debug_mesh.top_level = true
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.no_depth_test = true
		_debug_mesh.material_override = mat
		_debug_mesh.mesh = ImmediateMesh.new()
		add_child(_debug_mesh)
	_debug_mesh.global_transform = Transform3D.IDENTITY
	var im := _debug_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	if _debug_points.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var colors := [Color.RED, Color.YELLOW, Color.GREEN]
	for i in _debug_points.size():
		var p := _debug_points[i]
		im.surface_set_color(colors[mini(i, colors.size() - 1)])
		for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			im.surface_add_vertex(p - axis * 0.12)
			im.surface_add_vertex(p + axis * 0.12)
	im.surface_end()
