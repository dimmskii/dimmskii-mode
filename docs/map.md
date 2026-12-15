# Map (`dimmskii-map`)

One place for everything on the map. Resources publish permanent points; `dimmskii-map` turns them into
radar blips with vanilla's icons, and is where legends, category filters and GPS will live.

## Publishing points

- Put the point on your resource root as element data (server-only), and remove it the same way:
  `setElementData(resourceRoot, "dimmskii:map:" .. id, point, false)`,
  `removeElementData(resourceRoot, "dimmskii:map:" .. id)`. Ids are shared by everyone: prefix them
  (`"spray:3"`).
- A point is `{ category = "...", x, y, z, interior = 0, label = "..." }`, or `{ tag = "<enex name>", ... }`
  for doors: `dimmskii-map` decides the category from the tag (`MapEntranceCategories`) and ignores tags
  it has no category for.
- It doesn't matter which starts first: the points live on the provider's root, `dimmskii-map` picks
  up every running resource's when it starts and each change after; a provider that stops takes its
  points with it (its root goes).
- Every point is an admin warp too (`/warp gas.3`, `/warp spray`: [player.md](player.md)), by
  category, number and zone, through dimmskii-map's `getPoints` export.
- Personal, temporary blips (an activity's targets, a player's girlfriends' homes) stay with the
  activity; the map is for the world's permanent places.

## Categories (`config/categories.lua`)

Icon (vanilla radar sprite), legend name, and short range (shows within `MapShortRange` metres, as
vanilla's shop icons do) or map-wide.

| From | Points |
| --- | --- |
| `dimmskii-interiors` (street doors) | Ammu-Nation, barbers, tattoo parlours, clothes shops, Burger Shot, Cluckin' Bell, Well Stacked Pizza, restaurants, diners, bars, clubs, gyms, casinos, the driving school, 24/7s (ours: `dimmskii-shops/icons/radar_247.png`) |
| `dimmskii-vehicles` | Gas stations (the pumps: the mod's 16 and ours) |
| `dimmskii-encounters` | Encounters while they're out (Bigfoot: `dimmskii-encounters/icons/radar_bigfoot.png`) |
| `dimmskii-shops` | Mod garages, Pay 'n' Sprays |
| `dimmskii-activities` | Race entries, stadium events, the Chiliad Challenge, triathlons, schools (bike, boat, flight), trucking, the quarry, courier pick-ups, the lowrider contest |

`maptest` (console) counts the points by category.

## Client

`dimmskii-map/client.lua` keeps the points; the map and the radar (both ours) draw them, each in its own
interior only. `Map.setHidden(category, true)` hides a category for this player: the hook for a legend
/ filter screen.

## The map (F11, `mapview_client.lua`)

Ours, in place of MTA's: MTA's map is switched off and its key commands (`radar`, `radar_zoom_in/out`,
`radar_move_north/south/east/west`, `radar_attach`, `radar_help`) are taken over. They're MTA "mod
commands": disabled with `toggleControl`, they reach script command handlers instead, so whatever the
player binds to them (F11, the numpad) opens and drives ours. `radar_opacity_*` aren't: ours is opaque.

- **Imagery:** GTA's 144 radar tiles (`radar00`–`radar143`, 500 m squares, `radar00` the north-west
  corner) and the blip sprites from `hud.txd`, both in dimmskii-retaildata (copied at setup:
  `tools/setup_gamefiles.py`), read with dimmskii-lib's `loadGameTxd`. Without them the map
  still works, with no imagery or vanilla icons. Full screen, opaque.
- **On it:** every blip in your dimension and interior (all of them, short-range or not: filters will
  come from the legend), at a smaller size than MTA's; radar areas; you (the radar's arrow, turned your
  way); north; the GPS route. Squares (icon 0 and 1) in the blip's colour. Hovering a blip names it.
- **Moving around:** the cursor starts in the middle of the screen. The move keys pan while held and put
  the cursor back in the middle (the view follows the spot it was on); the mouse takes it anywhere. Left
  drag moves the map; the wheel (or the zoom keys, held) zooms on the cursor, so you can creep across
  the map by zooming. `radar_attach` follows you.
- **Legend:** top right: you, the destination, and each category with points (its icon and name).
- **GPS:** right click or Space asks the server for a route (`dimmskii-map:route`) from you to the road
  nearest the spot, along the vehicle paths (dimmskii-paths' `findRoute`: weighted A*, about 75 ms for the
  longest routes across the map). The route is drawn on the map, and a waypoint blip (41) of your own
  marks the end, on the radar too; it goes when you're within 30 m, or when you right-click the
  destination again. More than 25 m off the route for 2 s, you get a new one to the same place ("Rerouting", at most
  every 5 s; preference `gps.reroute`, on by default). `routetest` (console) routes across the map.

## The radar (`radar_client.lua`)

Ours too: GTA's is hidden (`setPlayerHudComponentVisible("radar", false)`), and ours sits exactly where
GTA's would (SA:O's radar layout, `getPlayerHudComponentProperty("radar", "position" / "size")`: pixels,
with MTA's and SA:O's radar settings applied), drawn with the map's code (`draw_client.lua`).

