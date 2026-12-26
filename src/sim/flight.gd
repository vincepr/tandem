class_name Flight extends RefCounted
## One sector, in real time: the ship with its crew inside, and everything that flies around it. No nodes; screens and bots read the fields.
##
## Two spaces: the crew walks in tiles of the floor plan, everything else is in world pixels. `tile_to_world` leads from one to the other.
## The ship never turns, only its parts do: guns, shield, thrust.
##
## Input comes in through `hands` (stick and held button, every frame) and `press()` (main, back, special).
## `back` takes a station and leaves it again, but not twice within `SEAT_WAIT`. `main` does the work: fire, dash, boost, repair, mend.
## `special` is what a gun can do besides firing, once in a long while (`Items`, `_special`). Each gun has its own wait, so it pays to change guns.
## A helm, shield or gun that is left goes on by itself, much slower, for as long as somebody sat there (at most `AUTO_MAX`).
##
## The shield stops shots, beams and small foes, which hurt themselves on it. Whatever is made for ramming goes through, and so do rocks: the big ones and
## the rammer. A boost (`BOOST`) closes the ring for a moment, costs no shield, and holds even those.
## Every shot it stops makes it smaller (`wear`), down to nothing. Only the battery brings it back: hold and let go of main to keep a needle
## in a moving band (`CELL`), then it takes a few more seconds, during which one is free to go.
## At the airlock `back` leads outside, see `Eva`.
## The advice functions (`helm_advice`, `gun_advice`, `guard_advice`) are the autopilot, and the bots use them as well.
##
## Broken stations are mended by holding main; letting go while the needle is in the bright part (`SWEET`) saves a lot of time.
##
## What there is to see or hear is appended to `fx` as {k, at, ...}; the screen empties the list.

const TILE := 38.0
const WALK := 4.6
const NEEDLE := 1.0              ## Seconds the needle takes around the ring while somebody repairs.
const SWEET := 0.2               ## Width of the bright part, as a share of the ring.
const SWEET_GAIN := 1.0          ## Seconds of work saved by a hit.
const STURDY := ["patch", "battery", "lock"]    ## Stations that never break.
const REPAIR := 3.0              ## Seconds one person needs to mend a station.
const FRESH := 5.0               ## Seconds a mended gun cannot break and fires by itself, at full speed, unless somebody sits down.
const PATCH := 1.7               ## Seconds for one plate at the workshop.
const PATCH_HULL := 4
const SEAT_WAIT := 1.0           ## Seconds after sitting down or getting up before the next change.
const AUTO_MAX := 10.0
const AUTO_PACE := 0.34          ## How fast a station works that has been left.
const BOOST := {"time": 3.0, "wait": 15.0}
const RAM := 10.0                ## What a small foe takes when it meets the hull or the shield, and more if they meet fast.
const SHIELD_HOLDS := 20.0       ## Damage that a full shield takes.
## `seconds` with the needle in the band, which is `wide` (the gauge goes from 0 to 1); `wait` until the shield is back.
const CELL := {"seconds": 3.0, "wide": 0.3, "wait": 5.0}
const ACCEL := 560.0
const DRAG := 1.9
const DASH := {"time": 0.32, "speed": 760.0, "wait": 5.0}
const SHIELD_TURN := 5.5         ## Radians per second.
const GUN_TURN := 4.2
const BREAK_AFTER := 9.0         ## So much damage, and a station breaks.
const ROCK := {"speed": 120.0, "most": 3.0}    ## Slower than this a rock only bumps.
const LOST_AT := 1300.0          ## Foes this far behind give up and sleep.
const GRACE := 0.45             ## After a hit nothing else counts for a moment.
const SKIN := 0.32               ## The hull reaches this far beyond the floor, in tiles.

var rng := RandomNumberGenerator.new()
var ship: Dictionary             ## Shared with `Run`: id, grown, hull, hull_max, fit, plates.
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
var crew: Dictionary = {}        ## n -> {pos, seat, seat_wait, denied (counts down after a press that came too early), sat (seconds at the station), work, face, walked, needle, sweet (start of the bright part, -1 = not repairing), and those of `Eva`}
var hands: Dictionary = {}       ## n -> {stick, main}
var stations: Dictionary = {}    ## name -> {broken (work left, 0 = fine), auto (seconds left), fresh (seconds left, guns only), by}
var guns: Dictionary = {}        ## name -> {id, at, angle, face, arc, wait, charge, rest (until its special is ready), boost (seconds its special goes on)}
var shield := {"angle": 0.0, "arc": 1.0, "power": 1.0, "boost": 0.0, "wait": 0.0}
var dash := {"left": 0.0, "wait": 0.0, "way": Vector2.RIGHT}

