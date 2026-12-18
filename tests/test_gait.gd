extends SceneTree
## The planted point is in the street's frame of reference, even as the ankle rolls.

const Pose := preload("res://player/walk_pose.gd")
const PIXEL := 1.5 * 0.2075
var failures := 0


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var pose := Pose.new()
	var stride := Pose.STRIDE / PIXEL
	var drift := 0.0
	var below := 0.0
	var clearance := 0.0
	var length_error := 0.0
	var arm_error := 0.0
	var height := Vector2(INF, -INF)
	var reach := Vector2(INF, -INF)
	var contacts := 0
	for i in 1000:
		var phase := i / 1000.0
		pose.sample(phase, stride)
		var hip := pose.trunk * Pose.BELT
		height = Vector2(minf(height.x, hip.y), maxf(height.y, hip.y))
		reach = Vector2(minf(reach.x, pose.grip.x), maxf(reach.y, pose.grip.x))
		arm_error = maxf(arm_error, absf(pose.elbow.distance_to(pose.grip) - Pose.FOREARM))
		arm_error = maxf(arm_error, absf(pose.shoulder.distance_to(pose.elbow) - Pose.UPPER_ARM))
		for leg in 2:
			var t := fposmod(phase + 0.5 * leg, 1.0)
			var boot: Transform2D = pose.boots[leg]
			var heel := boot * Pose.HEEL
			var toe := boot * Pose.TOE
			var sole := maxf(heel.y, toe.y)
			below = maxf(below, sole - Pose.FLOOR)
			clearance = maxf(clearance, Pose.FLOOR - sole)
			if t < Pose.CONTACT:
				contacts += 1
				var pin := Pose.HEEL if heel.y >= toe.y else Pose.TOE
				var world := boot * pin + Vector2.RIGHT * t * stride
				var expected := Vector2(Pose.CENTER + Pose.LEAD * stride + pin.x, Pose.FLOOR)
				drift = maxf(drift, world.distance_to(expected))
			var knee: Vector2 = pose.knees[leg]
			var thigh := knee.distance_to(pose.hips[leg])
			var shin := knee.distance_to(boot.origin)
			length_error = maxf(length_error, maxf(absf(thigh - Pose.THIGH), absf(shin - Pose.SHIN)))
	check(contacts >= 760 and contacts <= 1000, "Each boot must carry weight for a meaningful part of the cycle")
	check(drift * PIXEL < 0.02, "Heel, sole and toe contacts must hold still in world space")
	check(below * PIXEL < 0.02 and clearance * PIXEL > 6.0, "Swing must clear the floor without either end sinking")
	check(length_error * PIXEL < 0.2, "Knees should bend without stretching the greaves")
	check(arm_error * PIXEL < 0.02, "Sword arm must bend at the elbow without changing length")
	check((height.y - height.x) * PIXEL > 2.0 and (height.y - height.x) * PIXEL < 5.0, "Weight transfers twice per stride")
	check((reach.y - reach.x) * PIXEL > 8.0, "Sword arm needs a readable swing")
	pose.sample(0.0, stride)
	var hand := pose.grip
	var boot_a: Vector2 = pose.boots[0].origin
	var boot_b: Vector2 = pose.boots[1].origin
	pose.sample(0.5, stride)
	check(boot_a.is_equal_approx(pose.boots[1].origin) and boot_b.is_equal_approx(pose.boots[0].origin),
		"Each foot must pass the other in half a stride")
	check(hand.x > pose.grip.x + 22.0, "Sword arm must oppose the near leg")
	pose.sample(1.0 - 0.00001, stride)
	check(boot_a.distance_to(pose.boots[0].origin) < 0.03 and boot_b.distance_to(pose.boots[1].origin) < 0.03
		and hand.distance_to(pose.grip) < 0.03, "Boots and grip must meet smoothly at loop wrap")
	print("Gait in world pixels: drift=%.4f, sink=%.4f, clearance=%.2f, stretch=%.3f" % [
		drift * PIXEL, below * PIXEL, clearance * PIXEL, length_error * PIXEL])
	print("GAIT TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
