class_name Ships
## The ships you can fly, and the hulls of the big enemies, as data.
##
## To add one: draw the rooms in `rows` (one letter = one room, space = no floor), nose to the right for ours, to the left for theirs.
## `doors`: [x, y, "r"] opens the wall between that tile and the one to its right, "d" the one below it.
## `stations`: helm, control, patch (the workshop), battery (away from control), lock (the airlock, with open space in front of it) and one per mount (w0, w1, ...), more than one tile apart. `test/data_test.gd` checks all of this.
## `more`: mounts that can be bought at a trader, each with its own station (`at`). Between two of them comes a bay (`GROW`, `next_part`).
## `mounts`: size, the direction the gun looks (degrees, 0 = right, 90 = down) and how far it turns to each side.
## `speed` is a factor, `shield` the width of the shield in degrees, `sides` how many there are (2: front and back, together twice as strong),
## `mends` seconds in which the hull mends one point by itself (0 = never), `aux` the number of module slots. `fins` are only for the look.
## Keep them compact: the whole ship has to leave room on the screen for what is coming.

## What a trader takes for one more slot, about three times an item, and the power that comes with it.
const GROW := {"price": 90, "power": 2}

const OURS := {
	"wren": {
		"name": "Wren", "tint": "#5f86b8", "line": "The fast one. One gun up, one gun down, one corridor between everything.",
		"hull": 30, "speed": 1.3, "shield": 110, "sides": 1, "mends": 0.0, "power": 6, "aux": 2,
		"mounts": [{"size": "light", "face": -90, "arc": 115}, {"size": "heavy", "face": 90, "arc": 115}],
		"more": [{"size": "light", "face": 180, "arc": 95, "at": [1, 2]}, {"size": "heavy", "face": 0, "arc": 95, "at": [6, 3]}],
		"fit": {"w0": "pulse", "w1": "breaker"},
		"rows": [
			"  UUUU  ",
			"  UUUU  ",
			"KKCCCCHH",
			"KKCCCCHH",
			"  SSDD  ",
			"  SSDD  "],
		"rooms": {"U": "Upper gun", "K": "Workshop", "C": "Corridor", "H": "Helm", "S": "Control", "D": "Lower gun"},
		"doors": [[3, 1, "d"], [4, 1, "d"], [1, 2, "r"], [5, 2, "r"], [3, 3, "d"], [4, 3, "d"]],
		"stations": {"helm": [7, 2], "control": [2, 5], "patch": [0, 3], "w0": [3, 0], "w1": [5, 5], "battery": [4, 4], "lock": [5, 0]},
		"fins": [[[0.8, 2.1], [0.2, 0.7], [2.2, 0.8]], [[0.8, 3.9], [0.2, 5.3], [2.2, 5.2]], [[7.8, 2.1], [9.0, 3], [7.8, 3.9]]],
	},
	"anvil": {
		"name": "Anvil", "tint": "#b57b45", "line": "A gunship with three turrets and thick walls. Slow, with a small shield, but its hull mends itself bit by bit.",
		"hull": 38, "speed": 0.75, "shield": 85, "sides": 1, "mends": 9.0, "power": 8, "aux": 1,
		"mounts": [{"size": "heavy", "face": -90, "arc": 95}, {"size": "heavy", "face": 90, "arc": 95}, {"size": "light", "face": 180, "arc": 95}],
		"more": [{"size": "light", "face": 0, "arc": 95, "at": [7, 4]}, {"size": "heavy", "face": -45, "arc": 95, "at": [6, 1]}],
		"fit": {"w0": "mortar", "w1": "breaker", "w2": "pulse"},
		"rows": [
			"  UUUUU  ",
			"AAUUUUUHH",
			"AAKKSSSHH",
			"AAKKSSSHH",
			"AADDDDDHH",
			"  DDDDD  "],
		"rooms": {"U": "Upper gun", "A": "Tail gun", "K": "Workshop", "S": "Control", "H": "Helm", "D": "Lower gun"},
		"doors": [[1, 1, "r"], [6, 1, "r"], [3, 1, "d"], [1, 3, "r"], [3, 2, "r"], [6, 3, "r"], [5, 3, "d"], [1, 4, "r"], [6, 4, "r"]],
		"stations": {"helm": [8, 2], "control": [5, 2], "patch": [2, 3], "w0": [4, 0], "w1": [4, 5], "w2": [0, 2], "battery": [2, 0], "lock": [6, 5]},
		"fins": [[[0.6, 1.4], [0.2, -0.2], [2.4, 0.2]], [[0.6, 4.6], [0.2, 6.2], [2.4, 5.8]], [[8.8, 1.6], [9.7, 3], [8.8, 4.4]]],
	},
	"lantern": {
		"name": "Lantern", "tint": "#5e9a86", "line": "Two shields, front and back, that take twice as much. Its only gun turns all the way round, but the hull is paper.",
		"hull": 24, "speed": 1.0, "shield": 110, "sides": 2, "mends": 0.0, "power": 7, "aux": 3,
		"mounts": [{"size": "heavy", "face": -90, "arc": 180}],
		"more": [{"size": "light", "face": 90, "arc": 115, "at": [5, 4]}, {"size": "heavy", "face": 180, "arc": 115, "at": [0, 4]}],
		"fit": {"w0": "lance", "a0": "scanner"},
		"rows": [
			"  UUUU  ",
			"SSUUUUHH",
			"SS    HH",
			"SS    HH",
			"SSKKKKHH",
			"  KKKK  "],
		"rooms": {"U": "Gun", "S": "Control", "H": "Helm", "K": "Workshop"},
		"doors": [[1, 1, "r"], [5, 1, "r"], [1, 4, "r"], [5, 4, "r"]],
		"stations": {"helm": [7, 2], "control": [0, 2], "patch": [4, 5], "w0": [3, 0], "battery": [5, 1], "lock": [2, 5]},
		"fins": [[[7.8, 1.9], [8.8, 3], [7.8, 4.1]], [[0.2, 1.4], [0.4, -0.1], [2.2, 0.2]], [[0.2, 4.6], [0.4, 6.1], [2.2, 5.8]]],
	},
}

