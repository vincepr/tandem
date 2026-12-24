class_name Battle extends RefCounted
## One fight, as pure rules: no nodes, no pictures, no network. It runs only on the phone that hosts.
##
## `command()` takes what the players do, `tick()` lets time pass, `view()` returns everything a screen needs to show it.
## What somebody can do right now is worked out here (`_prompts_for`), so both phones and the bots see the same offers.
## A prompt: {id, kind, say, p}. kind: hold | tap | timing | code | aim | wait (only a remark, no button).

const HP := 100.0
const SYSTEM_HP := 2
const WALK := 3.7                ## Tiles per second. Everybody walks on their own phone, the host believes them.
const DODGE_TIME := 2.4
const LAYER_TIME := 9.0
const SURGE_TIME := 24.0
const SYMBOLS := 4

var rng := RandomNumberGenerator.new()
var solo := false
var time := 0.0
var result := ""                 ## "won" or "lost", as soon as it is decided.
var over := 0.0                  ## Seconds since then.
var ship: Dictionary             ## Shared with `Run`: id, hull, hull_max, fit.
var lay: ShipLayout
var foe_id: String
var foe_lay: ShipLayout

var crew: Dictionary = {}        ## 1, 2 -> pos, hp, down, item, armed (id of the prompt the button was pressed on), prompts, lift
var systems: Dictionary = {}     ## station -> room, hp, fix
var fires: Dictionary = {}       ## room -> 0..100
var breaches: Dictionary = {}    ## room -> how far it is welded, 0..1
var mounts: Dictionary = {}      ## slot -> id, step, p, code, typed, who, jam, arm
var layers := 0
var layer_p := 0.0
var spool := 0
var spool_p := 0.0
var dodge := 0.0
var surge: Dictionary = {}       ## left, p, and in solo play the valves that still hold
var foe: Dictionary = {}         ## hull, hull_max, layers, layer_p, rooms, guns, dodge_t
var shots: Array = []
var fx: Array = []               ## What just happened, numbered, for sound and sparks.

var _next_fx := 1
var _next_shot := 1
var _scorch: Dictionary = {}     ## room -> how long it has burnt since the last damage
var _drone := 0.0
var _leak := 0.0


func _init(our_ship: Dictionary, enemy: String, hp: Dictionary, alone: bool, rng_seed: int) -> void:
	rng.seed = rng_seed
	solo = alone
	ship = our_ship
	lay = ShipLayout.of(ship.id)
	foe_id = enemy
	foe_lay = ShipLayout.of(enemy)
	for station: String in lay.stations:
		if station not in ["shell", "foam", "patch", "v0", "v1"]:
			systems[station] = {"room": lay.room(lay.stations[station]), "hp": SYSTEM_HP, "fix": 0.0}
	for i in lay.data.mounts.size():
		var id: String = ship.fit.get("w%d" % i, "")
		if id != "":
			mounts["w%d" % i] = {"id": id, "step": 0, "p": 0.0, "code": [], "typed": 0, "who": 0, "jam": 0.0, "arm": 0.0}
	for n: int in ([1] if solo else [1, 2]):
		var start := ShipLayout.centre(lay.stations["gunnery" if n == 1 else "shields"])
		crew[n] = {"pos": start, "hp": float(hp.get(n, HP)), "down": false, "item": "", "armed": "", "prompts": [], "lift": 0.0}
	layers = layers_max()
	spool = 1
	var them := foe_lay.data
	foe = {"hull": them.hull, "hull_max": them.hull, "layers": them.shield, "layer_p": 0.0, "dodge_t": 0.0, "rooms": {}, "guns": []}
	for room: String in foe_lay.rooms:
		foe.rooms[room] = {"hp": SYSTEM_HP, "ion": 0.0, "fix": 0.0, "burn": 0.0}
	for i in them.guns.size():
		foe.guns.append({"t": float(them.guns[i].every) * 0.15 * i, "target": "", "left": 0.0})
	_offer()


func layers_max() -> int:
	return int(lay.data.shield) + (1 if has("capacitor") else 0)


