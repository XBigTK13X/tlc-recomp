extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfCoinCounterScreen.State

const SAVE_DIRECTORY = "user://test_rrf_coin_counter/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "coin_counter"
const SEED = 41
const TICK_LIMIT = 800
const CHANGE_TICKS = 3
const HAND_TICKS = 11
const NOTHING = RrfCoinCounterRules.NOTHING

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfCoinCounterScreen:
		return module.flow.base_screen() as RrfCoinCounterScreen

	func state() -> RrfCoinCounterScreen.State:
		return screen().state

	func rules() -> RrfCoinCounterRules:
		return screen().rules

	func board() -> RrfCoinCounterBoard:
		return screen().board

	func tags() -> RrfCoinCounterTags:
		return screen().tags

	func hand() -> RrfCoinCounterHand:
		return screen().hand

	func requested() -> Array[String]:
		return screen().talk.requested

	func enter() -> void:
		module.replace_screen(SCREEN_NAME)
		step(CHANGE_TICKS)
		key(KEY_SPACE)

	func speak_until(condition: Callable) -> bool:
		for ii in TICK_LIMIT:
			if condition.call():
				return true
			finish_voices()
			step()
		return false

	func wait_for(wanted: RrfCoinCounterScreen.State) -> bool:
		return speak_until(func(): return state() == wanted)

	func key(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func point_of(spot: String) -> Vector2:
		return Vector2(screen().hotspots.spot_rect(spot).get_center())

	func click_spot(spot: String) -> void:
		click(point_of(spot))

	func choose(stand: int) -> bool:
		click_spot("stand_%d" % stand)
		return wait_for(State.PAYING)

	func click_coin(kind: int) -> void:
		var top_coin = hand().coin_position(kind, rules().coins(kind) - 1)
		click(Vector2(top_coin + Vector2i(2, 2)))

	func kinds_held() -> Array:
		return range(4).filter(func(kind): return rules().coins(kind) > 0)

	func set_price(stand: int, price: int) -> void:
		rules()._prices[stand][rules()._shown[stand]] = price
		tags().show_choosing()

	func total() -> int:
		return range(4).reduce(func(sum, kind): return sum + rules().coins(kind), 0)

	func coins_for(amount: int) -> Array[int]:
		var values: Array = screen().words().table(RrfAssets.TABLE_COIN_COUNTER).values
		var best: Array = [[]]
		best.resize(amount + 1)
		for kind in values.size():
			for ii in rules().coins(kind):
				for sum in range(amount, int(values[kind]) - 1, -1):
					var before = best[sum - int(values[kind])]
					if best[sum] == null and before != null:
						best[sum] = before + [kind]
		var kinds: Array[int] = []
		if best[amount] != null:
			kinds.assign(best[amount])
		return kinds

	func pay_coin(kind: int) -> void:
		click_coin(kind)
		click_spot("slot")

	func pay_exactly() -> void:
		for kind in coins_for(rules().price(rules().chosen())):
			pay_coin(kind)
			step(2)

	func buy(stand: int) -> bool:
		if not choose(stand):
			return false
		pay_exactly()
		return wait_for(State.CHOOSING)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_layout", "_test_tags", "_test_arrow", "_test_choosing", "_test_hand", "_test_carrying", "_test_paying",
		"_test_right", "_test_worn", "_test_too_much", "_test_cup", "_test_refused_and_cut", "_test_check_edges",
		"_test_cursors", "_test_exits", "_test_round",
	]:
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.module.session.mark_hour_shown(12)
	harness.enter()
	return harness

