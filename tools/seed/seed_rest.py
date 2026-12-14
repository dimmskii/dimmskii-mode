#!/usr/bin/env python3
"""Seeds where dimmskii-peds' pedestrians sit and lie down, from your own GTA:SA folder (PC v1.0; needs
numpy). Writes the Lua table that tools/convert/to_maps.lua turns into [data]/dimmskii-data-peds:

  python3 tools/seed/seed_rest.py "/path/to/GTA San Andreas" [folder for the table]

then the tools/convert/to_maps.lua command it prints.

Seats, steps and lawns: vanilla's outdoor ped attractors of those types (seed_attractors.py), each put on
the ground the game's collision has there; left out where there's no ground or nothing to sit on.
Towels: vanilla has no places for them (its beach people lie down where they appear: on a beach surface,
CPopulation::AddToPopulation), so these are ours: spots on those surfaces 3-14 m from the beaches'
footpaths (dimmskii-retaildata's NODES*.DAT), off the paths, even and apart, with a random heading (the
same every run) and the sand's slope. Positions only.
"""
import collections
import glob
import math
import os
import random
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import places  # noqa: E402
from seed_attractors import TYPES, attractors, find, rotate, sections, walk  # noqa: E402

KINDS = {"seat": "seat", "step": "step", "park": "grass"}
CELL = 8


def img(path):
    with open(path, "rb") as f:
        count = struct.unpack("<4sI", f.read(8))[1]
        directory = f.read(32 * count)
        for i in range(count):
            offset, streaming, size = struct.unpack_from("<IHH", directory, 32 * i)
            name = directory[32 * i + 8:32 * i + 32].split(b"\0")[0].decode("latin-1").lower()
            if name.endswith((".dff", ".ipl", ".col")):
                f.seek(offset * 2048)
                yield name, f.read((size or streaming) * 2048)


def collisions(c, out):
    """name -> (boxes, vertices, faces with their surface) of a COL archive (versions 1-3)."""
    p = 0
    while p + 32 <= len(c) and c[p:p + 3] == b"COL":
        version, size = c[p + 3:p + 4], struct.unpack_from("<I", c, p + 4)[0]
        name, q, boxes = c[p + 8:p + 30].split(b"\0")[0].decode("latin-1").lower(), p + 32, []
        if version == b"L":
            q += 40
            q += 4 + 20 * struct.unpack_from("<I", c, q)[0]
            q += 4 + 24 * struct.unpack_from("<I", c, q)[0]
            count, q = struct.unpack_from("<I", c, q)[0], q + 4
            for _ in range(count):
                boxes.append(struct.unpack_from("<6f", c, q))
                q += 28
            count, q = struct.unpack_from("<I", c, q)[0], q + 4
            vertices = np.frombuffer(c, "<f4", 3 * count, q).reshape(-1, 3)
            q += 12 * count
            count, q = struct.unpack_from("<I", c, q)[0], q + 4
            faces = np.frombuffer(c, "<u4", 4 * count, q).reshape(-1, 4)
        else:
            _, nb, nf = struct.unpack_from("<HHH", c, q + 40)
            at = struct.unpack_from("<6I", c, q + 52)
            boxes = [struct.unpack_from("<6f", c, p + 4 + at[1] + 28 * i) for i in range(nb)]
            vertices, faces = np.zeros((0, 3)), np.zeros((0, 4), int)
            if nf:
                r = np.frombuffer(c, np.dtype([("a", "<u2", 3), ("m", "u1"), ("l", "u1")]), nf, p + 4 + at[4])
                faces = np.column_stack([r["a"].astype(int), r["m"]])
                vertices = np.frombuffer(c, "<i2", 3 * (faces[:, :3].max() + 1), p + 4 + at[3]).reshape(-1, 3) / 128.0
        out[name] = (boxes, vertices.astype(float), faces.astype(int))
        p += 8 + size


