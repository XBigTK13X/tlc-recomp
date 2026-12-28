import concurrent.futures
import os
import shutil
import subprocess

ENCODER_BINARY = "ffmpeg"
ENCODER_LIBRARY = "libvorbis"
RAW_FORMATS = {8: "u8", 16: "s16le"}
BITEXACT_FLAGS = ["-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact"]


class VorbisError(RuntimeError):
    pass


def require_encoder():
    binary = shutil.which(ENCODER_BINARY)
    if binary is None:
        raise VorbisError(f"{ENCODER_BINARY} is not installed or not on PATH; it encodes the sound of every game")
    result = subprocess.run([binary, "-hide_banner", "-encoders"], capture_output=True, text=True, check=False)
    if ENCODER_LIBRARY not in result.stdout.split():
        raise VorbisError(f"{binary} lacks the {ENCODER_LIBRARY} encoder; install an ffmpeg built with {ENCODER_LIBRARY}")
    return binary


def encode(parsed, playback_rate, quality):
    bits = parsed["bits"]
    channels = parsed["channels"]
    pcm = bytes(parsed["pcm"])
    if bits not in RAW_FORMATS:
        raise VorbisError(f"cannot encode {bits}-bit sound")
    if len(pcm) % (channels * bits // 8):
        raise VorbisError(f"{len(pcm)} bytes of sound is not a whole number of frames")
    command = [
        ENCODER_BINARY, "-hide_banner", "-v", "error",
        "-f", RAW_FORMATS[bits], "-ar", str(playback_rate), "-ac", str(channels), "-i", "pipe:0",
        "-c:a", ENCODER_LIBRARY, "-q:a", str(quality), *BITEXACT_FLAGS,
        "-f", "ogg", "pipe:1",
    ]
    try:
        result = subprocess.run(command, input=pcm, capture_output=True, check=False)
    except FileNotFoundError as error:
        raise VorbisError(f"{ENCODER_BINARY} is not installed or not on PATH") from error
    if result.returncode != 0 or not result.stdout:
        message = result.stderr.decode("utf-8", "replace").strip()
        raise VorbisError(f"{ENCODER_BINARY} reported: {message or result.returncode}")
    return result.stdout


def encode_all(jobs, quality):
    with concurrent.futures.ThreadPoolExecutor(max_workers=os.cpu_count()) as executor:
        yield from executor.map(lambda job: encode(job[0], job[1], quality), jobs)


def encoder_version():
    result = subprocess.run([require_encoder(), "-version"], capture_output=True, text=True, check=True)
    return result.stdout.split()[2]


def describe(quality):
    return {"codec": "vorbis", "quality": quality, "encoder": f"{ENCODER_BINARY} {ENCODER_LIBRARY}", "encoder_version": encoder_version()}
