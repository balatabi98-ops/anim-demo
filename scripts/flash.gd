class_name Flash
extends Node3D
## Жарылыстың жарқылы мен шары (жеңіл, телефонға арналған). A cheap explosion flash.

var _t := 0.0
var _light: OmniLight3D
var _ball: MeshInstance3D
var _mat: StandardMaterial3D


static func spawn(parent: Node, at: Vector3) -> Flash:
	var f := Flash.new()
	parent.add_child(f)
	f.global_position = at
	return f


func _ready() -> void:
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.7, 0.35)
	_light.light_energy = 6.0
	_light.omni_range = 7.0
	add_child(_light)
	_ball = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 16
	s.rings = 8
	_ball.mesh = s
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(1.0, 0.75, 0.3, 0.9)
	_ball.material_override = _mat
	add_child(_ball)


func _process(delta: float) -> void:
	_t += delta
	var k := _t / 0.45
	_ball.scale = Vector3.ONE * lerpf(0.4, 4.0, minf(k, 1.0))
	_mat.albedo_color.a = 0.9 * (1.0 - k)
	_light.light_energy = 6.0 * maxf(1.0 - k, 0.0)
	if k >= 1.0:
		queue_free()
