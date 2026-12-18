class_name RrkPopRules
extends RefCounted

const ESTABLISHED_SCREENS = ["campsite", "gateway", "skill_site"]
const GATED_PRINTS = ["scrapbook", "painting", "library"]
const REPORT_SEPARATOR = "\n\n"
const NAME_PLACEHOLDER = "%s"

static func can_open(session: RrkSession, screen_name: String) -> bool:
	return session.pop_allowed and not session.practice and ESTABLISHED_SCREENS.has(screen_name)

static func toggle(session: RrkSession, toggle_name: String) -> bool:
	if toggle_name == "music":
		session.set_music_enabled(not session.music_enabled())
		return session.music_enabled()
	if toggle_name == "print":
		session.set_printing_enabled(not session.printing_enabled())
		return session.printing_enabled()
	return false

static func toggle_enabled(session: RrkSession, toggle_name: String) -> bool:
	if toggle_name == "music":
		return session.music_enabled()
	return session.printing_enabled()

static func toggle_cel(enabled: bool) -> int:
	return 0 if enabled else RrkAssets.POP_TOGGLE_OFF_OFFSET

static func toggle_clip(toggle_name: String, enabled: bool) -> int:
	if toggle_name == "music":
		return RrkAssets.POP_CLIP_MUSIC_ON if enabled else RrkAssets.POP_CLIP_MUSIC_OFF
	return RrkAssets.POP_CLIP_PRINT_ON if enabled else RrkAssets.POP_CLIP_PRINT_OFF

static func menu_mode(session: RrkSession) -> int:
	return session.last_sign_path

static func bar_cel(supplies: int) -> int:
	return clampi(supplies / RrkAssets.PROGRESS_BAR_DIVISOR, 0, RrkAssets.PROGRESS_SITE_COUNT - 1)

static func report_stage(supplies: int) -> int:
	return clampi(supplies / RrkAssets.PROGRESS_BAR_DIVISOR, 0, RrkAssets.PROGRESS_SITE_COUNT - 1)

static func report_text(pack: TlcPack, report: Dictionary, profile_name: String, site_index: int, supplies: int) -> String:
	var site: Dictionary = report.sites[site_index]
	var paragraphs = [site.introduction_text, site.level_texts[report_stage(supplies)]]
	var lines: Array = []
	for key in paragraphs:
		lines.append(pack.text(key).replace(NAME_PLACEHOLDER, profile_name))
	return REPORT_SEPARATOR.join(lines)

static func book_page(page: int, page_count: int, delta: int) -> int:
	return clampi(page + delta, 0, page_count - 1)

static func print_button_shown(session: RrkSession, kind: String) -> bool:
	return session.printing_enabled() or not GATED_PRINTS.has(kind)
