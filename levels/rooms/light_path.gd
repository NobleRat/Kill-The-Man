@tool
extends StaticBody2D
## Origin is the center of the walkable edge. The editor previews the active span.

const Mark := preload("res://levels/rooms/waymark.gd")

@export var ability_id := &"lightstep"
## Optional depth to show below a rider's feet so the old route stays visible.
@export_range(0, 384, 16) var view_below := 0
@export_range(64, 4096, 32) var width := 384:
	set(value):
		width = value
		if is_node_ready():
			_update_width()

var active := false:
	set(value):
		if active == value:
			return
		active = value
		if is_inside_tree():
			$CollisionShape2D.set_deferred("disabled", not active)
		else:
			$CollisionShape2D.disabled = not active
		queue_redraw()


func _ready() -> void:
	_update_width()


func underfoot(feet: Vector2) -> bool:
	var point := to_local(feet)
	return active and absf(point.y) < 1.0 and absf(point.x) <= width * 0.5


func _update_width() -> void:
	($CollisionShape2D.shape as RectangleShape2D).size = Vector2(width, 10)
	queue_redraw()


func _draw() -> void:
	var half := width * 0.5
	var color := Mark.MINT
	if not active and not Engine.is_editor_hint():
		# A dormant pair of wings marks each end without suggesting solid ground.
		for side in [-1, 1]:
			Mark.wings(self, Vector2((half - 18) * side, 4), 0.5, Color(color, 0.42))
		return
	for band in 4:
		draw_rect(Rect2(-half, -2 - band * 3, width, 14 + band * 6), Color(color, 0.055))
	draw_rect(Rect2(-half, 0, width, 10), Color("184450"))
	draw_line(Vector2(-half, 0), Vector2(half, 0), color, 3)
	draw_line(Vector2(-half, 9), Vector2(half, 9), Color(color, 0.6), 1)
	for i in range(32, width, 64):
		var center := Vector2(i - half, 5)
		draw_line(center + Vector2(-23, 0), center + Vector2(23, 0), Color(color, 0.48), 1)
	for side in [-1, 1]:
		var end := Vector2((half - 18) * side, 7)
		draw_circle(end, 15, Mark.INK)
		draw_arc(end, 14, 0, TAU, 24, color, 1.5, true)
		Mark.wings(self, end, 0.4, color)
