class_name RrkCountingLakeBoard
extends RefCounted

const SPOT_PREFIX = "piece_"
const BUBBLE_SEQUENCE = "Bubble"
const TOTAL_BOAT_SLOT = 2

var screen: RrkCampScreen = null
var card_round: RrkCountingLakeRound = null
var layout: RrkCountingLakeLayout = null
var entries: Array = []
var extras: Array = []
var outlines: Array = []
var demo_entries: Array = []
var random = RandomNumberGenerator.new()
var _bob_elapsed = 0
var _suspended: Dictionary = {}

static func spot(index: int) -> String:
	return SPOT_PREFIX + str(index)

static func piece_sheet(round_data: RrkCountingLakeRound, piece: RrkCountingLakePiece) -> String:
	if round_data.level == 3:
		return RrkAssets.COUNTING_LAKE_COMBS[piece.size]
	return RrkAssets.COUNTING_LAKE_PIECES[piece.kind][piece.sheet_variant - 1]

static func ring_sheet(round_data: RrkCountingLakeRound, piece: RrkCountingLakePiece) -> String:
	if round_data.level != 3 and piece.sheet_variant > 1:
		return RrkAssets.COUNTING_LAKE_VARIANT_RINGS[piece.kind][piece.sheet_variant - 2]
	return RrkAssets.COUNTING_LAKE_RINGS

static func ring_cel(round_data: RrkCountingLakeRound, piece: RrkCountingLakePiece) -> int:
	if round_data.level == 3 and piece.size >= 4 and piece.size <= 9:
		return piece.size - 2
	return piece.size - 1

static func ring_offset(round_data: RrkCountingLakeRound, piece: RrkCountingLakePiece) -> Vector2i:
	if round_data.level == 3:
		return RrkAssets.COUNTING_LAKE_PAIR_RING_OFFSET if piece.size == 2 else RrkAssets.COUNTING_LAKE_COMB_RING_OFFSET
	if piece.sheet_variant > 1:
		return RrkAssets.COUNTING_LAKE_VARIANT_RING_OFFSETS[piece.kind]
	return RrkAssets.COUNTING_LAKE_RING_OFFSETS[piece.kind]

static func bob_offset(steps: int, step_index: int) -> int:
	return int(RrkAssets.COUNTING_LAKE_BOB_AMPLITUDE * sin(step_index * PI / (steps / 2.0)))

func _init(owner_screen: RrkCampScreen) -> void:
	screen = owner_screen
	random.randomize()

func deal(round_data: RrkCountingLakeRound, round_layout: RrkCountingLakeLayout) -> void:
	clear()
	card_round = round_data
	layout = round_layout
	for index in round_data.pieces.size():
		var entry = _create_entry(round_data.pieces[index], RrkAssets.COUNTING_LAKE_PIECE_FIRST_LAYER + index, index)
		entries.append(entry)
		screen.hotspots.add_rect(spot(index), Rect2i())
		_hide(entry)
		_bubble(slot_origin(round_data.pieces[index]), _show_entry.bind(index))

func clear() -> void:
	for index in entries.size():
		if screen.hotspots.has_spot(spot(index)):
			screen.hotspots.remove(spot(index))
	for entry in entries + extras + demo_entries:
		screen.free_player(entry.sprite)
		screen.free_player(entry.ring)
	entries.clear()
	extras.clear()
	demo_entries.clear()
	_suspended.clear()
	clear_outlines()

func show_demo(pieces: Array) -> void:
	clear_demo()
	for index in pieces.size():
		var piece: RrkCountingLakePiece = pieces[index]
		var entry = _create_entry(piece, RrkAssets.COUNTING_LAKE_PIECE_FIRST_LAYER + entries.size() + index, -1)
		entry.step = 0
		demo_entries.append(entry)
		_place(entry)

func clear_demo() -> void:
	clear_outlines()
	for entry in demo_entries:
		screen.free_player(entry.sprite)
		screen.free_player(entry.ring)
	demo_entries.clear()

func mark_demo(piece_index: int, outlined: bool) -> void:
	clear_outlines()
	if outlined and piece_index >= 0 and piece_index < demo_entries.size():
		outline(demo_entries[piece_index])

func set_suspended(suspended: bool) -> void:
	if suspended:
		for entry in entries + extras + demo_entries:
			for player in [entry.sprite, entry.ring]:
				_suspended[player] = player.visible
				player.visible = false
		clear_outlines()
		return
	for player in _suspended:
		if is_instance_valid(player):
			player.visible = _suspended[player]
	_suspended.clear()

func slot_origin(piece: RrkCountingLakePiece) -> Vector2i:
	if piece.boat_slot >= layout.boat.size() and piece.boat_slot >= 0:
		return RrkCountingLakeRules.GROUP_BOAT[piece.boat_slot]
	if piece.boat_slot >= 0:
		return layout.boat[piece.boat_slot]
	return layout.water[piece.water_slot]

func move(index: int) -> bool:
	var piece: RrkCountingLakePiece = entries[index].piece
	var before = slot_origin(piece)
	var moved = screen.rules.move(card_round, piece)
	if not moved:
		return false
	_bubble(before, Callable())
	_place(entries[index])
	return true

