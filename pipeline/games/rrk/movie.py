import json
import os
import shutil
import struct
import subprocess

MAGICS = (b"SMK2", b"SMK4")
HEADER = struct.Struct("<4sIIIiI")
AUDIO_SLOTS = 7
AUDIO_PRESENT = 0x40000000
AUDIO_COMPRESSED = 0x80000000
AUDIO_SIXTEEN_BIT = 0x20000000
AUDIO_STEREO = 0x10000000
AUDIO_RATE_MASK = 0x00FFFFFF
RING_FRAME_FLAG = 1
PALETTE_BIT = 1
DEFAULT_FRAME_MILLISECONDS = 100
REQUIRED_ENCODERS = ("libtheora", "libvorbis")
VIDEO_QUALITY = "8"
AUDIO_QUALITY = "4"


class MovieError(RuntimeError):
    pass


def frame_milliseconds(rate):
    if rate > 0:
        return float(rate)
    if rate < 0:
        return -rate / 100.0
    return float(DEFAULT_FRAME_MILLISECONDS)


def parse_header(blob):
    if len(blob) < HEADER.size or blob[:4] not in MAGICS:
        raise MovieError("not a Smacker file")
    magic, width, height, frames, rate, flags = HEADER.unpack_from(blob, 0)
    position = HEADER.size
    audio_sizes = struct.unpack_from("<7I", blob, position)
    position += 4 * AUDIO_SLOTS + 4 * 5
    audio_rates = struct.unpack_from("<7I", blob, position)
    position += 4 * AUDIO_SLOTS + 4
    stored = frames + (1 if flags & RING_FRAME_FLAG else 0)
    frame_sizes = struct.unpack_from(f"<{stored}I", blob, position)
    position += 4 * stored
    frame_types = blob[position : position + stored]
    if len(frame_types) != stored:
        raise MovieError("frame type table is cut off")
    tracks = []
    for index in range(AUDIO_SLOTS):
        word = audio_rates[index]
        if word & AUDIO_PRESENT:
            tracks.append(
                {
                    "slot": index,
                    "rate": word & AUDIO_RATE_MASK,
                    "compressed": bool(word & AUDIO_COMPRESSED),
                    "bits": 16 if word & AUDIO_SIXTEEN_BIT else 8,
                    "channels": 2 if word & AUDIO_STEREO else 1,
                }
            )
    palette_frames = sum(1 for kind in frame_types[:frames] if kind & PALETTE_BIT)
    milliseconds = frame_milliseconds(rate)
    return {
        "magic": magic.decode("ascii"),
        "width": width,
        "height": height,
        "frames": frames,
        "frame_milliseconds": milliseconds,
        "frames_per_second": 1000.0 / milliseconds,
        "duration": frames * milliseconds / 1000.0,
        "ring_frame": bool(flags & RING_FRAME_FLAG),
        "audio_tracks": tracks,
        "palette_frames": palette_frames,
        "frame_bytes": sum(frame_sizes[:frames]),
    }


def require_tools():
    missing = [name for name in ("ffmpeg", "ffprobe") if shutil.which(name) is None]
    if missing:
        raise MovieError(f"missing required tool: {', '.join(missing)}")
    result = subprocess.run(["ffmpeg", "-hide_banner", "-encoders"], capture_output=True, text=True, check=False)
    absent = [encoder for encoder in REQUIRED_ENCODERS if encoder not in result.stdout]
    if absent:
        raise MovieError(f"ffmpeg lacks required encoder: {', '.join(absent)}")


def run_ffmpeg(arguments):
    result = subprocess.run(["ffmpeg", "-hide_banner", "-v", "error", "-y", *arguments], capture_output=True, text=True, check=False)
    if result.returncode != 0 or result.stderr.strip():
        raise MovieError(f"ffmpeg reported: {result.stderr.strip() or result.returncode}")


def verify_decode(path):
    require_tools()
    run_ffmpeg(["-i", path, "-f", "null", "-"])


def probe(path):
    result = subprocess.run(
        ["ffprobe", "-v", "error", "-count_frames", "-show_entries", "stream=codec_type,codec_name,width,height,nb_read_frames,sample_rate,duration", "-of", "json", path],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        raise MovieError(f"ffprobe failed: {result.stderr.strip()}")
    return json.loads(result.stdout)["streams"]


def transcode(source_path, output_path, header):
    require_tools()
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    frame_rate = f"{header['frames_per_second']:.6f}".rstrip("0").rstrip(".")
    run_ffmpeg(
        [
            "-i", source_path,
            "-r", frame_rate,
            "-s", f"{header['width']}x{header['height']}",
            "-c:v", "libtheora", "-q:v", VIDEO_QUALITY,
            "-c:a", "libvorbis", "-q:a", AUDIO_QUALITY,
            "-f", "ogg", output_path,
        ]
    )
    return output_path