func _test_layout(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var board = harness.board()
	var base = screen.layer_base
	runner.assert_true(screen.stage.palette_key == RrfAssets.COIN_COUNTER_PALETTE and screen.stage.background_key == RrfAssets.COIN_COUNTER_BACKGROUND, "palette and picture")
	runner.assert_true(harness.state() == State.CHOOSING, "choosing at entry")
	runner.assert_true(board.door.layer == base + 1 and board.rim.layer == base + 6 and board.cup.layer == base + 4 and screen.talk.machine.part_actors[0].layer >= base + 2, "layers")
	runner.assert_true(board.things.all(func(actor): return actor.is_active() and actor.layer == base + 3), "four things")
	runner.assert_true(board.arrow_frames == [0, 0, 0, 0], "green arrows")
	runner.assert_true(not harness.hand().hand_actor.is_active() and harness.hand().coin_actors.is_empty(), "no hand or coins")
	runner.assert_true(not board.lit_actor.is_active() and board.worn.all(func(actor): return not actor.is_active()), "no lit frame or worn things")

func _test_tags(runner: Node, harness: Harness) -> void:
	var tags = harness.tags()
	for stand in 4:
		runner.assert_true(tags.price_frames[stand] == 1 and tags.price_amounts[stand] == harness.rules().price(stand), "price %d with rim" % stand)
	runner.assert_true(tags.paid_amount == -1 and tags.paid_glyphs.is_empty(), "paid tag blank")
	runner.assert_true(RrfCoinCounterTags.glyph_frames(7) == [7, 11] and RrfCoinCounterTags.glyph_frames(42) == [4, 2, 11], "cents")
	runner.assert_true(RrfCoinCounterTags.glyph_frames(100) == [10, 1, 12, 0, 0], "dollars")
	tags.show_paid(25)
	var rect = tags.tag_rect(tags.paid_tag)
	var glyphs: Array = tags.paid_glyphs.map(func(actor): return tags.glyph_rect(actor))
	var total = glyphs.reduce(func(sum, glyph): return sum + glyph.size.x + 1, 0)
	runner.assert_true(rect == Rect2i(38, 210, 71, 26) and glyphs[0].position.x == rect.position.x + (rect.size.x - total) / 2, "left of the line")
	runner.assert_true(glyphs[1].position.x == glyphs[0].end.x + 1 and glyphs.all(func(glyph): return glyph.end.y == glyphs[0].end.y), "advance and base line")
	runner.assert_true(tags.paid_glyphs[0].z_index > tags.paid_tag.z_index, "glyphs over the tag")

func _test_arrow(runner: Node, harness: Harness) -> void:
	var rules = harness.rules()
	var first = rules.thing(0)
	var seen = [first]
	harness.click_spot("arrow_0")
	runner.assert_true(rules.thing(0) != first and harness.board().arrow_frames[0] == 1 and harness.requested().has("14500"), "next thing, pressed, sound")
	runner.assert_true(harness.tags().price_amounts[0] == rules.price(0), "new price")
	harness.step()
	runner.assert_true(harness.board().arrow_frames[0] == 1, "a press just before a tick is seen")
	harness.step()
	runner.assert_true(harness.board().arrow_frames[0] == 0, "two ticks")
	seen.append(rules.thing(0))
	harness.click_spot("arrow_0")
	seen.append(rules.thing(0))
	harness.click_spot("arrow_0")
	runner.assert_true(rules.thing(0) == first and seen[0] != seen[1] and seen[1] != seen[2] and seen[0] != seen[2], "three things")

func _test_choosing(runner: Node, harness: Harness) -> void:
	harness.click_spot("stand_1")
	var tags = harness.tags()
	runner.assert_true(harness.state() == State.HAND_UP and harness.requested().has("14513"), "chosen")
	runner.assert_true(harness.board().lit_stand == 1 and harness.board().lit_actor.is_active(), "lit frame")
	runner.assert_true(tags.price_frames == [1, 0, 1, 1] and tags.price_amounts == [-1, harness.rules().price(1), -1, -1], "one plain tag")
	runner.assert_true(harness.board().arrow_frames == [2, 2, 2, 2], "red arrows")
	runner.assert_true(harness.requested().has("11272"), "price speech")
	harness.click_spot("machine")
	harness.key(KEY_SPACE)
	runner.assert_true(harness.state() == State.HAND_UP and harness.screen().talk.is_speaking(), "speech not cut")
	harness.click(Vector2(300, 450))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "store", "the strip leaves")

func _test_hand(runner: Node, harness: Harness) -> void:
	harness.click_spot("stand_0")
	var hand = harness.hand()
	harness.speak_until(func(): return hand.is_shown)
	var tops = [hand.top]
	while harness.state() == State.HAND_UP and tops.size() <= HAND_TICKS + 2:
		harness.step()
		if hand.top != tops[-1]:
			tops.append(hand.top)
	runner.assert_true(tops[-1] == 300 and tops.size() >= HAND_TICKS, "rises to 300")
	runner.assert_true(harness.state() == State.PAYING, "paying")
	var places: Array = harness.screen().words().table(RrfAssets.TABLE_COIN_COUNTER).coin_places
	for kind in 4:
		runner.assert_true(hand.coin_actors[kind].size() == harness.rules().coins(kind), "coin count %d" % kind)
		for index in hand.coin_actors[kind].size():
			var actor: TlcActor = hand.coin_actors[kind][index]
			var position: Vector2i = actor.drawn_cels[0].position
			runner.assert_true(absi(position.x - int(places[kind][0])) <= 2 and position.y == int(places[kind][1]) - 5 * index, "coin place")
			runner.assert_true(actor.layer == harness.screen().layer_base + 7 + index, "coin layer")

