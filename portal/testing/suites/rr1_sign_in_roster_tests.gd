extends RefCounted

func run(runner: Node) -> void:
	_test_matching(runner)
	_test_new_name(runner)
	_test_delete_letter(runner)
	_test_rows_and_scrolling(runner)

func _type(roster: TlcSignInRoster, text: String) -> void:
	for character in text:
		roster.type_character(character)

func _test_matching(runner: Node) -> void:
	var roster = TlcSignInRoster.create(["Bob", "Amy", "Abe", "Cat"])
	runner.assert_true(roster.names == ["Abe", "Amy", "Bob", "Cat"] and roster.selected_name() == "Abe", "the roster lists names sorted and highlights the first")
	_type(roster, "am")
	runner.assert_true(not roster.has_pending() and roster.selected_name() == "Amy" and roster.typed == "Am", "typing highlights the first name starting with the typed text")
	roster.type_character("b")
	runner.assert_true(roster.has_pending() and roster.pending_name() == "Amb" and roster.names == ["Abe", "Amb", "Amy", "Bob", "Cat"] and roster.selected_name() == "Amb", "a name that matches nothing is added in sorted position and highlighted")

func _test_new_name(runner: Node) -> void:
	var roster = TlcSignInRoster.create(["Amy"])
	_type(roster, "zo")
	runner.assert_true(roster.names == ["Amy", "Zo"] and roster.highlighted_row() == 1, "a new name keeps its place while it is typed")
	runner.assert_true(not roster.select_row(0) and not roster.scroll_up(), "rows and scrolling are locked while a new name is typed")
	_type(roster, "abcdefghijklmnopq")
	runner.assert_true(roster.typed.length() == Rr1Session.MAX_NAME_LENGTH, "names stop at 16 characters")

func _test_delete_letter(runner: Node) -> void:
	var roster = TlcSignInRoster.create(["Amy", "Bob"])
	_type(roster, "amx")
	runner.assert_true(roster.pending_name() == "Amx", "a new name is pending")
	roster.delete_letter()
	runner.assert_true(not roster.has_pending() and roster.names == ["Amy", "Bob"] and roster.selected_name() == "Amy" and roster.typed == "Am", "deleting back to a match drops the pending name and highlights the match")
	roster.delete_letter()
	roster.delete_letter()
	runner.assert_true(roster.typed == "" and roster.selected == 0 and not roster.delete_letter(), "deleting every letter returns to the first row")
	_type(roster, "q")
	roster.delete_letter()
	runner.assert_true(roster.names == ["Amy", "Bob"] and not roster.has_pending(), "deleting the only letter of a new name removes it")

func _test_rows_and_scrolling(runner: Node) -> void:
	var roster = TlcSignInRoster.create(["Amy", "Bob", "Cat", "Dan", "Eve"])
	runner.assert_true(roster.visible_names() == ["Amy", "Bob", "Cat"], "three rows are visible")
	runner.assert_true(roster.select_row(2) and roster.selected_name() == "Cat" and roster.highlighted_row() == 2, "clicking a row selects its name")
	roster.scroll_down()
	runner.assert_true(roster.selected_name() == "Dan" and roster.visible_names() == ["Bob", "Cat", "Dan"] and roster.highlighted_row() == 2, "scrolling down past the last row moves the list")
	roster.scroll_down()
	runner.assert_true(not roster.scroll_down() and roster.selected_name() == "Eve", "scrolling stops at the last name")
	for ii in 3:
		roster.scroll_up()
	runner.assert_true(roster.selected_name() == "Bob" and roster.visible_names() == ["Bob", "Cat", "Dan"] and roster.highlighted_row() == 0, "scrolling up moves the highlight, then the list")
	runner.assert_true(roster.select_row(0) and roster.selected_name() == "Bob", "row 0 selects the top visible name")
	var short_roster = TlcSignInRoster.create(["Amy"])
	runner.assert_true(not short_roster.select_row(1), "an empty row cannot be selected")
	_type(roster, "e")
	runner.assert_true(roster.selected_name() == "Eve" and roster.highlighted_row() == 0 and roster.visible_names() == ["Eve"], "a match below the visible rows scrolls it to the first row")