var cell := {"needle": 0.0, "band": 0.5, "fill": 0.0, "coming": 0.0, "t": 0.0}    ## The battery. `fill`: 0..1 of the work; `coming`: seconds until the shield is back.
var hatch_way := Vector2.RIGHT   ## Out of the airlock.

var foes: Array = []
var shots: Array = []            ## {pos, vel, r, dmg, ours, left, gap, ...}
var rocks: Array = []            ## {pos, vel, r, hp, turn}
var pods: Array = []             ## {pos, shut (crystal left), guard ("", "seal", "maze"), seal, maze, by (who carries it or works on it), home}
var loot: Array = []             ## {pos, vel, kind, n}
var clouds: Array = []           ## {pos, r, left}
var beams: Array = []            ## Only to look at: {from, to, t, wide}
var gate := Vector2.INF
var stage := "pods"              ## pods, boss, gate
var pods_home := 0
var fx: Array = []
var headline := {"say": "", "line": "", "t": 0.0}

var _tiles: PackedVector2Array = []  ## Middle of every floor tile, in pixels from the middle of the ship.
var _hatch := Vector2.ZERO       ## Seen from the middle of the ship.
var _told := {}                  ## What kinds of pods have been explained.
var _strain := 0.0
var _mend := 0.0                 ## Of the next point of hull, on a ship that mends itself.
var _grace := 0.0
var _calm := 0.0                 ## Seconds until something may break again.
var _flow_in := 7.0
var _cloud_in := 0.0
var _quiet := 0.0                ## Short pause between pods and boss.


func _init(own_ship: Dictionary, sector_id: String, players: Array, rng_seed: int, broken := 0) -> void:
	rng.seed = rng_seed
	ship = own_ship
	lay = ShipLayout.of(ship.id, ship.get("grown", 0))
	data = lay.data
	sector = Sectors.ALL[sector_id]
	for letter: String in lay.rooms:
		for t: Vector2i in lay.rooms[letter]:
			_tiles.append((ShipLayout.centre(t) - Vector2(lay.size) * 0.5) * TILE)
	for t: Vector2 in _tiles:
		ring = maxf(ring, (t.abs() + Vector2(TILE, TILE) * 0.5).length() + TILE * 0.6)
	for station: String in lay.stations:
		stations[station] = {"broken": 0.0, "auto": 0.0, "fresh": 0.0, "by": 0}
	for i in data.mounts.size():
		var slot := "w%d" % i
		var mount: Dictionary = data.mounts[i]
		var face := deg_to_rad(mount.face)
		var at := ShipLayout.centre(lay.stations[slot])
		while lay.room_at(at) != "":
			at += Vector2.from_angle(face) * 0.1
		guns[slot] = {"id": ship.fit.get(slot, ""), "at": at + Vector2.from_angle(face) * 0.3, "angle": face, "face": face, "arc": deg_to_rad(mount.arc), "wait": 0.0, "charge": 0.0, "rest": 0.0, "boost": 0.0}
	hatch_way = lay.way_out(lay.stations.lock)
	_hatch = (ShipLayout.centre(lay.stations.lock) - Vector2(lay.size) * 0.5 + hatch_way * (0.6 + SKIN)) * TILE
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
	crew[n] = {"pos": ShipLayout.centre(lay.stations[start]), "seat": "", "seat_wait": 0.0, "denied": 0.0, "sat": 0.0, "work": 0.0, "face": 0.0, "walked": 0.0, "needle": 0.0, "sweet": -1.0}.merged(Eva.blank())
	hands[n] = {"stick": Vector2.ZERO, "main": false}
	solo = crew.size() < 2


func drop(n: int) -> void:
	if crew.has(n):
		Eva.let_go(crew[n])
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


## Where the airlock opens, in the world.
func hatch() -> Vector2:
	return pos + _hatch


## Where somebody is, in the world.
func where(n: int) -> Vector2:
	return crew[n].at if crew[n].out else tile_to_world(crew[n].pos)


