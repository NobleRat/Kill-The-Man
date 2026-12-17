@tool
extends Area2D

const Mark := preload("res://levels/rooms/waymark.gd")

## Keys in the Game room catalog and the destination's Entries node.
@export var destination_room: StringName
@export var destination_entry: StringName
## Side streets crossing a through route require an explicit key press.
@export var manual := false:
	set(value):
		manual = value
		queue_redraw()
## Optional wayfinding text inside an ordinary arch.
@export var sign: String:
	set(value):
		sign = value
		queue_redraw()
## Leave blank for a normal exit. Both ends of a shortcut share a gate ID.
@export var shortcut_id: StringName:
	set(value):
		shortcut_id = value
		locked = not value.is_empty()
@export var locked_hint: String
@export_enum("Left:-1", "Right:1") var direction := 1:
	set(value):
		direction = value
		queue_redraw()

var locked := false:
	set(value):
		locked = value
		queue_redraw()


func _draw() -> void:
	var stone := Color("251926")
	var brass := Color("e1ab6c")
	var light := Color("fff2bc")
	if not shortcut_id.is_empty():
		brass = Mark.GOLD if locked else Mark.MINT
		var title := "SEALED" if locked else "TO " + String(destination_room).capitalize().to_upper()
		Mark.signboard(self, Vector2(0, -192), title, brass)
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
	if locked:
		for x in [-24, -8, 8, 24]:
			draw_line(Vector2(x, -134), Vector2(x, 0), brass, 2)
		Mark.lock_plate(self, Vector2(0, -88), brass)
		return
	if manual:
		Mark.signboard(self, Vector2(0, -192), "E   •   " + sign, Mark.GOLD)
	elif not sign.is_empty() and shortcut_id.is_empty():
		Mark.signboard(self, Vector2(0, -30), sign, Mark.GOLD)
	for i in [0, 1]:
		var tip := Vector2(direction * (i * 15 + 2), -88)
		draw_polyline(PackedVector2Array([tip + Vector2(-direction * 11, -14), tip, tip + Vector2(-direction * 11, 14)]), light, 3.0, true)
