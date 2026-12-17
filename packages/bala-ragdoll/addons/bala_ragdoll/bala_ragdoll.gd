@tool
@icon("res://addons/bala_ragdoll/icons/ragdoll.svg")
class_name BalaRagdoll
extends Node
## Turns a skinned character into a ragdoll: full ragdoll on death, partial
## ragdoll "flinch" on hits, impulses at the hit point, automatic settling
## (cheap on mobile) and a smooth blend back to animation when getting up.
##
## Add this node to a character, point [member skeleton] at its Skeleton3D and
## press "Build ragdoll" in the inspector (or leave
## [member build_at_runtime_if_missing] on). Then call [method ragdoll],
## [method hit] or [method recover] from your game code.

signal ragdoll_started
## Emitted when the ragdoll stopped moving and was put to sleep / frozen.
signal ragdoll_settled
## Emitted when a recovery starts. [param face_up] tells which get-up animation fits.
signal recovery_started(face_up: bool)
## Emitted when the character is fully back to animation.
signal recovered
signal hit_reaction_started(bone_name: StringName)

enum State { ANIMATED, HIT_REACTION, RAGDOLL, SETTLED, RECOVERING }
enum SettleMode {
	SLEEP,  ## Bodies are put to sleep. Cheap, and they wake up if something hits them.
	FREEZE, ## Bodies become static colliders. Cheapest; the corpse never moves again until hit() / ragdoll().
}

## The character's skeleton. If empty, the first Skeleton3D found under the parent is used.
@export var skeleton: Skeleton3D:
	set(v):
		skeleton = v
		update_configuration_warnings()

@export_group("Character")
## Node moved to where the ragdoll lies when the character gets up. Defaults to the parent.
@export var character_root: Node3D
## The character's own collision body (e.g. CharacterBody3D). Its shapes are disabled
## while ragdolled, the ragdoll never collides with it, and its velocity is inherited.
@export var character_body: CollisionObject3D
@export var animation_player: AnimationPlayer
@export var animation_tree: AnimationTree
## Pause the AnimationPlayer / AnimationTree while fully ragdolled (saves CPU).
@export var pause_animation_in_ragdoll := true

@export_group("Build")
@export var detail: BalaRagdollBuilder.Detail = BalaRagdollBuilder.Detail.MEDIUM
@export_range(1.0, 500.0, 0.5, "suffix:kg") var total_mass := 70.0
## Multiplies every collision radius and width.
@export_range(0.3, 3.0, 0.05) var thickness := 1.0
## Multiplies every joint limit. Below 1 = stiffer, above 1 = floppier.
@export_range(0.2, 2.0, 0.05) var joint_looseness := 1.0
@export_flags_3d_physics var ragdoll_collision_layer := 1
@export_flags_3d_physics var ragdoll_collision_mask := 1
## Manual bone mapping when auto detection fails: role -> bone name.
## Roles: hips, spine (Array of names), neck, head, l_upper_arm, l_lower_arm, l_hand,
## l_upper_leg, l_lower_leg, l_foot, l_toes (and the same with r_).
@export var bone_overrides: Dictionary = {}
## Build the physical bones when the game starts if none were built in the editor.
@export var build_at_runtime_if_missing := true

@export_group("Hits")
## Start the ragdoll with the character's current velocity (running, falling ...).
@export var inherit_velocity := true
## Small push (m/s) that bends the knees when a standing character goes limp,
## so it collapses instead of staying folded over on straight legs. 0 = off.
@export_range(0.0, 5.0, 0.1, "suffix:m/s") var knee_buckle := 1.0
## Seconds a partial "flinch" ragdoll lasts on hit().
@export_range(0.05, 3.0, 0.05, "suffix:s") var hit_reaction_time := 0.5
## How strongly physics shows during a flinch (0 = invisible, 1 = fully physical).
@export_range(0.0, 1.0, 0.05) var hit_reaction_influence := 0.9
## Highest speed (m/s) one hit may give a single body part. A stronger hit is
## shared with the parent parts, so hands and feet are not torn off. 0 = no limit.
@export_range(0.0, 100.0, 0.5, "suffix:m/s") var max_hit_speed := 10.0
## Keep the physical bones following the animation as kinematic hitboxes (for
## headshots with raycasts). Costs more physics time; off = cheapest.
@export var keep_hitboxes := false

@export_group("Recovery")
@export_range(0.05, 3.0, 0.05, "suffix:s") var recover_blend_time := 0.6
## Played on recover() when lying on the back (optional).
@export var get_up_face_up_animation: StringName
## Played on recover() when lying on the front (optional).
@export var get_up_face_down_animation: StringName
## Played on recover() when no get-up animation is set (optional).
@export var idle_animation: StringName
## Put the character root on the floor under the ragdoll when getting up.
@export var snap_root_to_floor := true

