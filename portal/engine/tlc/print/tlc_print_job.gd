class_name TlcPrintJob
extends RefCounted

const WINDOWS_NEWLINE = "\r\n"

var screen: TlcShellScreen = null
var preview: TlcPrintPreview = null
var page: Image = null
var image_file = ""
var text = ""
var text_file = ""
var saved = false
var saved_directory = ""
var message_shown = false

func is_open() -> bool:
	return preview != null

func open_page(owner: TlcShellScreen, style: TlcPrintStyle, job_page: Image, directory: String, page_file: String, job_text: String = "", job_text_file: String = "") -> void:
	if is_open():
		return
	screen = owner
	page = job_page
	saved_directory = directory
	image_file = page_file
	text = job_text
	text_file = job_text_file
	saved = false
	message_shown = false
	preview = TlcPrintPreview.create(page, style, screen.stage.native_size)
	screen.add_widget(preview)
	screen.hotspots.add_rect(TlcPrintPreview.BLOCK_SPOT, screen.full_screen())
	screen.hotspots.add_rect(TlcPrintPreview.SAVE_SPOT, style.save_rect)
	screen.hotspots.add_rect(TlcPrintPreview.CANCEL_SPOT, style.cancel_rect)
	screen.hotspots.bind_key(KEY_ENTER, TlcPrintPreview.SAVE_SPOT)
	screen.hotspots.bind_key(KEY_ESCAPE, TlcPrintPreview.CANCEL_SPOT)

func on_hotspot(spot_name: String) -> bool:
	if not is_open():
		return false
	if spot_name == TlcPrintPreview.SAVE_SPOT:
		save()
	elif spot_name == TlcPrintPreview.CANCEL_SPOT or message_shown:
		close()
	return spot_name == TlcPrintPreview.SAVE_SPOT or spot_name == TlcPrintPreview.CANCEL_SPOT or spot_name == TlcPrintPreview.BLOCK_SPOT

func save() -> bool:
	if not is_open() or message_shown:
		return false
	var written = TlcPageExport.write_image(page, saved_directory, image_file)
	if text != "" and text_file != "":
		written = TlcPageExport.write_text(text.replace("\n", WINDOWS_NEWLINE), saved_directory, text_file) and written
	saved = written
	message_shown = true
	if written:
		TlcPageExport.open_folder(saved_directory)
	preview.show_message(preview.style.saved_message if written else preview.style.failed_message)
	for spot_name in [TlcPrintPreview.SAVE_SPOT, TlcPrintPreview.CANCEL_SPOT]:
		screen.hotspots.remove(spot_name)
	screen.hotspots.bind_key(KEY_ENTER, TlcPrintPreview.BLOCK_SPOT)
	screen.hotspots.bind_key(KEY_ESCAPE, TlcPrintPreview.BLOCK_SPOT)
	return written

func close() -> void:
	if not is_open():
		return
	for spot_name in [TlcPrintPreview.BLOCK_SPOT, TlcPrintPreview.SAVE_SPOT, TlcPrintPreview.CANCEL_SPOT]:
		screen.hotspots.remove(spot_name)
	screen.hotspots.unbind_key(KEY_ENTER)
	screen.hotspots.unbind_key(KEY_ESCAPE)
	screen.release_widget(preview)
	preview = null
