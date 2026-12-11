extends CanvasLayer
## Ragdoll сынағына арналған батырмалар: жеңіл доп, күшті доп, мұнараға шығу.
## Lab buttons for the ragdoll: throw a light ball, throw a heavy ball, go up the fall tower.
## Пернетақта: 1, 2, 3. Keyboard: 1, 2, 3.

@export var player_path: NodePath
## Мұнара үстіндегі нүкте мен бағыт. Where the tower button puts the character.
@export var tower_top := Vector3(22, 4.05, -12.6)
@export var tower_yaw := PI

const BALLS := {
	# масса (кг), радиус (м), жылдамдық (м/с), түсі. mass, radius, speed, color
	&"light": [1.0, 0.12, 14.0, Color(0.3, 0.75, 1.0)],
	&"heavy": [6.0, 0.2, 16.0, Color(1.0, 0.35, 0.25)],
}

var _player: LabPlayer
var _box: VBoxContainer


func _ready() -> void:
	layer = 11
	_player = get_node_or_null(player_path) as LabPlayer
	_box = VBoxContainer.new()
	_box.name = "Buttons"
	_box.anchor_left = 1.0
	_box.anchor_right = 1.0
	_box.offset_left = -250.0
	_box.offset_right = -16.0
	_box.offset_top = 16.0
	_box.add_theme_constant_override("separation", 10)
	add_child(_box)
	_button("Жеңіл доп (1)", throw_ball.bind(&"light"))
	_button("Күшті доп (2)", throw_ball.bind(&"heavy"))
	_button("Мұнараға (3)", go_to_tower)
	# Бұл аймақтағы саусақты джойстик/камера алмауы үшін. Keep touches for the buttons.
	_box.add_to_group("touch_block")


func _button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(234, 64)
	b.add_theme_font_size_override("font_size", 24)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	_box.add_child(b)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("throw_light"):
		throw_ball(&"light")
	elif event.is_action_pressed("throw_heavy"):
		throw_ball(&"heavy")
	elif event.is_action_pressed("go_tower"):
		go_to_tower()


## Кейіпкердің кеудесіне доп лақтыру. Throws a ball from the camera side at the chest.
func throw_ball(kind: StringName) -> HitProjectile:
	if _player == null:
		return null
	var spec: Array = BALLS[kind]
	var cam := get_viewport().get_camera_3d()
	var target := _player.get_chest_position()
	var from := cam.global_position if cam else target + Vector3(0, 1, 4)
	# Камерадан сәл оңға және төмен, кейіпкерден 3–6 м. Start a few metres away.
	var to_target := target - from
	var dist := to_target.length()
	if dist > 6.0:
		from = target - to_target.normalized() * 6.0
	elif dist < 2.5:
		from = target - to_target.normalized() * 2.5
	var ball := HitProjectile.new()
	ball.name = "Ball_%s" % kind
	ball.mass = spec[0]
	ball.collision_layer = 8
	ball.collision_mask = 1 | 2 | 4 | 8
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = spec[1]
	cs.shape = sh
	ball.add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = spec[1]
	sm.height = spec[1] * 2.0
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = spec[3]
	mi.material_override = mat
	ball.add_child(mi)
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	ball.physics_material_override = pm
	var parent: Node = get_tree().current_scene if get_tree().current_scene else _player.get_parent()
	parent.add_child(ball)
	ball.global_position = from
	# Ауырлық күшін ескеріп, сәл жоғары лақтырамыз. Aim a little up to cancel gravity.
	var speed: float = spec[2]
	var flight := from.distance_to(target) / speed
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	ball.linear_velocity = (target - from).normalized() * speed + Vector3.UP * 0.5 * g * flight
	return ball


## Кейіпкерді құлау мұнарасының үстіне қою. Put the character on top of the fall tower.
func go_to_tower() -> void:
	if _player:
		_player.teleport(tower_top, tower_yaw)