@export_group("Performance")
## Let ragdoll body parts collide with each other (more realistic, more expensive).
@export var self_collision := false
@export var settle_mode := SettleMode.SLEEP
## Below this speed (m/s) a body part counts as resting.
@export_range(0.0, 2.0, 0.01, "suffix:m/s") var settle_speed := 0.15
## How long every part must rest before the ragdoll is settled.
@export_range(0.0, 5.0, 0.05, "suffix:s") var settle_time := 0.6
## Force settling after this long, even if it still jitters. 0 = never.
@export_range(0.0, 60.0, 0.5, "suffix:s") var max_ragdoll_time := 8.0
## Most ragdolls simulating at once in the whole game (0 = no limit). When a
## new one starts, the oldest active one is settled. Shared by all BalaRagdolls.
@export_range(0, 64) var max_active_ragdolls := 6
## Caps how fast (rad/s) any body part may spin. Keeps light parts (hands, feet,
## head) from whipping around when the solver struggles. 0 = no cap.
@export_range(0.0, 200.0, 1.0, "suffix:rad/s") var max_angular_speed := 25.0
## Calms the ragdoll down when a joint is pulled apart (the physics solver can
## blow up in rare tangles). The body keeps moving as a whole, so it is not
## visible, but the arms and legs snap back instead of flying off.
@export var joint_guard := true

static var _active: Array = []
# collider instance id -> WeakRef(BalaRagdoll). Kept out of node metadata so
# saving a scene at runtime never tries to serialize the ragdoll node.
static var _by_collider: Dictionary = {}

var state: State = State.ANIMATED

var _sim: PhysicalBoneSimulator3D
var _hold: BalaRagdollPoseHold
var _bones: Array[PhysicalBone3D] = []
var _bone_body := {}      # bone id -> PhysicalBone3D
var _root_body: PhysicalBone3D
var _map := {}
var _rig_forward := Vector3.FORWARD   # in skeleton space
var _rig_up := Vector3.UP
var _time := 0.0
var _settle_timer := 0.0
var _blend_timer := 0.0
var _wake_check := 0.0
var _disabled_shapes: Array[CollisionShape3D] = []
var _anim_was_playing := false
var _ready_done := false
var _pending_velocity := Vector3.ZERO
var _pending_frames := 0
var _guard: Array = []    # [body, parent body, rest transform relative to the parent bone], parents first
var _guard_limit := 0.15  # skeleton units
var _guard_velocity := Vector3.ZERO  # average velocity while all joints were whole
var _guard_hits := 0  # how many times the guard stepped in (for tests and debugging)
var _guard_cooldown := 0.0


# ------------------------------------------------------------------ lifecycle

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_setup()


