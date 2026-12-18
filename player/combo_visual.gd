extends Sprite2D
## სხეულის კადრები მახვილის ფაზებს მიჰყვება — hitstop ორივეს ერთად აჩერებს.

const SHEET: Texture2D = preload("res://player/art/spectral_combo.png")
const WalkPose := preload("res://player/walk_pose.gd")
const WalkSkin := preload("res://player/walk_skin.gd")
const TRANSFER_TIME := 0.10
const LOCOMOTION_SHEET: Texture2D = preload("res://player/art/spectral_walk_idle.png")
const LOCOMOTION_X := [0, 314, 627, 941, 1254]
const LOCOMOTION_Y := [0, 320, 641]
const LOCOMOTION_FEET := [314, 314, 314, 314, 316, 316, 316, 316]
const LOCOMOTION_HANDS := [
	Vector2(105, 200), Vector2(104, 199), Vector2(105, 200), Vector2(105, 199),
	Vector2(106, 205), Vector2(105, 205), Vector2(105, 205), Vector2(105, 205),
]
const LOCOMOTION_SCALE := Vector2(0.2075, 0.2075)
const IDLE_FRAME_SECONDS := 0.09
## ერთი სრული ნაბიჯების ციკლის მანძილი პიქსელებში; ტემპი რეალურ მოძრაობას მიჰყვება.
@export_range(112.0, 156.0) var walk_cycle_distance := WalkPose.STRIDE
const MOVEMENT_SHEET: Texture2D = preload("res://player/art/spectral_movement.png")
const MOVEMENT_X := [0, 443, 887, 1380, 1774]
const MOVEMENT_Y := [0, 536, 887]
const MOVEMENT_ANCHORS := [
	Vector2(240, 508), Vector2(261, 508), Vector2(249, 508), Vector2(205, 508),
	Vector2(240, 321), Vector2(261, 321), Vector2(249, 321), Vector2(205, 323),
]
const MOVEMENT_HANDS := [
	Vector2(140, 271), Vector2(187, 257), Vector2(132, 259), Vector2(89, 294),
	Vector2(109, 173), Vector2(136, 119), Vector2(434, 207), Vector2(102, 208),
]
const COMBO_SCALE := Vector2(0.215, 0.215)
const MOVEMENT_SCALE := COMBO_SCALE * (2.0 / 3.0)
const X_EDGES := [0, 314, 627, 941, 1254]
const Y_EDGES := [0, 314, 627, 934, 1254]
const BASELINES := [306.0, 306.0, 301.0, 293.0]
const HANDS := [
	Vector2(101, 189), Vector2(110, 188), Vector2(111, 188), Vector2(107, 191),
	Vector2(111, 23), Vector2(196, 145), Vector2(238, 202), Vector2(99, 200),
	Vector2(94, 206), Vector2(278, 86), Vector2(246, 17), Vector2(99, 185),
	Vector2(139, 24), Vector2(106, 24), Vector2(253, 225), Vector2(224, 209),
]

var _frames: Array[AtlasTexture] = []
var _walk_skins: Array[WalkSkin] = []
var _walk_pose := WalkPose.new()
var _render_pose := WalkPose.new()
var _walk_weight := 0.0
var _last_weight := 0.0
var _step := 0.0
var _first_contact := false
var _near_ahead := false
var _idle_time := 0.0
var _current_frame := -1
var _movement_frames: Array[AtlasTexture] = []
var _current_movement := -1
var _was_grounded := false
var _was_dashing := false
var _landing_timer := 0.0
var _dodge_recovery_timer := 0.0
var _locomotion_frames: Array[AtlasTexture] = []
var _current_locomotion := -1
var _walk_distance := 0.0
var _previous_position := Vector2.ZERO
@onready var _player: CharacterBody2D = $"../.."
@onready var _sword: Sword = $"../Sword"
@onready var _blade: Node2D = $"../Sword/Blade"


