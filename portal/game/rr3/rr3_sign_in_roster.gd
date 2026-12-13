class_name Rr3SignInRoster
extends TlcSignInRoster

var started_new = false

static func from_names(existing_names: Array) -> Rr3SignInRoster:
	var roster = Rr3SignInRoster.new()
	roster.visible_rows = Rr3Assets.SIGN_IN_ROW_COUNT
	roster.max_name_length = Rr3Assets.SIGN_IN_NAME_LIMIT
	roster.load_names(existing_names)
	return roster

func is_full() -> bool:
	return names.size() >= max_names

func can_start() -> bool:
	return not is_empty() and selected_name() != ""

func can_new() -> bool:
	return not has_pending()

func can_cancel() -> bool:
	return has_pending()

func begin_new() -> bool:
	if has_pending() or is_full():
		return false
	names.insert(0, "")
	pending_index = 0
	selected = 0
	top = 0
	typed = ""
	started_new = true
	return true

func cancel_pending() -> bool:
	if not has_pending():
		return false
	_remove_pending()
	typed = ""
	_keep_selection()
	return true

func delete_letter() -> bool:
	if typed == "":
		return false
	typed = typed.left(-1)
	if started_new:
		names[pending_index] = typed
		return true
	if has_pending():
		_remove_pending()
	var match_index = -1 if typed == "" else _prefix_match(typed)
	if match_index >= 0:
		_select(match_index, true)
		return true
	if typed != "":
		pending_index = _insertion_index(typed)
		names.insert(pending_index, typed)
		_select(pending_index, false)
		return true
	_keep_selection()
	return true

func delete_selected() -> String:
	var removed = super()
	started_new = false
	_keep_selection()
	return removed

func move_highlight(offset: int) -> bool:
	var moved = scroll_up() if offset < 0 else scroll_down()
	if moved:
		_select(selected, false)
	return moved

func _remove_pending() -> void:
	names.remove_at(pending_index)
	pending_index = -1
	started_new = false

func _keep_selection() -> void:
	selected = clampi(selected, 0, maxi(names.size() - 1, 0))
	top = clampi(top, 0, maxi(names.size() - visible_rows, 0))
	if not names.is_empty():
		_select(selected, false)

func _sort_key(profile_name: String) -> String:
	return profile_name.to_lower()

func _accepts(character: String) -> bool:
	if typed == "":
		return TlcSignInRoster.is_letter(character)
	var code = character.unicode_at(0)
	return code >= Rr3Session.FIRST_PRINTABLE_CODE and code <= Rr3Session.LAST_PRINTABLE_CODE

func _cased(character: String) -> String:
	return character.to_upper() if typed == "" else character
