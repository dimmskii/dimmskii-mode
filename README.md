# Dimmskii Mode

Loosely re-creates singleplayer freeroam in GTA:SA Online with pedestrians, events, and optional bonuses.

A gamemode for the [San Andreas Online branch](https://github.com/Dryxio/san-andreas-online) of MTA:SA
(formerly MTA Neon; SA:O below), written in pure Lua. It used to be called Project Vana:
[docs/setup.md](docs/setup.md) has how to update a server from then.

<table>
  <tr>
    <td align="center" colspan="2"><img src="docs/screenshots/lowrider-meet.webp" alt="Lowriders and their crowd at Unity Station"><br><b>Unity Station Lowrider Meet</b></td>
  </tr>
  <tr>
    <td align="center" width="50%"><img src="docs/screenshots/street-medics.webp" alt="Two paramedics over a body on the pavement"><br><b>Paramedics</b></td>
    <td align="center" width="50%"><img src="docs/screenshots/convenience-store.webp" alt="Buying at a 24/7 counter"><br><b>24/7 Store</b></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/clothes-shop.webp" alt="A player with ginger hair and a gold chain at a clothes shop"><br><b>Clothes</b></td>
    <td align="center"><img src="docs/screenshots/dance-floor.webp" alt="Dancing to the beat in a club"><br><b>Dance and Other Activities</b></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/car-customization.webp" alt="Military grade armour on a black Infernus at Loco Low Co."><br><b>Car Customization</b></td>
    <td align="center"><img src="docs/screenshots/wanted-level.webp" alt="Police closing in at three stars"><br><b>Wanted Level</b></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/train-schedule.webp" alt="The Brown Streak waiting at a platform"><br><b>Train Schedule</b></td>
    <td align="center"><img src="docs/screenshots/bigfoot.webp" alt="Face to face with Bigfoot in Shady Creeks"><br><b>Bigfoot</b></td>
  </tr>
</table>

## Getting Started

This repository is the `[dimmskii]` resource group: put it at `mods/deathmatch/resources/[dimmskii]` on an
San Andreas Online branch server. Rockstar's data files are not included; `docs/setup.md` lists what to copy from
your own copy of GTA:SA. `tools/` holds the seed scripts and a headless server control script.

Start here:

| Doc | What it covers |
| --- | --- |
| [docs/mission.md](docs/mission.md) | What we are building and what we deliberately leave out |
| [docs/cohesion.md](docs/cohesion.md) | Rules every resource follows: commands, permissions, UI layout |
| [docs/controls.md](docs/controls.md) | `/use` (F), `/interact` (F1) and actions: every thing a player does as a bindable command, one gate, the status line |
| [docs/setup.md](docs/setup.md) | Getting a server running, including the game files you must copy from your own copy of GTA:SA |
| [docs/references.md](docs/references.md) | Wikis, reverse-engineering sources and reference material |
| [docs/paths-and-lights.md](docs/paths-and-lights.md) | Retail path data format and traffic light rules, as verified against the game data |
| [docs/population.md](docs/population.md) | Who spawns where: vanilla popcycle, zones, gangs and weapons, from retail data and seeded config |
| [docs/player.md](docs/player.md) | Player persistence (by serial), spawning, wasted and busted |
| [docs/services.md](docs/services.md) | Wanted levels and police, ambulances, parked car generators |
| [docs/shops.md](docs/shops.md) | Entrances into interiors, the shops and the gym |
| [docs/map.md](docs/map.md) | The shared map: publishing points, categories, blips |
| [docs/activities.md](docs/activities.md) | Per-player activities ported from main.scm: the framework, burglary and the rest |
| [docs/cars.md](docs/cars.md) | Added vehicles: new models on vanilla parents, where they appear (car groups, service variants), the batch |
| [docs/air.md](docs/air.md) | Aircraft: flight recordings and airports as map data, the airliners' timetable with holding, circuits, helicopters |
| [docs/trains.md](docs/trains.md) | Trains: the tracks as map data, the timetable, trains in the world only near players, taking one |
| [docs/traffic.md](docs/traffic.md) | Traffic, pedestrians and the AI actor architecture: Lua decides, the engine executes |
| [docs/appearance.md](docs/appearance.md) | Players' faces, skin colours, haircuts and facial hair |
| [docs/weather.md](docs/weather.md) | Weather by region, and what it does to people and traffic |
| [docs/camera.md](docs/camera.md) | First-person views on the change-camera key |
| [docs/vehicles.md](docs/vehicles.md) | Kept cars (registry and persistence), fuel, each car's radio station |
| [docs/radio.md](docs/radio.md) | The radio: stations on one server clock, car and outside radios, vanilla's programme and track data |
| [docs/editor.md](docs/editor.md) | Placement data in MTA map resources (`[data]/dimmskii-data-*`) and editing it in the Map Editor |
| [docs/encounters.md](docs/encounters.md) | Creatures and NPCs you may run into at their spots (Bigfoot) |
| [docs/wildlife.md](docs/wildlife.md) | Animals in the countryside (Myths Maker's animal pack): spawners, models |
| [docs/libraries.md](docs/libraries.md) | Shared code as services and their exports: `dimmskii-lib` (map data, game files, textures), `dimmskii-text`, `dimmskii-core`, `dimmskii-controls` |
| [docs/scenes.md](docs/scenes.md) | Static NPCs and parked cars in set places (the lowrider meet) |
| [docs/todo.md](docs/todo.md) | Dev notes: decided directions not built yet |
| [docs/debug.md](docs/debug.md) | Debug switches (`/debug`): per-resource checks by topic, the stuck-ped detector, players' errors in the server log |
| [docs/credits.md](docs/credits.md) | Third-party mods we use (authors, sources, terms) and how mod content is handled |

## Resources

| Resource | Purpose |
| --- | --- |
| `dimmskii-lib` | Shared services: map data, the game's data files and textures, as exports (docs/libraries.md) |
| `dimmskii-appearance` | Players' faces, skin colours, hair and beards |
| `dimmskii-weather` | Vanilla's weather by region, changing every game hour (docs/weather.md) |
| `dimmskii-camera` | First-person views on the game's change-camera key, on foot and in vehicles (docs/camera.md) |
| `dimmskii-retaildata` | The files from your own GTA:SA install, all in one place, copied at setup (docs/setup.md) |
| `dimmskii-text` | The game's text (`american.gxt`) for every resource |
| `dimmskii-controls` | `/use` and `/interact`, every resource's actions as commands, the status line (the game's help box) |
| `dimmskii-core` | Players' script errors in the server log; debug switches (`/debug`) and the stuck-ped detector |
| `dimmskii-player` | Player persistence, spawning, wasted/busted restarts |
| `dimmskii-paths` | The path graph (GTA:SA's, converted to map data in `[data]/[paths]`); nearest-node, link and navi queries; traffic light stop rule |
| `dimmskii-lights` | Runs the traffic lights on the vanilla single-player cycle |
| `dimmskii-population` | Vanilla population rules: zone/time densities, ped and car groups, gangs, cops, weapons |
| `dimmskii-parked` | Parked cars from vanilla car generators (map IPLs and the script's generators) |
| `dimmskii-services` | Wanted levels, police pursuit, ambulances and medics |
| `dimmskii-interiors` | Vanilla entry/exit markers into interiors |
| `dimmskii-shops` | Ammu-Nation, fast food, clothes shops, 24/7 counters, gym fighting styles |
| `dimmskii-gym` | Gym equipment workouts: stamina, muscle, fat |
| `dimmskii-activities` | Per-player activities: burglary, dating, side jobs, schools, races, minigames |
| `dimmskii-scenes` | Static NPCs and parked cars there whenever a player is near (docs/scenes.md) |
| `dimmskii-map` | Map points and radar blips for every resource (categories, icons, ranges) |
| `dimmskii-vehicles` | Vehicle registry and exact persistence, fuel, each car's radio station |
| `dimmskii-help` | The manual in the chat: `/?` and `/man`, every resource's commands and topics as each player may use them |
| `dimmskii-radio` | Radio stations on one server clock (vanilla's programme, internet streams), car and outside radios |
| `[data]/dimmskii-data-*` | Map resources holding placement data (spots, markers, paths); see docs/editor.md |
| `dimmskii-encounters` | Creatures and NPCs you may run into at their spots: Bigfoot |
| `dimmskii-wildlife` | Animals in the countryside: Myths Maker's animals at its spots |
| `dimmskii-traffic` | Road traffic: server-planned routes and light stops, driven by native drive-to tasks |
| `dimmskii-peds` | Ambient pedestrians: server-planned walks and road crossings, native follow-route tasks and event reactions |
| `dimmskii-cars` | Added vehicles (each a model of its own, never replacing a vanilla one): service vehicles, liveries, everyday types; clean shared vehicle textures |
| `dimmskii-air` | Airliners on vanilla's flight recordings, the Verdant Meadows circuit, news and passing helicopters |
| `dimmskii-trains` | Freight trains, the Brown Streak and the San Fierro trams: a server timetable, elements only near players |