func _exit_tree() -> void:
	_active.erase(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for k in _by_collider.keys():
			var r = _by_collider[k].get_ref()
			if r == null or r == self:
				_by_collider.erase(k)


func _setup() -> void:
	if not skeleton:
		skeleton = _find_skeleton(get_parent())
	if not skeleton:
		push_error("BalaRagdoll '%s': no Skeleton3D found" % get_path())
		return
	if not character_root and get_parent() is Node3D:
		character_root = get_parent()
	if not character_body and get_parent() is CollisionObject3D:
		character_body = get_parent()
	# AnimationTree жоқ болса және AnimationPlayer берілмесе, көрші AnimationPlayer-ді
	# өзі табады, әйтпесе құлағанда анимация ойнай беріп, физикамен таласады (мойын
	# созылады). AnimationTree-ні кейіпкер өзі басқарады, оны өздігінен алмаймыз.
	# With no AnimationTree and no AnimationPlayer set, the sibling AnimationPlayer is
	# found; otherwise it keeps playing while ragdolled and fights the physics (e.g. a
	# stretched neck). An AnimationTree is left to the character's own script.
	if not animation_tree and not animation_player and get_parent():
		var has_tree := false
		for c in get_parent().get_children():
			if c is AnimationTree:
				has_tree = true
		if not has_tree:
			for c in get_parent().get_children():
				if c is AnimationPlayer:
					animation_player = c
					break
	_sim = find_simulator(skeleton)
	if not _sim and build_at_runtime_if_missing:
		_sim = BalaRagdollBuilder.build(skeleton, build_settings())
	if not _sim:
		push_error("BalaRagdoll '%s': no physical bones; press 'Build ragdoll' in the inspector" % get_path())
		return
	_bones = BalaRagdollBuilder.get_physical_bones(_sim)
	_map = BalaRagdollBoneMap.detect(skeleton, bone_overrides)
	_compute_rig_axes()
	BalaRagdollBuilder.rebase_joints_to_rest(_sim)
	_bone_body.clear()
	_root_body = null
	var best_depth := 1 << 30
	for pb in _bones:
		var id := pb.get_bone_id()
		_bone_body[id] = pb
		_by_collider[pb.get_instance_id()] = weakref(self)
		var d := BalaRagdollBuilder._depth(skeleton, id) if id != -1 else 1 << 29
		if d < best_depth:
			best_depth = d
			_root_body = pb
	_build_guard()
	# Collision exceptions are runtime-only, so they are set here.
	if character_body:
		_by_collider[character_body.get_instance_id()] = weakref(self)
		_sim.physical_bones_add_collision_exception(character_body.get_rid())
	if not self_collision:
		for i in _bones.size():
			for j in range(i + 1, _bones.size()):
				_bones[i].add_collision_exception_with(_bones[j])
	_sim.active = keep_hitboxes
	_hold = BalaRagdollPoseHold.new()
	_hold.name = "BalaRagdollPoseHold"
	_hold.active = false
	skeleton.add_child(_hold)
	skeleton.move_child(_hold, -1)
	_ready_done = true


## Settings Dictionary passed to [method BalaRagdollBuilder.build].
func build_settings() -> Dictionary:
	return {
		"detail": detail,
		"total_mass": total_mass,
		"thickness": thickness,
		"joint_looseness": joint_looseness,
		"collision_layer": ragdoll_collision_layer,
		"collision_mask": ragdoll_collision_mask,
		"overrides": bone_overrides,
	}


# ------------------------------------------------------------------ public API

## Full ragdoll. [param impulse] (N*s) is applied at [param hit_position] (global)
## to the body part named [param bone_name] or, if empty, the part closest to the hit.
func ragdoll(impulse := Vector3.ZERO, hit_position := Vector3.INF, bone_name: StringName = &"") -> void:
	if not _ready_done:
		return
	match state:
		State.RAGDOLL:
			_apply_impulse(impulse, hit_position, bone_name)
			return
		State.SETTLED:
			_wake()
			_apply_impulse(impulse, hit_position, bone_name)
			return
		State.HIT_REACTION:
			_sim.physical_bones_stop_simulation()
		State.RECOVERING:
			_hold.active = false
	var carried := _character_velocity() if inherit_velocity else Vector3.ZERO
	_register_active()
	_set_character_collision(false)
	_pause_animation(true)
	_relax_links()
	_sim.influence = 1.0
	_sim.active = true
	_rebuild_joints()
	_sim.physical_bones_start_simulation()
	_pending_velocity = Vector3.ZERO
	_pending_frames = 0
	if carried != Vector3.ZERO:
		var v := carried
		if true:
			# Bodies only accept a velocity once the physics server has switched
			# them to rigid mode, so it is (re)applied on the next physics frames.
			_pending_velocity = v
			_pending_frames = 2
			_push_velocity(v)
	_buckle_knees(carried)
	_guard_velocity = carried
	_guard_cooldown = 0.0
	_apply_impulse(impulse, hit_position, bone_name)
	state = State.RAGDOLL
	_time = 0.0
	_settle_timer = 0.0
	ragdoll_started.emit()


## A hit while alive plays a short partial-ragdoll flinch on the hit body part
## (arm, head, upper body ...). A hit on a ragdoll just pushes it.
func hit(impulse: Vector3, hit_position := Vector3.INF, bone_name: StringName = &"") -> void:
	if not _ready_done:
		return
	if state in [State.RAGDOLL, State.SETTLED]:
		ragdoll(impulse, hit_position, bone_name)
		return
	if state == State.RECOVERING:
		return
	var pb := _pick_body(hit_position, bone_name)
	if not pb:
		return
	var chain_root := _reaction_root(pb)
	if state == State.HIT_REACTION:
		_sim.physical_bones_stop_simulation()
	_sim.active = true
	_sim.influence = hit_reaction_influence
	_sim.physical_bones_start_simulation([StringName(skeleton.get_bone_name(chain_root.get_bone_id()))])
	if chain_root != pb and not pb.is_simulating_physics():
		pb = chain_root
	_push(pb, impulse, hit_position)
	state = State.HIT_REACTION
	_blend_timer = 0.0
	hit_reaction_started.emit(StringName(skeleton.get_bone_name(pb.get_bone_id())))


## Pushes every body part away from [param origin] (explosions). Starts the
## ragdoll if [param knock_down] is true, otherwise only flinches.
func explode(origin: Vector3, impulse: float, radius: float, knock_down := true) -> void:
	if not _ready_done:
		return
	if knock_down and state not in [State.RAGDOLL, State.SETTLED]:
		ragdoll()
	elif state == State.SETTLED:
		_wake()
	if state not in [State.RAGDOLL]:
		return
	for pb in _bones:
		var d := pb.global_position - origin
		var dist := d.length()
		if dist > radius:
			continue
		var dir := d.normalized() if dist > 0.001 else Vector3.UP
		pb.apply_central_impulse((dir + Vector3.UP * 0.3).normalized() * impulse * (1.0 - dist / radius) * (pb.mass / maxf(total_mass, 0.01)))


## Blends from the ragdoll back to animation. The character root is moved to
## where the body lies first. Plays the matching get-up animation if set.
func recover(blend_time := -1.0) -> void:
	if not _ready_done or state not in [State.RAGDOLL, State.SETTLED]:
		return
	var poses := _capture_ragdoll_pose()
	var face_up := is_face_up()
	var old_skel := skeleton.global_transform
	_place_root(face_up)
	var conv := skeleton.global_transform.affine_inverse() * old_skel
	for i in poses.size():
		poses[i] = conv * poses[i]
	_sim.physical_bones_stop_simulation()
	_sim.influence = 1.0
	_sim.active = keep_hitboxes
	_unregister_active()
	_set_character_collision(true)
	_pause_animation(false)
	var anim: StringName = get_up_face_up_animation if face_up else get_up_face_down_animation
	if anim == &"":
		anim = idle_animation
	if animation_player and anim != &"" and animation_player.has_animation(anim):
		animation_player.play(anim)
		animation_player.advance(0.0)
	_hold.set_global_poses(poses)
	_hold.influence = 1.0
	_hold.active = true
	_blend_timer = 0.0
	_recover_time = recover_blend_time if blend_time < 0.0 else blend_time
	state = State.RECOVERING
	recovery_started.emit(face_up)


## Instantly back to animation with no blend (respawn, object pooling).
func reset() -> void:
	if not _ready_done:
		return
	if _sim.is_simulating_physics():
		_sim.physical_bones_stop_simulation()
	_sim.influence = 1.0
	_sim.active = keep_hitboxes
	_hold.active = false
	_unregister_active()
	_set_character_collision(true)
	_pause_animation(false)
	state = State.ANIMATED


## Settles the ragdoll now (sleep or freeze, see [member settle_mode]).
func settle() -> void:
	if state != State.RAGDOLL:
		return
	for pb in _bones:
		var rid := pb.get_rid()
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
		if settle_mode == SettleMode.FREEZE:
			PhysicsServer3D.body_set_mode(rid, PhysicsServer3D.BODY_MODE_STATIC)
		else:
			PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_SLEEPING, true)
	_unregister_active()
	state = State.SETTLED
	_wake_check = 0.0
	ragdoll_settled.emit()


