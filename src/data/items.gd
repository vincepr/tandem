class_name Items
## Everything that fits into a slot: weapons (size light or heavy) and aux modules.
##
## A weapon is a chain of `steps` somebody carries out by hand at its mount; when all are done it is ready, and whoever stands at
## Gunnery picks the room and fires. New weapon = new chain. Kinds of steps:
##   hold    keep the button down for `time` seconds
##   fetch   bring `item` from its rack
##   timing  press while the needle is in the bright part
##   both    one holds at the mount while the other holds at Gunnery
##   code    enter symbols that only the partner's phone shows
## A shot: `shots` times `dmg`, `pierce` shield layers ignored, `fire` burns on, `ion` strips all shields and stops the room for that many seconds.
## A light mount takes light weapons only, a heavy mount takes both. `power` counts against the ship's reactor.

const WEAPONS := {
	"pulse": {"name": "Pulse laser", "size": "light", "power": 1, "price": 20, "shots": 2, "dmg": 1,
		"line": "Two quick shots. Good at taking shields down.",
		"steps": [{"do": "hold", "say": "Charge the coils", "time": 2.4}]},
	"breaker": {"name": "Breaker", "size": "light", "power": 1, "price": 26, "shots": 1, "dmg": 2, "pierce": 1,
		"line": "A shell that ignores one shield layer. Somebody has to carry it.",
		"steps": [{"do": "fetch", "say": "Bring a shell", "item": "shell"}, {"do": "hold", "say": "Ram it home", "time": 1.2}]},
	"needle": {"name": "Ion needle", "size": "light", "power": 2, "price": 30, "shots": 1, "dmg": 0, "pierce": 9, "ion": 9.0,
		"line": "No damage. Strips all shields and stops the room it hits for a while.",
		"steps": [{"do": "timing", "say": "Catch the resonance"}, {"do": "hold", "say": "Feed the needle", "time": 1.0}]},
	"mortar": {"name": "Ember mortar", "size": "heavy", "power": 2, "price": 38, "shots": 1, "dmg": 2, "fire": 3,
		"line": "Sets the enemy alight. It keeps burning after the hit.",
		"steps": [{"do": "fetch", "say": "Bring a shell", "item": "shell"}, {"do": "timing", "say": "Light the fuse"}, {"do": "hold", "say": "Close the breech", "time": 0.8}]},
	"lance": {"name": "Twin lance", "size": "heavy", "power": 3, "price": 45, "shots": 1, "dmg": 3, "pierce": 9,
		"line": "Goes through every shield. It takes two people who listen to each other.",
		"steps": [{"do": "code", "say": "Enter the key"}, {"do": "both", "say": "Prime it together", "time": 1.6}]},
}

const MODULES := {
	"medbay": {"name": "Med bay", "power": 1, "price": 24, "line": "Heals whoever stands in its room."},
	"capacitor": {"name": "Capacitor", "power": 2, "price": 40, "line": "One more shield layer."},
	"drone": {"name": "Repair drone", "power": 2, "price": 34, "line": "Mends one damaged system after the other, slowly."},
	"sprinkler": {"name": "Sprinklers", "power": 1, "price": 22, "line": "Fires stop growing and slowly go out by themselves."},
	"thrusters": {"name": "Side thrusters", "power": 1, "price": 26, "line": "Holds one more dodge, and the engine is pumped faster."},
	"loader": {"name": "Loader arm", "power": 1, "price": 28, "line": "Brings shells to the mounts by itself, if you give it time."},
	"scanner": {"name": "Long scanner", "power": 1, "price": 20, "line": "You see earlier where they aim. Opens other ways in some events."},
}

const CARRY := {"shell": "Shell", "foam": "Extinguisher", "patch": "Hull patch"}


static func is_weapon(id: String) -> bool:
	return WEAPONS.has(id)


static func get_item(id: String) -> Dictionary:
	return WEAPONS[id] if WEAPONS.has(id) else MODULES[id]


## Does the item go into that slot of the ship at all (power aside)?
static func fits(ship: Dictionary, slot: String, id: String) -> bool:
	if slot.begins_with("a"):
		return MODULES.has(id)
	return WEAPONS.has(id) and (WEAPONS[id].size == "light" or ship.mounts[int(slot.substr(1))] == "heavy")


static func power_used(fit: Dictionary) -> int:
	var sum := 0
	for slot: String in fit:
		sum += int(get_item(fit[slot]).power)
	return sum
