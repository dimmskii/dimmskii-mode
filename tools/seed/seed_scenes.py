#!/usr/bin/env python3
"""Seeds dimmskii-scenes' scenes from the original scripts (https://github.com/Almamu/sa_scm_sources: a
local clone): the lowrider meet (oddjobs/mini_games/lowr.sc), and the staff of the bars, strip clubs and
casinos (misc/bar_ambience.sc, Strip_ambience.sc, casino_ambience.sc, with People/Bar_Staff.sc's round).
Writes the old-style Lua table that tools/convert/to_maps.lua turns into [data]/dimmskii-data-scenes:

  python3 tools/seed/seed_scenes.py /path/to/sa_scm_sources [folder for the table]

then the tools/convert/to_maps.lua command it prints.

What's read from lowr.sc: the cars' and standing peds' positions and headings (load_car_* / load_ped_*),
the cars' models, colours and hydraulics and how often each bounces (meet_jump_timer), the peds'
models, who sits in which car, the tough ones (tough_dm: every 4th) and each standing ped's
animations (its CASE in the meet's loop: the LOWRIDER block's raps and leans, PED's chat). The
staff: each bar's four ADD_ATTRACTOR points (middle, two ends, the drinks) and the bouncers'. Facts
only: nothing of the script is copied.

Ours: the crowds (CROWDS below). Vanilla's dancers and bar customers stand at attractors inside the
interiors' models, which no script names (tools/seed/seed_attractors.py reads them from a game
folder); until then these are put on floor the scripts show is open. Their animations are vanilla's
(Attractors/DANCER.sc, BARGUY.sc, PCUSTOM.sc). Ours: the rival in the middle car is `important` (it's the
contest's opponent), and the chat pairs (TASK_CHAT_WITH_CHAR) play IDLE_chat and their rap in turn.
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import places  # noqa: E402

CAR_MODELS = {"REMINGTN": 534, "SAVANNA": 567}
PED_MODELS = {"VLA1": 114, "VLA2": 115, "VLA3": 116, "HFYST": 41, "BFYPRO": 63}  # peds.ide ids (VLA: Varrios Los Aztecas)


STAFF_MODELS = {"VWFYCRP": 172, "VWFYWAI": 214, "VWFYWA2": 263, "BMYBOUN": 163, "WMYBOUN": 164, "VMAFF1": 124, "VMAFF2": 125, "VMAFF3": 126}

# entry/exit name -> scene id, interior, radius, what it is
PLACES = {
    "BAR1": ("bar1", 17, 40, "the Alhambra and the other BAR1 clubs"),
    "BAR2": ("bar2", 11, 40, "Ten Green Bottles and the other BAR2 bars"),
    "UFOBAR": ("ufobar", 18, 40, "the Lil' Probe Inn"),
    "LASTRIP": ("lastrip", 2, 40, "the Pig Pen's staff"),
    "STRIP2": ("strip2", 3, 40, "the desert and Las Venturas strip clubs' staff"),
    "TRICAS": ("tricas", 10, 100, "the Four Dragons' bar staff and bouncers"),
    "MAFCAS": ("mafcas", 1, 100, "Caligula's bar staff and bouncers"),
    "CASINO2": ("casino2", 12, 60, "the small casinos' bar staff and bouncer"),
}

# Ours: who else is there. (model, x, y, z, heading, what they do); dance: DANCER's moves for the model.
# Where: vanilla's ped attractors (seed_attractors.py: DANCER, BARGUY, FBOOTHL / R, PCHAIR, PCUSTOM), on the floor's height;
# which of them are taken, and by whom, is ours (vanilla picks as it goes). bar2's dancers and talker and ufobar's
# pool watcher and dancers stand on floor the scripts show is open: there are no attractors for them.
BAR1_Z, BAR2_Z, UFO_Z, PIZZA_Z = 999.68, 997.77, 26.77, 1000.53
# Seated ones: where sitting down leaves them (the root's way in FF_Sit_In_L / _R, 1.01 m to that side, and FF_Sit_In, 0.95 m
# ahead), on top of the seat (its collision: 0.41 m up for CJ_PIZZA_CHAIR2's bench, 0.52 m for CJ_PIZZA_CHAIR).
BENCH_Z, CHAIR_Z = PIZZA_Z + 0.41, PIZZA_Z + 0.52
CROWDS = {
    "bar1": [
        (98, 483.315, -9.008, BAR1_Z, 197, "dance"), (91, 483.643, -17.665, BAR1_Z, 259.7, "dance"), (22, 484.679, -11.6, BAR1_Z, 32, "dance"),
        (40, 486.48, -18.031, BAR1_Z, 80.4, "dance"), (93, 488.535, -8.088, BAR1_Z, 220.6, "dance"), (46, 489.739, -16.916, BAR1_Z, 111.3, "dance"),
        (101, 490.374, -10.493, BAR1_Z, 32, "dance"), (41, 491.837, -13.826, BAR1_Z, 80.4, "dance"),
        (20, 499.449, -22.369, BAR1_Z, 270.4, "drink"), (12, 499.457, -20.482, BAR1_Z, 270.4, "drink"),
    ],
    "bar2": [
        (48, 500.0, -71.5, BAR2_Z, 250, "dance"), (41, 499.9, -73.4, BAR2_Z, 300, "dance"), (13, 501.7, -74.3, BAR2_Z, 5, "dance"),
        (21, 495.197, -75.543, BAR2_Z, 180.4, "drink"), (100, 499.875, -75.649, BAR2_Z, 170.4, "drink"),
        (22, 508.3, -84.8, BAR2_Z, 90, "chat"),
    ],
    "ufobar": [
        (162, -224.984, 1402.799, UFO_Z, 273.2, "drink"), (202, -224.984, 1404.475, UFO_Z, 273.2, "drink"), (159, -222.936, 1409.59, UFO_Z, 177.5, "served"), # round the corner: not on the barkeeper's line
        (157, -227.6, 1396.4, UFO_Z + 0.59, 270, "chat"), # by the pool table, on its raised floor
        (151, -227.8, 1406.6, UFO_Z + 0.2, 200, "dance"), (34, -227.8, 1407.7, UFO_Z + 0.2, 190, "dance"), # the low platform by the wall
    ],
    "fdpiza": [
        (101, 368.356, -124.485, BENCH_Z, 180, "eat"), (41, 368.356, -126.37, BENCH_Z, 0, "eat"), # two booths, across the table
        (22, 378.988, -129.414, BENCH_Z, 0, "eat"), (12, 378.988, -127.521, BENCH_Z, 180, "eat"),
        (46, 372.939, -125.716, CHAIR_Z, 270, "eat"), (91, 374.967, -125.643, CHAIR_Z, 90, "eat"), # a table for two
        (20, 377.206, -119.303, PIZZA_Z, 0, "chat"), # waiting at the till
    ],
}
# Scenes with no staff of their own here (dimmskii-shops has the counter): name, interior, middle, radius.
OWN_PLACES = {"fdpiza": (5, 373.5, -122.0, PIZZA_Z, 40, "the Well Stacked Pizza places' customers")}
FEMALE = {12, 13, 40, 41, 91, 93, 151, 157}


def dance(model):
    """DANCER.sc: which moves and how long each, by the ped's model number."""
    ms = model * (1500 if model < 10 else 150 if model < 100 else 15)
    moves = "abc" if model % 2 else "bcd" if model in FEMALE else "cda"
    return ",".join("DANCING/dnce_M_" + m for m in moves), ms


