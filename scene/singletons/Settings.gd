extends Node
# Graphics, mouse and keyboard settings, saved to user://settings.cfg.

signal changed

const PATH = "user://settings.cfg"
const ACTIONS = [
	["forward", "Move forward"], ["backward", "Move back"], ["left", "Move left"], ["right", "Move right"],
	["sprint", "Sprint"], ["jump", "Jump / handbrake"], ["fire", "Fire"], ["ads", "Aim"],
	["reload", "Reload"], ["drop", "Drop weapon"], ["interact", "Pick up / open"],
	["vehicle", "Enter / leave car"], ["refuel", "Refuel"], ["inventory", "Backpack"],
	["empty", "Hands"], ["primary", "Primary weapon"], ["secondary", "Pistol"], ["melee", "Melee weapon"],
	["night_vision", "Night goggles"], ["map", "Map"], ["help", "Help"], ["skip_time", "Skip one hour"]
]
const QUALITY_NAMES = ["Low (fastest)", "Medium", "High"]
const DRAW_DISTANCE = [200.0, 320.0, 600.0]

var quality = 1
var sensitivity = 1.0
var fullscreen = true
var vsync = true
var show_fps = false
var binds = {}   # action : ["key" or "mouse", code]


func _ready():
	var f = ConfigFile.new()
	if f.load(PATH) == OK:
		quality = int(clamp(f.get_value("video", "quality", quality), 0, 2))
		fullscreen = f.get_value("video", "fullscreen", fullscreen)
		vsync = f.get_value("video", "vsync", vsync)
		show_fps = f.get_value("video", "show_fps", show_fps)
		sensitivity = f.get_value("mouse", "sensitivity", sensitivity)
		if f.has_section("keys"):
			for action in f.get_section_keys("keys"):
				if InputMap.has_action(action):
					var b = f.get_value("keys", action)
					binds[action] = b
					set_event(action, b)
	apply_window()


func save():
	var f = ConfigFile.new()
	f.set_value("video", "quality", quality)
	f.set_value("video", "fullscreen", fullscreen)
	f.set_value("video", "vsync", vsync)
	f.set_value("video", "show_fps", show_fps)
	f.set_value("mouse", "sensitivity", sensitivity)
	for action in binds:
		f.set_value("keys", action, binds[action])
	f.save(PATH)


func apply_window():
	OS.window_fullscreen = fullscreen
	OS.vsync_enabled = vsync


func notify():
	apply_window()
	save()
	emit_signal("changed")


func set_event(action, b):
	var e
	if b[0] == "mouse":
		e = InputEventMouseButton.new()
		e.button_index = b[1]
	else:
		e = InputEventKey.new()
		e.scancode = b[1]
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, e)


func rebind(action, b):
	# A key already used elsewhere swaps places with the old one.
	var old = current(action)
	for entry in ACTIONS:
		var other = entry[0]
		if other != action and str(current(other)) == str(b) and not old.empty():
			binds[other] = old
			set_event(other, old)
	binds[action] = b
	set_event(action, b)
	save()


func reset_keys():
	InputMap.load_from_globals()
	binds = {}
	save()


func current(action):
	for e in InputMap.get_action_list(action):
		if e is InputEventKey:
			return ["key", e.scancode]
		if e is InputEventMouseButton:
			return ["mouse", e.button_index]
	return []


func key_name(action):
	var b = current(action)
	if b.empty():
		return "-"
	if b[0] == "mouse":
		return {1: "Left click", 2: "Right click", 3: "Middle click"}.get(b[1], "Mouse %d" % b[1])
	return OS.get_scancode_string(b[1])
