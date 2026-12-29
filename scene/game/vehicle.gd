extends KinematicBody

# top speed (m/s), acceleration, tank (litres), litres per second at full throttle
const TYPES = {
	"Sports": [36.0, 14.0, 40.0, 0.13, "engine_sports"],
	"Pickup": [28.0, 10.0, 60.0, 0.12, "engine_pickup"],
	"Truck": [22.0, 7.0, 90.0, 0.17, "engine_truck"]
}

var kind = "Pickup"
var armored = false
var fuel = 10.0
var tank = 60.0
var speed = 0.0
var vy = 0.0
var steer = 0.0
var occupant = null
# Damage zombies can do before the vehicle explodes
const DURABILITY = {"Sports": 700.0, "Pickup": 1000.0, "Truck": 1500.0}
var max_hp = 1000.0
var hp = 1000.0
var burning = 0.0
var wrecked = false
var engine
var cam_pivot
var cam
var look = 0.0
var look_timer = 0.0
var wheels = []
var front = []
var lights = []


func _ready():
	add_to_group("vehicle")
	add_to_group("cullable")
	tank = TYPES[kind][2]
	max_hp = DURABILITY[kind] * (2.0 if armored else 1.0)
	hp = max_hp
	for z in [-1.4, 1.4]:
		var cs = CollisionShape.new()
		var s = SphereShape.new()
		s.radius = 1.05
		cs.shape = s
		cs.translation = Vector3(0, 1.05, z)
		add_child(cs)
	var m = load("res://assets/vehicles/Vehicle_%s%s.gltf" % [kind, "_Armored" if armored else ""]).instance()
	m.rotation_degrees.y = 180
	add_child(m)
	setup_wheels(m)
	for x in [-0.7, 0.7]:
		var l = SpotLight.new()
		l.translation = Vector3(x, 1.0, -2.8)
		l.spot_range = 45
		l.spot_angle = 28
		l.light_energy = 2.5
		l.visible = false
		add_child(l)
		lights.append(l)
	engine = AudioStreamPlayer.new()
	engine.stream = Sfx.looped(TYPES[kind][4])
	engine.volume_db = -8
	add_child(engine)
	cam_pivot = Spatial.new()
	add_child(cam_pivot)
	cam_pivot.set_as_toplevel(true)
	cam = Camera.new()
	cam.far = 650
	cam.cull_mask = 1048573
	cam_pivot.add_child(cam)


func setup_wheels(node):
	var found = []
	collect(node, found)
	for mi in found:
		var centre = mi.transform.xform(mi.get_aabb().position + mi.get_aabb().size / 2.0)
		var outer = Spatial.new()
		var inner = Spatial.new()
		var parent = mi.get_parent()
		parent.add_child(outer)
		outer.translation = centre
		outer.add_child(inner)
		parent.remove_child(mi)
		inner.add_child(mi)
		mi.transform.origin -= centre
		wheels.append(inner)
		if "Front" in mi.name:
			front.append(outer)


func collect(n, out):
	if n is MeshInstance and "Wheel" in n.name:
		out.append(n)
	for c in n.get_children():
		collect(c, out)


func enter(player):
	occupant = player
	player.set_driving(self)
	cam.current = true
	cam_pivot.rotation.y = rotation.y
	Sfx.play("engine_start")
	if fuel > 0:
		engine.play()


func leave():
	var p = occupant
	occupant = null
	engine.stop()
	p.global_transform.origin = global_transform.origin - global_transform.basis.x * 2.8 + Vector3(0, 0.6, 0)
	p.rotation.y = rotation.y
	p.set_driving(null)


func take_damage(amount, _pos = null):
	# Gunshots and melee hits pass a position: only zombie attacks wear the car down
	if _pos != null or wrecked or burning > 0:
		return
	hp = max(0.0, hp - amount)
	if hp == 0:
		burning = 6.0
		speed = 0.0
		engine.stop()
		get_tree().call_group("game", "message", "Your %s is about to explode! Get out (%s)." % [kind, Settings.key_name("vehicle")])


func explode():
	wrecked = true
	burning = 0.0
	remove_from_group("vehicle")
	var player = get_tree().get_nodes_in_group("player")[0]
	var close = player.global_transform.origin.distance_to(global_transform.origin) < 7.0
	if occupant:
		leave()
		player.take_damage(45)
	elif close:
		player.take_damage(30)
	engine.stop()
	for l in lights:
		l.visible = false
	var black = SpatialMaterial.new()
	black.albedo_color = Color(0.06, 0.05, 0.04)
	blacken(self, black)
	Sfx.play_at("crash", global_transform.origin, 12.0)
	var fire = OmniLight.new()
	fire.light_color = Color(1.0, 0.45, 0.1)
	fire.light_energy = 5.0
	fire.omni_range = 14.0
	fire.translation.y = 2.0
	add_child(fire)
	get_tree().create_timer(8.0, false).connect("timeout", fire, "queue_free")
	get_tree().call_group("game", "message", "A %s exploded." % kind)


