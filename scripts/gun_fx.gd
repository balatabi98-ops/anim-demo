class_name GunFx
extends Node3D
## Атыс әсері: ұңғыдағы жарқыл, оқтың ізі және тиген жердегі ұшқын (өте жеңіл).
## Shot effect: muzzle flash, a short tracer and an impact spark. Very cheap.

const LIFE := 0.12

var _t := 0.0
var _mats: Array[StandardMaterial3D] = []
var _light: OmniLight3D


static func spawn(parent: Node, from: Vector3, to: Vector3, hit: bool) -> GunFx:
	var fx := GunFx.new()
	parent.add_child(fx)
	fx._build(from, to, hit)
	return fx


func _glow(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	_mats.append(m)
	return m


func _build(from: Vector3, to: Vector3, hit: bool) -> void:
	global_position = from
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.8, 0.4)
	_light.light_energy = 3.0
	_light.omni_range = 3.0
	add_child(_light)
	var flash := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.06
	fm.height = 0.12
	fm.radial_segments = 8
	fm.rings = 4
	flash.mesh = fm
	flash.material_override = _glow(Color(1.0, 0.85, 0.4, 1.0))
	add_child(flash)
	var length := from.distance_to(to)
	if length > 0.2:
		var tracer := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.012, 0.012, length)
		tracer.mesh = tm
		tracer.material_override = _glow(Color(1.0, 0.9, 0.55, 0.7))
		add_child(tracer)
		tracer.global_transform = Transform3D(Basis.looking_at(to - from, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT), (from + to) * 0.5)
	if hit:
		var spark := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		sm.radial_segments = 8
		sm.rings = 4
		spark.mesh = sm
		spark.material_override = _glow(Color(1.0, 0.95, 0.7, 1.0))
		add_child(spark)
		spark.global_position = to


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / LIFE, 0.0, 1.0)
	for m in _mats:
		m.albedo_color.a = 1.0 - k
	_light.light_energy = 3.0 * (1.0 - k)
	if k >= 1.0:
		queue_free()