func _ready() -> void:
	set_process(false)
	for row in 4:
		for column in 4:
			var frame_texture := AtlasTexture.new()
			frame_texture.atlas = SHEET
			frame_texture.region = Rect2(X_EDGES[column], Y_EDGES[row],
				X_EDGES[column + 1] - X_EDGES[column], Y_EDGES[row + 1] - Y_EDGES[row])
			frame_texture.filter_clip = true
			_frames.append(frame_texture)
	for row in 2:
		for column in 4:
			var frame_texture := AtlasTexture.new()
			frame_texture.atlas = MOVEMENT_SHEET
			frame_texture.region = Rect2(MOVEMENT_X[column], MOVEMENT_Y[row],
				MOVEMENT_X[column + 1] - MOVEMENT_X[column], MOVEMENT_Y[row + 1] - MOVEMENT_Y[row])
			frame_texture.filter_clip = true
			_movement_frames.append(frame_texture)
	for row in 2:
		for column in 4:
			var frame_texture := AtlasTexture.new()
			frame_texture.atlas = LOCOMOTION_SHEET
			frame_texture.region = Rect2(LOCOMOTION_X[column], LOCOMOTION_Y[row],
				LOCOMOTION_X[column + 1] - LOCOMOTION_X[column], LOCOMOTION_Y[row + 1] - LOCOMOTION_Y[row])
			frame_texture.filter_clip = true
			_locomotion_frames.append(frame_texture)
			var cell := frame_texture.region.position + Vector2(0, LOCOMOTION_FEET[row * 4 + column] - WalkPose.FLOOR)
			_walk_skins.append(WalkSkin.new(LOCOMOTION_SHEET, cell))
	_previous_position = _player.global_position
	_apply_locomotion(0)


func _physics_process(delta: float) -> void:
	update_animation(delta)


func update_animation(delta: float) -> void:
	if _player._dead:
		return
	var dx := _player.global_position.x - _previous_position.x
	_previous_position = _player.global_position
	_idle_time = fmod(_idle_time + delta, IDLE_FRAME_SECONDS * 8.0)
	var grounded := _player.is_on_floor()
	var dashing: bool = _player._is_dashing()
	_landing_timer = maxf(0.0, _landing_timer - delta)
	_dodge_recovery_timer = maxf(0.0, _dodge_recovery_timer - delta)
	if grounded and not _was_grounded:
		_landing_timer = 0.10
	if _was_dashing and not dashing:
		_dodge_recovery_timer = 0.10
	_was_grounded = grounded
	_was_dashing = dashing
	if dashing:
		var progress: float = 1.0 - _player._dash_timer / maxf(_player.dash_time, 0.001)
		_apply_movement(4 if progress < 0.20 else (5 if progress < 0.60 else 6))
		return
	var attack_frame := _sword.get_animation_frame()
	if attack_frame >= 0:
		_apply_frame(attack_frame)
	elif not grounded:
		if _player.velocity.y < -140.0:
			_apply_movement(0 if _player._time_since_jump < 0.09 else 1)
		elif _player.velocity.y > 140.0:
			_apply_movement(3)
		else:
			_apply_movement(2)
	elif _landing_timer > 0.0 or _dodge_recovery_timer > 0.0:
		_apply_movement(7)
	elif _player._hurt_timer <= 0.0 and _walk(dx, delta):
		return
	else:
		_apply_locomotion(int(_idle_time / IDLE_FRAME_SECONDS) % 8)


func _apply_frame(index: int) -> void:
	_clear_walk()
	if index == _current_frame and _current_movement == -1:
		return
	_current_movement = -1
	_current_locomotion = -1
	_current_frame = index
	scale = COMBO_SCALE
	texture = _frames[index]
	var row := int(index / 4)
	offset = Vector2(-180.0, -BASELINES[row])
	# მხოლოდ ხილული სახელური მოძრაობს; დაზიანების ზონა ძველ ზომასა და ადგილას რჩება.
	_blade.position = position + (HANDS[index] + offset) * scale - _sword.position
	if _sword.get_animation_frame() < 0:
		_blade.rotation = deg_to_rad(Sword.REST_ANGLE)


