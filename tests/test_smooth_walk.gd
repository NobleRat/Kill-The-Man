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
	check(body._walk_frames.size() == 12, "Walk must contain twelve complete body poses")
	check(body.get_child_count() == 0, "Detached leg rig must not be instantiated")
	var hand_positions := {}
	for i in 12:
		body._apply_locomotion(i + 8)
		check(body.texture.atlas == body.WALK_SHEET, "Walk must use the complete body sheet")
		check(body.self_modulate.a == 1.0, "Complete body must stay visible")
		hand_positions[sword._blade.position] = true
	check(hand_positions.size() > 8, "Sword must follow the arm swing through the cycle")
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
	ghost.free()
	player.free()
	print("FULL-BODY WALK TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