func is_ragdoll() -> bool:
	return state in [State.RAGDOLL, State.SETTLED]


## True when the ragdoll lies on its back (useful to pick a get-up animation).
func is_face_up() -> bool:
	if not _root_body:
		return true
	var fwd := (skeleton.global_transform.basis * _rig_forward).normalized()
	if _root_body.is_simulating_physics():
		var pose := _bone_global(_root_body)
		fwd = (skeleton.global_transform.basis * (pose.basis * (skeleton.get_bone_global_rest(_root_body.get_bone_id()).basis.inverse() * _rig_forward))).normalized()
	return fwd.dot(Vector3.UP) > 0.0


## World position of the ragdoll's root body part (hips). Handy for cameras.
func get_ragdoll_position() -> Vector3:
	if _root_body:
		return _root_body.global_position
	return character_root.global_position if character_root else Vector3.ZERO


## The PhysicalBone3D for a skeleton bone (or its closest parent with one).
func get_body_for_bone(bone_name: StringName) -> PhysicalBone3D:
	if not skeleton:
		return null
	var id := skeleton.find_bone(bone_name)
	while id != -1:
		if _bone_body.has(id):
			return _bone_body[id]
		id = skeleton.get_bone_parent(id)
	return null


## Name of the skeleton bone found for a body part, so code works on any rig.
## Roles: "hips", "neck", "head", "l_upper_arm", "l_lower_arm", "l_hand",
## "l_upper_leg", "l_lower_leg", "l_foot" (and the same with "r_").
## Returns &"" when the rig has no such bone.
func get_bone_for_role(role: String) -> StringName:
	if not skeleton or not _map.has(role) or _map[role] is Array or int(_map[role]) == -1:
		return &""
	return skeleton.get_bone_name(int(_map[role]))


func get_physical_bones() -> Array[PhysicalBone3D]:
	return _bones


## Finds the BalaRagdoll that owns a collider (its character body or one of its
## physical bones), e.g. from a raycast result. Returns null if none.
static func from_collider(collider: Object) -> BalaRagdoll:
	if collider == null or not is_instance_valid(collider):
		return null
	var ref: WeakRef = _by_collider.get(collider.get_instance_id())
	if ref:
		var r = ref.get_ref()
		if r is BalaRagdoll:
			return r
		_by_collider.erase(collider.get_instance_id())
	return null