func blacken(n, mat):
	if n is MeshInstance:
		n.material_override = mat
	for c in n.get_children():
		blacken(c, mat)


func add_fuel(litres):
	fuel = min(tank, fuel + litres)
	if occupant and not engine.playing:
		engine.play()


func _input(event):
	if occupant and event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		look -= event.relative.x * 0.003 * Settings.sensitivity
		look_timer = 1.5


func _physics_process(delta):
	var t = TYPES[kind]
	var throttle = 0.0
	var turn = 0.0
	var brake = false
	if burning > 0:
		burning -= delta
		if burning <= 0:
			explode()
			return
	if occupant and burning <= 0:
		throttle = Input.get_action_strength("forward") - Input.get_action_strength("backward")
		turn = Input.get_action_strength("left") - Input.get_action_strength("right")
		brake = Input.is_action_pressed("jump")
	if fuel <= 0 or wrecked or burning > 0:
		throttle = 0.0
		engine.stop()
	elif occupant:
		fuel = max(0.0, fuel - (0.008 + abs(throttle) * t[3]) * delta)

	if brake:
		speed = move_toward(speed, 0, 30 * delta)
	elif throttle > 0:
		speed = move_toward(speed, t[0], (t[1] if speed >= 0 else 25.0) * delta)
	elif throttle < 0:
		speed = move_toward(speed, -8.0, (t[1] * 0.6 if speed <= 0 else 25.0) * delta)
	else:
		speed = move_toward(speed, 0, (4.0 if occupant else 12.0) * delta)

	steer = lerp(steer, turn, min(1.0, 7 * delta))
	if abs(speed) > 0.3:
		rotate_y(steer * clamp(speed / 9.0, -1.0, 1.0) * (1.7 - abs(speed) / t[0] * 0.8) * delta)

	# Parked cars that have settled need no physics
	if occupant == null and speed == 0 and is_on_floor():
		return
	vy = vy - 25 * delta
	var forward = -global_transform.basis.z
	var result = move_and_slide_with_snap(forward * speed + Vector3(0, vy, 0), Vector3(0, -0.6, 0) if vy <= 0 else Vector3.ZERO, Vector3.UP, true, 4, deg2rad(50))
	if is_on_floor():
		vy = -0.5
	var actual = result.dot(forward)
	if is_on_wall() and abs(actual) < abs(speed) * 0.5:
		if abs(speed) > 9:
			Sfx.play("crash")
		speed = actual

	if abs(speed) > 5:
		for z in get_tree().get_nodes_in_group("zombie"):
			var p = to_local(z.global_transform.origin)
			if abs(p.x) < 1.7 and abs(p.z) < 3.4 and abs(p.y) < 2.0:
				z.take_damage(abs(speed) * 9)
				Sfx.play("hit")
				speed *= 0.93

	for w in wheels:
		w.rotate_x(speed * delta / 0.44)
	for w in front:
		w.rotation.y = steer * 0.45

	var gear_size = t[0] / 4.0
	var gear = int(min(abs(speed) / gear_size, 3))
	var rpm = abs(speed) / gear_size - gear
	engine.pitch_scale = lerp(engine.pitch_scale, 0.75 + gear * 0.12 + rpm * 0.6 + abs(throttle) * 0.12, min(1.0, 10 * delta))


func _process(delta):
	if not occupant:
		return
	look_timer -= delta
	if look_timer <= 0:
		look = lerp(look, 0.0, min(1.0, 3 * delta))
	cam_pivot.global_transform.origin = global_transform.origin + Vector3(0, 2.4, 0)
	cam_pivot.rotation.y = lerp_angle(cam_pivot.rotation.y, rotation.y + look, min(1.0, 6 * delta))
	var from = cam_pivot.global_transform.origin
	var want = cam_pivot.to_global(Vector3(0, 1.6, 8.5))
	var hit = get_world().direct_space_state.intersect_ray(from, want, [self, occupant])
	cam.global_transform.origin = from.linear_interpolate(hit.position, 0.9) if hit else want
	cam.look_at(from, Vector3.UP)
