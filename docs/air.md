# Aircraft (`dimmskii-air`)

Airliners between Los Santos, San Fierro and Las Venturas; Dodos and Rustlers flying circuits at
Verdant Meadows; news helicopters circling the cities by day; helicopters and airliners passing
over now and then. Like the trains ([trains.md](trains.md)), the server keeps every aircraft where
its plan puts it at the time, and makes elements only near players, flown by the nearest player's
client. No radar blips.

## Legs: what an aircraft does over time (`legs.lua`)

Everything an aircraft does is a leg: timed frames (position, forward and right vectors, velocity,
landing gear), built the same on the server and on the client from a short description:

| Leg | What |
| --- | --- |
| `flight` | A vanilla flight recording, or a stretch of one |
| `taxi` | Turn on the spot, roll along a taxi route (speeding up to 8 m/s and slowing to a stop before each turn), turn to the spot's heading |
| `park` | Standing at a spot |
| `hold` | A lap of a holding circle, climbing to or coming down from a hold level |
| `spline` | Flown through points on a smooth curve at their speeds, banked into turns (planes up to 35 degrees, helicopters 20 with the nose a little down); points marked ground are on the runway, wheels down |

The client sets the aircraft's matrix and velocity every frame from the leg at that moment. Wheels
down near the ground, a plane is put at its model's resting height over the ground rather than at
the leg's height, blending back to it over the first 10 m up: the recordings were made with an
AT-400, and the parking and taxi heights are the ATP mod's (other models sank into the runway, gear
out of sight, belly scraping). The resting height is what the game's suspension gives the model
(GTA rests a vehicle by its height above road, `CAutomobile::PlaceOnRoadProperly`; Lua can't read
it): the first time a model stands parked, its owner's client drops it from 3 m onto its wheels,
lets it settle and keeps the height (shared with every client, logged for `rests` in
`config/air.lua`; measured so far: AT-400 0.99 m, Andromada 2.23 m, Shamal 1.93 m). Until then: the model's wheel
positions less their radius. This is ours, not SA:O's native recording playback:
that can't start partway through or move to another client. A
new owner gets the leg and how far into it the aircraft is, and carries on. Without a pilot (shot,
pulled out) the flying stops and the game's physics has it: what's in the air comes down.

## Data (`[data]/dimmskii-data-air`)

| File | Elements | From |
| --- | --- | --- |
| `flights.map` | `flightpath` (from, to, gear up and down, duration), `flightframe` (5,216: position, forward, right, velocity) | Vanilla's `carrec041`-`049` in `data/Paths/carrec.img`: the airport ticket desk's flights (main.scm `PLANES`, which flies the AT-400 on 42-49; 41 only the ATP mod uses) |
| `airports.map` | `airport`, `airspot` (a plane waits here: its runway, flights that start or end there), the parking stands, `taxiroute` + `taxipoint` (linked by `nextid`), `circuit` + `circuitpoint` | Ours, seeded from the ATP airport-traffic CLEO mod's coordinates; the circuit through the flight school's rings ([activities.md](activities.md)) |
| `helis.map` | `helispot` (news: where a news helicopter circles, its radius and city) | Ours |

- **Converting the flights:** `lua5.1 tools/convert/flights_to_maps.lua [folder with carrec.img]`
  (from `dimmskii-retaildata/data/Paths/` by default) reads the recordings (32-byte frames: time, velocity /16384 in
  game units, right and forward /127, position), works out when the gear goes up (30 m over the
  runway) and down (60 m over it on the way in), and checks the result against the recordings. Ours,
  but close to vanilla's ticket desk (LS to LV: gear down at 105 s ours, 110 s vanilla).
- **airports.map and helis.map are ours,** edited in the Map Editor; nothing generates them.

## Airliners (`schedule.lua`)

Each plane (2 each of AT-400, Andromada, Shamal and Nevada: settings `at400`, `andromada`, `shamal`,
`nevada`) waits at a parking stand (45-120 s, ours), taxis out, takes off on a recording to another airport,
lands, taxis to a stand there, and so on. Its pilot is `WMYPLT`, as in the ATP mod.

- **Stands** (`airspot` with `stand`, ours): planes wait off the runways, 45-120 s, and taxi out along a `taxiroute` to a departure
  spot. Big ones (`big`) take any plane, `small` ones the Shamal and Nevada: 3 and 4 at Los Santos, 4 and 3 at Las Venturas and at San Fierro.
  An airport without stands has them wait at the departure spots instead, on the runway (15-40 s).
- **Booked as time windows:** a runway only while a plane is on it or near enough to touch one that is (`halfSize`: the AT-400 is
  62 m wide), and every spot a roll or taxi passes, with 10 s either side. A plane leaves its stand once its whole way out
  and the takeoff roll are clear.
- **Landing:** 75 s before touchdown it asks for the landing roll, a taxi route to a stand it fits,
  and that stand from then on. Refused, it holds: a circle through that point (600 m across, 55 m/s),
  at its own level over that runway (60 m higher and 300 m wider for each plane already holding),
  asking again every lap; cleared, it comes back down to the join point over a lap and rejoins the
  recording where it left it.
- **Patience:** a plane ready to leave for over 2 minutes goes first at its airport; the others wait, and arrivals hold.
- **Planes the spots can't take** start in the air on their way in.
- **Taken:** a player who pulls the pilot out (on the ground) has the plane: it leaves the
  timetable, its bookings are dropped, and what it stands on is never booked through. A plane taken
  or wrecked is replaced by another of its model in the air, on its way in. The pilot walks off as
  one of dimmskii-peds' pedestrians, fighting or fleeing by temper and fear.

