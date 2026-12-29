extends Node

var cache = {}
var models = {}

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	# Load every sound now, so the first use does not stutter
	for id in ["craft", "crash", "empty", "engine_pickup", "engine_sports", "engine_start", "engine_truck", "groan1", "groan2", "hit", "pickup", "pistol_a", "pistol_b", "reload", "rifle_a", "rifle_b", "shotgun", "smg", "step", "swing"]:
		stream(id)

# Keeps models in memory, so spawning a zombie never reloads from disk.
func model(path):
	if not models.has(path):
		models[path] = load(path)
	return models[path]

func stream(id):
	if not cache.has(id):
		cache[id] = load("res://assets/sounds/%s.wav" % id)
	return cache[id]

func looped(id):
	var s = stream(id)
	s.loop_mode = AudioStreamSample.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s

func play(id, volume = 0.0, jitter = 0.05):
	var p = AudioStreamPlayer.new()
	p.stream = stream(id)
	p.volume_db = volume
	p.pitch_scale = 1.0 + rand_range(-jitter, jitter)
	add_child(p)
	p.connect("finished", p, "queue_free")
	p.play()

func play_at(id, pos, volume = 0.0):
	var p = AudioStreamPlayer3D.new()
	p.stream = stream(id)
	p.unit_db = volume
	p.unit_size = 8.0
	p.max_distance = 90.0
	p.pitch_scale = rand_range(0.85, 1.15)
	get_tree().current_scene.add_child(p)
	p.global_transform.origin = pos
	p.connect("finished", p, "queue_free")
	p.play()
