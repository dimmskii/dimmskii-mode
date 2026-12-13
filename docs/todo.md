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
