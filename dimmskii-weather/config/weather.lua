-- Weather by region, as vanilla's CWeather: each region has a list of 64 weathers (ids: WeatherTypes), one per game
-- hour, round and round. During an hour the last one turns into this one. All regions are at the same
-- step, which the server counts (server.lua).
WeatherRegions = { "la", "sf", "lv", "desert", "country" }
WeatherRegionNames = { la = "Los Santos", sf = "San Fierro", lv = "Las Venturas", desert = "the desert", country = "the countryside" }

-- Vanilla's lists. Edit freely: any length works.
WeatherLists = {
    la = {
        2, 2, 0, 0, 0, 2, 2, 2, 3, 0, 3, 2, 0, 0, 3, 3,
        3, 4, 4, 0, 0, 1, 1, 0, 2, 2, 2, 2, 2, 2, 2, 2,
        2, 2, 3, 3, 3, 3, 3, 3, 2, 2, 3, 3, 0, 0, 16, 0,
        4, 1, 1, 1, 1, 0, 0, 2, 2, 2, 2, 2, 2, 2, 2, 2,
    },
    sf = {
        5, 5, 5, 5, 5, 7, 7, 9, 9, 7, 5, 5, 5, 5, 5, 7,
        7, 7, 8, 8, 7, 7, 5, 5, 5, 5, 6, 6, 5, 7, 9, 9,
        7, 5, 5, 7, 5, 5, 6, 6, 5, 5, 5, 7, 7, 8, 8, 7,
        7, 9, 9, 5, 5, 6, 6, 6, 5, 5, 6, 7, 7, 6, 6, 5,
    },
    lv = {
        11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11,
        11, 11, 11, 10, 10, 10, 10, 10, 11, 11, 11, 11, 11, 11, 11, 11,
        11, 10, 11, 11, 11, 11, 10, 11, 11, 11, 11, 11, 11, 11, 11, 11,
        11, 11, 11, 11, 11, 11, 11, 11, 10, 10, 12, 12, 10, 12, 10, 10,
    },
    desert = {
        17, 17, 17, 19, 19, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17,
        17, 17, 17, 18, 18, 18, 18, 18, 17, 17, 17, 17, 17, 17, 17, 17,
        17, 17, 17, 17, 17, 19, 19, 19, 17, 17, 17, 17, 17, 17, 17, 17,
        17, 17, 18, 18, 18, 17, 17, 17, 17, 17, 17, 17, 19, 19, 19, 17,
    },
    country = {
        13, 13, 13, 13, 13, 13, 13, 13, 14, 15, 9, 9, 15, 14, 13, 14,
        14, 13, 13, 13, 13, 14, 14, 13, 13, 13, 13, 13, 13, 13, 13, 13,
        13, 13, 14, 14, 14, 14, 14, 14, 15, 9, 9, 15, 16, 16, 16, 16,
        15, 14, 14, 14, 14, 13, 13, 13, 13, 13, 13, 13, 13, 13, 13, 13,
    },
}

-- Weather ids: what they're called here, and what they bring (rain, fog, sand; none: dry and clear).
WeatherTypes = {
    [0] = { "extra sunny (LS)" }, { "sunny (LS)" }, { "extra sunny, smog (LS)" }, { "sunny, smog (LS)" }, { "cloudy (LS)" },
    { "sunny (SF)" }, { "extra sunny (SF)" }, { "cloudy (SF)" }, { "rain (SF)", "rain" }, { "fog", "fog" },
    { "sunny (LV)" }, { "extra sunny (LV)" }, { "cloudy (LV)" },
    { "extra sunny (country)" }, { "sunny (country)" }, { "cloudy (country)" }, { "rain (country)", "rain" },
    { "extra sunny (desert)" }, { "sunny (desert)" }, { "sandstorm", "sand" },
}

-- For /weather: a word for a weather everywhere.
WeatherWords = { sunny = 1, clear = 0, smog = 2, cloudy = 4, rain = 8, fog = 9, sandstorm = 19 }

-- What our own people do in it.
WeatherRules = {
    -- Pedestrians in the rain: vanilla's (CPopCycle: civilians x (1 - sqrt(rain) x 0.8)).
    pedsInRain = 0.8,
    -- Drivers ease off (ours): this much of their speed at its worst.
    drive = { rain = 0.8, fog = 0.7, sand = 0.6 },
}
