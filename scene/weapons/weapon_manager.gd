extends Spatial

export(NodePath) var ray_path

const GUNS = {
	"Pistol_A": "res://scene/weapons/armed/pistol/pistol_a/pistol_a.tscn",
	"Pistol_B": "res://scene/weapons/armed/pistol/pistol_b/pistol_b.tscn",
	"Rifle_A": "res://scene/weapons/armed/rifle/rifle_a/rifle_a.tscn",
	"Rifle_B": "res://scene/weapons/armed/rifle/rifle_b/rifle_b.tscn",
	"SMG": "res://scene/weapons/armed/smg/smg.tscn",
	"Shotgun": "res://scene/weapons/armed/shotgun/shotgun.tscn"
}
# damage, reach, cooldown
const MELEE = {
	"Knife": [30, 2.0, 0.25], "Axe": [75, 2.4, 0.7], "WoodenBat_Barbed": [55, 2.5, 0.5],
	"WoodenBat_Saw": [65, 2.5, 0.55], "Spear": [50, 3.4, 0.55], "Guitar": [40, 2.5, 0.6]
}
const SLOT_ORDER = ["Empty", "Primary", "Secondary", "Melee"]

var weapons = {}
var hud
var current_weapon
var current_weapon_slot = "Empty"
var changing_weapon = false
var unequipped_weapon = false
var weapon_index = 0


func _ready():
	hud = owner.get_node("HUD")
	get_node(ray_path).add_exception(owner)
	weapons = {"Empty": $Unarmed, "Primary": null, "Secondary": null, "Melee": null}
	weapon_setup(weapons["Empty"])
	current_weapon = weapons["Empty"]
	set_process(false)
	equip_weapon("Knife", false)
	equip_weapon("Pistol_A", false)
	call_deferred("change_weapon", "Secondary")


func weapon_setup(w):
	w.weapon_manager = self
	w.player = owner
	w.ray = get_node(ray_path)
	w.visible = false


func make_weapon(id):
	var w
	if GUNS.has(id):
		w = load(GUNS[id]).instance()
	else:
		w = Spatial.new()
		w.set_script(load("res://scene/weapons/unarmed/melee.gd"))
		w.name = id
		w.weapon_name = id
		w.weapon_image = Inv.icon(id)
		w.model_path = "res://assets/weapons/%s.gltf" % id
		w.damage = MELEE[id][0]
		w.reach = MELEE[id][1]
		w.cooldown = MELEE[id][2]
	weapon_setup(w)
	add_child(w)
	if GUNS.has(id):
		w.transform.origin = w.equip_pos
	return w


# Put an owned weapon into its slot (used by the inventory screen).
func equip_weapon(id, switch_to = true):
	var slot = Inv.WEAPON_SLOTS[id]
	var old = weapons[slot]
	if is_instance_valid(old) and old.weapon_name == id:
		if switch_to:
			change_weapon(slot)
		return
	if current_weapon_slot == slot:
		current_weapon_slot = "Empty"
		current_weapon = weapons["Empty"]
		changing_weapon = false
		set_process(false)
	if is_instance_valid(old):
		old.queue_free()
	weapons[slot] = make_weapon(id)
	if switch_to:
		change_weapon(slot)


func _process(_delta):
	if not unequipped_weapon:
		if not current_weapon.is_unequip_finished():
			return
		unequipped_weapon = true
		current_weapon = weapons[current_weapon_slot]
		current_weapon.equip()
	if not current_weapon.is_equip_finished():
		return
	changing_weapon = false
	set_process(false)


func change_weapon(new_weapon_slot):
	if new_weapon_slot == current_weapon_slot:
		current_weapon.update_ammo()
		return
	if not is_instance_valid(weapons[new_weapon_slot]):
		return
	current_weapon_slot = new_weapon_slot
	changing_weapon = true
	weapons[current_weapon_slot].update_ammo()
	weapon_index = SLOT_ORDER.find(current_weapon_slot)
	if is_instance_valid(current_weapon):
		unequipped_weapon = false
		current_weapon.unequip()
	set_process(true)


func next_weapon(step = 1):
	for i in range(1, SLOT_ORDER.size()):
		var slot = SLOT_ORDER[posmod(weapon_index + step * i, SLOT_ORDER.size())]
		if is_instance_valid(weapons[slot]):
			change_weapon(slot)
			return

func previous_weapon():
	next_weapon(-1)

func fire():
	if not changing_weapon:
		current_weapon.fire()

func fire_stop():
	current_weapon.fire_stop()

