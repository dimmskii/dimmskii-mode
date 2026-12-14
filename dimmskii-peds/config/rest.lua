-- People sitting down and lying about (rest.lua; the places are map data: config/maps.lua,
-- [data]/dimmskii-data-peds). Vanilla's numbers unless it says ours.
RestConfig = {
    seatHours = { 9, 20 },      -- benches, loungers and steps are used from 9:00 until 20:00 (CPopulation::IsCorrectTimeOfDayForEffect)
    sunHours = { 10, 18 },      -- sunbathing (CTaskComplexSunbathe::CanSunbathe) ...
    sunWeathers = { [0] = true, true, true, true, [5] = true, [6] = true, [10] = true, [11] = true, [13] = true, [14] = true, [17] = true, [18] = true }, -- ... in these weathers only (sunny and extra sunny)
    sunbathers = 0.75,          -- of the beach's own people (peds.ide's STAT_BEACH_*) who appear by free sand lie or sit down there
    seated = 0.5,               -- of the others who appear near a free seat sit on it (one at a seat for each on the pavement) ...
    maxShare = 0.5,             -- ... while no more than this share of the people around are resting (ours: sitters stay, walkers leave)
    near = 45,                  -- m: how far from where they'd have appeared a place may be (ours)
    noRest = { PROSTITUTE = true, BUM = true, CRIMINAL = true, DEALER = true, COP = true, MEDIC = true, FIREMAN = true }, -- peds.ide types that don't (PedMICanBeCreatedAtAttractor)
    sitShort = { 15000, 60000 }, shortChance = 0.4, -- ms: that many get up again after this long; the others stay until it closes (gDefaultTaskTime)
    sunMs = { 180000, 480000 }, -- ours: a sunbather gets up and walks on after this long
    -- Walkers passing a free seat (ours; vanilla's answer its attractor's event).
    passing = { everyMs = 3000, chance = 0.1, distance = 6, lateMs = 12000 },
    towels = { 1640, 1641, 1642, 1643 }, lotion = 1644, lotionChance = 0.25, -- what's laid down under a sunbather, and by one in four
    moved = 1.5,                -- m: one this far from its place isn't resting any more (pushed, or ran)
    upMs = 3200,                -- getting up takes this long before it walks on
    startledMs = 6000,          -- one of the game's own reactions (a shot, a fright) gets this long before it's told to walk again
}

-- The animations of each way of resting: down, staying, up ({ block, name }), who does it and where.
RestPoses = {
    seat = { down = { "PED", "SEAT_down", 1500 }, stay = { "PED", "SEAT_idle" }, up = { "PED", "SEAT_up", 1200 }, kinds = { seat = true } },
    step = { down = { "ATTRACTORS", "Stepsit_in", 1650 }, stay = { "ATTRACTORS", "Stepsit_loop" }, up = { "ATTRACTORS", "Stepsit_out", 1650 }, kinds = { step = true } },
    back = { down = { "SUNBATHE", "Lay_Bac_in", 2300 }, stay = { "BEACH", "Lay_Bac_Loop" }, up = { "SUNBATHE", "Lay_Bac_out", 3000 }, kinds = { towel = true, grass = true } },
    front = { down = { "SUNBATHE", "batherdown", 3900 }, stay = { "BEACH", "bather" }, kinds = { towel = true } }, -- (batherup walks off 3 m: not used)
    sitM = { down = { "SUNBATHE", "ParkSit_M_in", 2300 }, stay = { "BEACH", "ParkSit_M_loop" }, up = { "SUNBATHE", "ParkSit_M_out", 2000 }, kinds = { towel = true, grass = true }, sex = "male" },
    sitW = { down = { "SUNBATHE", "ParkSit_W_in", 4000 }, stay = { "BEACH", "ParkSit_W_loop" }, up = { "SUNBATHE", "ParkSit_W_out", 2650 }, kinds = { towel = true, grass = true }, sex = "female" },
    waitW = { down = { "SUNBATHE", "SitnWait_in_W", 4600 }, stay = { "BEACH", "SitnWait_loop_W" }, up = { "SUNBATHE", "SitnWait_out_W", 2650 }, kinds = { towel = true, grass = true }, sex = "female" },
}
