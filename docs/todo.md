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
