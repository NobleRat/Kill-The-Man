extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var body = player.get_node("Visual/Body")
	var sword = player.get_node("Visual/Sword")
	body.set_physics_process(false)
	sword.set_physics_process(false)
	check(body.WALK_MOTION.get_size() == Vector2(724, 543), "Motion resource must have the expected dimensions")
	check(body.get_child_count() == 0, "Complete-body sprite must not be replaced by a detached leg rig")
	for i in 12:
		body._apply_walk_pose(i, 0.0)
		var start: Vector2 = sword._blade.position
		var floor_start: Vector2 = body.offset
		body._apply_walk_pose(i, 0.5)
		var middle: Vector2 = sword._blade.position
		check(not body.use_parent_material and body.material == body._walk_material, "Walk must enable its interpolation shader")
		check(is_equal_approx(body._walk_material.get_shader_parameter("phase"), 0.5), "Intermediate phase must reach the shader")
		body._apply_walk_pose(i, 1.0)
		var end: Vector2 = sword._blade.position
		var floor_end: Vector2 = body.offset
		check(middle.distance_to(start.lerp(end, 0.5)) < 0.001, "Sword hand must move continuously between poses")
		body._apply_walk_pose((i + 1) % 12, 0.0)
		check(end.distance_to(sword._blade.position) < 0.001, "Sword hand must remain continuous across every boundary including loop wrap")
		check(floor_end.distance_to(body.offset) < 0.001, "Ground baseline must remain continuous across pose boundaries")
		check(floor_start.is_finite(), "Ground baseline must remain finite")
	body._apply_walk_pose(3, 0.4)
	body._apply_locomotion(0)
	check(body.use_parent_material, "Idle must restore the ordinary flash material")
	body._apply_walk_pose(3, 0.4)
	body._apply_movement(4)
	check(body.use_parent_material, "Dodge must restore the ordinary material")
	body._apply_walk_pose(3, 0.4)
	body._apply_frame(4)
	check(body.use_parent_material, "Attack must restore the ordinary material")
	player.get_node("Visual").material.set_shader_parameter("flash_amount", 0.6)
	body._apply_walk_pose(3, 0.4)
	check(is_equal_approx(body._walk_material.get_shader_parameter("flash_amount"), 0.6), "Walking must preserve the damage flash")
	player.free()
	print("WALK INTERPOLATION TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
