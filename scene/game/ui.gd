extends CanvasLayer
# Clock, objective, fuel, backpack and crafting screen, menus and night vision.

const Minimap = preload("res://scene/game/minimap.gd")
const Options = preload("res://scene/menu/options.gd")
const NV_SHADER = """
shader_type canvas_item;
void fragment() {
	vec3 c = textureLod(SCREEN_TEXTURE, SCREEN_UV, 0.0).rgb;
	float l = pow(dot(c, vec3(0.3, 0.59, 0.11)), 0.6) * 1.5;
	float n = fract(sin(dot(SCREEN_UV * (mod(TIME, 10.0) + 1.0), vec2(12.9898, 78.233))) * 43758.5453);
	float v = 1.0 - smoothstep(0.35, 0.75, distance(UV, vec2(0.5)));
	COLOR = vec4(vec3(0.15, 1.0, 0.25) * (l + n * 0.07) * v, 1.0);
}
"""
var game
var clock
var objective
var fuel_bar
var fuel_label
var prompt
var feed          # notification box at the side
var feed_list
var last_message = ""
var help
var fps
var map_timer = 0.0
var night_vision
var minimap
var overlay = null
var mode = ""
var status


func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	layer = 2
	night_vision = ColorRect.new()
	night_vision.anchor_right = 1
	night_vision.anchor_bottom = 1
	night_vision.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = NV_SHADER
	night_vision.material = mat
	night_vision.visible = false
	add_child(night_vision)
	clock = label(Vector2(16, 12))
	objective = label(Vector2(16, 36))
	fuel_label = label(Vector2(16, 68))
	fuel_bar = ProgressBar.new()
	fuel_bar.rect_position = Vector2(16, 92)
	fuel_bar.rect_size = Vector2(220, 18)
	add_child(fuel_bar)
	prompt = label(Vector2(16, 120))
	help = label(Vector2(16, 160))
	help.text = help_text()
	help.visible = false
	fps = label(Vector2(16, 140))
	feed = PanelContainer.new()
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.6)
	for side in ["left", "right", "top", "bottom"]:
		style.set("content_margin_" + side, 10)
	feed.add_stylebox_override("panel", style)
	feed.visible = false
	add_child(feed)
	feed_list = VBoxContainer.new()
	feed_list.add_constant_override("separation", 8)
	feed.add_child(feed_list)
	var title = Label.new()
	title.text = "NOTIFICATIONS"
	title.modulate = Color(1, 0.8, 0.3)
	feed_list.add_child(title)
	minimap = Minimap.new()
	minimap.game = game
	minimap.rect_clip_content = true
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(minimap)


func label(pos, text = ""):
	var l = Label.new()
	l.rect_position = pos
	l.text = text
	l.add_color_override("font_color_shadow", Color.black)
	add_child(l)
	return l


func help_text():
	var k = {}
	for entry in Settings.ACTIONS:
		k[entry[0]] = Settings.key_name(entry[0])
	return ("{forward} {left} {backward} {right} move   {sprint} sprint   {jump} jump (twice)\n"
		+ "{fire} fire   {ads} aim   {reload} reload   {drop} drop weapon\n"
		+ "{empty} hands   {primary} rifle/SMG/shotgun   {secondary} pistol   {melee} melee\n"
		+ "{interact} pick up / open crate   {vehicle} enter or leave car   {jump} handbrake\n"
		+ "{refuel} refuel   {inventory} backpack   {night_vision} goggles   {map} map\n"
		+ "{skip_time} skip one hour   Esc pause   {help} this help").format(k)


# Newest at the bottom; each one disappears after 9 seconds.
func show_message(text):
	last_message = text
	var l = Label.new()
	l.text = text
	l.autowrap = true
	l.rect_min_size = Vector2(280, 0)
	feed_list.add_child(l)
	if feed_list.get_child_count() > 6:    # title + 5 messages
		var oldest = feed_list.get_child(1)
		feed_list.remove_child(oldest)
		oldest.queue_free()
	var timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 9.0
	timer.pause_mode = Node.PAUSE_MODE_STOP
	l.add_child(timer)
	timer.connect("timeout", l, "queue_free")
	timer.start()