## Only hulls to look at: what they do is in `Foes`.
const THEIRS := {
	"jackal": {
		"name": "Rust Jackal", "tint": "#a5583f",
		"rows": ["  WWW ", "HHSSEE", "HHSSEE", "  XXX "],
		"rooms": {"W": "Guns", "H": "Bridge", "S": "Shields", "E": "Engines", "X": "Loot"},
		"fins": [[[0.1, 1.2], [-1.2, 2], [0.1, 2.8]], [[4, 0.2], [6.4, -0.6], [5.6, 1.2]]],
	},
	"moth": {
		"name": "Cinder Moth", "tint": "#8d4a6b",
		"rows": ["WWW  VV", "WWSEEVV", " HHEE  ", " HHEE  ", "WWSEEVV", "WWW  VV"],
		"rooms": {"W": "Left wing", "V": "Right wing", "H": "Bridge", "S": "Vents", "E": "Engines"},
		"fins": [[[1.2, 2.4], [-0.6, 3], [1.2, 3.6]]],
	},
	"warden": {
		"name": "Warden of the Gate", "tint": "#4d5f8f",
		"rows": ["WWWSSEE", "WWWSSEE", "HHCCCEE", "HHCCCEE", "VVVKKEE", "VVVKKEE"],
		"rooms": {"W": "Upper battery", "V": "Resonator", "S": "Shields", "H": "Bridge", "C": "Hall", "K": "Vault", "E": "Engines"},
		"fins": [[[0.1, 1.6], [-1.4, 3], [0.1, 4.4]], [[3, 0.2], [5.4, -0.9], [6.4, 0.2]], [[3, 5.8], [5.4, 6.9], [6.4, 5.8]]],
	},
}


## `grown`: how many parts have been built onto it.
static func get_ship(id: String, grown := 0) -> Dictionary:
	if not OURS.has(id):
		return THEIRS[id]
	if grown == 0:
		return OURS[id]
	var out: Dictionary = OURS[id].duplicate(true)
	for i in ceili(grown / 2.0):
		out.stations["w%d" % out.mounts.size()] = out.more[i].at
		out.mounts.append(out.more[i])
	out.aux += grown / 2
	out.power += grown * int(GROW.power)
	return out


## The next slot that can be built on: a gun, a bay, a gun, ... "" when the ship is full.
static func next_part(id: String, grown: int) -> String:
	if grown >= OURS[id].more.size() * 2:
		return ""
	return "bay" if grown % 2 else "gun"


static func slots(data: Dictionary) -> Array:
	return range(data.mounts.size()).map(func(i: int) -> String: return "w%d" % i) + range(data.aux).map(func(i: int) -> String: return "a%d" % i)
