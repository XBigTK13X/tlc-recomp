class_name Rr2Screen
extends TlcShellScreen

const PALETTE_ENTRIES = 256
const PALETTE_CHANNELS = 3

var module: Rr2Module = null

func darkest_ink_of(palette_key: String) -> int:
	var colors = stage.pack.palette_bytes(palette_key)
	var darkest_index = 0
	var darkest_sum = PALETTE_ENTRIES * PALETTE_CHANNELS
	for ii in colors.size() / PALETTE_CHANNELS:
		var offset = ii * PALETTE_CHANNELS
		var channel_sum = colors[offset] + colors[offset + 1] + colors[offset + 2]
		if channel_sum < darkest_sum:
			darkest_sum = channel_sum
			darkest_index = ii
	return darkest_index
