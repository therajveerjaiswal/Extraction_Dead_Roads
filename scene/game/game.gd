extends Spatial

const WorldMap = preload("res://scene/game/world.gd")
const Zombie = preload("res://scene/game/zombie.gd")
const Vehicle = preload("res://scene/game/vehicle.gd")
const Crate = preload("res://scene/game/crate.gd")
const UI = preload("res://scene/game/ui.gd")
const Loot = preload("res://scene/weapons/loot.gd")

const DAY_LENGTH = 600.0                     # one full day and night: 10 minutes
const SECONDS_PER_HOUR = DAY_LENGTH / 24.0
const DAWN = 5.5
const NIGHT = 18.5
const EXTRACT_DAY = 3
const EXTRACT_OPEN = 9.0
const HOLD_SECONDS = 30.0

var world
var player
var ui
var sun
var env
var weapon_env
var flare
var hour = 8.0
var day = 1
var extract_open = false
var extract_pos = Vector3.ZERO
var night = false
var nvg_on = false
var spawn_timer = 0.0
var cull_timer = 0.0
var sky_timer = 0.0
var hold = 0.0
var holding = false
var guards_out = false
var barricade
var over = false


func _ready():
	randomize()
	add_to_group("game")
	setup_sky()
	world = WorldMap.new()
	add_child(world)
	world.build()
	player = load("res://scene/player/player.tscn").instance()
	player.name = "Player"
	player.translation = Vector3(4, 0.2, 52)
	add_child(player)
	weapon_env = Environment.new()
	weapon_env.background_mode = Environment.BG_CLEAR_COLOR
	weapon_env.ambient_light_color = Color(0.8, 0.82, 0.9)
	player.get_node("ViewportContainer/Viewport/WeaponCamera").environment = weapon_env
	spawn_vehicles()
	spawn_crates()
	spawn_house_loot()
	ui = UI.new()
	ui.game = self
	add_child(ui)
	Settings.connect("changed", self, "apply_graphics")
	apply_graphics()
	update_sky()
	message("Day 1. Search the houses for weapons. Extraction comes on Day %d. Press %s for controls." % [EXTRACT_DAY, Settings.key_name("help")])


func apply_graphics():
	var q = Settings.quality
	var far = Settings.DRAW_DISTANCE[q]
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight.SHADOW_PARALLEL_4_SPLITS if q == 2 else DirectionalLight.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 90 if q == 2 else 40
	player.camera.far = far
	for v in get_tree().get_nodes_in_group("vehicle"):
		v.cam.far = far
	env.fog_depth_begin = far * 0.35
	env.fog_depth_end = far
	var msaa = Viewport.MSAA_2X if q == 2 else Viewport.MSAA_DISABLED
	get_viewport().msaa = msaa
	player.get_node("ViewportContainer/Viewport").msaa = msaa
	cull()


# Hide houses, props and trees that are further away than the fog.
func cull():
	var c = focus().global_transform.origin
	var far = Settings.DRAW_DISTANCE[Settings.quality]
	for n in get_tree().get_nodes_in_group("cullable"):
		var o = n.global_transform.origin
		n.visible = Vector2(o.x - c.x, o.z - c.z).length() < far + 10
	for n in get_tree().get_nodes_in_group("tree_chunk"):
		var o = n.global_transform.origin
		n.visible = Vector2(o.x - c.x, o.z - c.z).length() < far + 90


func setup_sky():
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.fog_enabled = true
	env.fog_depth_enabled = true
	env.fog_depth_begin = 120
	env.fog_depth_end = 600
	env.ambient_light_sky_contribution = 0.0
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90
	add_child(sun)


func update_sky():
	var light = clamp(sin((hour - DAWN) / (NIGHT - DAWN) * PI) * 2.0, 0.0, 1.0)
	var dusk = clamp(1.0 - abs(light - 0.45) * 2.2, 0.0, 1.0)
	var sky = Color(0.012, 0.016, 0.04).linear_interpolate(Color(0.55, 0.72, 0.9), light).linear_interpolate(Color(0.9, 0.5, 0.3), dusk * 0.6)
	env.background_color = sky
	env.fog_color = sky
	var boost = 0.9 if nvg_on else 0.0
	env.ambient_light_energy = lerp(0.09, 0.55, light) + boost * (1.0 - light)
	weapon_env.ambient_light_energy = lerp(0.15, 0.7, light) + boost * (1.0 - light)
	sun.light_energy = lerp(0.08, 1.0, light)
	sun.light_color = Color(0.45, 0.55, 0.9).linear_interpolate(Color(1.0, 0.95, 0.85), light)
	sun.rotation_degrees = Vector3(-clamp(sin((hour - DAWN) / (NIGHT - DAWN) * PI) * 70.0, 25.0, 70.0), hour * 15.0, 0)
	var now_night = hour >= NIGHT or hour < DAWN
	if now_night != night:
		night = now_night
		for z in get_tree().get_nodes_in_group("zombie"):
			z.night = night
		message("Night has fallen. Zombies are faster in the dark." if night else "The sun is rising.")
	for v in get_tree().get_nodes_in_group("vehicle"):
		for l in v.lights:
			l.visible = v.occupant != null and light < 0.6