func anybody_outside() -> bool:
	return crew.values().any(func(c: Dictionary) -> bool: return c.out != "")


func toughness() -> float:
	return 0.7 if solo else 1.0


# --- The place -------------------------------------------------------------------------------------------------------------------------

func _lay_out() -> void:
	var size: float = sector.size
	var guards := ["seal", "maze"] if rng.randf() < 0.5 else ["maze", "seal"]
	for i in int(sector.pods):
		var way := Vector2.from_angle(TAU * i / sector.pods + rng.randf_range(-0.35, 0.35) + rng.seed % 7)
		var pod := {"pos": way * size * rng.randf_range(0.6, 0.84), "shut": 12.0 if i < int(sector.shut) else 0.0, "by": 0, "home": false}
		# Every pod asks for something else: shoot it open, unlock it, or find the way in.
		pod.guard = "" if pod.shut > 0.0 else guards[i % 2]
		if pod.guard == "seal":
			pod.seal = Seal.make(rng)
		elif pod.guard == "maze":
			pod.maze = Maze.make(rng)
		pods.append(pod)
		var off: float = Maze.size(pod.maze) if pod.guard == "maze" else 70.0
		for kind: String in sector.guards[i % sector.guards.size()]:
			var foe := spawn(kind, pod.pos + Vector2.from_angle(rng.randf() * TAU) * (off + rng.randf_range(40, 120)))
			foe.asleep = true
	for i in int(sector.rocks):
		for tries in 12:
			var r := rng.randf_range(24, 82)
			var at := Vector2.from_angle(rng.randf() * TAU) * size * sqrt(rng.randf())
			if at.length() < 380.0 or rocks.any(func(o: Dictionary) -> bool: return o.pos.distance_to(at) < o.r + r + 30.0) or pods.any(func(p: Dictionary) -> bool: return p.pos.distance_to(at) < r + (250.0 if p.guard == "maze" else 130.0)):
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
	_battery(dt)
	_move(dt)
	_shield(dt)
	for slot: String in guns:
		_gun(slot, guns[slot], dt)
	_foes(dt)
	_shots(dt)
	_rocks(dt)
	for pod: Dictionary in pods:
		if pod.guard == "maze":
			Maze.tick(self, pod, dt)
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
	if c.down > 0.0 or c.out == "reel":
		return
	match what:
		"main":
			if c.seat == "helm":
				_dash(hands[n].stick)
			elif c.seat == "shield":
				_boost()
		"special":
			if guns.has(c.seat):
				_special(c.seat)
		"back":
			if c.seat_wait > 0.0:
				c.denied = 0.25
				note("denied", tile_to_world(c.pos))
			elif c.out:
				if not c.seal.is_empty():
					Eva.let_go(c)
					note("up", c.at)
				elif Eva.can_enter(self, c):
					Eva.enter(self, c)
			elif c.seat == "":
				_sit(n, c)
			else:
				note("up", tile_to_world(c.pos))
				_get_up(n, c)


func _get_up(n: int, c: Dictionary) -> void:
	if works_alone(c.seat):
		stations[c.seat].auto = minf(auto_max(), c.sat * (1.5 if solo else 1.0))
		stations[c.seat].by = n
	c.seat = ""
	c.seat_wait = SEAT_WAIT


## Stations that go on for a while after somebody has left them.
func works_alone(station: String) -> bool:
	return station in ["helm", "shield"] or guns.has(station)


func auto_max() -> float:
	return AUTO_MAX * (1.5 if has("chip") else 1.0) * (1.4 if solo else 1.0)


func auto_pace() -> float:
	return AUTO_PACE * (1.5 if has("chip") else 1.0) * (1.4 if solo else 1.0)


func _sit(n: int, c: Dictionary) -> void:
	var station := lay.station_at(c.pos)
	if station == "lock":
		Eva.leave(self, c)
		return
	elif station == "battery" and (shield.power >= 1.0 or cell.coming > 0.0):
		return
	elif station in ["", "patch"] or stations[station].broken > 0.0 or at_station(station) != 0 or (guns.has(station) and guns[station].id == ""):
		return
	c.seat = station
	c.seat_wait = SEAT_WAIT
	c.sat = 0.0
	c.sweet = -1.0
	c.pos = ShipLayout.centre(lay.stations[station])
	stations[station].auto = 0.0
	note("sit", tile_to_world(c.pos), {"n": n})


