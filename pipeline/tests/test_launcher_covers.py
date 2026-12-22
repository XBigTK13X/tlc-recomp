import os

from PIL import Image

from pipeline import launcher_covers


def make_directories(tmp_path):
    cover_directory = os.path.join(str(tmp_path), "cover")
    output_directory = os.path.join(str(tmp_path), "retail")
    os.makedirs(cover_directory)
    os.makedirs(output_directory)
    return cover_directory, output_directory


def test_covers_are_written_for_listed_games_only(tmp_path):
    cover_directory, output_directory = make_directories(tmp_path)
    Image.new("RGB", (1200, 600), (200, 40, 40)).save(os.path.join(cover_directory, "alpha.jpeg"))
    Image.new("RGBA", (64, 64)).save(os.path.join(cover_directory, "beta.png"))
    Image.new("RGB", (64, 64)).save(os.path.join(cover_directory, "unbuilt.jpeg"))
    covered = launcher_covers.sync_covers(cover_directory, output_directory, {"alpha", "beta", "gamma"})
    assert covered == ["alpha", "beta"]
    assert sorted(os.listdir(output_directory)) == ["alpha.cover", "beta.cover"]
    with Image.open(os.path.join(output_directory, "alpha.cover")) as cover:
        assert cover.format == "JPEG"
        assert cover.size == (500, 250)


def test_missing_cover_directory_removes_old_covers(tmp_path):
    _cover_directory, output_directory = make_directories(tmp_path)
    for file_name in ["alpha.cover", "alpha.tlczip"]:
        with open(os.path.join(output_directory, file_name), "wb") as handle:
            handle.write(b"old")
    missing_directory = os.path.join(str(tmp_path), "missing")
    assert launcher_covers.sync_covers(missing_directory, output_directory, {"alpha"}) == []
    assert os.listdir(output_directory) == ["alpha.tlczip"]
