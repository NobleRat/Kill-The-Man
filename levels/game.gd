extends "res://levels/level.gd"

signal room_changed(room_id: StringName, entry_id: StringName)
signal transition_failed(reason: String)

const Room := preload("res://levels/rooms/room.gd")
const Player := preload("res://player/player.gd")

## Stable room IDs map to independent, player-free scenes.
@export var rooms: Dictionary[StringName, PackedScene]
@export var start_room := &"bridge"
@export var start_entry := &"Start"

var current_room: Room
var current_id: StringName
var transitioning := false

@onready var player: Player = $Player
@onready var camera: Camera2D = $Player/Camera2D
@onready var _preview: SubViewport = $Preview


func _ready() -> void:
	_preview.world_2d = World2D.new()
	get_viewport().size_changed.connect(_fit_camera)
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


func _load_room(room_id: StringName, entry_id: StringName) -> void:
	if player.is_dead():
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
	var marker := room.entry(entry_id)
	error = room.spawn_error(marker, player.get_node("CollisionShape2D"))
	if not error.is_empty():
		room.free()
		_fail("%s: %s" % [room_id, error])
		return

	if current_room:
		current_room.free()
	current_room = room
	current_id = room_id
	room.reparent($Rooms, false)
	for door in room.doors:
		door.body_entered.connect(_on_door.bind(door))
	player.effect_parent = room
	player.fall_limit = room.fall_y
	_fit_camera()
	player.place_at(marker.global_position)
	player.show()
	# Let the new collision shapes register before accepting more input.
	_finish.call_deferred(entry_id)


func _on_door(body: Node2D, door: Area2D) -> void:
	if body == player:
		travel(door.destination_room, door.destination_entry)


func _finish(entry_id: StringName) -> void:
	player.set_travel_locked(false)
	transitioning = false
	room_changed.emit(current_id, entry_id)


func _fail(reason: String) -> void:
	transitioning = false
	if current_room:
		player.set_travel_locked(false)
	if not transition_failed.has_connections():
		push_warning(reason)
	transition_failed.emit(reason)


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