func return_all() -> void:
	for entry in entries:
		if entry.piece.boat_slot >= 0:
			_bubble(slot_origin(entry.piece), Callable())
	screen.rules.clear_boat(card_round)
	for entry in entries:
		_place(entry)

func boat_entry(piece: RrkCountingLakePiece) -> Dictionary:
	for entry in entries:
		if entry.piece == piece:
			return entry
	return {}

func piece_rect(entry: Dictionary) -> Rect2i:
	var sprite: RrkAnimationPlayer = entry.sprite
	return Rect2i(sprite.cel_origin, sprite.cel_regions[sprite.current_cel].size)

func outline(entry: Dictionary) -> void:
	var shape = TlcInkRect.create(piece_rect(entry), RrkAssets.COUNTING_LAKE_OUTLINE_INK, false)
	shape.z_index = screen.layer_base + RrkAssets.COUNTING_LAKE_DEPTH_BASE - RrkAssets.COUNTING_LAKE_OUTLINE_LAYER
	screen.stage.actor_layer.add_child(shape)
	outlines.append(shape)

func clear_outlines() -> void:
	for shape in outlines:
		if is_instance_valid(shape):
			shape.get_parent().remove_child(shape)
			shape.free()
	outlines.clear()

func add_total(total: int) -> void:
	var piece = RrkCountingLakePiece.new()
	piece.kind = card_round.kind
	piece.size = total
	piece.cel = total - 1
	piece.boat_slot = TOTAL_BOAT_SLOT
	var entry = _create_entry(piece, RrkAssets.COUNTING_LAKE_PIECE_FIRST_LAYER + entries.size() + extras.size(), -1)
	extras.append(entry)
	_hide(entry)
	_bubble(RrkCountingLakeRules.GROUP_BOAT[TOTAL_BOAT_SLOT], _show_extra.bind(entry))

func hide_boat() -> void:
	clear_outlines()
	for entry in entries + extras:
		if entry.piece.boat_slot >= 0:
			_hide(entry)
			if entry.index >= 0:
				screen.hotspots.set_enabled(spot(entry.index), false)

func visible_in_boat() -> int:
	var count = 0
	for entry in entries:
		if entry.piece.boat_slot >= 0 and entry.sprite.visible:
			count += 1
	return count

func on_tick() -> void:
	_bob_elapsed += TlcSequence.MILLISECONDS_PER_TICK
	if _bob_elapsed < RrkAssets.COUNTING_LAKE_BOB_MILLISECONDS:
		return
	_bob_elapsed = 0
	for entry in entries:
		if entry.sprite.visible:
			entry.step = (entry.step + 1) % entry.steps
			_place(entry)

func _create_entry(piece: RrkCountingLakePiece, layer: int, index: int) -> Dictionary:
	var depth = RrkAssets.COUNTING_LAKE_DEPTH_BASE - layer
	var ring = screen.load_sheet(ring_sheet(card_round, piece), depth)
	var sprite = screen.load_sheet(piece_sheet(card_round, piece), depth)
	var cel = piece.cel if piece.cel < sprite.cel_regions.size() else 0
	sprite.show_cel(cel)
	ring.show_cel(mini(ring_cel(card_round, piece), ring.cel_regions.size() - 1))
	var steps = RrkAssets.COUNTING_LAKE_BOB_STEPS[random.randi_range(0, 1)]
	return {"piece": piece, "sprite": sprite, "ring": ring, "steps": steps, "step": 0, "index": index}

func _place(entry: Dictionary) -> void:
	var piece: RrkCountingLakePiece = entry.piece
	var origin = slot_origin(piece) + Vector2i(0, bob_offset(entry.steps, entry.step))
	entry.sprite.set_placed_position(origin)
	entry.ring.set_placed_position(origin + ring_offset(card_round, piece))
	var index: int = entry.index
	if index >= 0:
		var rect = piece_rect(entry).merge(Rect2i(entry.ring.cel_origin, entry.ring.cel_regions[entry.ring.current_cel].size))
		screen.hotspots.set_rect(spot(index), rect)
		screen.hotspots.set_enabled(spot(index), true)

func _hide(entry: Dictionary) -> void:
	entry.sprite.visible = false
	entry.ring.visible = false

func _show_entry(index: int) -> void:
	if index >= entries.size():
		return
	var entry: Dictionary = entries[index]
	entry.sprite.visible = true
	entry.ring.visible = true
	_place(entry)

func _show_extra(entry: Dictionary) -> void:
	if not extras.has(entry):
		return
	entry.sprite.visible = true
	entry.ring.visible = true
	_place(entry)

func _bubble(origin: Vector2i, done: Callable) -> void:
	var bubble = screen.load_sheet(RrkAssets.COUNTING_LAKE_BUBBLE, RrkAssets.COUNTING_LAKE_DEPTH_BASE - RrkAssets.COUNTING_LAKE_BUBBLE_LAYER)
	bubble.set_placed_position(origin)
	bubble.sequence_finished.connect(_on_bubble_finished.bind(bubble, done))
	bubble.play_sequence(BUBBLE_SEQUENCE)

func _on_bubble_finished(_sequence_name: String, bubble: RrkAnimationPlayer, done: Callable) -> void:
	screen.free_player(bubble)
	if done.is_valid():
		done.call()
