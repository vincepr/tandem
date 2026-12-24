class_name Run extends RefCounted
## One journey, from the hangar to the gate: which screen it is, what was voted, what the two of you own. Runs only on the host.
##
## `phase`: lobby, vote (hangar, map and events are all votes), told (what came of it), shop, battle, end.
## A vote is settled when both agree. If they do not, the clock runs, and then the one who holds the coin decides and hands it over:
## to give in is worth something, because it keeps the coin.

const PATIENCE := 20.0          ## Seconds a split vote lasts.
const DECIDED := 1.4            ## How long the result stays on screen.
const START_SCRAP := 20

var rng := RandomNumberGenerator.new()
var solo := true
var phase := "lobby"
var mode := "run"               ## run, or a test of a single thing: fight, event, shop.
var ship: Dictionary = {}       ## id, hull, hull_max, fit (slot -> item)
var cargo: Array = []
var scrap := 0
var coin := 1                   ## Who decides a split vote.
var hp: Dictionary = {1: 100.0, 2: 100.0}
var map: Array = []             ## Columns of stops: {kind, id, name}
var at := Vector2i(-1, 0)
var been: Array = []            ## Rows chosen so far, one per column.
var vote: Dictionary = {}       ## what, title, text, options, picks, left, done, by_coin
var told: Dictionary = {}       ## title, text, gains
var shop: Dictionary = {}       ## offers, marks
var ready: Dictionary = {}
var battle: Battle
var battles := 0

var _next_fight := ""


func _init(rng_seed: int = 0) -> void:
	if rng_seed == 0:
		rng.randomize()
	else:
		rng.seed = rng_seed


func players() -> Array:
	return [1] if solo else [1, 2]


func command(n: int, cmd: Dictionary) -> void:
	match str(cmd.get("c", "")):
		"mode":
			if phase == "lobby":
				_open_hangar(str(cmd.get("id", "run")))
		"vote":
			if phase == "vote" and vote.done == -1:
				_pick(n, int(cmd.get("i", -1)))
		"mark":
			if phase == "shop":
				_mark(n, int(cmd.get("i", -1)))
		"ready":
			if phase in ["told", "shop", "end"]:
				ready[n] = cmd.get("on", true)
				if players().all(func(p: int) -> bool: return ready.get(p, false)):
					_go_on()
		"fit":
			if phase == "shop" or (phase == "vote" and vote.what == "map"):
				fit(str(cmd.get("slot", "")), str(cmd.get("item", "")))
		"leave":
			battle = null
			_to_lobby()
		_:
			if phase == "battle":
				battle.command(n, cmd)


func tick(dt: float) -> void:
	if phase == "battle":
		battle.tick(dt)
		if battle.over > 2.6:
			_after_battle()
	elif phase == "vote":
		if vote.done >= 0:
			vote.left -= dt
			if vote.left <= 0.0:
				_settle()
		elif vote.picks.size() == 2:
			vote.left -= dt
			if vote.left <= 0.0:
				vote.by_coin = coin
				_decide(vote.picks[coin])
				coin = 3 - coin


# --- Votes -----------------------------------------------------------------------------------------------------------------------------

func _open_vote(what: String, title: String, text: String, options: Array, notes: Array = []) -> void:
	phase = "vote"
	vote = {"what": what, "title": title, "text": text, "options": options, "picks": {}, "left": PATIENCE, "done": -1, "by_coin": 0, "notes": notes}


func _pick(n: int, i: int) -> void:
	if i < 0 or i >= vote.options.size() or vote.options[i].has("shut"):
		return
	if vote.picks.get(n, -1) == i:
		return
	vote.picks[n] = i
	if solo or (vote.picks.size() == 2 and vote.picks[1] == vote.picks[2]):
		_decide(i)
	elif vote.picks.size() == 2:
		vote.left = maxf(vote.left, 6.0)


func _decide(i: int) -> void:
	vote.done = i
	vote.left = DECIDED


func _settle() -> void:
	var option: Dictionary = vote.options[vote.done]
	match vote.what:
		"hangar":
			_launch(option.id)
		"foe":
			_fight(option.id)
		"story":
			_open_event(option.id)
		"map":
			at = Vector2i(at.x + 1, int(option.row))
			been.append(at.y)
			_enter(map[at.x][at.y])
		"event":
			_end_event(vote.id, int(option.i))


# --- The way ---------------------------------------------------------------------------------------------------------------------------

func _to_lobby() -> void:
	phase = "lobby"
	ship = {}
	vote = {}
	told = {}


func _open_hangar(which: String) -> void:
	mode = which
	var options := []
	for id: String in Ships.OURS:
		options.append({"id": id, "say": Ships.OURS[id].name, "line": Ships.OURS[id].line})
	_open_vote("hangar", "Which ship do you take?", "", options)


