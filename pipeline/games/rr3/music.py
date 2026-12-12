import os
import shutil
import subprocess
import sys
import tempfile
from array import array

from pipeline.games.rr3 import sounds

SYNTH_BINARY = "fluidsynth"
SAMPLE_RATE = 22050
SYNTH_CHANNELS = 2
SAMPLE_BITS = 16
SYNTH_GAIN = "0.5"


class MusicRenderError(RuntimeError):
    pass


def require_synth(soundfont_path):
    binary = shutil.which(SYNTH_BINARY)
    if binary is None:
        raise MusicRenderError(f"{SYNTH_BINARY} is not installed; it renders the Reader Rabbit 3 music")
    if not soundfont_path:
        raise MusicRenderError('no General MIDI soundfont; set "soundfont_path" on the rr3 entry in build.json')
    if not os.path.isfile(soundfont_path):
        raise MusicRenderError(f"soundfont {soundfont_path} does not exist")
    with open(soundfont_path, "rb") as file_handle:
        header = file_handle.read(12)
    if header[:4] != b"RIFF" or header[8:] != b"sfbk":
        raise MusicRenderError(f"soundfont {soundfont_path} is not a SoundFont file")
    return binary


def mix_to_mono(stereo_bytes):
    if len(stereo_bytes) % (SYNTH_CHANNELS * SAMPLE_BITS // 8):
        raise MusicRenderError("rendered audio is not a whole number of stereo frames")
    samples = array("h", stereo_bytes)
    if sys.byteorder == "big":
        samples.byteswap()
    mono = array("h", ((left + right) // 2 for left, right in zip(samples[0::2], samples[1::2])))
    if not any(mono):
        raise MusicRenderError("the rendered track is silent")
    if sys.byteorder == "big":
        mono.byteswap()
    return mono.tobytes()


def render(midi_bytes, soundfont_path, work_directory):
    binary = require_synth(soundfont_path)
    sounds.parse_midi(midi_bytes)
    with tempfile.TemporaryDirectory(dir=work_directory) as directory:
        midi_path = os.path.join(directory, "track.mid")
        audio_path = os.path.join(directory, "track.raw")
        with open(midi_path, "wb") as file_handle:
            file_handle.write(midi_bytes)
        command = [
            binary, "-n", "-i", "-q",
            "-o", "synth.cpu-cores=1",
            "-g", SYNTH_GAIN,
            "-r", str(SAMPLE_RATE),
            "-T", "raw", "-O", "s16", "-E", "little",
            "-F", audio_path,
            os.path.abspath(soundfont_path), midi_path,
        ]
        result = subprocess.run(command, capture_output=True, text=True)
        if result.returncode != 0 or not os.path.isfile(audio_path):
            raise MusicRenderError(f"{SYNTH_BINARY} failed: {result.stderr.strip()}")
        with open(audio_path, "rb") as file_handle:
            stereo_bytes = file_handle.read()
    return sounds.to_wav({"channels": 1, "rate": SAMPLE_RATE, "bits": SAMPLE_BITS, "pcm": mix_to_mono(stereo_bytes)})
