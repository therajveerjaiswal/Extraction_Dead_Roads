extends Spatial

# Crates only hold crafting supplies. Weapons and ammo lie inside the houses.
# item : [chance, min, max]
const LOOT = {
	"scrap": [0.6, 1, 3], "gunpowder": [0.5, 1, 3],
	"cloth": [0.45, 1, 2], "chemicals": [0.45, 1, 2], "oil": [0.45, 1, 2],
	"empty_can": [0.35, 1, 1], "electronics": [0.25, 1, 2], "medkit": [0.15, 1, 1],
	"fuel_can": [0.08, 1, 1]
}


func _ready():
	add_to_group("crate")
	add_to_group("cullable")
	var m = Sfx.model("res://assets/props/Chest.gltf").instance()
	m.scale = Vector3.ONE * 1.6
	add_child(m)


func open():
	remove_from_group("crate")
	var found = []
	for id in LOOT:
		if randf() < LOOT[id][0]:
			var n = int(rand_range(LOOT[id][1], LOOT[id][2] + 0.99))
			Inv.add(id, n)
			found.append("%s x%d" % [Inv.pretty(id), n])
	if found.empty():
		Inv.add("scrap", 1)
		found.append("Scrap metal x1")
	Sfx.play("pickup")
	get_tree().call_group("game", "message", "Found: " + ", ".join(PoolStringArray(found)))
	queue_free()
