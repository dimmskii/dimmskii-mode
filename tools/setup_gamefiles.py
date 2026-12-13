#!/usr/bin/env python3
"""Copies every Rockstar file ProjectVana needs from your own GTA:SA install (PC v1.0) into the
resources (docs/setup.md, step 3). Rockstar's files: copied at setup, never committed. Runs on Windows
and Linux (Python 3, nothing to install); file names are matched without regard to case.

Usage:
  python3 tools/setup_gamefiles.py "/path/to/GTA San Andreas"                 the game's files
  python3 tools/setup_gamefiles.py "/path/to/GTA San Andreas" --converters    also the converters' inputs
On Windows:  py tools\\setup_gamefiles.py "C:\\Program Files (x86)\\Rockstar Games\\GTA San Andreas"

Run it from anywhere; it writes next to itself ([vana]/...). Already copied files are replaced.
"""
import os
import shutil
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
VANA = os.path.dirname(HERE)

# (from, in the game folder) -> (to, in [vana]): the files the game needs.
FILES = [
    ("models/hud.txd", "vana-gametextures/data/hud.txd"),
    ("models/txd/LD_BEAT.txd", "vana-gametextures/data/LD_BEAT.txd"),
    ("text/american.gxt", "vana-text/data/american.gxt"),
    ("data/shopping.dat", "vana-shops/data/shopping.dat"),
] + [("data/" + f, "vana-population/data/" + f) for f in (
    "popcycle.dat", "pedgrp.dat", "cargrp.dat", "peds.ide", "vehicles.ide", "pedstats.dat", "ped.dat", "info.zon", "map.zon")]

# Only to run the converters again (tools/convert): the data ships converted in [data].
CONVERTERS = [("data/Paths/NODES%d.DAT" % i, "vana-paths/data/NODES%d.DAT" % i) for i in range(64)] + [
    ("data/Paths/" + f, "vana-trains/data/" + f) for f in ("tracks.dat", "tracks2.dat", "tracks3.dat", "tracks4.dat")] + [
    ("data/Paths/carrec.img", "vana-air/data/carrec.img")]

RADAR_TILES = ["radar%02d.txd" % i for i in range(144)]  # 12 x 12 squares of 500 m, radar00 the north-west


def find(game, rel):
    """The file at `rel` under `game`, each path part matched without regard to case; None if missing."""
    path = game
    for part in rel.split("/"):
        exact = os.path.join(path, part)
        if os.path.exists(exact):
            path = exact
            continue
        try:
            match = next((e for e in os.listdir(path) if e.lower() == part.lower()), None)
        except OSError:
            return None
        if match is None:
            return None
        path = os.path.join(path, match)
    return path if os.path.isfile(path) else None


def img_entries(path):
    """The entries of a GTA:SA IMG archive (VER2: 8-byte header, 32-byte directory entries, 2048-byte sectors)."""
    with open(path, "rb") as img:
        magic, count = struct.unpack("<4sI", img.read(8))
        if magic != b"VER2":
            raise ValueError("not a GTA:SA IMG archive: " + path)
        directory = img.read(32 * count)
        for i in range(count):
            offset, streaming, size = struct.unpack_from("<IHH", directory, 32 * i)
            name = directory[32 * i + 8:32 * i + 32].split(b"\0")[0].decode("latin-1").lower()
            img.seek(offset * 2048)
            yield name, img.read((size or streaming) * 2048)


def copy(src, dst):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copyfile(src, dst)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 1:
        sys.exit(__doc__)
    game = args[0]
    if not os.path.isdir(game):
        sys.exit("No such folder: " + game)
    wanted = FILES + (CONVERTERS if "--converters" in sys.argv else [])
    copied, missing = 0, []
    for rel, to in wanted:
        src = find(game, rel)
        if src:
            copy(src, os.path.join(VANA, *to.split("/")))
            copied += 1
        else:
            missing.append(rel)

    # The radar tiles, out of models/gta3.img.
    img = find(game, "models/gta3.img")
    tiles = 0
    if img:
        out = os.path.join(VANA, "vana-gametextures", "data", "radar")
        os.makedirs(out, exist_ok=True)
        names = set(RADAR_TILES)
        for name, data in img_entries(img):
            if name in names:
                with open(os.path.join(out, name), "wb") as f:
                    f.write(data)
                tiles += 1
    if tiles < len(RADAR_TILES):
        missing.append("models/gta3.img (%d of %d radar tiles)" % (tiles, len(RADAR_TILES)))

    print("Copied %d files and %d radar tiles into %s" % (copied, tiles, VANA))
    if missing:
        print("Missing from %s (a modded or non-PC-1.0 install?):" % game)
        for rel in missing:
            print("  " + rel)
        print("The server runs without them; what they hold goes missing (its log says what).")
        sys.exit(1)


if __name__ == "__main__":
    main()
