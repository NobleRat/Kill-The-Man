extends Node2D
## დეშის „ანარეკლი“: პერსონაჟის გაყინული სილუეტი, რომელიც ნელ-ნელა ქრება.

## რამდენ წამში ქრება ბოლომდე.
var fade_time := 0.25

## სილუეტის ფენები ხატვის რიგით: მრავალკუთხედი (polygon, color)
## ან ნახატი (texture, transform, rect, color).
var _layers: Array[Dictionary] = []


func _ready() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(queue_free)


## სილუეტს „იღებს“ source-ის შვილებიდან (Polygon2D და Sprite2D),
## იმავე ადგილას, იმავე პოზაში. opacity — რამდენად გამჭვირვალეა (0..1).
## ნახატიდან მხოლოდ მოხაზულობა რჩება — შავად, როგორც მართკუთხედების ანარეკლი.
func copy_from(source: Node2D, opacity: float) -> void:
	global_transform = source.global_transform
	for child in source.get_children():
		if child is Polygon2D and child.visible:
			var shape := child as Polygon2D
			var color := shape.color
			color.a *= opacity
			_layers.append({polygon = shape.transform * shape.polygon, color = color})
		elif child is Sprite2D and child.visible:
			var sprite := child as Sprite2D
			texture_filter = sprite.texture_filter
			var color := Color(0.0, 0.0, 0.0, sprite.modulate.a * opacity)
			if sprite.has_method("afterimage_layers"):
				_layers.append_array(sprite.afterimage_layers(color))
				continue
			_layers.append({texture = sprite.texture, transform = sprite.transform, rect = sprite.get_rect(), color = color})
	reset_physics_interpolation()
	queue_redraw()


func _draw() -> void:
	for layer: Dictionary in _layers:
		if layer.has("texture"):
			draw_set_transform_matrix(layer.transform)
			if layer.has("region"):
				draw_texture_rect_region(layer.texture, layer.rect, layer.region, layer.color)
			else:
				draw_texture_rect(layer.texture, layer.rect, false, layer.color)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		else:
			draw_colored_polygon(layer.polygon, layer.color)
