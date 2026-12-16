@icon("res://addons/bala_destruction/icons/explosion.svg")
class_name BalaExplosion
extends Node3D
## A blast: pushes physics bodies away, damages anything in range and breaks
## [BalaDestructible] nodes.
##
## Add it to the scene where it should go off; by default it explodes as soon as it
## enters the tree and frees itself afterwards. Or call it from code:
## [codeblock]
## BalaExplosion.spawn(self, hit_position, 4.0, 25.0, 80.0)
## [/codeblock]
## Any node (or its parent) that has a method named [member damage_method]
## ([code]apply_damage(amount, hit_position, impulse)[/code] by default) gets damage,
## so your characters and vehicles can react too. [RigidBody3D] and
## [PhysicalBone3D] (ragdolls) are pushed.

## Emitted right after the blast was applied.
signal exploded(position: Vector3)
## Emitted for every body that was hit.
signal body_hit(body: Node3D, damage: float, impulse: Vector3)

@export_group("Blast")
## Reach of the blast (meters).
@export var radius: float = 5.0
## Push at the center (N·s). A 1 kg body at the center gets this many m/s.
@export var force: float = 20.0
## Damage at the center.
@export var damage: float = 100.0
## 1 = linear falloff, 2 = drops faster near the edge, 0.5 = stays strong longer.
@export_range(0.1, 4.0) var falloff_exponent: float = 1.0
## Extra upward push (0 = none). Makes things fly up instead of along the ground.
@export var upward_bias: float = 0.3
## Physics layers that are affected.
@export_flags_3d_physics var collision_mask: int = 0xFFFFFFFF
## Most bodies one blast can touch.
@export var max_bodies: int = 64

@export_group("Cover")
## Walls between the blast and a target block it.
@export var require_line_of_sight: bool = false
## Layers that count as cover.
@export_flags_3d_physics var cover_mask: int = 1
## Share of damage and push that still goes through cover (0..1).
@export_range(0.0, 1.0) var cover_multiplier: float = 0.0

@export_group("Damage")
## Method called on hit nodes (or their parents): [code]method(amount, hit_position, impulse)[/code].
@export var damage_method: StringName = &"apply_damage"
## Look this many parents up for a node with [member damage_method].
@export var damage_parent_depth: int = 3

@export_group("Timing")
## Explode when added to the scene.
@export var explode_on_ready: bool = true
## Wait this long before exploding (chain reactions look better with 0.1..0.2).
@export var delay: float = 0.0
## Free this node after the effects finish.
@export var auto_free: bool = true
## Seconds to stay alive after the blast (for effects and sound).
@export var free_after: float = 2.0

@export_group("Effects")
## Scene spawned at the blast (your particles, decals, camera shake...).
@export var effect_scene: PackedScene
## Sound played at the blast.
@export var sound: AudioStream
## Volume of [member sound].
@export var sound_volume_db: float = 0.0
## Small built-in burst of particles (cheap, works on mobile renderers).
@export var builtin_particles: bool = true
## Built-in flash of light.
@export var builtin_flash: bool = true

var has_exploded: bool = false


## Makes an explosion at [param position] (world space) under [param context]'s scene.
static func spawn(context: Node, position: Vector3, blast_radius: float = 5.0, blast_force: float = 20.0, blast_damage: float = 100.0) -> BalaExplosion:
	var tree := context.get_tree()
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	var e := BalaExplosion.new()
	e.radius = blast_radius
	e.force = blast_force
	e.damage = blast_damage
	if host is Node3D:
		e.position = (host as Node3D).global_transform.affine_inverse() * position
	else:
		e.position = position
	host.add_child(e)
	return e


func _ready() -> void:
	if not explode_on_ready:
		return
	if delay > 0.0:
		get_tree().create_timer(delay, false, true).timeout.connect(explode)
	else:
		explode()


## Strength (0..1) of the blast at [param distance] from the center.
func get_falloff(distance: float) -> float:
	if radius <= 0.0:
		return 0.0
	return pow(clampf(1.0 - distance / radius, 0.0, 1.0), falloff_exponent)


