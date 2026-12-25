class_name Flight extends RefCounted
## One sector, in real time: the ship with its crew inside, and everything that flies around it. No nodes; screens and bots read the fields.
##
## Two spaces: the crew walks in tiles of the floor plan, everything else is in world pixels. `tile_to_world` leads from one to the other.
## The ship never turns, only its parts do: guns, shield, thrust.
##
## Input comes in through `hands` (stick and held button, every frame) and `press()` (main, back, auto).
## `back` takes a station and leaves it again, but not twice within `SEAT_WAIT`. `main` does the work: fire, dash, burst, repair, mend.
## `auto` leaves too, but the station goes on by itself for a while (`AUTO_TIME`); after that the same person has to wait (`AUTO_WAIT`).
## The advice functions (`helm_advice`, `gun_advice`, `guard_advice`) are the autopilot, and the bots use them as well.
##
## Broken stations are mended by holding main; letting go while the needle is in the bright part (`SWEET`) saves a lot of time.
##
## The nova is the one job for both: it charges slowly, then one sits down at the core and enters four directions with the stick, which can only
## be read at the lever at the other end of the ship; then both hold main. Alone, everything happens at the core.
##
## What there is to see or hear is appended to `fx` as {k, at, ...}; the screen empties the list.

const TILE := 38.0
const WALK := 4.6
const NEEDLE := 1.0              ## Seconds the needle takes around the ring while somebody repairs.
const SWEET := 0.2               ## Width of the bright part, as a share of the ring.
const SWEET_GAIN := 1.0          ## Seconds of work saved by a hit.
## The nova is full after so many seconds, or so much damage dealt, or a mix of both. `hold` together, then `hit` everything within `reach`.
const NOVA := {"seconds": 140.0, "damage": 350.0, "hold": 1.1, "hit": 34.0, "reach": 950.0, "stun": 2.5}
const WAYS := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
const STURDY := ["patch", "core", "lever"]    ## Stations that never break.
const REPAIR := 3.0              ## Seconds one person needs to mend a station.
const PATCH := 1.7               ## Seconds for one plate at the workshop.
const PATCH_HULL := 3
const SEAT_WAIT := 1.0           ## Seconds after sitting down or getting up before the next change.
const AUTO_TIME := 10.0
const AUTO_WAIT := 24.0
const ACCEL := 560.0
const DRAG := 1.9
const DASH := {"time": 0.32, "speed": 760.0, "wait": 5.0}
const BURST := {"time": 1.5, "wait": 13.0}
const SHIELD_TURN := 5.5         ## Radians per second.
const GUN_TURN := 4.2
const BREAK_AFTER := 5.0         ## So much damage, and a station breaks.
const LOST_AT := 1300.0          ## Foes this far behind give up and sleep.
const DOCK := 3.0                ## Seconds next to a pod until it is aboard.
const GRACE := 0.45             ## After a hit nothing else counts for a moment.
const SKIN := 0.32               ## The hull reaches this far beyond the floor, in tiles.

var rng := RandomNumberGenerator.new()
var ship: Dictionary             ## Shared with `Run`: id, hull, hull_max, fit, plates.
var lay: ShipLayout
var data: Dictionary
var sector: Dictionary
var solo := false
var time := 0.0
var result := ""                 ## "", won, lost
var over := 0.0                  ## Seconds since the end.
var scrap := 0

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var thrust := Vector2.ZERO
var ring := 0.0                  ## Radius of the shield.
var crew: Dictionary = {}        ## n -> {pos, seat, seat_wait, denied (counts down after a press that came too early), work, auto_wait, face, walked, needle, sweet (start of the bright part, -1 = not repairing), flick}
var hands: Dictionary = {}       ## n -> {stick, main}
var stations: Dictionary = {}    ## name -> {broken (work left, 0 = fine), auto (seconds left), by}
var guns: Dictionary = {}        ## name -> {id, at, angle, face, arc, wait, charge}
var shield := {"angle": 0.0, "arc": 1.0, "burst": 0.0, "wait": 0.0}
var dash := {"left": 0.0, "wait": 0.0, "way": Vector2.RIGHT}

var nova := {"charge": 0.0, "code": [], "done": 0, "hold": 0.0}    ## `code`: indices into `WAYS`; `done`: how many are entered.

var foes: Array = []
var shots: Array = []            ## {pos, vel, r, dmg, ours, left, gap, ...}
var rocks: Array = []            ## {pos, vel, r, hp, turn}
var pods: Array = []             ## {pos, shut (crystal left), dock (0..1), home}
var loot: Array = []             ## {pos, vel, kind, n}
var clouds: Array = []           ## {pos, r, left}
var beams: Array = []            ## Only to look at: {from, to, t, wide}
var gate := Vector2.INF
var stage := "pods"              ## pods, boss, gate
var pods_home := 0
var fx: Array = []
var headline := {"say": "", "line": "", "t": 0.0}

var _tiles: PackedVector2Array = []  ## Middle of every floor tile, in pixels from the middle of the ship.
var _strain := 0.0
var _grace := 0.0
var _calm := 0.0                 ## Seconds until something may break again.
var _flow_in := 7.0
var _cloud_in := 0.0
var _quiet := 0.0                ## Short pause between pods and boss.


func _init(own_ship: Dictionary, sector_id: String, players: Array, rng_seed: int, broken := 0) -> void:
	rng.seed = rng_seed
	ship = own_ship
	lay = ShipLayout.of(ship.id)
	data = lay.data
	sector = Sectors.ALL[sector_id]
	for letter: String in lay.rooms:
		for t: Vector2i in lay.rooms[letter]:
			_tiles.append((ShipLayout.centre(t) - Vector2(lay.size) * 0.5) * TILE)
	for t: Vector2 in _tiles:
		ring = maxf(ring, (t.abs() + Vector2(TILE, TILE) * 0.5).length() + TILE * 0.6)
	for station: String in lay.stations:
		stations[station] = {"broken": 0.0, "auto": 0.0, "by": 0}
	for i in data.mounts.size():
		var slot := "w%d" % i
		var mount: Dictionary = data.mounts[i]
		var face := deg_to_rad(mount.face)
		var at := ShipLayout.centre(lay.stations[slot])
		while lay.room_at(at) != "":
			at += Vector2.from_angle(face) * 0.1
		guns[slot] = {"id": ship.fit.get(slot, ""), "at": at + Vector2.from_angle(face) * 0.3, "angle": face, "face": face, "arc": deg_to_rad(mount.arc), "wait": 0.0, "charge": 0.0}
	shield.arc = deg_to_rad(data.shield) * (1.3 if has("capacitor") else 1.0)
	for n: int in players:
		join(n)
	solo = players.size() < 2
	_lay_out()
	for i in broken:
		var may := _breakable()
		_break(may[rng.randi() % may.size()])
	say(sector.name, sector.line)


