extends Area2D
## One sample at the telegraphed impact. Protected hits are not retried.

const AttackPath := preload("res://world/attack_path.gd")


func strike(source: Node2D, target: CharacterBody2D, damage: int, facing: float) -> bool:
	if not overlaps_body(target) or AttackPath.blocked(source, target):
		return false
	return target.take_hit(damage, Vector2(facing, 0), 0.7)