func spawn_vehicles():
	# [road index, fraction along it, type, armoured]
	var list = [
		[0, 0.55, "Pickup", false], [0, 0.2, "Truck", false], [0, 0.85, "Sports", false],
		[1, 0.2, "Sports", false], [1, 0.62, "Pickup", true], [1, 0.9, "Truck", true],
		[2, 0.3, "Sports", true], [6, 0.4, "Pickup", false], [7, 0.5, "Truck", false],
		[8, 0.35, "Sports", false], [9, 0.6, "Pickup", false], [3, 0.8, "Truck", false]
	]
	for i in range(list.size()):
		var e = list[i]
		var pts = world.road_points[e[0]]
		var j = int((pts.size() - 2) * e[1])
		var dir = (pts[j + 1] - pts[j]).normalized()
		var p = pts[j] + Vector2(-dir.y, dir.x) * (world.roads[e[0]][0] / 2.0 - 1.6)
		var v = Vehicle.new()
		v.kind = e[2]
		v.armored = e[3]
		v.translation = Vector3(p.x, 0.2, p.y)
		v.rotation.y = atan2(-dir.x, -dir.y)
		v.fuel = Vehicle.TYPES[e[2]][2] * 0.5
		add_child(v)


func spawn_crates():
	for spot in world.crate_spots:
		var c = Crate.new()
		c.translation = spot
		add_child(c)


func spawn_house_loot():
	var spots = world.house_spots.duplicate()
	spots.sort_custom(self, "nearer_start")
	# Every weapon can be found; the earlier entries are nearer the start.
	var guns = ["Axe", "Pistol_B", "SMG", "WoodenBat_Barbed", "Rifle_A", "Shotgun", "Spear", "Rifle_B", "Guitar", "WoodenBat_Saw",
		"Pistol_A", "Shotgun", "Knife", "SMG", "Axe", "Rifle_A", "Pistol_B", "Shotgun", "Rifle_B", "SMG"]
	# rounds in an ammo box, rounds in a found gun
	var boxes = {"ammo_pistol": [24, 12], "ammo_smg": [40, 25], "ammo_rifle": [30, 20], "ammo_shells": [10, 5]}
	var types = ["ammo_pistol", "ammo_smg", "ammo_rifle", "ammo_shells"]
	for i in range(spots.size()):
		var id = guns[i % guns.size()]
		var gun = Loot.new()
		gun.weapon_name = id
		var type = types[i % types.size()]
		if Inv.WEAPON_SLOTS[id] != "Melee":
			type = player.weapon_manager.ammo_of(id)
			gun.amount = boxes[type][1]
		gun.translation = spots[i][0]
		add_child(gun)
		var box = Loot.new()
		box.ammo_type = type
		box.amount = boxes[type][0]
		box.translation = spots[i][1]
		add_child(box)


func nearer_start(a, b):
	var start = Vector3(4, 0, 52)
	var pa = a[0] if a is Array else a
	var pb = b[0] if b is Array else b
	return pa.distance_squared_to(start) < pb.distance_squared_to(start)


func focus():
	return player.driving if player.driving else player


func nearest(group, from, reach):
	var best = null
	for n in get_tree().get_nodes_in_group(group):
		var d = n.global_transform.origin.distance_to(from)
		if d < reach:
			reach = d
			best = n
	return best


# Called every frame by the player while on foot and not looking at a dropped weapon.
func interaction(p):
	var crate = nearest("crate", p.global_transform.origin, 2.6)
	if crate:
		p.get_node("HUD").show_interaction_prompt("Open crate")
		if Input.is_action_just_pressed("interact"):
			crate.open()
	else:
		p.get_node("HUD").hide_interaction_prompt()


func message(text):
	if ui:
		ui.show_message(text)
	else:
		call_deferred("message", text)


