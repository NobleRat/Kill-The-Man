extends SceneTree

var failures := 0


func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	for width in [32.0, 2.0]:
		await test_ranged(width)
		await test_sword(width)
		await test_enemy("melee_enemy", 33.0, 15, width)
		await test_enemy("heavy_enemy", 66.0, 40, width)
	# Both bodies clear the wall by 1 px. The staff orb overlaps both wall and player.
	await test_ranged(2.0, -16.0, 23.0)
	await test_ranged(32.0, -100.0, 38.0, true)
	await test_platforms()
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


func make_room(width: float) -> Node2D:
	var room := Node2D.new()
	root.add_child(room)
	var floor_block = actor(room, "world/block", Vector2(0, 16))
	floor_block.size = Vector2(512, 32)
	var wall = actor(room, "world/block", Vector2(0, -160))
	wall.name = "Wall"
	wall.size = Vector2(width, 320)
	return room


func sync_overlaps() -> void:
	await physics_frame
	await physics_frame


func test_ranged(width: float, shooter_x := -100.0, target_x := 38.0, one_way := false) -> void:
	var room := make_room(width)
	if one_way:
		var ledge = room.get_node("Wall")
		ledge.position = Vector2(0, -48)
		ledge.size = Vector2(width, 10)
		ledge.get_node("CollisionShape2D").one_way_collision = true
	var player = actor(room, "player/player", Vector2(target_x, 0))
	var ranged = actor(room, "enemies/ranged_enemy", Vector2(shooter_x, 0))
	ranged._player = player
	for blocked in [true, false]:
		if not blocked:
			room.get_node("Wall").queue_free()
		await sync_overlaps()
		ranged._shoot()
		var shot := room.get_child(-1)
		check(shot is Area2D, "Ranged attack must create a projectile")
		# Hitstop from the previous case slows simulation, not physics ticks.
		var elapsed := 0.0
		while is_instance_valid(shot) and elapsed < 1.0:
			elapsed += Engine.time_scale / Engine.physics_ticks_per_second
			await physics_frame
		check(not is_instance_valid(shot), "Projectile must burst on contact")
		var expected: int = player.max_health if blocked else player.max_health - 20
		check(player._health == expected,
			"Ranged: width=%s, shooter=%s, one_way=%s, blocked=%s" % [width, shooter_x, one_way, blocked])
	room.free()


func test_sword(width: float) -> void:
	var room := make_room(width)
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
	await sync_overlaps()
	check(not is_instance_valid(shot), "Sword must remove the exposed projectile")
	room.free()


func test_enemy(kind: String, distance: float, damage: int, width: float) -> void:
	var room := make_room(width)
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


func test_platforms() -> void:
	# Elevated target remains inside the attack zone. Change only terrain type.
	for kind in ["melee_enemy", "heavy_enemy"]:
		var room := make_room(32.0)
		var ledge = room.get_node("Wall")
		ledge.position = Vector2(0, -72)
		ledge.size = Vector2(32, 12)
		var player = actor(room, "player/player", Vector2(38, -64))
		var enemy = actor(room, "enemies/" + kind, Vector2(-38, 0))
		for one_way in [false, true]:
			ledge.get_node("CollisionShape2D").one_way_collision = one_way
			await sync_overlaps()
			check(enemy._hitbox.overlaps_body(player), kind + " must reach the raised target")
			if kind == "melee_enemy":
				enemy._check_hit()
			else:
				enemy._impact()
			var damage: int = enemy.attack_damage if one_way else 0
			check(player._health == player.max_health - damage,
				"%s raised target, one_way=%s" % [kind, one_way])
		room.free()
