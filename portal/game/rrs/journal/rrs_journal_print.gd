class_name RrsJournalPrint
extends TlcShellScreen

var job = TlcPrintJob.new()
var module: RrsModule = null
var page: Image = null
var story_text = ""
var image_file = ""
var text_file = ""

static func create(game_module: RrsModule, page_image: Image, text: String, page_file: String = RrsAssets.JOURNAL_PRINT_IMAGE_FILE, story_file: String = RrsAssets.JOURNAL_PRINT_TEXT_FILE) -> RrsJournalPrint:
	var overlay = RrsJournalPrint.new()
	overlay.module = game_module
	overlay.page = page_image
	overlay.story_text = text
	overlay.image_file = page_file
	overlay.text_file = story_file
	overlay.freezes_screens_below = true
	return overlay

func enter() -> void:
	var directory = TlcPageExport.directory_for(module.host.save_directory, RrsAssets.PRINT_DIRECTORY, module.session.active_profile)
	var style = TlcPrintStyle.create(module.host.pack.font(RrsAssets.JOURNAL_TEXT_FONT))
	job.open_page(self, style, page, directory, image_file, story_text, text_file)

func exit() -> void:
	job.close()

func on_hotspot(spot_name: String) -> void:
	job.on_hotspot(spot_name)
	if not job.is_open():
		module.close_overlay()
