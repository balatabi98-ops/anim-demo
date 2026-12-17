class_name Ladder
extends Node3D
## Баспалдақ (саты). Түйін қабырғаның түбінде тұрады, өрмелейтін жағы +Z (басқан
## адам осы жаққа шығып тұрады). Көрінісі (бүйір таяқтар мен басқыштар) өзі жасалады.
## A ladder. The node sits at the foot of the wall; its climbing side faces local +Z.
## Builds its own rails and rungs when the scene starts.

## Баспалдақ шығаратын жердің биіктігі (метр). Height of the top it leads to.
@export var height := 3.6
## Бүйір таяқтардың арасы. Distance between the two rails.
@export var width := 0.5
## Басқыштардың арасы. Distance between rungs.
@export var rung_spacing := 0.3
## Таяқтар үстінен қаншалық шығып тұрады (ұстауға). Rails reach this far above the top.
@export var extend_above := 0.9
@export var build_visual := true
@export var material: Material


func _ready() -> void:
	add_to_group(&"ladder")
	if build_visual:
		_build_visual()


## Өрмелейтін жақтың бағыты (әлемде). Outward direction of the climbing side.
func get_normal() -> Vector3:
	var n := global_basis.z
	n.y = 0.0
	return n.normalized()


## Басқыш k-ның әлемдегі ортасы (0 = жер). World centre of rung k (0 = the ground).
func rung_point(k: float) -> Vector3:
	return global_position + Vector3.UP * k * rung_spacing


func rung_count() -> int:
	return int(floor((height + extend_above - 0.05) / rung_spacing))


func _build_visual() -> void:
	var mat := material
	if mat == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.62, 0.64, 0.66)
		m.metallic = 0.7
		m.roughness = 0.4
		mat = m
	var total := height + extend_above
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, total, 0.06)
		rail.mesh = bm
		rail.material_override = mat
		rail.position = Vector3(side * width * 0.5, total * 0.5, 0.0)
		add_child(rail)
	for k in range(1, rung_count() + 1):
		var rung := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018
		cm.bottom_radius = 0.018
		cm.height = width
		rung.mesh = cm
		rung.material_override = mat
		rung.position = Vector3(0.0, k * rung_spacing, 0.0)
		rung.rotation.z = PI * 0.5
		add_child(rung)
