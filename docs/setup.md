# Setup

## 1. Server

Use a San Andreas Online branch server (SA:O, formerly MTA Neon) from the same release as your
clients. The current target is **`neon-2026.10.29.189`** (San Andreas Online 2026.10.29.189, client
`1.7.0-5.00189`).

Either download a prebuilt server from the
[SA:O releases page](https://github.com/Dryxio/san-andreas-online/releases) (`MTA-Neon-Server-Windows-x64.zip`
or `MTA-Neon-Linux-Server-x64.tar.gz`: the assets kept their old names), or build the Linux server
from source:

```sh
git clone --depth 1 --branch neon-2026.10.29.189 https://github.com/Dryxio/san-andreas-online.git
cd san-andreas-online
# Ubuntu deps: make binutils libncurses-dev libmysqlclient-dev zlib1g-dev libzstd-dev libssl-dev
# The release's version stamp (else the server calls itself 1.7-custom), as the release build sets it:
printf '#pragma once\n#undef MTASA_VERSION_TYPE\n#define MTASA_VERSION_TYPE VERSION_TYPE_UNSTABLE\n#undef MTASA_VERSION_BUILD\n#define MTASA_VERSION_BUILD 189\n#define MTASA_SKIP_VERSION_CHECKS\n' > Shared/build_overrides.h
./linux-build.sh --arch=x64 --config=release --cores=2
echo n | ./linux-install-data.sh   # data files only; we do not use the stock resources
```

Take `x64/net.so` from the release's Linux tarball: the one `linux-install-data.sh` fetches from
MTA's CDN differs from it since 189.

`linux-build.sh` deletes `Bin/` on every run. Copy `Bin/server` somewhere else to run it, and
after a rebuild copy only `mta-server64` and `x64/*.so` back over.

## 2. Resources

1. Start with an empty `mods/deathmatch/resources/` folder. Don't install the stock resources.
2. Put this `[vana]` folder inside it.
3. Copy the game files listed below.

On Windows, a clone shows no changes it didn't make: `.gitattributes` keeps text LF and the mod
files (`mods/`) byte-for-byte, and only `tools/*.sh` are executable. Git for Windows ignores file
modes already; a clone made from WSL or Git Bash on an NTFS drive may not, so set it there:

```sh
git config core.fileMode false
```

A clone from before `.gitattributes` (files that stay "modified" and can't be stashed or
discarded): commit or copy away your own work, then `git rm -r --cached -q . && git reset --hard`.

## 3. Game files you must copy

