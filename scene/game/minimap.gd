extends Control
# North-up minimap; press M for the whole 1 km map.

var game
var big = false
var timer = 0.0

func _process(delta):
	var screen = get_viewport_rect().size
	rect_size = Vector2(620, 620) if big else Vector2(220, 220)
	rect_position = (screen - rect_size) / 2 if big else Vector2(screen.x - 232, 12)
	timer -= delta
	if timer <= 0:
		timer = 0.1
		update()

func to_map(x, z):
	if big:
		return (Vector2(x, z) + Vector2(500, 500)) / 1000.0 * rect_size.x
	var c = game.focus().global_transform.origin
	return rect_size / 2 + Vector2(x - c.x, z - c.z) * (rect_size.x / 300.0)

func _draw():
	draw_rect(Rect2(Vector2.ZERO, rect_size), Color(0.08, 0.14, 0.08, 0.85))
	var world = game.world
	var scale_ = rect_size.x / (1000.0 if big else 300.0)
	for i in range(world.roads.size()):
		var line = PoolVector2Array()
		for p in world.road_points[i]:
			line.append(to_map(p.x, p.y))
		var col = Color(0.55, 0.42, 0.25) if world.roads[i][1] == "dirt" else Color(0.6, 0.6, 0.62)
		draw_polyline(line, col, max(2.0, world.roads[i][0] * scale_))
	for b in world.buildings:
		draw_rect(Rect2(to_map(b[0], b[1]) - Vector2(5, 5) * scale_, Vector2(10, 10) * scale_), Color(0.75, 0.6, 0.45))
	for v in get_tree().get_nodes_in_group("vehicle"):
		var o = v.global_transform.origin
		draw_circle(to_map(o.x, o.z), 3.5, Color(0.3, 0.65, 1.0))
	if not big:
		for z in get_tree().get_nodes_in_group("zombie"):
			var o = z.global_transform.origin
			draw_circle(to_map(o.x, o.z), 2.0, Color(0.4, 0.95, 0.3))
	if game.extract_open:
		var e = to_map(game.extract_pos.x, game.extract_pos.z)
		e.x = clamp(e.x, 8, rect_size.x - 8)
		e.y = clamp(e.y, 8, rect_size.y - 8)
		draw_circle(e, 7, Color(1, 0.2, 0.15))
	var me = game.focus()
	var at = to_map(me.global_transform.origin.x, me.global_transform.origin.z)
	var f3 = -me.global_transform.basis.z
	var f = Vector2(f3.x, f3.z).normalized()
	var side = Vector2(-f.y, f.x)
	draw_colored_polygon(PoolVector2Array([at + f * 9, at - f * 6 + side * 6, at - f * 6 - side * 6]), Color.white)
	draw_rect(Rect2(Vector2.ZERO, rect_size), Color(1, 1, 1, 0.5), false)
