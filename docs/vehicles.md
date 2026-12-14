# Vehicles: registry, persistence, fuel and radio stations (`dimmskii-vehicles`)

## The registry

Every car a player gets into is **kept**: remembered, persisted exactly, and protected from the
cleanup that recycles traffic, parked and police cars.

- **Who holds a car:** the last player to drive it. A car no player has driven (riding in a taxi or
  a traffic car) is held by its last player passengers. Once a player has driven it, passengers
  never take it over.
- **Each player's list:** the last `registrySize` cars (10), most recently used first. Getting back
  into a car moves it to the front. The least recently used car falls off the end, and is released
  once it's on nobody's list.
- **Released cars** go back to ordinary cleanup: destroyed once empty with no player within
  `dropRadius` (250 m), unless traffic is still driving them.
- **Kept cars stay in the world**, wherever they were left. A traffic car whose unit despawns
  (nobody near) keeps its spot, driverless with the engine off; its driver and passengers go.
- **Excluded:** vehicles another resource manages (`dimmskii:managed`: mission vehicles, quarry
  rewards, courier bikes) and owned reward cars (`dimmskii:owner`).
- **Rejoining:** quitting in a kept car puts you back in your seat when you rejoin.

Other resources check the element data `dimmskii:kept` (server-only) before destroying a vehicle:
`dimmskii-traffic` (despawn and released cleanup), `dimmskii-parked` (abandoned cars), `dimmskii-services`
(responders and roadblocks). If anything destroys a kept car anyway, for example a resource that
created it stopping, it is rebuilt from a snapshot straight away.

### What is persisted

Everything the server knows about the car, in `vehicles.db` (sqlite, not committed):

- model, position, rotation, interior, dimension, variant, plate
- colours (all four, RGB), paintjob, upgrades, light and wheel colours, handling that differs from the model's
- health and every damage state: panels (7), doors (6) and their open ratios, lights (4), wheels (4), blown
- engine, lights override, locked, sirens, taxi light, landing gear, damage proof, frozen, alpha
- fuel, radio station, the trailer it tows

Kept cars are saved every `saveIntervalMs` (30 s, only when something changed), on exit, when a
player quits in one, and when the resource stops. A server restart rebuilds them; restarting only
`dimmskii-vehicles` picks up the cars still in the world. An added vehicle (dimmskii-cars, [cars.md](cars.md))
is saved by its model name as well as its ID, and rebuilt by the name: its ID is only the one it got
when dimmskii-cars last started.

GTA:SA has no free-form body deformation: all visible damage is these component states, which MTA
syncs from the clients natively. So a snapshot is the complete damage.

## Actions

