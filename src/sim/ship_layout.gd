class_name ShipLayout extends RefCounted
## The floor plan of one ship, read from `Ships`: which tile belongs to which room, what is passable, and the way from here to there.
## Positions are in tiles; the tile (x, y) covers x..x+1. Walls are thin and lie between tiles.

const BODY := 0.3          ## Radius of a crew member.
const REACH := 0.95        ## How near one has to be to a station to use it.
const SIDES := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var id: String
var data: Dictionary
var size: Vector2i
var rooms: Dictionary = {}       ## letter -> Array[Vector2i]
var stations: Dictionary = {}    ## name -> Vector2i
var doors: Array = []            ## [Vector2i, Vector2i]
var _tiles: Dictionary = {}      ## Vector2i -> letter
var _open: Dictionary = {}       ## [a, b] -> true, for doors
var _ways := AStar2D.new()

static var _known: Dictionary = {}


## `grown`: see `Ships.get_ship`. The rooms stay the same, there are only more stations.
static func of(ship_id: String, grown := 0) -> ShipLayout:
	var key := [ship_id, grown]
	if not _known.has(key):
		_known[key] = ShipLayout.new(ship_id, grown)
	return _known[key]


func _init(ship_id: String, grown := 0) -> void:
	id = ship_id
	data = Ships.get_ship(ship_id, grown)
	var rows: Array = data.rows
	size = Vector2i(str(rows[0]).length(), rows.size())
	for y in rows.size():
		for x in str(rows[y]).length():
			var letter: String = rows[y][x]
			if letter == " ":
				continue
			var tile := Vector2i(x, y)
			_tiles[tile] = letter
			if not rooms.has(letter):
				rooms[letter] = []
			rooms[letter].append(tile)
			_ways.add_point(_key(tile), centre(tile))
	for d: Array in data.get("doors", []):
		var a := Vector2i(d[0], d[1])
		var b := a + (Vector2i(1, 0) if d[2] == "r" else Vector2i(0, 1))
		doors.append([a, b])
		_open[[a, b]] = true
		_open[[b, a]] = true
	for tile: Vector2i in _tiles:
		for side: Vector2i in SIDES:
			if passable(tile, tile + side):
				_ways.connect_points(_key(tile), _key(tile + side))
	for station: String in data.get("stations", {}):
		stations[station] = Vector2i(data.stations[station][0], data.stations[station][1])


static func _key(tile: Vector2i) -> int:
	return tile.x + tile.y * 64


static func centre(tile: Vector2i) -> Vector2:
	return Vector2(tile) + Vector2(0.5, 0.5)


## The room letter at a tile, or "" outside.
func room(tile: Vector2i) -> String:
	return _tiles.get(tile, "")


func room_at(pos: Vector2) -> String:
	return room(Vector2i(pos.floor()))


func room_name(letter: String) -> String:
	return data.rooms.get(letter, "?")


## The middle of a room, always on a tile of it.
func room_centre(letter: String) -> Vector2:
	var sum := Vector2.ZERO
	for tile: Vector2i in rooms[letter]:
		sum += centre(tile)
	sum /= rooms[letter].size()
	if room_at(sum) == letter:
		return sum
	var best: Vector2i = rooms[letter][0]
	for tile: Vector2i in rooms[letter]:
		if centre(tile).distance_to(sum) < centre(best).distance_to(sum):
			best = tile
	return centre(best)


func is_door(a: Vector2i, b: Vector2i) -> bool:
	return _open.has([a, b])


func passable(a: Vector2i, b: Vector2i) -> bool:
	var there := room(b)
	return there != "" and (there == room(a) or is_door(a, b))


## Rooms one door away.
func neighbours(letter: String) -> Array:
	var out := []
	for d: Array in doors:
		if room(d[0]) == letter and not out.has(room(d[1])):
			out.append(room(d[1]))
		elif room(d[1]) == letter and not out.has(room(d[0])):
			out.append(room(d[0]))
	return out


## The station in reach, the nearest one, or "".
func station_at(pos: Vector2) -> String:
	var best := ""
	var nearest := REACH
	for station: String in stations:
		var there := centre(stations[station])
		if there.distance_to(pos) < nearest and room_at(pos) == room(stations[station]):
			nearest = there.distance_to(pos)
			best = station
	return best


## The direction in which a tile has nothing but space in front of it: where an airlock opens.
func way_out(tile: Vector2i) -> Vector2:
	for side: Vector2i in SIDES:
		if range(1, 12).all(func(i: int) -> bool: return room(tile + side * i) == ""):
			return Vector2(side)
	return Vector2.ZERO


func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := Vector2i(from.floor())
	var b := Vector2i(to.floor())
	if room(a) == "" or room(b) == "":
		return PackedVector2Array()
	return _ways.get_point_path(_key(a), _key(b))


## Walks from `pos` by `move`, along walls and through doors. Whoever pushes against the wall beside a door is led into it.
func slide(pos: Vector2, move: Vector2) -> Vector2:
	var parts := maxi(1, ceili(move.length() / 0.15))
	for i in parts:
		pos = _slide_axis(pos, move.x / parts, 0, absf(move.x) >= absf(move.y))
		pos = _slide_axis(pos, move.y / parts, 1, absf(move.y) >= absf(move.x))
	return pos


func _slide_axis(pos: Vector2, by: float, axis: int, leads: bool) -> Vector2:
	if by == 0.0:
		return pos
	var other := 1 - axis
	var tile := Vector2i(pos.floor())
	var step := Vector2i.ZERO
	step[axis] = 1 if by > 0.0 else -1
	var wall := float(tile[axis] + (1 if by > 0.0 else 0)) - BODY * signf(by)
	var goal: float = pos[axis] + by
	if (goal - wall) * signf(by) <= 0.0:
		pos[axis] = goal
		return pos
	# The body touches the border of its tile.
	var middle := float(tile[other]) + 0.5
	if passable(tile, tile + step):
		if not is_door(tile, tile + step) or absf(pos[other] - middle) < 0.12:
			pos[axis] = goal
			return pos
		pos[other] = move_toward(pos[other], middle, absf(by))
		return pos
	pos[axis] = wall if (pos[axis] - wall) * signf(by) < 0.0 else pos[axis]
	if leads:
		for s: int in [-1, 1]:
			var beside := tile
			beside[other] += s
			if room(beside) == room(tile) and is_door(beside, beside + step) and absf(pos[other] - middle - s) < 0.95:
				pos[other] = move_toward(pos[other], middle + s, absf(by))
				break
	return pos