func spool_max() -> int:
	return 3 if has("thrusters") else 2


## Is a module fitted, and does it work?
func has(module: String) -> bool:
	return module_slot(module) != "" and works(module_slot(module))


func module_slot(module: String) -> String:
	for slot: String in ship.fit:
		if ship.fit[slot] == module:
			return slot
	return ""


func works(station: String) -> bool:
	return not systems.has(station) or systems[station].hp > 0


# --- What the players do ---------------------------------------------------------------------------------------------------------------

func walk(n: int, pos: Vector2) -> void:
	if crew.has(n) and not crew[n].down and lay.room_at(pos) != "" and result != "lost":
		crew[n].pos = pos


func command(n: int, cmd: Dictionary) -> void:
	if not crew.has(n) or result != "":
		return
	var c: Dictionary = crew[n]
	match str(cmd.get("c", "")):
		"press":
			var prompt := _prompt(n, str(cmd.get("id", "")))
			if prompt.is_empty():
				return
			c.armed = prompt.id
			if prompt.kind == "tap":
				_tap(n, prompt.id)
		"release":
			c.armed = ""
		"timing":
			var prompt := _prompt(n, str(cmd.get("id", "")))
			if prompt.get("kind", "") == "timing" and not prompt.has("jam"):
				if cmd.get("ok", false):
					_step_done(str(prompt.id).get_slice(":", 0))
				else:
					mounts[str(prompt.id).get_slice(":", 0)].jam = 1.2
					_note("wrong", {"n": n})
		"code":
			var prompt := _prompt(n, str(cmd.get("id", "")))
			if prompt.get("kind", "") == "code":
				_type(n, str(prompt.id).get_slice(":", 0), int(cmd.get("i", -1)))
		"fire":
			_fire(n, str(cmd.get("slot", "")), str(cmd.get("room", "")))
	_offer()


func _prompt(n: int, id: String) -> Dictionary:
	for prompt: Dictionary in crew[n].prompts:
		if prompt.id == id:
			return prompt
	return {}


func _tap(n: int, id: String) -> void:
	var c: Dictionary = crew[n]
	var what := id.get_slice(":", 0)
	var arg := id.get_slice(":", 1)
	match what:
		"take":
			c.item = arg
			_note("take", {"n": n})
		"drop":
			c.item = ""
			_note("take", {"n": n})
		"dodge":
			spool -= 1
			dodge = DODGE_TIME
			_note("dodge")
		_:
			if mounts.has(what):
				c.item = ""
				_step_done(what)


func _type(n: int, slot: String, symbol: int) -> void:
	var mount: Dictionary = mounts[slot]
	if mount.code.is_empty():
		return
	if symbol != mount.code[mount.typed]:
		mount.typed = 0
		_note("wrong", {"n": n})
		return
	mount.typed += 1
	_note("key", {"n": n})
	if mount.typed >= mount.code.size():
		_step_done(slot)


func _step_done(slot: String) -> void:
	var mount: Dictionary = mounts[slot]
	mount.step += 1
	mount.p = 0.0
	mount.typed = 0
	mount.who = 0
	mount.arm = 0.0
	_note("ready" if is_ready(slot) else "step", {"slot": slot})


func is_ready(slot: String) -> bool:
	return mounts.has(slot) and mounts[slot].step >= Items.WEAPONS[mounts[slot].id].steps.size() and works(slot)


## The step a mount waits for, or {} if there is none.
func step_of(slot: String) -> Dictionary:
	var steps: Array = Items.WEAPONS[mounts[slot].id].steps
	return steps[mounts[slot].step] if mounts[slot].step < steps.size() else {}


func can_aim(n: int) -> bool:
	return not crew[n].down and works("gunnery") and lay.station_at(crew[n].pos) == "gunnery"