func has(module: String) -> bool:
	return ship.fit.values().has(module)


func join(n: int) -> void:
	var start: String = {1: "helm", 2: "shield"}[n]
	crew[n] = {"pos": ShipLayout.centre(lay.stations[start]), "seat": "", "seat_wait": 0.0, "denied": 0.0, "work": 0.0, "auto_wait": 0.0, "face": 0.0, "walked": 0.0, "needle": 0.0, "sweet": -1.0, "flick": false}
	hands[n] = {"stick": Vector2.ZERO, "main": false}
	solo = crew.size() < 2


func drop(n: int) -> void:
	crew.erase(n)
	hands.erase(n)
	solo = crew.size() < 2


func say(text: String, line := "") -> void:
	headline = {"say": text, "line": line, "t": 0.0}


func note(k: String, at: Vector2, more := {}) -> void:
	if fx.size() > 300:
		fx.clear()                  # Nobody is watching.
	fx.append({"k": k, "at": at}.merged(more))


func tile_to_world(tile: Vector2) -> Vector2:
	return pos + (tile - Vector2(lay.size) * 0.5) * TILE


func world_to_tile(at: Vector2) -> Vector2:
	return (at - pos) / TILE + Vector2(lay.size) * 0.5


func toughness() -> float:
	return 0.7 if solo else 1.0


# --- The place -------------------------------------------------------------------------------------------------------------------------

func _lay_out() -> void:
	var size: float = sector.size
	for i in int(sector.pods):
		var way := Vector2.from_angle(TAU * i / sector.pods + rng.randf_range(-0.35, 0.35) + rng.seed % 7)
		var pod := {"pos": way * size * rng.randf_range(0.6, 0.84), "shut": 12.0 if i < int(sector.shut) else 0.0, "dock": 0.0, "home": false}
		pods.append(pod)
		for kind: String in sector.guards[i % sector.guards.size()]:
			var foe := spawn(kind, pod.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(110, 190))
			foe.asleep = true
	for i in int(sector.rocks):
		for tries in 12:
			var r := rng.randf_range(24, 82)
			var at := Vector2.from_angle(rng.randf() * TAU) * size * sqrt(rng.randf())
			if at.length() < 380.0 or rocks.any(func(o: Dictionary) -> bool: return o.pos.distance_to(at) < o.r + r + 30.0) or pods.any(func(p: Dictionary) -> bool: return p.pos.distance_to(at) < r + 80.0):
				continue
			rocks.append({"pos": at, "vel": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0, 14), "r": r, "hp": r * r / 260.0, "turn": rng.randf() * TAU, "seed": rng.randi() % 1000})
			break
	for i in int(sector.get("clouds", 0)):
		var at := Vector2.from_angle(rng.randf() * TAU) * size * rng.randf_range(0.35, 0.95)
		clouds.append({"pos": at, "r": rng.randf_range(80, 140), "left": INF})


func spawn(kind: String, at: Vector2) -> Dictionary:
	var info: Dictionary = Foes.ALL[kind]
	var hp: float = info.hp * (toughness() if info.has("boss") else 1.0)
	var foe := {"kind": kind, "pos": at, "vel": Vector2.ZERO, "r": info.r, "hp": hp, "hp_max": hp, "ion": 0.0, "burn": 0.0, "hurt": 0.0, "face": (pos - at).angle(),
		"t": rng.randf_range(0.5, 1.5), "do": "", "n": 0, "asleep": false, "side": 1.0 if rng.randf() < 0.5 else -1.0, "bump": 0.0, "aim": 0.0}
	foes.append(foe)
	return foe


## A point out of sight, rather ahead of the ship than behind it.
func _outside() -> Vector2:
	var way := Vector2.from_angle(rng.randf() * TAU) + vel.limit_length(200.0) / 200.0
	return pos + way.normalized() * rng.randf_range(760, 860)


func boss() -> Dictionary:
	for foe: Dictionary in foes:
		if Foes.ALL[foe.kind].has("boss"):
			return foe
	return {}


# --- Every tick ------------------------------------------------------------------------------------------------------------------------

func tick(dt: float) -> void:
	time += dt
	headline.t += dt
	for beam: Dictionary in beams:
		beam.t -= dt
	beams = beams.filter(func(b: Dictionary) -> bool: return b.t > 0.0)
	if result != "":
		over += dt
		if result == "won":
			pos += (gate - pos) * minf(1.0, dt * 3.0)
		else:
			vel *= exp(-DRAG * dt)
			pos += vel * dt
		return
	for n: int in crew:
		_crew(n, crew[n], hands[n], dt)
	_stations(dt)
	_nova(dt)
	_move(dt)
	_shield(dt)
	for slot: String in guns:
		_gun(slot, guns[slot], dt)
	_foes(dt)
	_shots(dt)
	_rocks(dt)
	_clouds(dt)
	_loot(dt)
	_goal(dt)


## Whoever sits at a station, 0 if nobody does.
func at_station(station: String) -> int:
	for n: int in crew:
		if crew[n].seat == station:
			return n
	return 0