func reload():
	if not changing_weapon:
		current_weapon.reload()


# Used by the original ammo_pickup scene.
func add_ammo(amount):
	if not current_weapon is Armed:
		return false
	current_weapon.update_ammo("add", amount)
	return true


func drop_weapon():
	if current_weapon_slot == "Empty" or changing_weapon:
		return
	var id = current_weapon.weapon_name
	var body = RigidBody.new()
	body.set_script(load("res://scene/weapons/weapon_pickup.gd"))
	body.weapon_name = id
	body.ammo_in_mag = current_weapon.ammo_in_mag if current_weapon is Armed else 0
	body.extra_ammo = 0
	body.collision_layer = 524288
	var path = "res://assets/weapons/%s.gltf" % id
	if id == "SMG":
		path = "res://assets/models/weapons/smg/SMG.gltf"
	elif id.begins_with("Rifle"):
		path = "res://assets/models/weapons/rifle/Rifle.gltf"
	elif id.begins_with("Pistol"):
		path = "res://assets/models/weapons/pistol/Pistol.gltf"
	var m = load(path).instance()
	m.scale = Vector3.ONE * 0.7
	body.add_child(m)
	var cs = CollisionShape.new()
	var box = BoxShape.new()
	box.extents = Vector3(0.12, 0.12, 0.45)
	cs.shape = box
	body.add_child(cs)
	get_tree().current_scene.add_child(body)
	body.global_transform.origin = global_transform.origin - owner.global_transform.basis.z

	Inv.owned.erase(id)
	var slot = current_weapon_slot
	var old = current_weapon
	current_weapon_slot = "Empty"
	current_weapon = weapons["Empty"]
	weapons[slot] = null
	old.queue_free()
	current_weapon.update_ammo()


# Looks for a weapon or ammo lying near the player. Returns true if one is there.
func process_weapon_pickup():
	var item = nearest_pickup()
	if item == null:
		return false
	var data = item.get_weapon_pickup_data()
	var id = data["Name"]
	var gun = Inv.WEAPON_SLOTS.has(id)
	var caption = "Take " + Inv.pretty(id)
	if gun:
		caption = ("Take ammo from " if Inv.owned.has(id) and Inv.WEAPON_SLOTS[id] != "Melee" else "Equip ") + Inv.pretty(id)
	else:
		caption += " x%d" % data["Ammo"]
	hud.show_interaction_prompt(caption)
	if Input.is_action_just_pressed("interact"):
		take_pickup(item, id, data["Ammo"])
	return true


func nearest_pickup():
	var feet = owner.global_transform.origin
	var eyes = feet + Vector3(0, 1.3, 0)
	var best = null
	var reach = 0.5    # metres, measured along the ground
	for item in get_tree().get_nodes_in_group("pickup"):
		var at = item.global_transform.origin
		var d = Vector2(at.x - feet.x, at.z - feet.z).length()
		if d > reach or abs(at.y - feet.y) > 1.0:
			continue
		# Not through walls
		var hit = get_world().direct_space_state.intersect_ray(eyes, at + Vector3(0, 0.4, 0), [owner], 1)
		if hit and hit.position.distance_to(at) > 1.0:
			continue
		reach = d
		best = item
	return best


func take_pickup(item, id, rounds):
	if not Inv.WEAPON_SLOTS.has(id):
		Inv.add(id, rounds)
		refresh_ammo()
		get_tree().call_group("game", "message", "Picked up %s x%d." % [Inv.pretty(id), rounds])
	elif Inv.owned.has(id) and Inv.WEAPON_SLOTS[id] != "Melee":
		Inv.add(ammo_of(id), int(max(rounds, 5)))
		refresh_ammo()
		get_tree().call_group("game", "message", "Took the ammo from another %s." % Inv.pretty(id))
	else:
		if Inv.WEAPON_SLOTS[id] != "Melee":
			Inv.mags[id] = rounds
		Inv.owned[id] = true
		equip_weapon(id)
		get_tree().call_group("game", "message", Inv.pretty(id) + " equipped.")
	Sfx.play("pickup")
	item.remove_from_group("pickup")
	item.queue_free()


func refresh_ammo():
	if not changing_weapon:
		current_weapon.update_ammo()


func ammo_of(id):
	if id.begins_with("Pistol"):
		return "ammo_pistol"
	return {"SMG": "ammo_smg", "Shotgun": "ammo_shells"}.get(id, "ammo_rifle")


func update_hud(weapon_data):
	hud.update_weapon_ui(weapon_data, str(SLOT_ORDER.find(current_weapon_slot) + 1))