def staff_scenes(root):
    """{ entry/exit name: [ped, ...] } from the three ambience scripts."""
    out = {}
    for name in ("bar_ambience.sc", "Strip_ambience.sc", "casino_ambience.sc"):
        text = open(os.path.join(root, "main", "misc", name), encoding="latin-1").read()
        place, points = None, {}
        for line in text.splitlines():
            line = line.split("//")[0]
            m = re.search(r"IF \$\w+ = &(\w+)", line)
            if m:
                place, points = m.group(1), {}
            m = re.search(r"ADD_ATTRACTOR\s+(-?[\d.]+)\s+(-?[\d.]+)\s+(-?[\d.]+)\s+(-?[\d.]+)\s+-?[\d.]+\s+(\w+)\s+iScript_Attractor\[(\d+)\]", line)
            if m:
                points[int(m.group(6))] = tuple(float(v) for v in m.groups()[:4]) + (m.group(5),)
            m = re.search(r"CREATE_CHAR_AT_ATTRACTOR\s+\w+\s+(\w+)\s+iScript_Attractor\[(\d+)\]", line)
            if not m or int(m.group(2)) not in points:
                continue  # (the later ones put a dead bouncer back)
            model, at = STAFF_MODELS[m.group(1)], int(m.group(2))
            peds = out.setdefault(place, [])
            if "Bouncer" in points[at][4]:
                peds.append({"role": "bouncer", "model": model, "at": points[at]})
            else:
                first = at - at % 4
                peds.append({"role": "barkeeper", "model": model, "at": points[at],
                             "middle": points.get(first), "ends": [points[i] for i in (first + 1, first + 2) if i in points],
                             "drinks": points.get(first + 3)})
    return out


