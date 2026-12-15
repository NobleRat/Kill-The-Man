extends RefCounted

const WORLD_MASK := 1


# Check only targets already overlapping an attack. Body origins are at the feet,
# so trace between collider centers to avoid hitting the floor under both actors.
static func blocked(source: Node2D, target: Node2D) -> bool:
	var space := source.get_world_2d().direct_space_state
	var ray := PhysicsRayQueryParameters2D.create(_center(source), _center(target), WORLD_MASK)
	var ignored: Array[RID] = []
	var hit := space.intersect_ray(ray)
	while not hit.is_empty():
		if not _is_one_way(hit):
			return true
		# Keep checking for a solid wall behind a pass-through platform.
		ignored.append(hit.rid)
		ray.exclude = ignored
		hit = space.intersect_ray(ray)
	return false


static func _center(node: Node2D) -> Vector2:
	var shape := node.get_node_or_null("CollisionShape2D") as CollisionShape2D
	return shape.global_position if shape else node.global_position


static func _is_one_way(hit: Dictionary) -> bool:
	var body = hit.collider
	if body is TileMapLayer:
		# Tile bodies group multiple cells. Sample just inside the struck tile.
		var point: Vector2 = hit.position - hit.normal * 0.1
		var tile: TileData = body.get_cell_tile_data(body.local_to_map(body.to_local(point)))
		return tile != null and tile.get_collision_polygons_count(0) == 1 and tile.is_collision_polygon_one_way(0, 0)
	if body is CollisionObject2D:
		return body.is_shape_owner_one_way_collision_enabled(body.shape_find_owner(hit.shape))
	return false
