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


static func lock_plate(surface: CanvasItem, center: Vector2, color: Color) -> void:
	surface.draw_circle(center, 25, INK)
	surface.draw_arc(center, 22, 0, TAU, 32, color, 2, true)
	surface.draw_circle(center + Vector2.UP * 5, 6, color)
	surface.draw_colored_polygon(PackedVector2Array([center + Vector2.UP * 6,
			center + Vector2(-5, 11), center + Vector2(5, 11)]), color)
