extends RefCounted

const HATCH_WITHOUT_POLE = 7809
const PICTURE_ROW = 4

static func region_numbers(picture: Dictionary) -> Array:
	return picture.regions.map(func(region): return region.number)

static func is_high(picture: Dictionary, number: int) -> bool:
	return picture.regions.any(func(region): return region.number == number and region.rectangle.position.y < 0)

static func links_from(runner: Node, pictures: Dictionary, number: int) -> Array:
	var picture: Dictionary = pictures[number]
	var present = region_numbers(picture)
	var has = func(wanted: Array) -> bool: return wanted.any(func(region): return region in present)
	var links = []
	if has.call([16]):
		links.append([-PICTURE_ROW, [10, 30]])
	if has.call([17]) and number != HATCH_WITHOUT_POLE:
		links.append([-PICTURE_ROW, [11]])
	if is_high(picture, 10) or is_high(picture, 11) or (not has.call([11]) and is_high(picture, 12)):
		links.append([PICTURE_ROW, []])
	if (has.call([12]) and not has.call([4])) or has.call([20]):
		links.append([-PICTURE_ROW, []])
	if has.call([25]):
		links.append([PICTURE_ROW, [26]])
	if has.call([26]):
		links.append([-PICTURE_ROW, [25]])
	if has.call([34, 36]):
		links.append([-PICTURE_ROW, [35, 37]])
	if has.call([35, 37]):
		links.append([PICTURE_ROW, [34, 36]])
	var open_end = has.call([9, 32])
	if not has.call([1, 36, 37]):
		links.append([-1, [], open_end])
	if not has.call([2, 33, 34, 35]):
		links.append([1, [], open_end])
	if has.call([42, 43]):
		var goes_right = picture.props.any(func(prop): return prop.number == RrsAssets.SKILLWAY_PROP_HOOK_SECOND)
		links.append([1 if goes_right else -1, []])
	var targets = []
	for link in links:
		var target: int = number + link[0]
		if not pictures.has(target):
			runner.assert_true(link.size() > 2 and link[2], "picture %d leads to %d which exists" % [number, target])
			continue
		var there = region_numbers(pictures[target])
		var wanted: Array = link[1]
		runner.assert_true(wanted.is_empty() or wanted.any(func(region): return region in there), "picture %d has its counterpart in %d" % [number, target])
		targets.append(target)
	return targets