func _fire(n: int, slot: String, room: String) -> void:
	if not is_ready(slot) or not can_aim(n) or not foe_lay.rooms.has(room):
		return
	mounts[slot].step = 0
	var gun: Dictionary = Items.WEAPONS[mounts[slot].id]
	for i: int in gun.shots:
		_shoot({"from": "us", "slot": slot, "gun": mounts[slot].id, "to": room, "t": -0.25 * i, "dur": 0.8})
	_note("fire_us", {"slot": slot, "gun": mounts[slot].id})


func _shoot(shot: Dictionary) -> void:
	shot["id"] = _next_shot
	_next_shot += 1
	shots.append(shot)


# --- What is on offer ------------------------------------------------------------------------------------------------------------------

func _offer() -> void:
	for n: int in crew:
		crew[n].prompts = _prompts_for(n)


func _prompts_for(n: int) -> Array:
	var c: Dictionary = crew[n]
	if c.down:
		return [{"id": "down", "kind": "wait", "say": "You are down. Your partner can lift you up."}]
	var out: Array = []
	var room := lay.room_at(c.pos)
	var mate: Dictionary = crew.get(3 - n, {})
	if mate and mate.down and mate.pos.distance_to(c.pos) < 1.2:
		out.append({"id": "lift", "kind": "hold", "say": "Lift your partner up", "p": mate.lift})
	if c.item == "foam" and fires.has(room):
		out.append({"id": "spray", "kind": "hold", "say": "Put out the fire", "p": 1.0 - fires[room] / 100.0})
	if c.item == "patch" and breaches.has(room):
		out.append({"id": "weld:" + room, "kind": "hold", "say": "Weld the patch on", "p": breaches[room]})
	var station := lay.station_at(c.pos)
	if station != "":
		var system: Dictionary = systems.get(station, {})
		var repair := {}
		if system and system.hp < SYSTEM_HP:
			repair = {"id": "fix:" + station, "kind": "hold", "say": "Repair" if system.hp > 0 else "Broken. Repair it", "p": system.fix}
		if system and system.hp <= 0:
			out.append(repair)
		else:
			var offer := _station_prompt(n, station)
			if offer and not (offer.kind == "wait" and repair):
				out.append(offer)
			if repair:
				out.append(repair)
	if c.item != "" and out.size() < 2 and (station == "" or station != c.item):
		out.append({"id": "drop", "kind": "tap", "say": "Drop the " + str(Items.CARRY[c.item]).to_lower(), "minor": true})
	return out.slice(0, 2)


func _station_prompt(n: int, station: String) -> Dictionary:
	var c: Dictionary = crew[n]
	match station:
		"shell", "foam", "patch":
			if c.item == station:
				return {"id": "drop", "kind": "tap", "say": "Put it back"}
			return {"id": "take:" + station, "kind": "tap", "say": "Take: " + Items.CARRY[station]}
		"v0", "v1":
			if surge:
				return {"id": "valve:" + station, "kind": "hold", "say": "Hold the valve", "p": surge.p}
			return {"id": "valve", "kind": "wait", "say": "Surge valve. Not needed now."}
		"helm":
			if dodge > 0.0:
				return {"id": "helm", "kind": "wait", "say": "Dodging!"}
			if spool > 0:
				return {"id": "dodge", "kind": "tap", "say": "Dodge! (%d)" % spool}
			return {"id": "helm", "kind": "wait", "say": "No thrust. Somebody has to pump the engine."}
		"engine":
			if spool < spool_max():
				return {"id": "pump", "kind": "hold", "say": "Pump the engine", "p": spool_p}
			return {"id": "engine", "kind": "wait", "say": "Engine is primed. The helm can dodge."}
		"shields":
			if layers < layers_max():
				return {"id": "boost", "kind": "hold", "say": "Boost the shield", "p": layer_p}
			return {"id": "shields", "kind": "wait", "say": "Shields are up."}
		"reactor":
			return {"id": "reactor", "kind": "wait", "say": "The reactor runs."}
		"gunnery":
			for slot: String in mounts:
				if step_of(slot).get("do", "") == "both" and works(slot):
					return {"id": "safety", "kind": "hold", "say": "Release the safety", "p": mounts[slot].p}
			for slot: String in mounts:
				if is_ready(slot):
					return {"id": "aim", "kind": "aim", "say": "Tap a room of the enemy"}
			return {"id": "gunnery", "kind": "wait", "say": "Nothing is loaded yet."}
	if station.begins_with("a"):
		var module: String = ship.fit.get(station, "")
		return {"id": station, "kind": "wait", "say": Items.MODULES[module].name + " is running." if module else "Empty bay."}
	if not mounts.has(station):
		return {"id": station, "kind": "wait", "say": "Empty mount."}
	return _mount_prompt(n, station)


