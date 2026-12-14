#!/usr/bin/env python3
"""Seeds which of a vehicle's two paint colours its model shows, so the mod garages grey out the rest.

A model's paintable parts are materials in fixed marker colours (gta-reversed, CVehicleModelInfo::
SetEditableMaterialsCB): (60, 255, 0) takes colour 1, (255, 0, 175) colour 2. Read from:

  - dimmskii-cars' own models (mods/**/*.dff), by name;
  - with a GTA: San Andreas folder: the game's own (models/gta3.img, data/vehicles.ide), by ID. Without
    one, the vanilla models already in the file are kept.

Writes dimmskii-shops/config/paint_data.lua: only models missing a colour are listed.

usage: seed_paint.py [GTA: San Andreas folder]
"""
import glob
import os
import re
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from places import DIMMSKII  # noqa: E402
from seed_attractors import find, img_entries  # noqa: E402

CLUMP, GEOMETRY_LIST, GEOMETRY, MATERIAL_LIST, MATERIAL, STRUCT = 0x10, 0x1A, 0x0F, 0x08, 0x07, 0x01
MARKERS = {(60, 255, 0): 1, (255, 0, 175): 2}


def chunks(data, at, end):
    while at + 12 <= end:
        kind, size, _ = struct.unpack_from("<III", data, at)
        yield kind, at + 12, min(at + 12 + size, end)
        at += 12 + size


def colours(dff):
    """The paint colours a model's materials take: a set of 1 and 2; None if it isn't a model."""
    out, models = set(), 0
    path = (CLUMP, GEOMETRY_LIST, GEOMETRY, MATERIAL_LIST, MATERIAL)

    def walk(at, end, depth):
        nonlocal models
        for kind, start, stop in chunks(dff, at, end):
            if depth < len(path) and kind == path[depth]:
                models += depth == 0
                walk(start, stop, depth + 1)
            elif depth == len(path) and kind == STRUCT:
                out.add(MARKERS.get(tuple(dff[start + 4:start + 7])))

    walk(0, len(dff), 0)
    return out - {None} if models else None


def main():
    args = sys.argv[1:]
    if args and os.path.isdir(os.path.join(args[0], "dimmskii-shops")):
        args = args[1:]  # it used to take the [dimmskii] folder first
    if len(args) > 1:
        sys.exit(__doc__)
    root, game = DIMMSKII, args[0] if args else None
    if game and not os.path.isdir(game):
        sys.exit("No such folder: " + game)
    out = os.path.join(root, "dimmskii-shops", "config", "paint_data.lua")

    added = {}
    for path in glob.glob(os.path.join(glob.escape(root), "dimmskii-cars", "mods", "**", "*.dff"), recursive=True):
        with open(path, "rb") as f:
            found = colours(f.read())
        if found is not None:
            added[os.path.basename(path)[:-4].lower()] = found

    vanilla = {}
    if game:
        ids = {}
        with open(find(game, "data", "vehicles.ide"), encoding="latin-1") as f:
            for line in f:
                m = re.match(r"\s*(\d+)\s*,\s*(\w+)", line)
                if m:
                    ids[m.group(2).lower()] = int(m.group(1))
        for name, data in img_entries(find(game, "models", "gta3.img")):
            if name.endswith(".dff") and name[:-4] in ids:
                found = colours(data)
                if found is not None:
                    vanilla[ids[name[:-4]]] = found
        rows = ["    [%d] = { %s, %s },\n" % (m, str(1 in c).lower(), str(2 in c).lower())
                for m, c in sorted(vanilla.items()) if c != {1, 2}]
    else:
        rows = []
        if os.path.exists(out):
            with open(out) as f:
                rows = [line for line in f if re.match(r"\s+\[\d+\] = ", line)]

    with open(out, "w") as f:
        f.write("-- Origin: vehicle models' materials via tools/seed/seed_paint.py; rerunning it overwrites edits.\n")
        f.write("-- Vehicles that don't show both paint colours: { colour 1, colour 2 }. Vanilla's by ID (only seeded\n")
        f.write("-- from a GTA folder: one not listed is taken to show both), dimmskii-cars' by name.\n")
        f.write("CarPaint = {\n")
        f.writelines(rows)
        for name, c in sorted(added.items()):
            if c != {1, 2}:
                key = name if re.match(r"^[a-z_]\w*$", name) else '["%s"]' % name
                f.write("    %s = { %s, %s },\n" % (key, str(1 in c).lower(), str(2 in c).lower()))
        f.write("}\n")
    print("added models %d, %d without both; vanilla %d read, %d without both" %
          (len(added), sum(1 for c in added.values() if c != {1, 2}), len(vanilla), len(rows)))


if __name__ == "__main__":
    main()
