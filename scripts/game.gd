extends Node
## Money, upgrades, pouch, tuning and saving. Change prices and ore values here.

signal changed
signal toast(text: String)

const SAVE := "user://molehaul.json"

const ITEMS: Dictionary = {
	"pebble": {"name": "Pebble", "value": 2, "color": Color(0.70, 0.66, 0.60)},
	"smooth": {"name": "Smooth stone", "value": 4, "color": Color(0.45, 0.62, 0.66)},
	"geode": {"name": "Geode", "value": 10, "color": Color(0.95, 0.60, 0.75)},
	"copper": {"name": "Copper", "value": 6, "color": Color(1.0, 0.48, 0.28)},
	"amber": {"name": "Amber", "value": 12, "color": Color(1.0, 0.70, 0.15)},
	"frost": {"name": "Frostquartz", "value": 28, "color": Color(0.45, 0.80, 1.0)},
	"opal": {"name": "Mint opal", "value": 60, "color": Color(0.50, 1.0, 0.70)},
	"star": {"name": "Starheart", "value": 150, "color": Color(1.0, 0.50, 0.88)},
}
## hp = how much damage it takes, tier = pickaxe level it needs
const ORES: Dictionary = {
	"copper": {"hp": 3.0, "tier": 1}, "amber": {"hp": 4.0, "tier": 1},
	"frost": {"hp": 6.0, "tier": 2}, "opal": {"hp": 9.0, "tier": 2},
	"star": {"hp": 14.0, "tier": 3},
}
const PICKS: Array = [
	{"name": "No pickaxe", "damage": 0.0, "cost": 0},
	{"name": "Stone pickaxe", "damage": 1.0, "cost": 25},
	{"name": "Iron pickaxe", "damage": 2.0, "cost": 350},
	{"name": "Crystal pickaxe", "damage": 3.5, "cost": 1800},
]
const POUCHES: Array = [
	{"name": "Pocket", "slots": 5, "cost": 0}, {"name": "Small pouch", "slots": 10, "cost": 60},
	{"name": "Big pouch", "slots": 20, "cost": 300}, {"name": "Huge pouch", "slots": 40, "cost": 1200},
]
const LAMPS: Array = [{"name": "Headlamp", "cost": 0}, {"name": "Bright headlamp", "cost": 150}]
const SPRINGS: Array = [{"name": "Paws", "cost": 0}, {"name": "Spring paws", "cost": 500}]

## Movement feel. These are the starting values; the board in camp changes them in-game.
## snap = how early a paw lets go once your push slows down (higher = sooner).
const TUNE_DEFAULT: Dictionary = {"jump": 1.15, "max_speed": 10.0, "snap": 0.55, "gravity": 8.5, "arm": 1.0, "turn": 0.0}
const TUNE_LIMITS: Dictionary = {
	"jump": [0.8, 2.5, 0.1], "max_speed": [4.0, 18.0, 1.0], "snap": [0.2, 0.9, 0.05],
	"gravity": [4.0, 14.0, 0.5], "arm": [0.8, 1.5, 0.1], "turn": [0.0, 1.0, 1.0],
}

var coins: int = 0
var levels: Dictionary = {"pick": 0, "pouch": 0, "lamp": 0, "spring": 0}
var pouch: Array[String] = []
var tune: Dictionary = TUNE_DEFAULT.duplicate()
var saving: bool = true


func _ready() -> void:
	load_game()


func table(kind: String) -> Array:
	match kind:
		"pick": return PICKS
		"pouch": return POUCHES
		"lamp": return LAMPS
	return SPRINGS


func level(kind: String) -> int:
	return int(levels[kind])


func slots() -> int:
	return int(POUCHES[level("pouch")]["slots"])


func value_of(id: String) -> int:
	return int(ITEMS[id]["value"])


func pouch_value() -> int:
	var total: int = 0
	for id: String in pouch:
		total += value_of(id)
	return total


func pocket(id: String) -> bool:
	if pouch.size() >= slots():
		toast.emit("Pouch is full")
		return false
	pouch.append(id)
	_done()
	return true


func sell_one(id: String) -> void:
	coins += value_of(id)
	_done()


func sell_all() -> int:
	var total: int = pouch_value()
	coins += total
	pouch.clear()
	_done()
	return total


func next_upgrade(kind: String) -> Dictionary:
	var list: Array = table(kind)
	var n: int = level(kind) + 1
	if n >= list.size():
		return {}
	return list[n]


func buy(kind: String) -> bool:
	var up: Dictionary = next_upgrade(kind)
	if up.is_empty() or coins < int(up["cost"]):
		return false
	coins -= int(up["cost"])
	levels[kind] = level(kind) + 1
	_done()
	return true


func nudge(key: String, dir: float) -> void:
	var lim: Array = TUNE_LIMITS[key]
	tune[key] = clampf(snappedf(float(tune[key]) + dir * float(lim[2]), 0.01), float(lim[0]), float(lim[1]))
	_done()


func reset_tune() -> void:
	tune = TUNE_DEFAULT.duplicate()
	_done()


func t(key: String) -> float:
	return float(tune[key])


func _done() -> void:
	changed.emit()
	save_game()


func save_game() -> void:
	if not saving:
		return
	var f: FileAccess = FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"coins": coins, "levels": levels, "pouch": pouch, "tune2": tune}))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not d is Dictionary:
		return
	var data: Dictionary = d
	coins = maxi(0, int(data.get("coins", 0)))
	var lv: Dictionary = data.get("levels", {})
	for k: String in levels.keys():
		levels[k] = clampi(int(lv.get(k, 0)), 0, table(k).size() - 1)
	var tn: Dictionary = data.get("tune2", {})
	for k: String in TUNE_DEFAULT.keys():
		var lim: Array = TUNE_LIMITS[k]
		tune[k] = clampf(float(tn.get(k, TUNE_DEFAULT[k])), float(lim[0]), float(lim[1]))
	pouch.clear()
	for id: Variant in data.get("pouch", []):
		if ITEMS.has(str(id)):
			pouch.append(str(id))