func _apply_movement(index: int) -> void:
	_clear_walk()
	if index == _current_movement:
		return
	_current_movement = index
	_current_locomotion = -1
	_current_frame = -1
	scale = MOVEMENT_SCALE
	texture = _movement_frames[index]
	offset = -MOVEMENT_ANCHORS[index]
	_blade.position = position + (MOVEMENT_HANDS[index] + offset) * scale - _sword.position
	_blade.rotation = deg_to_rad(-170.0 if index >= 4 else 140.0)


func reset_movement_animation() -> void:
	_landing_timer = 0.0
	_dodge_recovery_timer = 0.0
	_was_grounded = false
	_was_dashing = false
	_idle_time = 0.0
	_previous_position = _player.global_position
	_apply_locomotion(0)


func _apply_locomotion(index: int) -> void:
	_clear_walk()
	if index == _current_locomotion:
		return
	_current_locomotion = index
	_current_frame = -1
	_current_movement = -1
	scale = LOCOMOTION_SCALE
	texture = _locomotion_frames[index]
	offset = Vector2(-180.0, -LOCOMOTION_FEET[index])
	_blade.position = position + (LOCOMOTION_HANDS[index] + offset) * scale - _sword.position
	_blade.rotation = deg_to_rad(Sword.REST_ANGLE)


func _clear_walk() -> void:
	if _current_locomotion >= 8:
		_walk_distance = 0.0
		_walk_weight = 0.0
		_first_contact = false
		_near_ahead = false
		set_process(false)


func _walk(dx: float, delta: float) -> bool:
	var moving := absf(dx) > 0.02 and not _player.is_on_wall()
	_last_weight = _walk_weight
	_walk_weight = move_toward(_walk_weight, 1.0 if moving else 0.0, delta / TRANSFER_TIME)
	if _walk_weight < 0.0001:
		return false
	if _last_weight == 0.0:
		# Match the forward boot of the idle stance on the first contact.
		_walk_distance = WalkPose.LEAD * walk_cycle_distance - (WalkPose.REST[0].x - WalkPose.CENTER) * _unit()
		_first_contact = true
	if not moving or _last_weight == 1.0:
		_first_contact = false
	if not moving and _last_weight == 1.0:
		# Keep this assignment through interrupted stops. Swapping feet halfway
		# into a transfer would teleport a boot when movement resumes.
		_near_ahead = _walk_pose.boots[1].origin.x > _walk_pose.boots[0].origin.x
	# Facing responds immediately. Reverse the stride during the braking ticks
	# that still carry the player in the old direction, without jumping phases.
	_step = dx * _player.facing_direction() if moving else 0.0
	_walk_distance = fposmod(_walk_distance + _step, walk_cycle_distance)
	var flame := int(_idle_time / IDLE_FRAME_SECONDS) % 8
	_current_locomotion = 8 + flame
	_current_frame = -1
	_current_movement = -1
	scale = LOCOMOTION_SCALE
	offset = -Vector2(WalkPose.CENTER, WalkPose.FLOOR)
	texture = _walk_skins[flame]
	_sample_walk(_walk_pose, 1.0)
	_blade.position = position + (_walk_pose.grip + offset) * scale - _sword.position
	_blade.rotation = deg_to_rad(Sword.REST_ANGLE)
	set_process(is_physics_processing() and is_physics_interpolated_and_enabled())
	if not is_processing():
		_walk_skins[flame].pose(_walk_pose)
	return true


func _unit() -> float:
	return LOCOMOTION_SCALE.x * _player.MODEL_SCALE


func _sample_walk(pose: WalkPose, fraction: float) -> void:
	var distance := _walk_distance - (1.0 - fraction) * _step
	var weight := smoothstep(0.0, 1.0, lerpf(_last_weight, _walk_weight, fraction))
	pose.sample(distance / walk_cycle_distance, walk_cycle_distance / _unit(), weight, _near_ahead, _first_contact)


func _process(_delta: float) -> void:
	# Travel locks suspend physics separately. Don't replay the last step while frozen.
	if not is_physics_processing() or _player._dead:
		_walk_skins[_current_locomotion - 8].pose(_walk_pose)
		set_process(false)
		return
	# Match Godot's interpolated player and blade between physics ticks.
	_sample_walk(_render_pose, Engine.get_physics_interpolation_fraction())
	_walk_skins[_current_locomotion - 8].pose(_render_pose)
