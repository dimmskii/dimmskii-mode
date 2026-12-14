-- Baggage carts at the airports (docs/air.md): each cartroute has a cart towing its trailers round and
-- round, stopping at some points. Vanilla's few carts drive its road paths, which don't reach the planes;
-- these are ours, on tarmac no plane taxis, parks, lands or turns over, so neither waits for the other.
-- Far from players a cart only moves on paper. Near one it's a vehicle its driver really drives
-- (GTA's drive-to, carts_client.lua, on the owner's client), from point to point as the server says.
local population = exports["dimmskii-population"]
local C = AirConfig.carts

-- route id -> { route, index (the point it's heading for), along (m from the last one), waitUntil, backAt,
--   and in the world: vehicle, driver, trailers, owner, sentIndex, lastX, lastY, lastMoved }
local carts = {}
local left = {} -- vehicles let go (taken, wrecked): vehicle -> since

for _, r in ipairs(CartRoutes) do carts[r.id] = { route = r, index = 2, along = 0 } end

local function sync(text) if exports["dimmskii-core"]:debugOn("sync") then exports["dimmskii-core"]:debugLog("sync", text) end end

local function nearest(x, y, z, distance)
    local best, d = nil, distance
    for _, p in ipairs(getElementsByType("player")) do
        if getElementDimension(p) == 0 and getElementInterior(p) == 0 then
            local pd = getDistanceBetweenPoints3D(x, y, z, getElementPosition(p))
            if pd < d then best, d = p, pd end
        end
    end
    return best, d
end

local function legOf(cart)
    local points = cart.route.points
    local a, b = points[(cart.index - 2) % #points + 1], points[cart.index]
    return a, b, getDistanceBetweenPoints2D(a.x, a.y, b.x, b.y)
end

-- At its next point: on to the one after, once it has stood there as long as the point says.
local function arrive(cart, now)
    local at = cart.route.points[cart.index]
    cart.waitUntil = (at.stop or 0) > 0 and now + at.stop * 1000 or nil
    cart.index, cart.along = cart.index % #cart.route.points + 1, 0
end

local function onPaper(cart, now, ms)
    if cart.waitUntil and now < cart.waitUntil then return end
    local _, _, length = legOf(cart)
    cart.along = cart.along + C.speed * ms / 1000
    if cart.along >= length then arrive(cart, now) end
end

local function setOwner(cart, owner)
    if cart.owner == owner then return end
    cart.owner, cart.sentIndex = owner, nil
    if not owner then return end
    for _, e in ipairs({ cart.vehicle, cart.driver }) do setElementSyncer(e, owner, true, true) end
end

local function materialize(cart, owner)
    local a, b, length = legOf(cart)
    local t = math.min(cart.along / math.max(length, 0.1), 1)
    local x, y, z = a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t + 0.6
    local heading = math.deg(math.atan2(-(b.x - a.x), b.y - a.y))
    cart.vehicle = createVehicle(cart.route.model, x, y, z, 0, 0, heading)
    if not cart.vehicle then return end
    cart.driver = createPed(C.driver, x, y, z + 2)
    warpPedIntoVehicle(cart.driver, cart.vehicle, 0)
    setElementData(cart.driver, "dimmskii:air", "cart")
    setVehicleEngineState(cart.vehicle, true)
    cart.trailers = {}
    local tower, back = cart.vehicle, 0
    for _, model in ipairs(cart.route.trailers or {}) do
        back = back + C.trailerGap
        local h = math.rad(heading)
        local trailer = createVehicle(model, x + math.sin(h) * back, y - math.cos(h) * back, z, 0, 0, heading)
        if trailer then
            attachTrailerToVehicle(tower, trailer)
            cart.trailers[#cart.trailers + 1] = trailer
            tower = trailer
        end
    end
    for _, v in ipairs({ cart.vehicle, unpack(cart.trailers) }) do
        setElementData(v, "dimmskii:managed", true, false) -- ours: never kept by dimmskii-vehicles
        setElementData(v, "dimmskii:air", "cart")
    end
    cart.lastX, cart.lastY, cart.lastMoved = x, y, getTickCount()
    setOwner(cart, owner)
    sync(("cart %s: made at %.0f, %.0f"):format(cart.route.id, x, y))
end

local function forget(cart)
    cart.vehicle, cart.driver, cart.trailers, cart.owner, cart.sentIndex = nil, nil, nil, nil, nil
end

local function dematerialize(cart)
    if isElement(cart.driver) then destroyElement(cart.driver) end
    for _, t in ipairs(cart.trailers or {}) do if isElement(t) then destroyElement(t) end end
    if isElement(cart.vehicle) then destroyElement(cart.vehicle) end
    -- It goes on on paper from where it had got to.
    cart.along = 0
    forget(cart)
end

-- Taken, wrecked or without its driver: it's the world's now, and another comes later.
local function letGo(cart, why, player)
    sync(("cart %s: %s"):format(cart.route.id, why))
    for _, v in ipairs({ cart.vehicle, unpack(cart.trailers) }) do
        if isElement(v) then
            setElementSyncer(v, true)
            left[v] = getTickCount()
        end
    end
    local ped = cart.driver
    if isElement(ped) then
        removeElementData(ped, "dimmskii:air")
        setElementSyncer(ped, true)
        -- Once he's out (dragged, or getting out), he walks off as one of dimmskii-peds' pedestrians, if that runs.
        local tries = 0
        setTimer(function()
            tries = tries + 1
            if not isElement(ped) then return killTimer(sourceTimer) end
            local peds = getResourceFromName("dimmskii-peds")
            local there = peds and getResourceState(peds) == "running"
            if not isPedDead(ped) and not getPedOccupiedVehicle(ped) and there then
                local personality = population:getPersonality(getElementModel(ped))
                if exports["dimmskii-peds"]:adoptPed(ped, "civilian", nil, personality, player and isElement(player) and { mode = "flee", target = player } or nil) then
                    return killTimer(sourceTimer)
                end
            end
            if tries >= 20 then destroyElement(ped) end
        end, 1000, 20)
    end
    forget(cart)
    cart.backAt = getTickCount() + C.replaceMs
end

local function drive(cart, now)
    if not isElement(cart.vehicle) or isVehicleBlown(cart.vehicle) then return letGo(cart, "wrecked") end
    local controller = getVehicleController(cart.vehicle)
    if controller and getElementType(controller) == "player" then return letGo(cart, "taken by " .. getPlayerName(controller), controller) end
    if not isElement(cart.driver) or isPedDead(cart.driver) or getPedOccupiedVehicle(cart.driver) ~= cart.vehicle then return letGo(cart, "lost its driver") end
    local x, y, z = getElementPosition(cart.vehicle)
    local player = nearest(x, y, z, C.despawn)
    if not player then return dematerialize(cart) end
    if not isElement(cart.owner) or select(2, nearest(x, y, z, C.despawn)) < getDistanceBetweenPoints3D(x, y, z, getElementPosition(cart.owner)) - 50 then
        setOwner(cart, player)
    end
    if getDistanceBetweenPoints2D(x, y, cart.lastX, cart.lastY) > 1 then
        cart.lastX, cart.lastY, cart.lastMoved = x, y, now
    end
    local at = cart.route.points[cart.index]
    if cart.waitUntil then
        cart.lastMoved = now
        if now < cart.waitUntil then return end
        cart.waitUntil = nil
    elseif getDistanceBetweenPoints2D(x, y, at.x, at.y) < ((at.stop or 0) > 0 and C.stopAt or C.turnAt) then
        arrive(cart, now)
        if cart.waitUntil then
            -- Standing: the foot off the pedal until it goes on.
            triggerClientEvent(cart.owner, "dimmskii-air:cart", resourceRoot, cart.vehicle, cart.driver)
            return
        end
    elseif now - cart.lastMoved > C.stuckMs then
        -- Something's in its way, or it's on its side: put back on its route when nobody's close, else told again.
        cart.lastMoved, cart.sentIndex = now, nil
        if not nearest(x, y, z, C.hiddenAt) then return dematerialize(cart) end
    end
    if cart.sentIndex ~= cart.index then
        local to = cart.route.points[cart.index]
        cart.sentIndex = cart.index
        triggerClientEvent(cart.owner, "dimmskii-air:cart", resourceRoot, cart.vehicle, cart.driver, to.x, to.y, to.z, C.speed)
    end
end

setTimer(function()
    local now, out = getTickCount(), 0
    for _, cart in pairs(carts) do if cart.vehicle then out = out + 1 end end
    for _, cart in pairs(carts) do
        if cart.vehicle then
            drive(cart, now)
        else
            onPaper(cart, now, C.tick)
            local a, b, length = legOf(cart)
            local t = math.min(cart.along / math.max(length, 0.1), 1)
            local owner, d = nearest(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z, C.spawnRange)
            -- In from out of sight: never made right beside someone, unless they came that way at once.
            if owner and out < C.max and now >= (cart.backAt or 0) and (d >= C.hiddenAt or now - (cart.seenSince or now) > 10000) then
                out = out + 1
                cart.seenSince = nil
                materialize(cart, owner)
            elseif owner then
                cart.seenSince = cart.seenSince or now
            else
                cart.seenSince = nil
            end
        end
    end
    for v, since in pairs(left) do
        if not isElement(v) then
            left[v] = nil
        elseif getElementData(v, "dimmskii:kept") then
            left[v] = nil
        else
            local x, y, z = getElementPosition(v)
            if now - since > 60000 and not next(getVehicleOccupants(v) or {}) and not nearest(x, y, z, C.despawn) then
                left[v] = nil
                destroyElement(v)
            end
        end
    end
end, C.tick, 0)

-- The owner's client couldn't have it drive (not streamed in yet, the order refused): asked again.
addEvent("dimmskii-air:cartAgain", true)
addEventHandler("dimmskii-air:cartAgain", resourceRoot, function(vehicle)
    for _, cart in pairs(carts) do
        if cart.vehicle == vehicle and cart.owner == client then cart.sentIndex = nil end
    end
end)

addEventHandler("onPlayerQuit", root, function()
    for _, cart in pairs(carts) do if cart.owner == source then cart.owner, cart.sentIndex = nil, nil end end
end)
addEventHandler("onResourceStop", resourceRoot, function()
    for _, cart in pairs(carts) do if cart.vehicle then dematerialize(cart) end end
    for v in pairs(left) do if isElement(v) then destroyElement(v) end end
end)

-- /air's list (server.lua), and airtest's checks (test.lua).
function CartLines()
    local lines = {}
    for id, cart in pairs(carts) do
        local _, b = legOf(cart)
        local vx, vy
        if cart.vehicle and isElement(cart.vehicle) then vx, vy = getElementPosition(cart.vehicle) end
        lines[#lines + 1] = ("cart %s: %s point %d of %d (%.0f, %.0f)%s"):format(id, cart.waitUntil and "standing, next" or "to", cart.index, #cart.route.points, b.x, b.y,
            vx and (", in the world at %.0f, %.0f, %d trailers"):format(vx, vy, #cart.trailers) or "")
    end
    table.sort(lines)
    return lines
end
function CartLap(route) -- m round, and the sharpest turn (degrees)
    local points, length, sharpest = route.points, 0, 0
    for i, p in ipairs(points) do
        local q, r = points[i % #points + 1], points[(i + 1) % #points + 1]
        length = length + getDistanceBetweenPoints2D(p.x, p.y, q.x, q.y)
        local turn = math.abs((math.deg(math.atan2(r.y - q.y, r.x - q.x) - math.atan2(q.y - p.y, q.x - p.x)) + 180) % 360 - 180)
        sharpest = math.max(sharpest, turn)
    end
    return length, sharpest
end

-- Console-only: every cart made where it is now, its driver in it and its trailers on, and taken away again.
addCommandHandler("carttest", function(source)
    if getElementType(source) ~= "console" then return end
    local ok = #CartRoutes > 0
    for id, cart in pairs(carts) do
        if cart.vehicle then
            outputServerLog(("[carttest] %s: in the world already"):format(id))
        else
            materialize(cart, nil)
            local on, tower = 0, cart.vehicle
            for _, t in ipairs(cart.trailers or {}) do
                if getVehicleTowedByVehicle(tower) == t then on = on + 1 end
                tower = t
            end
            local fine = isElement(cart.vehicle) and getPedOccupiedVehicle(cart.driver) == cart.vehicle and on == #(cart.route.trailers or {})
            outputServerLog(("[carttest] %s: %s, driver %s, %d of %d trailers on"):format(id, fine and "fine" or "WRONG",
                getPedOccupiedVehicle(cart.driver) and "in" or "OUT", on, #(cart.route.trailers or {})))
            ok = ok and fine
            dematerialize(cart)
        end
    end
    outputServerLog("[carttest] " .. (ok and "PASS" or "FAIL"))
end)
