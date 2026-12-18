class_name TlcPageExport
extends RefCounted

const HEADLESS_DISPLAY = "headless"
const DESKTOP_SYSTEM = "Linux"

static func directory_for(save_directory: String, folder_name: String, profile_name: String) -> String:
	return save_directory.path_join(folder_name).path_join(profile_name.validate_filename())

static func write_image(page: Image, directory: String, file_name: String) -> bool:
	DirAccess.make_dir_recursive_absolute(directory)
	return page.save_png(directory.path_join(file_name)) == OK

static func write_text(text: String, directory: String, file_name: String) -> bool:
	DirAccess.make_dir_recursive_absolute(directory)
	var file = FileAccess.open(directory.path_join(file_name), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true

static func open_folder(directory: String) -> void:
	if OS.get_name() == DESKTOP_SYSTEM and DisplayServer.get_name() != HEADLESS_DISPLAY:
		OS.shell_open(ProjectSettings.globalize_path(directory))
