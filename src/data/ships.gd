class_name Ships
## The ships you can fly and the ships you meet, as data.
##
## To add one: draw the rooms in `rows` (one letter = one room, space = no floor), nose to the right for ours, to the left for theirs.
## `doors`: [x, y, "r"] opens the wall between that tile and the one to its right, "d" the one below it.
## Ours need every station of `Ships.STATIONS_NEEDED`; weapon mounts are w0.. (one per entry of `mounts`), aux slots a0.. (`aux` of them).
## Keep stations more than one tile apart, or the action button flickers between them. `test/data_test.gd` checks all of this.
## `fins` are extra hull pieces (polygons in tiles), only for the look.

const STATIONS_NEEDED := ["helm", "engine", "reactor", "shields", "gunnery", "shell", "foam", "patch", "v0", "v1"]

const OURS := {
	"wren": {
		"name": "Wren", "tint": "#5f86b8", "line": "A courier with one long corridor. Forgiving, and everything is close to something.",
		"hull": 20, "shield": 1, "power": 7, "mounts": ["light", "heavy"], "aux": 2,
		"fit": {"w0": "pulse", "w1": "lance", "a0": "medbay"},
		"rows": [
			"  EEWWWWAA  ",
			"  EEWWWWAA  ",
			"RRCCCCCCCCHH",
			"RRCCCCCCCCHH",
			"  BBSSGGKK  ",
			"  BBSSGGKK  "],
		"rooms": {"E": "Engines", "W": "Weapons", "A": "Bay 1", "R": "Reactor", "C": "Corridor", "H": "Helm", "B": "Bay 2", "S": "Shields", "G": "Gunnery", "K": "Stores"},
		"doors": [[3, 1, "d"], [5, 1, "d"], [8, 1, "d"], [1, 2, "r"], [9, 2, "r"], [3, 3, "d"], [4, 3, "d"], [6, 3, "d"], [9, 3, "d"]],
		"stations": {"helm": [11, 2], "v1": [10, 3], "engine": [2, 0], "reactor": [0, 2], "v0": [1, 3], "w0": [5, 0], "w1": [7, 0],
			"shields": [5, 5], "gunnery": [7, 5], "a0": [9, 0], "a1": [2, 5], "shell": [9, 5], "patch": [8, 4], "foam": [7, 2]},
		"fins": [[[1.5, 0.2], [4.5, -1.1], [6, 0.2]], [[1.5, 5.8], [4.5, 7.1], [6, 5.8]], [[11.8, 1.9], [13.2, 3], [11.8, 4.1]]],
	},
	"anvil": {
		"name": "Anvil", "tint": "#b57b45", "line": "A gunship without a corridor. Short ways, three mounts, and every hit strikes something you need.",
		"hull": 24, "shield": 1, "power": 7, "mounts": ["light", "heavy", "heavy"], "aux": 1,
		"fit": {"w0": "breaker", "w1": "mortar", "a0": "sprinkler"},
		"rows": [
			"  WWWWWW  ",
			"  WWWWWW  ",
			"EERRSSGGHH",
			"EERRSSGGHH",
			"EEKKKKBBHH",
			"  KKKKBB  "],
		"rooms": {"W": "Weapons", "E": "Engines", "R": "Reactor", "S": "Shields", "G": "Gunnery", "H": "Helm", "K": "Stores", "B": "Bay 1"},
		"doors": [[3, 1, "d"], [4, 1, "d"], [7, 1, "d"], [1, 3, "r"], [5, 3, "r"], [7, 3, "r"], [2, 3, "d"], [5, 3, "d"], [6, 3, "d"], [5, 5, "r"], [7, 4, "r"], [1, 4, "r"]],
		"stations": {"helm": [9, 2], "v1": [9, 4], "engine": [0, 2], "v0": [0, 4], "reactor": [2, 2], "shields": [5, 2], "gunnery": [7, 2],
			"w0": [2, 0], "w1": [5, 0], "w2": [7, 0], "shell": [3, 5], "patch": [2, 4], "foam": [4, 4], "a0": [7, 5]},
		"fins": [[[0.6, 1.9], [1.6, 0.2], [2.6, 0.4]], [[7.4, -0.1], [10.4, -0.5], [8.2, 1.2]], [[7.4, 6.1], [10.4, 6.5], [8.2, 4.8]]],
	},
	"lantern": {
		"name": "Lantern", "tint": "#5e9a86", "line": "A survey ring around open space. Two shields, three bays, one gun, and two ways to everywhere.",
		"hull": 17, "shield": 2, "power": 8, "mounts": ["heavy"], "aux": 3,
		"fit": {"w0": "lance", "a0": "medbay", "a1": "scanner"},
		"rows": [
			"  AAANNBBB  ",
			"  AAANNBBB  ",
			"EECC    DDHH",
			"EECC    DDHH",
			"  SSSRRWWW  ",
			"  SSSRRWWW  "],
		"rooms": {"A": "Bay 1", "N": "Gunnery", "B": "Bay 2", "E": "Engines", "C": "Aft stores", "D": "Fore stores", "H": "Helm", "S": "Shields", "R": "Reactor", "W": "Weapon"},
		"doors": [[1, 2, "r"], [3, 1, "d"], [4, 1, "r"], [6, 1, "r"], [8, 1, "d"], [9, 2, "r"], [8, 3, "d"], [3, 3, "d"], [4, 4, "r"], [6, 4, "r"]],
		"stations": {"helm": [11, 2], "v1": [10, 3], "engine": [0, 2], "v0": [1, 3], "gunnery": [5, 0], "foam": [2, 3], "patch": [3, 2],
			"shell": [9, 3], "shields": [2, 5], "reactor": [6, 5], "w0": [8, 5], "a0": [2, 0], "a1": [9, 0], "a2": [4, 5]},
		"fins": [[[11.8, 1.9], [12.9, 3], [11.8, 4.1]], [[0.2, 2.2], [0.8, 0.4], [2.4, 0.9]], [[0.2, 3.8], [0.8, 5.6], [2.4, 5.1]]],
	},
}

