class_name RrkPrintJob
extends TlcPrintJob

func open(owner: RrkScreen, face: RrkTextFace, kind: String, job_page: Image, job_text: String = "") -> void:
	if is_open():
		return
	var directory = TlcPageExport.directory_for(owner.module.host.save_directory, RrkAssets.PRINT_DIRECTORY, owner.module.session.active_profile)
	open_page(owner, style_for(face), job_page, directory, RrkAssets.PRINT_IMAGE_FILES[kind], job_text, RrkAssets.PRINT_TEXT_FILES.get(kind, ""))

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
