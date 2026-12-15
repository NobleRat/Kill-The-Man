@tool
extends Area2D

## Name of the safe Marker2D in this room's Entries node.
@export var entry_id: StringName
var active := false:
	set(value):
		active = value
		queue_redraw()


func _draw() -> void:
	var stone := Color("171523")
	var trim := Color("edcb97")
	var light := Color("93fff4") if active else Color("ffbf78")
	var orb := Vector2(0, -126)
	draw_rect(Rect2(-40, -10, 80, 10), stone)
	draw_rect(Rect2(-30, -20, 60, 10), stone)
	draw_colored_polygon(PackedVector2Array([Vector2(-22, -20), Vector2(-12, -84),
			Vector2(-26, -98), Vector2(26, -98), Vector2(12, -84), Vector2(22, -20)]), stone)
	draw_line(Vector2(-22, -90), Vector2(22, -90), trim, 2)
	draw_line(Vector2(-26, -20), Vector2(26, -20), trim, 2)
	draw_circle(orb, 40, stone)
	draw_arc(orb, 34, 0, TAU, 48, trim, 2, true)
	for i in 8:
		var axis := Vector2.from_angle(i * PI / 4.0)
		draw_line(orb + axis * 39, orb + axis * (52 if i % 2 == 0 else 45), trim, 2, true)
	for radius in range(60, 0, -4):
		draw_circle(orb, radius, Color(light, 0.065 if active else 0.018))
	var diamond := PackedVector2Array([orb + Vector2.UP * 22, orb + Vector2.RIGHT * 13,
			orb + Vector2.DOWN * 22, orb + Vector2.LEFT * 13, orb + Vector2.UP * 22])
	if active:
		draw_colored_polygon(diamond, light)
		draw_circle(orb, 6, Color.WHITE)
	else:
		draw_polyline(diamond, light, 3, true)
	var label := "CHECKPOINT LIT" if active else "CHECKPOINT"
	var font := ThemeDB.fallback_font
	var origin := Vector2(-110, -194)
	draw_string_outline(font, origin, label, HORIZONTAL_ALIGNMENT_CENTER, 220, 15, 5, stone)
	draw_string(font, origin, label, HORIZONTAL_ALIGNMENT_CENTER, 220, 15, light)