func _crew(n: int, c: Dictionary, hand: Dictionary, dt: float) -> void:
	c.seat_wait = maxf(0.0, c.seat_wait - dt)
	c.denied = maxf(0.0, c.denied - dt)
	var stick: Vector2 = hand.stick
	if c.down > 0.0:
		c.down -= dt
		return
	if c.out:
		Eva.tick(self, n, c, stick, dt)
		return
	if c.seat != "":
		c.sat += dt
		if stick.length() > 0.3:
			c.face = stick.angle()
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


# --- The battery -----------------------------------------------------------------------------------------------------------------------

func _battery(dt: float) -> void:
	if cell.coming > 0.0:
		cell.coming -= dt
		if cell.coming <= 0.0:
			cell.coming = 0.0
			shield.power = 1.0
			note("shield_back", pos)
	var n := at_station("battery")
	if n == 0:
		cell.needle = maxf(0.0, cell.needle - dt * 0.7)
		return
	cell.t += dt
	cell.band = 0.5 + 0.24 * sin(cell.t * 1.3) + 0.08 * sin(cell.t * 2.9)
	cell.needle = clampf(cell.needle + (0.8 if hands[n].main else -0.7) * dt, 0.0, 1.0)
	cell.fill = clampf(cell.fill + (dt if in_band() else -0.3 * dt) / CELL.seconds, 0.0, 1.0)
	if cell.fill >= 1.0:
		cell.fill = 0.0
		cell.coming = cell_wait()
		crew[n].seat = ""
		note("cell_done", tile_to_world(crew[n].pos))


func in_band() -> bool:
	return absf(cell.needle - cell.band) <= CELL.wide * 0.5


func cell_wait() -> float:
	return CELL.wait * (0.5 if has("capacitor") else 1.0)


func _mended(station: String) -> void:
	stations[station].broken = 0.0
	if guns.has(station) and guns[station].id:
		stations[station].fresh = FRESH
	note("fixed", tile_to_world(ShipLayout.centre(lay.stations[station])))


func _stations(dt: float) -> void:
	_calm = maxf(0.0, _calm - dt)
	_grace = maxf(0.0, _grace - dt)
	if data.mends > 0.0 and ship.hull < ship.hull_max:
		_mend += dt / data.mends
		if _mend >= 1.0:
			_mend = 0.0
			ship.hull += 1
	for station: String in stations:
		var s: Dictionary = stations[station]
		s.fresh = maxf(0.0, s.fresh - dt)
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
		# It waits for whoever is outside.
		thrust = helm_advice() * auto_pace() if not anybody_outside() else Vector2.ZERO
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
	shield.boost = maxf(0.0, shield.boost - dt)
	shield.wait = maxf(0.0, shield.wait - dt)
	var turn := SHIELD_TURN * (1.4 if has("capacitor") else 1.0)
	var n := at_station("shield")
	if n and hands[n].stick.length() > 0.3:
		shield.angle = rotate_toward(shield.angle, hands[n].stick.angle(), turn * dt)
	elif not n and (stations.shield.auto > 0.0 or solo):          # Nobody can be everywhere.
		var want := guard_advice()
		if not is_nan(want):
			if data.sides > 1 and absf(angle_difference(shield.angle, want)) > PI / 2:
				want += PI          # The other side is nearer.
			shield.angle = rotate_toward(shield.angle, want, turn * auto_pace() * dt)


func _boost() -> void:
	if shield.wait > 0.0 or shield.power <= 0.0:
		note("denied", pos)
		return
	shield.boost = BOOST.time
	shield.wait = BOOST.wait
	note("boost", pos)


## Is that direction covered by the shield?
func covered(angle: float) -> bool:
	return stations.shield.broken <= 0.0 and (shield.boost > 0.0 or shield_sides().any(func(side: float) -> bool: return absf(angle_difference(angle, side)) < shield_wide() * 0.5))


## Where the shields of this ship point. The first one is the one that is steered.
func shield_sides() -> Array:
	return range(data.sides).map(func(i: int) -> float: return shield.angle + i * PI)


## How wide the shield is now: narrower with every hit, and nothing at all in the end.
func shield_wide() -> float:
	return shield.arc * lerpf(0.25, 1.0, shield.power) if shield.power > 0.0 else 0.0


