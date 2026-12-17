class_name WaterVolume
extends Node3D
## Су көлемі. Түйін судың түбінің ортасында, бетінің биіктігі - size.y. Мөлдір су
## беті өзі жасалады. Кейіпкер (player.gd) осы топтан суды іздейді.
## A body of water. The node sits at the middle of the bottom; the surface is at
## size.y. Builds a see-through surface; the player looks it up by group.

@export var size := Vector3(6, 1.45, 8)
@export var build_visual := true
@export var color := Color(0.18, 0.45, 0.62, 0.55)


func _ready() -> void:
	add_to_group(&"water")
	if build_visual:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.position = Vector3(0, size.y * 0.5, 0)
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.metallic_specular = 0.8
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## Су бетінің биіктігі (әлемде). World height of the surface.
func surface_y() -> float:
	return global_position.y + size.y


## Нүкте су үстінде не ішінде ме (көлденең шекарада). Is the point above the pool's
## footprint and below the surface plus margin?
func covers(p: Vector3, margin := 0.0) -> bool:
	var local := to_local(p)
	return absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.z * 0.5 and local.y >= -0.5 and local.y <= size.y + margin


## Берілген нүктедегі тереңдік (су беті - нүкте), су жоқ болса -1.
## Depth of the point below the surface, or -1 when outside the water.
static func depth_at(tree: SceneTree, p: Vector3) -> float:
	for node in tree.get_nodes_in_group(&"water"):
		var w := node as WaterVolume
		if w != null and w.covers(p, 0.3):
			return w.surface_y() - p.y
	return -1.0
