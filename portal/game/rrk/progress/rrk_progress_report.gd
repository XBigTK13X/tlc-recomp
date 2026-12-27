class_name RrkProgressReport
extends RefCounted

const GO_BACK_SPOT = "go_back"

var screen: RrkCampScreen = null
var site_index = 0
var banner: RrkAnimationPlayer = null
var go_back: RrkAnimationPlayer = null
var name_label: RrkTextLabel = null
var body: RrkTextBlock = null
var text = ""

func open(owner: RrkCampScreen, face: RrkTextFace, site: int) -> void:
	screen = owner
	site_index = site
	var module: RrkModule = screen.module
	var profile_name = module.session.active_profile
	var supplies = module.session.counter(site + 1)
	text = RrkPopRules.report_text(module.host.pack, module.words().progress_report(), profile_name, site, supplies)
	banner = screen.load_sheet(RrkAssets.POP_PROGRESS_BANNERS, RrkAssets.PROGRESS_PAGE_LAYER)
	var frame = int(module.words().progress_report().sites[site].banner_frame)
	banner.show_cel(frame)
	var banner_size = banner.cel_regions[frame].size
	banner.set_placed_position(Vector2i(RrkAssets.PROGRESS_NAME_CENTER_PAGE - banner_size.x / 2, RrkAssets.PROGRESS_BANNER_TOP))
	go_back = screen.load_sheet(RrkAssets.POP_PROGRESS_GO_BACK, RrkAssets.PROGRESS_PAGE_LAYER)
	go_back.set_placed_position(RrkAssets.PROGRESS_GO_BACK_POSITION)
	go_back.show_cel(0)
	name_label = RrkTextLabel.make(face, profile_name, RrkAssets.PROGRESS_NAME_INK_PAGE, Vector2i(RrkAssets.PROGRESS_NAME_CENTER_PAGE, RrkAssets.PROGRESS_NAME_TOP + RrkAssets.PROGRESS_NAME_HEIGHT / 2), TlcTextLabel.Alignment.CENTER)
	name_label.z_index = screen.layer_base + RrkAssets.PROGRESS_TEXT_LAYER
	screen.add_widget(name_label)
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, RrkAssets.PROGRESS_BODY_INK)]
	body = RrkTextBlock.make(face, runs, RrkAssets.PROGRESS_BODY_RECT.size.x, RrkAssets.PROGRESS_BODY_RECT.position)
	body.z_index = screen.layer_base + RrkAssets.PROGRESS_TEXT_LAYER
	screen.add_widget(body)
	screen.hotspots.add_rect(GO_BACK_SPOT, Rect2i(go_back.placed_position(), go_back.cel_regions[0].size))
	screen.add_button_face(GO_BACK_SPOT, go_back, 0)

func close() -> void:
	screen.hotspots.remove(GO_BACK_SPOT)
	for node in [name_label, body]:
		screen.release_widget(node)
	for player in [banner, go_back]:
		screen.players.erase(player)
		player.get_parent().remove_child(player)
		player.free()
	banner = null
	go_back = null
	name_label = null
	body = null

func print_sprites() -> Array:
	return [banner, name_label, body]
