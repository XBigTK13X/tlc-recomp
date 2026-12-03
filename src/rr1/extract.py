import json
import os

from src.rr1.aseq import parse_aseq_sheet
from src.rr1.gamedata import extract_rr32_gamedata
from src.rr1.ne import find_game_dir, parse_nametable, read_ne_resources
from src.rr1.nfnt import parse_nfnt_font
from src.rr1.pmap import (
    parse_pmap_bitmap,
    parse_rrgb_palette,
    write_index_png,
    write_indexed_png,
)


SCENE_PALETTE_RANGES = [
    (500, 599, 500),
    (600, 604, 600),
    (605, 799, 601),
    (800, 899, 800),
    (900, 999, 900),
    (2000, 2999, 2000),
    (3000, 3999, 3000),
    (4000, 4999, 4000),
    (5000, 5999, 5000),
    (7000, 7999, 2000),
    (22000, 22999, 900),
]


def resolve_palette_for_id(res_id, palettes, fallback_palette):
    if res_id in palettes:
        return res_id, palettes[res_id]
    for range_min, range_max, pal_id in SCENE_PALETTE_RANGES:
        if range_min <= res_id <= range_max and pal_id in palettes:
            return pal_id, palettes[pal_id]
    if 500 in palettes:
        return 500, palettes[500]
    return None, fallback_palette


def collect_palettes(game_dir, ne_files):
    palettes = {}
    for file_name in ne_files:
        if not file_name.upper().endswith("256.DLL"):
            continue
        resources = read_ne_resources(os.path.join(game_dir, file_name)) or {}
        for res_id, blob in resources.get(32515, []):
            parsed_pal = parse_rrgb_palette(blob)
            if parsed_pal is not None:
                palettes[res_id] = parsed_pal
    return palettes


def save_palette_json(out_dir, palettes):
    os.makedirs(out_dir, exist_ok=True)
    for pal_id, entries in sorted(palettes.items()):
        pal_path = os.path.join(out_dir, f"palette_{pal_id}.json")
        with open(pal_path, "w", encoding="utf-8") as file_handle:
            json.dump(
                {
                    "palette_id": pal_id,
                    "colors": [list(rgb) for rgb in entries],
                },
                file_handle,
                indent=2,
            )