func _mount_prompt(n: int, slot: String) -> Dictionary:
	var mount: Dictionary = mounts[slot]
	var step := step_of(slot)
	var id := "%s:%d" % [slot, mount.step]
	if step.is_empty():
		return {"id": id, "kind": "wait", "say": "Ready. Fire it from Gunnery."}
	match step.do:
		"fetch":
			if crew[n].item == step.item:
				return {"id": id, "kind": "tap", "say": "Load the " + str(Items.CARRY[step.item]).to_lower()}
			return {"id": id, "kind": "wait", "say": step.say + " from the rack", "p": mount.arm}
		"timing":
			var offer := {"id": id, "kind": "timing", "say": step.say}
			if mount.jam > 0.0:
				offer["jam"] = true
			return offer
		"code":
			return {"id": id, "kind": "code", "say": step.say if solo else step.say + ": your partner can see it", "typed": mount.typed}
		"both":
			return {"id": id, "kind": "hold", "say": step.say + ("" if solo else ", partner at Gunnery"), "p": mount.p}
	return {"id": id, "kind": "hold", "say": step.say, "p": mount.p}


# --- Time passes -----------------------------------------------------------------------------------------------------------------------

func tick(dt: float) -> void:
	time += dt
	if result != "":
		over += dt
		_move_shots(dt)
		return
	_work(dt)
	_run_ship(dt)
	_burn(dt)
	_run_foe(dt)
	_move_shots(dt)
	_judge()
	_offer()


## Everybody who holds the button down on something.
func _work(dt: float) -> void:
	var held: Dictionary = {}
	for n: int in crew:
		if crew[n].armed != "" and _prompt(n, crew[n].armed).get("kind", "") == "hold":
			held[crew[n].armed] = n
	var speed := dt * (1.0 if works("reactor") else 0.5)
	for id: String in held:
		var n: int = held[id]
		var what := id.get_slice(":", 0)
		var arg := id.get_slice(":", 1)
		match what:
			"lift":
				var mate: Dictionary = crew[3 - n]
				mate.lift += dt / 2.5
				if mate.lift >= 1.0:
					mate.down = false
					mate.hp = 45.0
					mate.lift = 0.0
					_note("lift", {"n": 3 - n})
			"spray":
				var room := lay.room_at(crew[n].pos)
				fires[room] -= 45.0 * dt
				if fires[room] <= 0.0:
					fires.erase(room)
					_note("fixed", {"n": n})
			"weld":
				breaches[arg] += speed / 2.2
				if breaches[arg] >= 1.0:
					breaches.erase(arg)
					crew[n].item = ""
					_note("fixed", {"n": n})
			"fix":
				systems[arg].fix += speed / 2.2
				if systems[arg].fix >= 1.0:
					systems[arg].fix = 0.0
					systems[arg].hp += 1
					_note("fixed", {"n": n})
			"pump":
				spool_p += speed / (2.4 if has("thrusters") else 3.4)
				if spool_p >= 1.0:
					spool_p = 0.0
					spool += 1
					_note("step", {"slot": "engine"})
			"boost":
				layer_p += speed / LAYER_TIME * 2.5
			"valve", "safety":
				pass
			_:
				if mounts.has(what):
					var step := step_of(what)
					if step.do == "both" and not solo and not held.has("safety"):
						continue
					mounts[what].p += speed / float(step.time) * (0.5 if step.do == "both" and solo else 1.0)
					if mounts[what].p >= 1.0:
						_step_done(what)
	_run_surge(held, dt)


