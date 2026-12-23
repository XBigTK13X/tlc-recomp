class_name RrfCoinCounterTill
extends RefCounted

const State = RrfCoinCounterScreen.State
const FIELD_COIN_SOUNDS = "coin_sounds"

var pending_check = false
var _screen: RrfCoinCounterScreen = null
var _coin_sounds: Array = []
var _bought_count = 0

static func create(screen: RrfCoinCounterScreen, table: Dictionary) -> RrfCoinCounterTill:
	var till = RrfCoinCounterTill.new()
	till._screen = screen
	till._coin_sounds = table[FIELD_COIN_SOUNDS]
	return till

func pay() -> void:
	var kind = _screen.rules.pay()
	if kind == RrfCoinCounterRules.NOTHING:
		return
	_screen.play_effect(str(int(_coin_sounds[kind])))
	_screen.hand.drop_carried()
	_screen.module.cursors.show_cursor()
	pending_check = true
	_screen.talk.add_coin(kind)
	_screen.talk.add_step(check)
	_screen.talk.start()

func check() -> void:
	pending_check = false
	var rules = _screen.rules
	var stand = rules.chosen()
	if stand == RrfCoinCounterRules.NOTHING or (_screen.state != State.PAYING and _screen.state != State.TALKING_PAYING):
		return
	_screen.tags.show_paid(rules.paid())
	match rules.check():
		RrfCoinCounterRules.Verdict.RIGHT:
			_sell(stand)
		RrfCoinCounterRules.Verdict.TOO_MUCH:
			_refund()

func return_coins() -> void:
	if _screen.rules.carried() != RrfCoinCounterRules.NOTHING:
		return
	_flush_check()
	if _screen.state != State.PAYING:
		return
	_screen.talk.clear()
	_start_hand_down()
	_screen.play_effect(RrfAssets.COIN_COUNTER_CUP_SOUND)
	_play_coins_back(_screen.rules.return_coins())
	_screen.board.press_cup()
	_lower_hand(_give_again)
	_screen.talk.start()

func _sell(stand: int) -> void:
	_start_hand_down()
	_screen.board.light(RrfCoinCounterRules.NOTHING)
	_screen.board.sell(stand)
	_screen.tags.show_choosing()
	_screen.play_effect(RrfAssets.COIN_COUNTER_BOUGHT_SOUNDS[_bought_count % RrfAssets.COIN_COUNTER_BOUGHT_SOUNDS.size()])
	_bought_count += 1
	_screen.talk.say(_screen.speeches.praise())
	_lower_hand(_screen.finish_sale)

func _refund() -> void:
	_start_hand_down()
	_play_coins_back(_screen.rules.paid_coins())
	_screen.talk.say(_screen.speeches.too_much(_screen.rules.change()))
	_lower_hand(_give_again)

func _start_hand_down() -> void:
	_screen.state = State.HAND_DOWN
	if _screen.hand.put_back():
		_screen.module.cursors.show_cursor()
	_screen.refresh_cursor()

func _lower_hand(done: Callable) -> void:
	_screen.talk.add_step(_screen.tags.show_paid.bind(0))
	_screen.talk.add_action(_screen.hand.lower())
	_screen.talk.add_step(done)

func _give_again() -> void:
	_screen.state = State.GIVING_AGAIN
	_screen.talk.rest_pose()
	_screen.talk.add_action(_screen.hand.rise())
	_screen.talk.add_step(_screen.start_paying)

func _play_coins_back(count: int) -> void:
	if count == 1:
		_screen.play_effect(RrfAssets.COIN_COUNTER_ONE_COIN_SOUND)
	elif count > 1:
		_screen.play_effect(RrfAssets.COIN_COUNTER_COINS_SOUND)

func _flush_check() -> void:
	if not pending_check:
		return
	_screen.talk.clear()
	check()
	_screen.talk.start()
