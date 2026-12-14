-- Pedestrians resting (docs/traffic.md): on benches, loungers and steps, and on towels on the beach, as
-- vanilla's do at its ped attractors and when sunbathing. They're ordinary pedestrians (server.lua's
-- walkers, in its caps): some appear already sitting, some sit down as they pass; they get up after a
-- while, when the place closes (hours, weather) or when something happens to them, and walk on.
-- The server decides who, where and how long; every client plays the animations (rest_client.lua).
local C = RestConfig
Rest = {}

local CELL = 50
local grid, taken = {}, {} -- "i:j" -> { spot, ... }; spot -> walker
for _, s in ipairs(RestSpots or {}) do
    if s.enabled ~= false then
        local key = math.floor(s.x / CELL) .. ":" .. math.floor(s.y / CELL)
        grid[key] = grid[key] or {}
        table.insert(grid[key], s)
    end
end

local SUN = { towel = true, grass = true } -- for sunbathing; the rest are seats

--- Whether places of this kind are used here now.
function Rest.isOpen(kind, x, y)
    local hours = SUN[kind] and C.sunHours or C.seatHours
    local hour = getTime()
    if hour < hours[1] or hour >= hours[2] then return false end
    if SUN[kind] then
        local weather = getResourceFromName("dimmskii-weather")
        local now
        if weather and getResourceState(weather) == "running" then _, now = exports["dimmskii-weather"]:getWeatherAt(x, y) else now = getWeather() end
        return C.sunWeathers[now] == true
    end
    return true
end

