# Dev notes: planned work

Decided directions not built yet. Each entry: what, why, and where it starts.

## README screenshots

- **Replace:** `docs/screenshots/dance-floor.webp` shows the game's colour codes in the dance messages
  ("~R~BAD"), `convenience-store.webp` and `car-customization.webp` the menu's title over its first row. All fixed 2026-12-13; new shots once
  that's been seen in game, under the same names.
- **Add more:** the mod garage's Lights and Wheel Color, the barber, the airport, the gym,
  wildlife. Captions are in the README's table.

## Vehicle systems as server actions (radio, sirens, horn ...)

- **What:** the radio, sirens and the like become server-side actions like everything else in
  [controls.md](controls.md) (`/engine`, `/lights`): the game's control (radio keys, horn/siren key)
  is only the usual redirect to the action's command, and the server decides who may and what
  happens. Which of the game's own handling and ours runs first is then just a client question.
- **Radio presence:** today only vehicles whose radio type is `civilian` play stations
  (`dimmskii-vehicles/config/radio.lua`, `assignRadio` in `radio.lua`); added models (dimmskii-cars) take
  their vanilla parent's type. A server switch giving every vehicle a radio belongs with this work:
  keep the type table and its checks, the switch only widens who gets a station.
- **Keep:** only the driver switches stations (decided 2026-10).

## First-person aiming and the HUD: a Neon PR (pinned 2026-12-15)

- **Today** ([camera.md](camera.md)): first person on foot and in vehicles is a script camera; aiming, on foot or in
  a drive-by, hands back the game's aiming view. The HUD's top right is drawn by us (dimmskii-map), since GTA leaves it
  out under a script camera.
- **Why aiming can't stay first person:** outside its own aiming camera GTA aims a shot by the ped's heading and the
  player's look pitch (`CWeapon::FireAreaEffect`, `CPlayerPedData::m_fLookPitch`), which only its own cameras set.
  SA:O's `setPedAimTarget` refuses the local player.
- **Plan, a PR to the Neon repo:** expose the game's own on-foot first-person ped camera (`MODE_1STPERSON`,
  `CCam::Process_1rstPersonPedOnPC`) to client scripts, e.g. `setCameraFirstPerson(bool)` and its eye offset; or, the
  smaller one, `setPlayerLookPitch(pitch)` for the local player so a script camera's pitch reaches the shot.
  The first is better: native movement, aim, crosshair and HUD. Check first how SA:O's camera code (CClientCamera,
  CCameraSA) treats a mode it doesn't know, and whether shot sync (multiplayer_shotsync) needs the pitch.
- **Then:** dimmskii-camera uses it for on foot; aiming down the sights; our HUD can stay (it's 1:1) or go.

## Vehicle name text vs. the dashboard

- **What:** the vehicle name (dimmskii-vehicles `name_client.lua`, vanilla's place: script 608, 344,
  right-aligned) draws under the dashboard skin's speedometer and gauges (`dashboard_client.lua`,
  bottom right). Seen in game 2026-12-13; it works otherwise.
- **To decide:** move the name clear of the dashboard while one shows (above it, or left of it),
  or draw it after the dashboard. Both are ours, so either can give way.

## Our own i18n, and what to do with the game's text (undecided)

- **Today:** dimmskii-text reads `american.gxt` (copied at setup) for every resource. We show about 1,300
  of its 16,588 strings (counted 2026-12-13): ~540 keys named in our code and configs (240 from
  MAIN, the rest activity text: quarry, triathlon, dating, burglary, trucking, taxi ...), 567
  `shopping.dat` item names and 200 vehicle names; ~27,000 characters, through ~40 call sites.
- **Not to commit:** Rockstar's text in the repo (the repo's rule for all Rockstar data).
- **The catch with keeping GXT as a source:** retail text comes in five languages (american, french,
  german, italian, spanish), no regional variants (en-US / en-GB, pt-BR ...). An i18n fed by it is
  locked to those; ours shouldn't be.
- **To decide:** our locale model (language + region, fallback chain), and whether vanilla strings
  stay a separate optional layer, get rewritten in our own words, or both, before building it.

## Player appearance (`dimmskii-appearance`)

Faces and skin colours (rolled once per player), hair, facial hair and colours are built, saved and sold by the
barber (2026-12-14): [appearance.md](appearance.md). The user's sources are in `/mnt/shared/gtacharacter`,
the scripts that made ours in `~/ProjectVana/notes/appearance` on the dev machine. Left:

- **Skin in clothes:** legs in shorts and feet in sandals stay CJ's; they need the grey and marker the body has. Some
  shirts and jackets have CJ's dark neck painted in.
- **Hats** don't trim our haircuts.
- **Caine fade is off** (2026-12-14, commented out in `config/appearance.lua`): it crashed the game at `gta_sa.exe+0x3ECABB`.
  Padding its model was meant to fix that ([appearance.md](appearance.md)); whether it did isn't known. Players who had it get the plain cut.
- **An admin command to wipe a player's save** (a new face with it): for now, the row in `players.db`.

## Game types, loadouts and team deathmatch (later)

The user's idea (2026-12-14), not designed yet. The freeroam stays as it is; these are resources on top.

- **Game types:** a "gametypes" or "gamemodes" resource, or each its own (`tdm` first), run as matches.
- **Loadouts:** a resource of its own, optional: weapons (with their settings) and clothes. A game type can
  use it or not; with team deathmatch, one loadout per team archetype.
- **Clothes by archetype:** picked from a restricted selection, such as yellow rags and pants for the Vagos.
- **Maps:** a base per team, and objectives: an objective map and a loadout selector.
- **Settings** for all of it, bases per team included.
- **To decide:** how the two work together, and what a match does with a player's own clothes, weapons and money (their
  freeroam save shouldn't change).
