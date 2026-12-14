-- The airliners' timetable, as the server keeps it whether or not anyone is near: each plane waits at a
-- parking stand, taxis out to a departure spot, takes off on a vanilla flight recording, lands, taxis to a stand at that
-- airport, waits, and so on. (An airport without stands: they wait at the departure spots, on the runways.) Plain Lua (no MTA calls), so the self-test (test.lua) can run hours of it.
-- Runways and spots are booked as time windows. A plane takes off once its takeoff roll is clear;
-- AirConfig.join ms before touchdown it asks for its landing roll, the taxi after it and the spot it
-- will wait at, and holds in a circle until it has them (the recording is rejoined where it was left).
-- Every spot a roll or taxi passes (within AirConfig.spotRadius) is booked too, so nothing rolls through
-- a waiting plane. A grounded plane can always leave, so the airports never lock each other up.
-- A plane: { id, model, state = "wait" | "flight" | "taxi" | "out", spot, flight, legs = { { desc,
--            frames, start, duration }, ... }, readyAt, approachAt, holding, holdRunway, stack, levelFreeAt }
AirSchedule = {}

local C = AirConfig
local INF = math.huge

local flightInfo = {}  -- flight id -> { frames, duration, liftoff, touchdown, origin, arrival, groundFrom, groundTo }
local routesFrom = {}  -- arrival spot id -> { route, ... } with route.frames, .duration, .crossed
local waitSpots = {}   -- ids of the spots planes wait at: the stands, or the departure spots without any
local runwayLines = {} -- runway -> { x0, y0, x1, y1 }: where planes roll on it