Rockstar's files are not in this repository and must never be committed. They all go in one place,
**`[vana]/vana-retaildata/data/`** (git ignores everything in it but its own note). One command copies
them from your own retail GTA:SA install (PC v1.0; Python 3, Windows or Linux; names are matched
whatever their case, and it says what it didn't find):

```sh
python3 tools/setup_gamefiles.py "/path/to/GTA San Andreas"
py tools\setup_gamefiles.py "C:\Program Files (x86)\Rockstar Games\GTA San Andreas"   # Windows
```

**Updating from an older copy:** the files used to be spread over vana-gametextures, vana-map,
vana-activities, vana-text, vana-shops, vana-population and others. The same command with no folder
moves them (with a folder it does that first). Then name `vana-retaildata` in `mtaserver.conf` instead of
`vana-gametextures`. Another machine needs no GTA:SA either: copy `vana-retaildata/data/` over.

```sh
py tools\setup_gamefiles.py
```

| From your GTA:SA folder | In `vana-retaildata/data/` | Without it |
| --- | --- | --- |
| `models/hud.txd` | the same name | no map and radar icons (plain squares), none in the garage markers |
| the 144 radar tiles in `models/gta3.img` | `radar/radar00.txd` … `radar143.txd` | no map imagery, tile by tile |
| `models/txd/LD_BEAT.txd` | the same name | plain arrows on the dance floor and at the lowrider contest |
| `text/american.gxt` | the same name | no game text (item names, mission titles, objectives): internal names |
| `data/shopping.dat` | the same name | shops and mod garages sell nothing |
| `data/popcycle.dat`, `pedgrp.dat`, `cargrp.dat`, `peds.ide`, `vehicles.ide`, `pedstats.dat`, `ped.dat`, `info.zon`, `map.zon` | the same names | nobody spawns: no traffic, pedestrians or parked cars ([population.md](population.md)) |
| (none: made from CJ's own face, [appearance.md](appearance.md)) | `face_cj.png` | CJ's own face isn't offered |

Each missing file costs only what its row says, never the others, and the server runs anyway: its
meta lists the files players get by pattern (`data/*.txd`), and MTA doesn't mind a pattern with
nothing to match. The `.txd` and `.png` files are sent to players; the rest is read by the server.
Everything goes through vana-lib (`parseGameFile`, `loadGameTxd`: [libraries.md](libraries.md)), which
needs its ACL request allowed (step 5): until then the log calls every file missing.

A resource missing what it can't work without goes **dormant**: it keeps running, does nothing, says
why once (`[vana-core] vana-traffic is dormant: needs vana-paths (no path graph)`), and comes back
after a restart with its data. Those that depend on another check it each tick, so they come back by
themselves. `/vanastatus` (console, or admins) lists every resource that isn't plainly running and
why. A resource marks itself with `exports["vana-core"]:setDormant(reason)` and checks another with
`isActive(name)` ([libraries.md](libraries.md)).

**Bodies** stay until whatever made them clears them up, and some never are. `/cleanpeds` (admins,
or the console) removes every dead ped, `/cleanpeds <metres>` those within that range of you. Every
30 minutes vana-core does it by itself for the dead with no player within 100 m, so nobody sees a
body vanish: its settings `autoCleanMinutes` (0: off) and `autoCleanRange` (`/vanaset core`).

The path graph (roads, footpaths, traffic lights) ships converted, as map data in
`[data]/[paths]` ([paths-and-lights.md](paths-and-lights.md)); nothing to copy. Only to convert it
again (`tools/convert/paths_to_maps.lua`) run the command above with `--converters`: it also copies the
converters' inputs (`data/Paths/NODES0.DAT` … `NODES63.DAT`, `tracks*.dat`, `carrec.img`) into
`vana-retaildata/data/Paths/`, where they read them. `pathstest` (step 6) checks the graph; it must print `PASS`.

The railway tracks ship converted the same way, as map data in `[data]/vana-data-trains`
([trains.md](trains.md)); nothing to copy (to convert them again: `tools/convert/tracks_to_maps.lua`,
after `--converters`). Their crossings and platform spots come from our own
map data (`tools/convert/track_places.lua`).

Vanilla's flight recordings ship converted too, in `[data]/vana-data-air` ([air.md](air.md);
`tools/convert/flights_to_maps.lua`, the same way).

## 4. mtaserver.conf

Inside `<config>`, replace the stock `<resource>` lines with these, and only these: the Map Editor
runs as a server of its own with `editor.conf`, never from this list ([editor.md](editor.md)). The other
`vana-data-*` resources (player, parked, interiors, encounters, wildlife, radio, trains, air, scenes) aren't started at
all: vana-lib reads their files; they only have to be in `resources/`.

```xml
<resource src="vana-lib" startup="1" protected="0" />
<resource src="vana-retaildata" startup="1" protected="0" />
<resource src="vana-core" startup="1" protected="0" />
<resource src="vana-text" startup="1" protected="0" />
<resource src="vana-controls" startup="1" protected="0" />
<resource src="vana-data-shops" startup="1" protected="0" />
<resource src="vana-data-gym" startup="1" protected="0" />
<resource src="vana-data-activities" startup="1" protected="0" />
<resource src="vana-map" startup="1" protected="0" />
<resource src="vana-paths" startup="1" protected="0" />
<resource src="vana-lights" startup="1" protected="0" />
<resource src="vana-cars" startup="1" protected="0" />
<resource src="vana-population" startup="1" protected="0" />
<resource src="vana-vehicles" startup="1" protected="0" />
<resource src="vana-radio" startup="1" protected="0" />
<resource src="vana-help" startup="1" protected="0" />
<resource src="vana-traffic" startup="1" protected="0" />
<resource src="vana-peds" startup="1" protected="0" />
<resource src="vana-trains" startup="1" protected="0" />
<resource src="vana-air" startup="1" protected="0" />
<resource src="vana-parked" startup="1" protected="0" />
<resource src="vana-services" startup="1" protected="0" />
<resource src="vana-interiors" startup="1" protected="0" />
<resource src="vana-shops" startup="1" protected="0" />
<resource src="vana-gym" startup="1" protected="0" />
<resource src="vana-activities" startup="1" protected="0" />
<resource src="vana-wildlife" startup="1" protected="0" />
<resource src="vana-encounters" startup="1" protected="0" />
<resource src="vana-scenes" startup="1" protected="0" />
<resource src="vana-appearance" startup="1" protected="0" />
<resource src="vana-player" startup="1" protected="0" />
```

For a private development server, keep it out of the public server lists:

```xml
<ase>0</ase>
<neon_registry>0</neon_registry>
```

## 5. acl.xml

Our admin commands are restricted. `vana-player` grants their rights to the `Admin` ACL itself
on every start (`adminRights` in `vana-player/config/player.lua`; the `Console` group inherits
`Admin`). For reference, they are:

```xml
<!-- Dimmskii Mode -->
<right name="command.traffic" access="true"></right>
<right name="command.peds" access="true"></right>
<right name="command.wanted" access="true"></right>
<right name="command.shoppoint" access="true"></right>
<right name="command.setmoney" access="true"></right>
<right name="command.addmoney" access="true"></right>
<right name="command.setstat" access="true"></right>
<right name="command.event" access="true"></right>
<right name="command.warp" access="true"></right>
<right name="command.warphere" access="true"></right>
<right name="command.warps" access="true"></right>
<right name="command.cleanvehicles" access="true"></right>
<right name="command.vanadebug" access="true"></right>
<right name="command.vanaset" access="true"></right>
<right name="command.vanastatus" access="true"></right>
<right name="command.cleanpeds" access="true"></right>
<right name="command.animal" access="true"></right>
<right name="command.pos" access="true"></right>
<right name="command.car" access="true"></right>
<right name="command.spawncar" access="true"></right>
<right name="command.trains" access="true"></right>
<right name="command.air" access="true"></right>
<right name="command.appearance" access="true"></right>
```

After editing `acl.xml` on a running server, run `reloadacl` in the console.

Three of our resources ask for ACL rights through `<aclrequest>`; approve them once from the console
(the server saves it). `vana-lib` reads the data resources' `.map` files and the game files for
everyone (`general.ModifyOtherObjects`: reading another resource's files), `vana-controls` runs other
commands typed in `/interact`'s box (`executeCommandHandler`, which still checks the player's own
rights), and `vana-player` creates an account per player (named after their serial) and gives the
admins their rights:

```text
aclrequest allow vana-lib all
aclrequest allow vana-controls all
aclrequest allow vana-player all
```

Then restart the server. Until then they run without those rights (no data read, no typed
commands from the box, no admin accounts), and vana-core's start lines say which request is waiting
and the command to allow it. Nothing else asks for anything: shared code is other resources'
exports ([libraries.md](libraries.md)). Requests from an older version (`loadstring`) can stay or go.

### Resource settings

A resource's levers (densities, caps, aggression) are MTA's own resource settings: the `<settings>` in
its `meta.xml` hold the defaults, each public (`@name`), and a changed value is kept in the server's
`settings.xml` (`mods/deathmatch/settings.xml`), so it survives restarts and updates. Change them in
game or at the console with `/vanaset` (vana-core, restricted: `command.vanaset`), or in the admin
panel's resource settings:

```text
/vanaset                         the resources with settings
/vanaset wildlife                its settings and values ("vana-" can be left out)
/vanaset peds density 0.6        change one, at once
```

So far: vana-wildlife ([wildlife.md](wildlife.md)), vana-peds and vana-traffic (`density`, which
`/peds density` and `/traffic density` also set, and `maxPerPlayer`). A script binds its own with
`exports["vana-core"]:bindSettings({ name = "number", ... })` (server) and keeps them current from
the `onVanaSettingChange` event on its resource root ([libraries.md](libraries.md)); it changes one
itself with MTA's `set("@name", value)`.

Admins are listed by serial in `vana-player/config/player.lua` (`groups.Admin`), not in
`acl.xml`. Find a player's serial in the server log's CONNECT line.

## 6. Running and testing headless

From this repo's root (the `[vana]` folder). `tools/srv.sh` finds the server from its own location:

```sh
tools/srv.sh start
tools/srv.sh cmd "pathstest"       # path data integrity
tools/srv.sh cmd "lightstest"      # light colours and the stop rule over every lit road segment
tools/srv.sh cmd "lightcycletest"  # vanilla light cycle order and timing (runs at 10x game speed)
tools/srv.sh cmd "traffictest"     # traffic planner: 100 virtual cars x 300 s against the light cycle
tools/srv.sh cmd "pedtest"         # ped planner: 200 virtual peds x 300 s, road crossings against the walk signal
tools/srv.sh cmd "traintest"       # train timetable: 3 h of every service, stops, spacing, a train left on the line
tools/srv.sh cmd "airtest"         # airliner timetable and circuit: 4 h, no jumps, no planes meeting, no endless waits
tools/srv.sh cmd "poptest"         # population data and sampled spawns at known places
tools/srv.sh cmd "parkedtest"      # car generator data, spawning around Grove Street
tools/srv.sh cmd "wantedtest"      # wanted level thresholds
tools/srv.sh cmd "playertest"      # player database round trip, restart points
tools/srv.sh cmd "interiortest"    # entrances pair up
tools/srv.sh cmd "shoptest"        # shop stock and prices
tools/srv.sh cmd "gymtest"         # gym equipment and the hourly cap
tools/srv.sh cmd "vehicletest"     # kept cars: snapshots, lists, persistence, fuel, radio
tools/srv.sh cmd "wildlifetest"    # wildlife spawners, species files, the settings in force
tools/srv.sh log 50
tools/srv.sh stop
```

Console self-test commands only run from the server console.

## Linting

`tools/lint.sh [resource ...]` checks every script with `luac5.1` and `luacheck` (Ubuntu:
`sudo apt install lua5.1 lua-check`). It knows MTA's client and server functions
(`tools/luacheck/mta-*.txt`: the pinned SA:O API stubs plus the functions SA:O's luadefs register)
and each resource's own globals, so it reports typos, stray globals and dead code.
It also fails when a copy of the Map Editor line script (copied from `vana-lib` by
`tools/sync-libs.sh`) differs from its source, and on any `loadstring` (shared code is exports).

## Re-seeding config (optional)

Every vanilla-derived config says where it came from on its first line (`Origin:`). Canonical ones
were taken once (from `main.scm`, the mission scripts or the exe) and are only edited by hand; seeded
ones can be regenerated from your game files, which overwrites hand edits. The decompiled `main.scm`
isn't needed for setup: it's reading material for porting more of vanilla.

Placement data (car generators, entrances, shop points, vendors, gym equipment, minigame spots,
burglary doors) lives in the `[data]/vana-data-*` map resources and is edited in the Map Editor. Its
seed scripts (`seed_cargens`, `seed_interiors`, `seed_vendors`, `seed_gym`, `seed_minigames`,
`seed_burglary`, `seed_scenes`, `seed_wildlife`) write Lua tables in a temporary folder and print the
`tools/convert/to_maps.lua` command that puts them in the maps: see [editor.md](editor.md).

The others write straight into the config they're for. All of them know where that is
(`tools/seed/places.py`) and only need the game's folder:

The popcycle group table (`vana-population/config/groups.lua`) comes from the US 1.0 `gta_sa.exe`:

```sh
python3 tools/seed/seed_population.py "/path/to/GTA San Andreas"
```

The radio's track data (`vana-radio/config/radio_data.lua`: track IDs, durations, beats; see
[radio.md](radio.md)) comes from the US 1.0 `gta_sa.exe` and `audio/`:

```sh
python3 tools/seed/seed_radio.py "/path/to/GTA San Andreas"
```

The mod garages' part IDs and colour palette (`vana-shops/config/carmods_data.lua`; see
[shops.md](shops.md)) come from `veh_mods.ide` and `carcols.dat`:

```sh
python3 tools/seed/seed_carmods.py "/path/to/GTA San Andreas"
```

Each model's spoilers (`vana-shops/config/spoilers_data.lua`) come from the San Andreas Online branch's source:

```sh
python3 tools/seed/seed_spoilers.py "/path/to/san-andreas-online/Server/mods/deathmatch/logic/CVehicleUpgrades.cpp"
```

Which paint colours each model shows (`vana-shops/config/paint_data.lua`) comes from the models; without
the GTA folder, only vana-cars' are read:

```sh
python3 tools/seed/seed_paint.py "/path/to/GTA San Andreas"
```