- **The disc:** the radar tiles around you in a render target, turned by the camera (vanilla) or north
  up (`minimap.rotation`), on the stock radar's water (#738AAF), drawn through a circle (`mask.fx`) with
  vanilla's ring (`radardisc`, a quarter, four times) round it. Indoors: no map, a dark disc with blips.
- **Range:** 150 m from the middle to the rim on foot, out to 300 m driving fast, 480 m flying high.
- **Icons:** every point and blip at `minimap.blipSize`. Nearby icons (short range: the categories
  marked `short`, MTA blips with a visible distance) show within their range times `minimap.blipRange`;
  the rest stay on the rim when off the disc. Squares (icon 0/1) turn into triangles pointing up or down
  for anything more than 4 m above or below you. North on the rim, you in the middle.
- **The GPS route** is drawn on the disc too.
- dimmskii-vehicles' dashboards and fuel gauge show with it (`exports["dimmskii-map"]:isRadarShown()`); another
  script can hide it with `setRadarHidden(true)`.

## The HUD's top right (`hud_client.lua`, `font_client.lua`)

Ours too, 1:1 as vanilla's, for the same reason as the radar: GTA leaves it out under a script camera (first person,
[camera.md](camera.md)). Its components are hidden (`setPlayerHudComponentVisible`) and ours are drawn with the radar
(hidden with it). Everything is the game's own: `CHud::DrawPlayerInfo` and what it calls, read from gta_sa.exe where
gta-reversed hasn't reversed it (health, armour and breath bar positions, the wanted stars).

| What | Where (640 x 448 HUD units, from the right edge) | Look |
| --- | --- | --- |
| Clock | right edge 32 in, 22 down | PRICEDOWN 0.55 x 1.1, light grey, outline 2 |
| Weapon icon | 47 x 58, 32 in plus 17.3% of the screen, 20 down | the weapon model's own `<name>icon` texture (`engineGetModelTextures`); fists: `hud.txd`'s `fist` |
| Ammo | under the icon's middle, 63 down | SUBTITLES 0.3 x 0.7 proportional, light blue, outline 1; "total-clip" |
| Health | 109 wide at 176 health (shorter for less max health), right edge 141 in, 77 down | red bar, blinks under 10 |
| Armour | 62 wide, 94 in, 48 down | light grey bar |
| Breath | 62 wide, 94 in, 62 down; in the water and short of breath | light blue bar |
| Money | right edge 32 in, 89 down; counts to what you have | PRICEDOWN, green `$00000000` or red `-$0000000` |
| Wanted | six stars 18 apart from 29 in, 114 down | GOTHIC `]` 0.605 x 1.21 gold; the rest dark and bigger; blink 2 s after a change |

Rows under the health bar move up while max health is 100 or less, as vanilla's (`GetYPosBasedOnHealth`). The
units are read back from SA:O's health bar size, so they follow its widescreen scaling.

- **Text** is drawn as `CFont` draws it (gta-reversed `Font.cpp`): glyphs from `fonts.txd` (font2: GOTHIC and MENU,
  font1: SUBTITLES and PRICEDOWN), widths from `fonts.dat`, the outline as eight copies. Both are copied from the
  player's game at setup ([setup.md](setup.md)); without them, MTA's own fonts.

dimmskii-map's own points have no MTA blips at all (`client.lua` keeps them as data): the map and the radar
draw each with its category's icon, a vanilla sprite or an image of ours, so the gas stations show
`dimmskii-vehicles/icons/radar_gasstn.png` directly.

## Not yet

Filters from the legend (and saving them per player), SA:O's extended world (radar tiles past the vanilla square: the map covers
only the vanilla 6000 m), and places whose features don't exist yet (safehouses and properties).
