extends Weapon
class_name Armed

export(PackedScene) var weapon_pickup

var animation_player
var is_firing = false
var is_reloading = false

export var ammo_in_mag = 15
export var extra_ammo = 30   # unused: reserve ammo now lives in the backpack (Inv)
onready var mag_size = ammo_in_mag

export var damage = 10
export var fire_rate = 1.0
export var ammo_type = "ammo_pistol"
export var sound = "pistol_a"
export var pellets = 1
export var spread = 0.0

export var equip_pos = Vector3.ZERO
export(PackedScene) var impact_effect
export(NodePath) var muzzle_flash_path
onready var muzzle_flash = get_node(muzzle_flash_path)

export var equip_speed = 1.0
export var unequip_speed = 1.0
export var reload_speed = 1.0

var sway_pivot = null
export var ads_pos = Vector3.ZERO
var ads_speed = 10
var is_ads = false


func _ready():
	set_as_toplevel(true)
	_set_weapon_layers(self, 2)
	if Inv.mags.has(weapon_name):
		ammo_in_mag = Inv.mags[weapon_name]
	call_deferred("create_sway_pivot")


func _set_weapon_layers(node, layer_mask):
	if node is VisualInstance:
		node.layers = layer_mask
	for child in node.get_children():
		_set_weapon_layers(child, layer_mask)


func fire():
	if not is_reloading:
		if ammo_in_mag > 0:
			if not is_firing:
				is_firing = true
				animation_player.get_animation("Fire").loop = true
				animation_player.play("Fire", -1.0, fire_rate)
			return
		elif is_firing:
			fire_stop()
		elif Input.is_action_just_pressed("fire"):
			Sfx.play("empty")

func fire_stop():
	is_firing = false
	animation_player.get_animation("Fire").loop = false


func fire_bullet():    # called from the animation track
	if ammo_in_mag <= 0:
		fire_stop()
		return
	muzzle_flash.emitting = true
	Sfx.play(sound, -3.0)
	update_ammo("consume")
	get_tree().call_group("zombie", "hear", player.global_transform.origin)

	var cam = player.camera
	var from = cam.global_transform.origin
	var space = cam.get_world().direct_space_state
	var moving_spread = spread * (0.5 if is_ads else 1.0)
	for i in range(pellets):
		var aim = -cam.global_transform.basis.z
		aim += cam.global_transform.basis.x * rand_range(-moving_spread, moving_spread)
		aim += cam.global_transform.basis.y * rand_range(-moving_spread, moving_spread)
		var hit = space.intersect_ray(from, from + aim.normalized() * 150.0, [player])
		if hit:
			if hit.collider.has_method("take_damage"):
				hit.collider.take_damage(damage, hit.position)
			var impact = Global.instantiate_node(impact_effect, hit.position)
			impact.emitting = true
			get_tree().create_timer(1.0).connect("timeout", impact, "queue_free")


func reload():
	if not is_reloading and ammo_in_mag < mag_size and Inv.count(ammo_type) > 0:
		fire_stop()
		animation_player.play("Reload", -1.0, reload_speed)
		is_reloading = true
		Sfx.play("reload")


func equip():
	animation_player.play("Equip", -1.0, equip_speed)
	is_reloading = false

func unequip():
	fire_stop()
	animation_player.play("Unequip", -1.0, unequip_speed)

func is_equip_finished():
	return is_equipped

func is_unequip_finished():
	return not is_equipped

func show_weapon():
	visible = true

func hide_weapon():
	visible = false


func on_animation_finish(anim_name):
	match anim_name:
		"Unequip":
			is_equipped = false
		"Equip":
			is_equipped = true
		"Reload":
			is_reloading = false
			update_ammo("reload")


func update_ammo(action = "Refresh", additional_ammo = 0):
	match action:
		"consume":
			ammo_in_mag -= 1
		"reload":
			ammo_in_mag += Inv.take(ammo_type, mag_size - ammo_in_mag)
		"add":
			Inv.add(ammo_type, additional_ammo)
	Inv.mags[weapon_name] = ammo_in_mag
	weapon_manager.update_hud({
		"Name": weapon_name,
		"Image": weapon_image,
		"Ammo": str(ammo_in_mag),
		"ExtraAmmo": str(Inv.count(ammo_type))
	})


func drop_weapon():
	pass   # dropping is handled by the weapon manager


func create_sway_pivot():
	sway_pivot = Spatial.new()
	get_parent().add_child(sway_pivot)
	sway_pivot.transform.origin = equip_pos
	sway_pivot.name = weapon_name + "_Sway"


func sway(delta):
	if sway_pivot == null:
		return
	global_transform.origin = sway_pivot.global_transform.origin
	var self_quat = global_transform.basis.get_rotation_quat()
	var pivot_quat = sway_pivot.global_transform.basis.get_rotation_quat()
	var new_quat = pivot_quat
	if not is_ads:
		new_quat = self_quat.slerp(pivot_quat, min(1.0, 25 * delta))
	global_transform.basis = Basis(new_quat)


func aim_down_sights(value, delta):
	is_ads = value
	if sway_pivot == null or (not is_ads and player.camera.fov == 70):
		return
	var target = ads_pos if is_ads else equip_pos
	sway_pivot.transform.origin = sway_pivot.transform.origin.linear_interpolate(target, ads_speed * delta)
	player.camera.fov = lerp(player.camera.fov, 50 if is_ads else 70, ads_speed * delta)


func _exit_tree():
	if is_instance_valid(sway_pivot):
		sway_pivot.queue_free()
