class_name BattleBot extends RefCounted
## Plays one crew member in a fight, through the same offers and commands as a person. For tests and for measuring how hard fights are
## (`tools/duel.gd`); not a companion for players. Player 1 fires and dodges, player 2 runs. Alone it does everything.
## `skill` 0..1 sets how quick it is and how often it hits the bright part of the dial.

var n := 1
var skill := 0.7
var pos := Vector2.ZERO
var rng := RandomNumberGenerator.new()
var send: Callable                  ## func(cmd)
var walk: Callable                  ## func(pos)

var _way := PackedVector2Array()
var _goal := Vector2.INF
var _think := 0.0
var _hand := 0.0                    ## Until the hand is free again.
var _placed := false


func _init(player: int, how_good: float, rng_seed: int) -> void:
	n = player
	skill = how_good
	rng.seed = rng_seed


func step(dt: float, f: Dictionary, lay: ShipLayout) -> void:
	var c: Dictionary = f.crew[n]
	if not _placed or c.down:
		pos = c.pos
		_placed = true
		_way.clear()
	if c.down or f.result != "":
		return
	var left := Battle.WALK * 0.92 * dt * (0.8 if c.item == "shell" else 1.0)
	while left > 0.0 and not _way.is_empty():
		var far := pos.distance_to(_way[0])
		pos = pos.move_toward(_way[0], left)
		left -= far
		if left >= 0.0:
			_way.remove_at(0)
	walk.call(pos)
	_hand -= dt
	_think -= dt
	if _think <= 0.0:
		_think = lerpf(0.45, 0.12, skill)
		_decide(f, lay)


func _go(to: Vector2, lay: ShipLayout) -> bool:
	if pos.distance_to(to) < 0.45:
		_way.clear()
		_goal = to
		return true
	if _goal != to or _way.is_empty():
		_goal = to
		_way = lay.path(pos, to)
		if _way.size() > 1 and lay.room_at(_way[1]) == lay.room_at(pos):
			_way.remove_at(0)
	return false


func _at(station: String, lay: ShipLayout) -> bool:
	return _go(ShipLayout.centre(lay.stations[station]), lay)


## Uses the offer whose id begins like that.
func _use(f: Dictionary, id: String) -> bool:
	for prompt: Dictionary in f.crew[n].prompts:
		if not str(prompt.id).begins_with(id):
			continue
		if prompt.kind == "hold":
			if f.crew[n].armed != prompt.id:
				send.call({"c": "press", "id": prompt.id})
		elif _hand <= 0.0:
			_hand = 0.5
			match prompt.kind:
				"tap":
					send.call({"c": "press", "id": prompt.id})
				"timing":
					_hand = 1.2
					if not prompt.has("jam"):
						send.call({"c": "timing", "id": prompt.id, "ok": rng.randf() < 0.35 + 0.6 * skill})
				"code":
					# Somebody has to read the symbol out first.
					_hand = lerpf(1.3, 0.6, skill)
					var slot := str(prompt.id).get_slice(":", 0)
					if f.mounts[slot].has("code"):
						send.call({"c": "code", "id": prompt.id, "i": f.mounts[slot].code[prompt.typed]})
		return true
	return false


func _decide(f: Dictionary, lay: ShipLayout) -> void:
	var alone: bool = f.solo
	var runs := alone or n == 2
	var c: Dictionary = f.crew[n]
	var mate: Dictionary = f.crew.get(3 - n, {})
	if mate and mate.down:
		if _go(mate.pos, lay):
			_use(f, "lift")
		return
	if f.surge:
		var valve := "v1" if n == 1 else "v0"
		if alone:
			valve = "v0" if f.surge.v0 <= f.surge.v1 else "v1"
			if f.surge.v0 > 1.0 and f.surge.v1 > 1.0:
				return
		if _at(valve, lay):
			_use(f, "valve:")
		return
	if runs or f.fires.size() > 1:
		for room: String in f.fires:
			if c.item != "foam":
				if _at("foam", lay):
					_use(f, "take:foam")
			elif lay.room_at(pos) == room:
				_way.clear()
				_use(f, "spray")
			else:
				_go(lay.room_centre(room), lay)
			return
	if runs:
		for room: String in f.breaches:
			if c.item != "patch":
				if _at("patch", lay):
					_use(f, "take:patch")
			elif lay.room_at(pos) == room:
				_way.clear()
				_use(f, "weld")
			else:
				_go(lay.room_centre(room), lay)
			return
	if _shoot(f, lay, alone):
		return
	if runs:
		for station: String in ["shields", "gunnery"] + f.mounts.keys() + ["reactor", "engine", "helm"]:
			if f.systems[station].hp <= 0:
				if _at(station, lay):
					_use(f, "fix:")
				return
		if alone and f.spool > 0 and _threat(f) and lay.station_at(pos) == "helm":
			_use(f, "dodge")
			return
		for slot: String in f.mounts:
			if f.mounts[slot].ready or f.mounts[slot].loaded:
				continue
			var step: Dictionary = Items.WEAPONS[f.mounts[slot].id].steps[f.mounts[slot].step]
			if step.do == "fetch" and c.item != step.item:
				if _at(step.item, lay):
					_use(f, "take:")
			elif _at(slot, lay):
				_use(f, slot + ":")
			return
		if f.layers < f.layers_max:
			if _at("shields", lay):
				_use(f, "boost")
		elif f.spool < f.spool_max:
			if _at("engine", lay):
				_use(f, "pump")
		else:
			for station: String in f.systems:
				if f.systems[station].hp < 2:
					if _at(station, lay):
						_use(f, "fix:")
					return
		return
	if f.systems["gunnery"].hp <= 0:
		if _at("gunnery", lay):
			_use(f, "fix:")
	elif f.spool > 0:
		if _at("helm", lay) and f.dodge <= 0.0 and _threat(f):
			_use(f, "dodge")
	elif _at("engine", lay):
		_use(f, "pump")


func _threat(f: Dictionary) -> bool:
	return f.shots.any(func(s: Dictionary) -> bool: return s.from == "foe" and s.t > 0.1)


## At Gunnery: hold the safety, or fire at what hurts most. True if there was something to do there.
func _shoot(f: Dictionary, lay: ShipLayout, alone: bool) -> bool:
	if f.systems["gunnery"].hp <= 0:
		return false
	for slot: String in f.mounts:
		if f.mounts[slot].ready and (not alone or f.crew[n].item == ""):
			if _at("gunnery", lay) and not f.dodging and _hand <= 0.0 and f.them.dodge_t < foe_data(f).dodge[0] - foe_data(f).dodge[1] - 1.0:
				_hand = 0.6
				send.call({"c": "fire", "slot": slot, "room": _target(f)})
			return true
	if alone or f.dodge > 0.0:
		return false
	for slot: String in f.mounts:
		var m: Dictionary = f.mounts[slot]
		if not m.loaded and Items.WEAPONS[m.id].steps[m.step].do == "both" and lay.station_at(f.crew[3 - n].pos) == slot:
			if _at("gunnery", lay):
				_use(f, "safety")
			return true
	return false


static func foe_data(f: Dictionary) -> Dictionary:
	return Ships.THEIRS[f.foe]


func _target(f: Dictionary) -> String:
	for system: String in ["shields", "weapons", "engines"]:
		for room: String in foe_data(f).systems:
			if foe_data(f).systems[room] == system and f.them.rooms[room].hp > 0:
				return room
	return f.them.rooms.keys()[0]