## The shield has stopped something. Free during a boost.
func wear(dmg: float) -> void:
	if shield.power <= 0.0 or shield.boost > 0.0:
		return
	shield.power = maxf(0.0, shield.power - dmg * toughness() / (SHIELD_HOLDS * data.sides))
	if shield.power < 0.02:
		shield.power = 0.0
		note("shield_out", pos + Vector2.from_angle(shield.angle) * ring)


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
		whole = whole.filter(func(s: String) -> bool: return stations[s].fresh <= 0.0)
		if whole.is_empty():
			return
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
	if guns.has(station):
		guns[station].boost = 0.0
	note("broken", tile_to_world(ShipLayout.centre(lay.stations[station])), {"what": station})


# --- Guns ------------------------------------------------------------------------------------------------------------------------------

func gun_at(slot: String) -> Vector2:
	return tile_to_world(guns[slot].at)


func _clamp_gun(gun: Dictionary, angle: float) -> float:
	return gun.face + clampf(angle_difference(gun.face, angle), -gun.arc, gun.arc)


func _gun(slot: String, gun: Dictionary, dt: float) -> void:
	gun.wait = maxf(0.0, gun.wait - dt)
	gun.rest = maxf(0.0, gun.rest - dt)
	if gun.id == "":
		return
	var n := at_station(slot)
	var fire := false
	var own := 1.0
	if n:
		var stick: Vector2 = hands[n].stick
		if stick.length() > 0.3:
			_turn_gun(gun, _clamp_gun(gun, stick.angle()), dt)
		fire = hands[n].main or gun.boost > 0.0
	elif stations[slot].auto > 0.0 or stations[slot].fresh > 0.0 or gun.boost > 0.0:
		var advice := gun_advice(slot)
		if advice.has("angle"):
			_turn_gun(gun, advice.angle, dt)
			fire = absf(angle_difference(gun.angle, advice.angle)) < 0.12
		own = 1.0 if stations[slot].fresh > 0.0 else auto_pace()
	var weapon: Dictionary = Items.WEAPONS[gun.id]
	var spread := 0.02
	if gun.boost > 0.0:
		gun.boost -= dt
		var special: Dictionary = weapon.special
		if special.kind == "beam":
			if gun.boost <= 0.0:
				gun.boost = 0.0
				_beam(slot, gun, weapon.merged(special["with"], true))
			return
		own = special.pace
		spread = special.get("spread", spread)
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
		_fire(slot, weapon, _assisted(slot, gun, weapon) + rng.randf_range(-spread, spread))


func _fire(slot: String, weapon: Dictionary, angle: float) -> void:
	var way := Vector2.from_angle(angle)
	var from := gun_at(slot) + way * 16.0
	shots.append({"pos": from, "vel": way * weapon.speed + vel * 0.3, "r": weapon.r, "dmg": weapon.dmg, "ours": true, "left": weapon.reach / weapon.speed, "gun": guns[slot].id, "weapon": weapon})
	note("shoot", from, {"gun": guns[slot].id})


## What a gun does besides firing. `kind`: "rapid" fires by itself for `time`, `pace` times as fast, also when its gunner has left; "beam" charges for `time`,
## then fires one great beam; "big" is one shot, "ring" `n` of them all around. `with` replaces values of the weapon.
func _special(slot: String) -> void:
	var gun: Dictionary = guns[slot]
	if gun.rest > 0.0:
		note("denied", gun_at(slot))
		return
	var weapon: Dictionary = Items.WEAPONS[gun.id]
	var special: Dictionary = weapon.special
	var changed: Dictionary = weapon.merged(special.get("with", {}), true)
	gun.rest = special.wait
	note("special", gun_at(slot), {"gun": gun.id})
	match special.kind:
		"rapid", "beam":
			gun.boost = special.time
		"big":
			_fire(slot, changed, _assisted(slot, gun, changed))
		"ring":
			for i in int(special.n):
				_fire(slot, changed, gun.angle + i * TAU / special.n)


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
			if s.ours and s.weapon.has("area") and not s.has("done"):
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
	if not s.ours or not s.weapon.has("area"):
		return
	var weapon: Dictionary = s.weapon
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
			strike(foe, s.dmg, s.pos, s.weapon, s.vel)
			_burst_shot(s)
			return
	for pod: Dictionary in pods:
		if pod.shut > 0.0 and pod.pos.distance_to(s.pos) < 40.0:
			_open_pod(pod, s.dmg)
			_burst_shot(s)
			return