func press(n: int, what: String) -> void:
	if result != "" or not crew.has(n):
		return
	var c: Dictionary = crew[n]
	match what:
		"main":
			if c.seat == "helm":
				_dash(hands[n].stick)
			elif c.seat == "shield":
				_burst()
		"back":
			if c.seat_wait > 0.0:
				c.denied = 0.25
				note("denied", tile_to_world(c.pos))
			elif c.seat == "":
				_sit(n, c)
			else:
				note("up", tile_to_world(c.pos))
				_get_up(c)
		"auto":
			if c.seat not in ["", "core"] and c.auto_wait <= 0.0:
				var s: Dictionary = stations[c.seat]
				s.auto = AUTO_TIME * (1.5 if has("chip") else 1.0) * (1.4 if solo else 1.0)
				s.by = n
				c.auto_wait = auto_wait_max()
				note("auto", tile_to_world(c.pos))
				_get_up(c)


func _get_up(c: Dictionary) -> void:
	c.seat = ""
	c.seat_wait = SEAT_WAIT


func auto_wait_max() -> float:
	return AUTO_WAIT * (0.7 if has("chip") else 1.0) * (0.6 if solo else 1.0)


func _sit(n: int, c: Dictionary) -> void:
	var station := lay.station_at(c.pos)
	if station == "core" and nova.charge >= 1.0 and at_station("core") == 0:
		nova.code = range(4).map(func(_i: int) -> int: return rng.randi() % 4)
		nova.done = 0
		nova.hold = 0.0
		c.flick = false
	elif station in ["", "patch", "core", "lever"] or stations[station].broken > 0.0 or at_station(station) != 0 or (guns.has(station) and guns[station].id == ""):
		return
	c.seat = station
	c.seat_wait = SEAT_WAIT
	c.sweet = -1.0
	c.pos = ShipLayout.centre(lay.stations[station])
	stations[station].auto = 0.0
	note("sit", tile_to_world(c.pos), {"n": n})


func _crew(n: int, c: Dictionary, hand: Dictionary, dt: float) -> void:
	c.auto_wait = maxf(0.0, c.auto_wait - dt)
	c.seat_wait = maxf(0.0, c.seat_wait - dt)
	c.denied = maxf(0.0, c.denied - dt)
	var stick: Vector2 = hand.stick
	if c.seat != "":
		if stick.length() > 0.3:
			c.face = stick.angle()
		if c.seat == "core":
			_enter_code(c, stick)
		return
	if stick.length() > 0.1:
		var before: Vector2 = c.pos
		c.pos = lay.slide(c.pos, stick.limit_length(1.0) * WALK * dt)
		c.walked += before.distance_to(c.pos)
		c.face = lerp_angle(c.face, stick.angle(), minf(1.0, dt * 14.0))
	var station := lay.station_at(c.pos)
	if station == "" or stations[station].broken <= 0.0:
		c.sweet = -1.0
	elif c.sweet >= 0.0 and not hand.main:
		_let_go(c, station)
	if hand.main and station != "" and stations[station].broken > 0.0:
		if c.sweet < 0.0:
			c.sweet = rng.randf_range(0.45, 0.7)
			c.needle = 0.0
		c.needle = fmod(c.needle + dt / NEEDLE, 1.0)
		stations[station].broken -= dt
		c.work = 1.0 - stations[station].broken / REPAIR
		if stations[station].broken <= 0.0:
			_mended(station)
	elif hand.main and station == "patch" and ship.plates > 0 and ship.hull < ship.hull_max:
		c.work += dt / (PATCH * (0.7 if has("press") else 1.0))
		if c.work >= 1.0:
			c.work = 0.0
			ship.plates -= 1
			ship.hull = mini(ship.hull_max, ship.hull + PATCH_HULL + int(has("press")))
			note("patch", tile_to_world(c.pos))
	else:
		c.work = 0.0


func _let_go(c: Dictionary, station: String) -> void:
	if c.needle >= c.sweet and c.needle <= c.sweet + SWEET:
		stations[station].broken = maxf(0.0, stations[station].broken - SWEET_GAIN)
		note("sweet", tile_to_world(c.pos))
		if stations[station].broken <= 0.0:
			_mended(station)
	c.sweet = -1.0


# --- The nova --------------------------------------------------------------------------------------------------------------------------

## Whoever can read the code: the one at the lever while the other sits at the core. Alone, the one at the core. 0 if nobody.
func nova_reader() -> int:
	var enters := at_station("core")
	if enters == 0:
		return 0
	if solo:
		return enters
	for n: int in crew:
		if n != enters and crew[n].seat == "" and lay.station_at(crew[n].pos) == "lever":
			return n
	return 0


## One flick of the stick is one direction; it has to come back to the middle in between. A mistake starts the row again.
func _enter_code(c: Dictionary, stick: Vector2) -> void:
	if stick.length() < 0.4:
		c.flick = true
	elif stick.length() > 0.65 and c.flick and nova.done < 4:
		c.flick = false
		var way := WAYS[nova.code[nova.done]] as Vector2
		if stick.normalized().dot(way) > 0.8:
			nova.done += 1
			note("nova_armed" if nova.done == 4 else "nova_key", tile_to_world(c.pos))
		else:
			nova.done = 0
			note("nova_wrong", tile_to_world(c.pos))


func _nova(dt: float) -> void:
	_charge(dt / NOVA.seconds)
	var enters := at_station("core")
	if enters == 0:
		nova.done = 0
		nova.hold = 0.0
		return
	var other := nova_reader()
	if nova.done == 4 and other and hands[enters].main and hands[other].main:
		nova.hold += dt / NOVA.hold
		if nova.hold >= 1.0:
			_fire_nova(enters)
	else:
		nova.hold = maxf(0.0, nova.hold - dt * 2.0)


func _charge(by: float) -> void:
	if nova.charge < 1.0:
		nova.charge = minf(1.0, nova.charge + by)
		if nova.charge >= 1.0:
			say("The nova is ready", "One to the core, one to the lever." if not solo else "To the core.")
			note("nova_ready", pos)


