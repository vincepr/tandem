class_name Stage extends Node2D
## The inside of our ship while it flies: consoles, crew, and what is going on at each place. Lies on the `ShipArt`, in the same tiles.

var flight: Flight
var art: ShipArt
var _now := 0.0


func _process(dt: float) -> void:
	_now += dt
	queue_redraw()


func _spot(tile: Vector2) -> Vector2:
	return tile * art.px


func _draw() -> void:
	if flight == null:
		return
	for station: String in flight.stations:
		_console(station)
	for n: int in flight.crew:
		_person(n)


func _console(station: String) -> void:
	var at := _spot(ShipLayout.centre(flight.lay.stations[station]))
	var r := art.px * 0.4
	var s: Dictionary = flight.stations[station]
	var who := flight.at_station(station)
	var broken: bool = s.broken > 0.0
	var pic: String = station
	if flight.guns.has(station):
		pic = flight.guns[station].id if flight.guns[station].id else "empty"
	elif station == "patch":
		pic = "repair"
	var tone := Look.TEXT if pic != "empty" else Look.DIM
	var line := Look.of_player(who) if who else Color(0, 0, 0, 0.55)
	if broken:
		tone = Look.RED
		line = Look.RED if fmod(_now, 0.6) < 0.35 else Color(Look.RED, 0.25)
	Look.box(self, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Color("3a1420") if broken else Color("171c30"), line, 2, 7)
	if station == "battery":
		var cell: Dictionary = flight.cell
		tone = Look.SHIELD if flight.shield.power >= 1.0 or cell.coming > 0.0 or fmod(_now, 0.6) < 0.35 or flight.shield.power > 0.35 else Look.RED
		draw_arc(at, r * 1.3, -PI / 2, -PI / 2 + TAU * (1.0 - cell.coming / flight.cell_wait() if cell.coming > 0.0 else flight.shield.power), 28, Color(Look.SHIELD, 0.45 if cell.coming > 0.0 else 0.9), 3.0, true)
	Look.icon(self, pic, at, r * 0.66, tone)
	if flight.guns.has(station) and flight.guns[station].id and not broken:
		# Its special: a white dot when it is ready, before that how far it is.
		var gun: Dictionary = flight.guns[station]
		var spot := at + Vector2(r, -r)
		Look.dot(self, spot, 7.0, Look.INK)
		if gun.rest <= 0.0:
			Look.dot(self, spot, 4.5 + sin(_now * 5.0) * 0.8, Color.WHITE)
		else:
			draw_arc(spot, 4.0, -PI / 2, -PI / 2 + TAU * (1.0 - gun.rest / Items.WEAPONS[gun.id].special.wait), 16, Look.DIM, 2.5, true)
	if broken:
		draw_arc(at, r * 1.35, -PI / 2, -PI / 2 + TAU * (1.0 - s.broken / Flight.REPAIR), 28, Color.WHITE, 4.0, true)
		for i in 2:
			var x := fmod(_now * 1.3 + i * 0.5 + at.x, 1.0)
			Look.dot(self, at + Vector2(sin(at.y + i * 4.0) * 12.0, -r - x * 22.0), 3.0 + 6.0 * x, Color(0.5, 0.5, 0.55, 0.5 * (1.0 - x)))
	elif s.auto > 0.0:
		# A ring that runs out, in the colour of whoever set it going.
		var turn := _now * 2.5
		draw_arc(at, r * 1.35, turn, turn + TAU * clampf(s.auto / Flight.AUTO_MAX, 0.0, 1.0), 28, Look.of_player(s.by), 4.0, true)


func _person(n: int) -> void:
	var c: Dictionary = flight.crew[n]
	if c.out:
		return                      # `SpaceView` draws them.
	var at := _spot(c.pos)
	if c.down > 0.0:
		_out_cold(n, c, at)
		return
	if c.seat == "battery":
		_gauge(n, at)
	if c.seat_wait > 0.0:
		# Until this ring is full, the button for taking and leaving stations does nothing. A press that comes too early makes it jump.
		var wide: float = art.px * (0.62 + 0.5 * c.denied)
		draw_arc(at, wide, 0, TAU, 32, Look.INK, 9.0, true)
		draw_arc(at, wide, -PI / 2, -PI / 2 + TAU * (1.0 - c.seat_wait / Flight.SEAT_WAIT), 32, Color.WHITE if c.denied > 0.0 else Look.of_player(n), 5.0, true)
	person(self, at, c.face, Look.of_player(n), c.walked, art.px / 56.0)
	if c.sweet >= 0.0:
		# The needle: let go while it is in the bright part.
		var r := art.px * 1.05
		var from: float = -PI / 2 + TAU * c.sweet
		var hot: bool = c.needle >= c.sweet and c.needle <= c.sweet + Flight.SWEET
		draw_arc(at, r, 0, TAU, 40, Look.INK, 13.0, true)
		draw_arc(at, r, 0, TAU, 40, Look.PANEL_UP, 8.0, true)
		draw_arc(at, r, from, from + TAU * Flight.SWEET, 14, Color.WHITE if hot else Look.of_player(n), 9.0, true)
		var way := Vector2.from_angle(-PI / 2 + TAU * c.needle)
		draw_line(at + way * r * 0.72, at + way * r * 1.28, Look.INK, 7.0)
		draw_line(at + way * r * 0.75, at + way * r * 1.25, Color.WHITE, 3.5)
	elif c.seat == "" and c.work > 0.0:
		draw_arc(at, art.px * 0.55, -PI / 2, -PI / 2 + TAU * c.work, 24, Color.WHITE, 4.0, true)


