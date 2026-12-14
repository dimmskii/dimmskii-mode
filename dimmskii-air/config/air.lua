-- Aircraft (docs/air.md). Times in ms, distances in m, speeds in m/s.
AirConfig = {
    -- Airliners between Los Santos, San Fierro and Las Venturas on vanilla's flight recordings. Ours:
    -- how many of each (the meta.xml settings). More planes than the airports have departure spots
    -- start in the air; the waiting spots are on the runways (the ATP mod's), so a busy airport keeps
    -- planes holding until there's room.
    fleet = {
        { setting = "at400", model = 577, count = 2, big = true },     -- AT-400 (vanilla's ticket-desk plane)
        { setting = "andromada", model = 592, count = 2, big = true },
        { setting = "shamal", model = 519, count = 2 },
        { setting = "nevada", model = 553, count = 2 },
    },
    standWait = { 45000, 120000 }, -- at a parking stand before taxiing out (ours: boarding)
    -- Half a big and a small plane's size with some air round it (AT-400: 62 x 59 m, Andromada 44 x 46, Nevada 29 x 22, Shamal
    -- 20 x 19): how far apart planes keep on the ground, and from a runway in use.
    halfSize = { big = 33, small = 16 },
    patience = 120000, -- a plane ready to leave for longer than this goes first at its airport: the others wait, or hold
    wait = { 15000, 40000 },   -- at a departure spot before taking off (ours): they're on the runways, so short
    spotRadius = 30,           -- a spot is crossed by anything rolling this close to it
    margin = 10000,            -- added either side of every runway and spot window
    -- A plane asks to land `join` ms before touchdown; refused, it flies a holding circle there and asks
    -- again each lap, at its own level over that runway: holdStack m higher and holdWiden m wider than
    -- the one below.
    join = 75000, holdRadius = 600, holdSpeed = 55, holdStack = 60, holdWiden = 300,
    pilot = 61,                -- WMYPLT, as the ATP mod (vanilla's ticket desk has no pilot)
    -- Resting height of each plane model's position over the ground, as the game's suspension puts it
    -- (measured: client.lua settles a parked plane once and logs the figure; keep them here).
    rests = { [577] = 0.99, [592] = 2.23, [519] = 1.93 }, -- AT-400, Andromada, Shamal

    -- Elements only near players (dimension 0, outside interiors).
    spawnRange = 600, despawn = 800, -- the meta.xml settings (planesAppearMax, planesRemove) go before these
    tick = 500,
    -- Baggage carts driving round the airports (carts.lua; ours). The first three are meta.xml settings.
    carts = { spawnRange = 200, despawn = 240, max = 6,
              speed = 7, driver = 16,          -- m/s; BMYAP, the baggage handler of vanilla's runway crews
              trailerGap = 3.7,                -- m between one's middle and the next's, when they're made
              turnAt = 5, stopAt = 3,          -- m: this near a point it's there (a stop's reached more closely)
              hiddenAt = 70,                   -- m: not made, or put back on its route, with anyone nearer
              tick = 500, stuckMs = 15000, replaceMs = 180000 }, -- one taken or wrecked is replaced after this long
    abandonedMs = 60000,       -- a plane a player took and left, removed after this once nobody is near

    -- News helicopters (ours): one per city by day, circling one of its heli spots for a while.
    news = { model = 488, perCity = 1, hours = { 7, 22 }, onAir = { 480000, 900000 }, offAir = { 600000, 1200000 },
             speed = 18, crew = { 61, 61 } },
    -- Helicopters passing now and then (ours): checked every `every` for each player, one at a time
    -- around a player. Weights by model.
    -- Models may be added vehicles' names (dimmskii-cars: Little Willy, the Armadillo).
    ambient = { every = 60000, chance = 0.15, models = { [487] = 50, [469] = 25, [563] = 15, [417] = 10, lilwill = 15, armad = 10 },
                speed = 35, distance = 900, height = { 110, 180 } },
    -- A blimp drifting over now and then (ours; dimmskii-cars' Blimp).
    blimp = { model = "blimp", every = 120000, chance = 0.05, speed = 12, distance = 900, height = { 150, 250 } },
    -- Airliners passing high overhead, as vanilla's (CPlane::DoPlaneGenerationAndRemoval), none in its
    -- no-plane zones, no big ones in its no-big-plane zones (CPlane::AreWeInNoPlaneZone,
    -- AreWeInNoBigPlaneZone; gta-reversed). The rest is ours.
    overflights = { every = 90000, chance = 0.12, big = { 577, 592, "airtrain" }, small = { 519, 553, "baron", "at20" },
                    height = { 300, 550 }, speed = 70, distance = 1800 },
    noPlaneZones = { circles = { { -1073, -675, 200 } },
                     boxes = { { -2743, 1300, -2626, 2200 }, { -1668, 541, -1122, 1118 } } },
    noBigPlaneZones = { { 1522, -1237, 800 }, { -1836, 659, 800 } },
}
