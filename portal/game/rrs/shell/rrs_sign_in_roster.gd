class_name RrsSignInRoster
extends TlcSignInRoster

const FIRST_PRINTABLE_CODE = 32
const LAST_PRINTABLE_CODE = 127
const ROWS_ABOVE_LAST_PLAYER = 2

var new_flag = false
var max_width = 0
var measure = Callable()

static func for_names(existing_names: Array) -> RrsSignInRoster:
	var roster = RrsSignInRoster.new()
	roster.load_names(existing_names)
	return roster

func saved_count() -> int:
	return names.size() - (1 if has_pending() else 0)

func is_lone_blank() -> bool:
	return has_pending() and names.size() == 1 and pending_name() == ""

func choose_last_player(player_name: String) -> void:
	if is_empty():
		begin_new()
		return
	selected = maxi(names.find(player_name), 0)
	typed = ""
	top = selected - ROWS_ABOVE_LAST_PLAYER if selected > ROWS_ABOVE_LAST_PLAYER else 0
	_scroll_to_selected()

func type_character(character: String) -> TypeResult:
	if not _accepts(character):
		return TypeResult.IGNORED
	var candidate = typed + _cased(character)
	if candidate.length() > max_name_length:
		return TypeResult.IGNORED
	if measure.is_valid() and int(measure.call(candidate)) > max_width:
		return TypeResult.IGNORED
	var match_index = -1 if new_flag else _prefix_match(candidate)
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
	if names.size() >= max_names:
		return false
	new_flag = true
	if not has_pending():
		_place_pending()
	return true

func delete_letter() -> bool:
	if typed == "":
		if not has_pending() or is_lone_blank():
			return false
		_drop_pending()
		return true
	typed = typed.left(-1)
	if typed == "":
		if has_pending():
			_drop_pending()
		return true
	var match_index = -1 if new_flag else _prefix_match(typed)
	if match_index >= 0:
		_show_match(match_index)
	else:
		_place_pending()
	return true

func scroll_up() -> bool:
	return _move(-1)

func scroll_down() -> bool:
	return _move(1)

func delete_selected() -> String:
	if is_empty() or is_lone_blank():
		return ""
	var removed: String = names[selected]
	names.remove_at(selected)
	pending_index = -1
	new_flag = false
	typed = ""
	_settle_after_removal()
	return removed

func confirm() -> String:
	if not has_pending():
		return selected_name()
	var entry = pending_name()
	while entry.ends_with(SPACE):
		entry = entry.left(-1)
		var match_index = -1 if new_flag else _prefix_match(entry)
		if match_index >= 0:
			return _take_saved(match_index)
	if entry == "":
		return ""
	for ii in names.size():
		if ii != pending_index and _sort_key(names[ii]) == _sort_key(entry):
			return _take_saved(ii)
	typed = entry
	names[pending_index] = entry
	return entry

func _accepts(character: String) -> bool:
	if character.length() != 1:
		return false
	var code = character.unicode_at(0)
	if code < FIRST_PRINTABLE_CODE or code > LAST_PRINTABLE_CODE:
		return false
	return character != SPACE or typed != ""

func _cased(character: String) -> String:
	return character.to_upper() if typed == "" or typed.ends_with(SPACE) else character

func _sort_key(profile_name: String) -> String:
	return profile_name.to_upper()

func _insertion_index(candidate: String) -> int:
	for ii in names.size():
		if _sort_key(names[ii]) >= _sort_key(candidate):
			return ii
	return names.size()

func _move(step: int) -> bool:
	var target = selected + step
	if has_pending() or target < 0 or target >= names.size():
		return false
	selected = target
	typed = ""
	_scroll_to_selected()
	return true

func _take_saved(match_index: int) -> String:
	var saved_name: String = names[match_index]
	_show_match(match_index)
	new_flag = false
	return saved_name

func _show_match(match_index: int) -> void:
	var index = match_index
	if has_pending():
		names.remove_at(pending_index)
		if index > pending_index:
			index -= 1
		pending_index = -1
	selected = index
	_scroll_to_selected()

func _place_pending() -> void:
	if has_pending():
		names.remove_at(pending_index)
		pending_index = -1
	var index = _insertion_index(typed)
	names.insert(index, typed)
	pending_index = index
	selected = index
	_scroll_to_selected()

func _drop_pending() -> void:
	names.remove_at(pending_index)
	pending_index = -1
	new_flag = false
	typed = ""
	_settle_after_removal()

func _settle_after_removal() -> void:
	if names.is_empty():
		selected = 0
		top = 0
		begin_new()
		return
	selected = mini(selected, names.size() - 1)
	_scroll_to_selected()

func _scroll_to_selected() -> void:
	if selected <= top:
		top = maxi(selected - 1, 0)
	elif selected >= top + visible_rows - 1:
		top = selected - visible_rows + 2
	var shown = mini(names.size(), visible_rows)
	if names.size() - top < shown:
		top = names.size() - shown
