class_name WeaponModels
extends RefCounted
## Қарулардың қарапайым 3D үлгілері (кодпен жасалады, сырттан файл керек емес).
## Simple procedural weapon models: no extra files needed.
##
## Екеуінің де басы (0,0,0) - тұтқаның ортасы, яғни алақанның ішіндегі нүкте.
## Қылыш: жүзі +Y бойымен, өткір жиегі Z бойымен.
## Тапанша: ұңғысы -Z бойымен (алға), тұтқасы -Y бойымен (төмен).
## Origin is the middle of the grip (inside the fist). Sword blade runs +Y with its
## edge along Z; pistol barrel points -Z and the grip hangs down -Y.

const SWORD := &"sword"
const PISTOL := &"pistol"


static func _mat(color: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	return m


static func _part(parent: Node3D, part_name: String, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func make_sword() -> Node3D:
	var root := Node3D.new()
	root.name = "Sword"
	var steel := _mat(Color(0.78, 0.8, 0.84), 0.9, 0.22)
	var leather := _mat(Color(0.22, 0.12, 0.07), 0.0, 0.8)
	var brass := _mat(Color(0.75, 0.58, 0.25), 0.8, 0.35)
	var grip := CylinderMesh.new()
	grip.top_radius = 0.017
	grip.bottom_radius = 0.019
	grip.height = 0.19
	grip.radial_segments = 10
	grip.rings = 1
	_part(root, "Grip", grip, Vector3(0, 0.0, 0), leather)
	var pommel := SphereMesh.new()
	pommel.radius = 0.028
	pommel.height = 0.05
	pommel.radial_segments = 10
	pommel.rings = 5
	_part(root, "Pommel", pommel, Vector3(0, -0.11, 0), brass)
	var guard := BoxMesh.new()
	guard.size = Vector3(0.03, 0.03, 0.2)
	_part(root, "Guard", guard, Vector3(0, 0.11, 0), brass)
	var blade := BoxMesh.new()
	blade.size = Vector3(0.008, 0.72, 0.048)
	_part(root, "Blade", blade, Vector3(0, 0.485, 0), steel)
	var tip := PrismMesh.new()
	tip.size = Vector3(0.048, 0.1, 0.008)
	# Призманың ұшы +Y-те, ал ені X бойымен: Z-ке бұрамыз. Prism width is X: turn it onto Z.
	_part(root, "Tip", tip, Vector3(0, 0.895, 0), steel, Vector3(0, 90, 0))
	return root


static func make_pistol() -> Node3D:
	var root := Node3D.new()
	root.name = "Pistol"
	var black := _mat(Color(0.08, 0.08, 0.09), 0.6, 0.4)
	var dark := _mat(Color(0.2, 0.2, 0.22), 0.7, 0.35)
	var grip := BoxMesh.new()
	grip.size = Vector3(0.03, 0.115, 0.045)
	_part(root, "Grip", grip, Vector3(0, -0.005, 0.005), black, Vector3(-12, 0, 0))
	var frame := BoxMesh.new()
	frame.size = Vector3(0.028, 0.028, 0.17)
	_part(root, "Frame", frame, Vector3(0, 0.06, -0.05), black)
	var slide := BoxMesh.new()
	slide.size = Vector3(0.03, 0.03, 0.19)
	_part(root, "Slide", slide, Vector3(0, 0.088, -0.055), dark)
	var guard := TorusMesh.new()
	guard.inner_radius = 0.012
	guard.outer_radius = 0.018
	guard.rings = 8
	guard.ring_segments = 6
	_part(root, "TriggerGuard", guard, Vector3(0, 0.035, -0.04), black, Vector3(0, 0, 90))
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0.088, -0.16)
	root.add_child(muzzle)
	return root


## Алақанға қатысты орналасу (hand_r сүйегінің координатасында).
## Саусақтар +Y бойымен, сұқ саусақ +Z жақта, шынашақ -Z жақта.
## Placement in hand_r bone space: fingers point +Y, index side +Z, pinky side -Z.
static func grip_transform() -> Transform3D:
	var b := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
	return Transform3D(b, Vector3(-0.03, 0.085, 0.0))
