# Weather (`dimmskii-weather`)

Vanilla's weather, by region: Los Santos, San Fierro, Las Venturas, the desert and the countryside
(`CWeather::UpdateWeatherRegion`'s borders, `regions.lua`) each have a list of 64 weathers, one per game hour,
round and round (`config/weather.lua`, the original's lists). During an hour the last one turns into the new one.

- **The server counts.** All regions are at the same step, a random one when it starts, and move on every game
  hour with or without players. So it knows the weather anywhere, and everyone in a place has the same.
- **Clients show it** (`client.lua`): the region the camera's in. As in vanilla, crossing into another region takes
  over with the next game hour (a minute at most), without a jump. After a warp or a respawn (300 m at once) it's
  shown right away. Indoors it stays the weather outside the door.
- **How often it's bad**, in hours of 64: San Fierro 4 of rain and 6 of fog, the countryside 4 and 4, the desert 8 of
  sandstorm, Los Santos 1 of rain, Las Venturas none.
- **`/weather`** (`command.weather`): each region's weather now and the next three hours. `/weather rain` (or another word, or
  an id 0-19) keeps that everywhere until `/weather auto`; it's the `locked` setting, kept across restarts. `/weather next` moves on an hour.
- `weathertest` (console): the lists, the regions, the factors.

## What it does

The game itself, from the weather a client shows: wet roads grip less, headlights come on in fog and on wet roads,
lightning, the sounds, the wind.

Ours, on the server:

| What | Where | |
| --- | --- | --- |
| Fewer civilians on foot in the rain, down to a fifth | dimmskii-population | Vanilla's (`CPopCycle`) |
| Drivers ease off: to 80% of their speed in rain, 70% in fog, 60% in a sandstorm | dimmskii-traffic | Ours: `drive` in `WeatherRules` |
| The DJs talk about rain or fog coming within 3 hours where most listeners are | dimmskii-radio | Vanilla's forecast |
| Animals' and encounters' weather (`weather`; `params="weather=9"`) | dimmskii-wildlife, dimmskii-encounters | None uses it yet |

## Exports (server)

| Export | |
| --- | --- |
| `getWeatherAt(x, y)` | the weather id it's turning from, the one it's turning into, how far (0-1), the region |
| `getConditionsAt(x, y)` | `{ rain, fog, sand }`, each 0-1 |
| `isWeatherAt(x, y, id)` | it's that now, or turning into it |
| `isWeatherComing(x, y, id, hours)` | it's that now or within so many hours |
| `getPedFactorAt(x, y)`, `getDriveFactorAt(x, y)` | how many civilians are out, how fast drivers go (0-1) |

MTA's own `getWeather` on the server says nothing here: it has one weather for everyone, which we don't use.
