extends Area2D
## The sword detects this area, not a second copy of the body.

const Health := preload("res://combat/health.gd")
var health: Health


func take_hit(amount: int, _direction: Vector2, _knockback := 1.0) -> void:
	if health:
		health.damage(amount)