## Finds the PhysicalBoneSimulator3D under a skeleton (or null).
static func find_simulator(sk: Skeleton3D) -> PhysicalBoneSimulator3D:
	for c in sk.get_children():
		if c is PhysicalBoneSimulator3D:
			return c
	return null


## How many ragdolls are simulating right now (all BalaRagdoll nodes).
static func active_count() -> int:
	return _active.size()


# ------------------------------------------------------------------ editor

## Editor: (re)builds the physical bones and saves them in the edited scene.
func editor_build() -> PhysicalBoneSimulator3D:
	var sk := skeleton if skeleton else _find_skeleton(get_parent())
	if not sk:
		push_error("BalaRagdoll: set 'skeleton' first")
		return null
	skeleton = sk
	var scene_root := get_tree().edited_scene_root if Engine.is_editor_hint() else owner
	var old := find_simulator(sk)
	if old:
		sk.remove_child(old)
		old.queue_free()
	var sim := BalaRagdollBuilder.build(sk, build_settings(), scene_root)
	update_configuration_warnings()
	return sim


func _get_configuration_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	var sk := skeleton if skeleton else _find_skeleton(get_parent())
	if not sk:
		w.append("Set 'skeleton' (or put this node next to a character that has a Skeleton3D).")
	elif not find_simulator(sk) and not build_at_runtime_if_missing:
		w.append("No physical bones yet: press 'Build ragdoll' in the inspector.")
	return w


# ------------------------------------------------------------------ internals

var _recover_time := 0.6

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not _ready_done:
		return
	if _pending_frames > 0:
		_pending_frames -= 1
		if state == State.RAGDOLL:
			_push_velocity(_pending_velocity)
	match state:
		State.RAGDOLL:
			_time += delta
			var moving := false
			var w_max2 := max_angular_speed * max_angular_speed
			for pb in _bones:
				if not moving and pb.linear_velocity.length_squared() > settle_speed * settle_speed:
					moving = true
				# Joint solvers can whip light parts into wild spins; cap them.
				if max_angular_speed > 0.0:
					var w := pb.angular_velocity
					if w.length_squared() > w_max2:
						pb.angular_velocity = w.normalized() * max_angular_speed
			if joint_guard:
				_check_joints(delta)
			_settle_timer = 0.0 if moving else _settle_timer + delta
			if _settle_timer >= settle_time or (max_ragdoll_time > 0.0 and _time >= max_ragdoll_time):
				settle()
		State.SETTLED:
			if settle_mode == SettleMode.SLEEP:
				_wake_check += delta
				if _wake_check >= 0.2:
					_wake_check = 0.0
					for pb in _bones:
						if pb.linear_velocity.length_squared() > 4.0 * settle_speed * settle_speed:
							state = State.RAGDOLL
							_time = 0.0
							_settle_timer = 0.0
							_register_active()
							break
		State.HIT_REACTION:
			_blend_timer += delta
			var t := clampf(_blend_timer / maxf(hit_reaction_time, 0.001), 0.0, 1.0)
			_sim.influence = hit_reaction_influence * (1.0 - t * t * (3.0 - 2.0 * t))
			if t >= 1.0:
				_sim.physical_bones_stop_simulation()
				_sim.influence = 1.0
				_sim.active = keep_hitboxes
				state = State.ANIMATED
		State.RECOVERING:
			_blend_timer += delta
			var t2 := clampf(_blend_timer / maxf(_recover_time, 0.001), 0.0, 1.0)
			_hold.influence = 1.0 - t2 * t2 * (3.0 - 2.0 * t2)
			if t2 >= 1.0:
				_hold.active = false
				state = State.ANIMATED
				recovered.emit()


func _build_guard() -> void:
	_guard.clear()
	var height := 0.0
	for pb in _bones:
		var id := pb.get_bone_id()
		height = maxf(height, skeleton.get_bone_global_rest(id).origin.y)
		var pid := skeleton.get_bone_parent(id)
		while pid != -1 and not _bone_body.has(pid):
			pid = skeleton.get_bone_parent(pid)
		if pid == -1:
			continue
		var rel := skeleton.get_bone_global_rest(pid).affine_inverse() * skeleton.get_bone_global_rest(id)
		_guard.append([pb, _bone_body[pid], rel, BalaRagdollBuilder._depth(skeleton, id)])
	_guard.sort_custom(func(a, b): return a[3] < b[3])
	# 15 cm on a 1.8 m human; scales with rigs in other units.
	_guard_limit = 0.15 * maxf(height, 0.01) / 1.6


