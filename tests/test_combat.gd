extends SceneTree

# Keep real colliders and effects. Step the FSM clocks explicitly so real-time
# hitstop cannot shift a check from one side of a damage window to the other.
var failures := 0
var room: Node2D
var player


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1


func run() -> void:
	await test_melee()
	await test_ranged()
	await test_heavy(false)
	await test_heavy(true)
	await test_projectile_dodge()
	await test_projectile_expiry()
	print("COMBAT TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func actor(path: String, at: Vector2):
	var node = load("res://" + path + ".tscn").instantiate()
	node.position = at
	room.add_child(node)
	node.set_physics_process(false)
	return node


func setup_room(distance: float) -> void:
	room = Node2D.new()
	root.add_child(room)
	var ground = actor("world/block", Vector2(0, 16))
	ground.size = Vector2(1024, 32)
	player = actor("player/player", Vector2(distance, 0))


func approach(kind: String, distance: float):
	setup_room(distance)
	var enemy = actor("enemies/" + kind, Vector2.ZERO)
	await physics_frame
	enemy.velocity = Vector2.DOWN * 10.0
	enemy.move_and_slide()
	check(enemy.is_on_floor(), kind + " fixture must start grounded")
	player.position.y = -200.0
	enemy._act(0.01)
	check(enemy._state == enemy.State.PATROL, kind + " must ignore a high rooftop")
	player.position.y = 0.0
	enemy._act(0.01)
	check(enemy._state != enemy.State.PATROL, kind + " must notice the street-level player")
	enemy._act(0.01)
	await physics_frame
	await physics_frame
	return enemy


func test_melee() -> void:
	var guard = await approach("melee_enemy", 60.0)
	guard._act(0.49)
	check(guard._state == guard.State.WINDUP and player._health == player.max_health,
		"Guard must telegraph without damage")
	guard.take_hit(1, Vector2.LEFT)
	check(guard._state == guard.State.CHASE and guard._stun_timer > 0.0,
		"A hit must interrupt the guard's windup")
	guard._physics_process(0.02)
	check(guard._state == guard.State.CHASE, "No new swing during stun")
	guard._physics_process(guard.stun_time)
	guard._act(0.01)
	guard._act(0.49)
	check(guard._state == guard.State.WINDUP, "Retry must start a full new telegraph")
	guard._act(0.02)
	check(guard._state == guard.State.ATTACK and player._health == player.max_health,
		"Lunge starts before the first damage check")
	player._start_dash()
	guard._act(0.01)
	check(player._health == player.max_health and not guard._hit_player,
		"Dash protection must not consume the swing")
	player._dash_invincible_timer = 0.0
	guard._act(0.01)
	check(player._health == player.max_health - 15, "Swing can connect after dash protection ends")
	check(not player.take_hit(1, Vector2.LEFT), "Damage protection must reject an immediate follow-up")
	player._hurt_invincible_timer = 0.0
	guard._act(0.09)
	check(guard._state == guard.State.ATTACK and player._health == player.max_health - 15,
		"One accepted hit per swing even without protection")
	guard._act(0.02)
	check(guard._state == guard.State.RECOVERY, "Guard recovers after the 120 ms window")
	room.free()


func test_ranged() -> void:
	var mage = await approach("ranged_enemy", 300.0)
	mage._act(1.0)
	mage._act(0.49)
	check(mage._state == mage.State.WINDUP and mage._charge > 0.0, "Mage must visibly charge")
	mage.take_hit(1, Vector2.LEFT, 0.0)
	check(mage._state == mage.State.ENGAGE and mage._charge == 0.0
		and mage._stun_timer > 0.0, "Hit must cancel the cast")
	mage._physics_process(mage.stun_time)
	mage._act(0.99)
	check(mage._state == mage.State.ENGAGE, "Interrupted cast must repeat the first-shot delay")
	mage._act(0.02)
	mage._act(0.49)
	check(mage._state == mage.State.WINDUP and room.find_children("*", "Area2D", false, false).is_empty(),
		"No shot during either charge")
	mage._act(0.02)
	var shots := room.find_children("*", "Area2D", false, false)
	check(mage._state == mage.State.RECOVERY and shots.size() == 1,
		"One completed 500 ms cast must release exactly one projectile")
	room.free()


func test_heavy(protected: bool) -> void:
	var heavy = await approach("heavy_enemy", 100.0)
	heavy._act(0.55)
	heavy.take_hit(1, Vector2.LEFT)
	check(heavy._health == heavy.max_health - 1 and heavy.velocity.is_zero_approx()
		and heavy._stun_timer <= 0.0, "Heavy takes ordinary damage without push or stun")
	var sword = player.get_node("Visual/Sword")
	heavy.take_hit(sword.finisher_damage, Vector2.LEFT, sword.finisher_knockback)
	check(heavy.velocity.x < 0.0 and heavy._stun_timer <= 0.0, "Finisher can push but not stun a heavy")
	heavy._act(0.54)
	check(heavy._state == heavy.State.WINDUP, "Heavy must finish its telegraph despite both hits")
	heavy._act(0.02)
	heavy._act(0.09)
	check(heavy._state == heavy.State.ATTACK and player._health == player.max_health,
		"No damage before the hammer lands")
	if protected:
		player._start_dash()
	heavy._act(0.02)
	check(heavy._state == heavy.State.RECOVERY, "Slam must resolve after 100 ms")
	var expected: int = player.max_health if protected else player.max_health - 40
	check(player._health == expected, "Slam must resolve on the impact tick")
	player._dash_invincible_timer = 0.0
	player._hurt_invincible_timer = 0.0
	heavy._act(0.01)
	check(player._health == expected, "Heavy checks once at impact, protected=%s" % protected)
	room.free()


func test_projectile_dodge() -> void:
	setup_room(0.0)
	var shot = actor("enemies/projectile", Vector2(0, -48))
	shot.velocity = Vector2.RIGHT * 240.0
	player._start_dash()
	await physics_frame
	await physics_frame
	check(shot.overlaps_body(player), "Shot must start inside the protected player")
	shot._physics_process(0.15)
	check(player._health == player.max_health and not shot.is_queued_for_deletion()
		and shot.position.x > 30.0, "Shot passes through a dashing player without bursting")
	room.free()


func test_projectile_expiry() -> void:
	setup_room(0.0)
	var shot = actor("enemies/projectile", Vector2(90, -48))
	shot.velocity = Vector2.RIGHT * 240.0
	await physics_frame
	await physics_frame
	shot._physics_process(3.99)
	check(not shot.is_queued_for_deletion(), "Missed projectile must live for four seconds")
	shot._physics_process(0.02)
	await process_frame
	await process_frame
	check(not is_instance_valid(shot), "Missed projectile must expire without contact")
	room.free()
