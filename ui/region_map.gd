extends Control
## Scene-local pause and read-only map. Effects still handles hitstop.

const Door := preload("res://levels/rooms/door.gd")
const Mark := preload("res://levels/rooms/waymark.gd")
const LocalMap := preload("res://ui/local_map.gd")
const LocalChart := preload("res://ui/local_chart.gd")
const PAPER := Color("ffebc8")
const MUTED := Color("cfbabb")
const FRAME := Color("966549")
const PANEL := Mark.INK
const ART_SIZE := Vector2(1152, 648)
const ACTIONS := [&"move_left", &"move_right", &"jump", &"attack", &"dash"]
# Schematic coordinates, not world pixels. Only visited rooms and their exits appear.
@export var layout: Dictionary[StringName, Vector2] = {
	&"bridge": Vector2(-298, 0), &"sanctum": Vector2(0, 0),
	&"belfry": Vector2(0, -58), &"village": Vector2(298, 0),
}
var positions: Dictionary[StringName, Vector2] = {}
var discovered: Array[StringName] = []
var routes: Array[Dictionary] = []
var here: StringName
var checkpoint: StringName
var entry: StringName
var checkpoint_label: String
var local_map: LocalMap
var _title_font := SystemFont.new()
var _drain_tick := false
@onready var game = get_parent().get_parent()


func _ready() -> void:
	_title_font.font_names = PackedStringArray(["Georgia", "Times New Roman", "Liberation Serif", "serif"])
	_title_font.font_weight = 700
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
	if checkpoint not in discovered:
		checkpoint_label = "Unexplored"
	local_map = LocalMap.new(game, discovered)
	# Read authored doors off-tree, never enter a room or mutate its state.
	for id in discovered:
		if id == here:
			for door in game.current_room.doors:
				_add_route(id, door)
			continue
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
	routes.append({"from_id": id, "to_id": target, "end": positions[destination], "gate": gate, "manual": door.manual,
		"locked": not gate.is_empty() and not game.progress.opened_shortcuts.has(gate)})


func _draw() -> void:
	if not local_map:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("0c0913"))
	var factor := minf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	draw_set_transform((size - ART_SIZE * factor) * 0.5, 0, Vector2.ONE * factor)
	var panel := Rect2(26, 20, 1100, 608)
	draw_rect(panel, PANEL)
	draw_rect(panel, FRAME, false, 2)
	draw_rect(panel.grow(-7), Color("543846"), false, 1)
	for x in [33, 1119]:
		for y in [27, 621]:
			_diamond(Vector2(x, y), 5, Mark.GOLD)
	_header()
	LocalChart.new(self, local_map).paint()
	_guide()
	_overview()


func _header() -> void:
	var rose := Vector2(81, 69)
	draw_arc(rose, 21, 0, TAU, 48, FRAME, 1.5, true)
	for i in 8:
		var axis := Vector2.from_angle(TAU * i / 8)
		var side := axis.orthogonal() * 4
		draw_colored_polygon([rose - side, rose + axis * (28 if i % 2 == 0 else 15), rose + side],
			Mark.GOLD if i % 2 == 0 else FRAME)
	draw_circle(rose, 6, PANEL)
	_diamond(rose, 4, PAPER)
	_label(Vector2(124, 55), "LOCAL MAP", 13, Mark.GOLD)
	draw_string(_title_font, Vector2(122, 91), String(here).capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, PAPER)
	LocalChart.player_pin(self, Vector2(333, 70), local_map.facing)
	_label(Vector2(362, 60), "YOU", 13, Mark.MINT)
	_label(Vector2(362, 84), "Facing left" if local_map.facing < 0 else "Facing right", 17, PAPER)
	LocalChart.beacon(self, Vector2(524, 70), true)
	_label(Vector2(549, 60), "CHECKPOINT", 13, Mark.GOLD)
	_label(Vector2(549, 84), checkpoint_label, 17, PAPER)
	LocalChart.flag(self, Vector2(772, 70))
	_label(Vector2(795, 60), "ENTRY", 13, MUTED)
	_label(Vector2(795, 84), String(game.current_entry).capitalize(), 17, PAPER)
	draw_line(Vector2(917, 45), Vector2(917, 94), FRAME)
	_text(Vector2(1013, 60), "P A U S E D", 13, Mark.GOLD)
	_text(Vector2(1013, 84), "M  /  Esc    Resume", 17, PAPER)


func _guide() -> void:
	draw_rect(Rect2(46, 380, 1060, 62), Color("2a1e2d"))
	for y in [380, 442]:
		draw_line(Vector2(46, y), Vector2(1106, y), FRAME)
	var color := Mark.GOLD
	var icon := Vector2(80, 411)
	if local_map.has_key and not local_map.passage_open:
		Mark.key(self, icon, color, 0.65)
	elif here == &"bridge" or here == &"sanctum":
		if local_map.passage_open:
			color = Mark.MINT
			Mark.wings(self, icon, 0.6, color)
		else:
			Mark.lock_plate(self, icon, color, 0.64)
	else:
		_diamond(icon, 8, color)
	_label(Vector2(109, 417), local_map.heading, 18, color)
	draw_line(Vector2(296, 397), Vector2(296, 425), FRAME)
	_label(Vector2(318, 417), local_map.hint, 17, PAPER)