## Too much power: both valves have to be held at the same time. Alone, a valve stays shut for a while after letting go.
func _run_surge(held: Dictionary, dt: float) -> void:
	if surge.is_empty():
		return
	surge.left -= dt
	for valve: String in ["v0", "v1"]:
		surge[valve] = (9.0 if solo else 0.15) if held.has("valve:" + valve) else maxf(0.0, surge.get(valve, 0.0) - dt)
	if surge.v0 > 0.0 and surge.v1 > 0.0:
		surge.p += dt / 1.8
		if surge.p >= 1.0:
			surge = {}
			_note("surge_ok")
			return
	if surge.left <= 0.0:
		surge = {}
		_hurt_hull(3)
		for i in 2:
			_ignite(systems[systems.keys()[rng.randi() % systems.size()]].room, 45.0)
		_note("surge_bad")


func _start_surge() -> void:
	if surge.is_empty():
		surge = {"left": SURGE_TIME * (1.4 if solo else 1.0), "p": 0.0, "v0": 0.0, "v1": 0.0}
		_note("surge")


func _run_ship(dt: float) -> void:
	dodge = maxf(0.0, dodge - dt)
	if not works("shields"):
		layers = 0
		layer_p = 0.0
	elif layers < layers_max():
		layer_p += dt / LAYER_TIME
		if layer_p >= 1.0:
			layer_p = 0.0
			layers += 1
			_note("shield_up")
	layers = mini(layers, layers_max())
	for slot: String in mounts:
		var mount: Dictionary = mounts[slot]
		mount.jam = maxf(0.0, mount.jam - dt)
		var step := step_of(slot)
		if step.get("do", "") == "fetch" and has("loader") and works(slot):
			mount.arm += dt / 9.0
			if mount.arm >= 1.0:
				_step_done(slot)
		if step.get("do", "") == "code":
			_watch_code(slot, mount)
	var bay := module_slot("medbay")
	for n: int in crew:
		if bay and works(bay) and not crew[n].down and lay.room_at(crew[n].pos) == systems[bay].room:
			crew[n].hp = minf(HP, crew[n].hp + 14.0 * dt)
	if has("drone"):
		_drone += dt
		if _drone > 9.0:
			for station: String in systems:
				if systems[station].hp < SYSTEM_HP:
					systems[station].hp += 1
					_drone = 0.0
					_note("fixed", {"station": station})
					break


## A new key for everybody who steps up to the mount, so that nobody can read it first and type it afterwards.
func _watch_code(slot: String, mount: Dictionary) -> void:
	var who := 0
	for n: int in crew:
		if not crew[n].down and lay.station_at(crew[n].pos) == slot:
			who = n
			break
	if who != 0 and who != mount.who:
		mount.code = []
		for i in 4:
			mount.code.append(rng.randi() % SYMBOLS)
		mount.typed = 0
	mount.who = who


func _burn(dt: float) -> void:
	for room: String in fires.keys():
		var growth := 1.5 if solo else 4.0
		if has("sprinkler"):
			growth = -5.0
		if breaches.has(room):
			growth = -25.0
		fires[room] = minf(100.0, fires[room] + growth * dt)
		if fires[room] <= 0.0:
			fires.erase(room)
			continue
		_scorch[room] = _scorch.get(room, 0.0) + dt * fires[room] / 100.0
		if _scorch[room] > 7.0:
			_scorch[room] = 0.0
			_hurt_hull(1)
			_damage_room(room)
		if fires[room] > 60.0 and rng.randf() < dt * 0.05:
			var next := lay.neighbours(room)
			_ignite(next[rng.randi() % next.size()], 20.0)
	if breaches:
		_leak += dt * breaches.size()
		if _leak > 14.0:
			_leak = 0.0
			_hurt_hull(1)
	for n: int in crew:
		var room := lay.room_at(crew[n].pos)
		if fires.has(room):
			_hurt_crew(n, dt * (2.5 + fires[room] * 0.05))
		if breaches.has(room):
			_hurt_crew(n, dt * 3.0)