def barkeeper_stops(keeper, customers):
    """Bar_Staff.sc's round: idle at the middle and the ends; for a customer, take the order across the
    bar, fetch the drink, bring it. Customers are where along the bar (x, y on the keeper's side)."""
    idle, stops = ("BAR/Barserve_in,BAR/Barserve_loop", 10000), []
    places = [p for p in [keeper["middle"]] + keeper["ends"] if p]
    queue = list(customers)
    for p in places:
        stops.append((p, idle[0], idle[1]))
        if keeper["drinks"]:
            if queue:
                x, y = queue.pop(0)
                at = (x, y, p[2], keeper["at"][3])
                stops.append((at, "BAR/Barserve_order", 3000))
                stops.append((keeper["drinks"], "BAR/Barserve_bottle,BAR/Barserve_glass", 4500))
                stops.append((at, "BAR/Barserve_give", 3000))
            elif p is places[0]:
                stops.append((keeper["drinks"], "BAR/Barserve_bottle", 3000))
    return stops


def place_scene(sid, interior, radius, note, x, y, z, peds):
    out = ["    %s = {" % sid,
           '        id = "%s", x = %.4f, y = %.4f, z = %.4f, interior = %d, radius = %d, enabled = true,' % (sid, x, y, z, interior, radius),
           '        note = "%s",' % note, "        cars = {},", "        peds = {"]
    for i, p in enumerate(peds, 1):
        fields = ['id = "%s.ped.%d"' % (sid, i), "x = %.4f, y = %.4f, z = %.4f, heading = %.1f" % p["at"][:4], "model = %d" % p["model"],
                  'anims = %s' % ('"%s"' % p["anims"] if p.get("anims") else "nil"), "animMs = %s" % p.get("animMs", "nil"),
                  "important = %s" % ("true" if p.get("important") else "false"), "tough = %s" % ("true" if p.get("tough") else "false"),
                  "panic = %s" % ('"%s"' % p["panic"] if p.get("panic") else "nil"), "seat = 0", 'note = "%s"' % p["note"]]
        if p.get("stops"):
            fields.append("stops = { %s }" % ", ".join('{ x = %.4f, y = %.4f, z = %.4f, heading = %.1f, anims = "%s", ms = %d }' % (a[0], a[1], a[2], a[3] % 360, an, ms)
                                                         for a, an, ms in p["stops"]))
        out.append("            { %s }," % ", ".join(fields))
    return out + ["        },", "    },"]


