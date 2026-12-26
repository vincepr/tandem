class_name Items
## Everything that fits into a slot: weapons (size light or heavy) and modules.
##
## A weapon: `every` seconds between shots while the button is held, `dmg`, `speed` and `reach` in pixels, `r` size of the shot.
## Optional: `area` (radius of a blast), `ion` (seconds the target is slow and silent), `burn` (seconds of burning),
## `charge` (hold this long, then it fires a beam through everything). `special`: what the third button does, `wait` seconds apart, see `Flight._special`.
## A light mount takes light weapons only, a heavy mount takes both. `power` counts against the ship's reactor.
## What a module does is asked for by id in `Flight` (`has("...")`); `more` says it in numbers. `facts` puts it all into lines for the trader and the slots.

const WEAPONS := {
	"pulse": {"name": "Pulse laser", "size": "light", "power": 1, "price": 20, "every": 0.17, "dmg": 1.0, "speed": 760.0, "reach": 560.0, "r": 5.0,
		"line": "A quick stream of small shots. Good against swarms.",
		"special": {"name": "Rapid fire", "kind": "rapid", "wait": 30.0, "time": 4.0, "pace": 3.0, "say": "Four seconds at three times the speed. It goes on by itself when you leave."}},
	"breaker": {"name": "Breaker", "size": "light", "power": 1, "price": 26, "every": 0.62, "dmg": 4.5, "speed": 560.0, "reach": 620.0, "r": 9.0, "area": 46.0,
		"line": "Slow, heavy shells. Cracks rocks and thick hulls.",
		"special": {"name": "Overload", "kind": "big", "wait": 60.0, "with": {"dmg": 18.0, "area": 150.0, "r": 18.0, "speed": 480.0, "reach": 800.0}, "say": "One huge shell: 18 damage, and most of that to everything around it."}},
	"needle": {"name": "Ion needle", "size": "light", "power": 2, "price": 30, "every": 0.42, "dmg": 1.6, "speed": 900.0, "reach": 640.0, "r": 5.0, "ion": 2.6,
		"line": "What it hits is slow and cannot shoot for a moment.",
		"special": {"name": "Ion ring", "kind": "ring", "wait": 45.0, "n": 18, "with": {"dmg": 2.5, "ion": 5.0}, "say": "18 needles in all directions. What they hit is silent for five seconds."}},
	"mortar": {"name": "Ember mortar", "size": "heavy", "power": 2, "price": 38, "every": 1.05, "dmg": 5.0, "speed": 430.0, "reach": 480.0, "r": 11.0, "area": 105.0, "burn": 3.0,
		"line": "A big blast that sets everything in it alight.",
		"special": {"name": "Barrage", "kind": "rapid", "wait": 75.0, "time": 2.5, "pace": 5.0, "spread": 0.35, "say": "A dozen shells in a wide fan within two and a half seconds."}},
	"lance": {"name": "Twin lance", "size": "heavy", "power": 3, "price": 45, "every": 0.5, "charge": 0.75, "dmg": 13.0, "speed": 0.0, "reach": 680.0, "r": 15.0,
		"line": "Hold to charge. The beam goes through everything in its way.",
		"special": {"name": "Charge attack", "kind": "beam", "wait": 110.0, "time": 1.2, "with": {"dmg": 45.0, "r": 42.0, "reach": 1100.0}, "say": "After a second a very wide beam, 45 damage to all in it."}},
}

const MODULES := {
	"capacitor": {"name": "Capacitor", "power": 2, "price": 36, "line": "The shield is wider, turns faster, and is back twice as fast after charging.", "more": "Shield 30% wider, turns 40% faster, back 2.5 s after charging instead of 5."},
	"chip": {"name": "Autopilot chip", "power": 2, "price": 40, "line": "Stations that somebody has left go on for longer, and work faster.", "more": "Up to 15 s instead of 10, at half speed instead of a third."},
	"drone": {"name": "Repair drone", "power": 1, "price": 30, "line": "Mends broken stations by itself, slowly.", "more": "About 15 s for a station. Helps along while you repair, too."},
	"press": {"name": "Plate press", "power": 1, "price": 24, "line": "Every plate mends one point of hull more, and faster.", "more": "5 hull a plate instead of 4, in 1.2 s instead of 1.7."},
	"thrusters": {"name": "Side thrusters", "power": 1, "price": 26, "line": "The dash is ready again twice as fast.", "more": "Every 2.5 s instead of 5. Nothing hits you during a dash."},
	"loader": {"name": "Loader arm", "power": 2, "price": 34, "line": "All guns fire a quarter faster.", "more": "Counts for every gun aboard, for lances, and for rapid specials."},
	"scanner": {"name": "Long scanner", "power": 1, "price": 20, "line": "Pulls in scrap and plates from further away. Opens other ways in some events.", "more": "Reaches half as far again."},
}


static func is_weapon(id: String) -> bool:
	return WEAPONS.has(id)


static func get_item(id: String) -> Dictionary:
	return WEAPONS[id] if WEAPONS.has(id) else MODULES[id]


## Does the item go into that slot of the ship at all (power aside)?
static func fits(ship: Dictionary, slot: String, id: String) -> bool:
	if slot.begins_with("a"):
		return MODULES.has(id)
	return WEAPONS.has(id) and (WEAPONS[id].size == "light" or ship.mounts[int(slot.substr(1))].size == "heavy")


## Everything there is to know about it, line by line: what and how much, what it does, its numbers, its special.
static func facts(id: String) -> Array:
	var it := get_item(id)
	var out := ["%s, power %d. Costs %d, sells for %d." % [str(it.get("size", "")).capitalize() + " weapon" if it.has("size") else "Module", it.power, it.price, resale(id)], it.line]
	if not it.has("size"):
		return out + [it.more]
	var numbers := "%s damage, %s shots a second, range %d" % [String.num(it.dmg, 1), String.num(1.0 / (it.every + it.get("charge", 0.0)), 1), it.reach]
	if it.has("area"):
		numbers += ", blast %d" % it.area
	if it.has("ion"):
		numbers += ", silences for %s s" % String.num(it.ion, 1)
	if it.has("burn"):
		numbers += ", burns for %d s" % it.burn
	return out + [numbers + ".", "%s (every %d s): %s" % [it.special.name, it.special.wait, it.special.say]]


## What a trader gives for it.
static func resale(id: String) -> int:
	return roundi(get_item(id).price * 2.0 / 3.0)


static func power_used(fit: Dictionary) -> int:
	var sum := 0
	for slot: String in fit:
		sum += int(get_item(fit[slot]).power)
	return sum
