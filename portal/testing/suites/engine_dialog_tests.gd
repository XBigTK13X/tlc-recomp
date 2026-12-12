extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const EngineTextTests = preload("res://testing/suites/engine_text_tests.gd")
const YES = "yes"
const NO = "no"
const CANCEL = "cancel"

class UnderScreen extends TlcScreen:
	var events: Array = []

	func enter() -> void:
		hotspots.add_rect("under", Rect2i(Vector2i.ZERO, TlcStage.NATIVE_SIZE))

	func on_hotspot(spot_name: String) -> void:
		events.append(spot_name)

	func on_key(keycode: Key) -> void:
		events.append(keycode)

var _answers: Array = []

func run(runner: Node) -> void:
	_test_buttons_and_keys(runner)
	_test_single_button(runner)
	_test_radio_groups(runner)
	_test_input_blocked(runner)
	_test_growth(runner)

func _flow(runner: Node) -> Array:
	var clock = TlcClock.new()
	var stage = EngineTestSupport.synthetic_stage()
	var flow = TlcScreenFlow.create(stage, clock)
	runner.add_child(clock)
	runner.add_child(stage)
	stage.add_child(flow)
	var under = UnderScreen.new()
	flow.goto(under)
	return [flow, stage, clock, under]

func _free_flow(runner: Node, parts: Array) -> void:
	parts[0].close_all()
	for part in [parts[1], parts[2]]:
		runner.remove_child(part)
		part.free()

func _dialog(text: String, button_names: Array) -> TlcFormDialog:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, 0)]
	var style = TlcDialogStyle.create(EngineTextTests.synthetic_font())
	style.line_adjustment = 0
	var dialog = TlcFormDialog.create(style, runs)
	for button_name in button_names:
		dialog.add_button(button_name, "A")
	dialog.answered.connect(func(button_name: String): _answers.append(button_name))
	return dialog

func _three_buttons() -> TlcFormDialog:
	var dialog = _dialog("AA AA", [YES, CANCEL, NO])
	dialog.default_button = NO
	dialog.cancel_button = CANCEL
	return dialog

func _click(flow: TlcScreenFlow, spot_name: String) -> void:
	var rect = flow.top_screen().hotspots.spot_rect(spot_name)
	flow.handle_input(EngineTestSupport.mouse_press(Vector2(rect.get_center())))

func _answer_of(flow: TlcScreenFlow, act: Callable) -> Array:
	_answers.clear()
	flow.push_overlay(_three_buttons())
	act.call()
	var answers = _answers.duplicate()
	flow.pop_overlay()
	return answers

func _test_buttons_and_keys(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	for button_name in [YES, CANCEL, NO]:
		var clicked = _answer_of(flow, func(): _click(flow, "button:" + button_name))
		runner.assert_true(clicked == [button_name], "the " + button_name + " button reports its answer")
	var entered = _answer_of(flow, func(): flow.handle_input(EngineTestSupport.key_press(KEY_ENTER)))
	runner.assert_true(entered == [NO], "Enter reports the default button")
	var keypad = _answer_of(flow, func(): flow.handle_input(EngineTestSupport.key_press(KEY_KP_ENTER)))
	runner.assert_true(keypad == [NO], "keypad Enter reports the default button")
	var escaped = _answer_of(flow, func(): flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE)))
	runner.assert_true(escaped == [CANCEL], "Esc, which Android back sends, reports the cancel button")
	var twice = _answer_of(flow, func():
		flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
		flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
		_click(flow, "button:" + YES))
	runner.assert_true(twice == [NO], "a dialog answers once")
	var dialog = _three_buttons()
	flow.push_overlay(dialog)
	var large = true
	for button_name in [YES, CANCEL, NO]:
		var rect = dialog.hotspots.spot_rect(dialog.button_spot(button_name))
		large = large and rect.size.x >= 32 and rect.size.y >= 32 and dialog.panel_rect.encloses(rect)
	runner.assert_true(large, "buttons are tablet sized and inside the panel")
	runner.assert_true(dialog.canvas.z_index > parts[1].text_layer.z_index and dialog.canvas.use_parent_material, "the dialog draws above the text of the screens below through the stage palette")
	var canvas = dialog.canvas
	flow.pop_overlay()
	runner.assert_true(not is_instance_valid(canvas), "closing the dialog frees what it drew")
	_free_flow(runner, parts)

