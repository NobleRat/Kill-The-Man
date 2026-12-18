extends RefCounted
## Draw the side view in the map's 1152 × 648 design space.

const LocalMap := preload("res://ui/local_map.gd")
const Mark := preload("res://levels/rooms/waymark.gd")
const PAPER := Color("ffebc8")
const MUTED := Color("cfbabb")
const STONE := Color("553949")
const EDGE := Color("e0ac83")
const INK := Color("120f1c")
const FIELD := Rect2(46, 110, 1060, 270)
const ROAD := 288.0

var canvas: Control
var data: LocalMap
var scale: Vector2
var origin: Vector2
var _labels: Array[Rect2] = []


func _init(surface: Control, snapshot: LocalMap) -> void:
	canvas = surface
	data = snapshot
	# Keep the street steady during ordinary jumps. Fit the tower, the top
	# of an air jump or a fall into the same field without clipping the pin.
	var high := minf(data.feet.y, data.ground_y - 384)
	for ledge in data.ledges:
		high = minf(high, ledge.position.y)
	if data.points.has(&"great_bell"):
		high = minf(high, data.points[&"great_bell"].y)
	scale.x = minf(984.0 / data.bounds.size.x, 0.5)
	scale.y = minf(133.0 / (data.ground_y - high), 70.0 / maxf(1.0, data.feet.y - data.ground_y))
	origin = Vector2(576, ROAD) - Vector2(data.bounds.get_center().x, data.ground_y) * scale


func project(world: Vector2) -> Vector2:
	return origin + world * scale


func paint() -> void:
	_background()
	_terrain()
	_landmarks()
	for door in data.doors:
		_door(door)
	var entry := project(data.arrival)
	flag(canvas, entry + Vector2(-11 if data.arrival == data.checkpoint else 0, 14))
	if data.target != Vector2.INF:
		var goal := project(data.target) + Vector2.UP * 70
		_reserve(goal, 17)
		canvas.draw_circle(goal, 16, INK)
		canvas.draw_arc(goal, 15, 0, TAU, 32, Mark.GOLD, 1.5, true)
		Mark.key(canvas, goal, Mark.GOLD, 0.46)
	var feet := project(data.feet)
	var pin := _pin_position(feet)
	canvas.draw_line(feet, pin, INK, 5, true)
	canvas.draw_line(feet, pin, Mark.MINT, 2, true)
	canvas.draw_circle(feet, 6, INK)
	canvas.draw_circle(feet, 3.5, Mark.MINT)
	player_pin(canvas, pin, data.facing)


func _reserve(at: Vector2, radius: float) -> void:
	_labels.append(Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2))


func _pin_position(feet: Vector2) -> Vector2:
	# The dot stays exactly at the player's feet. Move only the arrow when it
	# would hide a sign, an arch or the very checkpoint we're standing on.
	for offset in [Vector2(0, -24), Vector2(40, -20), Vector2(-40, -20),
			Vector2(0, -59), Vector2(45, -48), Vector2(-45, -48),
			Vector2(65, -16), Vector2(-65, -16)]:
		var pin: Vector2 = feet + offset
		if not FIELD.grow(-20).has_point(pin):
			continue
		if not _labels.any(func(box): return box.grow(19).has_point(pin)):
			return pin
	return feet + Vector2.UP * 24


func _background() -> void:
	var sky := Color("13101f")
	var horizon := Color("502536")
	if data.beacons.has(&"Beacon"):
		horizon = Color("224050")
	elif data.beacons.has(&"Market"):
		horizon = Color("67303e")
	canvas.draw_polygon([FIELD.position, Vector2(FIELD.end.x, FIELD.position.y), Vector2(FIELD.end.x, ROAD),
		Vector2(FIELD.position.x, ROAD)], [sky, sky, horizon, horizon])
	for i in 91:
		var star := FIELD.position + Vector2(10 + (i * 947) % 1040, 8 + (i * 137) % 163)
		canvas.draw_circle(star, 1.2 if i % 7 == 0 else 0.75, Color("ffe5ae66"))
	# Keep silhouettes in shadow. Only the collision trace gets a lit rim.
	var shade := Color("130f1f80")
	for i in 27:
		var h := 19 + (i * 59) % 36
		canvas.draw_rect(Rect2(48 + i * 39, ROAD - h, 44, h), Color("130f1f42"))
	if data.points.has(&"shop_roof") and data.beacons.has(&"Market") and data.points.has(&"watchyard"):
		_street(shade)
	elif data.points.has(&"great_bell"):
		var bell := project(data.points[&"great_bell"])
		for side in [-1, 1]:
			var x: float = bell.x + side * 268 * scale.x
			canvas.draw_rect(Rect2(x - 7, 119, 14, ROAD - 119), shade)
			for y in [128, 208]:
				canvas.draw_line(Vector2(x, y + 38), Vector2(x - side * 42, y), shade, 6, true)
		canvas.draw_rect(Rect2(bell.x - 150, 119, 300, 7), shade)
		for r in range(64, 20, -5):
			canvas.draw_circle(bell, r, Color(Mark.GOLD, 0.016))
	else:
		for i in 17:
			var h := 16 + (i * 17) % 31
			canvas.draw_rect(Rect2(55 + i * 62, ROAD - h, 51, h), shade)
	canvas.draw_line(FIELD.position, Vector2(FIELD.end.x, FIELD.position.y), Color("664553"))


