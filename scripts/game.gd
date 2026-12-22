extends Node
## Money, levels, what you own, tuning and saving. Change prices, values and what the shop sells here.

signal changed
signal sold(id: String, value: int)
signal bought(id: String)
signal leveled(level: int)
signal restarted

const SAVE := "user://molehaul.json"

## Loose things. Ores also come small ("copper_s") and big ("copper_b").
const ITEMS: Dictionary = {
	"pebble": {"name": "Pebble", "value": 2, "color": Color(0.72, 0.66, 0.58)},
	"smooth": {"name": "River stone", "value": 4, "color": Color(0.42, 0.62, 0.68)},
	"geode": {"name": "Geode", "value": 12, "color": Color(0.95, 0.60, 0.78)},
	"copper": {"name": "Copper", "value": 6, "color": Color(0.92, 0.52, 0.28)},
	"iron": {"name": "Iron", "value": 9, "color": Color(0.55, 0.62, 0.76)},
	"amber": {"name": "Amber", "value": 12, "color": Color(1.0, 0.62, 0.18)},
	"gold": {"name": "Gold", "value": 24, "color": Color(1.0, 0.78, 0.18)},
	"frost": {"name": "Frostquartz", "value": 30, "color": Color(0.25, 0.78, 0.98)},
	"opal": {"name": "Mint opal", "value": 60, "color": Color(0.36, 0.86, 0.42)},
	"ruby": {"name": "Ruby", "value": 95, "color": Color(0.95, 0.28, 0.24)},
	"star": {"name": "Starheart", "value": 150, "color": Color(0.55, 0.28, 0.95)},
	"moon": {"name": "Moonstone", "value": 230, "color": Color(0.95, 0.91, 1.0)},
}
const SIZE: Dictionary = {"s": 0.5, "b": 1.8}   ## small and big pieces, compared with a normal one
## hp = hits from a stone pickaxe, tier = how good a pickaxe it needs, sound = what it sounds like
const ORES: Dictionary = {
	"copper": {"hp": 5.0, "tier": 1, "sound": "hit_rock"}, "iron": {"hp": 6.0, "tier": 1, "sound": "hit_metal"},
	"amber": {"hp": 5.0, "tier": 1, "sound": "hit_wood"}, "gold": {"hp": 9.0, "tier": 2, "sound": "hit_metal"},
	"frost": {"hp": 9.0, "tier": 2, "sound": "hit_glass"}, "opal": {"hp": 14.0, "tier": 3, "sound": "hit_glass"},
	"ruby": {"hp": 16.0, "tier": 3, "sound": "hit_glass"}, "star": {"hp": 22.0, "tier": 4, "sound": "hit_glass"},
	"moon": {"hp": 26.0, "tier": 4, "sound": "hit_glass"},
}
## Everything the shop sells. kind "up" is bought once; the rest are real things you can buy as often as you like.
const GOODS: Dictionary = {
	"pick1": {"name": "Stone pickaxe", "cost": 25, "info": "copper, iron, amber", "kind": "pick", "model": "pick_1", "damage": 1.0, "tier": 1},
	"pick2": {"name": "Iron pickaxe", "cost": 300, "info": "gold, frostquartz", "kind": "pick", "model": "pick_2", "damage": 1.7, "tier": 2},
	"pick3": {"name": "Crystal pickaxe", "cost": 500, "info": "opal, ruby", "kind": "pick", "model": "pick_3", "damage": 2.8, "tier": 3},
	"pick4": {"name": "Starheart pickaxe", "cost": 1200, "info": "breaks everything", "kind": "pick", "model": "pick_4", "damage": 4.6, "tier": 4},
	"bag1": {"name": "Backpack", "cost": 40, "info": "holds 40", "kind": "bag", "model": "bag_1", "slots": 40},
	"bag2": {"name": "Big backpack", "cost": 200, "info": "holds 80", "kind": "bag", "model": "bag_2", "slots": 80},
	"bag3": {"name": "Expedition pack", "cost": 450, "info": "holds 150", "kind": "bag", "model": "bag_3", "slots": 150},
	"bag4": {"name": "Mole hauler", "cost": 1000, "info": "holds 300", "kind": "bag", "model": "bag_4", "slots": 300},
	"boom1": {"name": "Dynamite", "cost": 40, "info": "trigger lights it. RUN!", "kind": "boom", "model": "dynamite", "reach": 3.4},
	"boom2": {"name": "Big boom", "cost": 150, "info": "clears a whole room", "kind": "boom", "model": "dynamite", "reach": 7.0, "size": 1.6},
	"hook": {"name": "Hookshot", "cost": 800, "info": "trigger pulls you there", "kind": "hook", "model": "hook"},
	"drill": {"name": "Rock drill", "cost": 2500, "info": "hold trigger, melts ore", "kind": "drill", "model": "drill", "damage": 0.75, "tier": 4},
	"lamp1": {"name": "Bright headlamp", "cost": 100, "info": "light reaches further", "kind": "up", "up": "lamp", "step": 1, "model": "lantern"},
	"lamp2": {"name": "Sun lamp", "cost": 500, "info": "lights up whole caves", "kind": "up", "up": "lamp", "step": 2, "model": "lamp_gem"},
	"claws": {"name": "Climbing claws", "cost": 150, "info": "fling further off walls", "kind": "up", "up": "claws", "step": 1, "model": "clawset"},
	"spring1": {"name": "Spring paws", "cost": 250, "info": "stronger pushes", "kind": "up", "up": "spring", "step": 1, "model": "springs"},
	"spring2": {"name": "Rocket paws", "cost": 900, "info": "even stronger pushes", "kind": "up", "up": "spring", "step": 2, "model": "springs"},
	"magnet1": {"name": "Nugget magnet", "cost": 300, "info": "ore flies into your bag", "kind": "up", "up": "magnet", "step": 1, "model": "magnet"},
	"magnet2": {"name": "Mega magnet", "cost": 700, "info": "pulls from further away", "kind": "up", "up": "magnet", "step": 2, "model": "magnet"},
	"glider": {"name": "Leaf glider", "cost": 400, "info": "in the air: both grips, arms wide", "kind": "up", "up": "glider", "step": 1, "model": "leaf"},
	"statue": {"name": "Golden mole", "cost": 10000, "info": "just to show off", "kind": "up", "up": "statue", "step": 1, "model": "statue"},
}
## The tabs of the shop: the level you need, and what it unlocks.
const SHOP: Array = [
	[1, ["pick1", "pick2", "bag1"]], [3, ["lamp1", "claws", "bag2"]], [5, ["spring1", "magnet1", "boom1"]],
	[8, ["pick3", "glider", "bag3"]], [12, ["hook", "lamp2", "magnet2"]], [16, ["pick4", "spring2", "bag4"]], [20, ["drill", "boom2", "statue"]],
]
const PICKS: Array[String] = ["", "pick1", "pick2", "pick3", "pick4"]

