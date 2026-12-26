class_name RrsJournalPrint
extends TlcShellScreen

var job = TlcPrintJob.new()
var module: RrsModule = null
var page: Image = null
var story_text = ""

static func create(game_module: RrsModule, page_image: Image, text: String) -> RrsJournalPrint:
	var overlay = RrsJournalPrint.new()
	overlay.module = game_module
	overlay.page = page_image
	overlay.story_text = text
	overlay.freezes_screens_below = true
	return overlay

func enter() -> void:
	var directory = TlcPageExport.directory_for(module.host.save_directory, RrsAssets.PRINT_DIRECTORY, module.session.active_profile)
	var style = TlcPrintStyle.create(module.host.pack.font(RrsAssets.JOURNAL_TEXT_FONT))
	job.open_page(self, style, page, directory, RrsAssets.JOURNAL_PRINT_IMAGE_FILE, story_text, RrsAssets.JOURNAL_PRINT_TEXT_FILE)

func exit() -> void:
	job.close()

func on_hotspot(spot_name: String) -> void:
	job.on_hotspot(spot_name)
	if not job.is_open():
		module.close_overlay()
