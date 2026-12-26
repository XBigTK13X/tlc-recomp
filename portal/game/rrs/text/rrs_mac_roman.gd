class_name RrsMacRoman
extends RefCounted

const FIRST_HIGH_CODE = 128
const UNKNOWN_CODE = 63
const HIGH_CHARACTERS = "ÄÅÇÉÑÖÜáàâäãåçéèêëíìîïñóòôöõúùûü†°¢£§•¶ß®©™´¨≠ÆØ∞±≤≥¥µ∂∑∏π∫ªºΩæø¿¡¬√ƒ≈∆«»… ÀÃÕŒœ–—“”‘’÷◊ÿŸ⁄€‹›ﬁﬂ‡·‚„‰ÂÊÁËÈÍÎÏÌÓÔÒÚÛÙıˆ˜¯˘˙˚¸˝˛ˇ"

static func codes(text: String) -> PackedInt32Array:
	var found = PackedInt32Array()
	for ii in text.length():
		found.append(code_of(text.unicode_at(ii)))
	return found

static func code_of(character: int) -> int:
	if character < FIRST_HIGH_CODE:
		return character
	var index = HIGH_CHARACTERS.find(String.chr(character))
	return UNKNOWN_CODE if index < 0 else FIRST_HIGH_CODE + index