## Sets the blast off now. Does nothing the second time.
func explode() -> void:
	if has_exploded or not is_inside_tree():
		return
	has_exploded = true
	var center := global_position
	var world := get_world_3d()
	var space := world.direct_space_state if world != null else null

	var receivers := {}  # instance id -> true, so nothing is damaged twice
	var seen := {}  # colliders already collected (kept apart from receivers, so a body that is its own receiver still gets damage)
	var destructibles: Array[BalaDestructible] = []
	var bodies: Array[Node3D] = []

	if space != null and radius > 0.0:
		var sphere := SphereShape3D.new()
		sphere.radius = radius
		var params := PhysicsShapeQueryParameters3D.new()
		params.shape = sphere
		params.transform = Transform3D(Basis(), center)
		params.collision_mask = collision_mask
		params.collide_with_areas = false
		params.collide_with_bodies = true
		for hit in space.intersect_shape(params, max_bodies):
			var col = hit.get("collider")
			if not (col is Node3D) or seen.has(col.get_instance_id()):
				continue
			seen[col.get_instance_id()] = true
			var d := _find_destructible(col)
			if d != null:
				if not receivers.has(d.get_instance_id()):
					receivers[d.get_instance_id()] = true
					destructibles.append(d)
				if not d.is_broken:
					bodies.append(col)
			else:
				bodies.append(col)

	# Destructibles without collision are still found through their group.
	for node in get_tree().get_nodes_in_group(BalaDestructible.GROUP):
		var d := node as BalaDestructible
		if d == null or receivers.has(d.get_instance_id()) or d.is_broken:
			continue
		if d.get_closest_point(center).distance_to(center) <= radius:
			receivers[d.get_instance_id()] = true
			destructibles.append(d)

	for d in destructibles:
		if not is_instance_valid(d) or d.is_broken:
			continue
		var point := d.get_closest_point(center)
		var f := get_falloff(point.distance_to(center)) * _cover_factor(space, center, point, d)
		if f <= 0.0:
			continue
		d.apply_explosion(center, radius, force * f, damage * f, upward_bias)
		body_hit.emit(d, damage * f, Vector3.ZERO)

	for body in bodies:
		if not is_instance_valid(body) or body.is_queued_for_deletion():
			continue
		var owner_d := _find_destructible(body)
		if owner_d != null and owner_d.is_broken:
			continue
		var point := body.global_position
		var dist := point.distance_to(center)
		var f := get_falloff(dist) * _cover_factor(space, center, point, body)
		if f <= 0.0:
			continue
		var dir := (point - center).normalized() if dist > 0.001 else Vector3.UP
		dir = (dir + Vector3.UP * upward_bias).normalized()
		var impulse := dir * force * f
		if body is RigidBody3D:
			var rb := body as RigidBody3D
			if not rb.freeze:
				rb.sleeping = false
				rb.apply_central_impulse(impulse)
				# A little tumble looks much better than a straight slide.
				rb.apply_torque_impulse(dir.cross(Vector3.UP).normalized() * impulse.length() * 0.05 if absf(dir.y) < 0.99 else Vector3.ZERO)
		elif body is PhysicalBone3D:
			(body as PhysicalBone3D).apply_central_impulse(impulse)
		var receiver := _find_receiver(body)
		if receiver != null and not receivers.has(receiver.get_instance_id()):
			receivers[receiver.get_instance_id()] = true
			receiver.call(damage_method, damage * f, point, impulse)
		body_hit.emit(body, damage * f, impulse)

	_play_effects()
	exploded.emit(center)
	if auto_free:
		get_tree().create_timer(maxf(free_after, 0.05), false).timeout.connect(queue_free)


func _find_destructible(node: Node) -> BalaDestructible:
	var n := node
	for _i in 6:
		if n == null:
			return null
		if n is BalaDestructible:
			return n
		n = n.get_parent()
	return null


func _find_receiver(node: Node) -> Node:
	if damage_method == &"":
		return null
	var n := node
	for _i in damage_parent_depth + 1:
		if n == null:
			return null
		if n.has_method(damage_method):
			return n
		n = n.get_parent()
	return null


func _cover_factor(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, target: Node) -> float:
	if not require_line_of_sight or space == null:
		return 1.0
	var exclude: Array[RID] = []
	_collect_rids(target, exclude)
	var q := PhysicsRayQueryParameters3D.create(from, to, cover_mask, exclude)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return 1.0
	return cover_multiplier


func _collect_rids(node: Node, out: Array[RID]) -> void:
	if node is CollisionObject3D:
		out.append((node as CollisionObject3D).get_rid())
	for c in node.get_children():
		_collect_rids(c, out)


func _play_effects() -> void:
	var host: Node = self
	if effect_scene != null:
		var fx := effect_scene.instantiate()
		var tree_host: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
		if fx is Node3D:
			if tree_host is Node3D:
				(fx as Node3D).position = (tree_host as Node3D).global_transform.affine_inverse() * global_position
			else:
				(fx as Node3D).position = global_position
		tree_host.add_child(fx)
	if sound != null:
		var player := AudioStreamPlayer3D.new()
		player.stream = sound
		player.volume_db = sound_volume_db
		player.autoplay = true
		host.add_child(player)
		free_after = maxf(free_after, sound.get_length() + 0.1)
	if builtin_particles:
		host.add_child(_make_particles())
	if builtin_flash:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.7, 0.35)
		light.light_energy = 6.0
		light.omni_range = radius * 1.5
		host.add_child(light)
		var tw := create_tween()
		tw.tween_property(light, "light_energy", 0.0, 0.3)
		tw.tween_callback(light.queue_free)


func _make_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 24
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = radius * 0.8
	p.initial_velocity_max = radius * 2.0
	p.gravity = Vector3(0, -6, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.4))
	grad.set_color(1, Color(0.25, 0.22, 0.2, 0.0))
	p.color_ramp = grad
	var mesh := SphereMesh.new()
	mesh.radius = 0.12 * maxf(radius / 4.0, 0.5)
	mesh.height = mesh.radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.mesh = mesh
	p.emitting = true
	return p