func _test_carrying(runner: Node, harness: Harness) -> void:
	harness.choose(0)
	var rules = harness.rules()
	var kind = harness.kinds_held()[0]
	var count = rules.coins(kind)
	harness.click_coin(kind)
	var carried = rules.carried()
	runner.assert_true(carried != NOTHING and harness.requested().has("14511"), "carried")
	runner.assert_true(harness.module.cursors.is_hidden, "cursor hidden")
	var motion = InputEventMouseMotion.new()
	motion.position = Vector2(300, 200)
	harness.module.flow.handle_input(motion)
	var cel: Dictionary = harness.hand().carried_actor.drawn_cels[0]
	var size = harness.hand().carried_actor.sheet.cel_size(cel.cel)
	runner.assert_true(cel.position == Vector2i(300, 200) - size / 2, "follows the pointer")
	harness.click(Vector2(10, 310))
	runner.assert_true(rules.carried() == NOTHING and harness.total() > 0 and harness.requested().has("14510"), "put back")
	runner.assert_true(rules.coins(kind) <= count and not harness.module.cursors.is_hidden, "cursor back")
	harness.click(Vector2(10, 310))
	runner.assert_true(harness.state() == State.TALKING_PAYING and harness.requested().has("11316"), "beside a coin")
	harness.wait_for(State.PAYING)
	var shared = Vector2i(-1, -1)
	var lowest = NOTHING
	for column in range(0, 190):
		for row in range(300, 450):
			var hits: Array = range(4).filter(func(candidate):
				var coins = rules.coins(candidate)
				if coins == 0:
					return false
				var size_of = harness.hand()._size_of(harness.hand()._coins, candidate) + Vector2i(0, 5 * coins)
				return Rect2i(harness.hand().coin_position(candidate, coins - 1), size_of).has_point(Vector2i(column, row)))
			if hits.size() > 1 and lowest == NOTHING:
				shared = Vector2i(column, row)
				lowest = hits[0]
	runner.assert_true(lowest == NOTHING or harness.hand().kind_at(shared) == lowest, "the lower kind wins")

func _test_paying(runner: Node, harness: Harness) -> void:
	harness.choose(0)
	var kinds = harness.coins_for(harness.rules().price(0))
	harness.pay_coin(kinds[0])
	var values: Array = harness.screen().words().table(RrfAssets.TABLE_COIN_COUNTER).values
	var sounds = ["14505", "14504", "14503", "14506"]
	runner.assert_true(harness.requested().has(sounds[kinds[0]]) and harness.rules().paid() == int(values[kinds[0]]), "kind sound and amount")
	runner.assert_true(harness.tags().paid_amount == -1, "tag waits for the coin")
	var in_slot = func(): return harness.screen().stage.active_actors().filter(func(actor): return actor.sheet.key == RrfAssets.COIN_COUNTER_SLOT_SHEET)
	var sliding: Array = in_slot.call()
	runner.assert_true(sliding.size() == 1 and sliding[0].drawn_cels[0].cel == kinds[0], "coin in the slot")
	harness.click_coin(harness.kinds_held()[0])
	runner.assert_true(harness.rules().carried() != NOTHING or kinds.size() == 1, "next coin before the check")
	harness.step(2)
	runner.assert_true(in_slot.call().is_empty(), "the slot coin is gone")
	if kinds.size() > 1:
		runner.assert_true(harness.tags().paid_amount == int(values[kinds[0]]), "paid tag")

func _test_right(runner: Node, harness: Harness) -> void:
	harness.choose(2)
	var thing = harness.rules().thing(2)
	harness.pay_exactly()
	var board = harness.board()
	runner.assert_true(harness.state() == State.HAND_DOWN and harness.requested().has("14502") and harness.requested().has("11265"), "praise")
	runner.assert_true(board.worn[2].is_active() and board.worn[2].sheet.key == str(2132 + thing) and board.worn[2].layer == harness.screen().layer_base + 5, "worn")
	runner.assert_true(not board.things[2].is_active() and harness.tags().price_amounts[2] == -1, "sold and blank")
	runner.assert_true(board.arrow_frames == [0, 0, 2, 0] and board.lit_stand == NOTHING, "arrows")
	runner.assert_true(harness.wait_for(State.CHOOSING) and harness.tags().paid_amount == 0, "0 cents, choosing")
	runner.assert_true(not harness.hand().hand_actor.is_active() and harness.hand().coin_actors.is_empty(), "hand gone")