## `systems` says which room holds what: weapons (all guns with that room), shields, engines (every `dodge[0]` seconds it dodges for `dodge[1]` seconds, all shots then miss), bridge (rate of fire).
## A gun: `every` seconds it fires `shots` of `dmg`; `aim` seconds before that it shows its target. Optional: fire, breach (chances),
## pierce (shield layers it ignores), surge (no shot, it makes our reactor surge).
const THEIRS := {
	"jackal": {
		"name": "Rust Jackal", "line": "A scavenger. It wants your ship in small, sellable pieces.",
		"hull": 12, "shield": 1, "dodge": [16.0, 2.5], "scrap": 22, "tint": "#a5583f",
		"rows": ["  WWW ", "HHSSEE", "HHSSEE", "  XXX "],
		"rooms": {"W": "Guns", "H": "Bridge", "S": "Shields", "E": "Engines", "X": "Loot"},
		"systems": {"W": "weapons", "H": "bridge", "S": "shields", "E": "engines"},
		"guns": [
			{"name": "Scrap gun", "room": "W", "every": 11.0, "aim": 4.0, "shots": 2, "dmg": 1, "fire": 0.15},
			{"name": "Harpoon", "room": "W", "every": 23.0, "aim": 5.5, "shots": 1, "dmg": 2, "pierce": 9, "breach": 0.9}],
		"fins": [[[0.1, 1.2], [-1.2, 2], [0.1, 2.8]], [[4, 0.2], [6.4, -0.6], [5.6, 1.2]]],
	},
	"moth": {
		"name": "Cinder Moth", "line": "Drawn to warm hulls. It has no shields, only embers.",
		"hull": 17, "shield": 0, "dodge": [9.0, 2.8], "scrap": 28, "tint": "#8d4a6b",
		"rows": ["WWW  VV", "WWSEEVV", " HHEE  ", " HHEE  ", "WWSEEVV", "WWW  VV"],
		"rooms": {"W": "Left wing", "V": "Right wing", "H": "Bridge", "S": "Vents", "E": "Engines"},
		"systems": {"W": "weapons", "V": "weapons", "H": "bridge", "E": "engines"},
		"guns": [
			{"name": "Ember", "room": "W", "every": 10.0, "aim": 4.0, "shots": 2, "dmg": 1, "fire": 0.85},
			{"name": "Ash cloud", "room": "V", "every": 15.0, "aim": 4.0, "shots": 3, "dmg": 1, "fire": 0.3}],
		"fins": [[[1.2, 2.4], [-0.6, 3], [1.2, 3.6]]],
	},
	"warden": {
		"name": "Warden of the Gate", "line": "It has guarded the way out for so long that it forgot who was meant to pass.",
		"hull": 26, "shield": 2, "dodge": [21.0, 2.5], "scrap": 60, "tint": "#4d5f8f",
		"rows": ["WWWSSEE", "WWWSSEE", "HHCCCEE", "HHCCCEE", "VVVKKEE", "VVVKKEE"],
		"rooms": {"W": "Upper battery", "V": "Resonator", "S": "Shields", "H": "Bridge", "C": "Hall", "K": "Vault", "E": "Engines"},
		"systems": {"W": "weapons", "V": "weapons", "S": "shields", "H": "bridge", "E": "engines"},
		"guns": [
			{"name": "Broadside", "room": "W", "every": 13.0, "aim": 4.0, "shots": 3, "dmg": 1, "fire": 0.2, "breach": 0.1},
			{"name": "Bolt", "room": "W", "every": 21.0, "aim": 5.0, "shots": 1, "dmg": 3, "pierce": 1, "fire": 0.4},
			{"name": "Resonator", "room": "V", "every": 38.0, "aim": 6.0, "shots": 0, "dmg": 0, "surge": true}],
		"fins": [[[0.1, 1.6], [-1.4, 3], [0.1, 4.4]], [[3, 0.2], [5.4, -0.9], [6.4, 0.2]], [[3, 5.8], [5.4, 6.9], [6.4, 5.8]]],
	},
}


static func get_ship(id: String) -> Dictionary:
	return OURS[id] if OURS.has(id) else THEIRS[id]
