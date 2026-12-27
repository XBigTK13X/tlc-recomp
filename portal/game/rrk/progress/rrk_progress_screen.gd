class_name RrkProgressScreen
extends RrkCampScreen

const SITE_PREFIX = "site_"
const PRINT_SPOT = "print"
const CHART_SPOT = "chart"
const BACK_SPOT = "back"
const DONE_SPOT = "done"
const VIEW_HUB = "hub"
const VIEW_REPORT = "report"
const VIEW_CHART = "chart"
const CAMPSITE_SCREEN = "campsite"

var view = VIEW_HUB
var face: RrkTextFace = null
var site_buttons: Array = []
var bars: Array = []
var small_buttons: Dictionary = {}
var done_button: RrkAnimationPlayer = null
var name_label: RrkTextLabel = null
var report: RrkProgressReport = null
var print_job: RrkPrintJob = null
var current_site = -1

static func site_spot(site: int) -> String:
	return SITE_PREFIX + str(site)

func enter() -> void:
	pool = module.host.use_sound_pool()
	face = RrkTextFace.create(module.host.pack.font_file(RrkAssets.SIGN_IN_FONT), RrkAssets.PROGRESS_TEXT_FONT_SIZE)
	print_job = RrkPrintJob.new()
	report = RrkProgressReport.new()
	_build_hub()
	_show_view(VIEW_HUB)

func exit() -> void:
	if print_job != null and print_job.is_open():
		print_job.close()
	free_players()
	site_buttons.clear()
	bars.clear()
	small_buttons.clear()
	done_button = null
	name_label = null

func on_hotspot(spot_name: String) -> void:
	if print_job.on_hotspot(spot_name):
		return
	if spot_name.begins_with(SITE_PREFIX):
		open_site(int(spot_name.trim_prefix(SITE_PREFIX)))
	elif spot_name == CHART_SPOT:
		open_chart()
	elif spot_name == PRINT_SPOT:
		begin_print()
	elif spot_name == BACK_SPOT:
		leave()
	elif spot_name == DONE_SPOT or spot_name == RrkProgressReport.GO_BACK_SPOT:
		show_hub()

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		handle_back()

func handle_back() -> void:
	if print_job.is_open():
		print_job.close()
	elif view == VIEW_HUB:
		leave()
	else:
		show_hub()

func leave() -> void:
	module.replace_screen(CAMPSITE_SCREEN, RrkAssets.CampsiteMode.SIGN_IN)

func open_site(site: int) -> void:
	if view != VIEW_HUB or site < 0 or site >= RrkAssets.PROGRESS_SITE_COUNT:
		return
	current_site = site
	report.open(self, face, site)
	_show_view(VIEW_REPORT)

func open_chart() -> void:
	if view == VIEW_HUB:
		_show_view(VIEW_CHART)

func show_hub() -> void:
	if view == VIEW_REPORT:
		report.close()
	current_site = -1
	_show_view(VIEW_HUB)

func bar_cels() -> Array:
	var cels: Array = []
	for bar in bars:
		cels.append(bar.current_cel)
	return cels

func begin_print() -> void:
	if view == VIEW_CHART or print_job.is_open():
		return
	var pack = module.host.pack
	var title = module.words().ui_string(RrkAssets.UI_PROGRESS_PRINT_TITLE)
	var subtitle = module.words().ui_string(RrkAssets.PRINT_SUBTITLE_STRING)
	if view == VIEW_HUB:
		var sprites: Array = site_buttons + bars + [name_label]
		var hub_page = RrkPrintPage.compose(pack, face, RrkAssets.POP_PROGRESS_PALETTE, RrkAssets.POP_PROGRESS_BACKGROUND, RrkAssets.PRINT_HUB_RECT, sprites, title, subtitle)
		print_job.open(self, face, "hub", hub_page)
	else:
		var report_page = RrkPrintPage.compose(pack, face, RrkAssets.POP_PROGRESS_SKILLS_PALETTE, RrkAssets.POP_PROGRESS_SKILLS_BACKGROUND, RrkAssets.PRINT_PAGE_RECT, report.print_sprites(), title, subtitle)
		print_job.open(self, face, "report", report_page, report.text)