func _process(delta):
	clock.text = "Day %d   %02d:%02d   %s" % [game.day, int(game.hour), int(fmod(game.hour, 1.0) * 60), "NIGHT" if game.night else "DAY"]
	var me = game.focus().global_transform.origin
	if game.holding:
		objective.text = "HOLD THE ZONE: %d s" % ceil(game.HOLD_SECONDS - game.hold)
	elif game.extract_open:
		objective.text = "Extraction: %d m (red marker). Get there before 18:30." % me.distance_to(game.extract_pos)
	elif game.day < game.EXTRACT_DAY:
		objective.text = "Survive and scavenge. Extraction comes on Day %d." % game.EXTRACT_DAY
	else:
		objective.text = "Get ready. The next extraction opens at %02d:00." % game.EXTRACT_OPEN
	var v = game.player.driving
	fuel_bar.visible = v != null
	fuel_label.visible = v != null
	prompt.text = ""
	if v:
		fuel_bar.max_value = v.tank
		fuel_bar.value = v.fuel
		fuel_label.text = "%s%s   %d km/h   Fuel %.1f / %d L%s   Body %d%%" % [v.kind, " (armoured)" if v.armored else "", abs(v.speed) * 3.6, v.fuel, v.tank, "   EMPTY" if v.fuel <= 0 else "", ceil(v.hp / v.max_hp * 100)]
	else:
		var near = game.nearest("vehicle", me, 4.5)
		if near:
			prompt.text = "[%s] Drive %s  (fuel %d / %d L, body %d%%)   [%s] Refuel" % [Settings.key_name("vehicle"), near.kind, near.fuel, near.tank, ceil(near.hp / near.max_hp * 100), Settings.key_name("refuel")]
	var screen = get_viewport().get_visible_rect().size
	feed.visible = feed_list.get_child_count() > 1 and not minimap.big
	feed.rect_size = Vector2(300, 0)    # shrinks back to fit
	feed.rect_position = Vector2(screen.x - 312, 244)
	fps.text = "FPS %d" % Engine.get_frames_per_second() if Settings.show_fps else ""

	if game.over:
		return
	if Input.is_action_just_pressed("inventory") and (mode == "" or mode == "bag"):
		if mode == "bag":
			close()
		else:
			open_bag()
	elif Input.is_action_just_pressed("ui_cancel"):
		if mode == "options":
			open_pause()
		elif mode == "":
			open_pause()
		else:
			close()
	if Input.is_action_just_pressed("map"):
		minimap.big = not minimap.big
	if Input.is_action_just_pressed("help"):
		help.visible = not help.visible


func window(kind):
	if overlay:
		overlay.queue_free()
	mode = kind
	game.player.weapon_manager.fire_stop()
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.7)
	overlay.anchor_right = 1
	overlay.anchor_bottom = 1
	add_child(overlay)
	var center = CenterContainer.new()
	center.anchor_right = 1
	center.anchor_bottom = 1
	overlay.add_child(center)
	var panel = PanelContainer.new()
	center.add_child(panel)
	var box = VBoxContainer.new()
	box.add_constant_override("separation", 10)
	panel.add_child(box)
	return box


func close():
	help.text = help_text()
	if overlay:
		overlay.queue_free()
		overlay = null
	mode = ""
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func button(parent, text, method, args = []):
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.connect("pressed", self, method, args)
	parent.add_child(b)
	return b


func text_in(parent, text, color = Color.white):
	var l = Label.new()
	l.text = text
	l.modulate = color
	parent.add_child(l)
	return l


func picture(parent, id, size):
	var t = TextureRect.new()
	t.texture = Inv.icon(id)
	t.expand = true
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.rect_min_size = Vector2(size, size)
	t.hint_tooltip = Inv.pretty(id)
	parent.add_child(t)


