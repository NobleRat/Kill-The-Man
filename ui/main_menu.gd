extends Control

const Manager := preload("res://save/save_manager.gd")

var save_store: Manager
var _leaving := false
var _practice := false
var _pending := {}
@onready var resume: Button = $Panel/Choices/Continue
@onready var start: Button = $Panel/Choices/NewGame
@onready var status: Label = $Panel/Status


func _ready() -> void:
	if not save_store and DisplayServer.get_name() != "headless":
		save_store = Manager.new()
	$Panel/Choices/Quit.pressed.connect(get_tree().quit)
	_style()
	resized.connect(_layout)
	_layout()
	start.pressed.connect(_new_game)
	resume.pressed.connect(_continue)
	$Panel/Confirm/Cancel.pressed.connect(_refresh)
	$Panel/Confirm/Replace.pressed.connect(_replace)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if $Panel/Confirm.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_refresh()


func _refresh() -> void:
	_pending = {}
	$Panel/Confirm.hide()
	$Panel/Choices.show()
	var slot := save_store.read_save() if save_store else null
	resume.disabled = not slot or slot.error != OK
	_practice = not slot or slot.error not in [OK, ERR_FILE_NOT_FOUND]
	start.text = "Practice" if _practice else "New Game"
	if not slot:
		status.text = "Practice only. Autosave is off."
	elif slot.error == ERR_FILE_NOT_FOUND:
		status.text = "Begin at the Bridge."
	elif slot.error == ERR_UNAVAILABLE:
		status.text = "Unsupported save. Practice leaves it untouched."
	elif slot.error != OK:
		status.text = "Save unreadable. Practice leaves it untouched."
	else:
		status.text = "%s  /  %s" % [String(slot.data.checkpoint_room).capitalize(), String(slot.data.checkpoint_entry).capitalize()]
		if slot.source != Manager.ACTIVE:
			status.text = ("Recover backup: " if slot.source == Manager.BACKUP else "Recover pending save: ") + status.text
	if resume.disabled:
		start.grab_focus()
	else:
		resume.grab_focus()


func _continue() -> void:
	if save_store and save_store.read_save().error == OK:
		_launch()
	else:
		_refresh()


func _new_game() -> void:
	if _practice:
		_launch()
		return
	var slot := save_store.read_save()
	if slot.error == ERR_FILE_NOT_FOUND:
		_launch()
	elif slot.error == OK:
		_pending = _identity(slot)
		$Panel/Choices.hide()
		$Panel/Confirm.show()
		$Panel/Confirm/Cancel.grab_focus()
		status.text = "Your current progress will be replaced."
	else:
		_refresh()


func _identity(slot: Manager.ReadResult) -> Dictionary:
	var data := slot.data
	var record := Manager.SaveData.snapshot(data.checkpoint_room, data.checkpoint_entry, data.progress)
	return {"source": slot.source, "record": record}


func _replace() -> void:
	if not $Panel/Confirm.visible:
		return
	var slot := save_store.read_save()
	if slot.error == OK and _identity(slot) == _pending:
		_launch(true)
	else:
		_refresh()
		if slot.error == OK:
			status.text = "Save changed. Please choose again."


func _launch(replace := false) -> void:
	if _leaving:
		return
	_leaving = true
	var scene := "res://levels/game.tscn" if _practice else "res://levels/run.tscn"
	var game = load(scene).instantiate()
	game.save_store = null if _practice else save_store
	game.new_run = replace
	var error := get_tree().change_scene_to_node(game)
	if error != OK:
		game.free()
		_leaving = false
		status.text = "Could not start: " + error_string(error)


func _layout() -> void:
	var factor := minf(size.x / 1080.0, size.y / 610.0)
	$Panel.scale = Vector2.ONE * factor
	$Panel.position = Vector2(size.x * 0.102, (size.y - 470 * factor) * 0.5)


func _style() -> void:
	var heading := SystemFont.new()
	heading.font_names = PackedStringArray(["Georgia", "Times New Roman", "Liberation Serif", "serif"])
	heading.font_weight = 700
	$Panel/Title.add_theme_font_override("font", heading)
	$Panel/Title.add_theme_font_size_override("font_size", 80)
	$Panel/Title.add_theme_constant_override("line_spacing", -18)
	$Panel/Title.add_theme_color_override("font_color", Color("ffe6b6"))
	status.add_theme_color_override("font_color", Color("ecc9a4"))
	$Panel/Confirm/Question.add_theme_color_override("font_color", Color("ffdb94"))
	$Panel/Confirm/Question.add_theme_font_size_override("font_size", 20)
	$Panel/Confirm/Question.custom_minimum_size.y = 48
	for button in $Panel.find_children("*", "Button"):
		button.custom_minimum_size.y = 48
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 20)
		button.add_theme_color_override("font_disabled_color", Color("94848d"))
		button.add_theme_color_override("font_color", Color("fbe8d4"))
		for state in ["normal", "hover", "focus", "pressed", "disabled"]:
			var style := StyleBoxFlat.new()
			style.content_margin_left = 24
			style.border_width_left = 3
			var selected: bool = state in ["focus", "hover", "pressed"]
			style.border_color = Color("ffca7a") if selected else Color("6e4646")
			style.bg_color = Color("80302a") if selected else Color("1c1421cc")
			button.add_theme_stylebox_override(state, style)
