@tool
extends Area2D

## Keys in the Game room catalog and the destination's Entries node.
@export var destination_room: StringName
@export var destination_entry: StringName
@export_enum("Left:-1", "Right:1") var direction := 1:
	set(value):
		direction = value
		queue_redraw()


func _draw() -> void:
	var stone := Color("251926")
	var brass := Color("e1ab6c")
	var light := Color("fff2bc")
	var crown := Vector2(0, -112)
	draw_rect(Rect2(-54, -112, 108, 112), stone)
	draw_circle(crown, 54, stone)
	draw_arc(crown, 45, PI, TAU, 32, brass, 2, true)
	for side in [-1, 1]:
		draw_line(Vector2(45 * side, -112), Vector2(45 * side, 0), brass, 2)
		draw_rect(Rect2(45 * side - 10, -116, 20, 8), brass)
		draw_rect(Rect2(45 * side - 10, -14, 20, 14), brass)
	draw_rect(Rect2(-34, -112, 68, 112), Color("100f1a"))
	draw_circle(crown, 34, Color("100f1a"))
	for i in [0, 1]:
		var tip := Vector2(direction * (i * 15 + 2), -88)
		draw_polyline(PackedVector2Array([tip + Vector2(-direction * 11, -14), tip, tip + Vector2(-direction * 11, 14)]), light, 3.0, true)