func _fire_nova(enters: int) -> void:
	nova.charge = 0.0
	nova.done = 0
	nova.hold = 0.0
	crew[enters].seat = ""
	note("nova", pos)
	shots = shots.filter(func(s: Dictionary) -> bool: return s.ours)
	for foe: Dictionary in foes:
		if foe.pos.distance_to(pos) < NOVA.reach + foe.r:
			foe.asleep = false
			foe.hp -= NOVA.hit
			foe.hurt = 0.3
			foe.ion = maxf(foe.ion, NOVA.stun)
	for rock: Dictionary in rocks:
		if rock.pos.distance_to(pos) < NOVA.reach * 0.6:
			rock.hp -= 14.0
	for pod: Dictionary in pods:
		if pod.shut > 0.0 and pod.pos.distance_to(pos) < NOVA.reach:
			_open_pod(pod, 99.0)


func _mended(station: String) -> void:
	stations[station].broken = 0.0
	note("fixed", tile_to_world(ShipLayout.centre(lay.stations[station])))


func _stations(dt: float) -> void:
	_calm = maxf(0.0, _calm - dt)
	_grace = maxf(0.0, _grace - dt)
	for station: String in stations:
		var s: Dictionary = stations[station]
		if s.auto > 0.0:
			s.auto -= dt
			if s.auto <= 0.0:
				note("auto_off", tile_to_world(ShipLayout.centre(lay.stations[station])))
		if s.broken > 0.0 and has("drone"):
			s.broken -= dt * 0.2
			if s.broken <= 0.0:
				_mended(station)


# --- Flying ----------------------------------------------------------------------------------------------------------------------------

func _move(dt: float) -> void:
	dash.wait = maxf(0.0, dash.wait - dt)
	var n := at_station("helm")
	thrust = Vector2.ZERO
	if n:
		thrust = Vector2(hands[n].stick).limit_length(1.0)
	elif stations.helm.auto > 0.0:
		thrust = helm_advice() * 0.8
	vel += thrust * ACCEL * float(data.speed) * dt
	if pos.length() > sector.size:
		vel -= pos.normalized() * (pos.length() - sector.size) * 5.0 * dt
	vel *= exp(-DRAG * dt)
	if dash.left > 0.0:
		dash.left -= dt
		vel = dash.way * DASH.speed * clampf(dash.left / DASH.time + 0.35, 0.0, 1.0)
	pos += vel * dt


func _dash(stick: Vector2) -> void:
	if dash.wait > 0.0:
		return
	dash.way = stick.normalized() if stick.length() > 0.2 else (vel.normalized() if vel.length() > 20.0 else Vector2.RIGHT)
	dash.left = DASH.time
	dash.wait = DASH.wait * (0.5 if has("thrusters") else 1.0)
	note("dash", pos)


func _shield(dt: float) -> void:
	shield.wait = maxf(0.0, shield.wait - dt)
	shield.burst = maxf(0.0, shield.burst - dt)
	var turn := SHIELD_TURN * (1.4 if has("capacitor") else 1.0)
	var n := at_station("shield")
	if n and hands[n].stick.length() > 0.3:
		shield.angle = rotate_toward(shield.angle, hands[n].stick.angle(), turn * dt)
	elif not n and stations.shield.auto > 0.0:
		var want := guard_advice()
		if not is_nan(want):
			shield.angle = rotate_toward(shield.angle, want, turn * 0.6 * dt)


func _burst() -> void:
	if shield.wait > 0.0:
		return
	shield.burst = BURST.time
	shield.wait = BURST.wait
	note("burst", pos)
	shots = shots.filter(func(s: Dictionary) -> bool: return s.ours or s.pos.distance_to(pos) > ring * 1.9)
	for foe: Dictionary in foes:
		var gap: Vector2 = foe.pos - pos
		if gap.length() < ring * 2.2 + foe.r and not Foes.ALL[foe.kind].has("boss"):
			foe.vel += gap.normalized() * 620.0


## Is that direction covered by the shield?
func covered(angle: float) -> bool:
	if stations.shield.broken > 0.0:
		return false
	return shield.burst > 0.0 or absf(angle_difference(angle, shield.angle)) <= shield.arc * 0.5


## How far a point is from the hull (0 on it), and the tile that is nearest to it.
func hull_gap(at: Vector2) -> Array:
	var best := INF
	var where := Vector2.ZERO
	var half := Vector2(TILE, TILE) * (0.5 + SKIN)
	var from := at - pos
	for t: Vector2 in _tiles:
		var d := ((from - t).abs() - half).max(Vector2.ZERO).length_squared()
		if d < best:
			best = d
			where = t
			if d == 0.0:
				break
	return [sqrt(best), where]


func hurt(dmg: float, at: Vector2, by: String) -> void:
	if dash.left > 0.0 or result != "" or _grace > 0.0:
		return
	_grace = GRACE
	ship.hull = maxi(0, ship.hull - int(dmg))
	_strain += dmg
	note("hit", at, {"dmg": dmg, "by": by})
	if ship.hull <= 0:
		result = "lost"
		note("lost", pos)
		return
	if _strain >= BREAK_AFTER and _calm <= 0.0:
		var from := world_to_tile(at)
		var whole := lay.stations.keys().filter(func(s: String) -> bool: return stations[s].broken <= 0.0 and s not in STURDY)
		if whole.size() <= _breakable().size() - 2:
			return                  # Two broken at once are enough.
		whole.sort_custom(func(a: String, b: String) -> bool: return from.distance_to(ShipLayout.centre(lay.stations[a])) < from.distance_to(ShipLayout.centre(lay.stations[b])))
		_break(whole[0])


func _breakable() -> Array:
	return lay.stations.keys().filter(func(s: String) -> bool: return s not in STURDY)


func _break(station: String) -> void:
	_strain = 0.0
	_calm = 10.0
	stations[station].broken = REPAIR
	stations[station].auto = 0.0
	for n: int in crew:
		if crew[n].seat == station:
			crew[n].seat = ""
	note("broken", tile_to_world(ShipLayout.centre(lay.stations[station])), {"what": station})


# --- Guns ------------------------------------------------------------------------------------------------------------------------------

func gun_at(slot: String) -> Vector2:
	return tile_to_world(guns[slot].at)


func _clamp_gun(gun: Dictionary, angle: float) -> float:
	return gun.face + clampf(angle_difference(gun.face, angle), -gun.arc, gun.arc)


