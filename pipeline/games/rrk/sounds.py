import struct

from pipeline.tlc import sound

DESCRIPTOR_VERSION = 0x10001
KIND_SOUND = 2
DESCRIPTOR_SIZE = 20
DESCRIPTOR_FIELDS = struct.Struct("<IIiii")

RIFF_HEADER = struct.Struct("<4sI4s")
CHUNK_HEADER = struct.Struct("<4sI")
FORMAT_FIELDS = struct.Struct("<HHIIHH")
FIRST_CHUNK_START = 20
MINIMUM_FORMAT_SIZE = 14
PCM_FORMAT_SIZE = 16

PAN_LIMIT = 10000
FREQUENCY_MINIMUM = 100
FREQUENCY_MAXIMUM = 100000
VOLUME_FLOOR = -10000

LIP_SYNC_ROOT = "LipSync"
LIP_SYNC_MARKERS = (b"[Energy Vals]", b"[MP List]")
LIP_SYNC_EXTENSION = ".mpf"
MIDI_EXTENSIONS = (".mid", ".midi", ".rmi")
MIDI_MAGIC = b"MThd"
RESOURCE_ROOTS = ("Animation", "BackDrop", "Sound", "String", "Cursor")


class SoundFormatError(sound.SoundFormatError):
    pass


class Descriptor:
    def __init__(self, pan, frequency, volume):
        self.pan = pan
        self.frequency = frequency
        self.volume = volume

    def pan_accepted(self):
        return -PAN_LIMIT < self.pan < PAN_LIMIT

    def frequency_accepted(self):
        return FREQUENCY_MINIMUM <= self.frequency <= FREQUENCY_MAXIMUM

    def volume_accepted(self):
        return VOLUME_FLOOR < self.volume <= 0


class Clip:
    def __init__(self, channels, wav_rate, bits, byte_rate, pcm, descriptor, wav_size, riff_size, trailing):
        self.channels = channels
        self.wav_rate = wav_rate
        self.bits = bits
        self.byte_rate = byte_rate
        self.pcm = pcm
        self.descriptor = descriptor
        self.wav_size = wav_size
        self.riff_size = riff_size
        self.trailing = trailing

    @property
    def playback_rate(self):
        if self.descriptor is not None and self.descriptor.frequency_accepted():
            return self.descriptor.frequency
        return self.wav_rate

    @property
    def pan(self):
        if self.descriptor is not None and self.descriptor.pan_accepted():
            return self.descriptor.pan
        return 0

    @property
    def volume(self):
        if self.descriptor is not None and self.descriptor.volume_accepted():
            return self.descriptor.volume
        return 0

    @property
    def duration_ms(self):
        return len(self.pcm) * 1000 // self.byte_rate

    def riff_size_matches(self):
        return self.riff_size + 8 == self.wav_size


def parse_descriptor(descriptor):
    if descriptor is None:
        return None
    if len(descriptor) != DESCRIPTOR_SIZE:
        raise SoundFormatError(f"sound descriptor holds {len(descriptor)} bytes, not {DESCRIPTOR_SIZE}")
    version, kind, pan, frequency, volume = DESCRIPTOR_FIELDS.unpack(descriptor)
    if version != DESCRIPTOR_VERSION or kind != KIND_SOUND:
        raise SoundFormatError("descriptor is not a sound descriptor")
    return Descriptor(pan, frequency, volume)


def parse_format(blob, position, size):
    if size < MINIMUM_FORMAT_SIZE:
        raise SoundFormatError(f"format chunk of {size} bytes is shorter than {MINIMUM_FORMAT_SIZE}")
    if size < PCM_FORMAT_SIZE:
        raise SoundFormatError(f"format chunk of {size} bytes does not hold a PCM format")
    tag, channels, rate, byte_rate, block_align, bits = FORMAT_FIELDS.unpack_from(blob, position)
    if tag != sound.PCM_FORMAT:
        raise SoundFormatError(f"format tag {tag} is not PCM")
    if channels < 1 or rate < 1 or bits not in (8, 16):
        raise SoundFormatError("format chunk holds an unusable channel count, rate, or sample size")
    if byte_rate < 1:
        raise SoundFormatError("format chunk has a zero byte rate")
    return channels, rate, bits, byte_rate


