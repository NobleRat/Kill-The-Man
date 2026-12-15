extends Node2D
## უწყვეტი სიარული: საყრდენი ფეხი უკან გადადის, მეორე რბილად იწევა წინ.
## ჯავშნის ნაწილები არსებული ტექსტურიდანაა, ახალი ფერები არ ემატება.

const SHEET: Texture2D = preload("res://player/art/spectral_walk_idle.png")
var _rear_thigh: Polygon2D
var _rear_shin: Polygon2D
var _rear_foot: Polygon2D
var _front_thigh: Polygon2D
var _front_shin: Polygon2D
var _front_foot: Polygon2D
var _torso: Polygon2D
const REAR_HIP := Vector2(148, 212)
const REAR_KNEE := Vector2(127, 256)
const REAR_ANKLE := Vector2(108, 299)
const FRONT_HIP := Vector2(190, 214)
const FRONT_KNEE := Vector2(220, 256)
const FRONT_ANKLE := Vector2(234, 299)


func _ready() -> void:
	_rear_thigh = _piece([Vector2(121, 200), Vector2(165, 199), Vector2(162, 230), Vector2(149, 265), Vector2(113, 268), Vector2(107, 243)], REAR_HIP)
	_rear_shin = _piece([Vector2(112, 246), Vector2(151, 246), Vector2(140, 270), Vector2(126, 299), Vector2(94, 299), Vector2(99, 278)], REAR_KNEE)
	_rear_foot = _piece([Vector2(95, 287), Vector2(126, 287), Vector2(117, 314), Vector2(80, 314), Vector2(85, 298)], REAR_ANKLE)
	_rear_foot.scale.x = -1.0
	_front_thigh = _piece([Vector2(173, 198), Vector2(214, 200), Vector2(239, 235), Vector2(240, 263), Vector2(209, 269), Vector2(186, 244)], FRONT_HIP)
	_front_shin = _piece([Vector2(209, 247), Vector2(240, 245), Vector2(240, 281), Vector2(247, 299), Vector2(213, 299), Vector2(201, 265)], FRONT_KNEE)
	_front_foot = _piece([Vector2(213, 286), Vector2(242, 286), Vector2(258, 299), Vector2(273, 314), Vector2(214, 314)], FRONT_ANKLE)
	_torso = _piece([Vector2(0, 0), Vector2(314, 0), Vector2(314, 211), Vector2(239, 211), Vector2(228, 224), Vector2(218, 220), Vector2(206, 246), Vector2(190, 273), Vector2(177, 254), Vector2(160, 270), Vector2(157, 237), Vector2(133, 257), Vector2(125, 237), Vector2(102, 252), Vector2(114, 221), Vector2(0, 221)], Vector2.ZERO)
	update_pose(0.0)


func _piece(points: Array, pivot: Vector2) -> Polygon2D:
	var part := Polygon2D.new()
	var vertices := PackedVector2Array()
	var coordinates := PackedVector2Array()
	for point: Vector2 in points:
		vertices.append(point - pivot)
		coordinates.append(point)
	part.polygon = vertices
	part.uv = coordinates
	part.texture = SHEET
	part.use_parent_material = true
	part.position = pivot
	add_child(part)
	return part


func _foot(phase: float, center: float) -> Vector2:
	var t := fposmod(phase, 1.0)
	if t < 0.55:
		# ქუსლიდან თითებამდე გადასვლა: საყრდენი ფეხი შეუფერხებლად გადადის უკან.
		return Vector2(lerpf(center + 38.0, center - 38.0, t / 0.55), 299.0)
	var swing := (t - 0.55) / 0.45
	return Vector2(lerpf(center - 38.0, center + 38.0, smoothstep(0.0, 1.0, swing)),
		299.0 - sin(swing * PI) * 20.0)


func _leg(thigh: Polygon2D, shin: Polygon2D, foot: Polygon2D, hip: Vector2, knee: Vector2, ankle: Vector2, target: Vector2, bob: float) -> void:
	var root := hip + Vector2(0, 10.0 + bob)
	var upper := hip.distance_to(knee)
	var lower := knee.distance_to(ankle)
	var delta := target - root
	var distance := clampf(delta.length(), absf(upper - lower) + 0.1, upper + lower - 0.2)
	var bend := acos(clampf((upper * upper + distance * distance - lower * lower) / (2.0 * upper * distance), -1.0, 1.0))
	var angle := delta.angle() - bend
	var joint := root + Vector2.from_angle(angle) * upper
	thigh.position = root
	thigh.rotation = angle - (knee - hip).angle()
	shin.position = joint
	shin.rotation = (target - joint).angle() - (ankle - knee).angle()
	foot.position = target
	foot.rotation = 0.0


func update_pose(phase: float) -> void:
	var cycle := fposmod(phase, 1.0)
	var bob := 2.0 + cos(cycle * TAU * 2.0) * 2.0
	_leg(_rear_thigh, _rear_shin, _rear_foot, REAR_HIP, REAR_KNEE, REAR_ANKLE, _foot(cycle + 0.5, REAR_HIP.x), bob)
	_leg(_front_thigh, _front_shin, _front_foot, FRONT_HIP, FRONT_KNEE, FRONT_ANKLE, _foot(cycle, FRONT_HIP.x), bob)
	_torso.position = Vector2(sin(cycle * TAU) * 0.8, bob)


func hand_position(phase: float) -> Vector2:
	return Vector2(105.0 + sin(phase * TAU) * 0.8, 202.0 + cos(phase * TAU * 2.0) * 2.0)