func _gun(slot: String, gun: Dictionary, dt: float) -> void:
	gun.wait = maxf(0.0, gun.wait - dt)
	if gun.id == "":
		return
	var n := at_station(slot)
	var fire := false
	var own := 1.0
	if n:
		var stick: Vector2 = hands[n].stick
		if stick.length() > 0.3:
			_turn_gun(gun, _clamp_gun(gun, stick.angle()), dt)
		fire = hands[n].main
	elif stations[slot].auto > 0.0:
		var advice := gun_advice(slot)
		if advice.has("angle"):
			_turn_gun(gun, advice.angle, dt)
			fire = absf(angle_difference(gun.angle, advice.angle)) < 0.12
		own = 0.65
	var weapon: Dictionary = Items.WEAPONS[gun.id]
	var speed := own * (1.25 if has("loader") else 1.0)
	if weapon.has("charge"):
		if fire and gun.wait <= 0.0:
			gun.charge += dt * speed / weapon.charge
			if gun.charge >= 1.0:
				gun.charge = 0.0
				gun.wait = weapon.every / speed
				_beam(slot, gun, weapon)
		else:
			gun.charge = maxf(0.0, gun.charge - dt * 2.0)
	elif fire and gun.wait <= 0.0:
		gun.wait = weapon.every / speed
		var angle := _assisted(slot, gun, weapon)
		var way := Vector2.from_angle(angle + rng.randf_range(-0.02, 0.02))
		var from := gun_at(slot) + way * 16.0
		shots.append({"pos": from, "vel": way * weapon.speed + vel * 0.3, "r": weapon.r, "dmg": weapon.dmg, "ours": true, "left": weapon.reach / weapon.speed, "gun": gun.id})
		note("shoot", from, {"gun": gun.id})


func _turn_gun(gun: Dictionary, to: float, dt: float) -> void:
	# Through its own arc, never across the ship.
	var now := angle_difference(gun.face, gun.angle)
	var goal := angle_difference(gun.face, to)
	if gun.arc >= PI - 0.01:
		gun.angle = rotate_toward(gun.angle, to, GUN_TURN * dt)
	else:
		gun.angle = gun.face + move_toward(now, goal, GUN_TURN * dt)


## A shot that is nearly right goes where it should: sticks, keys and thumbs are not mice.
func _assisted(slot: String, gun: Dictionary, weapon: Dictionary) -> float:
	var best: float = gun.angle
	var least := 0.2
	for foe: Dictionary in foes:
		var want := _lead(gun_at(slot), foe, weapon)
		var off := absf(angle_difference(gun.angle, want))
		if off < least and foe.pos.distance_to(gun_at(slot)) < weapon.reach + foe.r:
			least = off
			best = want
	return best


func _lead(from: Vector2, foe: Dictionary, weapon: Dictionary) -> float:
	var speed: float = weapon.speed if weapon.speed > 0.0 else 100000.0
	var ahead: float = from.distance_to(foe.pos) / speed
	return (foe.pos + (foe.vel - vel * 0.3) * ahead - from).angle()


func _beam(slot: String, gun: Dictionary, weapon: Dictionary) -> void:
	var from := gun_at(slot)
	var way := Vector2.from_angle(_assisted(slot, gun, weapon))
	var to: Vector2 = from + way * weapon.reach
	beams.append({"from": from, "to": to, "t": 0.22, "wide": weapon.r})
	note("shoot", from, {"gun": gun.id})
	for foe: Dictionary in foes:
		var near := Geometry2D.get_closest_point_to_segment(foe.pos, from, to)
		if near.distance_to(foe.pos) < foe.r + weapon.r:
			strike(foe, weapon.dmg, near, weapon, way)
	for rock: Dictionary in rocks:
		if Geometry2D.get_closest_point_to_segment(rock.pos, from, to).distance_to(rock.pos) < rock.r + weapon.r:
			rock.hp -= weapon.dmg
	for pod: Dictionary in pods:
		if pod.shut > 0.0 and Geometry2D.get_closest_point_to_segment(pod.pos, from, to).distance_to(pod.pos) < 40.0:
			_open_pod(pod, weapon.dmg)


# --- Shots -----------------------------------------------------------------------------------------------------------------------------

func shoot(by: Dictionary, from: Vector2, angle: float, speed: float, r := 7.0, dmg := 1, life := 5.0) -> void:
	shots.append({"pos": from, "vel": Vector2.from_angle(angle) * speed, "r": r, "dmg": dmg, "ours": false, "left": life, "by": by.kind, "gap": from.distance_to(pos)})


func _shots(dt: float) -> void:
	for s: Dictionary in shots:
		s.left -= dt
		s.pos += s.vel * dt
		for rock: Dictionary in rocks:
			if rock.pos.distance_squared_to(s.pos) < (rock.r + s.r * 0.5) * (rock.r + s.r * 0.5):
				if s.ours:
					rock.hp -= s.dmg
				_burst_shot(s)
				break
		if s.left <= 0.0:
			if s.ours and Items.WEAPONS[s.gun].has("area") and not s.has("done"):
				_burst_shot(s)
			continue
		if s.ours:
			_our_shot(s)
		else:
			_their_shot(s)
	shots = shots.filter(func(s: Dictionary) -> bool: return s.left > 0.0)


## The shot ends here, and takes its blast with it.
func _burst_shot(s: Dictionary) -> void:
	s.left = 0.0
	s["done"] = true
	note("spark", s.pos, {"ours": s.ours})
	if not s.ours or not Items.WEAPONS[s.gun].has("area"):
		return
	var weapon: Dictionary = Items.WEAPONS[s.gun]
	note("boom", s.pos, {"r": weapon.area})
	for foe: Dictionary in foes:
		if foe != s.get("met") and foe.pos.distance_to(s.pos) < weapon.area + foe.r:
			strike(foe, weapon.dmg * 0.7, s.pos, weapon, foe.pos - s.pos)
	for rock: Dictionary in rocks:
		if rock.pos.distance_to(s.pos) < weapon.area + rock.r:
			rock.hp -= weapon.dmg * 0.7