## If a joint is torn apart, give every body the ragdoll's average velocity so
## the solver can pull the parts back together instead of feeding the blow-up.
func _check_joints(delta: float) -> void:
	_guard_cooldown -= delta
	var torn := false
	for g in _guard:
		var expected: Vector3 = _bone_global(g[1]) * (g[2] as Transform3D).origin
		if expected.distance_squared_to(_bone_global(g[0]).origin) > _guard_limit * _guard_limit:
			torn = true
			break
	var p := Vector3.ZERO
	var m := 0.0
	for pb in _bones:
		p += pb.linear_velocity * pb.mass
		m += pb.mass
	var avg := p / maxf(m, 0.001)
	if not torn:
		_guard_velocity = avg
		return
	# Right after a fix, a part pressed into the floor may still be a little
	# off; the joints pull it back by themselves.
	if _guard_cooldown > 0.0:
		return
	_guard_cooldown = 0.25
	_guard_hits += 1
	# Put every torn part back on its joint (parents first, so a whole limb
	# follows), in its rest bend; the solver cannot recover a joint that is
	# far apart or flipped over.
	var sk_xf := skeleton.global_transform
	for g in _guard:
		var child: PhysicalBone3D = g[0]
		var want := _bone_global(g[1]) * (g[2] as Transform3D)
		if want.origin.distance_squared_to(_bone_global(child).origin) > _guard_limit * _guard_limit * 0.25:
			var xf := sk_xf * want * child.body_offset
			# Through the server: a node transform set on a simulating bone is
			# overwritten by the physics state.
			PhysicsServer3D.body_set_state(child.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
			child.global_transform = xf
	# A blow-up adds energy, so go back to the speed from before it.
	var v := _guard_velocity if _guard_velocity.length_squared() < avg.length_squared() else avg
	for pb in _bones:
		PhysicsServer3D.body_set_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)
		pb.linear_velocity = v
		pb.angular_velocity = Vector3.ZERO


func _wake() -> void:
	for pb in _bones:
		var rid := pb.get_rid()
		if settle_mode == SettleMode.FREEZE:
			PhysicsServer3D.body_set_mode(rid, PhysicsServer3D.BODY_MODE_RIGID)
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_SLEEPING, false)
	_register_active()
	state = State.RAGDOLL
	_time = 0.0
	_settle_timer = 0.0


func _register_active() -> void:
	_active.erase(self)
	_active.append(self)
	if max_active_ragdolls > 0:
		while _active.size() > max_active_ragdolls:
			var oldest = _active[0]
			if is_instance_valid(oldest) and oldest != self:
				oldest.settle()
			_active.erase(oldest)


func _unregister_active() -> void:
	_active.erase(self)


func _pick_body(hit_position: Vector3, bone_name: StringName) -> PhysicalBone3D:
	if bone_name != &"":
		var b := get_body_for_bone(bone_name)
		if b:
			return b
	if hit_position != Vector3.INF and hit_position.is_finite():
		var best: PhysicalBone3D = null
		var best_d := INF
		for pb in _bones:
			var d := _distance_to_body(pb, hit_position)
			if d < best_d:
				best_d = d
				best = pb
		return best
	return _root_body


## Distance from a point to the body's main segment (approximates its shape).
func _distance_to_body(pb: PhysicalBone3D, p: Vector3) -> float:
	var xf := _body_world_transform(pb)
	var half := 0.0
	for c in pb.get_children():
		if c is CollisionShape3D and c.shape:
			var s = c.shape
			if s is CapsuleShape3D:
				half = maxf(half, s.height * 0.5 - s.radius)
			elif s is BoxShape3D:
				half = maxf(half, s.size.y * 0.5)
			break
	var axis := xf.basis.y.normalized()
	var a := xf.origin - axis * half
	var b := xf.origin + axis * half
	return Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p)


## Rebuilds every joint with the bodies in the rest pose, the pose the joint
## limits are measured from. A scene saved with a posed skeleton can load with
## joints built from mismatched transforms, which pulls the forearms off on the
## first physics step. Changing the joint type rebuilds the joint but resets
## its settings, so they are copied back. The simulation start then moves the
## bodies to the animated pose.
func _rebuild_joints() -> void:
	var sk_xf := skeleton.global_transform
	for pb in _bones:
		pb.global_transform = sk_xf * skeleton.get_bone_global_rest(pb.get_bone_id()) * pb.body_offset
	for pb in _bones:
		var jt := pb.joint_type
		if jt == PhysicalBone3D.JOINT_TYPE_NONE:
			continue
		var saved := {}
		for prop in pb.get_property_list():
			var n: String = prop.name
			if n.begins_with("joint_constraints/"):
				saved[n] = pb.get(n)
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		pb.joint_type = jt
		for n in saved:
			pb.set(n, saved[n])


## Bones with no body of their own that link two bodies (upper spine, neck,
## collar bones) go back to their rest pose. The joints are built for the rest
## pose, so a bent pose left there by the animation (a zombie's hunch) would
## stretch the neck or the chest while the body lies on the ground.
func _relax_links() -> void:
	var simulated := {}
	for pb in _bones:
		simulated[pb.get_bone_id()] = true
	var changed := false
	for i in skeleton.get_bone_count():
		if simulated.has(i) or not _has_simulated_ancestor(i, simulated) or not _has_simulated_descendant(i, simulated):
			continue
		skeleton.reset_bone_pose(i)
		changed = true
	if changed:
		skeleton.force_update_all_bone_transforms()


