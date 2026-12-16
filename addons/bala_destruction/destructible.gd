@tool
@icon("res://addons/bala_destruction/icons/destructible.svg")
class_name BalaDestructible
extends Node3D
## Something that breaks into pieces: a wall, a crate, a barrel, a pillar.
##
## Put your normal object under this node (for example a [StaticBody3D] or
## [RigidBody3D] with a [MeshInstance3D] and a [CollisionShape3D]). When its health
## reaches zero, the intact object is removed and debris pieces fly out.
## [br][br]
## Press [b]Bake fracture[/b] in the inspector to compute the pieces in the editor
## (best for phones). Without baked pieces it fractures at the moment it breaks,
## with smaller pieces near the hit.
## [codeblock]
## $Crate.apply_damage(40.0, hit_position, bullet_direction * 5.0)
## [/codeblock]

## Emitted when it takes damage (also the hit that breaks it).
signal damaged(amount: float, hit_position: Vector3)
## Emitted when it breaks, before the intact object is removed.
signal broken(hit_position: Vector3)

## Group that every destructible joins at runtime.
const GROUP := &"bala_destructible"

@export_group("Health")
## Damage it can take before breaking.
@export var health: float = 100.0
## Hits weaker than this do nothing.
@export var damage_threshold: float = 0.0
## Ignore all damage.
@export var invulnerable: bool = false
## If the intact object is a [RigidBody3D], break when its speed changes by more than
## this in one physics step (a hard crash). 0 = off.
@export var impact_break_speed: float = 0.0

@export_group("Fracture")
## The mesh to break. Empty = the first [MeshInstance3D] found under this node.
@export var mesh_instance: MeshInstance3D
## Baked pieces. Made by [member bake_fracture]; can be saved and shared.
@export var fracture_data: BalaFractureData
## How many pieces to make.
@export_range(2, 128) var piece_count: int = 12
## Same seed = same pieces.
@export var random_seed: int = 0
## Material of the new cut faces. Empty = the outside material.
@export var interior_material: Material
## UV scale of the cut faces.
@export var interior_uv_scale: float = 1.0
## Click to compute the pieces now (editor). Saved into [member fracture_data].
@export var bake_fracture: bool = false:
	set(value):
		if value:
			bake()
## When there is no baked data, fracture at the moment of breaking.
@export var fracture_at_runtime: bool = true
## For runtime fracture: share of the pieces packed around the hit point (0..1).
@export_range(0.0, 1.0) var impact_bias: float = 0.5
## Compute the pieces in [method Node._ready] when not baked, so breaking has no hitch.
@export var prefracture_on_ready: bool = false

@export_group("Pieces")
## Total mass of all pieces together (kg).
@export var mass: float = 20.0
## Seconds before a piece starts to shrink away. 0 = keep (until the debris limit).
@export var piece_lifetime: float = 6.0
## Seconds a piece takes to shrink away.
@export var piece_fade_time: float = 1.0
## Pieces smaller than this (meters) are not spawned at all. Cheap dust removal.
@export var skip_pieces_smaller_than: float = 0.0
## Speed limit for flying pieces (m/s).
@export var max_piece_speed: float = 20.0
## Random spin added to pieces (rad/s).
@export var piece_spin: float = 4.0
## Pieces start with the speed of the intact [RigidBody3D].
@export var inherit_velocity: bool = true
## Collision layer of the pieces.
@export_flags_3d_physics var piece_collision_layer: int = 1
## What the pieces collide with. Leave the pieces' own layer out to stop
## debris-vs-debris collisions (much cheaper on phones).
@export_flags_3d_physics var piece_collision_mask: int = 1
## Shadows from debris. Off is faster on phones.
@export var piece_cast_shadows: bool = false
## Friction and bounce of the pieces.
@export var piece_physics_material: PhysicsMaterial

@export_group("Effects")
## Scene spawned where it breaks (particles, an explosion for barrels, ...).
@export var spawn_on_break: PackedScene
## Sound played where it breaks.
@export var break_sound: AudioStream
## Volume of [member break_sound].
@export var break_sound_volume_db: float = 0.0

@export_group("After break")
## Free this node after breaking. Off = hide it and turn off its collisions.
@export var free_on_break: bool = true

var is_broken: bool = false

var _prev_velocity := Vector3.ZERO
var _has_prev_velocity := false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group(GROUP)
	if prefracture_on_ready and fracture_data == null:
		var mi := get_mesh_instance()
		if mi != null and mi.mesh != null:
			fracture_data = BalaFracture.fracture(mi.mesh, piece_count, random_seed, {"interior_uv_scale": interior_uv_scale})
	set_physics_process(impact_break_speed > 0.0)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or is_broken:
		return
	var rb := _get_intact_rigid_body()
	if rb == null:
		return
	var v := rb.linear_velocity
	if _has_prev_velocity and (v - _prev_velocity).length() >= impact_break_speed:
		break_apart(rb.global_position, (v - _prev_velocity) * -0.25)
		return
	_prev_velocity = v
	_has_prev_velocity = true


