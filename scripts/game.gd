extends Node
## Money, upgrades, pouch, tuning and saving. Change prices and ore values here.

signal changed
signal sold(id: String, value: int)
signal bought(kind: String)

const SAVE := "user://molehaul.json"

const ITEMS: Dictionary = {
	"pebble": {"name": "Pebble", "value": 2, "color": Color(0.72, 0.66, 0.58)},
	"smooth": {"name": "River stone", "value": 4, "color": Color(0.42, 0.62, 0.68)},
	"geode": {"name": "Geode", "value": 10, "color": Color(0.95, 0.60, 0.78)},
	"copper": {"name": "Copper", "value": 6, "color": Color(0.96, 0.48, 0.28)},
	"iron": {"name": "Iron", "value": 10, "color": Color(0.52, 0.56, 0.66)},
	"amber": {"name": "Amber", "value": 14, "color": Color(1.0, 0.62, 0.12)},
	"gold": {"name": "Gold", "value": 26, "color": Color(1.0, 0.80, 0.26)},
	"frost": {"name": "Frostquartz", "value": 32, "color": Color(0.45, 0.80, 1.0)},
	"opal": {"name": "Mint opal", "value": 70, "color": Color(0.48, 1.0, 0.72)},
	"star": {"name": "Starheart", "value": 160, "color": Color(1.0, 0.50, 0.88)},
}
## hp = how much damage it takes, tier = pickaxe level it needs, sound = what it sounds like
const ORES: Dictionary = {
	"copper": {"hp": 3.0, "tier": 1, "sound": "chip"}, "iron": {"hp": 4.0, "tier": 1, "sound": "chip_metal"},
	"amber": {"hp": 4.0, "tier": 1, "sound": "chip_soft"}, "gold": {"hp": 6.0, "tier": 2, "sound": "chip_metal"},
	"frost": {"hp": 6.0, "tier": 2, "sound": "chip_crystal"}, "opal": {"hp": 11.0, "tier": 3, "sound": "chip_crystal"},
	"star": {"hp": 18.0, "tier": 4, "sound": "chip_crystal"},
}
const PICKS: Array = [
	{"name": "No pickaxe", "damage": 0.0, "cost": 0},
	{"name": "Stone pickaxe", "damage": 1.0, "cost": 25, "info": "copper, iron, amber"},
	{"name": "Iron pickaxe", "damage": 2.0, "cost": 350, "info": "also gold, frostquartz"},
	{"name": "Crystal pickaxe", "damage": 3.5, "cost": 1800, "info": "also mint opal"},
	{"name": "Starheart pickaxe", "damage": 5.5, "cost": 5200, "info": "breaks everything"},
]
const POUCHES: Array = [
	{"name": "Pocket", "slots": 5, "cost": 0}, {"name": "Small pouch", "slots": 10, "cost": 60, "info": "holds 10"},
	{"name": "Big pouch", "slots": 20, "cost": 300, "info": "holds 20"}, {"name": "Huge pouch", "slots": 40, "cost": 1200, "info": "holds 40"},
	{"name": "Mole hauler", "slots": 80, "cost": 4000, "info": "holds 80"},
]
const LAMPS: Array = [{"name": "Headlamp", "cost": 0}, {"name": "Bright headlamp", "cost": 150, "info": "light reaches further"},
	{"name": "Sun lamp", "cost": 900, "info": "lights up whole caves"}]
const SPRINGS: Array = [{"name": "Paws", "cost": 0}, {"name": "Spring paws", "cost": 500, "info": "stronger pushes"},
	{"name": "Rocket paws", "cost": 2600, "info": "even stronger pushes"}]
const CLAWS: Array = [{"name": "Bare claws", "cost": 0}, {"name": "Climbing claws", "cost": 400, "info": "fling further off walls"}]
const MAGNETS: Array = [{"name": "No magnet", "cost": 0}, {"name": "Nugget magnet", "cost": 700, "info": "ore flies to your pouch"},
	{"name": "Mega magnet", "cost": 2200, "info": "pulls from further away"}]
const GLIDERS: Array = [{"name": "No glider", "cost": 0}, {"name": "Leaf glider", "cost": 1500, "info": "in the air: both grips, arms wide"}]

## Movement feel. These are the starting values; the board in camp changes them in-game.
## snap = how early a paw lets go once your push slows down. keep = speed carried from push to push.
const TUNE_DEFAULT: Dictionary = {"jump": 1.15, "push": 1.0, "max_speed": 10.0, "gravity": 8.5, "air": 0.35,
	"arm": 1.0, "friction": 4.0, "keep": 0.35, "snap": 0.55, "turn": 0.0}
const TUNE_LIMITS: Dictionary = {
	"jump": [0.8, 2.5, 0.1], "push": [0.6, 1.6, 0.1], "max_speed": [4.0, 18.0, 1.0], "gravity": [4.0, 14.0, 0.5], "air": [0.0, 1.0, 0.05],
	"arm": [0.8, 1.5, 0.1], "friction": [0.5, 10.0, 0.5], "keep": [0.0, 0.8, 0.05], "snap": [0.2, 0.9, 0.05], "turn": [0.0, 1.0, 1.0],
}

var coins: int = 0
var levels: Dictionary = {"pick": 0, "pouch": 0, "lamp": 0, "spring": 0, "claws": 0, "magnet": 0, "glider": 0}
var pouch: Array[String] = []
var tune: Dictionary = TUNE_DEFAULT.duplicate()
var saving: bool = true
var _dirty: float = -1.0


func _ready() -> void:
	load_game()


func table(kind: String) -> Array:
	match kind:
		"pick": return PICKS
		"pouch": return POUCHES
		"lamp": return LAMPS
		"claws": return CLAWS
		"magnet": return MAGNETS
		"glider": return GLIDERS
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


func spring() -> float:
	return [1.0, 1.15, 1.3][level("spring")]


func is_full() -> bool:
	return pouch.size() >= slots()


func pocket(id: String) -> bool:
	if is_full():
		return false
	pouch.append(id)
	_done()
	return true


## Takes the top piece out of the pouch, for tipping it out.
func unpocket() -> String:
	if pouch.is_empty():
		return ""
	var id: String = pouch.pop_back()
	_done()
	return id


func sell_one(id: String) -> void:
	coins += value_of(id)
	sold.emit(id, value_of(id))
	_done()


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
	bought.emit(kind)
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
	if _dirty < 0.0:
		_dirty = 0.6   # save shortly after, not once per ore


func _process(dt: float) -> void:
	if _dirty > 0.0:
		_dirty -= dt
		if _dirty <= 0.0:
			_dirty = -1.0
			save_game()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT] and _dirty > 0.0:
		_dirty = -1.0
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
