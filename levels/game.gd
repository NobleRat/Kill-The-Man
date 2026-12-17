extends "res://levels/level.gd"

signal room_changed(room_id: StringName, entry_id: StringName)
signal transition_failed(reason: String)
signal checkpoint_activated(room_id: StringName, entry_id: StringName)

const Pulse := preload("res://effects/cue_pulse.gd")
const SaveManager := preload("res://save/save_manager.gd")
const SaveData := preload("res://save/save_data.gd")
const Room := preload("res://levels/rooms/room.gd")
const Player := preload("res://player/player.gd")
const RunProgress := preload("res://levels/run_progress.gd")

enum Startup { READY, RESTORING, BLOCKED }

## Stable room IDs map to independent, player-free scenes.
@export var rooms: Dictionary[StringName, PackedScene]
@export var start_room := &"bridge"
@export var start_entry := &"Start"

## Only the normal launch scene opts in. Automated runs inject a private slot.
@export var use_player_save := false

## Set before entering the tree. Bare Game scenes are transient by default.
var save_store: SaveManager
## Only set by the menu after explicit replacement confirmation.
var new_run := false
var _startup := Startup.READY
var _read_only := false
var _save_pending := false
var _recovered := false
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
	if use_player_save and not save_store and DisplayServer.get_name() != "headless":
		save_store = SaveManager.new()
	if not save_store:
		_status("Practice — autosave off")
	elif not new_run:
		var result := save_store.read_save()
		if result.error == OK:
			_startup = Startup.RESTORING
			_restore_progress(result.data.progress)
			checkpoint_room = result.data.checkpoint_room
			checkpoint_entry = result.data.checkpoint_entry
			_recovered = result.source != SaveManager.ACTIVE
			_status("")
		elif result.error != ERR_FILE_NOT_FOUND:
			_startup = Startup.BLOCKED
			_status("Save unavailable (%s). Press R for practice without saving." % error_string(result.error))
			return
	travel(checkpoint_room, checkpoint_entry)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and current_room and _can_interact(player):
		for door in current_room.doors:
			if door.manual and door.overlaps_body(player):
				get_viewport().set_input_as_handled()
				_on_door(player, door)
				return
	if not save_store:
		super._unhandled_input(event)
	elif event.is_action_pressed("restart"):
		# Explicit fresh, transient run. No save lookup or overwrite on restart.
		var error := get_tree().change_scene_to_file("res://levels/game.tscn")
		if error != OK:
			_status("Could not restart: " + error_string(error))


func travel(room_id: StringName, entry_id: StringName) -> bool:
	if get_tree().paused or _startup == Startup.BLOCKED or transitioning or player.is_dead():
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
	if _startup == Startup.RESTORING and (room_id != start_room or entry_id != start_entry):
		# Ordinary door entries are not persistent checkpoints.
		if not room.checkpoints.any(func(point): return point.entry_id == entry_id):
			error = "Not a checkpoint"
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

	var entering := current_room != null and not revive
	if current_room:
		current_room.free()
		if _notice_tween:
			_notice_tween.kill()
		_notice.modulate.a = 0.0
	if $Feedback.has_node("Arrival"):
		$Feedback/Arrival.free()
	current_room = room
	current_id = room_id
	current_entry = entry_id
	room.reparent($Rooms, false)
	for door in room.doors:
		if not door.manual:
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
	_finish(entry_id, entering)


func _can_interact(body: Node2D) -> bool:
	return body == player and not transitioning and not player.is_dead()


func _on_door(body: Node2D, door: Room.Door) -> void:
	if not _can_interact(body):
		return
	if door.locked:
		Effects.cues.play(&"Sealed")
		_show_notice("SHORTCUT SEALED", door.locked_hint)
		return
	travel(door.destination_room, door.destination_entry)


func _on_pickup(body: Node2D, pickup: Room.Pickup) -> void:
	if not _can_interact(body) or not progress.collect(pickup.item_id, pickup.ability_id):
		return
	_reward_cue()
	if pickup.ability_id.is_empty():
		_show_notice(String(pickup.item_id).capitalize().to_upper() + " FOUND", pickup.hint)
	else:
		_show_notice(String(pickup.ability_id).capitalize().to_upper() + " UNLOCKED", pickup.hint)
	current_room.apply_progress(progress)
	_autosave()


func _on_gate(body: Node2D, gate: Room.Gate) -> void:
	if not _can_interact(body) or gate.opened:
		return
	if not progress.open_shortcut(gate.shortcut_id, gate.required_item):
		Effects.cues.play(&"Sealed")
		_show_notice(String(gate.required_item).capitalize().to_upper() + " NEEDED", gate.locked_hint)
		return
	current_room.apply_progress(progress)
	_reward_cue()
	_show_notice("SHORTCUT OPEN", "The arches now connect both ways.")
	_autosave()