func _launch(id: String) -> void:
	var data: Dictionary = Ships.OURS[id]
	ship = {"id": id, "hull": data.hull, "hull_max": data.hull, "fit": data.fit.duplicate()}
	cargo = []
	scrap = START_SCRAP
	hp = {1: 100.0, 2: 100.0}
	map = []
	been = []
	at = Vector2i(-1, 0)
	match mode:
		"fight":
			var options := []
			for foe: String in Ships.THEIRS:
				options.append({"id": foe, "say": Ships.THEIRS[foe].name, "line": Ships.THEIRS[foe].line})
			_open_vote("foe", "Who do you want to meet?", "", options)
		"event":
			var options := []
			for event: String in Events.ALL:
				options.append({"id": event, "say": Events.ALL[event].title})
			_open_vote("story", "Which story?", "", options)
		"shop":
			scrap = 90
			_open_shop()
		_:
			_draw_map()
			_open_map()


func _draw_map() -> void:
	var stories := Events.ALL.keys()
	_shuffle(stories)
	var event := func() -> Dictionary:
		var id: String = stories.pop_back()
		return {"kind": "event", "id": id, "name": Events.ALL[id].place}
	var fight := func(id: String) -> Dictionary:
		return {"kind": "fight", "id": id, "name": Ships.THEIRS[id].name}
	var trade := func() -> Dictionary:
		return {"kind": "shop", "id": "", "name": "Trader"}
	map = [
		[event.call(), event.call()],
		[fight.call("jackal"), fight.call("moth")],
		[trade.call(), event.call()],
		[fight.call("moth"), event.call(), fight.call("jackal")],
		[trade.call()],
		[fight.call("warden")],
	]


func _open_map() -> void:
	if at.x + 1 >= map.size():
		_finish(true)
		return
	var options := []
	for row in map[at.x + 1].size():
		var stop: Dictionary = map[at.x + 1][row]
		options.append({"id": stop.kind, "say": stop.name, "row": row})
	_open_vote("map", "Where to?", "", options)


func _enter(stop: Dictionary) -> void:
	match stop.kind:
		"fight":
			_fight(stop.id)
		"event":
			_open_event(stop.id)
		"shop":
			_open_shop()


func _fight(foe: String) -> void:
	phase = "battle"
	battles += 1
	battle = Battle.new(ship, foe, hp, solo, rng.randi())


func _after_battle() -> void:
	var won := battle.result == "won"
	var foe: Dictionary = foe_data()
	hp = {1: 100.0, 2: 100.0}
	battle = null
	if mode == "fight" or not won:
		_finish(won)
		return
	var gains := _apply({"scrap": foe.scrap} if rng.randf() < 0.45 else {"scrap": foe.scrap, "item": "any"})
	if at.x + 1 >= map.size() and mode == "run":
		_finish(true)
	else:
		_tell(foe.name + " is a wreck", "It comes apart slowly, without a sound. You take what can still be used.", gains)


func foe_data() -> Dictionary:
	return Ships.THEIRS[battle.foe_id]


func _tell(title: String, text: String, gains: Array) -> void:
	phase = "told"
	ready = {}
	told = {"title": title, "text": text, "gains": gains}


func _finish(won: bool) -> void:
	phase = "end"
	ready = {}
	var title := "Through the gate" if mode == "run" else "You won"
	var text := "Behind you the gate folds shut. Ahead there is nothing on any map, and two people who know how to run a ship." if mode == "run" else "Both hands, both heads. That is how it is done."
	if not won:
		title = "Lost"
		text = "The ship goes quiet, room by room. Next time, one runs and one shouts."
	told = {"title": title, "text": text, "gains": [], "won": won}


func _go_on() -> void:
	ready = {}
	if _next_fight != "":
		var foe := _next_fight
		_next_fight = ""
		_fight(foe)
	elif phase == "end" or mode != "run":
		_to_lobby()
	else:
		_open_map()


# --- Events ----------------------------------------------------------------------------------------------------------------------------

func _open_event(id: String) -> void:
	var event: Dictionary = Events.ALL[id]
	var options := []
	for i in event.options.size():
		var from: Dictionary = event.options[i]
		var option := {"say": from.say, "i": i}
		if from.has("cost"):
			option["tag"] = "%d scrap" % from.cost
			if scrap < from.cost:
				option["shut"] = true
		if from.has("need"):
			option["tag"] = Items.MODULES[from.need].name
			if not ship.fit.values().has(from.need):
				option["shut"] = true
		options.append(option)
	var notes: Array = event.notes.duplicate()
	_shuffle(notes)
	_open_vote("event", event.title, event.text, options, notes)
	vote["id"] = id


