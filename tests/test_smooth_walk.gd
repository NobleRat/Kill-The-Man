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
	# Retain coverage of the archived spectral mesh, not the default Unbound player.
	player.get_node("Visual/Body").set_script(load("res://player/combo_visual.gd"))
	root.add_child(player)
	player.set_physics_process(false)
	var body = player.get_node("Visual/Body")
	var sword = player.get_node("Visual/Sword")
	body.set_physics_process(false)
	sword.set_physics_process(false)
	check(body._walk_skins.size() == 8, "All eight spectral flame cells must be available when walking")
	check(body.get_child_count() == 0, "Detached leg rig must not be instantiated")
	var hand_positions := {}
	var flames := {}
	var previous := Vector2.ZERO
	var furthest := 0.0
	var hitbox: Transform2D = sword._hitbox.global_transform
	for i in 100:
		body._idle_time = fmod(i / 60.0, 8 * body.IDLE_FRAME_SECONDS)
		body._walk(5.5, 1.0 / 60.0)
		check(body.texture is MeshTexture and body.texture.base_texture == body.LOCOMOTION_SHEET, "All armor must come from the spectral atlas")
		check(body.self_modulate.a == 1.0, "Complete body must stay visible")
		check(body.texture.mesh.get_surface_count() == 1, "One mesh surface must carry the complete walking pose")
		flames[body.texture] = true
		hand_positions[sword._blade.position] = true
		var grip: Vector2 = body.position + (body._walk_pose.grip + body.offset) * body.scale
		check(grip.distance_to(sword.position + sword._blade.position) < 0.01, "Blade must stay at the gauntlet")
		check(sword._hitbox.global_transform == hitbox, "Arm swing must not move the attack hitbox")
		if i > 6:
			furthest = maxf(furthest, previous.distance_to(grip) * player.MODEL_SCALE)
		previous = grip
	check(flames.size() == 8, "Flame animation must keep running while moving")
	check(hand_positions.size() > 80 and furthest < 2.0, "Grip should swing continuously without a sudden jump")
	var ghost = load("res://effects/afterimage.gd").new()
	root.add_child(ghost)
	ghost.copy_from(player.get_node("Visual"), 0.5)
	check(ghost._layers.size() == 1 and ghost._layers[0].texture == body.texture, "Afterimage must capture the current complete pose")
	body._apply_locomotion(0)
	check(body.texture.atlas == body.LOCOMOTION_SHEET, "Idle must restore animated flame frames")
	body._apply_movement(4)
	check(body.texture.atlas == body.MOVEMENT_SHEET, "Dodge must restore its own pose")
	body._apply_frame(4)
	check(body.texture.atlas == body.SHEET, "Combat must restore its own pose")
	check(body.texture is AtlasTexture, "Body must use a single atlas frame")
	check(body._frames.size() == 16, "All sixteen poses must load")
	for i in 16:
		body._apply_frame(i)
		var expected: Vector2 = body.position + (body.HANDS[i] + body.offset) * body.scale
		check(expected.distance_to(sword.position + sword._blade.position) < 0.01, "Sword grip must follow hand")
		check(absf(body.offset.y + body.BASELINES[int(i / 4)]) < 0.01, "Feet baseline must stay anchored")
	ghost.free()
	player.free()
	print("FULL-BODY WALK TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