## The gauge of the battery: three quarters of a ring, the band to stay in, the needle; inside it how far the work is.
func _gauge(n: int, at: Vector2) -> void:
	var r := art.px * 1.05
	var from := PI * 0.75
	var cell: Dictionary = flight.cell
	var good := flight.in_band()
	draw_arc(at, r, from, from + PI * 1.5, 40, Look.INK, 13.0, true)
	draw_arc(at, r, from, from + PI * 1.5, 40, Look.PANEL_UP, 8.0, true)
	var half: float = Flight.CELL.wide * 0.5
	draw_arc(at, r, from + PI * 1.5 * clampf(cell.band - half, 0.0, 1.0), from + PI * 1.5 * clampf(cell.band + half, 0.0, 1.0), 16, Color.WHITE if good else Look.of_player(n), 9.0, true)
	var way := Vector2.from_angle(from + PI * 1.5 * cell.needle)
	draw_line(at + way * r * 0.72, at + way * r * 1.28, Look.INK, 7.0)
	draw_line(at + way * r * 0.75, at + way * r * 1.25, Color.WHITE, 3.5)
	draw_arc(at, r * 0.68, -PI / 2, -PI / 2 + TAU * cell.fill, 30, Look.SHIELD, 5.0, true)


## Flat on the floor with stars around the head; the ring says how long.
func _out_cold(n: int, c: Dictionary, at: Vector2) -> void:
	person(self, at, c.face, Look.of_player(n).darkened(0.35), 0.8, art.px / 56.0)
	stars(self, at, _now, art.px * 0.42)
	draw_arc(at, art.px * 0.62, -PI / 2, -PI / 2 + TAU * clampf(1.0 - c.down / Eva.DOWN, 0.0, 1.0), 28, Look.of_player(n), 4.0, true)


static func stars(on: CanvasItem, at: Vector2, now: float, r: float) -> void:
	for i in 3:
		var spot := at + Vector2(cos(now * 5.0 + i * TAU / 3.0) * r, sin(now * 5.0 + i * TAU / 3.0) * r * 0.45 - r * 0.5)
		Look.dot(on, spot, 5.0, Look.INK)
		Look.dot(on, spot, 3.4, Color("fff1b8"))


## One of the crew from above: boots, shoulders, round helmet with a visor that shows the way they look.
static func person(on: CanvasItem, at: Vector2, face: float, tone: Color, walked: float, k: float) -> void:
	var ahead := Vector2.from_angle(face)
	var side := ahead.orthogonal()
	var swing := sin(walked * 5.5)
	Look.dot(on, at + Vector2(0, 5) * k, 17.0 * k, Color(0, 0, 0, 0.28))
	for s: float in [-1.0, 1.0]:
		var foot := at + side * s * 7.0 * k + ahead * swing * s * 8.0 * k
		Look.dot(on, foot, 6.5 * k, Look.INK)
		Look.dot(on, foot, 4.2 * k, tone.darkened(0.55))
		var hand := at + side * s * 15.0 * k + ahead * (4.0 - swing * s * 6.0) * k
		Look.dot(on, hand, 6.0 * k, Look.INK)
		Look.dot(on, hand, 3.8 * k, tone.darkened(0.2))
	on.draw_line(at - side * 10.0 * k, at + side * 10.0 * k, Look.INK, 21.0 * k)
	Look.dot(on, at - side * 10.0 * k, 10.5 * k, Look.INK)
	Look.dot(on, at + side * 10.0 * k, 10.5 * k, Look.INK)
	on.draw_line(at - side * 10.0 * k, at + side * 10.0 * k, tone.darkened(0.3), 15.0 * k)
	Look.dot(on, at - side * 10.0 * k, 7.5 * k, tone.darkened(0.3))
	Look.dot(on, at + side * 10.0 * k, 7.5 * k, tone.darkened(0.3))
	Look.dot(on, at, 13.5 * k, Look.INK)
	Look.dot(on, at, 11.0 * k, tone)
	Look.dot(on, at + Vector2(-3, -4) * k, 3.4 * k, tone.lightened(0.45))
	on.draw_arc(at, 8.4 * k, face - 0.75, face + 0.75, 10, Look.INK, 5.0 * k)
	on.draw_arc(at, 8.4 * k, face - 0.6, face + 0.35, 10, Color("cfe8ff"), 2.4 * k)
