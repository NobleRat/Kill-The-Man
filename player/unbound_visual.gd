extends Sprite2D
## Unbound V / C. Art only: the player owns travel, Sword owns hit timing and aim.

const Cels := preload("res://player/unbound_cels.gd")
const ARMOR := preload("res://player/art/unbound_actor.png")
const NEAR_ARM := preload("res://player/art/unbound_cover.png")
const ARC := preload("res://player/art/unbound_arc.png")
const FIRE := preload("res://player/art/unbound_flame.png")
const HEAD_RECT := Rect2(-83.496, -77.028, 135.24, 94.08)
const HEAD_CELL := Vector2(138, 96)
const STRIDE := 132.0
const RUN_FRAMES := 24
const PUSH := 24
const RUN := 44
const BRAKE := 68
const AIR := 88
const LAND := 96
const COMBO := 102
## Local keys in the fracture sheet, not independent gameplay timers.
const WINDUP_KEYS := [0, 16, 32]
const ACTIVE_KEYS := [5, 21, 48]
const RECOVERY_KEYS := [10, 26, 53]
const RECALL_KEYS := [84, 94]
## The damage edge is 84 px from Sword. The study's active tips reach 109.5,
## 109 and 95 px from that pivot. Fit the detached art, never the collision shape.
const STRIKE_SCALE := [0.765, 0.765, 0.88]

var action := &"idle"
var flame_frame := 0
var arc_transform := Transform2D.IDENTITY
var _wind := 0.0
var _clock := 0.0
var _stride := 0.0
var _previous_x := 0.0
var _side := 1
var _grounded := false
var _landing := 0.0
var _braking := 0.0
var _launch := 0.0

@onready var _player: CharacterBody2D = $"../.."
@onready var _visual: Node2D = $".."
@onready var _sword: Sword = $"../Sword"
@onready var _dash = $"../FracturedDash"


func _ready() -> void:
	_sword.get_node("Blade").hide()
	texture = ARMOR
	hframes = Cels.ACTOR_COLUMNS
	vframes = int(ARMOR.get_height() / Cels.ACTOR.size.y)
	offset = Cels.ACTOR.position
	reset_movement_animation()


func reset_movement_animation() -> void:
	_previous_x = _player.global_position.x
	_grounded = false
	_landing = 0.0
	_braking = 0.0
	_launch = 0.0
	_stride = 0.0
	_wind = 0.0
	_side = _player.facing_direction()
	_select(&"idle", 0)


func _physics_process(delta: float) -> void:
	update_animation(delta)


func update_animation(delta: float) -> void:
	if _player._dead:
		return
	var dx := _player.global_position.x - _previous_x
	_previous_x = _player.global_position.x
	_clock = fmod(_clock + delta, 1.2)
	var moving: bool = absf(dx) > 0.02 and not _player.is_on_wall() and _player._hurt_timer <= 0.0
	var speed := clampf(absf(_player.velocity.x) / maxf(1.0, _player.run_speed), 0.0, 1.0)
	_wind = move_toward(_wind, speed, delta * 8.0)
	_landing = maxf(0.0, _landing - delta)
	if _player.is_on_floor() and not _grounded and action == &"air":
		_landing = 0.1
	_grounded = _player.is_on_floor()
	if _player._is_dashing():
		_landing = 0.0
		_select(&"dash", RUN + 6)
		return
	if _sword._phase != Sword.Phase.READY:
		_landing = 0.0
		_attack_pose()
		return
	if not _grounded:
		_landing = 0.0
		_select(&"air", AIR + _air_pose())
	elif _landing > 0.0001:
		_select(&"land", LAND + clampi(int((0.1 - _landing) * 60.0), 0, 5))
	else:
		_ground_pose(delta, dx, moving)


func _attack_pose() -> void:
	var i := _sword._swing_index
	var time := _sword._phase_time
	var key := 0
	var weight := 1.0
	match _sword._phase:
		Sword.Phase.WINDUP:
			var t := clampf(time / maxf(_sword._current_windup_time(), 0.001), 0.0, 1.0)
			key = mini(roundi(lerpf(WINDUP_KEYS[i], ACTIVE_KEYS[i], t)), ACTIVE_KEYS[i] - 1)
			weight = smoothstep(0.0, 1.0, t)
		Sword.Phase.ACTIVE:
			var t := clampf(time / maxf(_sword.active_time, 0.001), 0.0, 1.0)
			key = mini(roundi(lerpf(ACTIVE_KEYS[i], RECOVERY_KEYS[i], t)), RECOVERY_KEYS[i] - 1)
		Sword.Phase.RECOVERY:
			# A buffered follow-up continues directly into its windup. Otherwise
			# recall the plates without anticipating an attack that never came.
			var duration := maxf(_sword.recovery_time, 0.001)
			var delay := clampf(_sword.combo_delay, 0.001, duration)
			if _sword._is_finisher():
				key = roundi(lerpf(RECOVERY_KEYS[i], 83, time / duration))
				weight = 1.0 - smoothstep(0.0, duration, time)
			else:
				weight = 1.0 - smoothstep(0.0, delay, time)
				if time < delay:
					key = roundi(lerpf(RECOVERY_KEYS[i], WINDUP_KEYS[i + 1], time / delay))
				else:
					var t := (time - delay) / maxf(duration - delay, 0.001)
					key = RECALL_KEYS[i] + roundi(9.0 * t)
	# Return to full-size orbit as the fragments scatter. Visual mirrors both layers.
	var pivot: Vector2 = _sword.position * _player.MODEL_SCALE * 2.0
	var fit := lerpf(1.0, STRIKE_SCALE[i], weight)
	arc_transform = Transform2D(weight * _sword._aim, Vector2.ONE * fit, 0.0, pivot).translated_local(-pivot)
	_select(&"attack", COMBO + key)


