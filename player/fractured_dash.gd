extends Node2D
## Wisp dash: two transparent sheets. The player owns all movement and timing.

const ARMOR := preload("res://player/art/fractured_dash.png")
const FLAME := preload("res://player/art/dash_flame.png")
const FLAME_FPS := 15.0
## Feet-relative head pivot in world pixels and pitch in degrees for each armor cel.
const HEAD := [
	Vector3(14.061, -61.574, 3.631), Vector3(13.687, -56.883, 2.701),
	Vector3(9.787, -50.757, -3.628), Vector3(4.489, -45.883, -14.174),
	Vector3(3.243, -44.358, -20.79), Vector3(5.586, -45.616, -22.0),
	Vector3(8.922, -47.689, -20.531), Vector3(12.379, -50.986, -15.34),
	Vector3(14.586, -57.407, -4.458), Vector3(15.087, -62.044, 4.628),
]

## Disable to use the original dodge and its afterimages instead.
@export var enabled := true
var pose := 0
var flame_frame := 0
var _flame_clock := 0.0
@onready var _visual: Node2D = $".."
@onready var _body: Sprite2D = $"../Body"
@onready var _sword: Node2D = $"../Sword"


func sample(delta: float, remaining: float, duration: float, direction: float) -> void:
	_flame_clock = fmod(_flame_clock + delta * FLAME_FPS, 12.0)
	flame_frame = int(_flame_clock)  # One clock for the body and the dash, even during recovery.
	if not enabled or remaining <= 0.0 or duration <= 0.0:
		finish()
		return
	# Cancel the legacy squash and skew for this drawing only, not Sword/Hitbox.
	var facing := Transform2D.FLIP_X if direction < 0.0 else Transform2D.IDENTITY
	transform = _visual.transform.affine_inverse() * facing
	if not visible:
		_body.hide()
		_sword.hide()
		show()
		# Snap both local bases together, not the moving Player or Camera2D.
		# Otherwise the first exposure inherits the previous pose's scale.
		_visual.reset_physics_interpolation()
	var progress := 1.0 - remaining / duration
	pose = clampi(int(progress * HEAD.size()), 0, HEAD.size() - 1)
	queue_redraw()


func finish() -> void:
	if visible:
		hide()
		_body.show()
		_sword.show()


func _draw() -> void:
	var armor_cell := ARMOR.get_size() / Vector2(5, 2)
	var armor_uv := Vector2(pose % 5, floori(pose / 5.0)) * armor_cell
	draw_texture_rect_region(ARMOR, Rect2(Vector2(-126, -116), armor_cell * 0.5), Rect2(armor_uv, armor_cell))
	var head: Vector3 = HEAD[pose]
	draw_set_transform(Vector2(head.x, head.y), deg_to_rad(head.z))
	var flame_cell := FLAME.get_size() / Vector2(4, 3)
	var flame_uv := Vector2(flame_frame % 4, floori(flame_frame / 4.0)) * flame_cell
	draw_texture_rect_region(FLAME, Rect2(-41.748, -38.514, 67.62, 47.04), Rect2(flame_uv, flame_cell))