## The [MeshInstance3D] that will be broken.
func get_mesh_instance() -> MeshInstance3D:
	if is_instance_valid(mesh_instance):
		return mesh_instance
	return _find_mesh(self)


func _find_mesh(node: Node) -> MeshInstance3D:
	for c in node.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			return c
		var found := _find_mesh(c)
		if found != null:
			return found
	return null


func _get_intact_rigid_body() -> RigidBody3D:
	var mi := get_mesh_instance()
	var n: Node = mi
	while n != null and n != self:
		if n is RigidBody3D:
			return n
		n = n.get_parent()
	for c in get_children():
		if c is RigidBody3D:
			return c
	return null


## Computes the pieces and stores them in [member fracture_data].
## Works in the editor and in game. Returns false when the mesh cannot be fractured.
func bake() -> bool:
	var mi := get_mesh_instance()
	if mi == null or mi.mesh == null:
		push_warning("BalaDestructible '%s': no MeshInstance3D with a mesh to bake." % name)
		return false
	var data := BalaFracture.fracture(mi.mesh, piece_count, random_seed, {"interior_uv_scale": interior_uv_scale})
	if data == null:
		return false
	fracture_data = data
	if Engine.is_editor_hint():
		var ei = Engine.get_singleton("EditorInterface")
		if ei != null and ei.has_method("mark_scene_as_unsaved"):
			ei.mark_scene_as_unsaved()
		notify_property_list_changed()
		print("BalaDestructible '%s': baked %d pieces." % [name, data.get_piece_count()])
	return true


## World-space point of the object closest to [param point] (its bounding box).
func get_closest_point(point: Vector3) -> Vector3:
	var mi := get_mesh_instance()
	if mi == null or mi.mesh == null:
		return global_position
	var box := mi.mesh.get_aabb()
	var xf := mi.global_transform
	var local := xf.affine_inverse() * point
	local = local.clamp(box.position, box.end)
	return xf * local


## Deals [param amount] damage at [param hit_position]. [param impulse] pushes the
## pieces if this hit breaks it (for example bullet direction * strength).
func apply_damage(amount: float, hit_position: Vector3 = Vector3.INF, impulse: Vector3 = Vector3.ZERO) -> void:
	if is_broken or invulnerable or amount < damage_threshold or amount <= 0.0:
		return
	if not hit_position.is_finite():
		hit_position = global_position
	health -= amount
	damaged.emit(amount, hit_position)
	if health <= 0.0:
		break_apart(hit_position, impulse)


## Called by [BalaExplosion]. Damages it and, if it breaks, throws the pieces
## away from [param center].
func apply_explosion(center: Vector3, radius: float, force: float, damage: float, upward_bias: float = 0.0) -> void:
	if is_broken or invulnerable or damage < damage_threshold or damage <= 0.0:
		return
	var hit := get_closest_point(center)
	health -= damage
	damaged.emit(damage, hit)
	if health <= 0.0:
		break_apart(hit, Vector3.ZERO, center, radius, force, upward_bias)


## Breaks it now. [param impulse] is pushed into pieces near [param hit_position].
## Optionally a radial push from [param blast_center] (explosions).
func break_apart(hit_position: Vector3 = Vector3.INF, impulse: Vector3 = Vector3.ZERO, blast_center: Vector3 = Vector3.INF, blast_radius: float = 0.0, blast_force: float = 0.0, upward_bias: float = 0.0) -> void:
	if is_broken or Engine.is_editor_hint() or not is_inside_tree():
		return
	var tree := get_tree()
	if tree.current_scene != null and not tree.current_scene.is_node_ready():
		# The scene is still loading; try again next frame.
		break_apart.call_deferred(hit_position, impulse, blast_center, blast_radius, blast_force, upward_bias)
		return
	if not hit_position.is_finite():
		hit_position = global_position
	var mi := get_mesh_instance()
	if mi == null or mi.mesh == null:
		push_warning("BalaDestructible '%s': nothing to break (no mesh)." % name)
		return
	is_broken = true

	var data := fracture_data
	var mesh_xf := mi.global_transform
	if data == null and fracture_at_runtime:
		var local_hit := mesh_xf.affine_inverse() * hit_position
		data = BalaFracture.fracture(mi.mesh, piece_count, random_seed, {
			"impact_point": local_hit,
			"impact_bias": impact_bias,
			"interior_uv_scale": interior_uv_scale,
		})
	var outer_mat := _get_outer_material(mi)
	var inner_mat := interior_material if interior_material != null else outer_mat

	var rb := _get_intact_rigid_body()
	var base_lin := Vector3.ZERO
	var base_ang := Vector3.ZERO
	var rb_pos := Vector3.ZERO
	if rb != null and inherit_velocity:
		base_lin = rb.linear_velocity
		base_ang = rb.angular_velocity
		rb_pos = rb.global_position

	if data != null and data.get_piece_count() > 0:
		_spawn_pieces(data, mesh_xf, outer_mat, inner_mat, hit_position, impulse, blast_center, blast_radius, blast_force, upward_bias, base_lin, base_ang, rb_pos)

	var center := mesh_xf * mi.mesh.get_aabb().get_center()
	_spawn_effects(center)
	broken.emit(hit_position)

	if free_on_break:
		queue_free()
	else:
		visible = false
		process_mode = Node.PROCESS_MODE_DISABLED