func _street(shade: Color) -> void:
	var market := project(data.beacons[&"Market"])
	var yard := project(data.points[&"watchyard"])
	var wall := lerpf(market.x, yard.x, 0.5)
	for x in range(139, int(wall) - 24, 48):
		if absf(x - market.x) < 60:
			continue
		var y := ROAD - 44 - (x * 31) % 43
		canvas.draw_rect(Rect2(x - 23, y, 46, ROAD - y), shade)
		canvas.draw_colored_polygon([Vector2(x - 26, y), Vector2(x, y - 25), Vector2(x + 26, y)], shade)
		for side in [-1, 1]:
			canvas.draw_rect(Rect2(x + side * 11 - 3, y + 9, 5, 10), Color("ffa76470"))
	canvas.draw_rect(Rect2(wall, ROAD - 46, FIELD.end.x - wall - 44, 46), shade)
	for x in range(int(wall), int(FIELD.end.x - 55), 20):
		canvas.draw_rect(Rect2(x, ROAD - 57, 12, 11), shade)
	for side in [-1, 0, 1]:
		var x: float = yard.x + side * 119
		canvas.draw_rect(Rect2(x - 23, 185, 46, ROAD - 185), shade)
		for i in 3:
			canvas.draw_rect(Rect2(x - 23 + i * 18, 174, 10, 11), shade)
	for ledge in data.ledges:
		var left := project(ledge.position)
		var stripe := ledge.size.x * scale.x / 16.0
		for i in 16:
			var color := Color("d78a5890") if i % 2 else Color("8a3d48b0")
			var x := left.x + i * stripe
			canvas.draw_rect(Rect2(x, left.y, stripe, 11), color)
			canvas.draw_circle(Vector2(x + stripe * 0.5, left.y + 10), stripe * 0.5, color)


func _terrain() -> void:
	var clip := Rect2(project(data.bounds.position), data.bounds.size * scale)
	clip = clip.intersection(Rect2(FIELD.position, Vector2(FIELD.size.x, ROAD + 12 - FIELD.position.y)))
	for block in data.solids:
		var stone := Rect2(project(block.position), block.size * scale).intersection(clip)
		if stone.has_area():
			canvas.draw_rect(stone, STONE)
	# Trace exposed tops so solid walls don't look like ladders.
	for block in data.edges:
		var at := project(block.position)
		if at.y > ROAD or at.y < clip.position.y:
			continue
		var left := maxf(at.x, clip.position.x)
		var right := minf(project(block.end).x, clip.end.x)
		if right <= left:
			continue
		canvas.draw_line(Vector2(left, at.y), Vector2(right, at.y), EDGE, 2)
	for gap in data.pits:
		var x := project(Vector2((gap.x + gap.y) * 0.5, 0)).x
		if data.feet.y > data.ground_y and data.feet.x > gap.x and data.feet.x < gap.y:
			x -= 52
		else:
			_chevron(Vector2(x, ROAD + 12), Vector2.DOWN, 6, Mark.GOLD)
		_text(Vector2(x, 337), "Pit", 16, Mark.GOLD)
	for ledge in data.ledges:
		var a := project(ledge.position)
		var b := a + Vector2.RIGHT * ledge.size.x * scale.x
		canvas.draw_line(a, b, EDGE, 3)
		canvas.draw_line(a + Vector2.DOWN * 5, b + Vector2.DOWN * 5, Color("966549"), 1)
		for tip in [a, b]:
			canvas.draw_line(tip, tip + Vector2.DOWN * 7, Mark.GOLD, 2)
	if not data.lights.is_empty():
		_light_paths()


func _light_paths() -> void:
	var color := Mark.MINT if data.lightstep else Color("998999")
	var highest := data.lights[0]
	for path in data.lights:
		if path.position.y < highest.position.y:
			highest = path
		var start := project(path.position)
		var end := start + Vector2.RIGHT * path.size.x * scale.x
		if data.lightstep:
			canvas.draw_line(start, end, Color(Mark.MINT, 0.17), 10)
			canvas.draw_line(start, end, Mark.MINT, 3)
		else:
			canvas.draw_dashed_line(start, end, color, 1.5, 6)
		for tip in [start + Vector2.RIGHT * 10, end + Vector2.LEFT * 10]:
			canvas.draw_circle(tip, 10, INK)
			Mark.wings(canvas, tip, 0.29, color)
	var at := project(highest.get_center()) + Vector2.UP * 37
	_floating_label(at, "Lightstep active" if data.lightstep else "High path  •  Needs Lightstep Crest",
		color if data.lightstep else MUTED)