func _our_shot(s: Dictionary) -> void:
	for foe: Dictionary in foes:
		if foe.pos.distance_squared_to(s.pos) < (foe.r + s.r) * (foe.r + s.r):
			s["met"] = foe
			strike(foe, s.dmg, s.pos, Items.WEAPONS[s.gun], s.vel)
			_burst_shot(s)
			return
	for pod: Dictionary in pods:
		if pod.shut > 0.0 and pod.pos.distance_to(s.pos) < 40.0:
			_open_pod(pod, s.dmg)
			_burst_shot(s)
			return


func _their_shot(s: Dictionary) -> void:
	var gap: Vector2 = s.pos - pos
	var far := gap.length()
	var before: float = s.gap
	s.gap = far
	if far > ring + s.r + 40.0:
		return
	if far <= ring + s.r and before > ring - 14.0 and covered(gap.angle()):
		s.left = 0.0
		note("block", pos + gap.normalized() * ring)
		return
	if far > ring:
		return
	if hull_gap(s.pos)[0] <= s.r * 0.6:
		s.left = 0.0
		hurt(s.dmg, s.pos, s.by)


# --- Foes ------------------------------------------------------------------------------------------------------------------------------

func strike(foe: Dictionary, dmg: float, at: Vector2, weapon: Dictionary, way: Vector2) -> void:
	foe.asleep = false
	if foe.kind == "warden" and absf(angle_difference((at - foe.pos).angle(), foe.aim)) < FoeMind.ARMOUR * 0.5:
		note("ping", at)
		return
	foe.hp -= dmg
	_charge(dmg / NOVA.damage)
	foe.hurt = 0.12
	var big: bool = Foes.ALL[foe.kind].has("boss")
	foe.ion = maxf(foe.ion, weapon.get("ion", 0.0) * (0.3 if big else 1.0))
	foe.burn = maxf(foe.burn, weapon.get("burn", 0.0))
	if not big:
		foe.vel += way.normalized() * minf(140.0, dmg * 26.0)
	note("foe_hit", at)


func _foes(dt: float) -> void:
	for foe: Dictionary in foes.duplicate():
		if foe.hp <= 0.0:
			continue
		foe.hurt = maxf(0.0, foe.hurt - dt)
		foe.bump = maxf(0.0, foe.bump - dt)
		if foe.burn > 0.0:
			foe.burn -= dt
			foe.hp -= 1.4 * dt
		var gap: Vector2 = foe.pos - pos
		if foe.asleep:
			foe.asleep = gap.length() > 620.0
			continue
		if gap.length() > LOST_AT and not Foes.ALL[foe.kind].has("boss"):
			foe.asleep = true       # Left behind.
			continue
		if foe.ion > 0.0:
			foe.ion -= dt
			foe.vel *= exp(-3.0 * dt)
		else:
			FoeMind.think(self, foe, dt)
		foe.pos += foe.vel * dt
		_ram(foe, dt)
	for foe: Dictionary in foes:
		if foe.hp <= 0.0:
			_fall(foe)
	foes = foes.filter(func(f: Dictionary) -> bool: return f.hp > 0.0)


## Foes meet the shield first, then the hull.
func _ram(foe: Dictionary, dt: float) -> void:
	var gap: Vector2 = foe.pos - pos
	var far := gap.length()
	if far > ring + foe.r:
		return
	var out := gap.normalized() if far > 1.0 else Vector2.RIGHT
	var big: bool = Foes.ALL[foe.kind].has("boss")
	if covered(gap.angle()) and far > ring * 0.6:
		foe.pos = pos + out * (ring + foe.r)
		if foe.bump <= 0.0:
			foe.bump = 0.4
			note("block", pos + out * ring)
			foe.vel = out * 260.0 + vel
			if big:
				vel -= out * 260.0
			else:
				foe.hp -= 2.0
				foe.hurt = 0.12
		return
	if hull_gap(foe.pos)[0] > foe.r * 0.8:
		return
	foe.pos += out * 60.0 * dt
	foe.vel += out * 900.0 * dt
	if foe.bump <= 0.0:
		foe.bump = 0.9
		hurt(Foes.ALL[foe.kind].touch, foe.pos, foe.kind + " ram")
		foe.vel = out * 300.0 + vel
		if big:
			vel -= out * 300.0
		else:
			foe.hp -= 3.0


func _fall(foe: Dictionary) -> void:
	var info: Dictionary = Foes.ALL[foe.kind]
	note("boom", foe.pos, {"r": foe.r * 1.7, "foe": foe.kind})
	if foe.kind == "mine":
		FoeMind.mine_bursts(self, foe)
	var n := int(info.scrap) + int(rng.randf() < fmod(info.scrap, 1.0))
	while n > 0:
		var part := mini(n, 4)
		n -= part
		drop_loot("scrap", part, foe.pos)
	if rng.randf() < info.plate:
		drop_loot("plate", 1, foe.pos)


func drop_loot(kind: String, n: int, at: Vector2) -> void:
	loot.append({"pos": at, "vel": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30, 110), "kind": kind, "n": n, "t": rng.randf() * TAU})


# --- Rocks, clouds, loot ---------------------------------------------------------------------------------------------------------------

func _rocks(dt: float) -> void:
	for rock: Dictionary in rocks:
		rock.pos += rock.vel * dt
		rock.vel *= exp(-0.5 * dt)
		var gap: Vector2 = rock.pos - pos
		if gap.length() < ring + rock.r:
			var near := hull_gap(rock.pos)
			if near[0] < rock.r:
				var out := gap.normalized()
				var into: float = (vel - rock.vel).dot(out)
				rock.pos += out * (rock.r - near[0])
				if into > 0.0:
					var heavy: float = clampf(rock.r / 70.0, 0.15, 1.0)
					vel -= out * into * 1.25 * heavy
					rock.vel += out * into * 0.75
					if into > 235.0 and rock.r > 40.0:
						hurt(1, rock.pos - out * rock.r, "rock")
					elif into > 60.0:
						note("bump", rock.pos - out * rock.r)
		if rock.hp <= 0.0:
			note("boom", rock.pos, {"r": rock.r * 1.2, "rock": true})
			if rock.r > 46.0:
				for i in 2:
					var r: float = rock.r * 0.5
					var way := Vector2.from_angle(rng.randf() * TAU)
					rocks.append({"pos": rock.pos + way * r, "vel": way * 70.0, "r": r, "hp": r * r / 260.0, "turn": rng.randf() * TAU, "seed": rng.randi() % 1000})
			if rng.randf() < 0.3:
				drop_loot("scrap", 1, rock.pos)
			if rng.randf() < 0.06:
				drop_loot("plate", 1, rock.pos)
	rocks = rocks.filter(func(r: Dictionary) -> bool: return r.hp > 0.0)


