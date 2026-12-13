# Scenes (`vana-scenes`)

Static NPCs and parked cars that are there whenever a player is near, as vanilla's lowrider meet is:
its regulars standing at their spots playing their animations, some seated in the cars, the cars
bouncing on their hydraulics.

## Data

Map data in `[data]/vana-data-scenes` (`scenes.map`, editable in the Map Editor: definitions
`vana-scenes`; `config/maps.lua` has the fields):

- `scene`: its middle, `radius` (it's there while a player is this near, 2D; vanilla's meet 150 m)
  and `enabled`.
- `sceneped`: `scene`, `model`, position and heading (script coordinates: the feet), `anims`
  (block/name, comma-separated, played in turn for 15-30 s each; none: stands), `important`,
  `tough`, and `car` + `seat` for one seated in a scene car (0 the driver).
- `scenecar`: `scene`, `model`, position and heading, `colors` (the game's palette), `hydraulics`,
  `bounce` (its driver works the hydraulics, a new pattern every this many ms; 0: never).

The lowrider meet (`lowrider`) is seeded from vanilla's LOWR (`oddjobs/mini_games/lowr.sc` in the
original script sources, [references.md](references.md)) by `tools/seed/seed_scenes.py`: 7 cars (3
bouncing every 0.5, 2 and 0.3 s), 22 peds (16 standing, 6 seated), every 4th tough (vanilla's
`tough_dm`), the standing ones' raps, leans and chats; ours: the rival in the middle car is important.

## Behaviour

- **There or not:** the server makes a scene when a player comes within its radius (dimension 0,
  its interior) and removes it 20 m past it.
- **Animations:** every client plays a ped's animation on its own copy while the ped is at its spot
  (within 1.2 m), turned its way.
- **Attacked** (only players hurt them, as vanilla's `SET_CHAR_ONLY_DAMAGED_BY_PLAYER`): the scene is
  alarmed; the tough standing ones go for the attacker, the rest flee. 45 s after the last hit
  everyone walks back to their spot. The ped's syncer runs these tasks.
- **Killed:** an `important` one lies 8 s, then gets up where it fell (`getup_front`), or back in its
  seat if its car is fine. Others stay dead until nobody sees the scene.
- **Put back** once no player has seen the scene for 5 s (clients report what's on screen within
  150 m): the dead, peds pushed over 3 m from their spot, and cars moved over 2 m, damaged or wrecked
  (a new car brings its seated peds back).
- **Locked cars:** players can't get in (vanilla's `CARLOCK_LOCKOUT_PLAYER_ONLY`).

Rules: `config/scenes.lua`. `scenetest` (console) checks every scene loads whole. Dormant without
`vana-data-scenes`.

## Not yet verified in game

- The bouncing: the drivers' `special_control_*` states drive the hydraulics as a player's keys do;
  that AI drivers' do too is untested.
- Fighting and fleeing, getting up, walking back.