func item_tile(grid, id, caption):
	var cell = VBoxContainer.new()
	grid.add_child(cell)
	var b = button(cell, "", "on_use", [id])
	b.icon = Inv.icon(id)
	b.expand_icon = true
	b.rect_min_size = Vector2(130, 84)
	b.hint_tooltip = Inv.pretty(id)
	text_in(cell, caption).align = Label.ALIGN_CENTER


func scroller(parent, size):
	var s = ScrollContainer.new()
	s.rect_min_size = size
	parent.add_child(s)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(v)
	return v


func open_bag(note = "Click an item to use or equip it. Click CRAFT to make something."):
	var box = window("bag")
	var columns = HBoxContainer.new()
	columns.add_constant_override("separation", 24)
	box.add_child(columns)

	var left = scroller(columns, Vector2(580, 540))
	text_in(left, "WEAPONS", Color(1, 0.8, 0.3))
	var guns = GridContainer.new()
	guns.columns = 4
	left.add_child(guns)
	for id in Inv.WEAPON_SLOTS:
		if Inv.owned.has(id):
			item_tile(guns, id, Inv.pretty(id))
	text_in(left, "SUPPLIES AND MATERIALS", Color(1, 0.8, 0.3))
	var items = GridContainer.new()
	items.columns = 4
	left.add_child(items)
	for id in Inv.NAMES:
		if Inv.count(id) > 0:
			item_tile(items, id, "%s x%d" % [Inv.NAMES[id].split(" (")[0], Inv.count(id)])

	var right = scroller(columns, Vector2(520, 540))
	text_in(right, "CRAFTING  (have / need)", Color(1, 0.8, 0.3))
	# Things you can make now are listed first
	var order = []
	for id in Inv.RECIPES:
		if Inv.can_craft(id):
			order.push_front(id)
		else:
			order.push_back(id)
	for id in order:
		var row = HBoxContainer.new()
		right.add_child(row)
		picture(row, id, 62)
		var info = VBoxContainer.new()
		info.rect_min_size = Vector2(330, 0)
		row.add_child(info)
		text_in(info, "%s  x%d" % [Inv.pretty(id), Inv.RECIPES[id][0]])
		var needs = HBoxContainer.new()
		info.add_child(needs)
		for k in Inv.RECIPES[id][1]:
			picture(needs, k, 34)
			var need = Inv.RECIPES[id][1][k]
			text_in(needs, "%d/%d  " % [Inv.count(k), need], Color(0.5, 1, 0.5) if Inv.count(k) >= need else Color(1, 0.45, 0.4))
		button(row, " CRAFT ", "on_craft", [id]).disabled = not Inv.can_craft(id)

	status = text_in(box, note)
	button(box, "Close (%s)" % Settings.key_name("inventory"), "close")


func on_craft(id):
	if Inv.craft(id):
		open_bag("Made: %s. Click it on the left to use it." % Inv.pretty(id))


func on_use(id):
	game.use_item(id)
	if Inv.WEAPON_SLOTS.has(id) or id == "nvg":
		close()
	else:
		open_bag(last_message)


func open_pause():
	var box = window("pause")
	text_in(box, "PAUSED")
	text_in(box, help_text())
	button(box, "Resume", "close")
	button(box, "Options", "open_options")
	button(box, "Restart", "restart")
	button(box, "Main menu", "main_menu")
	button(box, "Quit game", "quit")


func open_options():
	var box = window("options")
	var o = Options.new()
	box.add_child(o)
	o.connect("back", self, "open_pause")


func show_end(win, text):
	var box = window("end")
	text_in(box, "YOU ESCAPED" if win else "YOU DIED", Color(0.4, 1, 0.4) if win else Color(1, 0.3, 0.3))
	text_in(box, text)
	button(box, "Play again", "restart")
	button(box, "Main menu", "main_menu")
	button(box, "Quit game", "quit")


func restart():
	get_tree().paused = false
	Inv.reset()
	get_tree().reload_current_scene()


func main_menu():
	get_tree().paused = false
	get_tree().change_scene("res://scene/menu/menu.tscn")


func quit():
	get_tree().quit()
