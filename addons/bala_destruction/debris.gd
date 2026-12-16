@icon("res://addons/bala_destruction/icons/debris.svg")
class_name BalaDebris
extends Node3D
## Keeps debris cheap: limits how many pieces exist, fades them out and reuses their nodes.
##
## You do not need to add this node yourself. [BalaDestructible] makes one under the
## current scene the first time something breaks, and it is freed with that scene.
## [br][br]
## Tune it for phones with the static settings, for example in your game's autoload:
## [codeblock]
## BalaDebris.max_active_pieces = 60   # low-end phones
## BalaDebris.kill_height = -50.0
## [/codeblock]

## Largest number of debris pieces alive at once. When a new piece would go past it,
## the oldest piece is removed right away.
static var max_active_pieces: int = 150
## How many removed pieces are kept for reuse.
static var pool_limit: int = 150
## Pieces that fall below this height are removed.
static var kill_height: float = -100.0

static var _instance: BalaDebris = null


class Piece:
	var body: RigidBody3D
	var mesh: MeshInstance3D
	var shape: CollisionShape3D
	var age := 0.0
	var lifetime := 0.0
	var fade_time := 0.0
	var base_scale := Vector3.ONE


var _active: Array[Piece] = []
var _pool: Array[RigidBody3D] = []


## Returns the debris manager of the current scene, making it if needed.
static func get_instance(context: Node) -> BalaDebris:
	if is_instance_valid(_instance) and _instance.is_inside_tree() and not _instance.is_queued_for_deletion():
		return _instance
	var tree := context.get_tree()
	if tree == null:
		return null
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	_instance = BalaDebris.new()
	_instance.name = "BalaDebris"
	host.add_child(_instance)
	return _instance


## Number of debris pieces alive in the current scene.
static func get_active_count() -> int:
	if is_instance_valid(_instance):
		return _instance._active.size()
	return 0


## Number of pieces waiting in the reuse pool.
static func get_pooled_count() -> int:
	if is_instance_valid(_instance):
		return _instance._pool.size()
	return 0


## Removes every debris piece right away (for example when a round restarts).
static func clear_all() -> void:
	if not is_instance_valid(_instance):
		return
	for i in range(_instance._active.size() - 1, -1, -1):
		_instance._recycle(i)


## Makes a ready-to-use debris body (from the pool when possible) and tracks it.
## [param lifetime] <= 0 keeps the piece until [member max_active_pieces] pushes it out.
func spawn_piece(xform: Transform3D, mesh: Mesh, shape: Shape3D, visual_scale: Vector3, lifetime: float, fade_time: float) -> Piece:
	while _active.size() >= max_active_pieces and not _active.is_empty():
		_recycle(0)
	var body: RigidBody3D
	if _pool.is_empty():
		body = _make_body()
	else:
		body = _pool.pop_back()
	add_child(body)
	body.global_transform = xform
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false
	var piece := Piece.new()
	piece.body = body
	piece.mesh = body.get_child(0) as MeshInstance3D
	piece.shape = body.get_child(1) as CollisionShape3D
	piece.mesh.mesh = mesh
	piece.mesh.scale = visual_scale
	piece.shape.shape = shape
	piece.shape.disabled = shape == null
	piece.base_scale = visual_scale
	piece.lifetime = lifetime
	piece.fade_time = maxf(fade_time, 0.0)
	_active.append(piece)
	return piece


func _make_body() -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = "Debris"
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	body.add_child(cs)
	return body


func _physics_process(delta: float) -> void:
	var i := _active.size() - 1
	while i >= 0:
		var p := _active[i]
		if not is_instance_valid(p.body):
			_active.remove_at(i)
			i -= 1
			continue
		p.age += delta
		if p.body.global_position.y < kill_height:
			_recycle(i)
		elif p.lifetime > 0.0 and p.age >= p.lifetime:
			var t := 1.0 if p.fade_time <= 0.0 else (p.age - p.lifetime) / p.fade_time
			if t >= 1.0:
				_recycle(i)
			else:
				p.mesh.scale = p.base_scale * (1.0 - t)
		i -= 1


func _recycle(index: int) -> void:
	var p := _active[index]
	_active.remove_at(index)
	var body := p.body
	if not is_instance_valid(body):
		return
	if _pool.size() >= pool_limit:
		body.queue_free()
		return
	for s in p.mesh.get_surface_override_material_count():
		p.mesh.set_surface_override_material(s, null)
	p.mesh.mesh = null
	p.mesh.scale = Vector3.ONE
	p.shape.shape = null
	remove_child(body)
	_pool.append(body)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for b in _pool:
			if is_instance_valid(b):
				b.free()
		_pool.clear()
		if _instance == self:
			_instance = null
