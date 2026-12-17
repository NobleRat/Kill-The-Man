extends Node

signal damaged(remaining: int)
var hp := 0


func reset(maximum: int) -> void:
	hp = maxi(maximum, 0)


func damage(amount: int) -> void:
	if hp <= 0 or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	damaged.emit(hp)
