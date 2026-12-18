@tool
extends RefCounted
## Small, high-contrast signs shared by the two sides of a shortcut and its key.

const INK := Color("191423")
const GOLD := Color("ffcf83")
const MINT := Color("94ffea")


static func signboard(surface: CanvasItem, at: Vector2, text: String, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	var half := width * 0.5 + 14
	surface.draw_rect(Rect2(at.x - half, at.y - 13, half * 2, 26), INK)
	for side in [-1, 1]:
		var edge: Vector2 = at + Vector2.RIGHT * half * side
		surface.draw_line(edge + Vector2.UP * 8, edge + Vector2.DOWN * 8, color, 2)
		surface.draw_circle(edge - Vector2.RIGHT * side * 6, 1.6, color)
	surface.draw_string(font, at + Vector2(-width * 0.5, 5), text, HORIZONTAL_ALIGNMENT_CENTER, width, 14, color)


static func lock_plate(surface: CanvasItem, center: Vector2, color: Color, size := 1.0) -> void:
	surface.draw_circle(center, 25 * size, INK)
	surface.draw_arc(center, 22 * size, 0, TAU, 32, color, 2, true)
	surface.draw_circle(center + Vector2.UP * 5 * size, 6 * size, color)
	surface.draw_colored_polygon(PackedVector2Array([center + Vector2.UP * 6 * size,
			center + Vector2(-5, 11) * size, center + Vector2(5, 11) * size]), color)


static func key(surface: CanvasItem, center: Vector2, color: Color, size := 1.0) -> void:
	surface.draw_arc(center + Vector2.UP * 12 * size, 10 * size, 0, TAU, 24, color, 5 * size, true)
	surface.draw_line(center, center + Vector2.DOWN * 24 * size, color, 5 * size)
	for y in [12, 21]:
		surface.draw_line(center + Vector2(0, y) * size, center + Vector2(11, y) * size, color, 4 * size)


static func wings(surface: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	for side in [-1, 1]:
		for i in 3:
			var tip := Vector2((27 - i * 6) * side, -17 + i * 12)
			var base := Vector2(4 * side, -5 + i * 10)
			surface.draw_colored_polygon(PackedVector2Array([center + base * size, center + tip * size,
					center + (base + Vector2.DOWN * 7) * size]), color)
