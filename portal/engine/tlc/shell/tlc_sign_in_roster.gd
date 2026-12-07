class_name TlcSignInRoster
extends RefCounted

enum TypeResult { IGNORED, ACCEPTED, ROSTER_FULL }

const VISIBLE_ROWS = 3
const SPACE = " "

var names: Array = []
var typed = ""
var pending_index = -1
var selected = 0
var top = 0
var max_names = TlcProfileStore.MAX_PROFILES
var max_name_length = TlcProfileStore.MAX_NAME_LENGTH

static func create(existing_names: Array) -> TlcSignInRoster:
	var roster = TlcSignInRoster.new()
	roster.names = existing_names.duplicate()
	roster.names.sort()
	return roster

static func is_letter(character: String) -> bool:
	return character.length() == 1 and character.to_upper() >= "A" and character.to_upper() <= "Z"

func count() -> int:
	return names.size()

func is_empty() -> bool:
	return names.is_empty()

func has_pending() -> bool:
	return pending_index >= 0

func pending_name() -> String:
	return names[pending_index] if has_pending() else ""

func selected_name() -> String:
	return "" if is_empty() else names[selected]

func highlighted_row() -> int:
	return selected - top

func visible_names() -> Array:
	return names.slice(top, top + VISIBLE_ROWS)

func type_character(character: String) -> TypeResult:
	var is_space = character == SPACE
	if not is_space and not is_letter(character):
		return TypeResult.IGNORED
	if is_space and typed == "":
		return TypeResult.IGNORED
	var candidate = typed + _cased(character)
	if candidate.length() > max_name_length:
		return TypeResult.IGNORED
	if has_pending():
		typed = candidate
		names[pending_index] = typed
		return TypeResult.ACCEPTED
	var match_index = _prefix_match(candidate)
	if match_index >= 0:
		typed = candidate
		_select(match_index, true)
		return TypeResult.ACCEPTED
	if names.size() >= max_names:
		return TypeResult.ROSTER_FULL
	typed = candidate
	var insert_index = _insertion_index(candidate)
	names.insert(insert_index, candidate)
	pending_index = insert_index
	_select(insert_index, false)
	return TypeResult.ACCEPTED

func delete_letter() -> bool:
	if typed == "":
		return false
	typed = typed.left(-1)
	if not has_pending():
		if typed == "":
			selected = 0
			top = 0
		elif _prefix_match(typed) >= 0:
			_select(_prefix_match(typed), true)
		return true
	var former_index = pending_index
	names.remove_at(pending_index)
	pending_index = -1
	if typed == "":
		_settle_after_removal()
		return true
	var match_index = _prefix_match(typed)
	if match_index >= 0:
		_select(match_index, true)
		return true
	names.insert(former_index, typed)
	pending_index = former_index
	return true

func delete_selected() -> String:
	if is_empty():
		return ""
	var removed: String = names[selected]
	names.remove_at(selected)
	pending_index = -1
	typed = ""
	_settle_after_removal()
	return removed

func select_row(row: int) -> bool:
	if has_pending() or row < 0 or row >= VISIBLE_ROWS or top + row >= names.size():
		return false
	selected = top + row
	typed = ""
	return true

func scroll_up() -> bool:
	if has_pending() or selected < 1:
		return false
	selected -= 1
	if selected < top:
		top = selected
	typed = ""
	return true

func scroll_down() -> bool:
	if has_pending() or selected >= names.size() - 1:
		return false
	selected += 1
	if selected >= top + VISIBLE_ROWS:
		top = selected - VISIBLE_ROWS + 1
	typed = ""
	return true

func _cased(character: String) -> String:
	if character == SPACE:
		return SPACE
	if typed == "" or typed.ends_with(SPACE):
		return character.to_upper()
	return character.to_lower()

func _prefix_match(candidate: String) -> int:
	for ii in names.size():
		if ii != pending_index and names[ii].begins_with(candidate):
			return ii
	return -1

func _insertion_index(candidate: String) -> int:
	for ii in names.size():
		if names[ii] > candidate:
			return ii
	return names.size()

func _select(index: int, jump_to_first_row: bool) -> void:
	selected = index
	if index >= top and index < top + VISIBLE_ROWS:
		return
	if jump_to_first_row or index < top:
		top = index
	else:
		top = index - VISIBLE_ROWS + 1

func _settle_after_removal() -> void:
	if names.is_empty():
		selected = 0
		top = 0
		return
	selected = mini(selected, names.size() - 1)
	if selected < top:
		top = selected
