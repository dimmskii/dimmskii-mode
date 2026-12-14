# Shared code: services and their exports

MTA has no code import: a resource's scripts come only from its own folder. So shared code lives
in **one resource that owns it**, and everyone else calls that resource's **exports**. Nothing runs
another resource's source (no `loadstring`, no copies of library files; `tools/lint.sh` fails on
`loadstring`). What can't cross an export, functions, goes the MTA way instead:

- **Queries and work:** an export call, e.g. `exports["dimmskii-lib"]:loadMapData(...)`. Arguments and
  results are copied between Lua states, so tables arrive as copies, functions don't arrive at all,
  and each call has a cost: fine at start and per player action, not inside per-frame loops.
- **Callbacks:** the service raises an **event** on an element the caller owns or was handed (a
  marker, a menu), and the caller handles it with `addEventHandler(..., element, fn, false)`. When the
  answer has to come back at once (an action's "may I?"), the caller names one of its own
  **exported functions** and the service calls it (`call(resource, name, ...)`).
- **State a service picks up:** **element data** on the caller's own elements (a prompt on its
  marker, a map point on its resource root): it lasts as long as the element, whatever restarts, and
  needs no start order.

A resource that needs a service names it in its meta.xml: `<include resource="dimmskii-lib" />`. MTA
then starts the service first (on the server, and so on every client) and won't start the resource
without it. The custom events a service raises are added by the service, so its includers can
handle them from their first line.

**Restarts:** restarting a service does **not** restart the resources that include it (checked on
the 189 server). Their exports keep working (calls go by name), but anything a resource read from the
service as it started stays as it was, and a player joining later may get the service's client side
after theirs. Restart everything instead: `tools/srv.sh restartall`, or restart the server.