class World:
    """The outdoor map's collision: heights(x, y) -> [(z, surface), ...], lowest first."""

    def __init__(self, cols, placed, names):
        tris, surfaces = [], []
        for model, pos, rot, interior in placed:
            col = cols.get(names.get(model))
            if interior != 0 or not col:
                continue
            boxes, v, f = col
            m = np.array([rotate(rot, axis) for axis in ((1, 0, 0), (0, 1, 0), (0, 0, 1))]).T
            if len(f):
                tris.append((v @ m.T + pos)[f[:, :3]])
                surfaces.append(f[:, 3])
            for b in boxes:
                c = np.array([[b[3 * (i & 1)], b[1 + 3 * (i >> 1 & 1)], b[2 + 3 * (i >> 2 & 1)]] for i in range(8)]) @ m.T + pos
                tris.append(c[np.array([[4, 5, 7], [4, 7, 6], [0, 1, 3], [0, 3, 2]])])
                surfaces.append(np.full(4, 255))
        self.t, self.s = np.concatenate(tris).astype(np.float32), np.concatenate(surfaces)
        lo = np.floor(self.t.min(1)[:, :2] / CELL).astype(int)
        hi = np.floor(self.t.max(1)[:, :2] / CELL).astype(int)
        self.cells = collections.defaultdict(list)
        for k in range(len(self.t)):
            for i in range(lo[k, 0], hi[k, 0] + 1):
                for j in range(lo[k, 1], hi[k, 1] + 1):
                    self.cells[i, j].append(k)

    def heights(self, x, y):
        ks = self.cells.get((math.floor(x / CELL), math.floor(y / CELL)))
        if not ks:
            return []
        a, b, c = (self.t[ks][:, i] for i in range(3))
        with np.errstate(all="ignore"):
            d = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1])
            l1 = ((b[:, 1] - c[:, 1]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (y - c[:, 1])) / d
            l2 = ((c[:, 1] - a[:, 1]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (y - c[:, 1])) / d
            l3 = 1 - l1 - l2
            z = l1 * a[:, 2] + l2 * b[:, 2] + l3 * c[:, 2]
            ok = (abs(d) > 1e-6) & (l1 >= -0.001) & (l2 >= -0.001) & (l3 >= -0.001)
        return sorted((float(z[i]), int(self.s[ks[i]])) for i in np.nonzero(ok)[0])


def seats(world, spots):
    """The attractors that work: (kind, x, y, ground, heading, 0, 0)."""
    for kind, x, y, z, heading in spots:
        fx, fy = -math.sin(math.radians(heading)), math.cos(math.radians(heading))
        hits = world.heights(x, y)
        under, over = [h[0] for h in hits if h[0] <= z + 0.35], [h[0] for h in hits if h[0] > z + 0.35]
        if not under or (over and over[0] - under[-1] < 1.9):
            continue
        ground = under[-1]
        if kind != "grass":
            # What's sat on: the top of what is 0.3-0.5 m behind. Some models' spots hang metres over their
            # seats (the game drops people to the ground all the same): those need a real seat there.
            if z - ground > 3.5:
                continue
            lo, hi = (0.08, 0.6) if kind == "step" else (0.15, 0.95) if 0.1 < z - ground < 1.2 else (0.33, 0.65)
            if not any(lo < h[0] - ground < hi for d in (0.3, 0.4, 0.5) for h in world.heights(x - fx * d, y - fy * d)):
                continue
        yield kind, x, y, ground, heading, 0, 0


def towels(world, nodes, beach):
    rng = random.Random(7)
    paths, taken = collections.defaultdict(list), collections.defaultdict(list)
    for n in nodes:
        paths[int(n[0] // 10), int(n[1] // 10)].append(n)

    def clear(of, x, y, distance):
        cx, cy = int(x // 10), int(y // 10)
        return all(math.hypot(p[0] - x, p[1] - y) > distance for i in (-1, 0, 1) for j in (-1, 0, 1) for p in of[cx + i, cy + j])

    ring = ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (0.7, 0.7), (-0.7, -0.7), (0.7, -0.7), (-0.7, 0.7))
    for n in nodes:
        hits = world.heights(n[0], n[1])
        if not hits or hits[-1][1] not in beach:
            continue
        for _ in range(6):
            angle, d = rng.random() * 2 * math.pi, rng.uniform(3, 14)
            x, y = n[0] + math.cos(angle) * d, n[1] + math.sin(angle) * d
            around = [(world.heights(x + dx, y + dy) or [(0, -1)])[-1] for dx, dy in ring]
            z = around[0][0]
            if not 1 < z < 12 or any(h[1] not in beach or abs(h[0] - z) > 0.35 for h in around):
                continue  # in the sea, up on something, or not even sand
            if not clear(paths, x, y, 2.2) or not clear(taken, x, y, 7):
                continue
            taken[int(x // 10), int(y // 10)].append((x, y))
            heading = round(rng.uniform(0, 360), 1)
            north = math.degrees(math.atan2(around[3][0] - around[4][0], 2))
            east = math.degrees(math.atan2(around[1][0] - around[2][0], 2))
            s, c = math.sin(math.radians(heading)), math.cos(math.radians(heading))
            yield "towel", x, y, z, heading, north * c - east * s, -(east * c + north * s)
            break


def main():
    game, out = places.source(__doc__), places.tables()
    maps = find(game, "data", "maps")
    names, placed, effects, cols = {}, [], {}, {}
    for path in walk(os.path.dirname(maps), ".ide"):
        for section, f in sections(path):
            if section in ("objs", "tobj", "anim") and len(f) > 2 and f[0].isdigit():
                names[int(f[0])] = f[1].lower()
    for path in walk(maps, ".ipl"):
        for section, f in sections(path):
            if section == "inst" and len(f) >= 10:
                placed.append((int(f[0]), tuple(map(float, f[3:6])), tuple(map(float, f[6:10])), int(f[2]) & 0xFF))
    for name, data in img(find(game, "models", "gta3.img")):
        if name.endswith(".dff"):
            found = list(attractors(data))
            if found:
                effects[name[:-4]] = found
        elif name.endswith(".col"):
            collisions(data, cols)
        elif data[:4] == b"bnry":
            count, start = struct.unpack_from("<I", data, 4)[0], struct.unpack_from("<I", data, 28)[0]
            for i in range(count):
                v = struct.unpack_from("<7f3i", data, start + 40 * i)
                placed.append((v[7], v[:3], v[3:7], v[8] & 0xFF))

    spots = set()
    for model, pos, rot, interior in placed:
        for kind, use, _, at in effects.get(names.get(model), ()) if interior == 0 else ():
            if TYPES[kind] in KINDS:
                p, d = rotate(rot, at), rotate(rot, use)
                spots.add((KINDS[TYPES[kind]], *(round(pos[i] + p[i], 3) for i in range(3)), round(math.degrees(math.atan2(-d[0], d[1])) % 360, 1)))

    surfaces = [line.split() for line in open(os.path.join(game, "data", "surfinfo.dat"), encoding="latin-1")
                if line.strip() and not line.startswith("#")]
    beach = {i for i, f in enumerate(s for s in surfaces if len(s) > 5) if f[12] == "1"}
    nodes = []
    for path in sorted(glob.glob(os.path.join(glob.escape(places.DIMMSKII), "dimmskii-retaildata", "data", "**", "*.*"), recursive=True)):
        if os.path.basename(path).lower().startswith("nodes"):
            data = open(path, "rb").read()
            count, vehicles = struct.unpack_from("<2I", data)
            nodes += [tuple(v / 8 for v in struct.unpack_from("<3h", data, 28 + 28 * i)) for i in range(vehicles, count)]
    if not nodes:
        sys.exit("No NODES*.DAT in dimmskii-retaildata/data (docs/setup.md): they say where the beaches' footpaths are")

    world = World(cols, placed, names)
    rows = list(seats(world, sorted(spots))) + list(towels(world, nodes, beach))
    with open(os.path.join(out, "restspots.lua"), "w") as f:
        f.write("-- Seeded by tools/seed/seed_rest.py (positions).\nRestSpots = {\n")
        for row in rows:
            f.write('    { kind = "%s", x = %.3f, y = %.3f, z = %.3f, heading = %.1f, pitch = %.1f, roll = %.1f, enabled = true },\n' % row)
        f.write("}\n")
    print(", ".join("%s %d" % k for k in collections.Counter(r[0] for r in rows).items()), "of %d attractors" % len(spots))
    places.to_maps(out, "rest")


if __name__ == "__main__":
    main()