func _clouds(dt: float) -> void:
	_cloud_in = maxf(0.0, _cloud_in - dt)
	for cloud: Dictionary in clouds:
		cloud.left -= dt
		if _cloud_in <= 0.0 and cloud.pos.distance_to(pos) < cloud.r + ring * 0.55 and hull_gap(cloud.pos)[0] < cloud.r * 0.75:
			_cloud_in = 1.3
			hurt(1, cloud.pos, "cloud")
	clouds = clouds.filter(func(c: Dictionary) -> bool: return c.left > 0.0)


func _loot(dt: float) -> void:
	var pull := ring * (2.6 if has("scanner") else 1.7)
	for it: Dictionary in loot:
		var gap: Vector2 = pos - it.pos
		if gap.length() < pull:
			it.vel = it.vel.lerp(gap.normalized() * 420.0 + vel, minf(1.0, dt * 5.0))
		else:
			it.vel *= exp(-1.5 * dt)
		it.pos += it.vel * dt
		if gap.length() < ring * 0.55:
			it["home"] = true
			if it.kind == "scrap":
				scrap += it.n
			else:
				ship.plates += 1
			note("loot", it.pos, {"kind": it.kind, "n": it.n})
	loot = loot.filter(func(i: Dictionary) -> bool: return not i.has("home"))


func _open_pod(pod: Dictionary, dmg: float) -> void:
	pod.shut -= dmg
	note("ping", pod.pos)
	if pod.shut <= 0.0:
		note("boom", pod.pos, {"r": 60.0, "rock": true})


# --- The way through -------------------------------------------------------------------------------------------------------------------

func _goal(dt: float) -> void:
	_flow_in -= dt
	if stage != "gate" and _flow_in <= 0.0:
		_flow_in = sector.flow[0] * (1.4 if solo else 1.0) * (1.6 if stage == "boss" and sector.pods > 0 else 1.0)
		if foes.filter(func(f: Dictionary) -> bool: return not f.asleep).size() < int(sector.most * toughness()):
			var from := _outside()
			for kind: String in sector.flow[1][rng.randi() % sector.flow[1].size()]:
				spawn(kind, from + Vector2.from_angle(rng.randf() * TAU) * 60.0)
	match stage:
		"pods":
			for pod: Dictionary in pods:
				if pod.home or pod.shut > 0.0:
					continue
				if pod.pos.distance_to(pos) > ring * 1.25:
					pod.dock = maxf(0.0, pod.dock - dt * 0.5)
					continue
				pod.dock += dt / DOCK
				if pod.dock >= 1.0:
					pod.home = true
					pods_home += 1
					note("pod", pod.pos)
					drop_loot("plate", 1, pod.pos)
					if pods_home < pods.size():
						say("Pod aboard", "%d of %d" % [pods_home, pods.size()])
			if pods_home >= pods.size():
				_quiet += dt
				if _quiet > 2.0:
					if sector.boss:
						stage = "boss"
						spawn(sector.boss, _outside())
						say(Foes.ALL[sector.boss].name, Foes.ALL[sector.boss].line)
						note("boss", pos)
					else:
						_open_gate()
		"boss":
			if boss().is_empty():
				_open_gate()
		"gate":
			if gate.distance_to(pos) < 80.0:
				result = "won"
				note("won", pos)


func _open_gate() -> void:
	stage = "gate"
	gate = pos + (-pos).normalized() * 700.0 if pos.length() > 300.0 else pos + Vector2(700, 0)
	rocks = rocks.filter(func(r: Dictionary) -> bool: return r.pos.distance_to(gate) > r.r + 200.0)
	say("The gate is open", "Mend what you can, then fly in.")
	note("gate", gate)


# --- The autopilot ---------------------------------------------------------------------------------------------------------------------

## Where to steer: towards the next goal, away from what hurts.
func helm_advice() -> Vector2:
	var goal := pos
	var keep := 0.0                 # How far to stay away from it.
	var foe := boss()
	if stage == "gate":
		goal = gate
	elif not foe.is_empty():
		keep = 360.0
		goal = foe.pos
		if foe.kind == "warden":
			# To the side that is not armoured.
			goal = foe.pos + Vector2.from_angle(foe.aim + PI) * 380.0
			keep = 0.0
	elif stage == "pods":
		var least := INF
		for pod: Dictionary in pods:
			if not pod.home and pod.pos.distance_to(pos) < least:
				least = pod.pos.distance_to(pos)
				goal = pod.pos
				keep = 250.0 if pod.shut > 0.0 else 0.0
	var gap := goal - pos
	var want := gap.normalized() * clampf((gap.length() - keep) / 120.0, -1.0, 1.0)
	var heading := want if want.length() > 0.3 else gap
	if keep > 0.0 and absf(gap.length() - keep) < 90.0:
		want += gap.normalized().orthogonal() * 0.6
	for rock: Dictionary in rocks:
		var off: Vector2 = pos + vel * 0.45 - rock.pos
		var room: float = off.length() - rock.r - ring
		if room < 50.0:
			var out := off.normalized()
			want += (out + out.orthogonal() * signf(out.orthogonal().dot(heading) + 0.01) * 0.8) * clampf((50.0 - room) / 60.0, 0.0, 1.6)
	for cloud: Dictionary in clouds:
		var off: Vector2 = pos + vel * 0.4 - cloud.pos
		var room: float = off.length() - cloud.r - ring * 0.8
		if room < 40.0:
			want += (off.normalized() + off.normalized().orthogonal() * 0.5) * clampf((40.0 - room) / 60.0, 0.0, 1.8)
	for s: Dictionary in shots:
		if s.ours:
			continue
		var off: Vector2 = pos - s.pos
		var closing: Vector2 = s.vel - vel
		var t := clampf(off.dot(closing) / maxf(1.0, closing.length_squared()), 0.0, 1.2)
		var miss := off - closing * t
		if t > 0.0 and miss.length() < ring:
			want += miss.normalized() * 0.35 * (1.2 - t)
	for other: Dictionary in foes:
		var off: Vector2 = pos - other.pos
		var room: float = off.length() - other.r - ring
		if other.kind != "mite" and room < 90.0:
			want += off.normalized() * (90.0 - room) / 90.0
	return want.limit_length(1.0)


