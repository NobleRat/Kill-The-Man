extends Sprite2D
## სხეულის კადრები მახვილის ფაზებს მიჰყვება — hitstop ორივეს ერთად აჩერებს.

const SHEET: Texture2D = preload("res://player/art/spectral_combo.png")
const WALK_SHEET: Texture2D = preload("res://player/art/spectral_fullbody_walk.png")
const WALK_SHADER: Shader = preload("res://player/walk_interpolation.gdshader")
const WALK_MOTION: Texture2D = preload("res://player/art/walk_motion.res")
const WALK_SCALE := Vector2(0.184, 0.184)
const WALK_FEET := [357, 358, 358, 358, 354, 354, 354, 354, 346, 346, 348, 346]
const WALK_HANDS := [
	Vector2(116, 222), Vector2(113, 229), Vector2(121, 225), Vector2(148, 229),
	Vector2(116, 222), Vector2(120, 223), Vector2(156, 229), Vector2(137, 228),
	Vector2(116, 210), Vector2(120, 222), Vector2(191, 192), Vector2(145, 211),
]
const LOCOMOTION_SHEET: Texture2D = preload("res://player/art/spectral_walk_idle.png")
const LOCOMOTION_X := [0, 314, 627, 941, 1254]
const LOCOMOTION_Y := [0, 320, 641, 947, 1254]
const LOCOMOTION_FEET := [314, 314, 314, 314, 316, 316, 316, 316, 298, 299, 299, 298, 294, 293, 294, 292]
const LOCOMOTION_HANDS := [
	Vector2(105, 200), Vector2(104, 199), Vector2(105, 200), Vector2(105, 199),
	Vector2(106, 205), Vector2(105, 205), Vector2(105, 205), Vector2(105, 205),
	Vector2(99, 177), Vector2(117, 184), Vector2(136, 186), Vector2(103, 174),
	Vector2(112, 182), Vector2(116, 177), Vector2(181, 157), Vector2(109, 181),
]
const LOCOMOTION_SCALE := Vector2(0.2075, 0.2075)
const IDLE_FRAME_SECONDS := 0.09
## ერთი სრული ნაბიჯების ციკლის მანძილი პიქსელებში; ტემპი რეალურ მოძრაობას მიჰყვება.
@export_range(40.0, 400.0) var walk_cycle_distance := 210.0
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
var _walk_frames: Array[AtlasTexture] = []
var _walk_material: ShaderMaterial
var _walk_blend := 0.0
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
	_walk_material = ShaderMaterial.new()
	_walk_material.shader = WALK_SHADER
	_walk_material.set_shader_parameter("motion_vectors", WALK_MOTION)
	_walk_material.set_shader_parameter("character_atlas", WALK_SHEET)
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
	for row in 4:
		for column in 4:
			var frame_texture := AtlasTexture.new()
			frame_texture.atlas = LOCOMOTION_SHEET
			frame_texture.region = Rect2(LOCOMOTION_X[column], LOCOMOTION_Y[row],
				LOCOMOTION_X[column + 1] - LOCOMOTION_X[column], LOCOMOTION_Y[row + 1] - LOCOMOTION_Y[row])
			frame_texture.filter_clip = true
			_locomotion_frames.append(frame_texture)
	_previous_position = _player.global_position
	for row in 3:
		for column in 4:
			var frame_texture := AtlasTexture.new()
			frame_texture.atlas = WALK_SHEET
			frame_texture.region = Rect2(column * 362, row * 362, 362, 362)
			frame_texture.filter_clip = true
			_walk_frames.append(frame_texture)
	_apply_locomotion(0)


func _physics_process(delta: float) -> void:
	update_animation(delta)


func update_animation(delta: float) -> void:
	if _player._dead:
		return
	var distance := absf(_player.global_position.x - _previous_position.x)
	_previous_position = _player.global_position
	_idle_time = fmod(_idle_time + delta, IDLE_FRAME_SECONDS * 8.0)
	var walking := false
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
		_walk_distance = 0.0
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
	elif absf(_player.velocity.x) > 12.0 and distance > 0.02 and not _player.is_on_wall() and _player._hurt_timer <= 0.0:
		walking = true
		_walk_distance = fmod(_walk_distance + distance, maxf(walk_cycle_distance, 1.0))
		var walk_phase := _walk_distance / maxf(walk_cycle_distance, 1.0) * 12.0
		_apply_walk_pose(int(walk_phase) % 12, fposmod(walk_phase, 1.0))
	else:
		_apply_locomotion(int(_idle_time / IDLE_FRAME_SECONDS) % 8)
	if not walking:
		_walk_distance = 0.0


func _apply_frame(index: int) -> void:
	use_parent_material = true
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
	use_parent_material = true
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
	_walk_distance = 0.0
	_previous_position = _player.global_position
	_apply_locomotion(0)


func _apply_locomotion(index: int) -> void:
	if index >= 8:
		_apply_walk_pose(index - 8, 0.0)
		return
	use_parent_material = true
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


func _apply_walk_pose(frame_index: int, blend: float) -> void:
	var next := (frame_index + 1) % 12
	_walk_blend = clampf(blend, 0.0, 1.0)
	_current_locomotion = frame_index + 8
	_current_frame = -1
	_current_movement = -1
	scale = WALK_SCALE
	texture = _walk_frames[frame_index]
	offset = Vector2(-200.0, lerpf(-WALK_FEET[frame_index], -WALK_FEET[next], _walk_blend))
	use_parent_material = false
	material = _walk_material
	_walk_material.set_shader_parameter("source_cell", Vector2(frame_index % 4, frame_index / 4))
	_walk_material.set_shader_parameter("target_cell", Vector2(next % 4, next / 4))
	_walk_material.set_shader_parameter("phase", _walk_blend)
	var parent_material := get_parent().material as ShaderMaterial
	for parameter in ["flash_amount", "flash_color", "tint_amount", "tint_color"]:
		_walk_material.set_shader_parameter(parameter, parent_material.get_shader_parameter(parameter))
	var hand: Vector2 = WALK_HANDS[frame_index].lerp(WALK_HANDS[next], _walk_blend)
	_blade.position = position + (hand + offset) * scale - _sword.position
	_blade.rotation = deg_to_rad(Sword.REST_ANGLE)
