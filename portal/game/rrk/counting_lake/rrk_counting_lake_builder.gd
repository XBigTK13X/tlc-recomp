class_name RrkCountingLakeBuilder
extends RefCounted

var screen: RrkCountingLakeScreen = null

func _init(owner_screen: RrkCountingLakeScreen) -> void:
	screen = owner_screen

func depth(layer: int) -> int:
	return RrkAssets.COUNTING_LAKE_DEPTH_BASE - layer

func sheet(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	return screen.load_sheet(sheet_key, depth(layer))

func place_at_sequence(player: RrkAnimationPlayer, sequence_name: String, cel: int) -> void:
	var placement: Dictionary = player.sequences[sequence_name].placements[0]
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	player.show_cel(cel)

func build_props() -> void:
	var practice = screen.session().practice
	screen.suspend = RrkCountingLakeSuspend.new()
	for ii in RrkAssets.COUNTING_LAKE_ITEMS.size():
		screen.items.append(sheet(RrkAssets.COUNTING_LAKE_ITEMS[ii], RrkAssets.COUNTING_LAKE_ITEM_LAYERS[ii]))
	screen.refresh_items()
	if not practice and screen.session().bonus(screen.path) > 0:
		screen.special_item = sheet(RrkAssets.COUNTING_LAKE_SPECIAL_ITEM, RrkAssets.COUNTING_LAKE_SPECIAL_ITEM_LAYER)
		screen.special_item.set_placed_position(RrkAssets.COUNTING_LAKE_SPECIAL_ITEM_POSITION)
	screen.list_player = sheet(RrkAssets.CAMP_COMMON_SUPPLY_SHEET, RrkAssets.COUNTING_LAKE_LIST_LAYER)
	place_at_sequence(screen.list_player, RrkAssets.COUNTING_LAKE_LIST_SEQUENCE, screen.level - 1)
	screen.hotspots.add_rect(screen.LIST_SPOT, Rect2i(screen.list_player.cel_origin, screen.list_player.cel_regions[screen.list_player.current_cel].size))
	var spike_icon = sheet(RrkAssets.COUNTING_LAKE_SPIKE_ICON, RrkAssets.COUNTING_LAKE_SPIKE_ICON_LAYER)
	spike_icon.play_sequence(screen.REST)
	screen.hotspots.add_rect(screen.SPIKE_SPOT, Rect2i(spike_icon.cel_origin, spike_icon.cel_regions[spike_icon.current_cel].size))
	for ii in RrkAssets.COUNTING_LAKE_BUOY_POSITIONS.size():
		var buoy = sheet(RrkAssets.COUNTING_LAKE_BUOY, RrkAssets.COUNTING_LAKE_WATER_LAYER)
		buoy.set_placed_position(RrkAssets.COUNTING_LAKE_BUOY_POSITIONS[ii])
		buoy.play_sequence("Buoy")
		screen.suspend.decor.append(buoy)
		screen.hotspots.add_rect(screen.BUOY_SPOT + str(ii), Rect2i(buoy.cel_origin, buoy.cel_regions[buoy.current_cel].size))
	for sequence_name in RrkAssets.COUNTING_LAKE_WAVELET_SEQUENCES:
		var wavelet = sheet(RrkAssets.COUNTING_LAKE_WAVELETS, RrkAssets.COUNTING_LAKE_WATER_LAYER)
		wavelet.play_sequence(sequence_name)
		screen.suspend.decor.append(wavelet)
	var wave = sheet(RrkAssets.COUNTING_LAKE_WAVE, RrkAssets.COUNTING_LAKE_WATER_LAYER)
	wave.play_sequence("Wave")
	var canoe_wave = sheet(RrkAssets.COUNTING_LAKE_CANOE_WAVE, RrkAssets.COUNTING_LAKE_CANOE_WAVE_LAYER)
	canoe_wave.play_sequence("StandStill")
	screen.suspend.decor.append_array([wave, canoe_wave])
	screen.gopher = sheet(RrkAssets.COUNTING_LAKE_GOPHER, RrkAssets.COUNTING_LAKE_GOPHER_LAYER)
	screen.gopher.visible = false
	screen.gopher.placement_entered.connect(func(sequence_name, index): screen.reward.on_gopher_placement(sequence_name, index))
	screen.splash = sheet(RrkAssets.COUNTING_LAKE_SPLASH, RrkAssets.COUNTING_LAKE_SPLASH_LAYER)
	screen.splash.visible = false
	screen.splash.placement_entered.connect(screen.on_splash_placement)
	screen.splash.sequence_finished.connect(screen.on_splash_finished)

func build_characters() -> void:
	screen.mattie_player = sheet(RrkAssets.COUNTING_LAKE_MATTIE, RrkAssets.COUNTING_LAKE_MATTIE_LAYER)
	screen.boat_player = sheet(RrkAssets.COUNTING_LAKE_BOAT, RrkAssets.COUNTING_LAKE_BOAT_LAYER)
	for player in [screen.mattie_player, screen.boat_player]:
		player.play_sequence(screen.REST)
	screen.talker = RrkCountingLakeTalker.new(screen, screen.mattie_player, screen.boat_player)
	screen.talker.on_line = screen.on_line_started

func build_hotspots() -> void:
	screen.hotspots.add_rect(screen.MATTIE_SPOT, Rect2i(screen.mattie_player.cel_origin, screen.mattie_player.cel_regions[screen.mattie_player.current_cel].size))
	screen.hotspots.add_rect(screen.BOAT_SPOT, Rect2i(screen.boat_player.cel_origin, screen.boat_player.cel_regions[screen.boat_player.current_cel].size))
	screen.hotspots.add_rect(screen.LEAVE_SPOT, RrkAssets.COUNTING_LAKE_LEAVE_REGION)
	screen.spot_cursors[screen.LEAVE_SPOT] = RrkAssets.CURSOR_ARROW_SOUTHWEST
	screen.hotspots.add_rect(screen.SUBMIT_SPOT, RrkAssets.COUNTING_LAKE_SUBMIT_REGION)
	screen.hotspots.add_rect(screen.GIGGLE_SPOT, RrkAssets.COUNTING_LAKE_GIGGLE_REGION)
	screen.hotspots.add_rect(screen.ANIMAL_SPOT, RrkAssets.COUNTING_LAKE_ANIMAL_REGION)
	screen.hotspots.add_rect(screen.THUNDER_SPOT, RrkAssets.COUNTING_LAKE_THUNDER_REGION)
	screen.hotspots.add_rect(screen.REVEILLE_SPOT, RrkAssets.COUNTING_LAKE_REVEILLE_REGION)
	screen.hotspots.add_rect(screen.ESCAPE_SPOT, Rect2i())
	screen.spot_cursors[screen.ESCAPE_SPOT] = RrkAssets.CURSOR_ARROW
	screen.hotspots.bind_key(KEY_ESCAPE, screen.ESCAPE_SPOT)