func _landmarks() -> void:
	for id in data.beacons:
		var point := data.beacons[id]
		var at := project(point)
		var lit := point == data.checkpoint
		var color := Mark.MINT if lit else Mark.GOLD
		var symbol := at + Vector2.UP * 65
		if at.y < ROAD - 60:
			symbol = at + Vector2(58, -22)
			_text(symbol + Vector2(77, -2), String(id), 18, PAPER)
			_text(symbol + Vector2(77, 18), "Lit" if lit else "Checkpoint", 14, color)
		else:
			_caption(at, String(id), "Checkpoint lit" if lit else "Checkpoint", color)
		canvas.draw_line(at, symbol, color, 2, true)
		_reserve(symbol, 17)
		beacon(canvas, symbol, lit)
	if data.checkpoint != Vector2.INF and not data.checkpoint in data.beacons.values():
		var at := project(data.checkpoint)
		beacon(canvas, at + Vector2.DOWN * 42, true)
		_caption(at, data.checkpoint_name, "Checkpoint", Mark.MINT, 49)
	for id in data.points:
		var at := project(data.points[id])
		match id:
			&"sun_passage":
				_gate(at)
			&"sun_key", &"lightstep_crest":
				var key := id == &"sun_key"
				var color := Mark.GOLD if key else Mark.MINT
				var center := at + Vector2.UP * (42 if key else 32)
				_reserve(center, 19)
				canvas.draw_circle(center, 19, INK)
				canvas.draw_arc(center, 18, 0, TAU, 36, color, 1.5, true)
				if key:
					Mark.key(canvas, center, color, 0.54)
				else:
					Mark.wings(canvas, center, 0.52, color)
				_text(center + Vector2(0 if key else -19, -28), String(id).capitalize(), 15, color)
			&"great_bell":
				_bell(at)
			&"shop_roof":
				_floating_label(at + Vector2.UP * 50, "Shop roof", PAPER)
			&"watchyard":
				_standard(at)


func _gate(at: Vector2) -> void:
	var color := Mark.MINT if data.has_key else Mark.GOLD
	if not data.passage_open:
		_reserve(at + Vector2.UP * 32, 16)
		var top := project(Vector2(0, data.gate_top)).y
		for x in [-6, 0, 6]:
			canvas.draw_line(Vector2(at.x + x, top), at + Vector2(x, 0), color, 2)
		Mark.lock_plate(canvas, at + Vector2.UP * 32, color, 0.64)
	var state := "Open" if data.passage_open else ("Key ready" if data.has_key else "Needs Sun Key")
	_caption(at, "West gate", state, color, -13)


func _door(door: Dictionary) -> void:
	var at := project(door.at)
	var color := Mark.GOLD if door.locked or data.target == door.at else PAPER
	if door.shortcut != &"" and not door.locked:
		color = Mark.MINT
	var top := at + Vector2.UP * 28
	_reserve(at + Vector2.UP * 22, 19)
	canvas.draw_rect(Rect2(top - Vector2(16, 0), Vector2(32, 28)), INK)
	canvas.draw_circle(top, 16, INK)
	canvas.draw_arc(top, 16, PI, TAU, 32, color, 2.5, true)
	for x in [-16, 16]:
		canvas.draw_line(top + Vector2(x, 0), at + Vector2(x, 0), color, 2.5)
		canvas.draw_rect(Rect2(at + Vector2(x - 4, -5), Vector2(8, 5)), color)
	if door.locked:
		Mark.lock_plate(canvas, at + Vector2.UP * 22, color, 0.53)
	elif door.manual:
		_text(at + Vector2.UP * 15, "E", 20, Mark.GOLD)
	else:
		for x in [-4, 4]:
			_chevron(at + Vector2(x, -21), Vector2.RIGHT * door.direction, 6, color)
	var title := "Unexplored" if door.to_id == &"" else String(door.to_id).capitalize()
	if door.sign == "ASCENT":
		_text(at + Vector2(-85, -28), "Ascent", 17, PAPER)
		_text(at + Vector2(-85, -8), title, 14, MUTED)
		return
	var sub := "West Arch" if door.direction < 0 else "East Arch"
	if door.manual:
		sub = "Press E"
	elif door.sign in ["WEST ARCH", "EAST ARCH"]:
		sub = String(door.sign).capitalize()
	elif door.shortcut != &"":
		sub = "Shortcut sealed" if door.locked else "Shortcut open"
	_caption(at, title, sub, color if door.shortcut != &"" or data.target == door.at else MUTED)