local bigModels = {}
for _, f in ipairs(C.fleet) do bigModels[f.model] = f.big or false end
local function sizeOf(plane) return bigModels[plane.model] ~= false and "big" or "small" end -- (one it doesn't know: big)
local function fits(plane, spot) return spot.stand ~= "small" or sizeOf(plane) == "small" end

-- How near a plane of a size passes to a spot and is in the way of one there.
local function reach(spot, size) return spot.stand and C.halfSize[spot.stand] + C.halfSize[size] or C.spotRadius end
local function near(x, y, spot, size) return (x - spot.x) ^ 2 + (y - spot.y) ^ 2 < reach(spot, size) ^ 2 end

-- Spots a plane of a size passes on a run of frames (from t0 to t1 ms into them), but for `but` and `but2`.
local function crossed(frames, t0, t1, size, but, but2)
    local out = {}
    for _, fr in ipairs(frames) do
        if fr.t >= t0 and fr.t <= t1 then
            for id, spot in pairs(AirSpots) do
                if not out[id] and id ~= but and id ~= but2 and near(fr.x, fr.y, spot, size) then out[id] = true end
            end
        end
    end
    return out
end

-- When a run of frames is on a runway, or too near it for another plane to use it: from, to (ms), or nil.
local function onRunway(frames, line, size)
    local dx, dy = line[3] - line[1], line[4] - line[2]
    local len2 = dx * dx + dy * dy
    local within, from, to = (C.halfSize.big + C.halfSize[size]) ^ 2, nil, nil
    for _, fr in ipairs(frames) do
        local f = len2 > 0 and math.max(0, math.min(1, ((fr.x - line[1]) * dx + (fr.y - line[2]) * dy) / len2)) or 0
        if (fr.x - line[1] - dx * f) ^ 2 + (fr.y - line[2] - dy * f) ^ 2 < within then from, to = from or fr.t, fr.t end
    end
    return from, to
end

function AirSchedule.prepare()
    flightInfo, routesFrom, waitSpots, runwayLines = {}, {}, {}, {}
    local departures = {}
    for id, spot in pairs(AirSpots) do
        if spot.stand then waitSpots[#waitSpots + 1] = id elseif #spot.departs > 0 then departures[#departures + 1] = id end
    end
    if #waitSpots == 0 then waitSpots = departures end
    table.sort(waitSpots)
    -- A runway's line: between the two ends of the rolls on it, along the heading of its spots.
    local function roll(spot, frames, t0, t1)
        local h = math.rad(spot.heading)
        local ax, ay = -math.sin(h), math.cos(h)
        local line = runwayLines[spot.runway] or { spot.x, spot.y, spot.x, spot.y }
        runwayLines[spot.runway] = line
        for _, fr in ipairs(frames) do
            if fr.t >= t0 and fr.t <= t1 then
                local function along(x, y) return (x - spot.x) * ax + (y - spot.y) * ay end
                local at, a, b = along(fr.x, fr.y), along(line[1], line[2]), along(line[3], line[4])
                if at < math.min(a, b) then
                    if a < b then line[1], line[2] = fr.x, fr.y else line[3], line[4] = fr.x, fr.y end
                elseif at > math.max(a, b) then
                    if a < b then line[3], line[4] = fr.x, fr.y else line[1], line[2] = fr.x, fr.y end
                end
            end
        end
    end
    for id, flight in pairs(Flights) do
        local frames = flight.frames
        if #frames > 1 then
            local liftoff, touchdown = Legs.groundTimes(frames)
            local info = { frames = frames, duration = Legs.duration(frames), liftoff = liftoff, touchdown = touchdown }
            for sid, spot in pairs(AirSpots) do
                for _, f in ipairs(spot.departs) do if f == id then info.origin = sid end end
                for _, f in ipairs(spot.arrives) do if f == id then info.arrival = sid end end
            end
            info.groundFrom = crossed(frames, 0, liftoff, "big")
            info.groundTo = crossed(frames, touchdown, info.duration, "big")
            if info.origin and info.arrival then
                flightInfo[id] = info
                roll(AirSpots[info.origin], frames, 0, liftoff)
                roll(AirSpots[info.arrival], frames, touchdown, info.duration)
            end
        end
    end
    for _, route in ipairs(TaxiRoutes) do
        local from, to = AirSpots[route.from], AirSpots[route.to]
        if from and to and #route.points > 1 then
            route.desc = { kind = "taxi", points = route.points, from = from.heading, to = to.heading }
            route.frames = Legs.build(route.desc)
            route.duration = Legs.duration(route.frames)
            route.crossed, route.on = {}, {} -- by plane size: the spots it passes; the runways, and when it's on them
            for size in pairs(C.halfSize) do
                route.crossed[size] = crossed(route.frames, 0, route.duration, size, route.from, route.to)
                route.on[size] = {}
                for _, rw in ipairs(route.runways) do
                    local on, off = 0, route.duration
                    if runwayLines[rw] then on, off = onRunway(route.frames, runwayLines[rw], size) end
                    if on then route.on[size][rw] = { on, off } end
                end
            end
            routesFrom[route.from] = routesFrom[route.from] or {}
            table.insert(routesFrom[route.from], route)
        end
    end
end

function AirSchedule.flightInfo(id) return flightInfo[id] end
function AirSchedule.routes()
    local out = {}
    for _, list in pairs(routesFrom) do for _, r in ipairs(list) do out[#out + 1] = r end end
    return out
end
function AirSchedule.waitSpots() return waitSpots end

-- Bookings: resource ("spot:<id>", "runway:<id>") -> { { from, to, owner }, ... }.
local bookings = {}

-- The bookings in use, swapped for others (the self-test runs on its own, never the live timetable's).
function AirSchedule.swapBookings(other)
    local current = bookings
    bookings = other or {}
    return current
end

local function free(key, a, b, owner)
    for _, w in ipairs(bookings[key] or {}) do
        if w.owner ~= owner and w.from < b and a < w.to then return false end
    end
    return true
end

local function book(key, a, b, owner)
    bookings[key] = bookings[key] or {}
    table.insert(bookings[key], { from = a, to = b, owner = owner })
end

-- Ends a plane's open booking of a spot (it leaves it), or all its bookings (taken, removed).
function AirSchedule.release(owner, key, at)
    for k, list in pairs(bookings) do
        for i = #list, 1, -1 do
            local w = list[i]
            if w.owner == owner and (not key or k == key) then
                if at and w.to == INF then w.to = at elseif not at then table.remove(list, i) end
            end
        end
    end
end

-- Old bookings dropped.
function AirSchedule.prune(now)
    for _, list in pairs(bookings) do
        for i = #list, 1, -1 do if list[i].to < now - 60000 then table.remove(list, i) end end
    end
end

-- A spot nobody holds or will hold from now on (for placing a plane), or nil.
function AirSchedule.isSpotFree(id, now) return free("spot:" .. id, now, INF, nil) end

-- obstacles(spotId) -> true: something not ours stands there (a taken plane): never booked through.
local function allFree(wins, plane, obstacles)
    for _, w in ipairs(wins) do
        local id = w[1]:match("^spot:(.+)$")
        if not free(w[1], w[2], w[3], plane) or id and obstacles and obstacles(id) then return false end
    end
    return true
end

local function shuffled(list, random)
    local out = {}
    for i, v in ipairs(list) do out[i] = v end
    for i = #out, 2, -1 do
        local j = random(1, i)
        out[i], out[j] = out[j], out[i]
    end
    return out
end

-- The plane at an airport that has been ready to leave for longest, once past AirConfig.patience: next on its runways.
local function overdue(airport, planes, now)
    local first
    for _, p in pairs(planes or {}) do
        if p.state == "wait" and AirSpots[p.spot].airport == airport and now - p.readyAt > C.patience
            and (not first or p.readyAt < first.readyAt or p.readyAt == first.readyAt and p.id < first.id) then first = p end
    end
    return first
end

-- Taking off: the runway and every spot the roll passes, from now until airborne. From a stand: the way out to a departure
-- spot first (the runways while it's on them, the spots it passes), then that flight's. Returns the flight, its info, what to
-- book and the taxi route, if any.
local function takeoffPlan(plane, now, random, obstacles)
    local spot = AirSpots[plane.spot]
    local M, size = C.margin, sizeOf(plane)
    if spot.stand then
        for _, route in ipairs(shuffled(routesFrom[plane.spot] or {}, random)) do
            local from = AirSpots[route.to]
            local at = now + route.duration
            for _, f in ipairs(shuffled(from.departs, random)) do
                local info = flightInfo[f]
                if info and routesFrom[info.arrival] then
                    local off = at + info.liftoff + M
                    local wins = { { "spot:" .. route.to, now, off } }
                    for rw, on in pairs(route.on[size]) do
                        wins[#wins + 1] = { "runway:" .. rw, now + on[1] - M, rw == from.runway and off or now + on[2] + M }
                    end
                    if not route.on[size][from.runway] then wins[#wins + 1] = { "runway:" .. from.runway, at - M, off } end
                    for id in pairs(route.crossed[size]) do wins[#wins + 1] = { "spot:" .. id, now, at + M } end
                    for id in pairs(info.groundFrom) do wins[#wins + 1] = { "spot:" .. id, at - M, off } end
                    if allFree(wins, plane, obstacles) then return f, info, wins, route end
                end
            end
        end
        return nil
    end
    for _, f in ipairs(shuffled(spot.departs, random)) do
        local info = flightInfo[f]
        if info and routesFrom[info.arrival] then
            local wins = { { "runway:" .. spot.runway, now, now + info.liftoff + M } }
            for id in pairs(info.groundFrom) do if id ~= plane.spot then wins[#wins + 1] = { "spot:" .. id, now, now + info.liftoff + M } end end
            if allFree(wins, plane, obstacles) then return f, info, wins end
        end
    end
    return nil
end

-- Landing: from t ms into the flight, at time now: the landing roll, a taxi route to a stand (or a departure spot)
-- it fits, and that from then on.
local function landingPlan(plane, info, t, now, random, obstacles)
    local M, size = C.margin, sizeOf(plane)
    local arrival = AirSpots[info.arrival]
    local touchdown = now + info.touchdown - t
    local landed = now + info.duration - t
    for _, route in ipairs(shuffled(routesFrom[info.arrival] or {}, random)) do
        local taxied = landed + route.duration
        local off = route.on[size][arrival.runway]
        local wins = {
            { "runway:" .. arrival.runway, touchdown - M, landed + (off and off[2] or 0) + M },
            { "spot:" .. route.to, landed, INF },
        }
        for id in pairs(info.groundTo) do wins[#wins + 1] = { "spot:" .. id, touchdown - M, landed + M } end
        for id in pairs(route.crossed[size]) do wins[#wins + 1] = { "spot:" .. id, landed, taxied + M } end
        for rw, on in pairs(route.on[size]) do
            if rw ~= arrival.runway then wins[#wins + 1] = { "runway:" .. rw, landed + on[1] - M, landed + on[2] + M } end
        end
        if fits(plane, AirSpots[route.to]) and allFree(wins, plane, obstacles) then return route, wins end
    end
    return nil
end

local function legOf(desc, frames, start)
    return { desc = desc, frames = frames, start = start, duration = Legs.duration(frames) }
end

local function parkLeg(spotId, start)
    local s = AirSpots[spotId]
    local desc = { kind = "park", x = s.x, y = s.y, z = s.z, heading = s.heading }
    return legOf(desc, Legs.build(desc), start)
end

-- A plane put waiting at a stand or a departure spot.
function AirSchedule.place(plane, spotId, now, readyAt)
    plane.state, plane.spot, plane.readyAt = "wait", spotId, readyAt or now
    plane.legs = { parkLeg(spotId, now) }
    book("spot:" .. spotId, now, INF, plane)
end

-- The lowest hold level free over a runway (levels are kept until their plane is down from them).
local function freeLevel(runway, planes, now)
    local used = {}
    for _, p in pairs(planes or {}) do
        if p.holdRunway == runway and (p.holding or (p.levelFreeAt or 0) > now) then used[p.stack] = true end
    end
    local k = 0
    while used[k] do k = k + 1 end
    return k
end

-- A flying plane asks for its landing (a lap later when it has to come down from its hold level
-- first); refused, it flies a lap of the hold at its level and asks again at the end of it.
local function approach(plane, now, random, obstacles, planes)
    local info = flightInfo[plane.flight]
    local t = info.touchdown - C.join
    local x, y, z, fx, fy = Legs.sample(info.frames, t)
    local heading = math.deg(math.atan2(-fx, fy)) % 360
    -- Each level its own circle too (wider by holdWiden), all through the join point: there, a plane
    -- coming down has nearly reached the join height while the others pass at their levels.
    local function holdLap(fromRise, toRise)
        local desc = { kind = "hold", x = x, y = y, z = z, heading = heading, speed = C.holdSpeed,
                       radius = C.holdRadius + C.holdWiden * (plane.stack or 0), fromRise = fromRise, toRise = toRise }
        local frames = Legs.build(desc)
        return legOf(desc, frames, now), Legs.duration(frames)
    end
    local rise = plane.holding and C.holdStack * (plane.stack + 1) or 0
    local down, downMs
    if rise > 0 then down, downMs = holdLap(rise, 0) end
    local at = now + (downMs or 0)
    local route, wins
    -- Coming down, it's back at the join point a lap from now: not as another gets there.
    local meets = false
    for _, p in pairs(down and planes or {}) do
        if p ~= plane and p.flight == plane.flight and p.approachAt and not p.holding and math.abs(p.approachAt - at) < 15000 then meets = true end
    end
    if not meets and not overdue(AirSpots[info.arrival].airport, planes, now) then route, wins = landingPlan(plane, info, t, at, random, obstacles) end
    if route then
        for _, w in ipairs(wins) do book(w[1], w[2], w[3], plane) end
        local rest = { kind = "flight", id = plane.flight, from = t }
        local restFrames = Legs.build(rest, Flights)
        local landed = at + Legs.duration(restFrames)
        plane.legs = { legOf(rest, restFrames, at), legOf(route.desc, route.frames, landed), parkLeg(route.to, landed + route.duration) }
        if down then table.insert(plane.legs, 1, down) end
        plane.spot, plane.approachAt, plane.holding, plane.levelFreeAt = route.to, nil, nil, at
        return
    end
    if not plane.holding then
        plane.holdRunway = AirSpots[info.arrival].runway
        plane.stack = freeLevel(plane.holdRunway, planes, now)
        plane.holding = plane.flight
    end
    local leg, ms = holdLap(rise, C.holdStack * (plane.stack + 1))
    plane.legs = { leg }
    plane.approachAt = now + ms
end

-- One step at time now.
function AirSchedule.step(plane, now, random, obstacles, planes)
    random = random or math.random
    if plane.state == "out" then return end
    while #plane.legs > 1 and now >= plane.legs[2].start do table.remove(plane.legs, 1) end
    local kind = plane.legs[1].desc.kind
    if kind == "flight" or kind == "hold" then plane.state = "flight"
    elseif kind == "taxi" then plane.state = "taxi"
    elseif plane.state ~= "wait" then
        plane.state = "wait"
        local wait = AirSpots[plane.spot].stand and C.standWait or C.wait
        plane.readyAt = now + random(wait[1], wait[2])
    end
    if plane.approachAt and now >= plane.approachAt then return approach(plane, now, random, obstacles, planes) end
    if plane.state ~= "wait" or now < plane.readyAt then return end
    local first = overdue(AirSpots[plane.spot].airport, planes, now)
    if first and first ~= plane then return end
    local f, info, wins, route = takeoffPlan(plane, now, random, obstacles)
    if not f then return end
    AirSchedule.release(plane, "spot:" .. plane.spot, route and now + C.margin or now)
    for _, w in ipairs(wins) do book(w[1], w[2], w[3], plane) end
    local out = { kind = "flight", id = f, to = info.touchdown - C.join }
    local frames = Legs.build(out, Flights)
    local at = now + (route and route.duration or 0)
    plane.legs = { legOf(out, frames, at) }
    if route then table.insert(plane.legs, 1, legOf(route.desc, route.frames, now)) end
    plane.state, plane.flight, plane.approachAt, plane.spot = route and "taxi" or "flight", f, at + Legs.duration(frames), nil
end

-- Where a plane is at time now: its leg, then x, y, z, fx, fy, fz, rx, ry, rz, vx, vy, vz, gear.
function AirSchedule.at(plane, now)
    local leg = plane.legs[1]
    for i = #plane.legs, 1, -1 do
        if now >= plane.legs[i].start then leg = plane.legs[i] break end
    end
    return leg, Legs.sample(leg.frames, now - leg.start)
end

-- A plane put in the air somewhere along a flight, on its way in (it asks to land when it gets there).
function AirSchedule.launch(plane, now, random)
    random = random or math.random
    local ids = {}
    for f in pairs(flightInfo) do ids[#ids + 1] = f end
    if #ids == 0 then return false end
    table.sort(ids)
    local fid = ids[random(1, #ids)]
    local info = flightInfo[fid]
    local last = info.touchdown - C.join - 10000
    local t0 = random(math.min(last, info.liftoff + 20000), last)
    local out = { kind = "flight", id = fid, from = t0, to = info.touchdown - C.join }
    local frames = Legs.build(out, Flights)
    plane.legs = { legOf(out, frames, now) }
    plane.state, plane.flight, plane.approachAt, plane.spot, plane.holding = "flight", fid, now + Legs.duration(frames), nil, nil
    return true
end

-- The fleet: planes of each configured model, placed at free stands they fit (or departure spots), ready at staggered
-- times; those there's no room for start in the air, on their way in. counts: setting -> count.
function AirSchedule.build(counts, now, random)
    random = random or math.random
    bookings = {} -- the old fleet's bookings go with it
    local planes, id = {}, 0
    local spots = shuffled(waitSpots, random)
    for _, f in ipairs(C.fleet) do
        for _ = 1, counts[f.setting] or f.count do
            id = id + 1
            local plane = { id = id, model = f.model }
            local at
            for i, spot in ipairs(spots) do if fits(plane, AirSpots[spot]) then at = table.remove(spots, i) break end end
            if at then
                AirSchedule.place(plane, at, now, now + random(0, (AirSpots[at].stand and C.standWait or C.wait)[2]))
                planes[id] = plane
            elseif AirSchedule.launch(plane, now, random) then
                planes[id] = plane
            end
        end
    end
    return planes
end