def parse_wav(blob, descriptor=None):
    if len(blob) < FIRST_CHUNK_START:
        raise SoundFormatError("sound is shorter than its RIFF header and first chunk header")
    magic, riff_size, form = RIFF_HEADER.unpack_from(blob, 0)
    if magic != b"RIFF" or form != b"WAVE":
        raise SoundFormatError("sound is not a RIFF WAVE stream")
    fields = None
    data_range = None
    position = RIFF_HEADER.size
    trailing = 0
    while True:
        if position + CHUNK_HEADER.size > len(blob):
            trailing = max(0, len(blob) - position)
            break
        chunk_id, size = CHUNK_HEADER.unpack_from(blob, position)
        body = position + CHUNK_HEADER.size
        if chunk_id == b"fmt ":
            if fields is not None:
                raise SoundFormatError("sound has two format chunks")
            fields = parse_format(blob, body, size)
        elif chunk_id == b"data":
            if data_range is not None:
                raise SoundFormatError("sound has two data chunks")
            if body + size > len(blob):
                raise SoundFormatError("data chunk runs past the end of the stream")
            data_range = (body, body + size)
        position = body + size
    if fields is None:
        raise SoundFormatError("sound has no format chunk")
    if data_range is None:
        raise SoundFormatError("sound has no data chunk")
    channels, rate, bits, byte_rate = fields
    return Clip(
        channels,
        rate,
        bits,
        byte_rate,
        bytes(blob[data_range[0] : data_range[1]]),
        parse_descriptor(descriptor),
        len(blob),
        riff_size,
        trailing,
    )


def to_wav(clip):
    block_align = clip.channels * clip.bits // 8
    format_chunk = struct.pack(
        "<HHIIHH",
        sound.PCM_FORMAT,
        clip.channels,
        clip.playback_rate,
        clip.playback_rate * block_align,
        block_align,
        clip.bits,
    )
    body = b"WAVEfmt " + struct.pack("<I", len(format_chunk)) + format_chunk
    body += b"data" + struct.pack("<I", len(clip.pcm)) + clip.pcm + bytes(len(clip.pcm) & 1)
    return b"RIFF" + struct.pack("<I", len(body)) + body


def decode_all(loaded):
    clips = {}
    for library_name, parsed in loaded["libraries"].items():
        for (kind, resource_id), entry in parsed["resources"].items():
            if kind != "SND":
                continue
            try:
                clips[f"{library_name}:{resource_id}"] = parse_wav(entry["payload"], entry["descriptor"])
            except SoundFormatError as error:
                raise SoundFormatError(f"{library_name} {entry['storage']}: {error}") from error
    return clips


def lip_sync_evidence(loaded):
    found = []
    for library_name, parsed in loaded["libraries"].items():
        for (kind, resource_id), entry in parsed["resources"].items():
            root = entry["storage"].split("/")[0]
            if root == LIP_SYNC_ROOT or root not in RESOURCE_ROOTS:
                found.append((library_name, entry["storage"], "root"))
            if entry["payload_stream"].lower().endswith(LIP_SYNC_EXTENSION):
                found.append((library_name, entry["storage"], "stream"))
            for stream in (entry["payload"], entry["descriptor"] or b""):
                if any(marker in stream for marker in LIP_SYNC_MARKERS):
                    found.append((library_name, entry["storage"], "marker"))
    return found


def midi_evidence(loaded):
    found = []
    for library_name, parsed in loaded["libraries"].items():
        for (kind, resource_id), entry in parsed["resources"].items():
            stream = entry["payload_stream"].lower()
            if stream.endswith(MIDI_EXTENSIONS) or entry["payload"][:4] == MIDI_MAGIC:
                found.append((library_name, entry["storage"]))
    return found
