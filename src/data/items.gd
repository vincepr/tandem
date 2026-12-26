class_name Items
## Everything that fits into a slot: weapons (size light or heavy) and modules.
##
## A weapon: `every` seconds between shots while the button is held, `dmg`, `speed` and `reach` in pixels, `r` size of the shot.
## Optional: `area` (radius of a blast), `ion` (seconds the target is slow and silent), `burn` (seconds of burning),
## `charge` (hold this long, then it fires a beam through everything).
## A light mount takes light weapons only, a heavy mount takes both. `power` counts against the ship's reactor.
## What a module does is asked for by id in `Flight` (`has("...")`).

const WEAPONS := {
	"pulse": {"name": "Pulse laser", "size": "light", "power": 1, "price": 20, "every": 0.17, "dmg": 1.0, "speed": 760.0, "reach": 560.0, "r": 5.0,
		"line": "A quick stream of small shots. Good against swarms."},
	"breaker": {"name": "Breaker", "size": "light", "power": 1, "price": 26, "every": 0.62, "dmg": 4.5, "speed": 560.0, "reach": 620.0, "r": 9.0, "area": 46.0,
		"line": "Slow, heavy shells. Cracks rocks and thick hulls."},
	"needle": {"name": "Ion needle", "size": "light", "power": 2, "price": 30, "every": 0.42, "dmg": 1.6, "speed": 900.0, "reach": 640.0, "r": 5.0, "ion": 2.6,
		"line": "What it hits is slow and cannot shoot for a moment."},
	"mortar": {"name": "Ember mortar", "size": "heavy", "power": 2, "price": 38, "every": 1.05, "dmg": 5.0, "speed": 430.0, "reach": 480.0, "r": 11.0, "area": 105.0, "burn": 3.0,
		"line": "A big blast that sets everything in it alight."},
	"lance": {"name": "Twin lance", "size": "heavy", "power": 3, "price": 45, "every": 0.5, "charge": 0.75, "dmg": 13.0, "speed": 0.0, "reach": 680.0, "r": 15.0,
		"line": "Hold to charge. The beam goes through everything in its way."},
}

const MODULES := {
	"capacitor": {"name": "Capacitor", "power": 2, "price": 36, "line": "The shield is wider, turns faster, and is back twice as fast after charging."},
	"chip": {"name": "Autopilot chip", "power": 2, "price": 40, "line": "Stations that somebody has left go on for longer, and work faster."},
	"drone": {"name": "Repair drone", "power": 1, "price": 30, "line": "Mends broken stations by itself, slowly."},
	"press": {"name": "Plate press", "power": 1, "price": 24, "line": "Every plate mends one point of hull more, and faster."},
	"thrusters": {"name": "Side thrusters", "power": 1, "price": 26, "line": "The dash is ready again twice as fast."},
	"loader": {"name": "Loader arm", "power": 2, "price": 34, "line": "All guns fire a quarter faster."},
	"scanner": {"name": "Long scanner", "power": 1, "price": 20, "line": "Pulls in scrap and plates from further away. Opens other ways in some events."},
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


## What a trader gives for it.
static func resale(id: String) -> int:
	return roundi(get_item(id).price * 2.0 / 3.0)


static func power_used(fit: Dictionary) -> int:
	var sum := 0
	for slot: String in fit:
		sum += int(get_item(fit[slot]).power)
	return sum
