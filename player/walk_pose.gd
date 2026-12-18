extends RefCounted
## One complete gait in pixels of the first idle cell. Leg 0 is the far leg.
## Only the cycle distance is in world pixels. The caller converts it at the sprite scale.

const STRIDE := 156.0
const CONTACT := 0.40
const LEAD := 0.165
const FLOOR := 314.0
const CENTER := 180.0
const BELT := Vector2(180, 178)
const SHOULDER := Vector2(137, 125)
const GRIP := Vector2(105, 200)
const UPPER_ARM := 42.0
const FOREARM := 44.0
const HEEL := Vector2(-15, 22)
const TOE := Vector2(42, 22)
const THIGH := 63.0
const SHIN := 62.0
const REST := [Vector2(228, 292), Vector2(106, 292)]

var boots: Array[Transform2D] = [Transform2D.IDENTITY, Transform2D.IDENTITY]
var hips: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var knees: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var trunk: Transform2D
var shoulder: Vector2
var grip: Vector2
var elbow: Vector2
var swing: float


func sample(phase: float, stride: float, weight := 1.0, near_ahead := false, first_contact := false) -> void:
	# The belt dips under load, rises over the supporting leg and leads the shoulders.
	var compression := cos((phase - 0.105) * TAU * 2.0)
	var twist := cos((phase + 0.04) * TAU)
	swing = cos((phase - 0.045) * TAU) * weight
	var shift := Vector2(1.5 + 2.5 * sin(phase * TAU), 1.0 + 5.5 * compression) * weight
	trunk = Transform2D((0.092 + 0.016 * compression) * weight, Vector2.ZERO)
	trunk.origin = BELT + shift - trunk * BELT
	var advance := lerpf(-15.0 if near_ahead else 15.0, 14.0 * twist, weight)
	for leg in 2:
		var side := 1.0 if leg == 0 else -1.0
		var t := fposmod(phase + leg * 0.5, 1.0)
		var home := 1 - leg if near_ahead else leg
		# Ease the lifted foot down first. Use the same curve in both directions
		# so pressing again during a stop continues from the current pose.
		var support := cos((t - 0.18) * TAU)
		var amount := weight + 0.5 * weight * (1.0 - weight) * support
		if first_contact and leg == 0:
			amount = 1.0
		boots[leg] = _boot(t, stride, REST[home], amount)
		if home == 1:
			# Foreshorten the trailing boot as it turns out into the wide idle stance.
			boots[leg].x *= lerpf(0.66, 1.0, amount)
			boots[leg].y -= boots[leg].x * (0.73 * (1.0 - amount))
		hips[leg] = BELT + shift + Vector2(side * advance, 13)
		knees[leg] = _joint(hips[leg], boots[leg].origin, THIGH, SHIN, -1.0)
	# The near shoulder follows the heavy sword through its arc, opposite that leg.
	shoulder = trunk * (SHOULDER + Vector2(6.0 * swing, 3.5 * (weight - swing)))
	grip = GRIP + shift + Vector2(20.0 * weight + 22.0 * swing, -2.0 * weight - 5.0 * swing)
	elbow = _joint(shoulder, grip, UPPER_ARM, FOREARM, 1.0)


func _boot(t: float, stride: float, home: Vector2, amount: float) -> Transform2D:
	# Translate exactly against travel during stance. Roll around the point
	# touching the street, then recover the full stride while off the floor.
	var u := maxf(0.0, (t - CONTACT) / (1.0 - CONTACT))
	var travel := LEAD - t + smoothstep(0.0, 1.0, u)
	var lift := 31.0 * pow(maxf(0.0, sin(PI * u)), 1.5) * (1.15 - 0.35 * u)
	var roll := 0.86 * smoothstep(0.29, CONTACT, t) * (1.0 - smoothstep(0.51, 0.82, t))
	roll -= 0.20 * (1.0 - smoothstep(0.0, 0.06, t) + smoothstep(0.78, 0.94, t))
	roll *= amount
	var contact := TOE if roll > 0.0 else HEEL
	var ankle := home.lerp(Vector2(CENTER + stride * travel, FLOOR - contact.y - lift), amount)
	return Transform2D(roll, ankle + contact - contact.rotated(roll))


static func _joint(root: Vector2, end: Vector2, upper: float, lower: float, bend: float) -> Vector2:
	var delta := end - root
	var length := clampf(delta.length(), absf(upper - lower) + 0.01, upper + lower - 0.01)
	var angle := acos(clampf((upper * upper + length * length - lower * lower) / (2.0 * upper * length), -1.0, 1.0))
	return root + Vector2.from_angle(delta.angle() + bend * angle) * upper