## Movement feel. These are the starting values; the board in camp changes them in-game.
## snap = how early a paw lets go once your push slows down. keep = speed carried from push to push.
const TUNE_DEFAULT: Dictionary = {"jump": 1.15, "push": 1.0, "max_speed": 10.0, "gravity": 8.5, "air": 0.35,
	"arm": 1.0, "friction": 4.0, "keep": 0.35, "snap": 0.55, "turn": 0.0}
const TUNE_LIMITS: Dictionary = {
	"jump": [0.8, 2.5, 0.1], "push": [0.6, 1.6, 0.1], "max_speed": [4.0, 18.0, 1.0], "gravity": [4.0, 14.0, 0.5], "air": [0.0, 1.0, 0.05],
	"arm": [0.8, 1.5, 0.1], "friction": [0.5, 10.0, 0.5], "keep": [0.0, 0.8, 0.05], "snap": [0.2, 0.9, 0.05], "turn": [0.0, 1.0, 1.0],
}
## The board in camp only shows these, in five steps each.
const FEEL: Dictionary = {
	"jump": {"jump": [0.9, 1.0, 1.15, 1.35, 1.6]}, "gravity": {"gravity": [6.0, 7.0, 8.5, 10.0, 12.0]},
	"speed": {"max_speed": [7.0, 8.5, 10.0, 12.0, 15.0], "push": [0.90, 0.95, 1.0, 1.06, 1.12]},
}
const UPS: Dictionary = {"lamp": 0, "spring": 0, "claws": 0, "magnet": 0, "glider": 0, "statue": 0}

