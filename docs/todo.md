# Dev notes: planned work

Decided directions not built yet. Each entry: what, why, and where it starts.

## Vehicle systems as server actions (radio, sirens, horn ...)

- **What:** the radio, sirens and the like become server-side actions like everything else in
  [controls.md](controls.md) (`/engine`, `/lights`): the game's control (radio keys, horn/siren key)
  is only the usual redirect to the action's command, and the server decides who may and what
  happens. Which of the game's own handling and ours runs first is then just a client question.
- **Radio presence:** today only vehicles whose radio type is `civilian` play stations
  (`vana-vehicles/config/radio.lua`, `assignRadio` in `radio.lua`); added models (vana-cars) take
  their vanilla parent's type. A server switch giving every vehicle a radio belongs with this work:
  keep the type table and its checks, the switch only widens who gets a station.
- **Keep:** only the driver switches stations (decided 2026-10).

## Vehicle name text vs. the dashboard

- **What:** the vehicle name (vana-vehicles `name_client.lua`, vanilla's place: script 608, 344,
  right-aligned) draws under the dashboard skin's speedometer and gauges (`dashboard_client.lua`,
  bottom right). Seen in game 2026-12-13; it works otherwise.
- **To decide:** move the name clear of the dashboard while one shows (above it, or left of it),
  or draw it after the dashboard. Both are ours, so either can give way.

## Our own i18n, and what to do with the game's text (undecided)

- **Today:** vana-text reads `american.gxt` (copied at setup) for every resource. We show about 1,300
  of its 16,588 strings (counted 2026-12-13): ~540 keys named in our code and configs (240 from
  MAIN, the rest activity text: quarry, triathlon, dating, burglary, trucking, taxi ...), 567
  `shopping.dat` item names and 200 vehicle names; ~27,000 characters, through ~40 call sites.
- **Not to commit:** Rockstar's text in the repo (the repo's rule for all Rockstar data).
- **The catch with keeping GXT as a source:** retail text comes in five languages (american, french,
  german, italian, spanish), no regional variants (en-US / en-GB, pt-BR ...). An i18n fed by it is
  locked to those; ours shouldn't be.
- **To decide:** our locale model (language + region, fallback chain), and whether vanilla strings
  stay a separate optional layer, get rewritten in our own words, or both, before building it.

## One resource for the retail files: `vana-retaildata`

Decided 2026-12-13, not built yet; before the barbershops.

- **What:** every file copied from a GTA:SA install in one resource with no scripts: `hud.txd`, `LD_BEAT.txd` and
  the radar tiles (today vana-gametextures), `american.gxt` (vana-text), `shopping.dat` (vana-shops),
  the population files (vana-population), the converters' inputs (vana-paths, vana-trains, vana-air) and
  CJ's face (`vana-appearance/local`). It replaces vana-gametextures.
- **Who reads it:** as now, through vana-lib. vana-text, vana-shops and vana-population keep their work
  and only change where they read from. Our own map data stays in `[data]/vana-data-*`.
- **Not in git at all:** `tools/setup_gamefiles.py` makes the folder, its `meta.xml` too. One folder to copy to
  another machine.
- **Each file fails alone:** MTA refuses a resource when one file in its meta is missing. Today that already
  ties unrelated things together: no `hud.txd` also costs the dance floor its arrows (`LD_BEAT.txd`; it
  falls back to plain ones) and the garages their icons. So the script lists only the files it found, and
  each reader does without its own. `MapDraw.load` has to change for that: without `hud.txd` it
  doesn't load the radar tiles either. A file deleted by hand afterwards still stops the whole
  resource: run the script again.
- **Moving over:** the script first takes files from their old places (these, and the older `vana-map/data`
  and `vana-activities/data`), so an existing install needs no GTA folder. Then the `mtaserver.conf`
  line changes name.
- **Not changed by it:** `aclrequest allow vana-lib all` is still needed, and where our text comes from stays
  undecided (above).

## Player appearance (`vana-appearance`): skins, hair, beards, colours

The user's sources are in `/mnt/shared/gtacharacter` (scanned 2026-12-13). The in-game test is built ([appearance.md](appearance.md), `/appearance`); the
barber, saving and the separate beard and hair meshes aren't.

- **What:** every player is CJ (model 0) wearing any clothes, with a **face** of their own (what is left of a
  "skin" once hair, beard and colour are separate), and a skin colour. Haircuts and facial hair are separate, each with a colour. All of it kept per
  player like clothes and stats. The barber sells cut, facial hair and colour (a grid, as the
  garage's) with the camera on the face, not from the barber's side.
- **What the files showed:** every haircut is a whole head: face, skin and hair in one mesh and one
  picture. The face sits in the same place in that picture in all of them but one (the emo head, a
  different layout). So tinting the picture tints the face too, and a haircut brings its own skin.
- **Plan:** the head is drawn by a shader on `cj_ped_head`, per player: the skin's bald face, the hair
  (grey, with a mask) in its colour over it, then painted facial hair in its own. One hair picture
  then fits every skin. Beards and hair that are separate meshes (made for the hat slot: they have
  only Fat and Normal shapes) go on the head bone, so hats still work.
- **Hair pictures, done (2026-12-13):** cut out, greyed and checked on rendered heads in several colours, faces
  and skin colours: 13 cuts from the white CJ pack, 7 third-party ones, and painted beard, goatee and moustache. Masks come
  from comparing two versions of a picture (black and blond, bald and not). Results in
  `/mnt/shared/gtacharacter/converted`; scripts on the dev machine, `~/ProjectVana/notes/appearance`.
  Left: Loc Dog's charms take the hair's colour; the emo head is not used.
- **Skin colour:** the bald faces bleach well (eyes and teeth left alone). For the body: one grey
  `player_torso` for everyone, its transparency set to a marker value. The game pastes clothes over
  it with their own, so a shader on `cj_ped_torso` can tell skin from cloth and colour only the skin, per
  player. Shorts, sandals and bare legs have skin painted in: theirs need the same marker.
- **Sizes:** the game layers body pictures pixel by pixel, unchecked, so everything on one body part must be
  the same size. The white CJ pack is all 1024 (926 MB unpacked); scale it to vanilla's size, and
  scale any other clothes to it. The head is one layer, so it can be larger.
- **New names:** the server's `addPedClothes` only takes vanilla names; clients can add more
  (`engineAddClothingTXD`, `engineAddClothingModel`, `addClothingModel`), so ours are synced as
  element data and put on by each client.
- **Haircuts kept:** player_face, bald, highfade, highafro, wedge, slope, jhericurl, cornrows, cornrowsb,
  tramline, groovecut, mohawk, afro, flattop, elvishair. Hidden: the 18 named for a colour or facial hair.
- **To check in game first:** that the marker survives the game's outfit builder (it copies the body picture; its
  blending for fat and muscle should only touch colour).
