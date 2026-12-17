@tool
extends Node2D
## Painted in world coordinates, behind the two playable tile layers.

const INK := Color("241729")
const BEAM := Color("3b2032")
const RUST := Color("9f4041")
const BRASS := Color("e69655")
const SUN := Color("ffe4a0")
const TEAL := Color("296068")
const Mark := preload("res://levels/rooms/waymark.gd")


func _draw() -> void:
	_skyline()
	# The covered street opens up around the market beacon.
	_house(162, 258, 166)
	_house(431, 280, 205)
	_house(728, 246, 178)
	_house(975, 216, 222)
	_house(1258, 302, 186)
	_house(1540, 240, 215)
	_house(1822, 262, 154)
	_house(2820, 248, 177)
	_house(3040, 186, 138)
	_garland(162, 728, 121, 58)
	_garland(728, 1258, 124, 49)
	_garland(1258, 1822, 110, 65)
	_garland(1822, 2820, 66, 63)
	for i in 4:
		_stall(784 + 224 * i, 320, TEAL if i % 2 else RUST)
	_stall(1800, 284, TEAL)
	_stall(2048, 312, RUST)
	_stall(2672, 312, TEAL)
	_stall(2920, 284, RUST)
	for x in [600, 1630, 2200, 2536]:
		draw_rect(Rect2(x - 5, 256, 10, 224), INK)
		draw_line(Vector2(x - 28, 265), Vector2(x + 28, 265), BEAM, 6)
		_lantern(Vector2(x, 236))
	Mark.signboard(self, Vector2(600, 294), "MARKET   ›", Mark.GOLD)
	Mark.signboard(self, Vector2(1630, 294), "‹   SANCTUM", Mark.GOLD)
	Mark.signboard(self, Vector2(2200, 294), "MARKET", Mark.GOLD)
	_paving()


func _skyline() -> void:
	var moon := Vector2(2368, 111)
	_glow(moon, 190)
	draw_circle(moon, 62, SUN)
	draw_arc(moon, 69, 0, TAU, 80, Color(SUN, 0.48), 1.5, true)
	for i in 112:
		var star := Vector2((i * 853) % 3072, (i * 137) % 525 - 340)
		draw_circle(star, 1.6 if i % 7 == 0 else 0.9, Color(SUN, 0.64))
	for i in 40:
		var x := i * 80
		var y := 246 + (i * 121) % 91
		var shade := Color("7e4050") if i % 3 else Color("663448")
		draw_rect(Rect2(x, y, 82, 480 - y), shade)
		_triangle(Vector2(x + 41, y - 64), 47, 65, shade)
		for j in 3:
			draw_rect(Rect2(x + 14 + 20 * j, y + 14, 6, 18), BRASS if (i + j) % 4 == 0 else BEAM)
	draw_rect(Rect2(0, 388, 3072, 92), Color("562d40"))


func _house(x: int, width: int, eaves: int) -> void:
	draw_set_transform(Vector2(x, eaves))
	var half := width * 0.5
	var peak := Vector2(0, -half * 0.9)
	var plaster := Color("80404a") if x % 3 else Color("704052")
	draw_rect(Rect2(-half, 0, width, 480 - eaves), plaster)
	draw_rect(Rect2(half * 0.52, peak.y + 8, 24, half), BEAM)
	draw_rect(Rect2(half * 0.52 - 4, peak.y, 32, 10), INK)
	_triangle(peak, half, -peak.y, plaster)
	for y in [0, 100, 200]:
		draw_rect(Rect2(-half, y, width, 11), BEAM)
	for side in [-1, 1]:
		var edge := Vector2(side * half, 0)
		draw_line(edge, edge + Vector2.DOWN * (480 - eaves), INK, 12)
		draw_line(edge, Vector2(0, 100), BEAM, 8)
		draw_line(peak, edge + Vector2(side * 15, 14), INK, 21)
		draw_line(peak + Vector2.UP * 10, edge + Vector2(side * 15, 4), RUST, 5)
		_window(Vector2(side * half * 0.53, 46))
	draw_line(Vector2.ZERO, Vector2(0, 480 - eaves), BEAM, 9)
	_window(Vector2(0, -38))
	draw_set_transform(Vector2.ZERO)


func _window(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2(20, 28), Vector2(40, 60)), INK)
	for side in [-1, 1]:
		var pane := at + Vector2(side * 8, 0)
		draw_circle(pane + Vector2.UP * 13, 6, SUN)
		draw_rect(Rect2(pane - Vector2(6, 13), Vector2(12, 37)), BRASS)
	draw_line(at + Vector2.LEFT * 18, at + Vector2.RIGHT * 18, INK, 4)
	_glow(at, 46)


func _stall(x: int, y: int, cloth: Color) -> void:
	draw_set_transform(Vector2(x, y))
	var height := 480 - y
	draw_rect(Rect2(-106, 10, 212, height - 10), Color("623441"))
	for side in [-1, 1]:
		draw_rect(Rect2(side * 98 - 7, 10, 14, height - 10), INK)
		draw_line(Vector2(98 * side, 90), Vector2(50 * side, 40), BEAM, 8)
	for i in 8:
		var stripe := cloth if i % 2 == 0 else Color("d79c68")
		draw_rect(Rect2(-112 + i * 28, 0, 28, 32), stripe)
		draw_circle(Vector2(-98 + i * 28, 30), 14, stripe.darkened(0.16))
	draw_rect(Rect2(-103, height - 46, 206, 46), BEAM)
	for i in 3:
		var fruit: Color = [Color("cc6545"), Color("c5a352"), Color("779271")][i]
		for j in 5:
			draw_circle(Vector2(-82 + i * 62 + j * 10, height - 49 - (j % 2) * 6), 7, fruit)
		draw_rect(Rect2(-90 + i * 62, height - 46, 58, 12), Color("99503d"))
	_lantern(Vector2(-76, 63))
	draw_set_transform(Vector2.ZERO)


func _garland(left: int, right: int, top: int, sag: int) -> void:
	var last := Vector2(left, top)
	for i in 25:
		var t := i / 24.0
		var knot := Vector2(lerpf(left, right, t), top + sag * sin(PI * t))
		draw_line(last, knot, INK, 3, true)
		if i % 6 == 3:
			_lantern(knot + Vector2.DOWN * 18)
		elif i % 2 == 0:
			_triangle(knot + Vector2.DOWN * 24, 9, -24, BRASS if i % 4 else TEAL)
		last = knot


func _triangle(tip: Vector2, half: float, h: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(half, h), tip + Vector2(-half, h)]), tint)


func _lantern(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2(10, 15), Vector2(20, 30)), INK)
	draw_rect(Rect2(at - Vector2(6, 10), Vector2(12, 20)), SUN)
	_triangle(at + Vector2.UP * 22, 14, 10, INK)
	_glow(at, 52)


func _glow(center: Vector2, radius: int) -> void:
	for i in range(10, 0, -1):
		draw_circle(center, i * radius * 0.1, Color(1, 0.53, 0.18, 0.055))


func _paving() -> void:
	draw_rect(Rect2(0, 512, 3072, 240), Color("160f1c"))
	for row in 4:
		for i in 48:
			var stone := Rect2(i * 64 + (row % 2) * 32, 514 + row * 24, 61, 21)
			draw_rect(stone, Color(BEAM, 0.57 - row * 0.15))