var coins: int = 0
var level: int = 1
var ups: Dictionary = UPS.duplicate()
var tune: Dictionary = TUNE_DEFAULT.duplicate()
var saving: bool = true
var gear_saved: Array = []   ## what the world has to put back when the game starts
var worn: Gear = null        ## the backpack on your back
var _dirty: float = -1.0


func _ready() -> void:
	fresh()
	load_game()


func fresh() -> void:
	coins = 0
	level = 1
	ups = UPS.duplicate()
	gear_saved = [{"k": "bag1", "s": "back"}]


# --- what things are worth ------------------------------------------------

func base_id(id: String) -> String:
	return id.trim_suffix("_s").trim_suffix("_b")


func name_of(id: String) -> String:
	var n: String = ITEMS[base_id(id)]["name"]
	return "Small " + n.to_lower() if id.ends_with("_s") else ("Big " + n.to_lower() if id.ends_with("_b") else n)


func color_of(id: String) -> Color:
	return ITEMS[base_id(id)]["color"]


func value_of(id: String) -> int:
	var k: float = float(SIZE["s"]) if id.ends_with("_s") else (float(SIZE["b"]) if id.ends_with("_b") else 1.0)
	return maxi(1, roundi(float(ITEMS[base_id(id)]["value"]) * k))


func has_item(id: String) -> bool:
	return ITEMS.has(base_id(id))


# --- levels and the shop --------------------------------------------------

func up(kind: String) -> int:
	return int(ups[kind])


func spring() -> float:
	return [1.0, 1.15, 1.3][up("spring")]


func level_cost(from: int = -1) -> int:
	var l: float = float(level if from < 0 else from)
	return int(roundf(30.0 * pow(l, 1.5) / 5.0)) * 5


func needs(id: String) -> int:
	for tab: Array in SHOP:
		if (tab[1] as Array).has(id):
			return int(tab[0])
	return 1


func owned(id: String) -> bool:
	return GOODS[id]["kind"] == "up" and up(GOODS[id]["up"]) >= int(GOODS[id]["step"])


## How good your best pickaxe is, wherever it lies.
func best_tier() -> int:
	var best: int = 0
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if (n as Gear).kind == "pick":
			best = maxi(best, int((n as Gear).info["tier"]))
	return best


func can_buy(id: String) -> bool:
	return level >= needs(id) and coins >= int(GOODS[id]["cost"]) and not owned(id)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	coins -= int(GOODS[id]["cost"])
	if GOODS[id]["kind"] == "up":
		ups[GOODS[id]["up"]] = maxi(up(GOODS[id]["up"]), int(GOODS[id]["step"]))
	bought.emit(id)
	done()
	return true


func level_up() -> bool:
	if coins < level_cost():
		return false
	coins -= level_cost()
	level += 1
	leveled.emit(level)
	done()
	return true


func sell_one(id: String, count: int = 1) -> void:
	coins += value_of(id) * count
	sold.emit(id, value_of(id) * count)
	done()


## Starts over: no money, level 1, only the starter backpack. Your movement settings stay.
func restart() -> void:
	fresh()
	restarted.emit()
	done()


# --- movement tuning ------------------------------------------------------

