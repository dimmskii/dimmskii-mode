#!/usr/bin/env python3
"""Seeds vana-scenes' first scene, vanilla's lowrider meet at the Unity Station car park, from the
original script (oddjobs/mini_games/lowr.sc in https://github.com/Almamu/sa_scm_sources: a local clone).
Writes the old-style Lua table that tools/convert/to_maps.lua turns into [data]/vana-data-scenes:

  python3 tools/seed/seed_scenes.py /path/to/sa_scm_sources /tmp/seed
  lua5.1 tools/convert/to_maps.lua --from /tmp/seed scenes

What's read from lowr.sc: the cars' and standing peds' positions and headings (load_car_* / load_ped_*),
the cars' models, colours and hydraulics and how often each bounces (meet_jump_timer), the peds'
models, who sits in which car, the tough ones (tough_dm: every 4th) and each standing ped's
animations (its CASE in the meet's loop: the LOWRIDER block's raps and leans, PED's chat). Facts
only: nothing of the script is copied. Ours: the rival in the middle car is `important` (it's the
contest's opponent), and the chat pairs (TASK_CHAT_WITH_CHAR) play IDLE_chat and their rap in turn.
"""
import os
import re
import sys

CAR_MODELS = {"REMINGTN": 534, "SAVANNA": 567}
PED_MODELS = {"VLA1": 114, "VLA2": 115, "VLA3": 116, "HFYST": 41, "BFYPRO": 63}  # peds.ide ids (VLA: Varrios Los Aztecas)


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src = os.path.join(sys.argv[1], "main", "oddjobs", "mini_games", "lowr.sc")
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
    out.append("}")
    os.makedirs(sys.argv[2], exist_ok=True)
    path = os.path.join(sys.argv[2], "scenes.lua")
    with open(path, "w") as f:
        f.write("\n".join(out) + "\n")
    print("%s: %d cars, %d peds" % (path, len(car_pos), len(ped_model)))


if __name__ == "__main__":
    main()