func _reward_cue() -> void:
	Effects.cues.play(&"Reward")
	Pulse.burst(current_room, player.global_position + Vector2.UP * 78, true)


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
		if _save_pending:
			_autosave()
		return
	checkpoint_room = current_id
	checkpoint_entry = checkpoint.entry_id
	_refresh_checkpoints()
	_autosave()
	Effects.cues.play(&"Beacon")
	Pulse.burst(current_room, checkpoint.global_position + Vector2.UP * 126)
	checkpoint_activated.emit(current_id, checkpoint_entry)


func _refresh_checkpoints() -> void:
	for checkpoint in current_room.checkpoints:
		checkpoint.active = current_id == checkpoint_room and checkpoint.entry_id == checkpoint_entry


func _arrival_cue() -> void:
	Effects.cues.play(&"Arrival")
	var banner := Label.new()
	banner.name = "Arrival"
	banner.text = String(current_id).capitalize().to_upper()
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("normal", _notice.get_theme_stylebox("normal"))
	banner.add_theme_color_override("font_color", Color("ffdf9e"))
	$Feedback.add_child(banner)
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.offset_left = -95
	banner.offset_right = 95
	banner.offset_top = 20
	banner.offset_bottom = 54
	var fade := banner.create_tween()
	fade.tween_interval(1.15)
	fade.tween_property(banner, "modulate:a", 0.0, 0.35)
	fade.tween_callback(banner.queue_free)


func _finish(entry_id: StringName, entering: bool) -> void:
	if not is_inside_tree():
		return
	player.set_travel_locked(false)
	transitioning = false
	if current_room.watchyard:
		current_room.watchyard.conquered.connect(_on_victory)
		current_room.watchyard.activate(player)
	if not progress.visited_rooms.has(current_id):
		progress.visited_rooms[current_id] = true
		if _startup != Startup.RESTORING:
			_autosave()
	_startup = Startup.READY
	if entering:
		_arrival_cue()
	room_changed.emit(current_id, entry_id)


func _on_victory() -> void:
	if not _can_interact(player) or progress.defeated_encounters.has(Room.Watchyard.ID):
		return
	progress.defeated_encounters[Room.Watchyard.ID] = true
	_autosave()
	_reward_cue()
	_show_notice("CAPTAIN VESPER DEFEATED", "The watch fires have changed hands.")


func _fail(reason: String) -> void:
	transitioning = false
	if not current_room:
		transition_failed.emit(reason)
		if _startup == Startup.RESTORING and (checkpoint_room != start_room or checkpoint_entry != start_entry):
			checkpoint_room = start_room
			checkpoint_entry = start_entry
			_status("Checkpoint unavailable. Returned to the start.")
			travel(start_room, start_entry)
		else:
			_startup = Startup.BLOCKED
			_status("Cannot enter the starting room. Save unchanged. Press R to retry in practice.")
		return
	if not transition_failed.has_connections():
		push_warning(reason)
	transition_failed.emit(reason)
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


func _autosave() -> void:
	if not save_store or _read_only:
		return
	var snapshot := SaveData.snapshot(checkpoint_room, checkpoint_entry, progress)
	var error := save_store.write_save(snapshot)
	_save_pending = error != OK
	if _save_pending:
		_status("Save failed (%s). Touch a beacon to retry." % error_string(error))
	else:
		_recovered = false
		_status("")


func _status(message: String) -> void:
	if _recovered:
		message = "Recovered a fallback save. " + message
	if _read_only:
		message += " Content changed: read-only run."
	$Feedback/SaveStatus.text = message.strip_edges()
	$Feedback/SaveStatus.visible = not message.is_empty()


func _restore_progress(saved: RunProgress) -> void:
	# Inspect authored IDs off-tree. No _ready callbacks or active interactions.
	var requirements := {}
	for id in rooms:
		var scene: PackedScene = rooms[id]
		if not scene or not scene.can_instantiate():
			continue
		var room := scene.instantiate()
		if room is Room:
			if saved.visited_rooms.has(id):
				progress.visited_rooms[id] = true
			for node in room.find_children("*", "", true, false):
				if node is Room.Pickup and saved.collected_ids.has(node.item_id):
					progress.collect(node.item_id, node.ability_id)
				elif node is Room.Watchyard and saved.defeated_encounters.has(Room.Watchyard.ID):
					progress.defeated_encounters[Room.Watchyard.ID] = true
				elif node is Room.Gate:
					requirements[node.shortcut_id] = node.required_item
		room.free()
	for id in saved.opened_shortcuts:
		if requirements.has(id):
			progress.open_shortcut(id, requirements[id])
	# Never discard unknown flags on disk.
	for field in SaveData.ID_SETS:
		if progress[field] != saved[field]:
			_read_only = true
			break
