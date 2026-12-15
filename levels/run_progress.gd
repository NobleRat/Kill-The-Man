extends RefCounted
## Owned by one Game. Room instances and the player's action timers come and go.

var collected_ids: Dictionary[StringName, bool] = {}
var unlocked_abilities: Dictionary[StringName, bool] = {}
var opened_shortcuts: Dictionary[StringName, bool] = {}
var visited_rooms: Dictionary[StringName, bool] = {}
var defeated_encounters: Dictionary[StringName, bool] = {}


func collect(item_id: StringName, ability_id: StringName = &"") -> bool:
	if item_id.is_empty() or collected_ids.has(item_id):
		return false
	collected_ids[item_id] = true
	if not ability_id.is_empty():
		unlocked_abilities[ability_id] = true
	return true


func open_shortcut(shortcut_id: StringName, required_item: StringName) -> bool:
	if shortcut_id.is_empty() or opened_shortcuts.has(shortcut_id) or not collected_ids.has(required_item):
		return false
	opened_shortcuts[shortcut_id] = true
	return true