func _caption(at: Vector2, title: String, subtitle: String, color: Color, shift := 0.0) -> void:
	var x := clampf(at.x + shift, 116, 1036)
	canvas.draw_line(at + Vector2.DOWN * 5, Vector2(x, 315), Color(color, 0.6), 1, true)
	_text(Vector2(x, 336), title, 17, PAPER)
	_text(Vector2(x, 358), subtitle, 14, color)


func _bell(at: Vector2) -> void:
	_reserve(at, 22)
	canvas.draw_circle(at, 23, Color("ffcf831a"))
	canvas.draw_arc(at, 22, 0, TAU, 40, Mark.GOLD, 1, true)
	canvas.draw_colored_polygon([at + Vector2(-14, 9), at + Vector2(-8, 1), at + Vector2(-6, -9),
		at + Vector2(0, -13), at + Vector2(6, -9), at + Vector2(8, 1), at + Vector2(14, 9)], Mark.GOLD)
	canvas.draw_circle(at + Vector2.DOWN * 12, 2, Mark.GOLD)
	_text(at + Vector2(-85, 6), "Great Bell", 17, PAPER)


func _standard(at: Vector2) -> void:
	var color := Mark.MINT if data.claimed else Mark.GOLD
	var cloth := Color("166669") if data.claimed else Color("982f41")
	canvas.draw_line(at + Vector2(-26, 0), at + Vector2(26, 0), color, 3)
	canvas.draw_colored_polygon([at + Vector2(-17, 2), at + Vector2(17, 2), at + Vector2(17, 46),
		at + Vector2(0, 60), at + Vector2(-17, 46)], cloth)
	if data.claimed:
		Mark.wings(canvas, at + Vector2.DOWN * 26, 0.49, color)
	else:
		canvas.draw_line(at + Vector2.DOWN * 12, at + Vector2.DOWN * 40, color, 3)
		canvas.draw_line(at + Vector2(-8, 20), at + Vector2(8, 20), color, 3)
	_caption(Vector2(at.x, ROAD), "Watchyard", "Claimed" if data.claimed else "Vesper", color)


func _chevron(at: Vector2, direction: Vector2, radius: float, tint: Color) -> void:
	var base := at - direction * radius * 0.5
	var side := direction.orthogonal() * radius
	canvas.draw_polyline([base - side, at + direction * radius * 0.5, base + side], tint, 2.5, true)


func _floating_label(at: Vector2, value: String, tint: Color) -> void:
	# Keep the arrow on the rider's side of the platform, even at its center.
	var feet := project(data.feet)
	var clearance := ThemeDB.fallback_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5 + 26
	if absf(feet.x - at.x) < clearance and feet.y - at.y < 48:
		at.x = feet.x + (clearance if feet.x < at.x else -clearance)
	_text(at, value, 16, tint)


func _text(at: Vector2, value: String, size: int, tint: Color) -> void:
	var extent := ThemeDB.fallback_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	_labels.append(Rect2(at - Vector2(extent.x * 0.5, size), extent))
	var pos := at - Vector2.RIGHT * 175
	canvas.draw_string_outline(ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_CENTER, 350, size, 4, INK)
	canvas.draw_string(ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_CENTER, 350, size, tint)


static func player_pin(surface: Control, at: Vector2, direction: int) -> void:
	for radius in range(30, 17, -2):
		surface.draw_circle(at, radius, Color(Mark.MINT, 0.04))
	surface.draw_circle(at, 18, INK)
	surface.draw_circle(at, 15, Mark.MINT)
	var tip := Vector2(10 * direction, 0)
	surface.draw_colored_polygon([at + tip, at + Vector2(-7 * direction, -9), at - tip * 0.35,
		at + Vector2(-7 * direction, 9)], INK)


static func beacon(surface: Control, at: Vector2, active: bool) -> void:
	var color := Mark.MINT if active else Mark.GOLD
	surface.draw_circle(at, 17, INK)
	surface.draw_arc(at, 15, 0, TAU, 32, color, 1.5, true)
	var diamond := PackedVector2Array([at + Vector2.UP * 10, at + Vector2.RIGHT * 6,
		at + Vector2.DOWN * 10, at + Vector2.LEFT * 6, at + Vector2.UP * 10])
	if active:
		surface.draw_colored_polygon(diamond, color)
		surface.draw_circle(at, 2.5, Color.WHITE)
	else:
		surface.draw_polyline(diamond, color, 2, true)


static func flag(surface: Control, at: Vector2) -> void:
	surface.draw_line(at + Vector2(-6, -9), at + Vector2(-6, 9), PAPER, 2)
	surface.draw_colored_polygon([at + Vector2(-6, -9), at + Vector2(8, -4), at + Vector2(-6, 1)], PAPER)