func _ignite(room: String, heat: float) -> void:
	if room not in fires:
		_note("fire", {"room": room})
	fires[room] = minf(100.0, fires.get(room, 0.0) + heat)


func _run_foe(dt: float) -> void:
	var them := foe_lay.data
	foe.dodge_t += dt
	if foe.dodge_t > them.dodge[0]:
		foe.dodge_t = 0.0
	for room: String in foe.rooms:
		var state: Dictionary = foe.rooms[room]
		state.ion = maxf(0.0, state.ion - dt)
		if state.burn > 0.0:
			var before: float = state.burn
			state.burn = maxf(0.0, before - dt)
			if ceili(before / 5.0) != ceili(state.burn / 5.0):
				_hurt_foe(room, 1)
				_note("burn_foe", {"room": room})
		if state.hp < SYSTEM_HP and state.burn <= 0.0:
			state.fix += dt / 14.0
			if state.fix >= 1.0:
				state.fix = 0.0
				state.hp += 1
	if not foe_works("shields"):
		foe.layers = 0
		foe.layer_p = 0.0
	elif foe.layers < them.shield:
		foe.layer_p += dt / 10.0
		if foe.layer_p >= 1.0:
			foe.layer_p = 0.0
			foe.layers += 1
	var rate := dt * (1.0 if foe_works("bridge") else 0.55) * (0.48 if solo else 1.0)
	for i in foe.guns.size():
		var gun: Dictionary = foe.guns[i]
		var kind: Dictionary = them.guns[i]
		var room: Dictionary = foe.rooms[kind.room]
		if room.hp <= 0 or room.ion > 0.0:
			continue
		gun.t += rate
		gun.left = kind.every - gun.t
		if gun.target == "" and gun.left < kind.aim + (3.0 if has("scanner") else 0.0):
			gun.target = "all" if kind.get("surge", false) else _pick_target()
			_note("aimed", {"room": gun.target})
		if gun.left <= 0.0:
			if kind.get("surge", false):
				_shoot({"from": "foe", "gun": i, "to": lay.room(lay.stations.reactor), "t": 0.0, "dur": 1.4})
			for s: int in kind.shots:
				_shoot({"from": "foe", "gun": i, "to": gun.target, "t": -0.35 * s, "dur": 1.4})
			_note("fire_foe", {"gun": i})
			gun.t = 0.0
			gun.target = ""


## Is at least one room with that system in order?
func foe_works(system: String) -> bool:
	for room: String in foe_lay.data.systems:
		if foe_lay.data.systems[room] == system and foe.rooms[room].hp > 0 and foe.rooms[room].ion <= 0.0:
			return true
	return false


func foe_dodges() -> bool:
	return foe_works("engines") and foe.dodge_t > foe_lay.data.dodge[0] - foe_lay.data.dodge[1]


## Mostly rooms that matter, and not one that is already in ruins.
func _pick_target() -> String:
	var rooms: Array = []
	for station: String in systems:
		if systems[station].hp > 0 and (not station.begins_with("a") or ship.fit.has(station)):
			rooms.append(systems[station].room)
	if rooms.is_empty() or rng.randf() < 0.1:
		rooms = lay.rooms.keys()
	return rooms[rng.randi() % rooms.size()]


func _move_shots(dt: float) -> void:
	for shot: Dictionary in shots.duplicate():
		shot.t += dt
		if shot.t >= shot.dur:
			shots.erase(shot)
			if result == "":
				if shot.from == "us":
					_land_on_foe(shot)
				else:
					_land_on_us(shot)


func _land_on_foe(shot: Dictionary) -> void:
	var gun: Dictionary = Items.WEAPONS[shot.gun]
	if foe_dodges():
		_note("miss_foe", {"room": shot.to})
		return
	if foe.layers > int(gun.get("pierce", 0)):
		foe.layers -= 1
		foe.layer_p = 0.0
		_note("shield_foe", {"room": shot.to})
		return
	if gun.has("ion"):
		foe.layers = 0
		foe.rooms[shot.to].ion = gun.ion
	if gun.has("fire"):
		foe.rooms[shot.to].burn = gun.fire * 5.0
	if gun.dmg > 0:
		_hurt_foe(shot.to, gun.dmg)
	_note("hit_foe", {"room": shot.to, "dmg": gun.dmg})


