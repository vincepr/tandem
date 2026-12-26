class_name Run extends RefCounted
## One journey, from the hangar to the gate: which screen it is, what was voted, what the two of you own. No nodes.
##
## `phase`: lobby, vote (hangar, map and events are all votes), told (what came of it), shop, flight, end.
## `crew` says who plays: [1, 2], or one of them alone. Somebody can come and go at any time.
## A vote is settled when both agree. If they do not, the clock runs, and then the one who holds the coin decides and hands it over:
## to give in is worth something, because it keeps the coin.

const PATIENCE := 3.0           ## Seconds a split vote lasts; changing your mind starts them again.
const DECIDED := 1.4            ## How long the result stays on screen.
const START_SCRAP := 20

var rng := RandomNumberGenerator.new()
var crew: Array = [1]
var phase := "lobby"
var mode := "run"               ## run, or a test of a single thing: flight, event, shop.
var ship: Dictionary = {}       ## id, grown (parts built on), hull, hull_max, fit (slot -> item), plates
var cargo: Array = []
var scrap := 0
var coin := 1                   ## Who decides a split vote.
var broken := 0                 ## Stations that are broken when the next flight begins.
var map: Array = []             ## Columns of stops: {kind, id, name}
var at := Vector2i(-1, 0)
var been: Array = []            ## Rows chosen so far, one per column.
var vote: Dictionary = {}       ## what, title, text, options, picks, left, done, by_coin
var told: Dictionary = {}       ## title, text, gains
var shop: Dictionary = {}       ## offers, marks (offer -> who wants it), sells (item in the hold -> who wants to sell it)
var ready: Dictionary = {}
var flight: Flight
var flights := 0

var _next_fight := ""


func _init(rng_seed: int = 0) -> void:
	if rng_seed == 0:
		rng.randomize()
	else:
		rng.seed = rng_seed


func solo() -> bool:
	return crew.size() < 2


## Who is aboard from now on.
func set_crew(who: Array) -> void:
	crew = who
	if flight:
		for n: int in who:
			if not flight.crew.has(n):
				flight.join(n)
		for n: int in flight.crew.keys():
			if n not in who:
				flight.drop(n)
	if phase == "vote" and vote.done == -1:
		for n: int in vote.picks.keys():
			if n not in who:
				vote.picks.erase(n)
		if solo() and not vote.picks.is_empty():
			_decide(vote.picks.values()[0])
	if phase in ["told", "shop", "end"]:
		_go_on_if_ready()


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
		"sell":
			if phase == "shop":
				_sell(n, str(cmd.get("item", "")))
		"ready":
			if phase in ["told", "shop", "end"]:
				ready[n] = cmd.get("on", true)
				_go_on_if_ready()
		"fit":
			if phase == "shop" or (phase == "vote" and vote.what == "map"):
				fit(str(cmd.get("slot", "")), str(cmd.get("item", "")))
		"leave":
			flight = null
			_to_lobby()


func tick(dt: float) -> void:
	if phase == "flight":
		flight.tick(dt)
		if flight.over > 2.6:
			_after_flight()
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
	if solo() or (vote.picks.size() == 2 and vote.picks[1] == vote.picks[2]):
		_decide(i)
	elif vote.picks.size() == 2:
		vote.left = PATIENCE


func _decide(i: int) -> void:
	vote.done = i
	vote.left = DECIDED


