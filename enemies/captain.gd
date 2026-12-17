extends CharacterBody2D

signal defeated

const Mark := preload("res://levels/rooms/waymark.gd")
const Stats := preload("res://enemies/captain_stats.gd")
enum State { IDLE, PURSUE, WINDUP, RECOVER, ENRAGE, CAST, DEAD }
@export var stats: Stats
var state := State.IDLE
var remaining := 0.0
var facing := -1.0
var player: CharacterBody2D
var empowered := false
var cast_next := false
var flash := 0.0
var impact := 0.0
var last_cast := false
var warning_text: String:
	get:
		match state:
			State.WINDUP: return "CLEAVE"
			State.ENRAGE: return "II    /    IGNITION"
			State.CAST: return "FIRE   /   JUMP"
		return ""

@onready var swing = $Swing
@onready var fire = $Fire
@onready var health = $Health


func _ready() -> void:
	health.reset(stats.max_health)
	$Hurtbox.health = health
	health.damaged.connect(_on_damage)


func _on_damage(hp: int) -> void:
	flash = 0.09
	if hp == 0:
		state = State.DEAD
		set_physics_process(false)
		defeated.emit()
		queue_free()
	elif not empowered and hp * 2 <= stats.max_health:
		empowered = true
		state = State.ENRAGE
		remaining = 0.8
		Effects.cues.play(&"Ignition")
	queue_redraw()


func _cast() -> void:
	state = State.CAST
	Effects.cues.play(&"Spell")
	remaining = stats.cast_time
	cast_next = false


func _physics_process(delta: float) -> void:
	if not player or player.is_dead():
		return
	var offset := player.global_position - global_position
	remaining -= delta
	impact = maxf(0.0, impact - delta)
	flash = maxf(flash - delta, 0.0)
	velocity.x = 0.0
	match state:
		State.IDLE:
			if player.global_position.x >= 3120:
				state = State.PURSUE
		State.PURSUE:
			facing = -1.0 if offset.x < 0 else 1.0
			if cast_next and absf(offset.x) <= 220:
				_cast()
			elif absf(offset.x) <= 120:
				swing.position.x = facing * 82
				state = State.WINDUP
				Effects.cues.play(&"Steel")
				remaining = stats.windup * (0.75 if empowered else 1.0)
			else:
				velocity.x = facing * stats.speed
		State.WINDUP:
			if remaining <= 0:
				_impact(false, facing)
				cast_next = empowered
				state = State.RECOVER
				remaining = 0.8
		State.ENRAGE:
			if remaining <= 0:
				_cast()
		State.CAST:
			if remaining <= 0:
				_impact(true, -1.0 if offset.x < 0 else 1.0)
				state = State.RECOVER
				remaining = 0.95
		State.RECOVER:
			if remaining <= 0:
				state = State.PURSUE
	velocity.y += 2000.0 * delta
	move_and_slide()
	global_position.x = clampf(global_position.x, 3200, 4400)
	queue_redraw()


func _impact(magic: bool, direction: float) -> void:
	impact = 0.16
	last_cast = magic
	var area = fire if magic else swing
	if area.strike(self, player, stats.fire_damage if magic else stats.damage, direction):
		Effects.shake(6.0)


func _draw() -> void:
	var trim := Color("ff7648") if empowered else Mark.GOLD
	if state == State.WINDUP or state == State.CAST or impact > 0:
		var magic := last_cast if impact > 0 else state == State.CAST
		var zone = fire if magic else swing
		var size: Vector2 = zone.get_node("CollisionShape2D").shape.size
		var rect := Rect2(zone.position - size * 0.5, size)
		var danger := Color("ff7148") if magic else Color("ffce71")
		draw_rect(rect, Color(danger, 0.6 if impact > 0 else 0.24))
		draw_rect(rect, danger, false, 2)
		var length: float = stats.cast_time if magic else stats.windup * (0.75 if empowered else 1.0)
		var charge := 1.0 if impact > 0 else clampf(1.0 - remaining / length, 0, 1)
		draw_rect(Rect2(rect.position.x, -8, size.x * charge, 8), danger)
		if magic:
			for i in 13:
				var foot := Vector2(-240 + i * 40, 0)
				draw_colored_polygon(PackedVector2Array([foot - Vector2(14, 0), foot + Vector2(14, 0),
					foot + Vector2(4, -52 * charge)]), danger)
	_draw_guard(trim)
	var offset := Vector2(clampf(global_position.x, 3170, 4340) - global_position.x, 0)
	Mark.signboard(self, offset + Vector2.UP * 182, "CAPTAIN VESPER", trim)
	draw_rect(Rect2(offset.x - 78, -168, 156, 11), Mark.INK)
	draw_rect(Rect2(offset.x - 75, -165, 150.0 * health.hp / stats.max_health, 5), trim)
	if not warning_text.is_empty():
		Mark.signboard(self, offset + Vector2.UP * 214, warning_text, Color.WHITE)


func _draw_guard(trim: Color) -> void:
	var armor := Color.WHITE if flash > 0 else Color("101123")
	var plate := Color("426079")
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	# Plumed helm, layered gorget, half cloak and a long gilded poleaxe.
	draw_colored_polygon(PackedVector2Array([Vector2(-24, -91), Vector2(8, -80),
		Vector2(-18, -10), Vector2(-64, -18)]), Color("be3541"))
	for x in [-22, 5]:
		draw_rect(Rect2(x, -44, 18, 44), armor)
		draw_rect(Rect2(x, -27, 18, 4), trim)
	draw_rect(Rect2(-26, -95, 52, 60), armor)
	draw_rect(Rect2(-25, -52, 50, 6), trim)
	draw_circle(Vector2(0, -108), 21, armor)
	draw_rect(Rect2(-11, -115, 33, 6), trim)
	draw_polyline(PackedVector2Array([Vector2(3, -125), Vector2(-6, -142),
		Vector2(-29, -140), Vector2(-46, -122)]), Color("ef4b44"), 11, true)
	for i in 3:
		var y := -93 + i * 9
		draw_polyline(PackedVector2Array([Vector2(-24, y), Vector2(4, y + 12),
			Vector2(24, y)]), plate, 7, true)
	draw_circle(Vector2(-22, -86), 17, plate)
	draw_arc(Vector2(-22, -86), 17, PI, TAU, 18, trim, 3, true)
	var angle := -1.28 if state == State.WINDUP else -0.28
	if impact > 0 and not last_cast:
		angle = 0.34
	draw_set_transform(Vector2(14 * facing, -68), angle * facing, Vector2(facing, 1))
	draw_line(Vector2(-35, 0), Vector2(94, 0), armor, 9)
	draw_line(Vector2(-35, -2), Vector2(94, -2), trim, 2)
	draw_colored_polygon(PackedVector2Array([Vector2(70, 0), Vector2(54, -24), Vector2(89, -14),
		Vector2(115, 0), Vector2(92, 7), Vector2(77, 26)]), trim)
	draw_set_transform(Vector2.ZERO)
