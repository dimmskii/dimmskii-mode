-- Console-only: runs hours of the airliners' timetable (schedule.lua) and the circuits, and checks
-- them: every plane keeps flying, never jumps (from one leg to the next), no two planes are ever
-- within 25 m of each other on the ground (nor, with stands, near enough to touch wings), none waits for ever, and the circuit planes
-- keep their spacing. No elements are made.
-- Plain Lua apart from the command, so it also runs offline.
AirTest = {}

local DT, HOURS, CLOSE = 1000, 4, 25

function AirTest.run(seed)
    local rnd = 0
    local function random(a, b)
        rnd = (rnd * 1103515245 + 12345 + (seed or 1234)) % 2147483648
        return a + rnd % (b - a + 1)
    end
    AirSchedule.prepare()
    local live = AirSchedule.swapBookings({}) -- the running timetable's, put back at the end
    local counts = {}
    for _, f in ipairs(AirConfig.fleet) do counts[f.setting] = f.count end
    local planes = AirSchedule.build(counts, 0, random)
    local flights, longestWait, close, waitedSince = {}, 0, 0, {}
    local closest, tight, passes = math.huge, 0, 0
    local halves = {}
    for _, f in ipairs(AirConfig.fleet) do halves[f.model] = AirConfig.halfSize[f.big and "big" or "small"] end
    local last, jumps, worst = {}, 0, 0
    local holdLaps, topLevel, lapStarts = 0, 0, {}
    for now = 0, HOURS * 3600 * 1000, DT do
        for _, plane in pairs(planes) do
            local _, x, y, z = AirSchedule.at(plane, now)
            local l = last[plane.id]
            if l then
                local d = math.sqrt((x - l[1]) ^ 2 + (y - l[2]) ^ 2 + (z - l[3]) ^ 2)
                worst = math.max(worst, d)
                if d > 120 * DT / 1000 then jumps = jumps + 1 end
            end
            last[plane.id] = { x, y, z }
            local leg = plane.legs[1]
            if leg.desc.kind == "hold" and lapStarts[plane.id] ~= leg.start then
                lapStarts[plane.id] = leg.start
                holdLaps = holdLaps + 1
                topLevel = math.max(topLevel, plane.stack or 0)
            end
            local before = plane.state
            AirSchedule.step(plane, now, random, nil, planes)
            if before == "wait" and plane.state ~= "wait" then flights[plane.id] = (flights[plane.id] or 0) + 1 end
            if plane.state == "wait" then
                waitedSince[plane.id] = waitedSince[plane.id] or now
                longestWait = math.max(longestWait, now - waitedSince[plane.id])
            else
                waitedSince[plane.id] = nil
            end
        end
        if now % 2000 == 0 then
            -- On the ground (or nearly): no two planes close together.
            local pos = {}
            for _, plane in pairs(planes) do
                local leg, x, y, z = AirSchedule.at(plane, now)
                local low = leg.desc.kind ~= "flight" or z < 40
                if low then pos[#pos + 1] = { plane = plane, x = x, y = y, z = z, ground = leg.desc.kind ~= "hold",
                    spot = leg.desc.kind == "park" or leg.desc.kind == "taxi", half = halves[plane.model] } end
            end
            for i = 1, #pos do
                for j = i + 1, #pos do
                    local a, b = pos[i], pos[j]
                    local d = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
                    -- In the holds they're far up and pass through each other (client.lua): only told.
                    if not (a.ground and b.ground) then
                        if d < CLOSE then passes = passes + 1 end
                    else
                        if d < closest then closest = d end
                        if d < CLOSE then close = close + 1 end
                    end
                    if a.spot and b.spot and d < a.half + b.half then tight = tight + 1 end
                end
            end
        end
        if now % 600000 == 0 and AirTest.pause then
            -- The server's timetable runs between these pauses: on its own bookings.
            local mine = AirSchedule.swapBookings(live)
            AirTest.pause()
            live = AirSchedule.swapBookings(mine)
        end
        AirSchedule.prune(now)
    end

    local lines, ok = {}, true
    local function check(cond, text) if not cond then ok = false end lines[#lines + 1] = (cond and "ok   " or "FAIL ") .. text end
    local n = 0
    for id, plane in pairs(planes) do
        n = n + 1
        lines[#lines + 1] = ("     plane %d (model %d): %d flights"):format(id, plane.model, flights[id] or 0)
        check((flights[id] or 0) >= HOURS * 2, ("plane %d kept flying"):format(id))
    end
    local total = 0
    for _, f in pairs(flights) do total = total + f end
    lines[#lines + 1] = ("     %d flights, %d holding laps, the highest hold level %d; %d s within %d m of another in the holds"):format(total, holdLaps, topLevel, passes * 2, CLOSE)
    check(jumps == 0, ("no plane jumps (fastest %.0f m/s)"):format(worst * 1000 / DT))
    check(close == 0, ("no two planes within %d m on the ground (closest %.0f m)"):format(CLOSE, closest))
    if #AirSchedule.waitSpots() > 0 and AirSpots[AirSchedule.waitSpots()[1]].stand then
        check(tight == 0, "no two parked or taxiing planes near enough to touch wings")
    end
    check(longestWait < 15 * 60000, ("nobody waited 15 minutes at a spot (longest %.1f min)"):format(longestWait / 60000))

    -- Circuits: the planes spaced evenly round the loop never meet.
    for _, c in ipairs(Circuits) do
        local frames = Legs.build({ kind = "spline", points = c.points, closed = true })
        local lap = Legs.duration(frames)
        local count = #(c.models or {})
        local nearest = math.huge
        for t = 0, lap, 500 do
            for i = 1, count do
                for j = i + 1, count do
                    local ax, ay, az = Legs.sample(frames, (t + (i - 1) * lap / count) % lap)
                    local bx, by, bz = Legs.sample(frames, (t + (j - 1) * lap / count) % lap)
                    nearest = math.min(nearest, math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2 + (az - bz) ^ 2))
                end
            end
        end
        lines[#lines + 1] = ("     circuit %s: %d planes, %.0f s a lap"):format(c.id, count, lap / 1000)
        check(nearest > 100, ("circuit %s planes never within 100 m (closest %.0f m)"):format(c.id, nearest))
    end
    -- The baggage carts' rounds: no sharp turns with trailers on, and nowhere a plane's wings can be, parked or taxiing.
    for _, r in ipairs(CartRoutes) do
        local length, sharpest = CartLap(r)
        local nearest, where = math.huge, "nothing"
        local function against(x, y, half, what)
            for i, p in ipairs(r.points) do
                local q = r.points[i % #r.points + 1]
                local dx, dy = q.x - p.x, q.y - p.y
                local t = math.max(0, math.min(1, ((x - p.x) * dx + (y - p.y) * dy) / math.max(dx * dx + dy * dy, 0.01)))
                local d = math.sqrt((p.x + dx * t - x) ^ 2 + (p.y + dy * t - y) ^ 2) - half
                if d < nearest then nearest, where = d, what end
            end
        end
        for id, s in pairs(AirSpots) do
            if s.airport == r.airport then against(s.x, s.y, AirConfig.halfSize[s.stand == "small" and "small" or "big"], id) end
        end
        for _, way in ipairs(TaxiRoutes) do
            local from, to = AirSpots[way.from], AirSpots[way.to]
            if from and to and from.airport == r.airport then
                local half = AirConfig.halfSize[(from.stand == "small" or to.stand == "small") and "small" or "big"]
                for i = 2, #way.points do
                    local a, b = way.points[i - 1], way.points[i]
                    local steps = math.ceil(getDistanceBetweenPoints2D(a[1], a[2], b[1], b[2]) / 4)
                    for k = 0, steps do against(a[1] + (b[1] - a[1]) * k / steps, a[2] + (b[2] - a[2]) * k / steps, half, way.id) end
                end
            end
        end
        lines[#lines + 1] = ("     carts %s: %d points, %.0f m round, sharpest turn %.0f degrees, %.0f m from the nearest wing (%s)"):format(r.id, #r.points, length, sharpest, nearest, where)
        check(sharpest < 65 and nearest > 2, "carts " .. r.id .. " turn gently and stay clear of the planes")
    end
    lines[#lines + 1] = ok and ("PASS: %d planes, %d h"):format(n, HOURS) or "FAIL"
    AirSchedule.swapBookings(live)
    return ok, lines
end

-- In the server: a coroutine resumed every frame.
if addCommandHandler then
    addCommandHandler("airtest", function(source, _, seed)
        if getElementType(source) ~= "console" then return end
        local t0 = getTickCount()
        local co = coroutine.create(function()
            local _, lines = AirTest.run(tonumber(seed))
            for _, line in ipairs(lines) do outputServerLog("[airtest] " .. line) end
            outputServerLog(("[airtest] took %d ms"):format(getTickCount() - t0))
        end)
        AirTest.pause = coroutine.yield
        local timer
        timer = setTimer(function()
            local ok, err = coroutine.resume(co)
            if not ok then outputServerLog("[airtest] ERROR: " .. tostring(err)) end
            if coroutine.status(co) == "dead" then killTimer(timer) end
        end, 50, 0)
    end)
end
