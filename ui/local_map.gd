extends RefCounted
## One pause-time reading of the committed room. All coordinates are room pixels.

const Room := preload("res://levels/rooms/room.gd")
const GreatBell := preload("res://levels/rooms/great_bell.gd")

var bounds: Rect2
var feet: Vector2
var facing: int
var arrival: Vector2
var checkpoint := Vector2.INF
var checkpoint_name: String
var ground_y := -INF
var solids: Array[Rect2] = []
var edges: Array[Rect2] = []
var ledges: Array[Rect2] = []
var pits: Array[Vector2] = []
var lights: Array[Rect2] = []
var gate_top: float
var doors: Array[Dictionary] = []
var beacons: Dictionary[StringName, Vector2] = {}
var points: Dictionary[StringName, Vector2] = {}
var has_key: bool
var passage_open: bool
var lightstep: bool
var claimed: bool
var heading: String
var hint: String
var target := Vector2.INF
var next_room: StringName


func _init(game, known: Array[StringName]) -> void:
	var room: Room = game.current_room
	bounds = Rect2(room.camera_bounds)
	feet = room.to_local(game.player.global_position)
	facing = game.player.facing_direction()
	arrival = room.to_local(room.entry(game.current_entry).global_position)
	if game.current_id == game.checkpoint_room:
		var marker := room.entry(game.checkpoint_entry)
		if marker:
			checkpoint = room.to_local(marker.global_position)
			checkpoint_name = String(marker.name).capitalize()
	for node in room.get_node("Entries").get_children():
		if node is Marker2D:
			ground_y = maxf(ground_y, room.to_local(node.global_position).y)
	for layer: TileMapLayer in room.find_children("*", "TileMapLayer", true, false):
		if layer.enabled and layer.collision_enabled and layer.tile_set:
			_read_tiles(layer, room)
	_find_gaps()
	for path in room.light_paths:
		lights.append(_shape_rect(room, path.get_node("CollisionShape2D")))
	for door in room.doors:
		var seen := door.destination_room in known
		# Local directions are safe. Destination signs need a committed visit.
		doors.append({"at": room.to_local(door.global_position), "direction": door.direction,
			"to_id": door.destination_room if seen else &"", "manual": door.manual,
			"sign": door.sign if seen or door.sign in ["ASCENT", "WEST ARCH", "EAST ARCH"] else "",
			"locked": door.locked, "shortcut": door.shortcut_id})
	doors.sort_custom(func(a, b): return a.at.x < b.at.x)
	for gate in room.gates:
		points[gate.shortcut_id] = room.to_local(gate.global_position)
		if gate.shortcut_id == &"sun_passage":
			gate_top = _shape_rect(room, gate.get_node("Bars/CollisionShape2D")).position.y
	for pickup in room.pickups:
		points[pickup.item_id] = room.to_local(pickup.global_position)
	for beacon in room.checkpoints:
		beacons[beacon.entry_id] = room.to_local(beacon.global_position)
	var bell := room.get_node_or_null("GreatBell") as GreatBell
	if bell:
		points[&"great_bell"] = room.to_local(bell.to_global(GreatBell.HUB))
	if room.watchyard:
		points[&"watchyard"] = room.to_local(room.watchyard.to_global(Room.Watchyard.STANDARD))
		claimed = room.watchyard.cleared
	has_key = game.progress.collected_ids.has(&"sun_key")
	passage_open = game.progress.opened_shortcuts.has(&"sun_passage")
	lightstep = game.progress.unlocked_abilities.has(&"lightstep")
	_guide(game.current_id, known)


func _shape_rect(room: Room, collider: CollisionShape2D) -> Rect2:
	var size := (collider.shape as RectangleShape2D).size
	var transform := room.global_transform.affine_inverse() * collider.global_transform
	return transform * Rect2(-size * 0.5, size)