def all_places(root):
    out = []
    staff = staff_scenes(root)
    for name, (sid, interior, radius, note) in PLACES.items():
        crowd, peds = CROWDS.get(sid, []), []
        for k in staff[name]:
            if k["role"] == "bouncer":
                peds.append({"at": k["at"], "model": k["model"], "tough": True, "note": "bouncer (vanilla's post)",
                             "anims": "COP_AMBIENT/Coplook_loop,COP_AMBIENT/Coplook_think,COP_AMBIENT/Coplook_loop,COP_AMBIENT/Coplook_shake"})
                continue
            # The customers' places along the bar, on the keeper's side of it.
            along_y = len({round(p[0]) for p in [k["middle"]] + k["ends"] if p}) == 1
            x0, y0 = k["at"][0], k["at"][1]
            customers = [(x0, c[2]) if along_y else (c[1], y0) for c in crowd if c[5] == "drink"]
            peds.append({"at": k["at"], "model": k["model"], "important": True, "panic": "handsup", "note": "barkeeper (vanilla's round)",
                         "stops": barkeeper_stops(k, customers)})
        peds += crowd_peds(crowd)
        x = sum(p["at"][0] for p in peds) / len(peds)
        y = sum(p["at"][1] for p in peds) / len(peds)
        out += place_scene(sid, interior, radius, note, x, y, peds[0]["at"][2], peds)
    for sid, (interior, x, y, z, radius, note) in OWN_PLACES.items():
        out += place_scene(sid, interior, radius, note, x, y, z, crowd_peds(CROWDS[sid]))
    return out


def crowd_peds(crowd):
    peds = []
    for model, x, y, z, heading, what in crowd:
        ped = {"at": (x, y, z, heading), "model": model, "note": "ours: " + what}
        if what == "dance":
            ped["anims"], ped["animMs"] = dance(model)
        elif what in ("drink", "served"):
            ped["anims"] = "BAR/Barcustom_loop,BAR/dnk_stnd%s_loop" % ("F" if model in FEMALE else "M")
            ped["animMs"] = 15000
        elif what == "eat":  # FBOOTHL.sc and the others': eating and looking round
            ped["anims"] = "FOOD/FF_Sit_Eat1,FOOD/FF_Sit_Look,FOOD/FF_Sit_Eat2"
        else:
            ped["anims"] = "PED/IDLE_chat"
        peds.append(ped)
    return peds


