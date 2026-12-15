#!/usr/bin/env python3
"""Puts every Rockstar file Dimmskii Mode needs into dimmskii-retaildata/data (docs/setup.md, step 3): copied
from your own GTA:SA install (PC v1.0), never committed. Runs on Windows and Linux (Python 3, nothing to
install); file names are matched without regard to case.

Usage:
  python3 tools/setup_gamefiles.py                                            only move the files an older
                                                                              copy of the project kept elsewhere
  python3 tools/setup_gamefiles.py "/path/to/GTA San Andreas"                 that, and copy the game's files
  python3 tools/setup_gamefiles.py "/path/to/GTA San Andreas" --converters    also the converters' inputs
On Windows:  py tools\\setup_gamefiles.py "C:\\Program Files (x86)\\Rockstar Games\\GTA San Andreas"

Run it from anywhere; it writes next to itself ([dimmskii]/...). Copying replaces files already there.
"""
import filecmp
import os
import shutil
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GROUP = os.path.dirname(HERE)
DATA = os.path.join(GROUP, "dimmskii-retaildata", "data")

POPULATION = ("popcycle.dat", "pedgrp.dat", "cargrp.dat", "peds.ide", "vehicles.ide", "pedstats.dat", "ped.dat", "info.zon", "map.zon")
TRACKS = ("tracks.dat", "tracks2.dat", "tracks3.dat", "tracks4.dat")
NODES = tuple("NODES%d.DAT" % i for i in range(64))
RADAR_TILES = tuple("radar%02d.txd" % i for i in range(144))  # 12 x 12 squares of 500 m, radar00 the north-west

# (from, in the game folder) -> (to, in dimmskii-retaildata/data): the files the game needs.
FILES = [
    ("models/hud.txd", "hud.txd"),
    ("models/txd/LD_BEAT.txd", "LD_BEAT.txd"),
    ("models/fonts.txd", "fonts.txd"),
    ("data/fonts.dat", "fonts.dat"),
    ("text/american.gxt", "american.gxt"),
    ("data/shopping.dat", "shopping.dat"),
] + [("data/" + f, f) for f in POPULATION]

# Only to run the converters again (tools/convert): the data ships converted in [data].
CONVERTERS = [("data/Paths/" + f, "Paths/" + f) for f in NODES + TRACKS + ("carrec.img",)]

# Where older versions kept them (the resources were vana-* then): (folder, files, where in
# dimmskii-retaildata/data).
OLD_PLACES = [
    ("vana-retaildata/data", tuple(to for _, to in FILES) + ("face_cj.png",), ""),
    ("vana-retaildata/data/radar", RADAR_TILES, "radar"),
    ("vana-retaildata/data/Paths", NODES + TRACKS + ("carrec.img",), "Paths"),
    ("vana-gametextures/data", ("hud.txd", "LD_BEAT.txd"), ""), ("vana-gametextures/data/radar", RADAR_TILES, "radar"),
    ("vana-map/data", ("hud.txd",), ""), ("vana-map/data/radar", RADAR_TILES, "radar"),
    ("vana-activities/data", ("LD_BEAT.txd",), ""), ("vana-text/data", ("american.gxt",), ""),
    ("vana-shops/data", ("shopping.dat",), ""), ("vana-population/data", POPULATION, ""),
    ("vana-paths/data", NODES, "Paths"), ("vana-trains/data", TRACKS, "Paths"), ("vana-air/data", ("carrec.img",), "Paths"),
    ("vana-appearance/local", ("face_cj.png",), ""),
]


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


def target(rel):
    path = os.path.join(DATA, *rel.split("/"))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    return path


def move_old():
    """The files older versions kept in other resources, moved here; their emptied folders removed."""
    moved = 0
    for folder, names, to in OLD_PLACES:
        for name in names:
            src = find(GROUP, folder + "/" + name)
            if not src:
                continue
            dst = target(to + "/" + name if to else name)
            if not os.path.exists(dst):
                shutil.move(src, dst)
                moved += 1
            elif filecmp.cmp(src, dst, shallow=False):
                os.remove(src)
            else:
                print("Left alone: %s differs from the one already in dimmskii-retaildata" % os.path.relpath(src, GROUP))
    # Only folders with nothing left in them (deepest first).
    old = {folder for folder, _, _ in OLD_PLACES} | {"vana-gametextures"}
    for folder in sorted(old, key=len, reverse=True):
        try:
            os.rmdir(os.path.join(GROUP, *folder.split("/")))
        except OSError:
            pass
    return moved


def missing_files():
    """What the game needs and dimmskii-retaildata doesn't have."""
    out = [to for _, to in FILES if not os.path.isfile(os.path.join(DATA, to))]
    tiles = sum(os.path.isfile(os.path.join(DATA, "radar", t)) for t in RADAR_TILES)
    if tiles < len(RADAR_TILES):
        out.append("radar/ (%d of %d radar tiles)" % (tiles, len(RADAR_TILES)))
    return out


def copy_from(game, wanted):
    copied = tiles = 0
    absent = []
    for rel, to in wanted:
        src = find(game, rel)
        if src:
            shutil.copyfile(src, target(to))
            copied += 1
        else:
            absent.append(rel)
    # The radar tiles, out of models/gta3.img.
    img = find(game, "models/gta3.img")
    if img:
        names = set(RADAR_TILES)
        for name, data in img_entries(img):
            if name in names:
                with open(target("radar/" + name), "wb") as f:
                    f.write(data)
                tiles += 1
    print("Copied %d files and %d radar tiles." % (copied, tiles))
    if tiles < len(RADAR_TILES):
        absent.append("models/gta3.img (%d of %d radar tiles)" % (tiles, len(RADAR_TILES)))
    if absent:
        print("Not in %s (a modded or non-PC-1.0 install?):" % game)
        for rel in absent:
            print("  " + rel)


def main():
    flags = [a for a in sys.argv[1:] if a.startswith("-")]
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    if len(args) > 1 or [f for f in flags if f != "--converters"] or ("--converters" in flags and not args):
        sys.exit(__doc__)
    if args and not os.path.isdir(args[0]):
        sys.exit("No such folder: " + args[0])
    moved = move_old()
    if moved:
        print("Moved %d files from where an older version kept them." % moved)
    if args:
        copy_from(args[0], FILES + (CONVERTERS if "--converters" in flags else []))
    missing = missing_files()
    if missing:
        print("Still missing from %s:" % DATA)
        for rel in missing:
            print("  " + rel)
        if not args:
            print('Copy them from your game: give its folder, e.g. setup_gamefiles.py "C:\\...\\GTA San Andreas"')
        print("The server runs without them; what they hold goes missing (its log says what).")
        sys.exit(1)
    print("Everything the game needs is in %s" % DATA)


if __name__ == "__main__":
    main()