## The best target of a gun: {angle, foe}, or {} if there is none in its arc.
func gun_advice(slot: String) -> Dictionary:
	var gun: Dictionary = guns[slot]
	if gun.id == "":
		return {}
	var weapon: Dictionary = Items.WEAPONS[gun.id]
	var from := gun_at(slot)
	var best := {}
	var least := INF
	for foe: Dictionary in foes:
		var far: float = foe.pos.distance_to(from) - foe.r
		if far > weapon.reach or foe.asleep:
			continue
		if foe.kind == "warden" and absf(angle_difference((from - foe.pos).angle(), foe.aim)) < FoeMind.ARMOUR * 0.5:
			continue
		var angle := _lead(from, foe, weapon)
		if absf(angle_difference(gun.face, angle)) > gun.arc:
			continue
		if far < least:
			least = far
			best = {"angle": angle, "far": far}
	if best.is_empty():
		for pod: Dictionary in pods:
			var angle: float = (pod.pos - from).angle()
			if pod.shut > 0.0 and pod.pos.distance_to(from) < weapon.reach and absf(angle_difference(gun.face, angle)) <= gun.arc:
				best = {"angle": angle, "far": 500.0}
	return best


## Where the shield is needed next, NAN if nowhere.
func guard_advice() -> float:
	var soonest := 1.6
	var best := NAN
	for s: Dictionary in shots:
		if s.ours:
			continue
		var gap: Vector2 = s.pos - pos
		var closing: Vector2 = s.vel - vel
		var speed := -closing.dot(gap.normalized())
		if speed < 20.0 or gap.length() < ring * 0.9:
			continue
		var t := (gap.length() - ring) / speed
		if t < soonest and (gap + closing * t).length() < ring * 1.3:
			soonest = t
			best = (gap + closing * t).angle()
	for foe: Dictionary in foes:
		var gap: Vector2 = foe.pos - pos
		if foe.kind == "warden" and foe.do == "beam":
			return gap.angle()
		var t: float = (gap.length() - ring - foe.r) / 220.0
		if t < soonest and not foe.asleep:
			soonest = t
			best = gap.angle()
	return best


# --- What the crew reads ---------------------------------------------------------------------------------------------------------------

func station_name(station: String) -> String:
	if guns.has(station):
		return Items.WEAPONS[guns[station].id].name if guns[station].id else "Empty mount"
	return {"helm": "Helm", "shield": "Shield", "patch": "Workshop", "core": "Nova core", "lever": "Nova lever"}[station]


func _nova_prompts(n: int, station: String, out: Dictionary) -> void:
	var enters := at_station("core")
	var mine: bool = crew[n].seat == "core"
	if nova_reader() == n:
		out.code = nova.code
		out.done = nova.done
	if mine:
		out.back = "Get up"
	if nova.charge < 1.0:
		out.title += ": %d%%" % int(nova.charge * 100.0)
	elif mine or (station == "lever" and enters):
		if nova.done == 4:
			out.title = "Both together"
			out.main = "Hold"
			out.p = nova.hold
		elif mine:
			out.title = "Stick: enter the code" if nova_reader() else "Somebody has to be at the lever"
			out.done = nova.done
		else:
			out.title = "Read the code out loud"
	elif station == "core" and enters == 0:
		out.back = "Sit down"
	else:
		out.title += ": first somebody at the core"


## What the three buttons do for a player right now: title, main, back, auto (empty = nothing), p (progress 0..1 of what main does or waits for),
## back_p and auto_p (0..1, how far the wait for these is over).
## `code` is there only for the one who can read it.
func prompts(n: int) -> Dictionary:
	var out := {"title": "", "main": "", "back": "", "auto": "", "p": 1.0, "back_p": 1.0, "auto_p": 1.0, "bad": false, "code": [], "done": 0}
	if not crew.has(n):
		return out
	var c: Dictionary = crew[n]
	out.back_p = 1.0 - c.seat_wait / SEAT_WAIT
	out.auto_p = 1.0 - c.auto_wait / auto_wait_max()
	var station: String = c.seat if c.seat != "" else lay.station_at(c.pos)
	if station == "":
		out.title = lay.room_name(lay.room_at(c.pos))
		return out
	out.title = station_name(station)
	if stations[station].broken > 0.0:
		out.title += " is broken"
		out.main = "Hold to repair" if c.sweet < 0.0 else "Let go in the bright part"
		out.p = 1.0 - stations[station].broken / REPAIR
		out.bad = true
	elif station == "patch":
		out.title = "Workshop: %d plate%s" % [ship.plates, "" if ship.plates == 1 else "s"]
		out.main = "Hold to mend hull" if ship.plates > 0 and ship.hull < ship.hull_max else ""
		out.p = c.work
	elif station in ["core", "lever"]:
		_nova_prompts(n, station, out)
	elif c.seat == "":
		if guns.has(station) and guns[station].id == "":
			return out
		if at_station(station) == 0:
			out.back = "Take over"
	else:
		out.back = "Get up"
		out.auto = "Automatic"
		match station:
			"helm":
				out.main = "Dash"
				out.p = 1.0 - dash.wait / (DASH.wait * (0.5 if has("thrusters") else 1.0))
			"shield":
				out.main = "Burst"
				out.p = 1.0 - shield.wait / BURST.wait
			_:
				out.main = "Fire"
				if Items.WEAPONS[guns[station].id].has("charge"):
					out.main = "Hold to charge"
					out.p = guns[station].charge
	return out