func use_fuel():
	if Inv.count("fuel_can") <= 0:
		message("No fuel can. Craft one: 2 crude oil + 1 chemicals + 1 empty can.")
		return
	var v = player.driving if player.driving else nearest("vehicle", player.global_transform.origin, 6.0)
	if v == null:
		message("Stand next to a vehicle to refuel it.")
	elif v.fuel >= v.tank - 1:
		message("The tank is already full.")
	else:
		Inv.add("fuel_can", -1)
		Inv.add("empty_can", 1)
		v.add_fuel(25)
		Sfx.play("craft")
		message("Refuelled: %d / %d L" % [v.fuel, v.tank])


# Clicking something in the backpack.
func use_item(id):
	if Inv.WEAPON_SLOTS.has(id):
		if player.driving:
			message("Get out of the vehicle first.")
		else:
			player.weapon_manager.equip_weapon(id)
			message(Inv.pretty(id) + " equipped.")
	elif id == "medkit":
		if player.health < 100:
			Inv.add(id, -1)
			player.health = min(100.0, player.health + 50)
			message("Health restored.")
		else:
			message("Health is already full.")
	elif id == "fuel_can":
		use_fuel()
	elif id == "nvg":
		toggle_nvg()
	elif id.begins_with("ammo"):
		message("Ammo is loaded automatically when you press %s." % Settings.key_name("reload"))
	else:
		message(Inv.pretty(id) + " is a crafting material.")


func toggle_nvg():
	if Inv.count("nvg") <= 0:
		message("You have no night goggles. Craft them: 2 electronics + 2 scrap + 1 chemicals.")
		return
	nvg_on = not nvg_on
	ui.night_vision.visible = nvg_on


func spawn_zombie():
	var centre = focus().global_transform.origin
	var a = rand_range(0, TAU)
	var r = rand_range(38, 75)
	var p = Vector2(centre.x + cos(a) * r, centre.z + sin(a) * r)
	if abs(p.x) > 480 or abs(p.y) > 480:
		return
	for b in world.buildings:
		if p.distance_to(Vector2(b[0], b[1])) < 11:
			return
	var z = Zombie.new()
	var roll = randf()
	z.kind = "Basic" if roll < 0.55 else ("Arm" if roll < 0.7 else ("Chubby" if roll < 0.85 else "Ribcage"))
	z.night = night
	z.day = day
	z.target = focus()
	z.translation = Vector3(p.x, world.height_at(p.x, p.y) + 0.5, p.y)
	add_child(z)


func manage_zombies():
	var t = focus()
	var alive = get_tree().get_nodes_in_group("zombie")
	var count = alive.size()
	for z in alive:
		z.target = t
		if z.global_transform.origin.distance_to(t.global_transform.origin) > 120:
			z.queue_free()
			count -= 1
	var wanted = [10, 16, 24][int(min(day, 3)) - 1] + (6 if night else 0)
	for _i in range(int(min(3, wanted - count))):
		spawn_zombie()


func open_extraction():
	extract_open = true
	hold = 0.0
	guards_out = false
	# Always the site furthest from the player
	var here = Vector2(player.global_transform.origin.x, player.global_transform.origin.z)
	var site = world.extraction_sites[0]
	for s in world.extraction_sites:
		if s.distance_to(here) > site.distance_to(here):
			site = s
	extract_pos = Vector3(site.x, 0, site.y)
	flare = Spatial.new()
	add_child(flare)
	flare.translation = extract_pos
	var beam = CylinderMesh.new()
	beam.top_radius = 1.2
	beam.bottom_radius = 1.2
	beam.height = 120
	var mi = MeshInstance.new()
	mi.mesh = beam
	mi.material_override = world.material(Color(1.0, 0.15, 0.1, 0.35), true)
	mi.translation.y = 60
	flare.add_child(mi)
	var lamp = OmniLight.new()
	lamp.light_color = Color(1, 0.2, 0.1)
	lamp.omni_range = 30
	lamp.light_energy = 4
	lamp.translation.y = 3
	flare.add_child(lamp)
	build_barricade()
	message("EXTRACTION IS OPEN. It is barricaded: leave your car, go in on foot and hold the red zone for %d seconds. Press %s for the map." % [HOLD_SECONDS, Settings.key_name("map")])
	Sfx.play("craft", 4.0)


