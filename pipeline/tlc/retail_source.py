import hashlib
import io
import os

import pycdlib


class RetailNotFoundError(FileNotFoundError):
    pass


class DirectorySource:
    def __init__(self, directory):
        self.description = directory
        self.names = {name.upper(): os.path.join(directory, name) for name in os.listdir(directory)}

    def has(self, name):
        return name.upper() in self.names

    def read(self, name):
        with open(self.names[name.upper()], "rb") as file_handle:
            return file_handle.read()


class TreeSource(DirectorySource):
    def __init__(self, directory, required_files):
        self.description = directory
        self.names = {}
        for relative_path in required_files:
            found = _find_relative(directory, relative_path)
            if found is not None:
                self.names[relative_path.upper()] = found


def _find_relative(directory, relative_path):
    current = directory
    for part in relative_path.split("/"):
        if not os.path.isdir(current):
            return None
        matches = [name for name in sorted(os.listdir(current)) if name.upper() == part.upper()]
        if not matches:
            return None
        current = os.path.join(current, matches[0])
    return current if os.path.isfile(current) else None


class IsoSource:
    def __init__(self, iso_path, game_directory, required_files, tree=False):
        self.description = iso_path
        self.iso = pycdlib.PyCdlib()
        self.iso.open(iso_path)
        index = self._index_tree if tree else self._index_game_directory
        self.facade_key, self.names = index(game_directory, required_files)

    def _facades(self):
        if self.iso.has_rock_ridge():
            yield "rr_path", self.iso.get_rock_ridge_facade()
        if self.iso.has_joliet():
            yield "joliet_path", self.iso.get_joliet_facade()
        yield "iso_path", self.iso.get_iso9660_facade()

    def _index_game_directory(self, game_directory, required_files):
        for facade_key, facade in self._facades():
            for directory, _subdirectories, files in self.iso.walk(**{facade_key: "/"}):
                file_map = {_clean_iso_name(name): f"{directory.rstrip('/')}/{name}" for name in files}
                if all(name in file_map for name in required_files):
                    return facade_key, file_map
        raise RetailNotFoundError(f"{self.description}: no directory holds every required {game_directory} file")

    def _index_tree(self, game_directory, required_files):
        wanted = [name.upper() for name in required_files]
        closest = wanted
        for facade_key, facade in self._facades():
            paths = {}
            for directory, _subdirectories, files in self.iso.walk(**{facade_key: "/"}):
                for name in files:
                    full_path = f"{directory.rstrip('/')}/{name}"
                    parts = full_path.strip("/").split("/")
                    paths["/".join(_clean_iso_name(part) for part in parts)] = full_path
            anchor = wanted[0]
            roots = [path[: -len(anchor)] for path in sorted(paths) if path == anchor or path.endswith("/" + anchor)]
            for root in roots:
                missing = [name for name in wanted if root + name not in paths]
                if not missing:
                    return facade_key, {name: paths[root + name] for name in wanted}
                if len(missing) < len(closest):
                    closest = missing
        missing_names = ", ".join(name for name in required_files if name.upper() in closest)
        raise RetailNotFoundError(f"{self.description}: missing {missing_names} for {game_directory}")

    def has(self, name):
        return name.upper() in self.names

    def read(self, name):
        buffer = io.BytesIO()
        self.iso.get_file_from_iso_fp(buffer, **{self.facade_key: self.names[name.upper()]})
        return buffer.getvalue()


def _clean_iso_name(name):
    return name.split(";", 1)[0].rstrip(".").upper()


def find_case_insensitive(directory, wanted):
    for name in sorted(os.listdir(directory)):
        if name.upper() == wanted.upper() and os.path.isdir(os.path.join(directory, name)):
            return os.path.join(directory, name)
    return None


def open_source(retail_path, game_directory, required_files, tree=False):
    if os.path.isfile(retail_path) and retail_path.lower().endswith(".iso"):
        return IsoSource(retail_path, game_directory, required_files, tree)
    if not os.path.isdir(retail_path):
        raise RetailNotFoundError(f"{retail_path}: not a directory or .iso")
    if tree:
        source = TreeSource(retail_path, required_files)
    else:
        nested = find_case_insensitive(retail_path, game_directory)
        source = DirectorySource(nested if nested is not None else retail_path)
    verify(source, required_files)
    return source


def verify(source, required_files):
    missing = [name for name in required_files if not source.has(name)]
    if missing:
        raise RetailNotFoundError(f"{source.description}: missing {', '.join(missing)}")


def locate(retail_path, game_directory, required_files, tree=False):
    try:
        source = open_source(retail_path, game_directory, required_files, tree)
    except RetailNotFoundError:
        return None
    return source


def read_required(source, required_files):
    return {name: source.read(name) for name in required_files}


def hash_files(file_bytes):
    return {name: hashlib.sha256(file_bytes[name]).hexdigest() for name in sorted(file_bytes)}