func _end_event(id: String, i: int) -> void:
	var option: Dictionary = Events.ALL[id].options[i]
	scrap -= int(option.get("cost", 0))
	var sum := 0.0
	for end: Dictionary in option.ends:
		sum += end.w
	var roll := rng.randf() * sum
	for end: Dictionary in option.ends:
		roll -= end.w
		if roll <= 0.0 or end == option.ends.back():
			_tell(Events.ALL[id].title, end.text, _apply(end.do))
			return


## Carries out what an event or a victory brings, and returns it as lines to read.
func _apply(what: Dictionary) -> Array:
	var lines := []
	if what.has("scrap"):
		scrap = maxi(0, scrap + int(what.scrap))
		lines.append("%+d scrap" % what.scrap)
	if what.has("hull"):
		var before: int = ship.hull
		ship.hull = clampi(ship.hull + int(what.hull), 1, ship.hull_max)
		if ship.hull != before:
			lines.append("%+d hull" % (ship.hull - before))
	if what.has("item"):
		var id: String = what.item if what.item != "any" else _any_item([])
		cargo.append(id)
		lines.append("In the hold: " + Items.get_item(id).name)
	if what.has("hurt"):
		for n: int in hp:
			hp[n] = maxf(20.0, hp[n] - what.hurt)
		lines.append("You are both hurt")
	if what.has("fight"):
		_next_fight = what.fight
		lines.append("A fight: " + Ships.THEIRS[what.fight].name)
	return lines


## Something you do not own yet, if there is any.
func _any_item(except: Array) -> String:
	var all: Array = Items.WEAPONS.keys() + Items.MODULES.keys()
	var fresh := all.filter(func(id: String) -> bool: return not except.has(id) and not cargo.has(id) and not ship.fit.values().has(id))
	if fresh.is_empty():
		fresh = all
	return fresh[rng.randi() % fresh.size()]


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[j]
		list[j] = kept


# --- Trader and slots ------------------------------------------------------------------------------------------------------------------

func _open_shop() -> void:
	phase = "shop"
	ready = {}
	var ids := []
	for i in 4:
		ids.append(_any_item(ids))
	shop = {"offers": [{"id": "repair", "price": 8}], "marks": {}}
	for id: String in ids:
		shop.offers.append({"id": id, "price": int(Items.get_item(id).price)})


## A thing is bought as soon as both have marked it.
func _mark(n: int, i: int) -> void:
	if i < 0 or i >= shop.offers.size() or shop.offers[i].has("sold"):
		return
	var offer: Dictionary = shop.offers[i]
	var marks: Array = shop.marks.get(i, [])
	if marks.has(n):
		marks.erase(n)
	else:
		marks.append(n)
	shop.marks[i] = marks
	if marks.size() < players().size():
		return
	shop.marks[i] = []
	if scrap < offer.price:
		return
	if offer.id == "repair":
		if ship.hull >= ship.hull_max:
			return
		ship.hull = mini(ship.hull_max, ship.hull + 4)
	else:
		offer["sold"] = true
		cargo.append(offer.id)
	scrap -= offer.price


## Puts an item from the hold into a slot, or takes out what is in there (item ""). False if it does not go.
func fit(slot: String, item: String) -> bool:
	var data: Dictionary = Ships.OURS[ship.id]
	var known := range(data.mounts.size()).map(func(i: int) -> String: return "w%d" % i) + range(data.aux).map(func(i: int) -> String: return "a%d" % i)
	if not known.has(slot):
		return false
	var next: Dictionary = ship.fit.duplicate()
	next.erase(slot)
	if item != "":
		if not cargo.has(item) or not Items.fits(data, slot, item):
			return false
		next[slot] = item
		if Items.power_used(next) > data.power:
			return false
		cargo.erase(item)
	if ship.fit.has(slot):
		cargo.append(ship.fit[slot])
	ship.fit = next
	return true


## Everything but the fight itself (that is `battle.view()`, which goes out much more often).
func view() -> Dictionary:
	var out := {"phase": phase, "mode": mode, "solo": solo, "ship": ship, "cargo": cargo, "scrap": scrap, "coin": coin, "battles": battles}
	match phase:
		"vote":
			out["vote"] = vote.duplicate()
			out.vote.left = ceili(vote.left)
			if vote.what == "map":
				out["map"] = map
				out["at"] = at
				out["been"] = been
		"told", "end":
			out["told"] = told
			out["ready"] = ready
		"shop":
			out["shop"] = shop
			out["ready"] = ready
		"battle":
			out["ship"] = {"id": ship.id, "fit": ship.fit, "hull": 0, "hull_max": ship.hull_max}
	return out
