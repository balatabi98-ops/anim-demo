class_name WeaponPickup
extends Area3D
## Жерде айналып тұрған қару. Кейіпкер жанынан өтсе, қаруды алады.
## A spinning weapon on the ground; walk into it to pick it up.

@export var weapon: StringName = WeaponModels.SWORD
## Алынған соң қайта пайда болу уақыты (0 - қайта шықпайды). Respawn time, 0 = never.
@export var respawn_time := 0.0
## Тасталған қару бірден қайта алынбасын (с). Delay before a dropped weapon can be taken.
@export var pickup_delay := 0.0

var _model: Node3D
var _t := 0.0
var _label: Label3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # кейіпкер (player layer)
	monitoring = true
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.8
	cs.shape = sh
	cs.position.y = 0.8
	add_child(cs)
	_model = WeaponModels.make_sword() if weapon == WeaponModels.SWORD else WeaponModels.make_pistol()
	_model.scale = Vector3.ONE * (1.0 if weapon == WeaponModels.SWORD else 2.0)
	_model.position.y = 0.75 if weapon == WeaponModels.SWORD else 0.9
	_model.rotation_degrees = Vector3(0, 0, 90) if weapon == WeaponModels.SWORD else Vector3.ZERO
	var holder := Node3D.new()
	holder.name = "Spin"
	add_child(holder)
	holder.add_child(_model)
	var light := OmniLight3D.new()
	light.position.y = 0.9
	light.light_color = Color(1.0, 0.85, 0.45)
	light.light_energy = 0.8
	light.omni_range = 2.0
	add_child(light)
	_label = Label3D.new()
	_label.text = "Қылыш" if weapon == WeaponModels.SWORD else "Тапанша"
	_label.position.y = 1.55
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 40
	_label.pixel_size = 0.005
	_label.outline_size = 10
	add_child(_label)
	body_entered.connect(_on_body_entered)
	if pickup_delay > 0.0:
		monitoring = false
		get_tree().create_timer(pickup_delay).timeout.connect(func() -> void:
			if visible:
				monitoring = true)


func _process(delta: float) -> void:
	_t += delta
	var spin := get_node("Spin") as Node3D
	spin.rotation.y = _t * 1.6
	spin.position.y = sin(_t * 2.2) * 0.07


func _on_body_entered(body: Node3D) -> void:
	if not visible or not body.has_method("give_weapon"):
		return
	body.give_weapon(weapon)
	take()


## Алынды: жасырамыз (керек болса кейін қайта шығады). Hide; respawn later if set.
func take() -> void:
	visible = false
	set_deferred("monitoring", false)
	if respawn_time > 0.0:
		get_tree().create_timer(respawn_time).timeout.connect(func() -> void:
			visible = true
			monitoring = true)
