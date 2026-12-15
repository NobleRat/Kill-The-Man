extends "res://levels/level.gd"

signal room_changed(room_id: StringName, entry_id: StringName)
signal transition_failed(reason: String)
signal checkpoint_activated(room_id: StringName, entry_id: StringName)

const Room := preload("res://levels/rooms/room.gd")
const Player := preload("res://player/player.gd")
const RunProgress := preload("res://levels/run_progress.gd")

## Stable room IDs map to independent, player-free scenes.
@export var rooms: Dictionary[StringName, PackedScene]
@export var start_room := &"bridge"
@export var start_entry := &"Start"

var current_room: Room
var current_id: StringName
var current_entry: StringName
var checkpoint_room: StringName
var checkpoint_entry: StringName
var transitioning := false
var progress := RunProgress.new()
var _notice_tween: Tween
var _view_bottom := -INF

@onready var player: Player = $Player
@onready var camera: Camera2D = $Player/Camera2D
@onready var _normal_camera_y := camera.position.y
@onready var _preview: SubViewport = $Preview
@onready var _notice: Label = $Feedback/Notice


func _ready() -> void:
	_preview.world_2d = World2D.new()
	get_viewport().size_changed.connect(_fit_camera)
	checkpoint_room = start_room
	checkpoint_entry = start_entry
	player.death_finished.connect(_recover)
	player.hide()
	player.set_travel_locked(true)
	travel(start_room, start_entry)


func travel(room_id: StringName, entry_id: StringName) -> bool:
	if transitioning or player.is_dead():
		return false
	transitioning = true
	# Finish this physics step before touching the tree. A lethal hit takes priority.
	_load_room.call_deferred(room_id, entry_id)
	return true


func _recover() -> void:
	transitioning = true
	_load_room.call_deferred(checkpoint_room, checkpoint_entry, true)


func _load_room(room_id: StringName, entry_id: StringName, revive := false) -> void:
	if not is_inside_tree():
		return
	if player.is_dead() and not revive:
		transitioning = false
		return
	var scene: PackedScene = rooms.get(room_id)
	if not scene or not scene.can_instantiate():
		_fail("Unknown room '%s'" % room_id)
		return
	var candidate := scene.instantiate()
	if not candidate is Room:
		candidate.free()
		_fail("Room '%s' needs the room script" % room_id)
		return
	var room := candidate as Room
	var error := room.prepare(entry_id)
	if not error.is_empty():
		room.free()
		_fail("%s: %s" % [room_id, error])
		return

	# Use a separate physics world so the old floor cannot validate a bad entry.
	player.set_travel_locked(true)
	room.apply_progress(progress)
	_preview.add_child(room)
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var marker := room.entry(entry_id)
	error = room.validate_spawns(entry_id, player.get_node("CollisionShape2D"))
	if not error.is_empty():
		room.free()
		_fail("%s: %s" % [room_id, error])
		return

	if current_room:
		current_room.free()
	current_room = room
	current_id = room_id
	current_entry = entry_id
	room.reparent($Rooms, false)
	for door in room.doors:
		door.body_entered.connect(_on_door.bind(door))
	for pickup in room.pickups:
		pickup.body_entered.connect(_on_pickup.bind(pickup))
	for gate in room.gates:
		gate.body_entered.connect(_on_gate.bind(gate))
	for checkpoint in room.checkpoints:
		checkpoint.body_entered.connect(_on_checkpoint.bind(checkpoint))
	_refresh_checkpoints()
	player.effect_parent = room
	player.fall_limit = room.fall_y
	_view_bottom = -INF
	camera.position.y = _normal_camera_y
	_fit_camera()
	Effects.clear_shake()
	player.place_at(marker.global_position, revive)
	player.show()
	# The first overlap batch can refer to the player's old position.
	# Keep input and interactions locked until that batch has passed.
	await get_tree().physics_frame
	_finish(entry_id)


func _can_interact(body: Node2D) -> bool:
	return body == player and not transitioning and not player.is_dead()