func _get_outer_material(mi: MeshInstance3D) -> Material:
	if mi.material_override != null:
		return mi.material_override
	if mi.get_surface_override_material_count() > 0 and mi.get_surface_override_material(0) != null:
		return mi.get_surface_override_material(0)
	if mi.mesh.get_surface_count() > 0:
		return mi.mesh.surface_get_material(0)
	return null


func _spawn_pieces(data: BalaFractureData, mesh_xf: Transform3D, outer_mat: Material, inner_mat: Material, hit_position: Vector3, impulse: Vector3, blast_center: Vector3, blast_radius: float, blast_force: float, upward_bias: float, base_lin: Vector3, base_ang: Vector3, rb_pos: Vector3) -> void:
	var debris := BalaDebris.get_instance(self)
	if debris == null:
		return
	var scale3 := mesh_xf.basis.get_scale()
	var rot := Basis(mesh_xf.basis.get_rotation_quaternion())
	var unscaled := scale3.is_equal_approx(Vector3.ONE)
	var scale_volume := absf(scale3.x * scale3.y * scale3.z)
	var total := maxf(data.total_volume, 1e-9)
	var size := data.source_aabb.get_longest_axis_size() * maxf(scale3.x, maxf(scale3.y, scale3.z))
	var impulse_reach := maxf(size * 0.5, 0.25)
	var has_blast := blast_center.is_finite() and blast_radius > 0.0 and blast_force > 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(get_instance_id()) ^ random_seed

	for i in data.get_piece_count():
		var vol := data.volumes[i] * scale_volume
		if skip_pieces_smaller_than > 0.0 and pow(vol, 1.0 / 3.0) < skip_pieces_smaller_than:
			continue
		var origin := mesh_xf * data.centers[i]
		var shape: Shape3D = data.shapes[i]
		if not unscaled:
			shape = _scaled_shape(data.shapes[i], scale3)
		var piece := debris.spawn_piece(Transform3D(rot, origin), data.meshes[i], shape, scale3, piece_lifetime, piece_fade_time)
		var body := piece.body
		var piece_mass := maxf(mass * data.volumes[i] / total, 0.01)
		body.mass = piece_mass
		body.collision_layer = piece_collision_layer
		body.collision_mask = piece_collision_mask
		body.physics_material_override = piece_physics_material
		var mi := piece.mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if piece_cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var kinds := data.get_surface_kinds(i)
		for s in kinds.size():
			mi.set_surface_override_material(s, outer_mat if kinds[s] == BalaFractureData.SURFACE_OUTER else inner_mat)

		var vel := Vector3.ZERO
		if inherit_velocity:
			vel = base_lin + base_ang.cross(origin - rb_pos)
		var push := Vector3.ZERO
		if impulse != Vector3.ZERO:
			var w := clampf(1.0 - origin.distance_to(hit_position) / (impulse_reach * 2.0), 0.15, 1.0)
			push += impulse * w / piece_mass
		if has_blast:
			var d := origin - blast_center
			var dist := d.length()
			var falloff := clampf(1.0 - dist / blast_radius, 0.0, 1.0)
			var dir := (d.normalized() if dist > 0.001 else Vector3.UP) + Vector3.UP * upward_bias
			push += dir.normalized() * blast_force * falloff / piece_mass
		if push.length() > max_piece_speed:
			push = push.normalized() * max_piece_speed
		body.linear_velocity = vel + push
		body.angular_velocity = base_ang + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * piece_spin


static var _scaled_cache := {}

static func _scaled_shape(src: ConvexPolygonShape3D, scale3: Vector3) -> ConvexPolygonShape3D:
	var key := "%d|%s" % [src.get_instance_id(), str(scale3.snapped(Vector3.ONE * 0.001))]
	if _scaled_cache.has(key):
		var cached = _scaled_cache[key]
		if is_instance_valid(cached):
			return cached
	if _scaled_cache.size() > 512:
		_scaled_cache.clear()
	var pts := PackedVector3Array()
	for p in src.points:
		pts.append(p * scale3)
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	_scaled_cache[key] = shape
	return shape


func _spawn_effects(at: Vector3) -> void:
	var host: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	var local_at := at
	if host is Node3D:
		local_at = (host as Node3D).global_transform.affine_inverse() * at
	if spawn_on_break != null:
		var fx := spawn_on_break.instantiate()
		if fx is Node3D:
			(fx as Node3D).position = local_at
		host.add_child(fx)
	if break_sound != null:
		var player := AudioStreamPlayer3D.new()
		player.stream = break_sound
		player.volume_db = break_sound_volume_db
		player.position = local_at
		player.finished.connect(player.queue_free)
		player.autoplay = true
		host.add_child(player)
