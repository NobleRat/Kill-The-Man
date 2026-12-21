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
	# This suite exercises the archived interpolated mesh explicitly.
	player.get_node("Visual/Body").set_script(load("res://player/combo_visual.gd"))
	root.add_child(player)
	player.set_physics_process(false)
	var body = player.get_node("Visual/Body")
	var sword = player.get_node("Visual/Sword")
	body.set_physics_process(false)
	sword.set_physics_process(false)
	check(body.get_child_count() == 0, "Walk must stay on the same body sprite")
	var visual := player.get_node("Visual") as Node2D
	var previous: Vector2
	# Draw a complete cycle, sampling each interval at four render times. This
	# includes the last-to-first seam and both phases of floor contact.
	for tick in 65:
		body._walk(body.walk_cycle_distance / 64.0, 0.1)
		var grip: Vector2 = body._walk_pose.grip
		var physics_boot: Transform2D = body._walk_pose.boots[0]
		var blade: Vector2 = sword._blade.position
		var distance: float = body._walk_distance
		for sub in 5:
			var fraction := sub * 0.25
			body._sample_walk(body._render_pose, fraction)
			var pose = body._render_pose
			if tick > 0 and sub == 0:
				check(previous.distance_to(pose.grip) < 0.001, "Grip must meet exactly at physics boundaries")
			if sub == 4:
				check(grip.distance_to(pose.grip) < 0.001, "Rendered grip must meet the current physics pose")
				check(physics_boot.is_equal_approx(pose.boots[0]), "Rendered ankle must meet the current physics pose")
			var t := fposmod((distance - (1.0 - fraction) * body._step) / body.walk_cycle_distance, 1.0)
			if tick > 0 and t >= 0.06 and t < 0.29:
				var ankle: Vector2 = pose.boots[0].origin
				var planted_x: float = (ankle.x - body.WalkPose.CENTER) * body._unit() + t * body.walk_cycle_distance
				check(absf(planted_x - body.WalkPose.LEAD * body.walk_cycle_distance) < 0.01, "Render samples must preserve the foot plant")
			previous = pose.grip
		check(distance == body._walk_distance and grip == body._walk_pose.grip and blade == sword._blade.position,
			"Drawing between ticks must not feed back into gait or sword timing")
	visual.material.set_shader_parameter("flash_amount", 0.6)
	visual.material.set_shader_parameter("tint_amount", 0.4)
	check(body.use_parent_material and body.texture is MeshTexture, "Walking must use the shared damage flash and tint")
	body._apply_locomotion(0)
	check(body.use_parent_material and not body.is_processing(), "Idle must stop walk rendering")
	body._walk(5.5, 0.1)
	body._apply_movement(4)
	check(body.use_parent_material and not body.is_processing(), "Dodge must stop walk rendering")
	body._walk(5.5, 0.1)
	body._apply_frame(4)
	check(body.use_parent_material and not body.is_processing(), "Attack must stop walk rendering")
	check(is_equal_approx(visual.material.get_shader_parameter("flash_amount"), 0.6)
		and is_equal_approx(visual.material.get_shader_parameter("tint_amount"), 0.4), "Walk transitions must leave hit feedback intact")
	player.free()
	print("WALK INTERPOLATION TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
