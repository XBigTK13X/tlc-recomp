from pipeline.tlc import background, palette


def test_palettes(rr1_resources):
    palettes = {key: palette.parse(blob) for key, blob in rr1_resources["RRGB"].items()}
    assert len(palettes) == 9
    for colors in palettes.values():
        assert len(colors) == 256
        assert colors[0] == (255, 255, 255)
        assert colors[255] == (0, 0, 0)
    assert palettes["RR1_256:601"][10] == (166, 202, 240)


def test_palette_bytes_round_trip(rr1_resources):
    blob = rr1_resources["RRGB"]["RR1_256:500"]
    colors = palette.parse(blob)
    packed = palette.to_bytes(colors)
    assert len(packed) == 768
    assert packed == bytes(blob[ii] for ii in range(1536) if ii % 2 == 1)


def test_backgrounds(rr1_resources):
    backgrounds = {key: background.parse(blob) for key, blob in rr1_resources["PMAP"].items()}
    assert len(backgrounds) == 9
    for parsed in backgrounds.values():
        assert (parsed["width"], parsed["height"]) == (512, 384)
        assert len(parsed["indices"]) == 512 * 384