func nudge(key: String, dir: float) -> void:
	var lim: Array = TUNE_LIMITS[key]
	tune[key] = clampf(snappedf(float(tune[key]) + dir * float(lim[2]), 0.01), float(lim[0]), float(lim[1]))
	done()


## Which of the five steps a setting is on.
func feel(what: String) -> int:
	var key: String = (FEEL[what] as Dictionary).keys()[0]
	var steps: Array = FEEL[what][key]
	var best: int = 0
	for i: int in 5:
		if absf(float(steps[i]) - t(key)) < absf(float(steps[best]) - t(key)):
			best = i
	return best


func set_feel(what: String, step: int) -> void:
	step = clampi(step, 0, 4)
	for key: String in (FEEL[what] as Dictionary).keys():
		tune[key] = float(FEEL[what][key][step])
	done()


func reset_tune() -> void:
	tune = TUNE_DEFAULT.duplicate()
	done()


func t(key: String) -> float:
	return float(tune[key])


# --- saving ---------------------------------------------------------------

func done() -> void:
	changed.emit()
	dirty()


func dirty() -> void:
	if _dirty < 0.0:
		_dirty = 0.8   # save shortly after, not once per ore


func _process(dt: float) -> void:
	if _dirty > 0.0:
		_dirty -= dt
		if _dirty <= 0.0:
			_dirty = -1.0
			save_game()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_inside_tree() and not get_tree().get_nodes_in_group("gear").is_empty():
		_dirty = -1.0
		save_game()


func to_dict() -> Dictionary:
	var g: Array = []
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if not n.is_queued_for_deletion():
			g.append((n as Gear).to_dict())
	return {"v": 2, "coins": coins, "level": level, "ups": ups, "gear": g, "tune2": tune}


func save_game() -> void:
	if not saving:
		return
	var f: FileAccess = FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(to_dict()))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if d is Dictionary:
		from_dict(d)


func from_dict(d: Dictionary) -> void:
	coins = maxi(0, int(d.get("coins", 0)))
	var tn: Dictionary = d.get("tune2", {})
	for k: String in TUNE_DEFAULT.keys():
		var lim: Array = TUNE_LIMITS[k]
		tune[k] = clampf(float(tn.get(k, TUNE_DEFAULT[k])), float(lim[0]), float(lim[1]))
	if int(d.get("v", 1)) < 2:
		_from_old(d)
		return
	level = clampi(int(d.get("level", 1)), 1, 999)
	var u: Dictionary = d.get("ups", {})
	for k: String in UPS.keys():
		ups[k] = clampi(int(u.get(k, 0)), 0, 2)
	gear_saved = []
	for g: Variant in d.get("gear", []):
		if g is Dictionary and GOODS.has(str((g as Dictionary).get("k", ""))):
			gear_saved.append(g)


## Saves from version 0.5 and older: turn the old upgrades into real things and give a fair level.
func _from_old(d: Dictionary) -> void:
	var lv: Dictionary = d.get("levels", {})
	gear_saved = []
	var stuff: Dictionary = {}
	for id: Variant in d.get("pouch", []):
		if has_item(str(id)):
			stuff[str(id)] = int(stuff.get(str(id), 0)) + 1
	var bag: int = clampi(int(lv.get("pouch", 0)), 1, 4)
	gear_saved.append({"k": "bag%d" % bag, "s": "back", "in": stuff})
	var best: int = clampi(int(lv.get("pick", 0)), 0, 4)
	level = needs("bag%d" % bag)
	if best > 0:
		gear_saved.append({"k": PICKS[best], "s": "belt1"})
		level = maxi(level, needs(PICKS[best]))
	for k: String in ["lamp", "spring", "claws", "magnet", "glider"]:
		ups[k] = clampi(int(lv.get(k, 0)), 0, 2 if k in ["lamp", "spring", "magnet"] else 1)
		for id: String in GOODS.keys():
			if GOODS[id].get("up", "") == k and int(GOODS[id]["step"]) <= int(ups[k]):
				level = maxi(level, needs(id))