func _overview() -> void:
	draw_string(_title_font, Vector2(68, 529), "Region", HORIZONTAL_ALIGNMENT_LEFT, -1, 29, PAPER)
	_label(Vector2(70, 557), "%d of %d rooms visited" % [discovered.size(), game.rooms.size()], 16, MUTED)
	draw_line(Vector2(272, 475), Vector2(272, 587), Color("60404d"))
	_diamond(Vector2(272, 531), 4, FRAME)
	# Center the part of the region the player can actually see.
	var extent := Rect2(positions[here], Vector2.ZERO)
	for point in positions.values():
		extent = extent.expand(point)
	var origin := Vector2(694 - extent.get_center().x, 532)
	for path in routes:
		_draw_route(origin + positions[path.from_id], origin + path.end, path)
	for id in positions:
		_draw_room(origin + positions[id], id if id in discovered else &"")


func _draw_route(a: Vector2, b: Vector2, path: Dictionary) -> void:
	var mid := (a + b) * 0.5
	if path.gate == &"":
		var next := local_map.next_room
		var returning: bool = not next.is_empty() and ((path.from_id == here and path.to_id == next)
			or (path.to_id == here and path.from_id == next))
		var road := Mark.GOLD if returning else FRAME
		draw_line(a, b, road, 2, true)
		if a.y != b.y:
			_text(mid + Vector2(-46, 5), "Return" if returning else "Ascent", 14, Mark.GOLD if returning else MUTED)
		else:
			_text(mid + Vector2.UP * 11, "Side street" if path.manual else "Main road", 14, Mark.GOLD if returning else MUTED)
		if returning:
			var axis := (positions[next] - positions[here]).normalized()
			var wing := axis.orthogonal() * 6
			draw_colored_polygon([mid - axis * 6 - wing, mid + axis * 7, mid - axis * 6 + wing], road)
		elif a.y == b.y:
			_diamond(mid, 4, FRAME)
		return
	var tint := Mark.GOLD if path.locked else Mark.MINT
	var bend := Vector2.DOWN * 51
	var curve := PackedVector2Array([a, a + bend, b + bend, b])
	if path.locked:
		for i in curve.size() - 1:
			draw_dashed_line(curve[i], curve[i + 1], tint, 1.5, 6)
	else:
		draw_polyline(curve, tint, 2, true)
	mid += bend
	var state := "sealed" if path.locked else "open"
	if path.locked and not local_map.has_key:
		state = "needs Sun Key"
	var caption := String(path.gate).capitalize() + "  •  " + state
	var half := ThemeDB.fallback_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x * 0.5 + 23
	draw_rect(Rect2(mid - Vector2(half, 15), Vector2(half * 2, 30)), PANEL)
	if path.locked:
		Mark.lock_plate(self, mid + Vector2.LEFT * (half - 13), tint, 0.46)
	else:
		_diamond(mid + Vector2.LEFT * (half - 13), 5, tint)
	_text(mid + Vector2(13, 5), caption, 15, tint)


func _draw_room(at: Vector2, id: StringName) -> void:
	var color := Mark.MINT if id == here else PAPER
	var title := String(id).capitalize()
	if id.is_empty():
		title = "Unexplored"
		color = MUTED
	draw_rect(Rect2(at - Vector2(81, 18), Vector2(162, 36)), PANEL)
	if id == here:
		draw_line(at + Vector2(-70, 17), at + Vector2(70, 17), Mark.MINT, 2)
		_diamond(at + Vector2(-70, 17), 3, Mark.MINT)
		_diamond(at + Vector2(70, 17), 3, Mark.MINT)
	if id == checkpoint:
		LocalChart.beacon(self, at + Vector2.LEFT * 57, true)
	elif id.is_empty():
		_text(at + Vector2(-64, 6), "?", 17, color)
		draw_arc(at + Vector2.LEFT * 64, 12, 0, TAU, 32, color, 1.4, true)
	else:
		_diamond(at + Vector2.LEFT * 57, 7, color)
		_diamond(at + Vector2.LEFT * 57, 3, PANEL)
	_text(at + Vector2(9, 6), title, 18, color)


func _diamond(at: Vector2, radius: float, tint: Color) -> void:
	var x := Vector2.RIGHT * radius
	var y := Vector2.DOWN * radius
	draw_colored_polygon([at - x, at - y, at + x, at + y], tint)


func _text(at: Vector2, value: String, pixels: int, tint: Color) -> void:
	draw_string(ThemeDB.fallback_font, at - Vector2.RIGHT * 180, value, HORIZONTAL_ALIGNMENT_CENTER, 360, pixels, tint)


func _label(at: Vector2, value: String, pixels: int, tint: Color) -> void:
	draw_string(ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)
