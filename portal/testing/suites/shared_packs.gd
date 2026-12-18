extends RefCounted

static var _packs: Dictionary = {}

static func open_path(pack_path: String) -> TlcPack:
	if RrkSheetLoader.decoded_cache == null:
		RrkSheetLoader.decoded_cache = {}
	if not _packs.has(pack_path) or not _packs[pack_path].is_open():
		_packs[pack_path] = TlcPack.open_path(pack_path)
	return _packs[pack_path]

static func release(pack: TlcPack) -> void:
	if not _packs.values().has(pack):
		pack.close()
