class_name ShipArt extends Node2D
## A ship as seen from above, built from its floor plan: hull, floors, walls. Drawn once; what moves is drawn by `Stage`.
## `px` is the size of one tile. The origin is the upper left corner of the floor plan.

var lay: ShipLayout
var px := 60.0
var tint := Color.WHITE
var hulls: Array = []           ## Outlines in pixels.

var _holes: Array = []          ## Tiles that lie open to space inside the ship.


func setup(ship_id: String, tile: float) -> ShipArt:
	lay = ShipLayout.of(ship_id)
	px = tile
	tint = Color(str(lay.data.tint))
	hulls = _outline()
	_find_holes()
	queue_redraw()
	return self


## The biggest tile with which the ship, hull included, fits into `room`.
static func tile_for(ship_id: String, room: Vector2) -> float:
	var size := Vector2(ShipLayout.of(ship_id).size) + Vector2(2.4, 1.7)
	return maxf(8.0, floorf(minf(room.x / size.x, room.y / size.y)))


func middle() -> Vector2:
	return Vector2(lay.size) * px * 0.5


func at(pos: Vector2) -> Vector2:
	return position + pos * px


func room_rects(letter: String) -> Array:
	return lay.rooms[letter].map(func(t: Vector2i) -> Rect2: return Rect2(position + Vector2(t) * px, Vector2(px, px)))


func _outline() -> Array:
	var pieces: Array = []
	for letter: String in lay.rooms:
		for t: Vector2i in lay.rooms[letter]:
			pieces.append(PackedVector2Array([Vector2(t), Vector2(t) + Vector2(1, 0), Vector2(t) + Vector2(1, 1), Vector2(t) + Vector2(0, 1)]))
	for fin: Array in lay.data.get("fins", []):
		var shape := PackedVector2Array()
		for p: Array in fin:
			shape.append(Vector2(p[0], p[1]))
		pieces.append(shape)
	# Swell every piece, join them, shrink the whole again: gaps and corners close and it reads as one body.
	var joined: Array = []
	for piece: PackedVector2Array in pieces:
		for i in piece.size():
			piece[i] *= px
		if Geometry2D.is_polygon_clockwise(piece):
			piece.reverse()
		var grown: PackedVector2Array = Geometry2D.offset_polygon(piece, px * 0.85, Geometry2D.JOIN_ROUND)[0]
		var rest: Array = []
		for other: PackedVector2Array in joined:
			var both := Geometry2D.merge_polygons(grown, other).filter(func(p: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(p))
			if both.size() == 1:
				grown = both[0]
			else:
				rest.append(other)
		rest.append(grown)
		joined = rest
	var out: Array = []
	for shape: PackedVector2Array in joined:
		out.append_array(Geometry2D.offset_polygon(shape, -px * 0.5, Geometry2D.JOIN_ROUND))
	return out


func _find_holes() -> void:
	var outside := {}
	var todo: Array = [Vector2i(-1, -1)]
	while todo:
		var t: Vector2i = todo.pop_back()
		if outside.has(t) or t.x < -1 or t.y < -1 or t.x > lay.size.x or t.y > lay.size.y or lay.room(t) != "":
			continue
		outside[t] = true
		for side: Vector2i in ShipLayout.SIDES:
			todo.append(t + side)
	_holes = []
	for y in lay.size.y:
		for x in lay.size.x:
			if lay.room(Vector2i(x, y)) == "" and not outside.has(Vector2i(x, y)):
				_holes.append(Vector2i(x, y))


func _moved(shape: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * shape


func _draw() -> void:
	for shape: PackedVector2Array in hulls:
		for ink: PackedVector2Array in Geometry2D.offset_polygon(shape, 4.0, Geometry2D.JOIN_ROUND):
			draw_colored_polygon(ink, Look.INK)
		draw_colored_polygon(shape, tint.darkened(0.42))
		for lit: PackedVector2Array in Geometry2D.intersect_polygons(shape, _moved(shape, Vector2(0, -px * 0.14))):
			draw_colored_polygon(lit, tint)
		for edge: PackedVector2Array in Geometry2D.clip_polygons(shape, _moved(shape, Vector2(0, px * 0.05))):
			if not Geometry2D.is_polygon_clockwise(edge) and edge.size() > 2:
				draw_colored_polygon(edge, tint.lightened(0.35))
	for t: Vector2i in _holes:
		draw_rect(Rect2(Vector2(t) * px, Vector2(px, px)).grow(1.0), Look.SPACE)
		draw_circle((Vector2(t) + Vector2(0.3 + 0.4 * fmod(t.x * 0.37, 1.0), 0.2 + 0.6 * fmod(t.x * 0.61 + t.y * 0.3, 1.0))) * px, 1.5, Look.DIM)
	for letter: String in lay.rooms:
		var tone := Color(str(Look.FLOORS.get(letter, "363d56")))
		for t: Vector2i in lay.rooms[letter]:
			var rect := Rect2(Vector2(t) * px, Vector2(px, px))
			draw_rect(rect, tone.darkened(0.12))
			draw_rect(rect.grow(-1.5), tone if (t.x + t.y) % 2 == 0 else tone.lightened(0.045))
	for letter: String in lay.rooms:
		for t: Vector2i in lay.rooms[letter]:
			for side: Vector2i in ShipLayout.SIDES:
				var there := lay.room(t + side)
				if there != letter and (there == "" or side.x + side.y > 0):
					_wall(t, side, lay.is_door(t, t + side))


func _wall(t: Vector2i, side: Vector2i, door: bool) -> void:
	var mid := (Vector2(t) + Vector2(0.5, 0.5) + Vector2(side) * 0.5) * px
	var along := Vector2(side.y, side.x).abs() * px * 0.5
	var w := px * 0.13
	if door:
		draw_line(mid - along, mid - along * 0.62, Look.INK, w)
		draw_line(mid + along * 0.62, mid + along, Look.INK, w)
		draw_line(mid - along * 0.62, mid + along * 0.62, Look.AMBER.darkened(0.45), px * 0.04)
		return
	draw_line(mid - along - along.normalized() * w * 0.5, mid + along + along.normalized() * w * 0.5, Look.INK, w)
	draw_line(mid - along, mid + along, tint.lightened(0.1), maxf(1.5, px * 0.035))