func _settle() -> void:
	var option: Dictionary = vote.options[vote.done]
	match vote.what:
		"hangar":
			_launch(option.id)
		"sector":
			_fly(option.id)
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
	ship = {"id": id, "grown": 0, "hull": data.hull, "hull_max": data.hull, "fit": data.fit.duplicate(), "plates": 1}
	cargo = []
	scrap = START_SCRAP
	broken = 0
	map = []
	been = []
	at = Vector2i(-1, 0)
	match mode:
		"flight":
			var options := []
			for id_: String in ["yard", "embers", "picket", "gate"]:
				options.append({"id": id_, "say": Sectors.ALL[id_].name, "line": Sectors.ALL[id_].line})
			_open_vote("sector", "Where do you want to fly?", "", options)
		"event":
			var options := []
			for event: String in Events.ALL:
				options.append({"id": event, "say": Events.ALL[event].title})
			_open_vote("story", "Which story?", "", options)
		"shop":
			scrap = 200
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
	var fly := func(id: String) -> Dictionary:
		return {"kind": "fight", "id": id, "name": Sectors.ALL[id].name}
	var trade := func() -> Dictionary:
		return {"kind": "shop", "id": "", "name": "Trader"}
	map = [
		[fly.call("yard")],
		[event.call(), event.call()],
		[fly.call("picket"), fly.call("embers")],
		[trade.call(), event.call()],
		[fly.call("embers"), fly.call("picket")],
		[trade.call()],
		[fly.call("gate")],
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
			_fly(stop.id)
		"event":
			_open_event(stop.id)
		"shop":
			_open_shop()


func _fly(sector: String) -> void:
	phase = "flight"
	flights += 1
	flight = Flight.new(ship, sector, crew, rng.randi() % 1000000, broken)
	broken = 0


func _after_flight() -> void:
	var won := flight.result == "won"
	var name: String = flight.sector.name
	var found := flight.scrap
	var saved := flight.pods_home
	flight = null
	if mode == "flight" or not won:
		_finish(won)
		return
	if at.x + 1 >= map.size() and mode == "run":
		_finish(true)
		return
	var gains := _apply({"scrap": found + 8} if rng.randf() < 0.4 else {"scrap": found + 8, "item": "any"})
	_tell(name + " lies behind you", "The people from the pods sleep in the corridor. What you picked up on the way is worth something." if saved else "It comes apart slowly behind you, without a sound. What you picked up is worth something.", gains)


func _tell(title: String, text: String, gains: Array) -> void:
	phase = "told"
	ready = {}
	told = {"title": title, "text": text, "gains": gains}


func _finish(won: bool) -> void:
	phase = "end"
	ready = {}
	var title := "Through the gate" if mode == "run" else "You won"
	var text := "Behind you the gate folds shut. Ahead there is nothing on any map, and two people who know how to run a ship." if mode == "run" else "All hands, both heads. That is how it is done."
	if not won:
		title = "Lost"
		text = "The ship goes quiet, room by room. Next time: turn the shield sooner, and shout louder."
	told = {"title": title, "text": text, "gains": [], "won": won}


func _go_on_if_ready() -> void:
	if crew.all(func(p: int) -> bool: return ready.get(p, false)):
		_go_on()


func _go_on() -> void:
	ready = {}
	if _next_fight != "":
		var sector := _next_fight
		_next_fight = ""
		_fly(sector)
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
	if what.has("plates"):
		ship.plates += int(what.plates)
		lines.append("%+d hull plate" % what.plates)
	if what.has("broken"):
		broken += int(what.broken)
		lines.append("Something aboard is broken")
	if what.has("fight"):
		_next_fight = what.fight
		lines.append(Sectors.ALL[what.fight].name)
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
	for i in 3:
		ids.append(_any_item(ids))
	shop = {"offers": [{"id": "repair", "price": 8}, {"id": "plate", "price": 5}], "marks": {}, "sells": {}}
	for id: String in ids:
		shop.offers.append({"id": id, "price": int(Items.get_item(id).price)})
	if Ships.next_part(ship.id, ship.grown) != "":
		shop.offers.append({"id": "grow", "price": Ships.GROW.price})


## A thing is bought as soon as both have marked it.
func _mark(n: int, i: int) -> void:
	if i < 0 or i >= shop.offers.size() or shop.offers[i].has("sold"):
		return
	var offer: Dictionary = shop.offers[i]
	if not _both(shop.marks, i, n) or scrap < offer.price:
		return
	if offer.id == "repair":
		if ship.hull >= ship.hull_max:
			return
		ship.hull = mini(ship.hull_max, ship.hull + 6)
	elif offer.id == "plate":
		ship.plates += 1
	elif offer.id == "grow":
		ship.grown += 1
		if Ships.next_part(ship.id, ship.grown) == "":
			offer["sold"] = true
	else:
		offer["sold"] = true
		cargo.append(offer.id)
	scrap -= offer.price


## Out of the hold, for good.
func _sell(n: int, item: String) -> void:
	if cargo.has(item) and _both(shop.sells, item, n):
		cargo.erase(item)
		scrap += Items.resale(item)


## Sets or takes back somebody's mark. True, and all marks are gone, as soon as everybody aboard has set theirs.
func _both(all: Dictionary, what: Variant, n: int) -> bool:
	var marks: Array = all.get(what, [])
	if marks.has(n):
		marks.erase(n)
	else:
		marks.append(n)
	all[what] = marks
	if marks.size() < crew.size():
		return false
	all[what] = []
	return true


## Puts an item from the hold into a slot, or takes out what is in there (item ""). False if it does not go.
func fit(slot: String, item: String) -> bool:
	var data := Ships.get_ship(ship.id, ship.grown)
	if not Ships.slots(data).has(slot):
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
		if phase == "shop":
			shop.sells.erase(item)
	if ship.fit.has(slot):
		cargo.append(ship.fit[slot])
	ship.fit = next
	return true


## What the pages between the flights show. The flight itself is read directly.
func view() -> Dictionary:
	var out := {"phase": phase, "mode": mode, "solo": solo(), "crew": crew, "ship": ship, "cargo": cargo, "scrap": scrap, "coin": coin, "flights": flights}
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
		"flight":
			out.ship = {"id": ship.id}
	return out
