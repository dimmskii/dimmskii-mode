-- Scenes, the client's part (server.lua decides): every client plays a scene ped's animations on its own
-- copy while it's at its spot (MTA's animations are each client's); the ped's syncer runs its tasks
-- (fight, flee, walk back, get up) and reports hits; everyone reports which scenes they can see; the
-- driver's syncer bounces a car on its hydraulics as vanilla's meet does (LOWR: a random wheel pattern
-- every `bounce` ms).
local C = SceneConfig
local state = {} -- ped -> { order (applied), walking, animIndex, animSince, animSpan, gotUpAt }

local function dataOf(ped) return getElementData(ped, "vana:scenePed") end

local function splitAnims(s)
    local out = {}
    for part in tostring(s or ""):gmatch("[^,]+") do
        local block, name = part:match("^%s*([^/]+)/(.-)%s*$")
        if block then out[#out + 1] = { block, name } end
    end
    return out
end

local function st(ped)
    if not state[ped] then
        local lo, hi = C.animMs[1], C.animMs[2]
        state[ped] = { animIndex = 1, animSince = getTickCount(), animSpan = math.random(lo, hi) }
    end
    return state[ped]
end

-- At its spot: turned its way, playing its current animation (in turn, when it has several).
local function atSpot(ped, d)
    local s = st(ped)
    local anims = splitAnims(d.anims)
    if #anims == 0 then return end
    if #anims > 1 and getTickCount() - s.animSince > s.animSpan then
        s.animIndex, s.animSince = s.animIndex % #anims + 1, getTickCount()
    end
    local a = anims[s.animIndex] or anims[1]
    local block, name = getPedAnimation(ped)
    if not block or block:lower() ~= a[1]:lower() or (name or ""):lower() ~= a[2]:lower() then
        setElementRotation(ped, 0, 0, d.heading, "default", true)
        setPedAnimation(ped, a[1], a[2], -1, true, false, false, false)
    end
end

local function stopAnim(ped)
    if getPedAnimation(ped) then setPedAnimation(ped) end
end

-- What the syncer has the ped do: its order (fight / flee), else walk back to its spot.
local function drive(ped, d, order)
    local s = st(ped)
    local key = order and (order.mode .. tostring(order.target)) or "home"
    if order then
        if s.applied == key then return end
        if not isElement(order.target) or not isElementStreamedIn(order.target) then return end
        stopAnim(ped)
        s.walking = nil
        if order.mode == "fight" then
            if setPedKillOnFoot(ped, order.target) then s.applied = key end
        else
            if setPedTaskSequence(ped, { { task = "smart_flee", target = order.target, safeDistance = 40, duration = C.calmMs } }) then
                s.applied = key
            end
        end
        return
    end
    s.applied = nil
    local x, y = getElementPosition(ped)
    if getDistanceBetweenPoints2D(x, y, d.x, d.y) > C.homeRadius then
        if not s.walking or getTickCount() - s.walking > 8000 then
            stopAnim(ped)
            if setPedTaskSequence(ped, { { task = "go_to", x = d.x, y = d.y, z = d.z, movement = "walk", radius = 0.5, slowdownRadius = 1.5 } }) then
                s.walking = getTickCount()
            end
        end
    else
        s.walking = nil
    end
end

addEventHandler("onClientPreRender", root, function()
    local now = getTickCount()
    for _, ped in ipairs(getElementsByType("ped", root, true)) do
        local d = dataOf(ped)
        if d and not isPedDead(ped) and not d.seated then
            local s = st(ped)
            local order = getElementData(ped, "vana:sceneOrder")
            -- Knocked down and getting up: the get-up animation first, once.
            if d.gettingUp and not s.gotUpAt then
                s.gotUpAt = now
                setPedAnimation(ped, "PED", "getup_front", -1, false, false, false, false)
            end
            -- (still getting up: nothing else yet)
            if not (s.gotUpAt and now - s.gotUpAt < C.getupMs) then
                local x, y = getElementPosition(ped)
                local home = getDistanceBetweenPoints2D(x, y, d.x, d.y) <= C.homeRadius
                if isElementSyncer(ped) then drive(ped, d, order or nil) end
                if not order and home then atSpot(ped, d) end
            end
        end
    end
end)

addEventHandler("onClientElementDestroy", root, function() state[source] = nil end)
addEventHandler("onClientElementStreamOut", root, function() if state[source] then state[source].applied = nil end end)

-- Hits: only players hurt scene peds (vanilla: SET_CHAR_ONLY_DAMAGED_BY_PLAYER); the syncer tells
-- the server who did it.
addEventHandler("onClientPedDamage", root, function(attacker)
    if not dataOf(source) then return end
    if isElement(attacker) and getElementType(attacker) == "vehicle" then attacker = getVehicleController(attacker) end
    if not isElement(attacker) or getElementType(attacker) ~= "player" then return cancelEvent() end
    if isElementSyncer(source) then triggerServerEvent("vana-scenes:hit", resourceRoot, source, attacker) end
end)

-- The scenes this player can see (any of their peds or cars on screen and near), every 2 s.
setTimer(function()
    local seen, list = {}, {}
    local cx, cy, cz = getCameraMatrix()
    for _, kind in ipairs({ "ped", "vehicle" }) do
        for _, e in ipairs(getElementsByType(kind, root, true)) do
            local d = kind == "ped" and dataOf(e)
            local id = d and d.scene or getElementData(e, "vana:scene")
            if id and not seen[id] and isElementOnScreen(e) then
                local x, y, z = getElementPosition(e)
                if getDistanceBetweenPoints3D(cx, cy, cz, x, y, z) <= C.seenRange then
                    seen[id] = true
                    list[#list + 1] = id
                end
            end
        end
    end
    if #list > 0 then triggerServerEvent("vana-scenes:seen", resourceRoot, list) end
end, 2000, 0)

-- Bouncing: the driver's syncer works the hydraulics, a random pattern (wheels up or down) every
-- `bounce` ms, as LOWR does (lowr_set_hydraulics: 16 patterns of the four corners).
local HYD = { "special_control_up", "special_control_down", "special_control_left", "special_control_right" }
local nextBounce = {}
setTimer(function()
    local now = getTickCount()
    for _, car in ipairs(getElementsByType("vehicle", root, true)) do
        local period = getElementData(car, "vana:bounce")
        local driver = period and getVehicleOccupant(car, 0)
        if driver and getElementType(driver) == "ped" and isElementSyncer(driver) and now >= (nextBounce[car] or 0) then
            nextBounce[car] = now + period
            local pattern = math.random(0, 15)
            for bit, control in ipairs(HYD) do
                setPedControlState(driver, control, math.floor(pattern / 2 ^ (bit - 1)) % 2 == 1)
            end
        end
    end
end, 100, 0)
