extends Spatial
# A weapon or a box of ammo lying on the floor of a house.

var weapon_name = ""     # set for a weapon
var ammo_type = ""       # set for an ammo box
var amount = 0           # rounds in the box, or in the gun's magazine

const AMMO_COLORS = {"ammo_pistol": Color(0.85, 0.65, 0.2), "ammo_smg": Color(0.25, 0.55, 0.85), "ammo_rifle": Color(0.25, 0.65, 0.3), "ammo_shells": Color(0.8, 0.2, 0.15)}


func _ready():
	add_to_group("pickup")
	add_to_group("cullable")
	if weapon_name != "":
		var path = "res://assets/weapons/%s.gltf" % weapon_name
		if weapon_name == "SMG":
			path = "res://assets/models/weapons/smg/SMG.gltf"
		elif weapon_name.begins_with("Rifle"):
			path = "res://assets/models/weapons/rifle/Rifle.gltf"
		elif weapon_name.begins_with("Pistol"):
			path = "res://assets/models/weapons/pistol/Pistol.gltf"
		var m = load(path).instance()
		m.scale = Vector3.ONE * 0.8
		m.rotation_degrees.z = 90
		m.translation.y = 0.12
		add_child(m)
	else:
		var box = CubeMesh.new()
		box.size = Vector3(0.4, 0.22, 0.28)
		var mat = SpatialMaterial.new()
		mat.albedo_color = AMMO_COLORS[ammo_type]
		mat.emission_enabled = true
		mat.emission = AMMO_COLORS[ammo_type] * 0.35
		var mi = MeshInstance.new()
		mi.mesh = box
		mi.material_override = mat
		mi.translation.y = 0.11
		add_child(mi)


func get_weapon_pickup_data():
	if weapon_name != "":
		return {"Name": weapon_name, "Ammo": amount}
	return {"Name": ammo_type, "Ammo": amount}
