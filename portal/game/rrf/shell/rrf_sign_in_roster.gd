class_name RrfSignInRoster
extends TlcSignInRoster

var new_flag = false
var _place_before_new = 0
var _top_before_new = 0

static func for_names(existing_names: Array) -> RrfSignInRoster:
	var roster = RrfSignInRoster.new()
	roster.load_names(existing_names)
	return roster

func saved_count() -> int:
	return names.size() - (1 if has_pending() else 0)

func typed_prefix() -> String:
	return typed if has_pending() else typed.rstrip(SPACE)

func type_character(character: String) -> TypeResult:
	if not _accepts(character):
		return TypeResult.IGNORED
	var candidate = typed + _cased(character)
	if candidate.length() > max_name_length:
		return TypeResult.IGNORED
	if not new_flag:
		var match_index = _prefix_match(candidate)
		if match_index >= 0:
			typed = candidate
			_show_match(match_index)
			return TypeResult.ACCEPTED
	if not has_pending() and saved_count() >= max_names:
		return TypeResult.ROSTER_FULL
	typed = candidate
	_place_pending()
	return TypeResult.ACCEPTED

func begin_new() -> bool:
	if has_pending() or saved_count() >= max_names:
		return false
	_place_before_new = selected
	_top_before_new = top
	new_flag = true
	typed = ""
	_place_pending()
	return true

func delete_letter() -> bool:
	if typed == "" and not has_pending():
		return false
	if typed.length() < 2:
		_return_to_list()
		return true
	typed = typed.left(-1)
	var match_index = -1 if new_flag else _prefix_match(typed)
	if match_index >= 0:
		_show_match(match_index)
	else:
		_place_pending()
	return true

func delete_selected() -> String:
	return "" if has_pending() else super()

func scroll_up() -> bool:
	return _move(-1)

func scroll_down() -> bool:
	return _move(1)

func entry_name() -> String:
	if not has_pending():
		return selected_name()
	var trimmed = pending_name().rstrip(SPACE)
	for ii in names.size():
		if ii != pending_index and names[ii] == trimmed:
			return ""
	return trimmed

func is_new_entry() -> bool:
	return has_pending()

func _accepts(character: String) -> bool:
	if character == SPACE:
		return typed != "" and not typed.ends_with(SPACE)
	return is_letter(character)

func _prefix_match(candidate: String) -> int:
	return super(candidate.rstrip(SPACE))

func _select(index: int, _jump_to_first_row: bool) -> void:
	super(index, false)

func _move(step: int) -> bool:
	if has_pending():
		return false
	typed = ""
	if not is_empty():
		_select(clampi(selected + step, 0, names.size() - 1), false)
	return true

func _show_match(match_index: int) -> void:
	var index = match_index
	if has_pending():
		names.remove_at(pending_index)
		if index > pending_index:
			index -= 1
		pending_index = -1
	_select(index, false)

func _place_pending() -> void:
	if has_pending():
		names.remove_at(pending_index)
		pending_index = -1
	var index = _insertion_index(typed)
	names.insert(index, typed)
	pending_index = index
	selected = index
	top = index

func _return_to_list() -> void:
	var cancels_empty_name = typed == ""
	new_flag = false
	typed = ""
	if not has_pending():
		return
	var place = pending_index
	names.remove_at(pending_index)
	pending_index = -1
	if cancels_empty_name:
		selected = _place_before_new
		top = _top_before_new
	else:
		selected = place
	_settle_after_removal()