--- A free place within `distance` of a point that `accept` (optional) agrees to: a random one, or the nearest.
function Rest.findSpot(x, y, z, distance, sun, accept, nearest)
    local found, best = {}, distance
    for i = math.floor((x - distance) / CELL), math.floor((x + distance) / CELL) do
        for j = math.floor((y - distance) / CELL), math.floor((y + distance) / CELL) do
            for _, s in ipairs(grid[i .. ":" .. j] or {}) do
                if not taken[s] and (SUN[s.kind] or false) == sun and math.abs(s.z - z) < (nearest and 1.5 or 15) then
                    local d = getDistanceBetweenPoints2D(x, y, s.x, s.y)
                    if d <= best and (not accept or accept(s)) then
                        if nearest then best, found[1] = d, s else found[#found + 1] = s end
                    end
                end
            end
        end
    end
    local s = found[1] and found[math.random(#found)]
    return s and Rest.isOpen(s.kind, s.x, s.y) and s or nil
end

local function canRest(kind, personality)
    return kind == "civilian" and not C.noRest[personality and personality.pedType or ""]
end

--- Where someone about to appear at a point (population's spec) rests instead of walking, if they do.
function Rest.placeFor(spec, x, y, z, resting, total, accept)
    if not canRest(spec.kind, spec.personality) then return end
    if (spec.personality.stat or ""):find("BEACH", 1, true) and math.random() < C.sunbathers then
        local s = Rest.findSpot(x, y, z, C.near, true, accept)
        if s then return s end
    end
    if resting < math.max(2, total * C.maxShare) and math.random() < C.seated then return Rest.findSpot(x, y, z, C.near, false, accept) end
end

local function poseFor(spot, personality)
    local sex = personality and personality.pedType == "CIVFEMALE" and "female" or "male"
    local names = {}
    for name, pose in pairs(RestPoses) do
        if pose.kinds[spot.kind] and (not pose.sex or pose.sex == sex) then names[#names + 1] = name end
    end
    return names[math.random(#names)]
end

local function putDown(walker, model, x, y, z, spot)
    local object = createObject(model, x, y, z, spot.pitch or 0, spot.roll or 0, spot.heading)
    if not object then return end
    setElementCollisionsEnabled(object, false)
    walker.rest.things[#walker.rest.things + 1] = object
end

--- It rests at the spot: `entering` when it walked there (it sits down in view), else it's there already.
function Rest.begin(walker, spot, entering)
    local now = getTickCount()
    local ms = SUN[spot.kind] and math.random(C.sunMs[1], C.sunMs[2]) or math.random() < C.shortChance and math.random(C.sitShort[1], C.sitShort[2])
    taken[spot] = walker
    walker.seatAhead, walker.target, walker.route = nil, nil, nil
    walker.rest = { spot = spot, since = now, untilTick = ms and now + ms, things = {} }
    local pose = poseFor(spot, walker.personality)
    if entering and isElement(walker.owner) then triggerClientEvent(walker.owner, "dimmskii-peds:release", resourceRoot, walker.ped) end
    setElementPosition(walker.ped, spot.x, spot.y, spot.z + 1, false)
    setElementRotation(walker.ped, 0, 0, spot.heading, "default", true)
    setElementData(walker.ped, "dimmskii:rest", { pose = pose, x = spot.x, y = spot.y, heading = spot.heading, entering = entering or false })
    if spot.kind == "towel" then
        putDown(walker, C.towels[math.random(#C.towels)], spot.x, spot.y, spot.z + 0.03, spot)
        if math.random() < C.lotionChance then
            local h = math.rad(spot.heading)
            putDown(walker, C.lotion, spot.x + math.cos(h) * 0.7, spot.y + math.sin(h) * 0.7, spot.z + 0.03, spot)
        end
    end
end

--- Off its place (or not going to one any more). calm: it gets up first; otherwise at once.
function Rest.stop(walker, calm)
    local now = getTickCount()
    local ahead, rest = walker.seatAhead, walker.rest
    walker.seatAhead, walker.rest, walker.pausedUntil = nil, nil, nil
    if ahead and taken[ahead.spot] == walker then taken[ahead.spot] = nil end
    if not rest then return end
    if taken[rest.spot] == walker then taken[rest.spot] = nil end
    for _, object in ipairs(rest.things) do
        -- A towel stays until whoever lay on it has got up.
        if calm then setTimer(function() if isElement(object) then destroyElement(object) end end, C.upMs, 1)
        elseif isElement(object) then destroyElement(object) end
    end
    if not isElement(walker.ped) then return end
    setElementData(walker.ped, "dimmskii:rest", calm and "up" or false)
    walker.target = nil
    walker.lastX, walker.lastY = getElementPosition(walker.ped)
    walker.lastMoved, walker.resends = now, 0
    if calm then walker.pausedUntil = now + C.upMs end
end

--- server.lua's tick for one walker: true while it isn't to be walked along its route.
function Rest.update(walker, sendTarget)
    local now = getTickCount()
    local rest, ahead = walker.rest, walker.seatAhead
    local x, y, z = getElementPosition(walker.ped)
    if rest then
        if getDistanceBetweenPoints2D(x, y, rest.spot.x, rest.spot.y) > C.moved and now - rest.since > 2000 then
            Rest.stop(walker, false)
        elseif (rest.untilTick and now > rest.untilTick) or not Rest.isOpen(rest.spot.kind, rest.spot.x, rest.spot.y) then
            Rest.stop(walker, true)
        end
        return true
    elseif walker.pausedUntil then
        walker.lastMoved = now
        if now < walker.pausedUntil then return true end
        walker.pausedUntil = nil
        return false
    elseif ahead then
        local d = getDistanceBetweenPoints2D(x, y, ahead.spot.x, ahead.spot.y)
        if d < 0.5 then
            Rest.begin(walker, ahead.spot, true)
        elseif now - ahead.since > C.passing.lateMs then
            Rest.stop(walker, false) -- something's in the way: on along its route
            walker.target, walker.restCheck = nil, now + 60000
        end
        return true
    end
    -- Passing a free seat: some sit down.
    if now < (walker.restCheck or 0) or walker.leader or walker.leads or not canRest(walker.kind, walker.personality) then return false end
    walker.restCheck = now + C.passing.everyMs
    if math.random() >= C.passing.chance or not walker.target or walker.target.hold then return false end
    local spot = Rest.findSpot(x, y, z - 1, C.passing.distance, false, nil, true)
    if not spot then return false end
    taken[spot] = walker
    walker.seatAhead = { spot = spot, since = now }
    sendTarget(walker, { x = spot.x, y = spot.y, z = spot.z + 1, hold = "seat" })
    return true
end

-- The ped's syncer: one of the game's own reactions took it off its seat (a shot near by, a fright).
addEvent("dimmskii-peds:startled", true)

-- Console-only: the places by kind, and one of each taken and left again.
addCommandHandler("resttest", function(source)
    if getElementType(source) ~= "console" then return end
    local counts, first, ok = {}, {}, true
    for _, s in ipairs(RestSpots or {}) do
        counts[s.kind] = (counts[s.kind] or 0) + 1
        first[s.kind] = first[s.kind] or s
    end
    for _, kind in ipairs({ "seat", "step", "towel", "grass" }) do
        local s = first[kind]
        if not s then
            ok = false
            outputServerLog("[resttest] no places of kind " .. kind)
        else
            local was = taken[s]
            local ped = createPed(7, s.x, s.y, s.z + 1)
            local walker = { ped = ped, kind = "civilian", personality = { pedType = math.random() < 0.5 and "CIVFEMALE" or "CIVMALE" } }
            Rest.begin(walker, s, false)
            local data = getElementData(ped, "dimmskii:rest")
            local things = walker.rest.things
            local good = data and RestPoses[data.pose] and RestPoses[data.pose].kinds[kind] and taken[s] == walker and (kind ~= "towel" or isElement(things[1]))
            Rest.stop(walker, false)
            good = good and not taken[s] and not isElement(things[1]) and getElementData(ped, "dimmskii:rest") == false
            destroyElement(ped)
            taken[s] = was
            ok = ok and good
            outputServerLog(("[resttest] %s: %d places, %s now; %s as %s: %s"):format(kind, counts[kind], Rest.isOpen(kind, s.x, s.y) and "open" or "closed",
                "taken and left", data and data.pose or "?", good and "fine" or "WRONG"))
        end
    end
    outputServerLog("[resttest] " .. (ok and "PASS" or "FAIL"))
end)