The runways are the limit, not the number of planes. Simulated 2026-12-14, 12 hours each:

| | Flights an hour | Los Santos: takeoffs and landings an hour | Time holding |
| --- | --- | --- | --- |
| 8 planes waiting on the runways, 45-120 s (until then) | 31 | 11 | 62% |
| 16 planes, the same | 31 | 14 | 79% |
| **8 planes, stands (now)** | 47 | 29 | 13% |
| 12 planes, stands | 49 | 31 | 33% |
| 16 planes, stands | 54 | 31 | 41% |

**Where the stands are** was worked out from the game's collision maps, not in game: clear of everything over 1 m
high, of the parked vehicles (cargens), of the runways and of each other, by the size of plane, and so is every taxi route (scripts on the dev
machine, `~/ProjectVana/notes/airports`). Planes landing at Los Santos on flight 48 cross over two of the stands 22 m up. Move them in the
Map Editor, or note better places in game with `/air mark <LS|SF|LV> <stand|taxi>` (they go to the server log).

## Baggage carts (`carts.lua`)

Ours: vanilla has at most three moving vehicles in its baggage areas, none with trailers, and its road paths
don't reach the planes.

- **Driving:** a cart (485) with one or two baggage trailers (606, 607) on each of seven rounds (`cartroute`, `cartpoint` in
  `airports.map`): two at Los Santos, three at Las Venturas, two at San Fierro. It stands 15-20 s at the stops. Its
  driver is vanilla's baggage handler (`BMYAP`).
- **Never in a plane's way:** the rounds are on tarmac no plane's wings pass over, parked, taxiing, landing or taking
  off (worked out on the collision maps with the stands; `airtest` checks it), so nobody waits for anybody.
- **Near players only** (`cartsAppearMax` 200 m): GTA's own driving takes it from point to point on the nearest
  player's client. Far away it goes round on paper.
- **Taken or wrecked,** it's left to the world, its driver walks off, and another comes after 3 minutes. Stuck for 15 s
  with nobody within 70 m, it's put back on its round.
- **Parked:** beside every stand, a cart with trailers, and at the big ones boarding stairs (608): 64 vehicles in all, as car generators
  (`cargens.map`, source `airport stands (ours)`) that don't count towards the parked-car limit.

## Verdant Meadows circuit

Two Dodos and two Rustlers (`circuit` models) fly the same loop round and round, spaced evenly
(93 s a lap): touch down from the west, roll, take off again, climb out east and round through the
flight school's rings at 100-110 m (touch-and-go training).

## Helicopters

- **News (ours):** one per city between 7:00 and 22:00, now and then (on air 8-15 min, off 10-20):
  in from 1.5 km away, laps of one of the city's heli spots at 18 m/s, away again. SAN News' Maverick
  (488), pilot and camera operator.
- **Following a wanted player (vanilla):** from 4 stars the second helicopter is the news one; that's
  dimmskii-services ([services.md](services.md)).
- **Passing by (ours):** every minute, for each player with none around, a 15% chance of a helicopter
  flying past 150-400 m off, 110-180 m up (weights: Maverick 50, Sparrow 25, Raindance 15, Leviathan
  10, and with dimmskii-cars Little Willy 15, Armadillo 10). Every 2 minutes, 5%: a Blimp drifting over
  (12 m/s, 150-250 m up).
- **Airliners overhead (vanilla's ambient planes, `CPlane::DoPlaneGenerationAndRemoval`):** every
  90 s, 12% for each player: one high over them (300-550 m; with dimmskii-cars also the Baron, AT-20 and
the pack's airliner), never in vanilla's no-plane zones and
  only the small ones (Shamal, Nevada) in its no-big-plane zones (downtown Los Santos and San Fierro;
  `CPlane::AreWeInNoPlaneZone`, `AreWeInNoBigPlaneZone`, gta-reversed). Vanilla's choice of where they
  come from isn't reversed yet; ours: straight past, 1.8 km each side.

## Commands

| Command | What |
| --- | --- |
| `/air` | Every aircraft, what it's doing, where (restricted: `command.air`) |
| `/air on`, `off` | Aircraft appear near players, or stay out of the world |
| `/air reset` | Start everything over |
| `/air at400\|andromada\|shamal\|nevada <count>` | How many airliners of each (kept; resets them) |
| `/air pass` | A helicopter flies past you now |
| `/air mark <LS\|SF\|LV> <stand\|taxi>` | Notes where you are in the server log, for a stand or a taxi point |
| `/air near` | Every vehicle but cars within 150 m of you (or the first player, from the console): our craft, who syncs it, its driver, where its leg wants it |
| `/air debug on\|off` | The `dimmskii-air:sync` debug switch ([debug.md](debug.md)) |
| `airtest` (console) | 4 hours of the timetable and the circuit: every plane keeps flying, never jumps, no two within 25 m on the ground or in a hold, nobody waits 15 minutes, circuit planes never within 100 m; the baggage carts' rounds turn gently and stay clear of every wing |
| `carttest` (console) | Every baggage cart made, its driver in and its trailers on, and taken away |

## Not yet

- **In-game checks:** everything flown (orientation from the recordings, gear, the hold and its
  rejoin, handovers, a pilot shot in flight).
- **The stands in game:** planes on their wheels there, nothing in the way that has no collision (paint, plants), the turns.
- **The baggage carts:** how they drive with trailers on, the turns, the parked ones beside the stands.
- **The ticket desk** (vanilla `PLANES`): buying a seat on the next real flight.
- **Riding along:** players boarding an airliner as passengers.
