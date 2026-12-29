extends Node
# Backpack, owned weapons and crafting recipes.

signal changed

const NAMES = {
	"ammo_pistol": "Pistol ammo", "ammo_smg": "SMG ammo", "ammo_rifle": "Rifle ammo", "ammo_shells": "Shells",
	"scrap": "Scrap metal", "gunpowder": "Gunpowder", "cloth": "Cloth", "chemicals": "Chemicals",
	"oil": "Crude oil", "empty_can": "Empty can", "electronics": "Electronics",
	"fuel_can": "Fuel can (+25 L)", "medkit": "Medkit (+50 HP)", "nvg": "Night goggles"
}
# Result id : [amount made, {ingredient: count}]
const RECIPES = {
	"fuel_can": [1, {"oil": 2, "chemicals": 1, "empty_can": 1}],
	"ammo_pistol": [24, {"scrap": 1, "gunpowder": 1}],
	"ammo_smg": [40, {"scrap": 2, "gunpowder": 1}],
	"ammo_rifle": [30, {"scrap": 2, "gunpowder": 2}],
	"ammo_shells": [10, {"scrap": 1, "gunpowder": 2, "cloth": 1}],
	"medkit": [1, {"cloth": 2, "chemicals": 1}],
	"nvg": [1, {"electronics": 2, "scrap": 2, "chemicals": 1}]
}
const WEAPON_SLOTS = {
	"Rifle_A": "Primary", "Rifle_B": "Primary", "SMG": "Primary", "Shotgun": "Primary",
	"Pistol_A": "Secondary", "Pistol_B": "Secondary",
	"Knife": "Melee", "Axe": "Melee", "WoodenBat_Barbed": "Melee", "WoodenBat_Saw": "Melee",
	"Spear": "Melee", "Guitar": "Melee"
}

var items = {}
var owned = {}
var mags = {}   # rounds left in each gun's magazine while it is put away

func _ready():
	reset()

func reset():
	items = {"ammo_pistol": 45, "scrap": 2, "gunpowder": 2, "oil": 1, "empty_can": 1}
	owned = {"Pistol_A": true, "Knife": true}
	mags = {}

func count(id):
	return items.get(id, 0)

func add(id, n = 1):
	items[id] = max(0, count(id) + n)
	emit_signal("changed")

func take(id, n = 1):
	var got = int(min(n, count(id)))
	add(id, -got)
	return got

func can_craft(id):
	if id == "nvg" and count("nvg") > 0:
		return false
	for k in RECIPES[id][1]:
		if count(k) < RECIPES[id][1][k]:
			return false
	return true

func craft(id):
	if not can_craft(id):
		return false
	for k in RECIPES[id][1]:
		add(k, -RECIPES[id][1][k])
	add(id, RECIPES[id][0])
	Sfx.play("craft")
	return true

func pretty(id):
	return NAMES.get(id, id.replace("_", " "))

func icon(id):
	return load("res://assets/icons/%s.png" % id)
