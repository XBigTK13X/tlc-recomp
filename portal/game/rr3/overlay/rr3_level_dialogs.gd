class_name Rr3LevelDialogs
extends RefCounted

const DONE = "done"
const CANCEL = "cancel"
const LEVEL_GROUP = "level"
const DONE_LABEL = "Done"
const CANCEL_LABEL = "Cancel"
const COLUMN_LABEL = "Level %d"
const PICKER_TITLE = "Challenge Level"

static func grid(module: Rr3Module) -> TlcFormDialog:
	var dialog = _dialog(module, "")
	var blank_options: Array = []
	for ii in Rr3Assets.ACTIVITY_LEVEL_COUNT:
		dialog.column_headers.append(COLUMN_LABEL % (ii + 1))
		blank_options.append("")
	for ii in Rr3Session.ACTIVITIES.size():
		var activity = Rr3Session.ACTIVITIES[ii]
		dialog.add_radio_group(activity, blank_options, module.level(activity), module.ui_text(Rr3Assets.UI_ACTIVITY_LABELS[ii]), true)
	return dialog

static func picker(module: Rr3Module, activity: String) -> TlcFormDialog:
	var dialog = _dialog(module, PICKER_TITLE)
	var descriptions = Rr3Assets.UI_LEVEL_DESCRIPTIONS.map(func(name): return module.ui_text(name))
	dialog.add_radio_group(LEVEL_GROUP, descriptions, module.level(activity))
	return dialog

static func chosen_from_grid(dialog: TlcFormDialog) -> Dictionary:
	var chosen = {}
	for activity in Rr3Session.ACTIVITIES:
		chosen[activity] = dialog.selected_option(activity)
	return chosen

static func _dialog(module: Rr3Module, title: String) -> TlcFormDialog:
	var style = Rr3QuestionDialog.style_for(module.host.pack, module.stage.palette_key)
	var runs: Array[TlcTextBlock.Run] = []
	if title != "":
		runs.append(TlcTextBlock.text_run(title, style.text_ink, false, true))
	var dialog = TlcFormDialog.create(style, runs)
	dialog.add_button(DONE, DONE_LABEL)
	dialog.add_button(CANCEL, CANCEL_LABEL)
	dialog.default_button = DONE
	dialog.cancel_button = CANCEL
	return dialog
