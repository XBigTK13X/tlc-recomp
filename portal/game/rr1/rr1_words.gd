class_name Rr1Words
extends RefCounted

const WORD_LENGTH = 3
const NO_GROUP = -1

var groups: Array = []

static func from_pack(pack: TlcPack) -> Rr1Words:
	return create(pack.tables().get("word_picture_groups", []))

static func create(word_groups: Array) -> Rr1Words:
	var words = Rr1Words.new()
	words.groups = word_groups
	return words

static func pick_records(group_records: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var shuffled = shuffled_indices(group_records.size(), rng)
	var picked: Array = []
	for ii in mini(count, shuffled.size()):
		picked.append(group_records[shuffled[ii]])
	return picked

static func shuffled_indices(count: int, rng: RandomNumberGenerator) -> Array[int]:
	var indices: Array[int] = []
	for ii in count:
		indices.append(ii)
	for ii in range(count - 1, 0, -1):
		var other = rng.randi_range(0, ii)
		var kept = indices[ii]
		indices[ii] = indices[other]
		indices[other] = kept
	return indices

static func word_of(record: Dictionary) -> String:
	return str(record.get("word", ""))

static func picture_sheet(record: Dictionary) -> String:
	return Rr1Assets.word_picture_sheet(record)

static func spoken_word(record: Dictionary) -> String:
	return Rr1Assets.word_picture_spoken_word(record)

static func picture_effect(record: Dictionary, offset: int) -> String:
	return Rr1Assets.word_picture_effect(record, offset)

static func picture_effect_count(record: Dictionary) -> int:
	return int(record.get("sound_effect_count", 0))

func group_count() -> int:
	return groups.size()

func group(group_index: int) -> Array:
	if group_index < 0 or group_index >= groups.size():
		return []
	return groups[group_index]

func random_group(rng: RandomNumberGenerator) -> int:
	if groups.is_empty():
		return NO_GROUP
	return rng.randi_range(0, groups.size() - 1)
