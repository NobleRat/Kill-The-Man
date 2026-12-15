@tool
extends Node2D
## Trace the walkable edges of grey_tiles so a gap stays visible over parallax.

@export var color := Color("cc9067"):
	set(value):
		color = value
		queue_redraw()

@onready var tiles: TileMapLayer = get_parent()


func _ready() -> void:
	tiles.changed.connect(queue_redraw)


func _draw() -> void:
	if not tiles.tile_set:
		return
	var size := Vector2(tiles.tile_set.tile_size)
	for cell in tiles.get_used_cells():
		if tiles.get_cell_source_id(cell + Vector2i.UP) != -1:
			continue
		var left := tiles.map_to_local(cell) - size * 0.5
		var right := left + Vector2(size.x, 0)
		draw_line(left, right, color, 2)
		draw_line(left + Vector2(2, 4), right + Vector2(-2, 4), Color(color, 0.35), 1)
		for side in [-1, 1]:
			if tiles.get_cell_source_id(cell + Vector2i(side, 0)) != -1:
				continue
			var tip := left if side < 0 else right
			draw_line(tip, tip + Vector2.DOWN * 9, color, 3)
			draw_line(tip, tip - Vector2(side * 12, 0), color.lightened(0.5), 3)