func _read_tiles(layer: TileMapLayer, room: Room) -> void:
	# The region uses rectangular collision polygons. Coalesce adjacent tiles
	# of the same type, retaining the thin one-way tops and holes in the floor.
	if layer.tile_set.get_physics_layers_count() == 0:
		return
	var pitch := layer.tile_set.tile_size.x
	var transform := room.global_transform.affine_inverse() * layer.global_transform
	for cell in layer.get_used_cells():
		var tile := layer.get_cell_tile_data(cell)
		if not tile or tile.get_collision_polygons_count(0) == 0:
			continue
		var left := cell + Vector2i.LEFT
		var above := layer.get_cell_tile_data(cell + Vector2i.UP)
		if layer.get_cell_tile_data(left) == tile and layer.get_cell_tile_data(left + Vector2i.UP) == above:
			continue
		var end := cell + Vector2i.RIGHT
		while layer.get_cell_tile_data(end) == tile and layer.get_cell_tile_data(end + Vector2i.UP) == above:
			end.x += 1
		var polygon := tile.get_collision_polygon_points(0, 0)
		var block := Rect2(polygon[0], Vector2.ZERO)
		for vertex in polygon:
			block = block.expand(vertex)
		block.position += layer.map_to_local(cell)
		block.size.x += (end.x - cell.x - 1) * pitch
		block = transform * block
		if tile.is_collision_polygon_one_way(0, 0):
			ledges.append(block)
			if layer.name == &"ShopRoof":
				points[&"shop_roof"] = Vector2(block.get_center().x, block.position.y)
		else:
			solids.append(block)
			if not above:
				edges.append(block)


func _find_gaps() -> void:
	var road := solids.filter(func(r): return r.position.y <= ground_y and r.end.y > ground_y)
	road.sort_custom(func(a, b): return a.position.x < b.position.x)
	var edge := bounds.position.x
	for block in road:
		if edge < block.position.x:
			pits.append(Vector2(edge, block.position.x))
		edge = maxf(edge, block.end.x)


func _on_gallery() -> bool:
	# Walking left on the Ascent ledge would immediately re-enter the tower.
	for door in doors:
		if door.sign == "ASCENT":
			for ledge in ledges:
				if ledge.has_point(door.at) and feet.x < ledge.end.x and feet.y <= ledge.position.y + 1:
					return true
	return false


func _guide(here: StringName, known: Array[StringName]) -> void:
	# The key readies the bars. Only contact on the Bridge opens BOTH arches.
	if has_key and not passage_open and &"bridge" in known:
		heading = "Sun Key held"
		if here == &"bridge" and points.has(&"sun_passage"):
			target = points[&"sun_passage"]
			hint = "Go left and touch the west gate to open the Sun Passage."
			return
		var next := &"bridge" if here == &"sanctum" else &"sanctum"
		for door in doors:
			if door.to_id != next or door.locked:
				continue
			target = door.at
			next_room = door.to_id
			if _on_gallery():
				hint = "Drop right from the gallery, then go left through the West Arch to the Bridge."
			elif here == &"sanctum":
				hint = "Take the West Arch on the lower left. Cross the Bridge to the west gate."
			elif here == &"belfry" and feet.y < ground_y - 1:
				hint = "Drop right and exit left. Cross the Sanctum to reach the Bridge’s west gate."
			else:
				hint = "Return left to the Sanctum. Its West Arch leads back to the Bridge’s west gate."
			return
	if here == &"belfry":
		heading = "Return route"
		hint = "The return arch is on the lower left. Drop down the right side from the Crown."
	elif here == &"village":
		heading = "Market street"
		hint = "The shop roof rejoins the street before Market. The return arch is on the far left."
	elif _on_gallery():
		heading = "Gallery"
		hint = "Drop right to reach the street. The Ascent arch on the left leads back up."
	elif passage_open:
		heading = "Sun Passage open"
		if here == &"bridge":
			hint = "The glowing path crosses the pit both ways." if lightstep else "The Lightstep Crest lies just left of the west gate."
		elif &"bridge" in known:
			hint = "The shortcut leads to the west gate. The West Arch leads to the far end of the Bridge."
		else:
			hint = "Both arches are open. The right arch takes the shortcut."
	elif has_key:
		heading = "Sun Key held"
		hint = "The shortcut stays sealed until you touch the gate on the other side."
	elif here == &"bridge":
		heading = "West gate sealed"
		hint = "Go right through the East Arch to look for the Sun Key."
		if &"sanctum" in known:
			hint = "Take the East Arch to the Sanctum. Look for the Sun Key beyond the Beacon."
	else:
		heading = "Shortcut sealed"
		hint = "Find the Sun Key beyond the Beacon. The right arch opens from the other side."
