@tool
extends Node2D
## Fixed world-space landmark. Ledges and collisions belong to the Tiles layer.

const IRON := Color("231524")
const WOOD := Color("412034")
const BRASS := Color("d47d3d")
const SUN := Color("ffdb8a")
const HUB := Vector2(610, -870)


func _draw() -> void:
	var hub := HUB
	for radius in range(296, 90, -8):
		draw_circle(hub, radius, Color(1, 0.56, 0.18, 0.026))
	draw_circle(hub, 157, SUN)
	draw_arc(hub, 174, 0, TAU, 96, SUN, 2, true)
	for i in 32:
		var axis := Vector2.from_angle(i * TAU / 32)
		draw_line(hub + axis * 164, hub + axis * (193 if i % 4 == 0 else 177), SUN, 2, true)
	for side: int in [-1, 1]:
		var x := 610 + 268 * side
		draw_rect(Rect2(x - 26, -1130, 52, 1610), WOOD)
		draw_rect(Rect2(x - 15, -1130, 30, 1610), IRON)
		draw_line(Vector2(x - 25 * side, -1112), Vector2(x - 25 * side, 480), BRASS, 2)
		for y in range(-1090, 480, 320):
			draw_rect(Rect2(x - 44, y, 88, 23), IRON)
			draw_line(Vector2(x - 44, y), Vector2(x + 44, y), BRASS, 2)
			draw_line(Vector2(x, y), Vector2(x + 145 * side, y - 146), WOOD, 21)
			for rivet in [-1, 1]:
				draw_circle(Vector2(x + 29 * rivet, y + 12), 3, BRASS)
		var rope := 610 + 202 * side
		draw_line(Vector2(rope, -1110), Vector2(rope, 430), IRON, 4)
		for y in range(-550, 421, 160):
			draw_circle(Vector2(rope, y), 8, IRON)
			draw_circle(Vector2(rope, y), 4, SUN)
	draw_rect(Rect2(264, -1120, 692, 32), IRON)
	draw_line(Vector2(610, -1120), hub, IRON, 16)
	draw_set_transform(hub)
	draw_circle(Vector2(0, 95), 16, IRON)
	draw_rect(Rect2(-23, -105, 46, 27), IRON)
	var outline := PackedVector2Array([Vector2(-115, 78), Vector2(-84, 47), Vector2(-69, -32),
		Vector2(-51, -64), Vector2(-21, -82), Vector2(21, -82), Vector2(51, -64), Vector2(69, -32),
		Vector2(84, 47), Vector2(115, 78), Vector2(115, 90), Vector2(-115, 90)])
	draw_colored_polygon(outline, IRON)
	draw_colored_polygon(PackedVector2Array([Vector2(-85, 59), Vector2(-63, -22), Vector2(-49, -53),
		Vector2(-25, -67), Vector2(-44, -26), Vector2(-54, 59)]), BRASS)
	for y in [-29, 49, 58, 78]:
		var half := 59 if y < 0 else (105 if y == 78 else 79)
		draw_line(Vector2(-half, y), Vector2(half, y), BRASS, 3)
	draw_arc(Vector2(0, 11), 25, 0, TAU, 40, BRASS, 2, true)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(10, 11), Vector2(0, 32), Vector2(-10, 11)]), SUN)
