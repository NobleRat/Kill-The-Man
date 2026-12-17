extends Control
## Scene-local pause and read-only map. Effects still handles hitstop.

const Door := preload("res://levels/rooms/door.gd")
const Mark := preload("res://levels/rooms/waymark.gd")
const PAPER := Color("ffebc8")
const MUTED := Color("bba8ab")
const FRAME := Color("926547")
const ACTIONS := [&"move_left", &"move_right", &"jump", &"attack", &"dash"]
# Schematic coordinates, not world pixels. Only visited rooms and their exits appear.
@export var layout: Dictionary[StringName, Vector2] = {
	&"bridge": Vector2(-306, 0), &"sanctum": Vector2(44, 0), &"belfry": Vector2(304, -64),
}
var positions: Dictionary[StringName, Vector2] = {}
var discovered: Array[StringName] = []
var routes: Array[Dictionary] = []
var here: StringName
var checkpoint: StringName
var entry: StringName
var checkpoint_label: String
var _drain_tick := false
@onready var game = get_parent().get_parent()


func _ready() -> void:
	set_physics_process(false)
	resized.connect(queue_redraw)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("map") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if visible:
			_drain_tick = true
			set_physics_process(true)
		elif not get_tree().paused and game.current_room and not game.transitioning and not game.player.is_dead():
			get_tree().paused = true
			_refresh()
			$"../Hint".hide()
			show()
			queue_redraw()
	elif visible:
		get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	# Handling events doesn't suppress Input polling. Drop held actions and
	# let the last press/release edge expire before gameplay polls again.
	var edge := _drain_tick
	_drain_tick = false
	for action in ACTIONS:
		if Input.is_action_pressed(action):
			Input.action_release(action)
			edge = true
		if Input.is_action_just_pressed(action) or Input.is_action_just_released(action):
			edge = true
	if edge:
		return
	set_physics_process(false)
	hide()
	$"../Hint".show()
	get_tree().paused = false


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


func _refresh() -> void:
	here = game.current_id
	checkpoint = game.checkpoint_room
	entry = game.checkpoint_entry
	checkpoint_label = "%s  /  %s" % [String(checkpoint).capitalize(), String(entry).capitalize()]
	discovered.clear()
	routes.clear()
	positions.clear()
	for id in game.rooms:
		if game.progress.visited_rooms.has(id):
			discovered.append(id)
			positions[id] = layout.get(id, Vector2.ZERO)
	# Read authored doors off-tree, never enter a room or mutate its state.
	for id in discovered:
		var scene: PackedScene = game.rooms[id]
		if not scene or not scene.can_instantiate():
			continue
		var room := scene.instantiate()
		for node in room.find_children("*", "Area2D", true, false):
			if node is Door:
				_add_route(id, node)
		room.free()


func _add_route(id: StringName, door: Door) -> void:
	var destination := door.destination_room
	if not game.rooms.has(destination):
		return
	positions[destination] = layout.get(destination, Vector2.ZERO)
	var target := destination if destination in discovered else &""
	for route in routes:
		if route.from_id == target and route.to_id == id and route.gate == door.shortcut_id:
			return
	var gate := door.shortcut_id
	routes.append({"from_id": id, "to_id": target, "end": positions[destination], "gate": gate,
		"locked": not gate.is_empty() and not game.progress.opened_shortcuts.has(gate)})


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("100c19bd"))
	var scale_factor := minf(size.x / 1040.0, size.y / 600.0)
	draw_set_transform(size * 0.5, 0, Vector2.ONE * scale_factor)
	var panel := Rect2(-464, -246, 928, 492)
	draw_rect(panel, Color("181322f8"))
	draw_rect(panel, FRAME, false, 2)
	draw_rect(panel.grow(-8), Color("583843"), false, 1)
	for x in [-456, 456]:
		for y in [-238, 238]:
			_diamond(Vector2(x, y), 6, Mark.GOLD)
	_text(Vector2(0, -186), "R E G I O N    M A P", 25, PAPER)
	_text(Vector2(0, -154), "PAUSED     /     %d OF %d ROOMS VISITED" % [discovered.size(), game.rooms.size()], 14, Mark.GOLD)
	for y in [-130, 131]:
		draw_line(Vector2(-397, y), Vector2(397, y), Color("614045"))
		_diamond(Vector2(0, y), 4, FRAME)
	for path in routes:
		_draw_route(positions[path.from_id], path.end, path)
	for id in positions:
		_draw_room(positions[id], id if id in discovered else &"")
	_text(Vector2(0, 169), "Checkpoint    •    " + checkpoint_label, 20, PAPER)
	_text(Vector2(0, 209), "M   /   ESC      Resume", 16, MUTED)