func _build_hub() -> void:
	var module_session = module.session
	for site in RrkAssets.PROGRESS_SITE_COUNT:
		var button = load_sheet(RrkAssets.POP_PROGRESS_BUTTONS, RrkAssets.PROGRESS_HUB_LAYER)
		button.set_placed_position(RrkAssets.PROGRESS_SITE_BUTTON_POSITIONS[site])
		button.show_cel(site * 2)
		site_buttons.append(button)
		var bar = load_sheet(RrkAssets.POP_PROGRESS_BAR, RrkAssets.PROGRESS_HUB_LAYER)
		bar.set_placed_position(RrkAssets.PROGRESS_BAR_POSITIONS[site])
		bar.show_cel(RrkPopRules.bar_cel(module_session.counter(site + 1)))
		bars.append(bar)
		_add_rect(site_spot(site), button, site * 2)
	for button_name in RrkAssets.PROGRESS_SMALL_BUTTON_POSITIONS:
		var small = load_sheet(RrkAssets.POP_PROGRESS_BUTTONS, RrkAssets.PROGRESS_HUB_LAYER)
		small.set_placed_position(RrkAssets.PROGRESS_SMALL_BUTTON_POSITIONS[button_name])
		small.show_cel(RrkAssets.PROGRESS_SMALL_BUTTON_CELS[button_name])
		small_buttons[button_name] = small
		_add_rect(button_name, small, RrkAssets.PROGRESS_SMALL_BUTTON_CELS[button_name])
	done_button = load_sheet(RrkAssets.POP_PROGRESS_DONE, RrkAssets.PROGRESS_PAGE_LAYER)
	done_button.set_placed_position(RrkAssets.PROGRESS_DONE_POSITION)
	done_button.show_cel(0)
	_add_rect(DONE_SPOT, done_button, 0)
	var point = Vector2i(RrkAssets.PROGRESS_NAME_CENTER_HUB, RrkAssets.PROGRESS_NAME_TOP + RrkAssets.PROGRESS_NAME_HEIGHT / 2)
	name_label = RrkTextLabel.make(face, module_session.active_profile, RrkAssets.PROGRESS_NAME_INK_HUB, point, TlcTextLabel.Alignment.CENTER)
	name_label.z_index = layer_base + RrkAssets.PROGRESS_TEXT_LAYER
	add_widget(name_label)

func _add_rect(spot_name: String, player: RrkAnimationPlayer, cel: int) -> void:
	hotspots.add_rect(spot_name, Rect2i(player.placed_position(), player.cel_regions[cel].size))
	add_button_face(spot_name, player, cel)

func _show_view(new_view: String) -> void:
	view = new_view
	var hub = view == VIEW_HUB
	for button in site_buttons + bars + small_buttons.values():
		button.visible = hub
	name_label.visible = hub
	for site in RrkAssets.PROGRESS_SITE_COUNT:
		hotspots.set_enabled(site_spot(site), hub)
	for button_name in small_buttons:
		hotspots.set_enabled(button_name, hub)
	var print_button: RrkAnimationPlayer = small_buttons[PRINT_SPOT]
	print_button.visible = view != VIEW_CHART
	print_button.set_placed_position(RrkAssets.PROGRESS_REPORT_PRINT_POSITION if view == VIEW_REPORT else RrkAssets.PROGRESS_SMALL_BUTTON_POSITIONS[PRINT_SPOT])
	hotspots.set_rect(PRINT_SPOT, Rect2i(print_button.placed_position(), print_button.cel_regions[RrkAssets.PROGRESS_SMALL_BUTTON_CELS[PRINT_SPOT]].size))
	hotspots.set_enabled(PRINT_SPOT, view != VIEW_CHART)
	done_button.visible = not hub
	hotspots.set_enabled(DONE_SPOT, not hub)
	if hub:
		show_scene(RrkAssets.POP_PROGRESS_PALETTE, RrkAssets.POP_PROGRESS_BACKGROUND)
	elif view == VIEW_REPORT:
		show_scene(RrkAssets.POP_PROGRESS_SKILLS_PALETTE, RrkAssets.POP_PROGRESS_SKILLS_BACKGROUND)
	else:
		show_scene(RrkAssets.POP_PROGRESS_CHART_PALETTE, RrkAssets.POP_PROGRESS_CHART_BACKGROUND)
