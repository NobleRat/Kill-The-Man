extends Node2D
## Parent to the committed room so a change of scene removes the effect.

const Mark := preload("res://levels/rooms/waymark.gd")
var reward := false
var age := 0.0


static func burst(room: Node2D, center: Vector2, is_reward := false) -> void:
	var pulse := new()
	pulse.reward = is_reward
	pulse.name = "RewardPulse" if is_reward else "BeaconPulse"
	pulse.z_index = 5
	pulse.position = room.to_local(center)
	room.add_child(pulse)


func _process(delta: float) -> void:
	age += delta / 0.82
	if age >= 1.0:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	var radius := 36.0 + 64.0 * (1.0 - (1.0 - age) ** 2)
	var light := Color(Mark.GOLD if reward else Mark.MINT, 1.0 - age)
	if reward:
		Mark.wings(self, Vector2.UP * (60 + age * 36), 1.3, light)
	else:
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, light, 2, true)
	for i in 8:
		var axis := Vector2.from_angle(i * TAU / 8)
		var point := axis * radius
		var wing := axis.orthogonal() * 4
		draw_colored_polygon(PackedVector2Array([point - axis * 12, point + wing,
				point + axis * 12, point - wing]), light)