**`sourceResource`** is right only during an export call (MTA's `call()` restores it wrongly
afterwards: after one, a service's own code may see a stale value). Services read it only inside
their exports, never from their own timers or handlers.

## The services

| Service | What | Exports / how |
| --- | --- | --- |
| `dimmskii-lib` | Map data and the game's data files (server), the game's textures (client) | below |
| `dimmskii-text` | The game's text (`american.gxt`) | `rawText(key [, table])`, `plainText(key [, table])` (nil when missing), `formatText(text, ...)` (`~1~` filled in), `isReady()`. Server |
| `dimmskii-core` | Debug switches ([debug.md](debug.md)), settings (`/gamesettings`, [setup.md](setup.md)), dormant resources (`/status`) | `debugOn(topic)`, `debugLog(topic, text)` (either side); `bindSettings(fields)` and the `onDimmskiiSettingChange` event; `setDormant(reason)`, `isActive(name)`, `dormantReason(name)` (server) |
| `dimmskii-controls` | Actions, prompts, menus, the status line ([controls.md](controls.md)) | `getActions` (yours, collected), `addPrompt` + `onDimmskiiPromptUse`, `createMenu` + its events, `status(player, text)` |
| `dimmskii-map` | Map points ([map.md](map.md)) | element data `dimmskii:map:<id>` on your resource root |
| `dimmskii-weather` | The weather at a place ([weather.md](weather.md)) | `getConditionsAt(x, y)`, `isWeatherAt(x, y, id)` and others. Server |
| `dimmskii-trains` | Level crossings ([trains.md](trains.md)) | `getCrossingIndex(kind)`, `getClosedCrossings()` (dimmskii-traffic and dimmskii-peds; optional) |
| `dimmskii-retaildata` | The files from your GTA:SA install, all of them (no scripts; [setup.md](setup.md), step 3) | read through dimmskii-lib's `parseGameFile` and `loadGameTxd` |

### `dimmskii-lib`

The modules in `dimmskii-lib/lib/` are its own scripts (and the offline tools', which load them with
`dofile`); `mapdata.lua`, `server.lua` and `client.lua` are the exports.

| Export | Side | What |
| --- | --- | --- |
| `loadMapData(dataResource, types [, running [, quiet]])` | both | A dataset's records by element type (`{ cargen = { rec, ... } }`) and true. `types`: the dataset's schemas ([editor.md](editor.md), `lib/map_data.lua`). The server reads the `.map` files (the data resource needn't run) or, with `running`, the running map resource's elements; clients read the running map resource. Missing: empty lists and false, said once in the log |
| `followRecords(records, firstId)` | both | The records of a linked path (each `nextid`), in order |
| `spotSchema()` | both | The `spot` element's schema |
| `spotAt(dataResource, id [, extras])`, `spotSet(dataResource, set)` | both | A config's `At(id)` / `Spots(set)` over that data resource's spots. A missing spot is logged and comes back empty |
| `mapFileElements(dataResource)` | server | A data resource's `.map` elements as their attributes (strings, as written) |
| `recordFromAttributes(schema, attrs)`, `recordToAttributes(schema, rec)` | server | One element's attributes to a record and back |
| `parseGameFile(name, kind [, arg])` | server | One of dimmskii-retaildata's files (`"peds.ide"`) parsed: `"ide"` (arg: sections), `"rows"`, `"popcycle"` (arg: section names), `"zones"`, `"sections"` (shopping.dat), `"text"`. nil and why when missing, said once in the log |
| `indexIdeRows(rows)` | server | `.ide` rows by id, ids by lowercase name, count |
| `loadTxd(path)` | client | A `.txd` any resource serves (`":dimmskii-vehicles/mods/gasoline/gasoline.txd"`) as dx textures, `{ [lowercase name] = texture }`; freed when the resource asking stops |
| `loadGameTxd(file)` | client | The same for one of dimmskii-retaildata's (`"hud.txd"`, `"LD_BEAT.txd"`, `"radar/radar00.txd"`); nil while that isn't running here (ask again later), false when it doesn't have the file (go without) |

Reading other resources' files takes `general.ModifyOtherObjects`, which only dimmskii-lib asks for.
Until its ACL request is allowed it reads nothing and says so once (and dimmskii-core says how to allow
it): every resource then goes without its data, nothing breaks.

A dataset config (`<owner>/config/maps.lua`) is shared by the game and the converters
(`tools/convert`): it declares `MapDatasets.<name> = { resource, file, types, clients, toRecords,
fromRecords }` and, in the game only (`if getElementsByType then`), turns
`exports["dimmskii-lib"]:loadMapData(...)` through its own `fromRecords`. The converters load
`lib/map_data.lua`, which answers the same `exports["dimmskii-lib"]:...` calls there.

### Modules (dimmskii-lib's own)

| Module | What |
| --- | --- |
| `sa_reader` (`SA`) | Little-endian integers and floats, fixed strings, bit operations; text lines, comments (`#`, `//`), fields (commas count as whitespace) |
| `sa_ide` (`SAIde`) | `.ide` sections as rows of fields; id and name indexes |
| `sa_dat` (`SADat`) | Line-based data: plain rows (`pedgrp`/`cargrp`/`pedstats`), `popcycle.dat` sections, `.zon` boxes, `section ... end` nesting (`shopping.dat`) |
| `sa_txd` (`SATxd`) | RenderWare `.txd` (PC, D3D8/D3D9) to DDS data for `dxCreateTexture`: DXT1/3/5 copied, 32/16-bit with their masks, paletted expanded |
| `map_data` (`MapData`) | Placement data in map resources: element schemas, records, `At` / `Spots` |

`american.gxt`'s reader is dimmskii-text's own (`dimmskii-text/gxt.lua`): nobody else reads that file.

### Still copied

`edf_lines_client.lua` (Map Editor lines for paths, links and exit points): the editor runs EDF
scripts from the defining resource's own folder, so `tools/sync-libs.sh` copies it into
`dimmskii-interiors`, `dimmskii-activities`, `dimmskii-encounters` and `dimmskii-paths`; the lint fails if a copy
differs.

The path graph is map data now (`[data]/[paths]`, dimmskii-paths' `paths_data.lua`); its `NODES*.DAT`
reader (`paths_format.lua`) is the converter's. Map placements (IPL) aren't read at runtime at all.