func _draw_route(a: Vector2, b: Vector2, path: Dictionary) -> void:
	var tint := Mark.GOLD if path.locked else Mark.MINT
	if path.gate == &"":
		var mid_point := (a + b) * 0.5
		if a.y != b.y:
			draw_polyline(PackedVector2Array([a, Vector2(mid_point.x, a.y), Vector2(mid_point.x, b.y), b]), FRAME, 3, true)
			_text(mid_point + Vector2.DOWN * 62, "Ascent", 16, PAPER)
		else:
			draw_line(a, b, FRAME, 3, true)
			_text(mid_point + Vector2.UP * 16, "Main road", 16, PAPER)
		return
	var mid := (a + b) * 0.5 + Vector2.DOWN * 78
	var bend := Vector2(0, 78)
	var turn := (b - a) * 0.28
	var points := PackedVector2Array([a + turn, a + turn + bend, b - turn + bend, b - turn])
	if path.locked:
		for i in points.size() - 1:
			draw_dashed_line(points[i], points[i + 1], tint, 2, 7)
		Mark.lock_plate(self, mid, tint)
	else:
		draw_polyline(points, tint, 2, true)
		_diamond(mid, 7, tint)
	var state := "sealed" if path.locked else "open"
	_text(mid + Vector2.DOWN * 38, String(path.gate).capitalize() + "  /  " + state, 15, tint)


func _draw_room(at: Vector2, id: StringName) -> void:
	var color := Mark.MINT if id == here else PAPER
	if id.is_empty():
		color = MUTED
	draw_circle(at, 49, Mark.INK)
	draw_arc(at, 47, 0, TAU, 72, color, 2, true)
	draw_arc(at, 40, 0, TAU, 72, FRAME, 1, true)
	if id == here:
		_diamond(at + Vector2.UP * 49, 7, color)
		var offset := 112 if at.y < -40 else -73
		_text(at + Vector2.DOWN * offset, "YOU ARE HERE", 14, color)
	if id.is_empty():
		_text(at + Vector2.DOWN * 10, "?", 30, MUTED)
	elif id == checkpoint:
		_diamond(at + Vector2.UP * 6, 13, Mark.GOLD)
		_diamond(at + Vector2.UP * 6, 7, PAPER)
		for i in 3:
			var half := 8 + i * 5
			draw_line(at + Vector2(-half, 10 + i * 5), at + Vector2(half, 10 + i * 5), Mark.GOLD, 3)
	else:
		draw_arc(at, 16, PI, TAU, 32, color, 3, true)
		for side in [-1, 1]:
			var foot := at + Vector2(16 * side, 0)
			draw_line(foot, foot + Vector2.DOWN * 19, color, 3)
	var title := "Unexplored" if id.is_empty() else String(id).capitalize()
	_text(at + Vector2.DOWN * 84, title, 23, color)


func _diamond(at: Vector2, radius: float, tint: Color) -> void:
	var x := Vector2.RIGHT * radius
	var y := Vector2.DOWN * radius
	draw_colored_polygon(PackedVector2Array([at - x, at - y, at + x, at + y]), tint)


func _text(at: Vector2, value: String, pixels: int, tint: Color) -> void:
	draw_string(ThemeDB.fallback_font, at - Vector2.RIGHT * 400, value, HORIZONTAL_ALIGNMENT_CENTER, 800, pixels, tint)