def main():
    scm, out_dir = places.source(__doc__), places.tables()
    src = os.path.join(scm, "main", "oddjobs", "mini_games", "lowr.sc")
    lines = open(src, encoding="latin-1").read().splitlines()
    text = "\n".join(lines)

    def floats(prefix):
        out = {}
        for m in re.finditer(r"%s_([xyzh])\[(\d+)\]\s*=\s*(-?[\d.]+)" % prefix, text):
            # The first assignment: the meet as it's loaded (the contest moves some later).
            out.setdefault(int(m.group(2)), {}).setdefault(m.group(1), float(m.group(3)))
        return out

    car_pos, ped_pos = floats("load_car"), floats("load_ped")

    # The meet's set-up block: models, colours, hydraulics, seats (the first time it's loaded).
    start = text.index("IF meeting_is_loaded = 0")
    block = text[start:text.index("meeting_is_loaded = 1", start)]
    car_model = {int(i): CAR_MODELS[m] for m, i in re.findall(r"CREATE_CAR (\w+)\s+[\d. ]+meet_car\[(\d+)\]", block)}
    colours = {int(i): (int(a), int(b)) for i, a, b in re.findall(r"CHANGE_CAR_COLOUR meet_car\[(\d+)\]\s+(\d+)\s+(\d+)", block)}
    hydraulic = {int(i) for i in re.findall(r"SET_CAR_HYDRAULICS meet_car\[(\d+)\] TRUE", block)}
    ped_model = {int(i): PED_MODELS[m] for m, i in re.findall(r"CREATE_CHAR PEDTYPE_MISSION1 (\w+)\s+[\d. ]+meet_ped\[(\d+)\]", block)}
    seats = {}
    for p, c in re.findall(r"WARP_CHAR_INTO_CAR meet_ped\[(\d+)\] meet_car\[(\d+)\]", block):
        seats[int(p)] = (int(c), 0)
    for p, c, s in re.findall(r"WARP_CHAR_INTO_CAR_AS_PASSENGER meet_ped\[(\d+)\] meet_car\[(\d+)\] (\d+)", block):
        seats[int(p)] = (int(c), int(s) + 1)  # the script's passenger 0 is MTA's seat 1
    tough_step = int(re.search(r"SET_CHAR_DECISION_MAKER meet_ped\[temp_int\] tough_dm.*?temp_int \+= (\d+)", text, re.S).group(1))

    # Bouncing: which hydraulics car uses which jump timer, and its period.
    car_timer = {int(c): int(t) for c, t in re.findall(r"CONTROL_CAR_HYDRAULICS meet_car\[(\d+)\] meet_wheel_fl\[(\d+)\]", text)}
    periods = {int(i): int(ms) for i, ms in re.findall(r"IF meet_jump_timer\[(\d+)\] > (\d+)", text)}

    # Standing peds' animations: their CASE in the meet's loop.
    anims, case = {}, None
    loop = text.index("SWITCH m_frame_num", text.index("IF player_has_attacked_meet = 0"))
    for line in text[loop:loop + 40000].splitlines():
        m = re.match(r"\s*CASE (\d+)", line)
        if m:
            case = int(m.group(1))
            anims[case] = []
            continue
        if case is None:
            continue
        a = re.search(r"TASK_PLAY_ANIM -1 (\S+) (\S+)", line)
        if a and "fucku" not in a.group(1):
            name = "%s/%s" % (a.group(2), "IDLE_chat" if a.group(1).lower() == "idle_chat" else a.group(1))
            if name not in anims[case]:
                anims[case].append(name)
        if re.search(r"TASK_CHAT_WITH_CHAR -1", line) and "PED/IDLE_chat" not in anims[case]:
            anims[case].append("PED/IDLE_chat")
        if "ENDSWITCH" in line:
            break

    out = ["-- Seeded by tools/seed/seed_scenes.py from lowr.sc (positions, models, animations).", "Scenes = {", "    lowrider = {"]
    cx = sum(p["x"] for p in car_pos.values()) / len(car_pos)
    cy = sum(p["y"] for p in car_pos.values()) / len(car_pos)
    out.append('        id = "lowrider", x = %.4f, y = %.4f, z = 12.43, interior = 0, radius = 150, enabled = true,' % (cx, cy))
    out.append('        note = "the lowrider meet at the Unity Station car park (LOWR, Cesar Vialpando)",')
    out.append("        cars = {")
    for i in sorted(car_pos):
        p = car_pos[i]
        timer = car_timer.get(i)
        bounce = periods.get(timer, 0) if i in hydraulic and timer is not None else 0
        out.append('            { id = "lowrider.car.%d", x = %.4f, y = %.4f, z = %.4f, heading = %.2f, model = %d, colors = { %d, %d }, hydraulics = %s, bounce = %d, note = "meet car %d" },'
                   % (i, p["x"], p["y"], p["z"], p["h"], car_model[i], colours[i][0], colours[i][1], "true" if i in hydraulic else "false", bounce, i))
    out.append("        },")
    out.append("        peds = {")
    rival = next((p for p, (c, s) in seats.items() if c == 4 and s == 0), None)  # the middle car's driver: the contest's opponent
    for i in sorted(ped_model):
        seat = seats.get(i)
        if seat:
            c = car_pos[seat[0]]
            x, y, z, h = c["x"], c["y"], c["z"], c["h"]
        else:
            p = ped_pos[i]
            x, y, z, h = p["x"], p["y"], p["z"], p["h"]
        names = [] if seat else anims.get(i, [])
        fields = ['id = "lowrider.ped.%d"' % i, "x = %.4f, y = %.4f, z = %.4f, heading = %.2f" % (x, y, z, h), "model = %d" % ped_model[i],
                  'anims = %s' % ('"%s"' % ",".join(names) if names else "nil"),
                  "important = %s" % ("true" if i == rival else "false"), "tough = %s" % ("true" if i % tough_step == 0 else "false"),
                  'car = %s' % ('"lowrider.car.%d"' % seat[0] if seat else "nil"), "seat = %d" % (seat[1] if seat else 0),
                  'note = "meet ped %d%s"' % (i, ", the rival" if i == rival else "")]
        out.append("            { %s }," % ", ".join(fields))
    out.append("        },")
    out.append("    },")
    out += all_places(scm)
    out.append("}")
    path = os.path.join(out_dir, "scenes.lua")
    with open(path, "w") as f:
        f.write("\n".join(out) + "\n")
    print("%s: the meet (%d cars, %d peds) and %d places" % (path, len(car_pos), len(ped_model), len(PLACES) + len(OWN_PLACES)))
    places.to_maps(out_dir, "scenes")


if __name__ == "__main__":
    main()
