class_name RrkPrintJob
extends RefCounted

const WINDOWS_NEWLINE = "\r\n"

var screen: RrkScreen = null
var face: RrkTextFace = null
var preview: RrkPrintPreview = null
var kind = ""
var page: Image = null
var text = ""
var saved = false
var saved_directory = ""

func is_open() -> bool:
	return preview != null

func open(owner: RrkScreen, job_face: RrkTextFace, job_kind: String, job_page: Image, job_text: String = "") -> void:
	if is_open():
		return
	screen = owner
	face = job_face
	kind = job_kind
	page = job_page
	text = job_text
	saved = false
	preview = RrkPrintPreview.create(page, face, RrkAssets.PRINT_SAVE_LABEL, RrkAssets.PRINT_CANCEL_LABEL)
	screen.add_widget(preview)
	screen.hotspots.add_rect(RrkPrintPreview.BLOCK_SPOT, screen.full_screen())
	screen.hotspots.add_rect(RrkPrintPreview.SAVE_SPOT, RrkAssets.PRINT_PREVIEW_SAVE_RECT)
	screen.hotspots.add_rect(RrkPrintPreview.CANCEL_SPOT, RrkAssets.PRINT_PREVIEW_CANCEL_RECT)
	screen.hotspots.bind_key(KEY_ENTER, RrkPrintPreview.SAVE_SPOT)
	screen.hotspots.bind_key(KEY_ESCAPE, RrkPrintPreview.CANCEL_SPOT)

func on_hotspot(spot_name: String) -> bool:
	if not is_open():
		return false
	if spot_name == RrkPrintPreview.SAVE_SPOT:
		save()
	elif spot_name == RrkPrintPreview.CANCEL_SPOT or saved:
		close()
	return spot_name == RrkPrintPreview.SAVE_SPOT or spot_name == RrkPrintPreview.CANCEL_SPOT or spot_name == RrkPrintPreview.BLOCK_SPOT

func save() -> bool:
	if not is_open() or saved:
		return false
	var directory = TlcPageExport.directory_for(screen.module.host.save_directory, RrkAssets.PRINT_DIRECTORY, screen.module.session.active_profile)
	var written = TlcPageExport.write_image(page, directory, RrkAssets.PRINT_IMAGE_FILES[kind])
	if text != "" and RrkAssets.PRINT_TEXT_FILES.has(kind):
		written = TlcPageExport.write_text(text.replace("\n", WINDOWS_NEWLINE), directory, RrkAssets.PRINT_TEXT_FILES[kind]) and written
	saved = written
	saved_directory = directory
	TlcPageExport.open_folder(directory)
	preview.show_message(face, RrkAssets.PRINT_SAVED_MESSAGE)
	for spot_name in [RrkPrintPreview.SAVE_SPOT, RrkPrintPreview.CANCEL_SPOT]:
		screen.hotspots.remove(spot_name)
	screen.hotspots.bind_key(KEY_ENTER, RrkPrintPreview.BLOCK_SPOT)
	screen.hotspots.bind_key(KEY_ESCAPE, RrkPrintPreview.BLOCK_SPOT)
	return written

func close() -> void:
	if not is_open():
		return
	for spot_name in [RrkPrintPreview.BLOCK_SPOT, RrkPrintPreview.SAVE_SPOT, RrkPrintPreview.CANCEL_SPOT]:
		screen.hotspots.remove(spot_name)
	screen.hotspots.unbind_key(KEY_ENTER)
	screen.hotspots.unbind_key(KEY_ESCAPE)
	screen.release_widget(preview)
	preview = null
