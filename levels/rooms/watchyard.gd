extends Node2D
## The village patrol is independent of this one permanent victory.

signal conquered
const Captain := preload("res://enemies/captain.gd")
const ID := &"captain_vesper"
const Mark := preload("res://levels/rooms/waymark.gd")
const STONE := Color("41243a")
const TRIM := Color("9c574b")
const STANDARD := Vector2(3780, 65)
var cleared := false
var standard_text: String:
	get: return "WATCHYARD   /   CLAIMED" if cleared else "WATCHYARD   /   VESPER"


func valid_captain() -> bool:
	var captain := get_node_or_null("Captain") as Captain
	return captain != null and captain.stats != null and captain.stats.max_health > 0


func restore_victory() -> void:
	# Only called off-tree before the preview physics step.
	cleared = true
	$Captain.free()


func activate(player: CharacterBody2D) -> void:
	if cleared:
		return
	$Captain.player = player
	$Captain.defeated.connect(_on_defeated, CONNECT_ONE_SHOT)


func _on_defeated() -> void:
	cleared = true
	queue_redraw()
	conquered.emit()


func _draw() -> void:
	var light := Mark.MINT if cleared else Mark.GOLD
	var cloth := Color("166669") if cleared else Color("982f41")
	# Distant keep, ramparts and low wall behind the playable flagstones.
	for x in range(3096, 4500, 140):
		var top := 188 + (x % 73)
		draw_rect(Rect2(x, top, 114, 480 - top), Color("78384a"))
		for i in 4:
			draw_rect(Rect2(x + i * 32, top - 19, 18, 20), Color("78384a"))
			draw_rect(Rect2(x + 17 + i * 25, top + 42, 6, 24), STONE)
	draw_rect(Rect2(3072, 346, 1408, 134), STONE)
	for x in range(3072, 4480, 64):
		draw_rect(Rect2(x, 320, 36, 26), STONE)
		draw_rect(Rect2(x, 351, 61, 4), TRIM)
		draw_rect(Rect2(x, 420, 61, 60), Mark.INK)
	draw_rect(Rect2(3072, 512, 1408, 224), Color("160f1c"))
	for i in 22:
		draw_rect(Rect2(3072 + i * 64, 514, 61, 22), Color("2e1a29"))
	for x in [3176, 3780, 4352]:
		draw_rect(Rect2(x - 53, 75, 106, 405), STONE)
		draw_rect(Rect2(x - 62, 52, 124, 25), Mark.INK)
		for i in 4:
			draw_rect(Rect2(x - 62 + i * 34, 30, 22, 24), Mark.INK)
		draw_rect(Rect2(x - 42, 94, 84, 4), Mark.GOLD)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 34, 98), Vector2(x + 34, 98),
			Vector2(x + 34, 214), Vector2(x, 248), Vector2(x - 34, 214)]), cloth)
		var seal := Vector2(x, 160)
		draw_arc(seal, 22, 0, TAU, 32, light, 2, true)
		if cleared:
			Mark.wings(self, seal, 0.68, light)
		else:
			draw_line(seal + Vector2.UP * 30, seal + Vector2.DOWN * 30, light, 4)
			draw_line(seal + Vector2(-12, -9), seal + Vector2(12, -9), light, 4)
		for side in [-1, 1]:
			var bowl := Vector2(x + side * 57, 306)
			draw_rect(Rect2(bowl + Vector2(-17, 0), Vector2(34, 10)), Mark.INK)
			for r in range(56, 0, -5):
				draw_circle(bowl + Vector2.UP * 16, r, Color(light, 0.052))
			draw_colored_polygon(PackedVector2Array([bowl + Vector2.LEFT * 12,
				bowl + Vector2(4, -44), bowl + Vector2(12, 0)]), light)
	Mark.signboard(self, Vector2(2900, 230), "WATCHYARD   ›", light)
	Mark.signboard(self, STANDARD, standard_text, light)