func _air_pose() -> int:
	var vy := _player.velocity.y
	if vy < -140.0:
		return clampi(int(_player._time_since_jump * 20.0), 0, 3)
	if vy <= 140.0:
		return 4
	return 5 if vy < 400.0 else (6 if vy < 680.0 else 7)


func _ground_pose(delta: float, dx: float, moving: bool) -> void:
	if moving:
		if action == &"idle":
			_launch = 0.0
			_stride = 0.0
		elif action != &"run":
			# Dash and landing already have a compressed contact. Don't play push-off twice.
			_launch = 1.0
			_stride = STRIDE * 0.25
		_stride = fposmod(_stride + dx * _player.facing_direction(), STRIDE)
		var tick := int(_launch * 60.0 + 0.001)
		_launch = minf(_launch + delta, 1.0)
		if tick < RUN - PUSH:
			_select(&"run", PUSH + tick)
		else:
			# Run cel zero is three quarters of a cycle from heel strike.
			_select(&"run", RUN + (roundi(_stride * RUN_FRAMES / STRIDE) + 6) % RUN_FRAMES)
		return
	if action == &"run" or action == &"dash":
		# The first seven braking exposures overlap the controller's deceleration.
		_braking = 7.0 / 60.0 if _launch >= 0.1 else 15.0 / 60.0
	if action in [&"run", &"brake", &"dash"]:
		var tick := int(_braking * 60.0 + 0.001)
		_braking += delta
		if tick < AIR - BRAKE:
			_select(&"brake", BRAKE + tick)
			return
	_select(&"idle", int(_clock * 20.0) % PUSH)


func _select(next: StringName, cel: int) -> void:
	var side: int = _player.facing_direction()
	var snap := _side != side or (action == &"dash" and next != action)
	_side = side
	action = next
	frame = cel
	flame_frame = _dash.flame_frame
	# Cancel only the outgoing dodge stretch; the transform on the hitbox never changes.
	if _dash.enabled and _player._dash_pose > 0.0:
		transform = _visual.transform.affine_inverse() * Transform2D(0.0, Vector2(side * 0.5, 0.5), 0.0, Vector2.ZERO)
	else:
		transform = Transform2D.IDENTITY.scaled(Vector2.ONE * (0.5 / _player.MODEL_SCALE))
	if snap:
		_visual.reset_physics_interpolation()
	queue_redraw()


func _region(index: int, columns: int, size_px: Vector2) -> Rect2:
	return Rect2(Vector2(index % columns, floori(float(index) / columns)) * size_px, size_px)


func _head_transform() -> Transform2D:
	var pivot: Vector3 = Cels.HEAD[frame]
	return Transform2D(deg_to_rad(pivot.z), Vector2(pivot.x, pivot.y))


func _fire_texture() -> Texture2D:
	return _dash.FLAME if roundi(_wind * 5.0) == 5 else FIRE


func _fire_region() -> Rect2:
	var wind := roundi(_wind * 5.0)
	if wind == 5:
		return _region(flame_frame, 4, HEAD_CELL)
	return Rect2(Vector2(flame_frame, wind) * HEAD_CELL, HEAD_CELL)


## The fallback dodge freezes the current pose, not the full sprite sheet.
func afterimage_layers(color: Color) -> Array[Dictionary]:
	return [
		{texture = ARMOR, transform = transform, color = color, rect = Cels.ACTOR,
			region = _region(frame, hframes, Cels.ACTOR.size)},
		{texture = _fire_texture(), transform = transform * _head_transform(), color = color,
			rect = HEAD_RECT, region = _fire_region()},
		{texture = NEAR_ARM, transform = transform, color = color, rect = Cels.COVER,
			region = _region(frame, Cels.COVER_COLUMNS, Cels.COVER.size)},
	]


func _draw() -> void:
	draw_set_transform_matrix(_head_transform())
	draw_texture_rect_region(_fire_texture(), HEAD_RECT, _fire_region())
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(NEAR_ARM, Cels.COVER, _region(frame, Cels.COVER_COLUMNS, Cels.COVER.size))
	if action == &"attack":
		draw_set_transform_matrix(arc_transform)
		draw_texture_rect_region(ARC, Cels.ARC,
			_region(frame - COMBO, Cels.ARC_COLUMNS, Cels.ARC.size))
