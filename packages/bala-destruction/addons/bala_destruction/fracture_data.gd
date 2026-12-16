@tool
@icon("res://addons/bala_destruction/icons/fracture_data.svg")
class_name BalaFractureData
extends Resource
## Pre-computed pieces of a fractured mesh.
##
## Made by [method BalaFracture.fracture] (or the "Bake fracture" button on a
## [BalaDestructible]). All positions are in the local space of the source mesh.
## One resource can be shared by any number of destructibles that use the same mesh.

## Surface kind of a piece surface: outside of the original mesh.
const SURFACE_OUTER := 0
## Surface kind of a piece surface: new face created by the cut.
const SURFACE_INNER := 1

## Mesh of every piece, centered on the piece's center of mass.
@export var meshes: Array[ArrayMesh] = []
## Collision shape of every piece (same local space as its mesh).
@export var shapes: Array[ConvexPolygonShape3D] = []
## Center of mass of every piece in the source mesh's local space.
@export var centers: PackedVector3Array = PackedVector3Array()
## Volume of every piece (m³ in mesh space).
@export var volumes: PackedFloat32Array = PackedFloat32Array()
## For every piece, the kind of each surface ([constant SURFACE_OUTER] or [constant SURFACE_INNER]).
@export var surface_kinds: Array = []
## Bounds of the source mesh.
@export var source_aabb: AABB
## Sum of all piece volumes.
@export var total_volume: float = 0.0
## Seed used to make the pieces (for reference).
@export var random_seed: int = 0


## Number of pieces.
func get_piece_count() -> int:
	return meshes.size()


## Adds one piece. Used by [BalaFracture].
func add_piece(mesh: ArrayMesh, shape: ConvexPolygonShape3D, center: Vector3, volume: float, kinds: PackedInt32Array) -> void:
	meshes.append(mesh)
	shapes.append(shape)
	centers.append(center)
	volumes.append(volume)
	surface_kinds.append(kinds)
	total_volume += volume


## Returns the surface kinds of piece [param index].
func get_surface_kinds(index: int) -> PackedInt32Array:
	if index < 0 or index >= surface_kinds.size():
		return PackedInt32Array()
	return surface_kinds[index]
