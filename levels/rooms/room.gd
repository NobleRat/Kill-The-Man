extends Node2D

const Player := preload("res://player/player.gd")
const Watchyard := preload("res://levels/rooms/watchyard.gd")
const Enemy := preload("res://enemies/enemy.gd")
const Door := preload("res://levels/rooms/door.gd")
const Checkpoint := preload("res://levels/rooms/checkpoint.gd")
const Gate := preload("res://levels/rooms/gate.gd")
const Pickup := preload("res://levels/rooms/pickup.gd")
const LightPath := preload("res://levels/rooms/light_path.gd")
const RunProgress := preload("res://levels/run_progress.gd")

## Room scenes use the same origin as the game. Bounds are in world pixels.
@export var camera_bounds := Rect2i(0, -544, 2496, 1280)
## Feet below this line return to the local marker. Enemies are removed.
@export var fall_y := 704

var watchyard: Watchyard
var doors: Array[Door] = []
var checkpoints: Array[Checkpoint] = []
var gates: Array[Gate] = []
var pickups: Array[Pickup] = []
var light_paths: Array[LightPath] = []


func entry(id: StringName) -> Marker2D:
	var entries := get_node_or_null("Entries")
	if entries:
		for child in entries.get_children():
			if child.name == id and child is Marker2D:
				return child
	return null


# Check ownership before attaching anything to the scene tree.
func prepare(id: StringName) -> String:
	if transform != Transform2D.IDENTITY or not camera_bounds.has_area():
		return "Room needs an identity transform and positive camera bounds"
	if not entry(id):
		return "Missing entry '%s' under Entries" % id
	for node in find_children("*", "", true, false):
		if node is Player or node is Camera2D or node.is_in_group("player"):
			return "Room must not supply its own player or camera"
		if node is Watchyard:
			if watchyard or not node.valid_captain():
				return "Expected one watchyard with a captain"
			watchyard = node
		if node is Door:
			doors.append(node)
		if node is Gate:
			if node.shortcut_id.is_empty() or node.required_item.is_empty():
				return "Gate '%s' needs a shortcut ID and a required item" % node.name
			gates.append(node)
		if node is Pickup:
			if node.item_id.is_empty():
				return "Pickup '%s' needs an item ID" % node.name
			for other in pickups:
				if node.item_id == other.item_id:
					return "Duplicate pickup '%s'" % node.item_id
			pickups.append(node)
		if node is LightPath:
			if node.ability_id.is_empty():
				return "Light path '%s' needs an ability ID" % node.name
			light_paths.append(node)
		if node is Checkpoint:
			if not entry(node.entry_id):
				return "Checkpoint '%s' needs an entry marker" % node.name
			checkpoints.append(node)
		if node is Enemy:
			node.fall_limit = float(fall_y)
	return ""


func apply_progress(progress: RunProgress) -> void:
	if watchyard and not watchyard.cleared and progress.defeated_encounters.has(Watchyard.ID):
		watchyard.restore_victory()
	for pickup in pickups.duplicate():
		if progress.collected_ids.has(pickup.item_id):
			pickups.erase(pickup)
			if is_inside_tree():
				pickup.queue_free()
			else:
				pickup.free()
	for gate in gates:
		gate.refresh(progress.opened_shortcuts.has(gate.shortcut_id), progress.collected_ids.has(gate.required_item))
	for door in doors:
		door.locked = not door.shortcut_id.is_empty() and not progress.opened_shortcuts.has(door.shortcut_id)
	for path in light_paths:
		path.active = progress.unlocked_abilities.has(path.ability_id)


# Called in the isolated preview world once physics has registered the room.
func validate_spawns(id: StringName, collider: CollisionShape2D) -> String:
	var error := spawn_error(entry(id), collider)
	for checkpoint in checkpoints:
		if not error.is_empty():
			break
		if checkpoint.entry_id != id:
			error = spawn_error(entry(checkpoint.entry_id), collider)
	return error


func spawn_error(marker: Marker2D, collider: CollisionShape2D) -> String:
	var feet := marker.global_position
	var size := (collider.shape as RectangleShape2D).size
	var center := feet + collider.position
	if not feet.is_finite() or feet.y >= fall_y or not Rect2(camera_bounds).encloses(Rect2(center - size * 0.5, size)):
		return "Entry '%s' is outside the playable bounds" % marker.name

	var space := get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collider.shape
	# Lift slightly so a flush floor is not counted as an obstruction.
	query.transform = Transform2D(0.0, center + Vector2.UP * 0.1)
	query.collision_mask = 1 | 4 | 8 # Terrain, enemies, doors, gates and pickups.
	query.collide_with_areas = true
	if not space.intersect_shape(query, 1).is_empty():
		return "Entry '%s' intersects terrain, an enemy or an interaction" % marker.name

	for dx in [-size.x * 0.45, 0.0, size.x * 0.45]:
		var foot := feet + Vector2(dx, 0)
		var floor_ray := PhysicsRayQueryParameters2D.create(foot + Vector2.UP, foot + Vector2.DOWN, 1)
		var hit := space.intersect_ray(floor_ray)
		if hit.is_empty() or hit.normal.y > -0.9 or absf(hit.position.y - feet.y) > 0.1:
			return "Entry '%s' needs flat ground under both feet" % marker.name
	return ""
