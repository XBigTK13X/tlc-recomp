import io

import olefile


class CompoundFileError(ValueError):
    pass


class CompoundFile:
    def __init__(self, data, description):
        self.description = description
        try:
            self.ole = olefile.OleFileIO(io.BytesIO(data), raise_defects=olefile.DEFECT_INCORRECT)
        except OSError as error:
            raise CompoundFileError(f"{description}: not a compound file: {error}") from error

    def streams(self):
        return ["/".join(entry) for entry in self.ole.listdir(streams=True, storages=False)]

    def storages(self):
        return ["/".join(entry) for entry in self.ole.listdir(streams=False, storages=True)]

    def read(self, path):
        if self.ole.get_type(path) != olefile.STGTY_STREAM:
            raise CompoundFileError(f"{self.description}: missing stream {path}")
        return self.ole.openstream(path).read()