dimmskii-controls' actions ([controls.md](controls.md)): `/engine` and `/lights` (on, off, automatic,
in turn) from the driver's seat; `/lock` from the driver's seat or beside a car you hold;
`/hood`, `/trunk` and the four `/door...` commands: sitting in a car, only that car (the driver
has the hood and trunk, each seat its own door); on foot, the car beside you that you look at, when
it's unlocked. Each is in `/interact`'s menu when you click the car, and its message ("Lights turned
on") shows in the help box. The car keeps lights, locks and doors (they're persisted).

## Fuel

After the `gasoline.cs` CLEO mod (bytecode read with `SASCM.INI`):

- A 30000-unit tank. Fuel burns only while a player drives, per frame at 25 fps by speed band:
  1 unit below 45 m/s, 2 to 85, 3 to 110, 4 to 140, 5 above, 1 in the air, none standing still.
  About 20 minutes of ordinary driving per tank.
- Empty: the engine dies and won't start again.
- Pumps: the mod's 16 gas station spots, exactly as its script checks them (`gasoline.txt`), and ours
  at the Mulholland / Temple station beside the Vinewood 24/7, which the mod skips (with four of GTA's
  explosive pumps, model 1676, on its island: `pumpProps`). Roll up
  to one (within 1.5 m) with less than 29000 in the tank: the car is held while it fills, 300 units
  per $1 (a full tank is about $100), paid at the end.
- Each pump has a white marker, as the mod garages' and Pay 'n' Sprays' (4 m, `pumpMarker` in
  `config/vehicles.lua`), with our gas station icon standing in it, turned to face you
  (`icons/radar_gasstn.png`, `pumps_client.lua`; vanilla has no fuel icon). The icons' Paint.NET
  sources sit next to them, with `radar_gasair` and `radar_gaswater` for aircraft and boat fuel later.
- Each pump is on the map and, nearby, the radar: dimmskii-map's gas station category, with our icon
  ([map.md](map.md), "Our icons on the radar").
- A car first driven by a player has 10-100% of a tank (the mod: anything from empty).
- Bicycles, boats, aircraft and trains don't use fuel. Ped drivers don't burn fuel.
- The gauge sits above the radar.

## Dashboards

Each vehicle has a dashboard skin (`dimmskii:dashboard`), picked by the server the first time a player
gets in: by model (`models` in `config/dashboards.lua`), else `default`; bicycles and trains have none.
Kept cars keep theirs. A skin names a TXD and lays out its parts (images, needles, a lamp, text) in
vanilla's 640 x 448 HUD space, anchored to the bottom right and scaled with the screen height; the
client reads the TXD once with dimmskii-lib's `loadTxd`. Without a skin (or if it fails to load) the plain fuel
gauge above the radar stands in.

- **`gasoline`** (the default), from the gasoline mod's `gasoline.txd`: the speedometer (0-260 km/h),
  the fuel dial built into it, the fuel lamp (red below 5000), the lock icon when locked, and the
  nitro dial when nitro is fitted. Positions are the mod's own. Its needles' angles (`zero`, `per`)
  were measured on the textures, as the mod's formulas don't fit this dial; checked by rendering the
  dial offline at 0, 60, 140 and 260 km/h, but still to confirm in game.

## Names (`names.lua`, `name_client.lua`)

The game names a car after the model it builds it from, so an added model said its vanilla parent's
name ("Admiral"). Ours: the server works out every model's name and publishes it on dimmskii-vehicles'
root (`dimmskii:vehicleNames`, model -> name; `getVehicleDisplayName(vehicleOrModel)` on the server):
vanilla models as the game names them (`vehicles.ide`'s game name in `american.gxt`: "Police", not
MTA's "Police LS"), added ones by their label's game text, else their `display`. Rebuilt when
dimmskii-cars or dimmskii-text restarts.

The vehicle name text is ours too: GTA's is hidden (`vehicle_name`) and the client draws the name as
`CHud::DrawVehicleName` does, through SA:O's native text (`drawText`: the game's menu font, HUD green,
right-aligned at script 608, 344), fading in 1 s, shown 3 s, fading out 1 s, a new name fading the
old one out first; on getting into any seat, gone on getting out. `/interact` names cars from the
same table. `nametest` (console) checks it.

## Radio

- **Station per car** (`dimmskii:radio`: a `dimmskii-radio` station ID, 1 Playback FM .. 11 WCTR, 0 off),
  first picked as vanilla (`CPed::SetRadioStation`): one of the driver's two favourites from
  `peds.ide`, else the model's default (engine vehicle audio settings, via gta-reversed). Police and
  other emergency vehicles, and vehicles without a radio, get no station; an added model (dimmskii-cars)
  has its vanilla parent's radio. The station is persisted with the car. (Planned: the radio and
  sirens as server actions, [todo.md](todo.md).)
- **Playing it, switching and the outside radio** are `dimmskii-radio`'s: see [radio.md](radio.md).

## Performance parts (`performance.lua`)

Ours, sold at the mod garages after the vanilla parts (any car the garages take). A car's tune is
element data `dimmskii:tune` (category -> level, synced), kept with it like its colours (snapshot
`tune`, also for a car saved mid-visit to a garage). Its handling is always worked out from the
model's handling (`getModelHandling`) with the levels' multipliers on top, so levels never compound
and a rebalanced config reaches every car. For an added model that is its own handling (dimmskii-cars
sets it), not its vanilla parent's, which `getOriginalHandling` gives: built from that, a fast added
car got slower with every part.

| Category | Levels (price) | Scales the car's own |
| --- | --- | --- |
| Engine | stage 1 ($2500), 2 ($6000), 3 ($12000) | torque x1.10 / 1.20 / 1.32, top speed x1.04 / 1.08 / 1.12, rev inertia x0.95 / 0.90 / 0.85 |
| Turbo | one ($20000), on top of any stage | torque x1.25, top speed x1.06; a whine |
| Brakes | sport ($2000), race with ABS ($5000) | braking x1.2 / x1.4 |
| Suspension | sport ($3000), race ($7000) | stiffness, damping, anti-dive; race also steering lock x1.05 |
| Tyres | sport ($2500), race ($6000) | grip x1.08 / 1.16, sliding grip x1.04 / 1.08 |
| Armour | armour ($8000), heavy ($18000), military grade ($45000) | crash damage x0.7 / 0.45 / 0.12, the same share of gunfire gets through, weight x1.05 / 1.12 / 1.2 |
| Tyre armour | armoured ($4000), heavy ($10000), military grade ($25000) | each tyre takes 3 / 8 hits before it bursts; military grade never bursts |
| Lightweight | kit ($7000) | weight x0.88, turn mass x0.9, drag x0.95 |
| Drivetrain | AWD conversion ($9000) | all-wheel drive |

