extends Spatial
# Builds the 1 km x 1 km map: terrain, road network, town, farms, trees and props.

const SIZE = 1000.0
const CELL = 4.0
const N = 250              # cells per side
const MODULE = 1.5         # scale applied to the Kenney wall modules (2 m -> 3 m)

# [width, type, control points (x, z)]
var roads = [
	[11.0, "paved", [Vector2(-60,-495), Vector2(-40,-330), Vector2(10,-180), Vector2(0,-80), Vector2(0,80), Vector2(5,170), Vector2(30,300), Vector2(-20,495)]],
	[10.0, "paved", [Vector2(-495,60), Vector2(-320,40), Vector2(-160,0), Vector2(0,0), Vector2(170,0), Vector2(300,-50), Vector2(495,-90)]],
	[7.0, "paved", [Vector2(-80,-80), Vector2(-27,-80), Vector2(27,-80), Vector2(80,-80)]],
	[7.0, "paved", [Vector2(-80,80), Vector2(-27,80), Vector2(27,80), Vector2(80,80)]],
	[7.0, "paved", [Vector2(-80,-80), Vector2(-80,-27), Vector2(-80,27), Vector2(-80,80)]],
	[7.0, "paved", [Vector2(80,-80), Vector2(80,-27), Vector2(80,27), Vector2(80,80)]],
	[8.0, "paved", [Vector2(10,-180), Vector2(170,-220), Vector2(310,-180), Vector2(300,-50)]],
	[8.0, "paved", [Vector2(-320,40), Vector2(-330,-180), Vector2(-220,-330), Vector2(-40,-330)]],
	[8.0, "paved", [Vector2(30,300), Vector2(220,270), Vector2(360,140), Vector2(300,-50)]],
	[5.0, "dirt", [Vector2(-320,40), Vector2(-360,220), Vector2(-240,360), Vector2(-20,495)]]
]
# [x, z, yaw of the front door in degrees, width, depth (in 3 m modules)]
var buildings = [
	[18, 52, -90, 4, 3], [-20, 50, 90, 3, 3], [-58, 52, 180, 4, 3], [55, 55, 180, 5, 4],
	[-22, 25, 90, 3, 4], [-55, 24, 180, 4, 3], [24, 22, -90, 3, 3], [56, 22, 180, 3, 3],
	[-24, -30, 90, 4, 4], [-57, -55, 0, 4, 3], [26, -28, -90, 4, 3], [55, -55, 0, 5, 4],
	[-345, -100, 90, 4, 3], [-205, -312, 180, 3, 3], [160, -243, 0, 4, 3], [240, 292, 180, 4, 4],
	[-335, 215, -90, 3, 3], [382, 130, -90, 3, 3], [-15, -360, -90, 3, 3], [200, 25, 180, 3, 3]
]
var extraction_sites = [Vector2(-232,-343), Vector2(428,-90), Vector2(-252,372), Vector2(322,-200)]

var heights = PoolRealArray()
var flat_dist = PoolRealArray()
var road_points = []       # sampled centre lines, one array per road
var crate_spots = []
var house_spots = []       # [weapon spot, ammo spot] inside each house
var scenes = {}


func build():
	heights.resize((N + 1) * (N + 1))
	flat_dist.resize((N + 1) * (N + 1))
	for i in range(flat_dist.size()):
		flat_dist[i] = 1000.0
	for r in roads:
		var pts = sample(r[2])
		road_points.append(pts)
		for p in pts:
			flatten(p, 0.0)
	for b in buildings:
		flatten(Vector2(b[0], b[1]), 10.0)
	for s in extraction_sites:
		flatten(s, 12.0)
	build_terrain()
	for i in range(roads.size()):
		build_road(road_points[i], roads[i][0], roads[i][1], 0.03 + i * 0.003)
	for b in buildings:
		build_house(b)
	build_trees()
	build_props()
	build_bounds()


