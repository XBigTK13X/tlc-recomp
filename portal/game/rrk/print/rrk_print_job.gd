class_name RrkPrintJob
extends TlcPrintJob

const SHEET_COLUMNS = 2

var other_pages: Array[Image] = []

func open(owner: RrkScreen, face: RrkTextFace, kind: String, job_page: Image, job_text: String = "") -> void:
	if is_open():
		return
	var directory = TlcPageExport.directory_for(owner.module.host.save_directory, RrkAssets.PRINT_DIRECTORY, owner.module.session.active_profile)
	open_page(owner, style_for(face), job_page, directory, RrkAssets.PRINT_IMAGE_FILES[kind], job_text, RrkAssets.PRINT_TEXT_FILES.get(kind, ""))

func open_pages(owner: RrkScreen, face: RrkTextFace, kind: String, job_pages: Array[Image], job_text: String = "") -> void:
	if is_open():
		return
	open(owner, face, kind, contact_sheet(job_pages), job_text)
	page = job_pages[0]
	image_file = numbered_file(RrkAssets.PRINT_IMAGE_FILES[kind], 1)
	other_pages = job_pages.slice(1)

func save() -> bool:
	if not is_open() or message_shown:
		return false
	var written = true
	for ii in other_pages.size():
		written = TlcPageExport.write_image(other_pages[ii], saved_directory, numbered_file(image_file, ii + 2)) and written
	if super() and not written:
		saved = false
		preview.show_message(preview.style.failed_message)
	return saved

func close() -> void:
	super()
	other_pages.clear()

static func numbered_file(file_name: String, number: int) -> String:
	return "%s_%d.%s" % [file_name.get_basename().rstrip("_0123456789"), number, file_name.get_extension()]

static func contact_sheet(sheet_pages: Array[Image]) -> Image:
	var size = sheet_pages[0].get_size()
	var row_count = ceili(float(sheet_pages.size()) / SHEET_COLUMNS)
	var sheet = Image.create(size.x * SHEET_COLUMNS, size.y * row_count, false, sheet_pages[0].get_format())
	for ii in sheet_pages.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(sheet_pages[ii], Rect2i(Vector2i.ZERO, size), Vector2i(ii % SHEET_COLUMNS, ii / SHEET_COLUMNS) * size)
	return sheet

static func style_for(face: RrkTextFace) -> TlcPrintStyle:
	var style = TlcPrintStyle.create(face)
	style.save_label = RrkAssets.PRINT_SAVE_LABEL
	style.cancel_label = RrkAssets.PRINT_CANCEL_LABEL
	style.saved_message = RrkAssets.PRINT_SAVED_MESSAGE
	style.page_rect = RrkAssets.PRINT_PREVIEW_PAGE_RECT
	style.save_rect = RrkAssets.PRINT_PREVIEW_SAVE_RECT
	style.cancel_rect = RrkAssets.PRINT_PREVIEW_CANCEL_RECT
	style.backdrop = RrkAssets.PRINT_PREVIEW_BACKDROP
	style.button = RrkAssets.PRINT_PREVIEW_BUTTON
	style.border = RrkAssets.PRINT_PREVIEW_BORDER
	return style