func _has_simulated_ancestor(bone: int, simulated: Dictionary) -> bool:
	var p := skeleton.get_bone_parent(bone)
	while p != -1:
		if simulated.has(p):
			return true
		p = skeleton.get_bone_parent(p)
	return false


func _has_simulated_descendant(bone: int, simulated: Dictionary) -> bool:
	for c in skeleton.get_bone_children(bone):
		if simulated.has(c) or _has_simulated_descendant(c, simulated):
			return true
	return false


## Where the body is now, simulated or following the animation.
func _body_world_transform(pb: PhysicalBone3D) -> Transform3D:
	if pb.is_simulating_physics():
		return pb.global_transform
	return skeleton.global_transform * skeleton.get_bone_global_pose(pb.get_bone_id()) * pb.body_offset


func _reaction_root(pb: PhysicalBone3D) -> PhysicalBone3D:
	var role: String = pb.get_meta(&"bala_role", "")
	match role:
		"hand", "lower_arm":
			# Flop the whole arm.
			var id := skeleton.get_bone_parent(pb.get_bone_id())
			while id != -1:
				if _bone_body.has(id):
					var parent_pb: PhysicalBone3D = _bone_body[id]
					if parent_pb.get_meta(&"bala_role", "") == "upper_arm":
						return parent_pb
					break
				id = skeleton.get_bone_parent(id)
		"hips":
			# Hips can not flinch alone (legs keep the character standing): use the upper body.
			for c in _bones:
				if c.get_meta(&"bala_role", "") == "spine":
					return c
		"upper_leg", "lower_leg", "foot":
			# Legs stay animated so the character keeps standing; react with the upper body.
			for c in _bones:
				if c.get_meta(&"bala_role", "") == "spine":
					return c
	return pb


func _apply_impulse(impulse: Vector3, hit_position: Vector3, bone_name: StringName) -> void:
	if impulse == Vector3.ZERO:
		return
	_push(_pick_body(hit_position, bone_name), impulse, hit_position)


func _push(pb: PhysicalBone3D, impulse: Vector3, hit_position: Vector3) -> void:
	if not pb or impulse == Vector3.ZERO:
		return
	# A light part (hand, foot) hit hard would be launched and tear the joints.
	# Like a real body, the push is shared with the parent parts (towards the
	# hips) until no part gets more than max_hit_speed from it. Total momentum
	# stays the same.
	var chain: Array[PhysicalBone3D] = [pb]
	var mass_sum := pb.mass
	var id := skeleton.get_bone_parent(pb.get_bone_id())
	while max_hit_speed > 0.0 and impulse.length() / mass_sum > max_hit_speed and id != -1:
		if _bone_body.has(id):
			var parent_pb: PhysicalBone3D = _bone_body[id]
			if parent_pb.is_simulating_physics():
				chain.append(parent_pb)
				mass_sum += parent_pb.mass
		id = skeleton.get_bone_parent(id)
	for body in chain:
		var share := impulse * (body.mass / mass_sum)
		if body == pb and hit_position != Vector3.INF and hit_position.is_finite():
			# Limit the lever arm so a far-off hit point does not spin the body wildly.
			var offset := hit_position - body.global_position
			if offset.length() > 0.5:
				offset = offset.normalized() * 0.5
			body.apply_impulse(share, offset)
		else:
			body.apply_central_impulse(share)


## Knees forward, hips down: a limp body folds at the knees like a real one.
## Velocities are set (not added): right after the switch to physics the
## bodies can still report an old, meaningless speed.
func _buckle_knees(carried: Vector3) -> void:
	if knee_buckle <= 0.0:
		return
	var basis := skeleton.global_transform.basis.orthonormalized()
	var fwd := (basis * _rig_forward).normalized()
	var up := (basis * _rig_up).normalized()
	for role in ["l_upper_leg", "r_upper_leg", "l_lower_leg", "r_lower_leg"]:
		var id: int = _map.get(role, -1)
		if id != -1 and _bone_body.has(id):
			var pb: PhysicalBone3D = _bone_body[id]
			pb.linear_velocity = carried + fwd * knee_buckle
	if _root_body:
		_root_body.linear_velocity = carried - up * knee_buckle


func _push_velocity(v: Vector3) -> void:
	for pb in _bones:
		if pb.is_simulating_physics() and pb.linear_velocity.dot(v) < v.length_squared() * 0.8:
			pb.linear_velocity = v


