extends SceneTree

var failures := 0
var activations := 0

class Target extends CharacterBody2D:
	var hits := 0
	var damage := 0
	func take_hit(amount: int, _direction: Vector2, _knockback: float) -> void:
		hits += 1
		damage += amount

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	PhysicsServer2D.set_active(true)
	var player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var sword = player.get_node("Visual/Sword")
	var body = player.get_node("Visual/Body")
	sword.set_physics_process(false)
	body.set_physics_process(false)
	sword.swing_started.connect(func(): activations += 1)
	check(body.texture == body.ARMOR and not sword._blade.visible, "Only the fractured armor should render")
	var origin: Vector2 = sword.position
	for index in 3:
		sword.request_attack()
		sword._physics_process(0.001)
		check(sword._swing_index == index, "Combo must progress 1, 2, 3")
		body.update_animation(0.0)
		check(body.frame == body.COMBO + [0, 16, 32][index], "Attack-specific windup")
		check(sword.get_animation_frame() == 4 * (index + 1), "Windup must select the correct pose row")
		var windup: float = sword._current_windup_time()
		sword._physics_process(windup - 0.001)
		check(activations == index, "No swing or damage before windup ends")
		body.update_animation(0.0)
		check(body.frame < body.COMBO + [5, 21, 48][index], "No early contact pose near the windup boundary")
		sword._physics_process(0.002)
		check(activations == index + 1, "Swing signal must align with active phase")
		check(sword._phase == sword.Phase.ACTIVE, "Strike must become active")
		body.update_animation(0.0)
		check(body.frame == body.COMBO + [5, 21, 48][index] and sword.position == origin, "Attack pivot must stay fixed")
		sword._physics_process(sword.active_time - 0.001)
		body.update_animation(0.0)
		check(body.frame < body.COMBO + [10, 26, 53][index], "No early recall during the last active millisecond")
		sword._physics_process(0.002)
		check(sword._phase == sword.Phase.RECOVERY, "Strike must recover")
		sword._physics_process(sword.combo_delay + 0.001)
		body.update_animation(0.0)
		if index < 2:
			check(body.frame == body.COMBO + [84, 94][index], "An unchained strike recalls its own plates")
	check(is_equal_approx(sword.finisher_windup_time, 0.24), "Finisher must hold for 240 ms")
	check(sword.finisher_windup_time > sword.windup_time, "Finisher must be delayed")
	sword._physics_process(sword.combo_window + 0.01)
	sword.request_attack()
	sword._physics_process(0.001)
	check(sword._swing_index == 0, "Expired combo must restart at attack one")
	sword.cancel_attack()
	check(sword.get_animation_frame() == -1 and not sword.is_busy(), "Cancel must reset the visual and attack")
	sword.locked = true
	sword.request_attack()
	sword._physics_process(0.01)
	check(not sword.is_busy(), "Dash/stun lock must block attacks")
	sword.locked = false
	sword._physics_process(0.01)
	check(sword.is_busy(), "Buffered input must work after unlock")
	player.take_hit(1, Vector2.RIGHT)
	check(not sword.is_busy() and sword.locked, "Taking damage must cancel animation and damage phase")
	player._on_sword_turn_requested(-1.0)
	check(player.get_node("Visual").scale.x < 0, "Body and sword must flip left together")
	player._respawn()
	check(sword.get_animation_frame() == -1, "Respawn must clear the old attack")
	# Exercise real physics overlaps: windup cannot hit; one target is hit once per swing.
	var target := Target.new()
	target.collision_layer = 4
	target.collision_mask = 1
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(12, 20)
	collider.shape = shape
	target.add_child(collider)
	root.add_child(target)
	player._on_sword_turn_requested(1.0)
	sword._hitbox.rotation = 0.0
	target.global_position = sword.global_position + Vector2(26, 0)
	PhysicsServer2D.space_set_active(root.world_2d.space, true)
	await physics_frame
	await physics_frame
	await physics_frame
	sword.hit_hitstop = 0.0
	sword.finisher_hitstop = 0.0
	sword.finisher_shake = 0.0
	sword.locked = false
	sword._swing_index = 2
	sword._hit_this_swing.clear()
	sword._enter_phase(sword.Phase.WINDUP)
	sword._physics_process(0.20)
	check(target.hits == 0, "Finisher must not damage during anticipation")
	sword._physics_process(0.05)
	sword._physics_process(0.02)
	sword._physics_process(0.02)
	print("DAMAGE CHECK: ", target.hits, " hit, ", target.damage, " damage")
	check(target.hits == 1 and target.damage == sword.finisher_damage, "Finisher must hit once with its configured damage")
	sword.cancel_attack()
	sword._physics_process(0.1)
	check(target.hits == 1, "Cancellation must stop damage")
	target.free()
	player.free()
	print("COMBO TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