func _on_door(body: Node2D, door: Room.Door) -> void:
	if not _can_interact(body):
		return
	if door.locked:
		_show_notice("SHORTCUT SEALED", door.locked_hint)
		return
	travel(door.destination_room, door.destination_entry)


func _on_pickup(body: Node2D, pickup: Room.Pickup) -> void:
	if not _can_interact(body) or not progress.collect(pickup.item_id, pickup.ability_id):
		return
	if pickup.ability_id.is_empty():
		_show_notice(String(pickup.item_id).capitalize().to_upper() + " FOUND", pickup.hint)
	else:
		_show_notice(String(pickup.ability_id).capitalize().to_upper() + " UNLOCKED", pickup.hint)
	current_room.apply_progress(progress)


func _on_gate(body: Node2D, gate: Room.Gate) -> void:
	if not _can_interact(body) or gate.opened:
		return
	if not progress.open_shortcut(gate.shortcut_id, gate.required_item):
		_show_notice(String(gate.required_item).capitalize().to_upper() + " NEEDED", gate.locked_hint)
		return
	current_room.apply_progress(progress)
	_show_notice("SHORTCUT OPEN", "The arches now connect both ways.")


func _show_notice(title: String, hint: String) -> void:
	if _notice_tween:
		_notice_tween.kill()
	_notice.text = title + "\n" + hint
	_notice.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(3.0)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.35)


func _on_checkpoint(body: Node2D, checkpoint: Room.Checkpoint) -> void:
	if not _can_interact(body):
		return
	player.set_fall_return(current_room.entry(checkpoint.entry_id).global_position)
	if checkpoint.active:
		return
	checkpoint_room = current_id
	checkpoint_entry = checkpoint.entry_id
	_refresh_checkpoints()
	checkpoint_activated.emit(current_id, checkpoint_entry)


func _refresh_checkpoints() -> void:
	for checkpoint in current_room.checkpoints:
		checkpoint.active = current_id == checkpoint_room and checkpoint.entry_id == checkpoint_entry


func _finish(entry_id: StringName) -> void:
	if not is_inside_tree():
		return
	player.set_travel_locked(false)
	transitioning = false
	progress.visited_rooms[current_id] = true
	room_changed.emit(current_id, entry_id)


func _fail(reason: String) -> void:
	transitioning = false
	if not transition_failed.has_connections():
		push_warning(reason)
	transition_failed.emit(reason)
	if not current_room:
		return
	if player.is_dead():
		# If a checkpoint link breaks, try the starting marker once.
		if checkpoint_room != start_room or checkpoint_entry != start_entry:
			checkpoint_room = start_room
			checkpoint_entry = start_entry
			_recover()
			return
		# Both links failed. The current room's entrance already passed validation.
		player.place_at(current_room.entry(current_entry).global_position, true)
	player.set_travel_locked(false)


func _physics_process(_delta: float) -> void:
	if transitioning or not current_room:
		return
	if player.is_on_floor():
		for path in current_room.light_paths:
			if path.view_below > 0 and path.underfoot(player.global_position):
				_view_bottom = path.global_position.y + path.view_below
	if _view_bottom == -INF:
		return
	# Hold the lower route in view as we step off. Resume normal tracking
	# when jumping up or once the follow camera catches up on the way down.
	var center_y := _view_bottom - get_viewport_rect().size.y * 0.5 / camera.zoom.y
	if player.velocity.y < 0 or player.global_position.y + _normal_camera_y >= center_y:
		_view_bottom = -INF
		camera.position.y = _normal_camera_y
	else:
		camera.position.y = center_y - player.global_position.y


func _fit_camera() -> void:
	if not current_room:
		return
	var bounds := current_room.camera_bounds
	camera.limit_left = bounds.position.x
	camera.limit_top = bounds.position.y
	camera.limit_right = bounds.end.x
	camera.limit_bottom = bounds.end.y
	var ratio := get_viewport_rect().size / Vector2(bounds.size)
	camera.zoom = Vector2.ONE * maxf(1.0, ratio[ratio.max_axis_index()])
