@tool
extends Area2D

const Mark := preload("res://levels/rooms/waymark.gd")

## Stable, unique ID for the whole run. Mere contact collects this once.
@export var item_id: StringName:
	set(value):
		item_id = value
		queue_redraw()
## Optional passive ability granted alongside the collection flag.
@export var ability_id: StringName:
	set(value):
		ability_id = value
		queue_redraw()
@export var hint: String


func _draw() -> void:
	var center := Vector2(0, -100)
	var color := Mark.GOLD if ability_id.is_empty() else Mark.MINT
	draw_rect(Rect2(-32, -8, 64, 8), Mark.INK)
	draw_rect(Rect2(-24, -16, 48, 8), Mark.INK)
	draw_line(Vector2(-24, -16), Vector2(24, -16), color, 2)
	for radius in range(72, 0, -4):
		draw_circle(center, radius, Color(color, 0.035))
	draw_circle(center, 38, Mark.INK)
	draw_arc(center, 38, 0, TAU, 48, color, 2, true)
	for i in 12:
		var axis := Vector2.from_angle(i * TAU / 12)
		draw_line(center + axis * 43, center + axis * (54 if i % 3 == 0 else 48), color, 2, true)
	if ability_id.is_empty():
		Mark.key(self, center, color)
	else:
		Mark.wings(self, center, 1.0, color)
	Mark.signboard(self, Vector2(0, -181), String(item_id).capitalize().to_upper(), color)
