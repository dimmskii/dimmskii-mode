#!/usr/bin/env python3
"""Lists vanilla's ped attractors (the spots inside models where the game puts people: the DANCERs and
BARGUYs of the bars, the pizza places' FBOOTHL / FBOOTHR / PCHAIR / PCUSTOM seats and queues, SHOPPERs
...) in world coordinates, from your own GTA:SA folder (PC v1.0). No script has them: they're 2d effects
in the models (gtamods.com/wiki/2d_Effect_(RW_Section)), placed by the IPL files.

  python3 tools/seed/seed_attractors.py "/path/to/GTA San Andreas" [--all] [out.csv]
  py tools\\seed\\seed_attractors.py "C:\\...\\GTA San Andreas"                        (Windows)

Writes attractors.csv here (script, type, x, y, z, heading, interior, model): positions only. By
default those with a script name inside interiors; --all: every attractor, the streets' too.
"""
import csv
import math
import os
import struct
import sys

PLUGIN_2DFX = struct.pack("<I", 0x0253F2F8)
TYPES = ["atm", "seat", "stop", "pizza", "shelter", "script", "look", "scripted", "park", "step"]


def img_entries(path):
    """(name, reader) of a GTA:SA IMG archive (VER2)."""
    with open(path, "rb") as f:
        magic, count = struct.unpack("<4sI", f.read(8))
        if magic != b"VER2":
            raise ValueError("not a GTA:SA IMG archive: " + path)
        directory = f.read(32 * count)
        for i in range(count):
            offset, streaming, size = struct.unpack_from("<IHH", directory, 32 * i)
            name = directory[32 * i + 8:32 * i + 32].split(b"\0")[0].decode("latin-1").lower()
            if name.endswith((".dff", ".ipl")):
                f.seek(offset * 2048)
                yield name, f.read((size or streaming) * 2048)


def attractors(dff):
    """The ped attractors of a model: (type, use direction, script name, position)."""
    at = dff.find(PLUGIN_2DFX)
    while at >= 0:
        if at + 16 <= len(dff):
            size, _, count = struct.unpack_from("<III", dff, at + 4)
            end, p = at + 12 + size, at + 16
            if end <= len(dff) and count < 1000:
                for _ in range(count):
                    if p + 20 > end:
                        break
                    x, y, z, kind, length = struct.unpack_from("<fffII", dff, p)
                    p += 20
                    if kind == 3 and length == 56 and p + 56 <= end:
                        v = struct.unpack_from("<i9f8si", dff, p)
                        yield v[0], v[4:7], v[10].split(b"\0")[0].decode("latin-1"), (x, y, z)
                    p += length
        at = dff.find(PLUGIN_2DFX, at + 4)


def rotate(q, v):
    """v turned by an IPL rotation (the files hold the inverse: CFileLoader negates x, y, z)."""
    x, y, z, w = -q[0], -q[1], -q[2], q[3]
    tx, ty, tz = 2 * (y * v[2] - z * v[1]), 2 * (z * v[0] - x * v[2]), 2 * (x * v[1] - y * v[0])
    return (v[0] + w * tx + y * tz - z * ty, v[1] + w * ty + z * tx - x * tz, v[2] + w * tz + x * ty - y * tx)


def walk(folder, ext):
    for base, _, files in os.walk(folder):
        for name in files:
            if name.lower().endswith(ext):
                yield os.path.join(base, name)


def sections(path):
    """(section, fields) of each line of a text IDE / IPL."""
    section = None
    with open(path, encoding="latin-1") as f:
        for line in f:
            line = line.split("#")[0].strip()
            if not line:
                continue
            if line.lower() == "end":
                section = None
            elif section is None:
                section = line.lower()
            else:
                yield section, [v.strip() for v in line.split(",")]


def find(folder, *parts):
    for part in parts:
        folder = next((os.path.join(folder, e) for e in os.listdir(folder) if e.lower() == part), None) if folder else None
    return folder


def main():
    args = [a for a in sys.argv[1:] if a != "--all"]
    if not args or len(args) > 2:
        sys.exit(__doc__)
    game, out = args[0], args[1] if len(args) > 1 else "attractors.csv"
    maps = find(game, "data", "maps")
    if not maps:
        sys.exit("No data/maps in " + game)

    names = {}
    for path in walk(os.path.dirname(maps), ".ide"):
        for section, f in sections(path):
            if section in ("objs", "tobj", "anim") and len(f) > 2 and f[0].isdigit():
                names[int(f[0])] = f[1].lower()

    placed = []  # (model id, position, rotation, interior)
    for path in walk(maps, ".ipl"):
        for section, f in sections(path):
            if section == "inst" and len(f) >= 10:
                placed.append((int(f[0]), tuple(map(float, f[3:6])), tuple(map(float, f[6:10])), int(f[2]) & 0xFF))

    effects = {}
    for archive in ("gta3.img", "gta_int.img"):
        path = find(game, "models", archive)
        if not path:
            print("No models/" + archive)
            continue
        for name, data in img_entries(path):
            if name.endswith(".dff"):
                found = list(attractors(data))
                if found:
                    effects[name[:-4]] = found
            elif data[:4] == b"bnry":
                count, start = struct.unpack_from("<I", data, 4)[0], struct.unpack_from("<I", data, 28)[0]
                for i in range(count):
                    v = struct.unpack_from("<7f3i", data, start + 40 * i)
                    placed.append((v[7], v[:3], v[3:7], v[8] & 0xFF))

    rows = set()
    for model, pos, rot, interior in placed:
        for kind, use, script, at in effects.get(names.get(model), ()):
            if "--all" not in sys.argv and (interior == 0 or not script):
                continue
            p, d = rotate(rot, at), rotate(rot, use)
            rows.add((script, TYPES[kind] if 0 <= kind < len(TYPES) else str(kind), round(pos[0] + p[0], 3), round(pos[1] + p[1], 3),
                      round(pos[2] + p[2], 3), round(math.degrees(math.atan2(-d[0], d[1])) % 360, 1), interior, names[model]))
    with open(out, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["script", "type", "x", "y", "z", "heading", "interior", "model"])
        w.writerows(sorted(rows))
    counts = {}
    for r in rows:
        counts[r[0] or "(none)"] = counts.get(r[0] or "(none)", 0) + 1
    print("%d models with attractors, %d placed models, %d attractors -> %s" % (len(effects), len(placed), len(rows), out))
    print(", ".join("%s %d" % (k, n) for k, n in sorted(counts.items())))


if __name__ == "__main__":
    main()