# A ring of concrete blocks with gaps wide enough for a person but not a car.
func build_barricade():
	barricade = Spatial.new()
	add_child(barricade)
	barricade.translation = extract_pos
	var radius = 16.0
	var count = 20
	var length = TAU * radius / count - 1.5
	var mat = world.material(Color(0.45, 0.43, 0.4))
	for i in range(count):
		var a = TAU * i / count
		var body = StaticBody.new()
		var shape = CollisionShape.new()
		var box = BoxShape.new()
		box.extents = Vector3(length / 2.0, 0.8, 0.35)
		shape.shape = box
		body.add_child(shape)
		var cube = CubeMesh.new()
		cube.size = box.extents * 2.0
		var mi = MeshInstance.new()
		mi.mesh = cube
		mi.material_override = mat
		body.add_child(mi)
		barricade.add_child(body)
		body.translation = Vector3(cos(a) * radius, 0.8, sin(a) * radius)
		body.rotation.y = -a - PI / 2.0


func spawn_guards():
	guards_out = true
	for i in range(14):
		var a = TAU * i / 14.0
		var r = rand_range(10, 26)
		var z = Zombie.new()
		z.kind = ["Basic", "Chubby", "Arm", "Ribcage"][i % 4]
		z.day = day
		z.night = night
		z.target = focus()
		var p = extract_pos + Vector3(cos(a) * r, 0, sin(a) * r)
		z.translation = Vector3(p.x, world.height_at(p.x, p.z) + 0.5, p.z)
		add_child(z)


func close_extraction():
	extract_open = false
	holding = false
	hold = 0.0
	flare.queue_free()
	barricade.queue_free()
	message("Night has fallen and the helicopter turned back. Survive until tomorrow morning.")


func process_extraction(delta):
	var p = focus().global_transform.origin
	var d = Vector2(p.x - extract_pos.x, p.z - extract_pos.z).length()
	if d > 150:
		guards_out = false
	if not guards_out and d < 90:
		spawn_guards()
		message("Zombies are guarding the extraction point.")
	var inside = d < 8 and player.driving == null
	if inside:
		if not holding:
			message("Signal lit! The noise draws the horde. Hold the zone.")
		hold += delta
		# The rescue signal is loud: everything nearby comes running
		for z in get_tree().get_nodes_in_group("zombie"):
			if z.global_transform.origin.distance_to(extract_pos) < 60:
				z.alerted = max(z.alerted, 3.0)
		if hold >= HOLD_SECONDS:
			finish(true, "Extracted on day %d at %02d:%02d." % [day, int(hour), int(fmod(hour, 1.0) * 60)])
	else:
		hold = max(0.0, hold - delta)
	holding = inside


func new_day():
	day += 1
	for z in get_tree().get_nodes_in_group("zombie"):
		z.set_day(day)
	if day == 2:
		message("Day 2. The zombies are stronger.")
	elif day == EXTRACT_DAY:
		message("Day 3. The zombies are far more dangerous. Extraction arrives at %02d:00." % EXTRACT_OPEN)
	else:
		message("Day %d. The zombies keep getting stronger." % day)


func finish(win, text):
	if over:
		return
	over = true
	ui.show_end(win, text)


func _process(delta):
	if over:
		return
	var before = hour
	hour += delta / SECONDS_PER_HOUR
	if Input.is_action_just_pressed("skip_time"):
		hour += 1.0
	if before < 6.0 and hour >= 6.0:
		new_day()
	if hour >= 24.0:
		hour -= 24.0

	sky_timer -= delta
	if sky_timer <= 0:
		sky_timer = 0.2
		update_sky()
	cull_timer -= delta
	if cull_timer <= 0:
		cull_timer = 0.5
		cull()

	if not extract_open and day >= EXTRACT_DAY and hour >= EXTRACT_OPEN and hour < NIGHT - 1.5:
		open_extraction()
	elif extract_open and (hour >= NIGHT or hour < EXTRACT_OPEN):
		close_extraction()

	if extract_open:
		process_extraction(delta)

	if Input.is_action_just_pressed("vehicle"):
		if player.driving:
			if abs(player.driving.speed) < 4:
				player.driving.leave()
			else:
				message("Slow down before getting out.")
		else:
			var v = nearest("vehicle", player.global_transform.origin, 4.5)
			if v:
				v.enter(player)
	if Input.is_action_just_pressed("refuel"):
		use_fuel()
	if Input.is_action_just_pressed("night_vision"):
		toggle_nvg()

	spawn_timer -= delta
	if spawn_timer <= 0:
		spawn_timer = 0.8
		manage_zombies()
