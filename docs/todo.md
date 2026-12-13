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

## Player appearance (`vana-appearance`): skins, hair, beards, colours

The user's sources are in `/mnt/shared/gtacharacter` (scanned 2026-12-13). Nothing built yet.

- **What:** every player is CJ (model 0) in a skin of their own, wearing any clothes. Haircuts and facial hair
  are separate, each with a colour, kept per player like clothes and stats. The barber sells cut,
  facial hair and colour (a grid, as the garage's) with the camera on the face, not from the
  barber's side.
- **What the files showed:** every haircut is a whole head: face, skin and hair in one mesh and one
  picture. The face sits in the same place in that picture in all of them but one (the emo head, a
  different layout). So tinting the picture tints the face too, and a haircut brings its own skin.
- **Plan:** the head is drawn by a shader on `cj_ped_head`, per player: the skin's bald face, the hair
  (grey, with a mask) in its colour over it, then painted facial hair in its own. One hair picture
  then fits every skin. Beards and hair that are separate meshes (made for the hat slot: they have
  only Fat and Normal shapes) go on the head bone, so hats still work.
- **Clothes on other skins:** shirts and vests are see-through where skin shows, so the body's skin comes from
  `player_torso`. Shorts, sandals and bare legs have skin painted in: those need a version per skin.
- **Sizes:** the game layers body pictures pixel by pixel, unchecked, so everything on one body part must be
  the same size. The white CJ pack is all 1024 (926 MB unpacked); scale it to vanilla's size, and
  scale any other clothes to it. The head is one layer, so it can be larger.
- **New names:** the server's `addPedClothes` only takes vanilla names; clients can add more
  (`engineAddClothingTXD`, `engineAddClothingModel`, `addClothingModel`), so ours are synced as
  element data and put on by each client.
- **Haircuts kept:** player_face, bald, highfade, highafro, wedge, slope, jhericurl, cornrows, cornrowsb,
  tramline, groovecut, mohawk, afro, flattop, elvishair. Hidden: the 18 named for a colour or facial hair.
- **To check in game first:** that a body skin can differ per player (the base layer may be one for all).
