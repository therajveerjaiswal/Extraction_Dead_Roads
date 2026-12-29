extends VBoxContainer
# Options panel shared by the main menu and the pause screen.

signal back

var waiting = ""          # action waiting for a new key
var waiting_button = null
var key_buttons = {}


func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	add_constant_override("separation", 8)
	var tabs = TabContainer.new()
	tabs.rect_min_size = Vector2(560, 440)
	add_child(tabs)

	var video = page(tabs, "Graphics")
	var quality = OptionButton.new()
	for n in Settings.QUALITY_NAMES:
		quality.add_item(n)
	quality.selected = Settings.quality
	quality.connect("item_selected", self, "on_quality")
	row(video, "Quality", quality)
	check(video, "Fullscreen", "fullscreen")
	check(video, "V-Sync", "vsync")
	check(video, "Show FPS", "show_fps")
	var tip = Label.new()
	tip.text = "If the game lags, choose Low. It turns off shadows\nand shortens the view distance."
	video.add_child(tip)

	var mouse = page(tabs, "Mouse")
	var value = Label.new()
	value.text = "%.2f" % Settings.sensitivity
	var slider = HSlider.new()
	slider.min_value = 0.2
	slider.max_value = 3.0
	slider.step = 0.05
	slider.value = Settings.sensitivity
	slider.rect_min_size = Vector2(260, 20)
	slider.connect("value_changed", self, "on_sensitivity", [value])
	row(mouse, "Sensitivity", slider).add_child(value)

	var keys = page(tabs, "Keyboard")
	var scroll = ScrollContainer.new()
	scroll.rect_min_size = Vector2(540, 350)
	keys.add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for entry in Settings.ACTIONS:
		var b = button("", "on_bind", [entry[0]])
		b.rect_min_size = Vector2(200, 0)
		key_buttons[entry[0]] = b
		row(list, entry[1], b)
	keys.add_child(button("Reset keys to default", "on_reset"))
	add_child(button("Back", "on_back"))
	refresh()


func page(tabs, title):
	var v = VBoxContainer.new()
	v.name = title
	v.add_constant_override("separation", 10)
	tabs.add_child(v)
	return v


func row(parent, text, control):
	var h = HBoxContainer.new()
	var l = Label.new()
	l.text = text
	l.rect_min_size = Vector2(220, 0)
	h.add_child(l)
	h.add_child(control)
	parent.add_child(h)
	return h


func button(text, method, args = []):
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.connect("pressed", self, method, args)
	return b


func check(parent, text, property):
	var c = CheckBox.new()
	c.pressed = Settings.get(property)
	c.focus_mode = Control.FOCUS_NONE
	c.connect("toggled", self, "on_check", [property])
	row(parent, text, c)


func on_check(on, property):
	Settings.set(property, on)
	Settings.notify()


func on_quality(index):
	Settings.quality = index
	Settings.notify()


func on_sensitivity(v, label):
	Settings.sensitivity = v
	label.text = "%.2f" % v
	Settings.save()


func on_bind(action):
	refresh()
	waiting = action
	waiting_button = key_buttons[action]
	waiting_button.text = "Press a key... (Esc cancels)"


func on_reset():
	waiting = ""
	Settings.reset_keys()
	refresh()


func on_back():
	waiting = ""
	emit_signal("back")


func refresh():
	for action in key_buttons:
		key_buttons[action].text = Settings.key_name(action)


func _input(event):
	if waiting == "":
		return
	var b = []
	if event is InputEventKey and event.pressed and not event.echo:
		if event.scancode != KEY_ESCAPE:
			b = ["key", event.scancode]
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index <= BUTTON_MIDDLE or event.button_index >= BUTTON_XBUTTON1:
			b = ["mouse", event.button_index]
		else:
			return
	else:
		return
	get_tree().set_input_as_handled()
	if not b.empty():
		Settings.rebind(waiting, b)
	waiting = ""
	refresh()
