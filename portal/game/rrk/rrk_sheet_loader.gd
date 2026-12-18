class_name RrkSheetLoader
extends RefCounted

static var decoded_cache: Variant = null

static func player(pack: TlcPack, key: String, sound_pool: TlcSoundPool) -> RrkAnimationPlayer:
	var decoded = _decoded(pack, key)
	if decoded.is_empty():
		return null
	var loaded = RrkAnimationPlayer.new()
	loaded.name = key.replace(":", "_")
	loaded.use_parent_material = true
	loaded.sound_pool = sound_pool
	loaded.load_sheet(convert_description(decoded[0]), decoded[1])
	return loaded

static func _decoded(pack: TlcPack, key: String) -> Array:
	var cache_key = pack.path + "|" + key
	if decoded_cache != null and decoded_cache.has(cache_key):
		return decoded_cache[cache_key]
	var description = JSON.parse_string(pack.read_entry(TlcPack.resource_entry(TlcPack.KIND_SHEETS, key, ".json")).get_string_from_utf8())
	var png_bytes = pack.read_entry(TlcPack.resource_entry(TlcPack.KIND_SHEETS, key, ".png"))
	var image = Image.new()
	if not description is Dictionary or png_bytes.is_empty() or image.load_png_from_buffer(png_bytes) != OK:
		return []
	var decoded = [description, image]
	if decoded_cache != null:
		decoded_cache[cache_key] = decoded
	return decoded

static func convert_description(description: Dictionary) -> Dictionary:
	var sequences: Dictionary = {}
	for sequence in description.sequences:
		var placements: Array = []
		for placement in sequence.placements:
			placements.append({"frame": placement.frame, "x": placement.x, "y": placement.y, "extra": placement.extra_delay, "flip": bool(placement.flip)})
		var events: Array = []
		for event in sequence.events:
			events.append({"frame": event.frame, "type": event.kind, "value": event.value, "sound": event.get("sound", "")})
		sequences[sequence.name] = {"mode": sequence.mode, "placements": placements, "events": events}
	return {
		"frame_time": description.frame_time,
		"loops": bool(description.loop),
		"rewinds": bool(description.rewind),
		"anchor": description.anchor,
		"cels": description.cels,
		"sequences": sequences,
	}

static func home_position(player: RrkAnimationPlayer) -> Vector2i:
	for sequence in player.sequences.values():
		if not sequence.placements.is_empty():
			return Vector2i(int(sequence.placements[0].x), int(sequence.placements[0].y))
	return Vector2i.ZERO
