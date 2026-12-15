@tool
extends Area2D

const Mark := preload("res://levels/rooms/waymark.gd")

## Both shortcut doors refer to this ID. Only contact here can open the route.
@export var shortcut_id: StringName
@export var required_item: StringName:
	set(value):
		required_item = value
		queue_redraw()
@export var locked_hint: String

var opened := false
var has_key := false


func refresh(is_open: bool, ready_to_open: bool) -> void:
	opened = is_open
	has_key = ready_to_open
	# On contact, wait until the physics server finishes dispatching overlaps.
	# In a staged room, set collision before the first spawn check.
	if is_inside_tree():
		$Bars/CollisionShape2D.set_deferred("disabled", opened)
	else:
		$Bars/CollisionShape2D.disabled = opened
	queue_redraw()


func _draw() -> void:
	var color := Mark.MINT if has_key or opened else Mark.GOLD
	draw_rect(Rect2(-32, -224, 64, 14), Mark.INK)
	draw_line(Vector2(-28, -212), Vector2(28, -212), color, 2)
	if opened:
		for x in [-16, 0, 16]:
			draw_line(Vector2(x, -210), Vector2(x, -196), color, 3)
		return
	draw_rect(Rect2(-24, -210, 48, 210), Mark.INK)
	for x in [-16, 0, 16]:
		draw_line(Vector2(x, -210), Vector2(x, 0), color, 3)
	for y in [-193, -116, -20]:
		draw_rect(Rect2(-25, y - 5, 50, 10), Mark.INK)
		draw_line(Vector2(-23, y), Vector2(23, y), color, 2)
	Mark.lock_plate(self, Vector2(0, -116), color)
	var text := "KEY READY" if has_key else "NEEDS " + String(required_item).capitalize().to_upper()
	Mark.signboard(self, Vector2(0, -247), text, color)
