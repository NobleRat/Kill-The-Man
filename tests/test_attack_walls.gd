extends SceneTree

var failures := 0


func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	await test_ranged()
	await test_sword()
	await test_enemy("melee_enemy", 33.0, 15)
	await test_enemy("heavy_enemy", 66.0, 40)
	await test_tiles()
	print("ATTACK WALL TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


# Freeze AI and motion, leaving the real hit areas and physics space active.
func actor(room: Node2D, path: String, at: Vector2):
	var node = load("res://" + path + ".tscn").instantiate()
	node.position = at
	room.add_child(node)
	node.set_physics_process(false)
	return node


func make_room() -> Node2D:
	var room := Node2D.new()
	root.add_child(room)
	var floor_block = actor(room, "world/block", Vector2(0, 16))
	floor_block.size = Vector2(512, 32)
	var wall = actor(room, "world/block", Vector2(0, -160))
	wall.name = "Wall"
	wall.size = Vector2(32, 320)
	return room


func sync_overlaps() -> void:
	await physics_frame
	await physics_frame


func test_ranged() -> void:
	var room := make_room()
	var player = actor(room, "player/player", Vector2(38, 0))
	var ranged = actor(room, "enemies/ranged_enemy", Vector2(-100, 0))
	ranged._player = player
	for blocked in [true, false]:
		if not blocked:
			room.get_node("Wall").queue_free()
		await sync_overlaps()
		ranged._shoot()
		var shot := room.get_child(-1)
		check(shot is Area2D, "Ranged attack must create a projectile")
		for tick in 60:
			await physics_frame
			if not is_instance_valid(shot):
				break
		check(not is_instance_valid(shot), "Projectile must burst on contact")
		var expected: int = player.max_health if blocked else player.max_health - ranged.projectile_damage
		check(player._health == expected, "Incorrect projectile damage with wall=%s" % blocked)
	room.free()


func test_sword() -> void:
	var room := make_room()
	var player = actor(room, "player/player", Vector2(38, 0))
	player._on_sword_turn_requested(-1.0)
	var sword = player.get_node("Visual/Sword")
	var target = actor(room, "enemies/enemy", Vector2(-33, 0))
	var shot = actor(room, "enemies/projectile", Vector2(-33, -48))
	var hits := []
	sword.hit_landed.connect(func(body): hits.append(body))
	await sync_overlaps()
	check(sword._hitbox.overlaps_body(target) and sword._hitbox.overlaps_area(shot), "Both targets must overlap the swing")
	sword._check_hits()
	check(target._health == target.max_health, "Sword must not damage through a wall")
	check(not shot.is_queued_for_deletion(), "Sword must not destroy a projectile through a wall")
	check(hits.is_empty(), "Blocked targets must not emit hit feedback")

	room.get_node("Wall").queue_free()
	await sync_overlaps()
	sword._check_hits()
	sword._check_hits()
	check(target._health == target.max_health - 1, "Unblocked target must take one hit in the same swing")
	check(hits.size() == 2 and hits.has(target) and hits.has(shot), "Both exposed targets must register exactly once")
	room.free()


func test_enemy(kind: String, distance: float, damage: int) -> void:
	var room := make_room()
	var player = actor(room, "player/player", Vector2(38, 0))
	var enemy = actor(room, "enemies/" + kind, Vector2(-distance, 0))
	await sync_overlaps()
	check(enemy._hitbox.overlaps_body(player), kind + " must overlap the player")
	for blocked in [true, false]:
		if not blocked:
			room.get_node("Wall").queue_free()
			await sync_overlaps()
		if kind == "melee_enemy":
			enemy._check_hit()
		else:
			enemy._impact()
		var expected: int = player.max_health if blocked else player.max_health - damage
		check(player._health == expected, "%s expected %d HP with wall=%s" % [kind, expected, blocked])
	room.free()


func test_tiles() -> void:
	var room := Node2D.new()
	root.add_child(room)
	var player = actor(room, "player/player", Vector2(-54, 0))
	var sword = player.get_node("Visual/Sword")
	var target = actor(room, "enemies/enemy", Vector2(49, 0))
	var tiles := TileMapLayer.new()
	tiles.tile_set = load("res://world/tiles/grey_tiles.tres")
	tiles.position = Vector2(-32, -48)
	room.add_child(tiles)
	tiles.set_cell(Vector2i.ZERO, 0, Vector2i(2, 0))
	tiles.set_cell(Vector2i.RIGHT, 0, Vector2i(1, 0))
	await sync_overlaps()
	check(sword._hitbox.overlaps_body(target), "Tile test requires a target in reach")
	sword._check_hits()
	check(target._health == target.max_health, "A solid tile behind a one-way tile must block a hit")
	tiles.erase_cell(Vector2i.RIGHT)
	await sync_overlaps()
	sword._check_hits()
	check(target._health == target.max_health - 1, "One-way platforms must preserve attack reach")
	room.free()