func sample(c):
	var out = PoolVector2Array()
	for i in range(c.size() - 1):
		var p0 = c[int(max(i - 1, 0))]
		var p1 = c[i]
		var p2 = c[i + 1]
		var p3 = c[int(min(i + 2, c.size() - 1))]
		var steps = int(ceil(p1.distance_to(p2) / 4.0))
		for s in range(steps):
			var t = float(s) / steps
			out.append(0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(c[c.size() - 1])
	return out


func flatten(p, radius):
	var reach = int((radius + 46.0) / CELL)
	var cx = int((p.x + SIZE / 2) / CELL)
	var cz = int((p.y + SIZE / 2) / CELL)
	for z in range(int(max(0, cz - reach)), int(min(N, cz + reach)) + 1):
		for x in range(int(max(0, cx - reach)), int(min(N, cx + reach)) + 1):
			var d = Vector2(x * CELL - SIZE / 2, z * CELL - SIZE / 2).distance_to(p) - radius
			var k = z * (N + 1) + x
			if d < flat_dist[k]:
				flat_dist[k] = d


func vertex(x, z):
	return Vector3(x * CELL - SIZE / 2, heights[z * (N + 1) + x], z * CELL - SIZE / 2)


func height_at(px, pz):
	var fx = clamp((px + SIZE / 2) / CELL, 0, N - 0.001)
	var fz = clamp((pz + SIZE / 2) / CELL, 0, N - 0.001)
	var x = int(fx)
	var z = int(fz)
	var a = lerp(vertex(x, z).y, vertex(x + 1, z).y, fx - x)
	var b = lerp(vertex(x, z + 1).y, vertex(x + 1, z + 1).y, fx - x)
	return lerp(a, b, fz - z)


func road_distance(p):
	var x = int(clamp((p.x + SIZE / 2) / CELL, 0, N))
	var z = int(clamp((p.y + SIZE / 2) / CELL, 0, N))
	return flat_dist[z * (N + 1) + x]


func material(color, unshaded = false):
	var m = SpatialMaterial.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.flags_unshaded = unshaded
	if color.a < 1.0:
		m.flags_transparent = true
	return m


func build_terrain():
	var noise = OpenSimplexNoise.new()
	noise.seed = 7
	noise.period = 160.0
	noise.octaves = 3
	for z in range(N + 1):
		for x in range(N + 1):
			var k = z * (N + 1) + x
			var rise = smoothstep(12.0, 46.0, flat_dist[k])
			heights[k] = (noise.get_noise_2d(x * CELL, z * CELL) + 0.25) * 14.0 * rise
	var mat = material(Color.white)
	mat.vertex_color_use_as_albedo = true
	for cz in range(10):
		for cx in range(10):
			var st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var faces = PoolVector3Array()
			for z in range(cz * 25, cz * 25 + 25):
				for x in range(cx * 25, cx * 25 + 25):
					var shade = noise.get_noise_2d(x * 23.0, z * 23.0) * 0.12
					var col = Color(0.27 + shade, 0.38 + shade, 0.17 + shade * 0.5)
					for v in [vertex(x, z), vertex(x + 1, z), vertex(x, z + 1), vertex(x + 1, z), vertex(x + 1, z + 1), vertex(x, z + 1)]:
						st.add_color(col)
						st.add_vertex(v)
						faces.append(v)
			st.generate_normals()
			var mi = MeshInstance.new()
			mi.mesh = st.commit()
			mi.material_override = mat
			add_child(mi)
			var body = StaticBody.new()
			var shape = CollisionShape.new()
			var poly = ConcavePolygonShape.new()
			poly.set_faces(faces)
			shape.shape = poly
			body.add_child(shape)
			add_child(body)


func strip(st, a, b, side_a, side_b, from, to, y):
	# Quad between two road samples, spanning the sideways offsets "from".."to".
	var l0 = Vector3(a.x, y, a.y) + side_a * from
	var r0 = Vector3(a.x, y, a.y) + side_a * to
	var l1 = Vector3(b.x, y, b.y) + side_b * from
	var r1 = Vector3(b.x, y, b.y) + side_b * to
	for v in [l0, l1, r0, r0, l1, r1]:
		st.add_normal(Vector3.UP)
		st.add_vertex(v)


func side_of(pts, i):
	var d = pts[int(min(i + 1, pts.size() - 1))] - pts[int(max(i - 1, 0))]
	return Vector3(d.x, 0, d.y).normalized().cross(Vector3.UP)


func build_road(pts, width, type, y):
	var layers = [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	for st in layers:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w = width / 2.0
	for i in range(pts.size() - 1):
		var s0 = side_of(pts, i)
		var s1 = side_of(pts, i + 1)
		strip(layers[0], pts[i], pts[i + 1], s0, s1, -w, w, y)
		if type == "paved":
			strip(layers[1], pts[i], pts[i + 1], s0, s1, -w + 0.35, -w + 0.55, y + 0.015)
			strip(layers[1], pts[i], pts[i + 1], s0, s1, w - 0.55, w - 0.35, y + 0.015)
			if i % 2 == 0:
				strip(layers[2], pts[i], pts[i + 1], s0, s1, -0.12, 0.12, y + 0.015)
	var colors = [Color(0.13, 0.13, 0.14), Color(0.75, 0.75, 0.72), Color(0.85, 0.65, 0.1)]
	if type == "dirt":
		colors[0] = Color(0.38, 0.28, 0.18)
	for i in range(3 if type == "paved" else 1):
		var mi = MeshInstance.new()
		mi.mesh = layers[i].commit()
		var m = material(colors[i])
		m.params_cull_mode = SpatialMaterial.CULL_DISABLED
		mi.material_override = m
		add_child(mi)


func model(path, pos, yaw, size, solid, parent = null):
	if not scenes.has(path):
		scenes[path] = load(path)
	var n = scenes[path].instance()
	(parent if parent else self).add_child(n)
	n.translation = pos
	n.rotation_degrees.y = yaw
	n.scale = Vector3.ONE * size
	if solid:
		add_collision(n)
	if parent == null:
		n.add_to_group("cullable")
	return n


func add_collision(n):
	if n is MeshInstance:
		n.create_trimesh_collision()
	for c in n.get_children():
		if c is MeshInstance or c is Spatial:
			add_collision(c)


func prop(id, pos, yaw = 0.0, size = 1.0, solid = true):
	var p = Vector3(pos.x, height_at(pos.x, pos.y), pos.y)
	return model("res://assets/props/%s.gltf" % id, p, yaw, size, solid)


# A walk-in house: doorway at the front (+Z), windows round the sides, furniture and loot inside.
func build_house(b):
	var house = Spatial.new()
	add_child(house)
	house.add_to_group("cullable")
	house.translation = Vector3(b[0], 0, b[1])
	house.rotation_degrees.y = b[2]
	var w = b[3]
	var d = b[4]
	var step = 2.0 * MODULE
	var hw = w * step / 2.0
	var hd = d * step / 2.0
	var k = "res://assets/building/%s.glb"
	for i in range(w):
		var x = -hw + step * (i + 0.5)
		model(k % ("wall-doorway-square" if i == 1 else "wall-window-square"), Vector3(x, 0, hd), 90, MODULE, true, house)
		model(k % ("wall" if i % 2 == 0 else "wall-window-square"), Vector3(x, 0, -hd), 90, MODULE, true, house)
		for j in range(d):
			var z = -hd + step * (j + 0.5)
			model(k % "floor", Vector3(x, -0.12, z), 0, MODULE, true, house)
			model(k % "roof-flat-center", Vector3(x, 2.4 * MODULE, z), 0, MODULE, true, house)
	for j in range(d):
		var z = -hd + step * (j + 0.5)
		for x in [-hw, hw]:
			model(k % ("wall-window-square" if j % 2 == 1 else "wall"), Vector3(x, 0, z), 0, MODULE, true, house)
	model("res://assets/props/Couch.gltf", Vector3(-hw + 1.9, 0.05, -hd + 1.2), 0, 1.0, true, house)
	model("res://assets/props/Barrel.gltf", Vector3(-hw + 0.7, 0.05, hd - 0.7), 0, 1.0, true, house)
	house_spots.append([house.to_global(Vector3(-0.6, 0.1, -0.2)), house.to_global(Vector3(1.0, 0.1, -0.8))])
	crate_spots.append(house.to_global(Vector3(hw - 1.0, 0.05, -hd + 1.0)))
	if w >= 4:
		crate_spots.append(house.to_global(Vector3(hw - 1.0, 0.05, hd - 2.0)))


func build_trees():
	var rng = RandomNumberGenerator.new()
	rng.seed = 99
	var spots = []
	while spots.size() < 1600:
		var p = Vector2(rng.randf_range(-490, 490), rng.randf_range(-490, 490))
		if road_distance(p) < 13.0 or (abs(p.x) < 100 and abs(p.y) < 100):
			continue
		spots.append(Vector3(p.x, height_at(p.x, p.y), p.y))
	var trunk = CylinderMesh.new()
	trunk.top_radius = 0.2
	trunk.bottom_radius = 0.3
	trunk.height = 2.0
	trunk.radial_segments = 6
	var crown = CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 2.0
	crown.height = 5.0
	crown.radial_segments = 7
	var body = StaticBody.new()
	add_child(body)
	var shape = CylinderShape.new()
	shape.radius = 0.3
	shape.height = 3.0
	var chunks = {}
	for s in spots:
		var key = Vector2(floor(s.x / 125.0), floor(s.z / 125.0))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(s)
	var parts = [[trunk, 1.0, material(Color(0.3, 0.2, 0.12))], [crown, 4.0, material(Color(0.12, 0.27, 0.13))]]
	for key in chunks:
		var centre = Vector3((key.x + 0.5) * 125.0, 0, (key.y + 0.5) * 125.0)
		var list = chunks[key]
		for part in parts:
			var mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = list.size()
			for i in range(list.size()):
				mm.set_instance_transform(i, Transform(Basis(), list[i] - centre + Vector3(0, part[1], 0)))
			var mi = MultiMeshInstance.new()
			mi.multimesh = mm
			mi.material_override = part[2]
			mi.translation = centre
			add_child(mi)
			mi.add_to_group("tree_chunk")
	for s in spots:
		var cs = CollisionShape.new()
		cs.shape = shape
		body.add_child(cs)
		cs.translation = s + Vector3(0, 1.5, 0)


func build_props():
	# Street lights along the town stretches of the two main roads
	for z in range(-75, 80, 30):
		prop("StreetLights", Vector2(-6.8, z + 9), 90)
	for x in range(-135, 140, 45):
		prop("StreetLights", Vector2(x + 14, -6.3), 0)
	prop("TrafficLight_1", Vector2(6.5, 6.5), 180)
	prop("TrafficLight_1", Vector2(-6.5, -6.5), 0)
	prop("TownSign", Vector2(9, 105), 180)
	prop("WaterTower", Vector2(-108, -105), 0, 1.6)
	# Abandoned roadblocks
	for spot in [Vector2(2, -120), Vector2(120, 3), Vector2(-140, -4)]:
		prop("TrafficBarrier_1", spot, rand_range(-20, 20))
		prop("PlasticBarrier", spot + Vector2(2.2, 0.6), rand_range(-30, 30))
		prop("TrafficCone_1", spot + Vector2(-2.0, 1.4), 0, 1.0, false)
		crate_spots.append(Vector3(spot.x + 3.8, 0.05, spot.y + 3.0))
	for i in range(30):
		var p = Vector2(rand_range(-90, 90), rand_range(-90, 90))
		if abs(p.x) > 9 and abs(p.y) > 9:
			prop(["TrashBag_1", "Wheels_Stack", "Pallet", "FireHydrant"][i % 4], p, rand_range(0, 360), 1.0, i % 4 != 0)
	for s in extraction_sites:
		prop("Container_Green", s + Vector2(-9, 0), 90)
		prop("Container_Red", s + Vector2(9, 0), 90)
	# Roadside loot
	for i in range(1, road_points.size()):
		var pts = road_points[i]
		var j = int(pts.size() * 0.55)
		var p = pts[j] + Vector2(roads[i][0] / 2.0 + 3.0, 0)
		crate_spots.append(Vector3(p.x, height_at(p.x, p.y) + 0.05, p.y))


func build_bounds():
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var body = StaticBody.new()
		var cs = CollisionShape.new()
		var box = BoxShape.new()
		box.extents = Vector3(1, 40, 500) if side.x != 0 else Vector3(500, 40, 1)
		cs.shape = box
		body.add_child(cs)
		add_child(body)
		body.translation = side * 499.0