def extract_ne_container(
    file_path,
    output_dir,
    palettes,
    fallback_palette,
    font_palette,
    summary,
):
    file_name = os.path.basename(file_path)
    base_name = os.path.splitext(file_name)[0]
    resources = read_ne_resources(file_path)
    if not resources:
        return

    name_map = {}
    if 15 in resources and resources[15]:
        name_map = parse_nametable(resources[15][0][1])

    for res_type, items in sorted(resources.items()):
        if res_type in (15, 32515):
            continue

        for res_id, blob in items:
            type_tag = name_map.get((res_type, res_id), str(res_type))

            if blob[:4] == b"RIFF":
                audio_dir = os.path.join(output_dir, "audio", base_name)
                os.makedirs(audio_dir, exist_ok=True)
                wav_name = f"{res_id}.wav"
                wav_path = os.path.join(audio_dir, wav_name)
                with open(wav_path, "wb") as file_handle:
                    file_handle.write(blob)
                summary["audio"].append(
                    {
                        "source": base_name,
                        "res_id": res_id,
                        "file": os.path.join("audio", base_name, wav_name),
                    }
                )
                continue

            if type_tag == "PMAP":
                bitmap = parse_pmap_bitmap(blob)
                if bitmap is None:
                    continue
                pal_id, active_pal = resolve_palette_for_id(
                    res_id, palettes, fallback_palette
                )
                bg_dir = os.path.join(output_dir, "backgrounds", base_name)
                os.makedirs(bg_dir, exist_ok=True)
                bg_name = f"bg_{res_id}.png"
                bg_path = os.path.join(bg_dir, bg_name)
                write_indexed_png(
                    bg_path,
                    bitmap["width"],
                    bitmap["height"],
                    bitmap["pixels"],
                    active_pal,
                    transparent_zero=False,
                )
                summary["backgrounds"].append(
                    {
                        "source": base_name,
                        "res_id": res_id,
                        "palette_id": pal_id,
                        "width": bitmap["width"],
                        "height": bitmap["height"],
                        "file": os.path.join("backgrounds", base_name, bg_name),
                    }
                )
                continue

            if type_tag == "ASEQ":
                if base_name.upper().endswith("16"):
                    continue
                parsed = parse_aseq_sheet(blob)
                if parsed is None:
                    raise ValueError(f"Failed to parse ASEQ {res_id} in {file_name}")
                pal_id, active_pal = resolve_palette_for_id(
                    res_id, palettes, fallback_palette
                )
                sheet_dir = os.path.join(output_dir, "sprites", base_name, str(res_id))
                os.makedirs(sheet_dir, exist_ok=True)

                cels_meta = []
                for cel_info in parsed["cels"]:
                    cel_idx = cel_info["cel_index"]
                    cel_file = f"cel_{cel_idx:03d}.png"
                    index_file = f"cel_{cel_idx:03d}_idx.png"
                    write_indexed_png(
                        os.path.join(sheet_dir, cel_file),
                        cel_info["width"],
                        cel_info["height"],
                        cel_info["pixels"],
                        active_pal,
                        transparent_zero=True,
                    )
                    write_index_png(
                        os.path.join(sheet_dir, index_file),
                        cel_info["width"],
                        cel_info["height"],
                        cel_info["pixels"],
                        cel_info["alpha"],
                    )
                    cels_meta.append(
                        {
                            "cel_index": cel_idx,
                            "file": cel_file,
                            "index_file": index_file,
                            "comp_type": cel_info["comp_type"],
                            "width": cel_info["width"],
                            "height": cel_info["height"],
                        }
                    )

                sheet_manifest = {
                    "source": base_name,
                    "res_id": res_id,
                    "palette_id": pal_id,
                    "num_tracks": parsed["num_tracks"],
                    "cel_count": parsed["cel_count"],
                    "meta": list(parsed["meta"]),
                    "data_base": parsed["data_base"],
                    "tracks": parsed["tracks"],
                    "track_bytes": parsed["track_bytes"].hex(),
                    "cels": cels_meta,
                }
                manifest_rel = os.path.join(
                    "sprites", base_name, str(res_id), "sheet.json"
                )
                with open(
                    os.path.join(output_dir, manifest_rel),
                    "w",
                    encoding="utf-8",
                ) as file_handle:
                    json.dump(sheet_manifest, file_handle, indent=2)

                summary["sprites"].append(
                    {
                        "source": base_name,
                        "res_id": res_id,
                        "palette_id": pal_id,
                        "cel_count": parsed["cel_count"],
                        "manifest": manifest_rel,
                    }
                )
                continue

            if type_tag == "NFNT":
                font_info = parse_nfnt_font(blob)
                if font_info is None:
                    continue
                font_dir = os.path.join(output_dir, "fonts", base_name)
                os.makedirs(font_dir, exist_ok=True)
                atlas_name = f"font_{res_id}.png"
                meta_name = f"font_{res_id}.json"
                write_indexed_png(
                    os.path.join(font_dir, atlas_name),
                    font_info["atlas_width"],
                    font_info["atlas_height"],
                    font_info["atlas_pixels"],
                    font_palette,
                    transparent_zero=True,
                )
                font_meta = {
                    key: val for key, val in font_info.items() if key != "atlas_pixels"
                }
                font_meta["source"] = base_name
                font_meta["res_id"] = res_id
                font_meta["atlas_file"] = atlas_name
                with open(
                    os.path.join(font_dir, meta_name),
                    "w",
                    encoding="utf-8",
                ) as file_handle:
                    json.dump(font_meta, file_handle, indent=2)

                summary["fonts"].append(
                    {
                        "source": base_name,
                        "res_id": res_id,
                        "glyph_count": len(font_info["glyphs"]),
                        "meta": os.path.join("fonts", base_name, meta_name),
                    }
                )
                continue

            if type_tag == "TEXT":
                text_val = blob.split(b"\x00", 1)[0].decode("latin-1")
                summary["texts"].append(
                    {
                        "source": base_name,
                        "res_id": res_id,
                        "text": text_val,
                    }
                )


def run(input_path, output_dir):
    game_dir = find_game_dir(input_path)
    os.makedirs(output_dir, exist_ok=True)

    ne_files = sorted(
        file_name
        for file_name in os.listdir(game_dir)
        if os.path.splitext(file_name)[1].upper() in (".DLL", ".DAT")
        and read_ne_resources(os.path.join(game_dir, file_name)) is not None
    )

    palettes = collect_palettes(game_dir, ne_files)
    save_palette_json(os.path.join(output_dir, "palettes"), palettes)
    fallback_palette = [(ii, ii, ii) for ii in range(256)]
    font_palette = [(0, 0, 0), (255, 255, 255)] + [(0, 0, 0) for ii in range(254)]

    summary = {
        "palettes": sorted(palettes.keys()),
        "backgrounds": [],
        "sprites": [],
        "audio": [],
        "fonts": [],
        "texts": [],
        "gamedata": None,
    }

    total_files = len(ne_files)
    for file_idx, file_name in enumerate(ne_files, start=1):
        print(f"[{file_idx}/{total_files}] Extracting {file_name}")
        extract_ne_container(
            os.path.join(game_dir, file_name),
            output_dir,
            palettes,
            fallback_palette,
            font_palette,
            summary,
        )

    exe_path = os.path.join(game_dir, "RR32.EXE")
    if os.path.isfile(exe_path):
        print("Extracting game tables from RR32.EXE")
        gamedata = extract_rr32_gamedata(exe_path)
        if gamedata is not None:
            gamedata_path = os.path.join(output_dir, "gamedata.json")
            with open(gamedata_path, "w", encoding="utf-8") as file_handle:
                json.dump(gamedata, file_handle, indent=2)
            summary["gamedata"] = "gamedata.json"

    manifest_path = os.path.join(output_dir, "manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as file_handle:
        json.dump(summary, file_handle, indent=2)

    print(
        f"Done: {len(summary['palettes'])} palettes, "
        f"{len(summary['backgrounds'])} backgrounds, "
        f"{len(summary['sprites'])} sprite sheets, "
        f"{len(summary['audio'])} audio clips, "
        f"{len(summary['fonts'])} fonts"
    )
