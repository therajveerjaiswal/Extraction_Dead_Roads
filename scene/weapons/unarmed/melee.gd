extends Weapon
# Knife, axe, bats, spear and guitar.

var model_path = ""
var damage = 35
var reach = 2.4
var cooldown = 0.5
var busy = false
var pivot
var tween
var ads_speed = 10

func _ready():
	pivot = Spatial.new()
	add_child(pivot)
	var m = load(model_path).instance()
	m.rotation_degrees = Vector3(0, 180, 0)
	m.scale = Vector3.ONE * 0.55
	pivot.add_child(m)
	_layers(m)
	pivot.translation = Vector3(0.35, -0.32, -0.55)
	pivot.rotation_degrees = Vector3(35, 10, 0)
	tween = Tween.new()
	add_child(tween)

func _layers(n):
	if n is VisualInstance:
		n.layers = 2
	for c in n.get_children():
		_layers(c)

func equip():
	visible = true

func unequip():
	visible = false

func update_ammo(_action = "Refresh", _amount = 0):
	weapon_manager.update_hud({"Name": weapon_name, "Image": weapon_image})

func fire():
	if busy:
		return
	busy = true
	Sfx.play("swing")
	tween.interpolate_property(pivot, "rotation_degrees", Vector3(35, 10, 0), Vector3(-60, 35, 20), 0.14)
	tween.start()
	yield(get_tree().create_timer(0.14, false), "timeout")
	var cam = player.camera
	var from = cam.global_transform.origin
	var hit = cam.get_world().direct_space_state.intersect_ray(from, from - cam.global_transform.basis.z * reach, [player])
	if hit and hit.collider.has_method("take_damage"):
		hit.collider.take_damage(damage, hit.position)
		Sfx.play("hit")
	tween.interpolate_property(pivot, "rotation_degrees", pivot.rotation_degrees, Vector3(35, 10, 0), cooldown)
	tween.start()
	yield(get_tree().create_timer(cooldown, false), "timeout")
	busy = false

func fire_stop():
	pass

func reload():
	pass

func sway(_delta):
	pass

func aim_down_sights(_value, delta):
	player.camera.fov = lerp(player.camera.fov, 70, ads_speed * delta)