func _their_shot(s: Dictionary) -> void:
	for pod: Dictionary in pods:
		if pod.guard == "maze" and Maze.wall_at(pod, s.pos, s.r * 0.5):
			s.left = 0.0
			note("spark", s.pos, {"ours": false})
			return
	for n: int in crew:
		if crew[n].out and crew[n].at.distance_to(s.pos) < Eva.R + s.r and Eva.hit(self, n, crew[n], s.dmg):
			s.left = 0.0
			note("spark", s.pos, {"ours": false})
			return
	var gap: Vector2 = s.pos - pos
	var far := gap.length()
	var before: float = s.gap
	s.gap = far
	if far > ring + s.r + 40.0:
		return
	if far <= ring + s.r and before > ring - 14.0 and covered(gap.angle()):
		s.left = 0.0
		note("block", pos + gap.normalized() * ring)
		wear(s.dmg)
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


## Foes meet the shield first, then the hull. Small ones hurt themselves on both; the big ones and the rammer only stop at a boosted shield.
func _ram(foe: Dictionary, dt: float) -> void:
	var gap: Vector2 = foe.pos - pos
	var far := gap.length()
	if far > ring + foe.r:
		return
	var out := gap.normalized() if far > 1.0 else Vector2.RIGHT
	var big: bool = Foes.ALL[foe.kind].has("boss")
	var hard: bool = big or foe.kind == "rammer"
	var into := maxf(0.0, (vel - foe.vel).dot(out))
	if far > ring * 0.6 and covered(gap.angle()) and (not hard or shield.boost > 0.0):
		foe.pos = pos + out * (ring + foe.r)
		if foe.bump <= 0.0:
			foe.bump = 0.4
			note("block", pos + out * ring)
			wear(1.0)
			foe.vel = out * 260.0 + vel
			if not big:
				_crush(foe, into)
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
			_crush(foe, into)


func _crush(foe: Dictionary, into: float) -> void:
	foe.hp -= foe.hp if foe.kind == "rammer" else RAM + into / 20.0
	foe.hurt = 0.2
	note("foe_hit", foe.pos)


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
			var deep: float = rock.r - float(hull_gap(rock.pos)[0])
			if deep > 0.0:
				var out := gap.normalized()
				var into: float = (vel - rock.vel).dot(out)
				rock.pos += out * deep
				if into > 0.0:
					var heavy: float = clampf(rock.r / 70.0, 0.15, 1.0)
					vel -= out * into * 1.25 * heavy
					rock.vel += out * into * 0.75
					var there: Vector2 = rock.pos - out * rock.r
					if into < ROCK.speed or dash.left > 0.0:
						if into > 60.0:
							note("bump", there)
					else:
						hurt(_rock_hits(rock, into), there, "rock")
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


## The bigger and the faster, the worse.
func _rock_hits(rock: Dictionary, into: float) -> float:
	return clampf(roundf(into / 150.0 * rock.r / 50.0), 1.0, ROCK.most)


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


func bring_home(pod: Dictionary) -> void:
	pod.home = true
	pods_home += 1
	note("pod", hatch())
	drop_loot("plate", 1, hatch())
	if pods_home < pods.size():
		say("Pod aboard", "%d of %d" % [pods_home, pods.size()])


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
			if rng.randf() < Sectors.RARE.chance and not foes.any(func(f: Dictionary) -> bool: return f.kind == Sectors.RARE.kind):
				spawn(Sectors.RARE.kind, from)
	match stage:
		"pods":
			for pod: Dictionary in pods:
				var what: String = pod.seal.kind if pod.guard == "seal" else pod.guard
				if not pod.home and pod.shut <= 0.0 and not _told.has(what) and pod.pos.distance_to(hatch()) < Eva.LINE * 0.9:
					_told[what] = true
					match pod.guard:
						"seal":
							say(Seal.say(pod.seal)[0], Seal.say(pod.seal)[1])
						"maze":
							say("A pod behind old walls", "Only a person fits through the gaps. The ship stays outside.")
						_:
							say("Pod in reach", "Somebody has to go out through the airlock and bring it in.")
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
				if pod.by:
					goal = pos
					least = 0.0
				elif keep == 0.0:
					# The hatch next to it.
					goal = pod.pos - _hatch - hatch_way * (Maze.size(pod.maze) + 55.0 if pod.guard == "maze" else (170.0 if pod.guard == "seal" else 90.0))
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
			var out := off.normalized()
			want += (out + out.orthogonal() * signf(out.orthogonal().dot(heading) + 0.01) * 0.9) * clampf((40.0 - room) / 60.0, 0.0, 1.8)
	if want.length() < 0.25 and gap.length() > keep + 90.0:
		want += heading.normalized().orthogonal()        # Held in balance between two things.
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
		if other.do in ["ready", "charge"]:
			# Out of its line.
			var side := Vector2.from_angle(other.aim).orthogonal()
			want += side * (1.0 if side.dot(off) >= 0.0 else -1.0) * 1.2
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
	return best