func _hurt_foe(room: String, dmg: int) -> void:
	foe.hull = maxi(0, foe.hull - dmg)
	foe.rooms[room].hp = maxi(0, foe.rooms[room].hp - dmg)
	foe.rooms[room].fix = 0.0


func _land_on_us(shot: Dictionary) -> void:
	var gun: Dictionary = foe_lay.data.guns[shot.gun]
	if dodge > 0.0:
		_note("miss_us", {"room": shot.to})
		return
	if gun.get("surge", false):
		_start_surge()
		return
	if layers > int(gun.get("pierce", 0)):
		layers -= 1
		layer_p = 0.0
		_note("shield_us", {"room": shot.to})
		return
	_note("hit_us", {"room": shot.to, "dmg": gun.dmg})
	_hurt_hull(gun.dmg)
	_damage_room(shot.to)
	for n: int in crew:
		if lay.room_at(crew[n].pos) == shot.to:
			_hurt_crew(n, 14.0 * gun.dmg)
	if rng.randf() < gun.get("fire", 0.0) * (0.6 if solo else 1.0):
		_ignite(shot.to, 35.0)
	if rng.randf() < gun.get("breach", 0.0) and not breaches.has(shot.to):
		breaches[shot.to] = 0.0
		_note("breach", {"room": shot.to})


func _damage_room(room: String) -> void:
	var here: Array = []
	for station: String in systems:
		if systems[station].room == room and systems[station].hp > 0:
			here.append(station)
	if here.is_empty():
		return
	var station: String = here[rng.randi() % here.size()]
	systems[station].hp -= 1
	if systems[station].hp <= 0:
		_note("broken", {"station": station})
		if station == "reactor":
			_start_surge()


func _hurt_hull(dmg: int) -> void:
	ship.hull = maxi(0, ship.hull - dmg)


func _hurt_crew(n: int, dmg: float) -> void:
	var c: Dictionary = crew[n]
	if c.down:
		return
	c.hp -= dmg
	if c.hp <= 0.0:
		c.hp = 0.0
		c.down = true
		c.item = ""
		c.armed = ""
		c.lift = 0.0
		_note("down", {"n": n})


func _judge() -> void:
	if foe.hull <= 0:
		result = "won"
		_note("won")
	elif ship.hull <= 0 or crew.values().all(func(c: Dictionary) -> bool: return c.down):
		result = "lost"
		_note("lost")


# --- What the screens get --------------------------------------------------------------------------------------------------------------

func _note(kind: String, more: Dictionary = {}) -> void:
	more["i"] = _next_fx
	more["k"] = kind
	_next_fx += 1
	fx.append(more)
	if fx.size() > 20:
		fx.pop_front()


func view() -> Dictionary:
	var weapons := {}
	for slot: String in mounts:
		var m: Dictionary = mounts[slot]
		weapons[slot] = {"id": m.id, "step": m.step, "p": m.p, "ready": is_ready(slot), "loaded": step_of(slot).is_empty()}
		if step_of(slot).get("do", "") == "code" and m.who != 0:
			weapons[slot]["code"] = m.code
			weapons[slot]["who"] = m.who
	return {
		"solo": solo, "time": time, "result": result, "foe": foe_id, "crew": crew, "systems": systems, "fires": fires, "breaches": breaches,
		"mounts": weapons, "layers": layers, "layers_max": layers_max(), "layer_p": layer_p, "spool": spool, "spool_max": spool_max(), "spool_p": spool_p,
		"dodge": dodge, "surge": surge, "hull": ship.hull, "hull_max": ship.hull_max, "them": foe, "dodging": foe_dodges(), "shots": shots, "fx": fx,
	}
