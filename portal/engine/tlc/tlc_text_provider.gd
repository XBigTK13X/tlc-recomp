class_name TlcTextProvider
extends RefCounted

func line_height() -> int:
	return 0

func ascent() -> int:
	return 0

func descent() -> int:
	return 0

func measure(_text: String) -> int:
	return 0

func block(_runs: Array[TlcTextBlock.Run], _width: int, _point: Vector2i, _line_adjustment: int, _baseline: int) -> TlcTextBlock:
	return null