func _test_worn(runner: Node, harness: Harness) -> void:
	harness.rules()._things[0] = [2, 3, 4]
	harness.board().show_thing(0)
	for stand in [0, 2, 3]:
		runner.assert_true(harness.buy(stand), "bought %d" % stand)
	var worn = harness.board().worn
	runner.assert_true(worn[0].sheet.key == "2160" and worn[0].state == TlcActor.ActorState.PLAYING, "hat 2 moves")
	runner.assert_true(worn[2].state == TlcActor.ActorState.STOPPED and worn[3].state == TlcActor.ActorState.STOPPED, "others stand still")
	harness.choose(1)
	harness.pay_exactly()
	runner.assert_true([0, 2, 3].all(func(stand): return worn[1].z_index > worn[stand].z_index), "nose in front")

func _test_too_much(runner: Node, harness: Harness) -> void:
	var rules = harness.rules()
	harness.set_price(0, 1)
	harness.choose(0)
	var dealt = harness.total()
	harness.pay_coin(harness.kinds_held().filter(func(kind): return kind > 0)[0])
	harness.step(2)
	runner.assert_true(harness.state() == State.HAND_DOWN and harness.requested().has("14507"), "coin back")
	runner.assert_true(harness.requested().has("11214") or harness.requested().has("11216"), "speech")
	runner.assert_true(harness.wait_for(State.GIVING_AGAIN) and harness.wait_for(State.PAYING), "hand down and up")
	runner.assert_true(harness.total() == dealt and rules.chosen() == 0 and rules.paid() == 0, "all coins, same thing")

func _test_cup(runner: Node, harness: Harness) -> void:
	harness.click_spot("cup")
	runner.assert_true(harness.state() == State.CHOOSING and harness.requested().has("14509") and harness.board().cup_frame == 1, "cup while choosing")
	harness.step(2)
	runner.assert_true(harness.board().cup_frame == 0, "two ticks")
	harness.set_price(0, 100)
	harness.choose(0)
	var dealt = harness.total()
	var sounds = {0: "", 1: "14507", 2: "14508"}
	for count in sounds:
		for ii in count:
			harness.pay_coin(harness.kinds_held()[0])
			harness.step(2)
		harness.screen().talk.requested.clear()
		harness.click_spot("cup")
		var back: Array = harness.requested().filter(func(key): return key == "14507" or key == "14508")
		runner.assert_true(harness.requested().has("14509") and back == ([] if count == 0 else [sounds[count]]), "cup with %d" % count)
		runner.assert_true(harness.state() == State.HAND_DOWN and harness.wait_for(State.PAYING) and harness.total() == dealt, "down and up %d" % count)
	harness.click_coin(harness.kinds_held()[0])
	harness.click_spot("cup")
	runner.assert_true(harness.state() == State.PAYING and harness.rules().carried() != NOTHING, "nothing with a coin")

func _test_refused_and_cut(runner: Node, harness: Harness) -> void:
	harness.click_spot("machine")
	runner.assert_true(harness.state() == State.TALKING_CHOOSING and harness.requested().has("11225"), "explains choosing")
	harness.key(KEY_A)
	runner.assert_true(harness.state() == State.CHOOSING and not harness.screen().talk.is_speaking(), "a key cuts")
	harness.click_spot("machine")
	harness.click_spot("arrow_1")
	runner.assert_true(harness.state() == State.CHOOSING and harness.requested().has("14500"), "a click cuts and acts")
	harness.choose(0)
	harness.click_coin(harness.kinds_held()[0])
	var carried = harness.rules().carried()
	harness.click_spot("arrow_2")
	runner.assert_true(harness.requested().has("11316") and harness.rules().carried() == carried, "arrow refused")
	harness.click_spot("stand_2")
	runner.assert_true(harness.state() == State.TALKING_PAYING and harness.rules().carried() == carried, "stand refused")
	harness.click_spot("machine")
	runner.assert_true(harness.requested().has("11228") and harness.rules().carried() == carried, "explains paying")

