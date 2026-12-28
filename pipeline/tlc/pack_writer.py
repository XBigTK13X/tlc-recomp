import json
import zipfile

from pipeline.tlc import png_writer

FIXED_TIMESTAMP = (1980, 1, 1, 0, 0, 0)
DEFLATE_LEVEL = 9
FORMAT_VERSION = 1
VORBIS_FORMAT_VERSION = 2


class PackWriter:
    def __init__(self, path):
        self.path = path
        self.entries = {}

    def _add(self, name, payload, compress):
        if name in self.entries:
            raise ValueError(f"duplicate pack entry {name}")
        self.entries[name] = (bytes(payload), compress)

    def add_bytes(self, name, payload, compress=True):
        self._add(name, payload, compress)

    def add_json(self, name, value, compress=True):
        text = json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False)
        self._add(name, text.encode("utf-8"), compress)

    def add_png(self, name, png_bytes):
        if not png_bytes.startswith(png_writer.SIGNATURE):
            raise ValueError(f"{name} is not PNG data")
        self._add(name, png_bytes, False)

    def close(self):
        with zipfile.ZipFile(self.path, "w") as archive:
            for name in sorted(self.entries):
                payload, compress = self.entries[name]
                info = zipfile.ZipInfo(name, date_time=FIXED_TIMESTAMP)
                info.create_system = 0
                info.external_attr = 0
                if compress:
                    info.compress_type = zipfile.ZIP_DEFLATED
                    archive.writestr(info, payload, compress_type=zipfile.ZIP_DEFLATED, compresslevel=DEFLATE_LEVEL)
                else:
                    info.compress_type = zipfile.ZIP_STORED
                    archive.writestr(info, payload, compress_type=zipfile.ZIP_STORED)
        self.entries = {}