func _character_velocity() -> Vector3:
	if character_body is CharacterBody3D:
		return (character_body as CharacterBody3D).velocity
	if character_body is RigidBody3D:
		return (character_body as RigidBody3D).linear_velocity
	return Vector3.ZERO


func _set_character_collision(enabled: bool) -> void:
	if not character_body:
		return
	if not enabled:
		_disabled_shapes.clear()
		for c in character_body.get_children():
			if c is CollisionShape3D and not c.disabled:
				_disabled_shapes.append(c)
				c.set_deferred(&"disabled", true)
		if character_body is CharacterBody3D:
			(character_body as CharacterBody3D).velocity = Vector3.ZERO
	else:
		for c in _disabled_shapes:
			if is_instance_valid(c):
				c.set_deferred(&"disabled", false)
		_disabled_shapes.clear()


func _pause_animation(paused: bool) -> void:
	if not pause_animation_in_ragdoll:
		return
	if animation_tree:
		animation_tree.active = not paused
	elif animation_player:
		if paused:
			_anim_was_playing = animation_player.is_playing()
			if _anim_was_playing:
				animation_player.pause()
		elif _anim_was_playing and not animation_player.is_playing():
			animation_player.play()


## Bone pose (skeleton space) of a simulated body.
func _bone_global(pb: PhysicalBone3D) -> Transform3D:
	return skeleton.global_transform.affine_inverse() * pb.global_transform * pb.body_offset.affine_inverse()


## Global pose (skeleton space) of every bone as the ragdoll shows it right now.
func _capture_ragdoll_pose() -> Array[Transform3D]:
	var n := skeleton.get_bone_count()
	var poses: Array[Transform3D] = []
	poses.resize(n)
	var done := PackedByteArray()
	done.resize(n)
	var queue: Array[int] = []
	for b in skeleton.get_parentless_bones():
		queue.append(b)
	while not queue.is_empty():
		var i: int = queue.pop_front()
		var pb: PhysicalBone3D = _bone_body.get(i)
		if pb and pb.is_simulating_physics():
			poses[i] = _bone_global(pb)
		else:
			var p := skeleton.get_bone_parent(i)
			var local := skeleton.get_bone_pose(i)
			poses[i] = local if p == -1 else poses[p] * local
		done[i] = 1
		for c in skeleton.get_bone_children(i):
			queue.append(c)
	return poses


func _place_root(face_up: bool) -> void:
	if not character_root or not _root_body:
		return
	var hips_pos := _root_body.global_position
	var target := hips_pos
	target.y = character_root.global_position.y
	if snap_root_to_floor and character_root.is_inside_tree():
		var space := character_root.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(hips_pos + Vector3.UP * 0.3, hips_pos + Vector3.DOWN * 3.0)
		var ex: Array[RID] = []
		for pb in _bones:
			ex.append(pb.get_rid())
		if character_body:
			ex.append(character_body.get_rid())
		q.exclude = ex
		var res := space.intersect_ray(q)
		if not res.is_empty():
			target = res.position
	# Yaw: stand up facing along the body (head direction when face down,
	# feet direction when face up), the usual layout of get-up animations.
	var head_pb := get_body_for_bone(skeleton.get_bone_name(_map.get("head", -1))) if _map.get("head", -1) != -1 else null
	var root_xf := character_root.global_transform
	if head_pb and head_pb != _root_body:
		var along := head_pb.global_position - hips_pos
		along.y = 0.0
		if along.length() > 0.05:
			var desired := along.normalized() * (-1.0 if face_up else 1.0)
			var current := skeleton.global_transform.basis * _rig_forward
			current.y = 0.0
			if current.length() > 0.001:
				current = current.normalized()
				var angle := current.signed_angle_to(desired, Vector3.UP)
				root_xf.basis = Basis(Vector3.UP, angle) * root_xf.basis
	root_xf.origin = target
	character_root.global_transform = root_xf
	if character_root is CharacterBody3D:
		(character_root as CharacterBody3D).velocity = Vector3.ZERO


func _compute_rig_axes() -> void:
	if _map.get("hips", -1) == -1 or _map.get("head", -1) == -1 or _map.get("l_upper_leg", -1) == -1 or _map.get("r_upper_leg", -1) == -1:
		return
	var hips := skeleton.get_bone_global_rest(_map.hips).origin
	var head := skeleton.get_bone_global_rest(_map.head).origin
	var lat := skeleton.get_bone_global_rest(_map.l_upper_leg).origin - skeleton.get_bone_global_rest(_map.r_upper_leg).origin
	_rig_up = (head - hips).normalized()
	lat = (lat - _rig_up * lat.dot(_rig_up)).normalized()
	_rig_forward = lat.cross(_rig_up).normalized()


static func _find_skeleton(n: Node) -> Skeleton3D:
	if not n:
		return null
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skeleton(c)
		if s:
			return s
	return null
