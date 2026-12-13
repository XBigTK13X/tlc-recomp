class_name Rr3ActivityFrame
extends Node2D

const NO_PROMPT = -1

var module: Rr3Module = null
var activity: Rr3Assets.Activity = Rr3Assets.Activity.SCOOP
var digit: Rr3CelSprite = null
var tokens: Array[Rr3CelSprite] = []
var meter_pieces: Array[Rr3CelSprite] = []
var prompt_index = NO_PROMPT
var prompt_block: TlcTextBlock = null
var _prompt_nodes: Array[Node2D] = []
var _bar_sheet: TlcAnimationSheet = null

static func create(frame_module: Rr3Module, frame_activity: Rr3Assets.Activity) -> Rr3ActivityFrame:
	var frame = Rr3ActivityFrame.new()
	frame.module = frame_module
	frame.activity = frame_activity
	frame.use_parent_material = true
	frame._build()
	return frame

func set_level(level: int) -> void:
	digit.show_cel(Rr3Assets.ACTIVITY_LEVEL_DIGIT_FIRST_CEL + level)

func show_tokens(count: int) -> void:
	_free_all(tokens)
	for ii in count:
		var point = Rr3Assets.ACTIVITY_TOKEN_FIRST_POSITION + Vector2i(Rr3Assets.ACTIVITY_TOKEN_STEP * ii, 0)
		tokens.append(_cel(_bar_sheet, Rr3Assets.ACTIVITY_TOKEN_CEL, point))

func add_token(left: int) -> Rr3CelSprite:
	var point = Vector2i(left, Rr3Assets.ACTIVITY_TOKEN_FIRST_POSITION.y)
	tokens.append(_cel(_bar_sheet, Rr3Assets.ACTIVITY_TOKEN_CEL, point))
	return tokens.back()

func show_meter(count: int) -> void:
	_clear_prompt()
	_free_all(meter_pieces)
	var sheet = module.host.pack.sheet(Rr3Assets.ACTIVITY_METER_PIECES[activity])
	for ii in mini(count, Rr3Assets.ACTIVITY_METER_RECTS.size()):
		meter_pieces.append(_cel(sheet, ii, Rr3Assets.ACTIVITY_METER_RECTS[ii].position))

func show_prompt(index: int) -> void:
	_clear_prompt()
	_free_all(meter_pieces)
	prompt_index = index
	var box = Rr3Assets.ACTIVITY_PROMPT_RECT
	var fill = TlcInkRect.create(box, Rr3Assets.ACTIVITY_PROMPT_FILL_INK, true)
	add_child(fill)
	var icon = _cel(_bar_sheet, Rr3Assets.ACTIVITY_PROMPT_ICON_CEL, Rr3Assets.ACTIVITY_PROMPT_ICON_POSITION)
	var text = module.text_record(Rr3Assets.ACTIVITY_PROMPTS_TEXT, index)
	var runs = Rr3TextRuns.build(text.replace("\r\n", "\n").replace("\r", "\n").strip_edges(), [], Rr3Assets.ACTIVITY_PROMPT_INK)
	prompt_block = TlcTextBlock.create(module.host.pack.font(Rr3Assets.FONT), runs, box.size.x, box.position)
	prompt_block.place(box.position + Vector2i(0, (box.size.y - prompt_block.text_size().y) / 2))
	add_child(prompt_block)
	_prompt_nodes = [fill, icon, prompt_block]

func _build() -> void:
	for box in Rr3Assets.ACTIVITY_FRAME_FILL_RECTS:
		add_child(TlcInkRect.create(box, Rr3Assets.ACTIVITY_FRAME_FILL_INK, true))
	_bar_sheet = module.host.pack.sheet(Rr3Assets.ACTIVITY_BAR)
	_cel(_bar_sheet, 0, Rr3Assets.ACTIVITY_BAR_POSITION)
	digit = _cel(_bar_sheet, Rr3Assets.ACTIVITY_LEVEL_DIGIT_FIRST_CEL, Rr3Assets.ACTIVITY_LEVEL_DIGIT_POSITION)

func _cel(sheet: TlcAnimationSheet, cel_index: int, point: Vector2i) -> Rr3CelSprite:
	var sprite = Rr3CelSprite.create(sheet, cel_index, point)
	add_child(sprite)
	return sprite

func _clear_prompt() -> void:
	prompt_index = NO_PROMPT
	prompt_block = null
	_free_all(_prompt_nodes)

func _free_all(nodes: Array) -> void:
	for node in nodes:
		remove_child(node)
		node.free()
	nodes.clear()
