extends Control

const Options = preload("res://scene/menu/options.gd")
const FONT = preload("res://assets/fonts/Acme-Regular.ttf")
const ABOUT = """EXTRACTION: DEAD ROADS

The dead have taken the valley. Survive two days: search houses for
weapons and ammo, open crates for crafting supplies and keep a car fuelled.

Zombies hunt by sound. They hear footsteps within 4 m and a running car
within 10 m. Gunshots carry further. They get stronger every day.

On Day 3 a red flare marks the only way out. It is barricaded and guarded:
go in on foot and hold the zone for 30 seconds."""

var center
var loading = false


func _ready():
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	set_anchors_and_margins_preset(Control.PRESET_WIDE)
	var picture = TextureRect.new()
	picture.texture = load("res://assets/menu/apocalypse.png")
	picture.expand = true
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	add_child(picture)
	center = CenterContainer.new()
	center.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	add_child(center)
	show_main()


func font(size):
	var f = DynamicFont.new()
	f.font_data = FONT
	f.size = size
	f.outline_size = 2
	f.outline_color = Color.black
	return f


func panel():
	for c in center.get_children():
		c.queue_free()
	var p = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.05, 0.03, 0.85)
	for side in ["left", "right", "top", "bottom"]:
		style.set("content_margin_" + side, 20)
	p.add_stylebox_override("panel", style)
	center.add_child(p)
	var v = VBoxContainer.new()
	v.add_constant_override("separation", 12)
	p.add_child(v)
	return v


func text(parent, value, size, color = Color.white):
	var l = Label.new()
	l.text = value
	l.align = Label.ALIGN_CENTER
	l.add_font_override("font", font(size))
	l.add_color_override("font_color", color)
	parent.add_child(l)
	return l


func button(parent, value, method):
	var b = Button.new()
	b.text = value
	b.focus_mode = Control.FOCUS_NONE
	b.rect_min_size = Vector2(300, 48)
	b.add_font_override("font", font(24))
	b.connect("pressed", self, method)
	parent.add_child(b)


func show_main():
	var v = panel()
	text(v, "EXTRACTION: DEAD ROADS", 52, Color(0.75, 0.95, 0.45))
	button(v, "Start Game", "start")
	button(v, "Options", "show_options")
	button(v, "About the Game", "show_about")
	button(v, "Quit Game", "quit")


func show_options():
	var v = panel()
	var o = Options.new()
	v.add_child(o)
	o.connect("back", self, "show_main")


func show_about():
	var v = panel()
	text(v, ABOUT, 20)
	button(v, "Back", "show_main")


func start():
	if loading:
		return
	loading = true
	text(panel(), "Loading...", 40)
	# Let "Loading..." reach the screen before the map is built.
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	Inv.reset()
	get_tree().change_scene("res://scene/game/main.tscn")


func quit():
	get_tree().quit()
