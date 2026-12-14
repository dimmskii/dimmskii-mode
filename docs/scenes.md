# Scenes (`dimmskii-scenes`)

Static NPCs and parked cars that are there whenever a player is near, as vanilla's lowrider meet is:
its regulars standing at their spots playing their animations, some seated in the cars, the cars
bouncing on their hydraulics.

## Data

Map data in `[data]/dimmskii-data-scenes` (`scenes.map`, editable in the Map Editor: definitions
`dimmskii-scenes`; `config/maps.lua` has the fields):

- `scene`: its middle, `radius` (it's there while a player is this near, 2D; vanilla's meet 150 m)
  and `enabled`. With `startHour` and `endHour` it's there only between those game hours (across midnight
  too), and goes once nobody's looking, or after a minute all the same. `gunfire`: a player's shot, or gun
  aimed at one of its people, this near its middle sets it off (without it only a hit does).
- `sceneped`: `scene`, `model`, position and heading (script coordinates: the feet), `anims`
  (block/name, comma-separated, played in turn, `animMs` each or a random 15-30 s; none: stands),
  `important`, `tough`, `weapon` (a gun put away, drawn to fight), `panic`, and `car` + `seat` for one seated in a scene car (0 the driver).
- `scenestop`: a stop of a ped's round (`ped`, `index`), as a bartender's: it walks from one to the
  next and back to the first, at each playing its `anims` (each once, the last over and over) for `ms`.
- `scenecar`: `scene`, `model`, position and heading, `colors` (the game's palette), `hydraulics`,
  `bounce` (its driver works the hydraulics, a new pattern every this many ms; 0: never), `upgrades`, `variant` (the model's extras) and `doors` (those standing open).
- `sceneprop`: an object (`model`, `scale`), one of the game's effects (`effect`) or one of its audio
  tracks (`track`, its track ID, heard as far as `range`, as loud as the player has the radio).

The lowrider meet (`lowrider`) is seeded from vanilla's LOWR (`oddjobs/mini_games/lowr.sc` in the
original script sources, [references.md](references.md)) by `tools/seed/seed_scenes.py`: 7 cars (3
bouncing every 0.5, 2 and 0.3 s), 22 peds (16 standing, 6 seated), every 4th tough (vanilla's
`tough_dm`), the standing ones' raps, leans and chats; ours: the rival in the middle car is important.

### The beach party

The night party on Santa Maria Beach (`beachparty`), from vanilla's "Life's a Beach" (`MUSIC1`,
`story_missions/LA1/strap1.sc`), without its dancing: the DJ at the sound van (its back doors open), 21
guests dancing, drinking, chatting, sitting and lying round two campfires, 7 cars in a ring 20 m out, and
the beach's own music (audio zone `BEACH`, track 140).

- **Where:** the script's sums, then turned 51 degrees round the middle as it does (not the cars). The
  ground under each is the beach's collision.
- **When:** 22:00 to 6:00, vanilla's hours for the fires; the whole party then, ours.
- **Trouble:** everyone carries an MP5 (vanilla's too), and a shot within 20 m, a gun aimed at one of them
  or a hit sets them off, as in the mission. Ours: all 22 fight. In the mission it's the DJ and the four by
  the fire (`ped.5`-`ped.8`), the rest run: set `tough="false"` on the others for that. The music stops
  until it's calm.

### Bars, strip clubs, casinos

Seeded by the same script. **Vanilla's** (from the game's own scripts): the bar staff of the three bars
(`bar1` the Alhambra, `bar2` Ten Green Bottles, `ufobar` the Lil' Probe Inn: `misc/bar_ambience.sc`),
both strip clubs (`lastrip`, `strip2`: `Strip_ambience.sc`) and the casinos (`tricas`, `mafcas`,
`casino2`: `casino_ambience.sc`), with the clubs' and casinos' bouncers at their posts. A bartender's
round is `People/Bar_Staff.sc`'s: idle at the middle and ends of the bar, take an order, fetch the
drink, bring it. They're `important`, and put their hands up when attacked, as vanilla's do.

**Ours:** the crowds of the three bars, the casinos, the strip clubs and the Well Stacked Pizza (`fdpiza`). Vanilla's dancers and
customers stand at ped attractors, 2d effects inside the interiors' models, which no script names and
SA:O's 2DFX functions don't return. `tools/seed/seed_attractors.py "<GTA folder>"` lists them all
(`DANCER`, `BARGUY`, the pizza places' `FBOOTHL` / `FBOOTHR` / `PCHAIR` / `PCUSTOM` ...) with world
positions, 286 of them in interiors (run 2026-12-14): the Alhambra's dancers and drinkers, the casinos' gamblers, the strip clubs' dancers and audience, the other bars' drinkers and the
pizza places' customers are on theirs. Ten Green Bottles' dancers and the Probe Inn's platform have none: those stand on floor the
scripts show is open. Which spots are taken, and by whom, is ours. Their animations are
vanilla's: `DANCER.sc`'s three moves by model, `BARGUY.sc`'s wait and drink, `FBOOTHL.sc`'s eating, and the steps of `PEDSLOT.sc`, `PEDROUL.sc`, `PEDCARD.sc`, `STRIPW.sc` and `STRIPM.sc` as rounds on the
spot (`scenestop`s all in one place). Seated ones are put where
sitting down would leave them (worked out from the animation's own movement, on top of the seat's collision). A bar's interior is one
room shared by every bar with that door name, so each has the same regulars.

The casinos have 21 gamblers at Caligula's, 15 at the Four Dragons and 5 at the small ones, on 36 of the
107 spots at their machines and tables, so there's always one free to play at. Each strip club has two dancers on their stages
and three or four customers.

## Behaviour

- **There or not:** the server makes a scene when a player comes within its radius (dimension 0,
  its interior) and removes it 20 m past it.
- **Animations:** every client plays a ped's animation on its own copy while the ped is at its spot
  (within 1.2 m), turned its way.
- **Attacked** (only players hurt them, as vanilla's `SET_CHAR_ONLY_DAMAGED_BY_PLAYER`): the scene is
  alarmed; the tough standing ones go for the attacker, those with `panic` `handsup` stand with their
  hands up, the rest flee. 45 s after the last hit
  (or 5 s after the attacker died) everyone walks back to their spot. The ped's syncer runs these tasks.
- **Killed:** an `important` one lies 8 s, then gets up where it fell (`getup_front`), or back in its
  seat if its car is fine. Others stay dead until nobody sees the scene.
- **Put back** once no player has seen the scene for 5 s (clients report what's on screen within
  150 m): the dead, peds pushed over 3 m from their spot, and cars moved over 2 m, damaged or wrecked
  (a new car brings its seated peds back).
- **Locked cars:** players can't get in (vanilla's `CARLOCK_LOCKOUT_PLAYER_ONLY`).

Rules: `config/scenes.lua`. `scenetest` (console) checks every scene loads whole; `scenetest live`
compares the loaded scenes' peds with their spots as a player's game has them: one well above its spot
stands on something (or the floor there is higher). Dormant without
`dimmskii-data-scenes`.

## Not yet verified in game

- The beach party: the fires, the music, the van's open doors, 22 guns at once.
- The bouncing: the drivers' `special_control_*` states drive the hydraulics as a player's keys do;
  that AI drivers' do too is untested.
- Fighting and fleeing, getting up, walking back, hands up.
- The pizza places' seated customers: that they sit in the seats, not over or in them (`scenetest live` tells how far off they are).
- The gamblers and the strip clubs: how they stand at the machines, tables and stages.
- The made-up spots of `bar2` (`ufobar`'s were checked with `scenetest live`).
