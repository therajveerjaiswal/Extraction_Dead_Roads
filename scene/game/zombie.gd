extends KinematicBody

const MODELS = {"Basic": [60, 6.5], "Chubby": [120, 4.5], "Arm": [70, 6.0], "Ribcage": [40, 8.0]}

# Hearing range in metres
const HEAR_STEPS = 4.0
const HEAR_CAR = 10.0
const HEAR_SHOT = 30.0
# Day 1, day 2, day 3+ : health, speed and damage
const DAY_HP = [0.7, 1.0, 1.5]
const DAY_SPEED = [0.6, 0.8, 1.0]
const DAY_DAMAGE = [6.0, 10.0, 15.0]

var kind = "Basic"
var day = 1
var max_hp = 60.0
var base_speed = 6.0
var damage = 6.0
var target = null
var hp = 60
var speed = 6.0
var anim
var velocity = Vector3.ZERO
var alerted = 0.0
var avoid_time = 0.0
var avoid_angle = 0.0
var attack_time = 0.0
var groan_time = 3.0
var wander = Vector3.FORWARD
var dead = false
var night = false
var current = ""


func _ready():
	add_to_group("zombie")
	base_speed = MODELS[kind][1] * rand_range(0.85, 1.1)
	max_hp = 0.0
	set_day(day)
	var cs = CollisionShape.new()
	var cap = CapsuleShape.new()
	cap.radius = 0.4
	cap.height = 0.9
	cs.shape = cap
	cs.rotation_degrees.x = 90
	cs.translation.y = 0.85
	add_child(cs)
	var m = Sfx.model("res://assets/zombies/Zombie_%s.gltf" % kind).instance()
	m.rotation_degrees.y = 180
	m.scale = Vector3.ONE * 1.2
	add_child(m)
	anim = m.find_node("AnimationPlayer", true, false)
	groan_time = rand_range(1, 9)
	wander = Vector3.FORWARD.rotated(Vector3.UP, rand_range(0, TAU))


func set_day(d):
	var health = hp / max_hp if max_hp > 0 else 1.0
	day = d
	var i = int(clamp(d, 1, 3)) - 1
	# A little tougher for every day after the third
	var extra = 1.0 + max(0, d - 3) * 0.15
	max_hp = MODELS[kind][0] * DAY_HP[i] * extra
	hp = max_hp * health
	speed = base_speed * DAY_SPEED[i]
	damage = DAY_DAMAGE[i] * extra


func play(id):
	if anim == null or current == id:
		return
	for a in anim.get_animation_list():
		if a == id or a.ends_with("|" + id):
			current = id
			anim.get_animation(a).loop = id != "Death"
			anim.play(a, 0.2)
			return


func hear(pos):
	if global_transform.origin.distance_to(pos) < HEAR_SHOT:
		alerted = 12.0


func take_damage(amount, pos = null):
	if dead:
		return
	if pos != null and pos.y - global_transform.origin.y > 1.35:
		amount *= 2.5   # head shot
	hp -= amount
	alerted = 15.0
	if hp <= 0:
		dead = true
		remove_from_group("zombie")
		collision_layer = 0
		collision_mask = 0
		play("Death")
		get_tree().create_timer(5.0, false).connect("timeout", self, "queue_free")


func _physics_process(delta):
	if dead or target == null:
		return
	var here = global_transform.origin
	var to = target.global_transform.origin - here
	to.y = 0
	var dist = to.length()
	# Far away zombies are frozen, which saves a lot of frame time
	var asleep = dist > 60 and alerted <= 0
	if anim:
		anim.playback_active = not asleep
	if asleep:
		return
	alerted -= delta
	attack_time -= delta
	groan_time -= delta
	if groan_time <= 0:
		groan_time = rand_range(5, 12)
		if dist < 45:
			Sfx.play_at("groan%d" % (1 + randi() % 2), here + Vector3(0, 1.5, 0))

	var in_car = not target.has_method("is_making_footsteps")   # also true for a wreck
	var noise = 0.0
	if in_car:
		if target.engine.playing:
			noise = HEAR_CAR
	elif target.is_making_footsteps():
		noise = HEAR_STEPS
	var reach = 3.3 if in_car else 1.5
	# Touching a zombie always gets its attention
	if dist <= noise or dist < reach:
		alerted = max(alerted, 8.0)

	var move = Vector3.ZERO
	if dist < reach and abs(target.global_transform.origin.y - here.y) < 2.5:
		play("Punch")
		if attack_time <= 0:
			attack_time = 1.2
			if in_car:
				target.take_damage(damage * 0.4)
			else:
				target.take_damage(damage)
	elif alerted > 0:
		move = to.normalized() * speed * (1.15 if night else 1.0)
		play("Run")
	else:
		move = wander * 1.2
		play("Walk")

	if move != Vector3.ZERO:
		avoid_time -= delta
		if avoid_time > 0:
			move = move.rotated(Vector3.UP, avoid_angle)
		rotation.y = lerp_angle(rotation.y, atan2(-move.x, -move.z), min(1.0, 8 * delta))
	velocity.x = move.x
	velocity.z = move.z
	velocity.y = -0.1 if is_on_floor() else velocity.y - 30 * delta
	velocity = move_and_slide(velocity, Vector3.UP)
	if is_on_wall() and avoid_time <= 0:
		avoid_time = 0.9
		avoid_angle = 1.4 if randf() < 0.5 else -1.4
		wander = wander.rotated(Vector3.UP, 2.0)