# --- What the crew reads ---------------------------------------------------------------------------------------------------------------

func station_name(station: String) -> String:
	if guns.has(station):
		return Items.WEAPONS[guns[station].id].name if guns[station].id else "Empty mount"
	return {"helm": "Helm", "shield": "Shield", "patch": "Workshop", "battery": "Battery", "lock": "Airlock"}[station]


func _battery_prompts(c: Dictionary, out: Dictionary) -> void:
	if c.seat:
		out.title = "Keep the needle in the band"
		out.main = "Hold and let go"
		out.back = "Get up"
		out.p = cell.fill
	elif cell.coming > 0.0:
		out.title = "Shield is back in %d" % ceili(cell.coming)
	elif shield.power >= 1.0:
		out.title = "Battery: shield is full"
	else:
		out.title = "Battery: shield at %d%%" % ceili(shield.power * 100.0)
		if at_station("battery") == 0:
			out.back = "Charge the shield"


func _outside_prompts(c: Dictionary, out: Dictionary) -> void:
	if c.down > 0.0:
		out.title = "Out cold: %d" % ceili(c.down)
		out.bad = true
	elif c.out == "reel":
		out.title = "Reeled in"
		out.bad = true
	else:
		out.air = clampf(c.air / Eva.AIR, 0.0, 1.0)
		out.bad = c.air < Eva.LOW or c.stun > 0.0
		out.title = "Stunned!" if c.stun > 0.0 else ("Bring it to the hatch" if not c.load.is_empty() else "Outside: grab a pod")
		if not c.seal.is_empty():
			out.title = "Alien lock: all marks up" if c.seal.seal.kind == "rings" else ("Repeat the signs" if Seal.listens(c.seal.seal) else "Watch the signs")
			out.back = "Let go"
		elif Eva.can_enter(self, c):
			out.back = "Climb in"


## What the two buttons do for a player right now: title, main, back (empty = nothing), p (progress 0..1 of what main does or waits for),
## back_p (0..1, how far the wait for it is over), special and special_p (the same for a gun's special), air (0..1, only outside).
func prompts(n: int) -> Dictionary:
	var out := {"title": "", "main": "", "back": "", "p": 1.0, "back_p": 1.0, "special": "", "special_p": 1.0, "bad": false}
	if not crew.has(n):
		return out
	var c: Dictionary = crew[n]
	out.back_p = 1.0 - c.seat_wait / SEAT_WAIT
	if c.down > 0.0 or c.out:
		_outside_prompts(c, out)
		return out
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
	elif station == "battery":
		_battery_prompts(c, out)
	elif station == "lock":
		out.back = "Go outside"
	elif c.seat == "":
		if guns.has(station) and guns[station].id == "":
			return out
		if at_station(station) == 0:
			out.back = "Take over"
	else:
		out.back = "Get up"
		match station:
			"helm":
				out.main = "Dash"
				out.p = 1.0 - dash.wait / (DASH.wait * (0.5 if has("thrusters") else 1.0))
			"shield":
				out.main = "Boost"
				out.p = 1.0 - shield.wait / BOOST.wait
				if shield.power <= 0.0:
					out.main = ""
					out.title = "Shield empty: to the battery"
			_:
				out.main = "Fire"
				var special: Dictionary = Items.WEAPONS[guns[station].id].special
				out.special = special.name
				out.special_p = 1.0 - guns[station].rest / special.wait
				if Items.WEAPONS[guns[station].id].has("charge"):
					out.main = "Hold to charge"
					out.p = guns[station].charge
	return out
