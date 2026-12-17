extends Control
## Static title illustration. Draw in a 1152 x 648 frame and extend the edges on resize.

const INK := Color("100d19")
const FIRE := Color("ffcf81")


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var scale_factor := minf(size.x / 1152.0, size.y / 648.0)
	if scale_factor <= 0:
		return
	var frame := size / scale_factor
	var center := Vector2((frame.x - 1152) * 0.72, (frame.y - 648) * 0.5)
	draw_set_transform(center, 0, Vector2.ONE * scale_factor)
	var rng := RandomNumberGenerator.new()
	rng.seed = 731
	var sky := Rect2(-center, frame)
	draw_rect(sky, INK)
	for row in 256:
		var t := row / 255.0
		var tint := INK.lerp(Color("982f41"), smoothstep(0.0, 0.63, t))
		tint = tint.lerp(Color("ff8b51"), smoothstep(0.58, 1.0, t))
		draw_rect(Rect2(sky.position.x, -center.y + t * (440 + center.y), frame.x, (440 + center.y) / 255 + 1), tint)
	var moon := Vector2(866, 236)
	for ring in range(40, 0, -1):
		draw_circle(moon, 144 + ring * 4, Color(1, 0.3, 0.12, 0.013))
	draw_circle(moon, 144, Color("ffbd73"), true, -1, true)
	draw_arc(moon, 154, 0, TAU, 160, Color("ffd69566"), 1.0, true)
	for i in 70:
		var cloud := Vector2(rng.randf_range(430, sky.end.x), rng.randf_range(80, 402))
		var w := rng.randf_range(48, 240)
		var h := rng.randf_range(5.1, 9)
		draw_colored_polygon([cloud, cloud + Vector2(w * 0.67, -h), cloud + Vector2(w, -5)], Color("71163836"))
	for layer in 3:
		var ridge := PackedVector2Array([Vector2(-center.x, sky.end.y)])
		for x in range(-int(center.x) - 60, int(sky.end.x) + 70, 46):
			var y := 339 + layer * 54 + cos(x * 0.014 + layer) * 31 + rng.randf_range(-29, 27)
			ridge.append(Vector2(x, y))
		ridge.append(Vector2(sky.end.x + 70, sky.end.y))
		draw_colored_polygon(ridge, [Color("ac4245"), Color("713047"), Color("402039")][layer])
	for x in range(396, int(sky.end.x) + 40, 41):
		_tower(x, rng.randi_range(342, 421), rng.randi_range(24, 48), Color("37192e"))
	_tower(640, 288, 48, Color("28152a"))
	_tower(688, 335, 32, Color("28152a"))
	_tower(585, 363, 40, Color("28152a"))
	for x in range(390, int(sky.end.x) + 60, 45):
		_tower(x, rng.randi_range(427, 500), rng.randi_range(25, 45), Color("1d1224"))
	for i in 7:
		var wing := Vector2(660 + i * 26, 154 + sin(i * 1.7) * 18)
		draw_polyline([wing + Vector2(-7, -4), wing, wing + Vector2(6, -6)], INK, 2, true)
	# The ridge and the horned figure share a silhouette.
	draw_colored_polygon([Vector2(395, sky.end.y), Vector2(620, 574), Vector2(734, 548), Vector2(705, 523), Vector2(806, 488), Vector2(778, 463), Vector2(875, 440), Vector2(1000, 446), Vector2(1095, 401), Vector2(sky.end.x, 422), sky.end], INK)
	var figure := PackedVector2Array([Vector2(841, 447), Vector2(859, 388), Vector2(831, 407), Vector2(864, 338), Vector2(850, 344), Vector2(869, 302), Vector2(881, 294), Vector2(862, 280), Vector2(851, 243), Vector2(855, 195), Vector2(868, 242), Vector2(888, 257), Vector2(909, 252), Vector2(931, 226), Vector2(947, 183), Vector2(946, 233), Vector2(931, 270), Vector2(915, 293), Vector2(948, 310), Vector2(989, 363), Vector2(953, 346), Vector2(1020, 421), Vector2(940, 384), Vector2(969, 451)])
	draw_colored_polygon(figure, INK)
	draw_polyline(figure, INK, 2, true)
	draw_colored_polygon([Vector2(870, 264), Vector2(884, 272), Vector2(879, 276)], FIRE)
	draw_colored_polygon([Vector2(893, 274), Vector2(911, 263), Vector2(901, 276)], FIRE)
	draw_colored_polygon([Vector2(865, 315), Vector2(912, 294), Vector2(1008, 314), Vector2(1087, 294), Vector2(1046, 318), Vector2(1124, 332), Vector2(1004, 339), Vector2(916, 318)], Color("7a2033"))
	draw_polyline([Vector2(866, 313), Vector2(914, 294), Vector2(1009, 314), Vector2(1087, 294)], Color("db5541"), 3, true)
	for i in 155:
		var ember := Vector2(rng.randf_range(410, sky.end.x), rng.randf_range(24, sky.end.y))
		draw_circle(ember, rng.randf_range(0.5, 1.9), Color(FIRE, rng.randf_range(0.25, 0.84)))
	draw_polygon([Vector2(sky.position.x, 495), Vector2(sky.end.x, 495), Vector2(sky.end.x, 650), Vector2(sky.position.x, 650)], [Color(INK, 0), Color(INK, 0), INK, INK])
	# Fade the landscape to ink beneath the typography.
	if sky.end.y > 650:
		draw_rect(Rect2(sky.position.x, 650, frame.x, sky.end.y - 650), INK)
	draw_rect(Rect2(sky.position.x, sky.position.y, 280 + center.x, frame.y), INK)
	_fade(Rect2(280, sky.position.y, 440, frame.y), INK, Color(INK, 0))


func _fade(rect: Rect2, left: Color, right: Color) -> void:
	draw_polygon([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)], [left, right, right, left])


func _tower(x: int, y: int, width: int, tint: Color) -> void:
	draw_rect(Rect2(x - width * 0.5, y, width, 655 - y), tint)
	draw_colored_polygon([Vector2(x - width * 0.72, y), Vector2(x, y - width * 1.6), Vector2(x + width * 0.72, y)], tint)
	for i in 3:
		draw_rect(Rect2(x - 2, y + 10 + i * 24, 4, 9), Color(FIRE, 0.8))