func _test_check_edges(runner: Node, harness: Harness) -> void:
	harness.choose(0)
	var kinds = harness.coins_for(harness.rules().price(0))
	for ii in kinds.size() - 1:
		harness.pay_coin(kinds[ii])
		harness.step(2)
	harness.pay_coin(kinds[-1])
	var spare = harness.kinds_held()
	if not spare.is_empty():
		harness.click_coin(spare[0])
	harness.step(2)
	runner.assert_true(harness.state() == State.HAND_DOWN and harness.rules().carried() == NOTHING, "carried coin goes back")
	runner.assert_true(not harness.module.cursors.is_hidden and not harness.hand().carried_actor.is_active(), "cursor back")
	harness.wait_for(State.CHOOSING)
	harness.choose(1)
	kinds = harness.coins_for(harness.rules().price(1))
	for ii in kinds.size() - 1:
		harness.pay_coin(kinds[ii])
		harness.step(2)
	harness.pay_coin(kinds[-1])
	harness.click_spot("machine")
	harness.key(KEY_SPACE)
	runner.assert_true(harness.rules().is_sold(1) and harness.state() == State.HAND_DOWN, "a cut still sells")

func _test_cursors(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var at = func(spot): return screen.cursor_at(Vector2i(harness.point_of(spot)))
	runner.assert_true(["progress", "arrow_0", "stand_0", "cup", "machine"].all(func(spot): return at.call(spot) == 3), "choosing hands")
	runner.assert_true(at.call("slot") == 2 and screen.cursor_at(Vector2i(300, 450)) == 8, "slot and strip")
	harness.choose(0)
	runner.assert_true(at.call("arrow_0") == 2 and at.call("stand_0") == 2 and at.call("cup") == 3, "paying")
	var kind = harness.kinds_held()[0]
	var top_coin = harness.hand().coin_position(kind, harness.rules().coins(kind) - 1) + Vector2i(2, 2)
	runner.assert_true(screen.cursor_at(top_coin) == 3 and screen.cursor_at(Vector2i(300, 450)) == 8, "top coin and strip")
	harness.click(Vector2(100, 450))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == SCREEN_NAME, "the hand region covers the strip")
	harness.wait_for(State.PAYING)
	harness.click(Vector2(300, 450))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "store", "leaves")

func _test_exits(runner: Node, harness: Harness) -> void:
	var situations = {
		"choosing": func(): pass,
		"talking": func(): harness.click_spot("machine"),
		"moving": func(): harness.click_spot("stand_0"),
		"paying": func(): harness.choose(0),
		"carrying": func():
			harness.choose(0)
			harness.click_coin(harness.kinds_held()[0]),
	}
	for situation in situations:
		for way in ["strip", "escape", "back"]:
			harness.enter()
			situations[situation].call()
			match way:
				"strip":
					harness.click(Vector2(300, 450))
				"escape":
					harness.key(KEY_ESCAPE)
				"back":
					harness.module.handle_back()
			harness.step(CHANGE_TICKS)
			runner.assert_true(harness.module.current_screen == "store", "%s from %s" % [way, situation])
			runner.assert_true(not harness.module.cursors.is_hidden, "cursor after %s" % situation)

func _test_round(runner: Node, harness: Harness) -> void:
	var session = harness.module.session
	var rounds = session.rounds(SCREEN_NAME)
	harness.buy(0)
	harness.enter()
	runner.assert_true(not harness.rules().is_sold(0) and harness.board().things[0].is_active(), "things bought are lost")
	for stand in 4:
		runner.assert_true(harness.buy(stand), "bought %d" % stand)
	runner.assert_true(session.rounds(SCREEN_NAME) == rounds + 1, "round counted")
	runner.assert_true(not harness.rules().is_complete() and harness.tags().paid_amount == -1, "dealt again")
	runner.assert_true(harness.board().worn.all(func(actor): return not actor.is_active()), "nothing worn")
	var levels: Array = harness.screen().words().table(RrfAssets.TABLE_COIN_COUNTER).levels
	var prices: Array = levels[session.level(SCREEN_NAME) - 1].prices
	runner.assert_true(range(prices[0][0].size()).any(func(column):
		return range(4).all(func(stand): return prices.any(func(rows): return rows.any(func(row): return int(row[column]) == harness.rules().price(stand))))), "level of the board")
