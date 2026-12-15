extends "res://levels/level.gd"

signal room_changed(room_id: StringName, entry_id: StringName)
signal transition_failed(reason: String)
signal checkpoint_activated(room_id: StringName, entry_id: StringName)

const Room := preload("res://levels/rooms/room.gd")
const Player := preload("res://player/player.gd")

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

@onready var player: Player = $Player
@onready var camera: Camera2D = $Player/Camera2D
@onready var _preview: SubViewport = $Preview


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
	for checkpoint in room.checkpoints:
		checkpoint.body_entered.connect(_on_checkpoint.bind(checkpoint))
	_refresh_checkpoints()
	player.effect_parent = room
	player.fall_limit = room.fall_y
	_fit_camera()
	Effects.clear_shake()
	player.place_at(marker.global_position, revive)
	player.show()
	# Let the new collision shapes register before accepting more input.
	_finish.call_deferred(entry_id)


func _on_door(body: Node2D, door: Area2D) -> void:
	if body == player:
		travel(door.destination_room, door.destination_entry)


func _on_checkpoint(body: Node2D, checkpoint: Room.Checkpoint) -> void:
	if body != player or transitioning or player.is_dead():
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