func _test_single_button(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	for keycode in [KEY_ENTER, KEY_ESCAPE]:
		_answers.clear()
		flow.push_overlay(_dialog("A", [YES]))
		flow.handle_input(EngineTestSupport.key_press(keycode))
		runner.assert_true(_answers == [YES], "a lone button answers both Enter and Esc")
		flow.pop_overlay()
	_free_flow(runner, parts)

func _shown_dots(group: TlcRadioGroup) -> Array:
	return group.dots.map(func(dot: TlcRadioMark): return dot.visible)

func _test_radio_groups(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	var dialog = _dialog("A", [YES])
	dialog.column_headers = ["A", "AA", "A"]
	var first = dialog.add_radio_group("first", ["", "", ""], 1, "A\rA", true)
	var second = dialog.add_radio_group("second", ["", "", ""], 0, "AA", true)
	var third = dialog.add_radio_group("third", ["AA", "A"], 1, "A")
	flow.push_overlay(dialog)
	runner.assert_true(_shown_dots(first) == [false, true, false] and _shown_dots(third) == [false, true], "each group starts on its given option")
	_click(flow, first.spot_name(2))
	runner.assert_true(dialog.selected_option("first") == 2 and _shown_dots(first) == [false, false, true], "choosing an option clears the others in its group")
	runner.assert_true(dialog.selected_option("second") == 0 and dialog.selected_option("third") == 1, "groups are independent")
	_click(flow, third.spot_name(0))
	runner.assert_true(dialog.selected_option("third") == 0 and dialog.selected_option("first") == 2, "stacked options select the same way")
	var rects: Array = []
	for group in [first, second, third]:
		for ii in group.options.size():
			rects.append(dialog.hotspots.spot_rect(group.spot_name(ii)))
	var clean = true
	for ii in rects.size():
		clean = clean and rects[ii].size.x >= 32 and rects[ii].size.y >= 32 and dialog.panel_rect.encloses(rects[ii])
		for jj in range(ii + 1, rects.size()):
			clean = clean and not rects[ii].intersects(rects[jj])
	runner.assert_true(clean, "radio targets are tablet sized, inside the panel and do not overlap")
	_free_flow(runner, parts)

func _test_input_blocked(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	var under: UnderScreen = parts[3]
	var dialog = _dialog("A", [YES, NO])
	flow.push_overlay(dialog)
	var handled = flow.handle_input(EngineTestSupport.mouse_press(Vector2(1, 1)))
	flow.handle_input(EngineTestSupport.mouse_press(Vector2(dialog.panel_rect.position + Vector2i.ONE)))
	flow.handle_input(EngineTestSupport.key_press(KEY_A))
	flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
	runner.assert_true(handled and under.events.is_empty(), "clicks and keys do not reach the screen below")
	runner.assert_true(dialog.freezes_screens_below, "the screen below is frozen while the dialog is open")
	_free_flow(runner, parts)

func _test_growth(runner: Node) -> void:
	var parts = _flow(runner)
	var flow: TlcScreenFlow = parts[0]
	var screen_rect = Rect2i(Vector2i.ZERO, TlcStage.NATIVE_SIZE)
	var brief = _dialog("AA", [YES])
	flow.push_overlay(brief)
	var brief_rect = brief.panel_rect
	flow.pop_overlay()
	var long = _dialog("AAAAAAAAA ".repeat(150), [YES])
	flow.push_overlay(long)
	runner.assert_true(long.message_block.line_count() > 1 and long.panel_rect.size.y > brief_rect.size.y, "long text grows the panel")
	runner.assert_true(screen_rect.encloses(brief_rect) and screen_rect.encloses(long.panel_rect), "the panel stays inside 512x384")
	flow.pop_overlay()
	var huge = _dialog("AAAAAAAAA ".repeat(900), [YES])
	flow.push_overlay(huge)
	runner.assert_true(huge.panel_rect.size.x > brief_rect.size.x and screen_rect.encloses(huge.panel_rect), "text too tall for the usual width widens the panel")
	_free_flow(runner, parts)