- **The turbo's whine** (`turbo_client.lua`): every client plays a looped game sound on running
  turbo cars within 60 m: GENRL bank 131 (the vehicle generic bank, global 138), sound 10 (the
  Hydra's front jet; 29 is a generic whine), pitched from 0.75 to 1.6 with speed against the car's
  own top speed, louder on the throttle, and only with a driver (player or ped) in the car. Off the
  throttle (an experiment, `offThrottle`): a car a player drives fades out over 125 ms and comes back
  within 60 ms when they press on (your accelerate control, digital or analogue; another player's as
  synced, or their car speeding up), but not while it's rolling backwards (accelerate brakes then)
  and never in reverse. The sound follows the car between dimensions (out of a mod garage). A
  car a ped drives (traffic's autopilot sets no controls to read) only drops to 45% between
  speed-ups, so traffic keeps its whine. `/turbosound <bank> <sound>` auditions another, `off`
  silences it (per player). The game's own engine sound is untouched.
- **Gunfire and tyres** (`armour_client.lua`) are beyond handling: `collisionDamageMultiplier` is crashes
  only. Of the shots that hit an armoured car, each client lets its level's share through, counted out
  evenly, and cancels the rest (guns only: explosions and fire hurt as ever). Armoured tyres never burst
  by the game's own rule: the shooter's client reports the hit, the server counts and flattens the tyre
  when its armour gives out, so everyone sees the same one go. New tyre armour starts the count over.
- **Traffic:** tuned street racers also roll performance parts (engine 1-2, a turbo now and then,
  tyres, brakes).
- `performancetest` (console): a car tuned fully and back gets exactly its model's handling again.

## Light and wheel colours (`look.lua`)

Ours: headlights, tail lights and wheels in other colours, sold at the mod garages
([shops.md](shops.md)), seen by everyone and kept with the car. `getLook` / `setLook` (server
exports) take `{ head, tail, wheel }`, each `{ r, g, b }`, or nil for standard.

- **Headlights** are the game's own property (`setVehicleHeadLightColor`: beam, glow, light on the
  road); the lit glass is ours. **Tail lights** and **wheels** are element data `dimmskii:look`.
- **Drawing** (`look_client.lua`): shaders on the car's own textures, only on cars that have a colour.
  All lamps share one picture, so `lights.fx` tells them by colour: red glass is a tail light, white
  lit glass a headlight (reversing lights, white too, take the headlights' colour); orange
  indicators stay. `wheels.fx` colours the metal and leaves the dark tyre.
- **The tail lights' glow** is red in the game, whatever the car: on a car with other ones its light
  points (`setVehicleDummyPosition`) are moved far behind it and small coronas of ours shine there
  instead, from behind only, brighter on the brakes (a traffic driver's brakes only light the glass:
  its autopilot sets no controls to read).
- **Wheels that can't be coloured** (`canColourWheels`, client): ones made only of the textures all
  vehicles share (`vehiclegeneric256`, `vehicletyres128`), which are on the body too. A car's own
  wheels are told by their texture's name (`admiral92wheel64`), upgrade wheels by having any of their
  own.
- **Traffic:** now and then a car has lights of another colour (config `tuning.lights`): 1.5% of
  ordinary cars, 12% of lowriders, 20% of street racers; never emergency or army vehicles.

## Drive-by mode (`driveby.lua`)

Mouse2 in a vehicle (the game's "Vehicle mouse look" control, wherever the player has it) runs the hidden
action `/driveby`: lean out with a gun, press again to get back in. The driver and every passenger, on
the road; only the driver of one with guns of its own can't (`armed`: both fire on the same key). Nobody in a helicopter, plane, boat
or train: the game lets nobody lean out of those (`CVehicle::CanPedLeanOut`) and would end it at once.

- **The state** is the game's, not ours: `setPedDoingGangDriveby`. SA:O keeps it per player on the server and
  syncs it with the weapon, ammo and aim, so either side asks `isPedDoingGangDriveby(player)`. The
  action sets it on the server, with the gun. A second copy in element data could only disagree with
  it. It means something only in a vehicle (on foot the server may still have the last one).
- **Guns** (`VehicleConfig.driveby`): the one in hand if it's a pistol, shotgun, SMG, assault or
  country rifle with ammo, else the SMG, pistol, rifle, shotgun. Without one, nothing happens (no
  message: the button is also a look around). The weapon keys change guns while it's on; out of ammo
  takes the next one, or ends it.
- **While it's on** (`driveby_client.lua`): the radio keys rest (often the same wheel); mouse steering
  gives way to aiming; look left and right are off, since the game takes them for gas and brake in
  this view; a driver's nitro, on the fire key, is held just short of
  ready; single-shot guns wait between shots (`pause`); enter/exit ends it first.
- `drivebytest` (console): all four seats out and in, the gun chosen, and who's refused.

## Admin spawning (`/car`, `/spawncar`)

Admin (`command.car`, `command.spawncar`, granted to `Admin` by dimmskii-player; `spawn.lua`):

- `/car <vehicle> [player]`: a new vehicle where you (or the player) stand, you in the driver's seat,
  engine on, full tank. It replaces the last one `/car` gave that player; from someone else's car
  you're taken out and the new one appears alongside. Not kept by the registry (`dimmskii:managed`);
  it goes when its player leaves (if empty).
- `/spawncar <vehicle> [player]`: a new vehicle, empty, in front of you or the player (5 m; boats,
  helicopters and planes further: `spawnAhead`), full tank. An ordinary vehicle: kept once someone
  drives it, cleaned up if nobody does.
- The vehicle: a model ID (400-611), GTA's name (`getVehicleNameFromModel`, spaces and punctuation
  ignored: `nrg500`, `policels`) or an alias (`spawnAliases` in `config/vehicles.lua`: `police`,
  `tank`, `nrg`, `heli`, `jet`...); a unique start or part of a name is enough, as `/warp`'s places.

## Cleaning up (`/cleanvehicles`)

Admin (`command.cleanvehicles`, granted to `Admin` by dimmskii-player):

- `/cleanvehicles`: every empty vehicle nobody keeps (abandoned traffic, parked cars, dropped cars).
- `/cleanvehicles all`: every empty vehicle, kept ones too.
- `/cleanvehicles <player>`: that player's kept vehicles (a unique part of the name is enough).

Kept cars removed this way come off every player's list and out of the registry first, so they
aren't rebuilt. Never removed: a vehicle with anyone alive in any seat (player or ped), a trailer such
a vehicle tows, mission and reward cars (`dimmskii:managed`, `dimmskii:owner`), trains. The dead in a removed
car go with it (left behind, they hung in the air where it was), and with `force` so do its peds;
players are put out. Parked cars come back from their generators as usual. `vehicletest` checks the
occupied and kept cases. Bodies elsewhere: `/cleanpeds` (dimmskii-core, [setup.md](setup.md)).

## Ambient cars' parts (`tuning.lua`)

Traffic, parked cars and random-event cars get parts as they're made (`tuneRandomly`, config
`tuning`); emergency responders don't.

- **Vanilla** (`CAutomobile`'s constructor): models whose handling has `HYDRAULIC_GEOM` (0x10000:
  the lowriders) get hydraulics one time in four.
- **Ours:** 15% of taxis have nitro (after vanilla's "all taxis have nitro" cheat); 35% of street
  racers and 30% of lowriders are tuned (random parts they fit in 2-6 / 1-4 slots, and a random
  paintjob 40% of the time where the model has them); 3% of anything else has other wheels. Some have coloured lights (above).
- `tuningtest` (console): builds 400 each of a Voodoo, a taxi, an Elegy and an Admiral and logs the
  rates (Voodoo hydraulics ~25%, taxi nitro ~15%).

## Testing

- `vehicletest` (console): snapshot/rebuild round trip, list rules (size, most recent first,
  re-entering, release), persistence in the database, rebuilding a destroyed kept car, fuel bands
  and radio picks.
- `performancetest` (console): a tuned car's handling and stock again, and an added model tuning
  from its own handling.
- `vehicletest keep`, then restart (or stop and start) `dimmskii-vehicles`, then `vehicletest check`:
  one kept car survives the restart exactly.

## Not yet verified in game

- Armour against gunfire, and armoured tyres taking their hits (with another player shooting, too).
- The fuel gauge's position at other resolutions; the refuel hold at each pump.
- The vehicle name text: its exact size and place against vanilla's (scaleY 3.0 is the script
  equivalent of the HUD's 1.5), and that SA:O takes `width = 0` for right-aligned text.

## Not yet done / known gaps


- Not persisted (no server API): dirt level, nitro charge, the police scanner state.
- Kept wrecks stay until they fall off every list.
- Peds are not persisted (a kept traffic car loses its driver when it despawns).
- Other persistence candidates: dropped weapons and money pickups, bodies.
