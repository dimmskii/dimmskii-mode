-- Scenes, the client's part (server.lua decides): every client plays a scene ped's animations on its own
-- copy while it's at its spot (MTA's animations are each client's); the ped's syncer runs its tasks
-- (fight, flee, walk back, get up) and reports hits; everyone reports which scenes they can see; the
-- driver's syncer bounces a car on its hydraulics as vanilla's meet does (LOWR: a random wheel pattern
-- every `bounce` ms).
local C = SceneConfig
-- ped -> { applied (its order), walking, playing, animIndex, animSince, animSpan, stopSince, step, stepSince, hands, gotUpAt }
local state = {}

local function dataOf(ped) return getElementData(ped, "dimmskii:scenePed") end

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

local function play(ped, s, anim, loop, heading)
    setElementRotation(ped, 0, 0, heading, "default", true)
    setPedAnimation(ped, anim[1], anim[2], -1, loop, false, false, false)
    s.playing = true
end

local function isPlaying(ped, anim)
    local block, name = getPedAnimation(ped)
    return block and block:lower() == anim[1]:lower() and (name or ""):lower() == anim[2]:lower()
end

-- At its spot: turned its way, playing its current animation (in turn, when it has several).
local function atSpot(ped, d, s)
    local anims = splitAnims(d.anims)
    if #anims == 0 then return end
    if #anims > 1 and getTickCount() - s.animSince > (d.animMs or s.animSpan) then
        s.animIndex, s.animSince = s.animIndex % #anims + 1, getTickCount()
    end
    local a = anims[s.animIndex] or anims[1]
    if not isPlaying(ped, a) then play(ped, s, a, true, d.heading) end
end

-- At a stop of its round: each animation once, then the last over and over.
local ONCE_MS = 6000 -- the longest a single go is waited for
local function atStop(ped, stop, s)
    local anims = splitAnims(stop.anims)
    if #anims == 0 then return end
    local now = getTickCount()
    if not s.step then
        s.step, s.stepSince = 1, now
        play(ped, s, anims[1], #anims == 1, stop.heading)
    elseif s.step < #anims then
        local passed = now - s.stepSince
        if (passed > 400 and not isPlaying(ped, anims[s.step])) or passed > ONCE_MS then
            s.step, s.stepSince = s.step + 1, now
            play(ped, s, anims[s.step], s.step == #anims, stop.heading)
        end
    elseif not isPlaying(ped, anims[s.step]) then
        play(ped, s, anims[s.step], true, stop.heading)
    end
end

-- Off its spot, or given an order: every client stops the animation it was playing on its copy.
local function stopAnim(ped, s)
    if s.playing then
        s.playing, s.step = nil, nil
        setPedAnimation(ped)
    end
end

-- What the syncer has the ped do: its order (fight / flee), else walk to where it belongs.
local function drive(ped, spot, radius, order, s)
    local key = order and (order.mode .. tostring(order.target)) or "home"
    if order then
        if not isElement(order.target) or not isElementStreamedIn(order.target) then return end
        if s.applied == key then
            -- A fight the game gave up on (the target got out of reach for a moment) is taken up again.
            if order.mode ~= "fight" or getTickCount() - s.appliedAt < 3000 or isPedDead(order.target)
                or isPedDoingTask(ped, "TASK_COMPLEX_KILL_PED_ON_FOOT") then return end
        end
        s.walking = nil
        if order.mode == "fight" then
            if setPedKillOnFoot(ped, order.target) then s.applied, s.appliedAt = key, getTickCount() end
        else
            if setPedTaskSequence(ped, { { task = "smart_flee", target = order.target, safeDistance = 40, duration = C.calmMs } }) then
                s.applied = key
            end
        end
        return
    end
    s.applied = nil
    local x, y = getElementPosition(ped)
    if getDistanceBetweenPoints2D(x, y, spot.x, spot.y) > radius then
        if not s.walking or getTickCount() - s.walking > 8000 then
            if setPedTaskSequence(ped, { { task = "go_to", x = spot.x, y = spot.y, z = spot.z, movement = "walk", radius = radius * 0.5,
                slowdownRadius = radius } }) then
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
            local order = getElementData(ped, "dimmskii:sceneOrder") or nil
            -- Knocked down and getting up: the get-up animation first, once.
            if d.gettingUp and not s.gotUpAt then
                s.gotUpAt = now
                setPedAnimation(ped, "PED", "getup_front", -1, false, false, false, false)
            end
            -- (still getting up: nothing else yet)
            if s.gotUpAt and now - s.gotUpAt < C.getupMs then
                s.step = nil
            elseif order and order.mode == "handsup" then
                if not s.hands then
                    stopAnim(ped, s)
                    s.hands = true
                    setPedAnimation(ped, "PED", "handsup", -1, false, false, false, true)
                end
            else
                if s.hands then
                    s.hands = nil
                    setPedAnimation(ped)
                end
                -- Where it belongs: its stop, on a round, else its spot.
                local stop = getElementData(ped, "dimmskii:sceneStop") or nil
                if stop and s.stopSince ~= stop.since then
                    s.stopSince, s.step, s.walking = stop.since, nil, nil
                end
                local spot, radius = stop or d, stop and C.stopRadius or C.homeRadius
                local x, y = getElementPosition(ped)
                local home = getDistanceBetweenPoints2D(x, y, spot.x, spot.y) <= radius
                if order or not home then stopAnim(ped, s) end
                if isElementSyncer(ped) then drive(ped, spot, radius, order, s) end
                if not order and home then
                    if stop then atStop(ped, stop, s) else atSpot(ped, d, s) end
                end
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
    if isElementSyncer(source) then triggerServerEvent("dimmskii-scenes:hit", resourceRoot, source, attacker) end
end)

-- Firing, or aiming a gun at one of them: the server decides whether that sets their scene off (`gunfire`).
local lastThreat = 0
local function threaten()
    if not next(state) or getTickCount() - lastThreat < 1000 then return end
    lastThreat = getTickCount()
    triggerServerEvent("dimmskii-scenes:threat", resourceRoot)
end
local function isGunSlot(slot) return slot >= 2 and slot <= 7 end
addEventHandler("onClientPlayerWeaponFire", localPlayer, function() if isGunSlot(getPedWeaponSlot(localPlayer)) then threaten() end end)
setTimer(function()
    if not next(state) or not isGunSlot(getPedWeaponSlot(localPlayer)) or not getPedControlState(localPlayer, "aim_weapon") then return end
    local target = getPedTarget(localPlayer)
    if isElement(target) and getElementType(target) == "ped" and dataOf(target) and not isPedDead(target) then threaten() end
end, 500, 0)

-- Scenes' effects and music (the server's "dimmskii-scenefx" elements): on while the player's near enough.
local EFFECT_RANGE = 120 -- m
local playing = {} -- fx element -> { effect, sound, triedAt }
local function stopFx(e)
    local p = playing[e]
    if not p then return end
    if isElement(p.effect) then destroyElement(p.effect) end
    if isElement(p.sound) then stopSound(p.sound) end
    playing[e] = nil
end
setTimer(function()
    local cx, cy, cz = getCameraMatrix()
    local interior, outside = getElementInterior(localPlayer), getElementDimension(localPlayer) == 0
    for _, e in ipairs(getElementsByType("dimmskii-scenefx")) do
        local d = getElementData(e, "dimmskii:sceneFx")
        if d then
            local p = playing[e] or {}
            playing[e] = p
            local distance = outside and interior == d.interior and getDistanceBetweenPoints3D(cx, cy, cz, d.x, d.y, d.z) or math.huge
            if d.effect then
                local near = distance < EFFECT_RANGE
                if near and not isElement(p.effect) then
                    p.effect = createEffect(d.effect, d.x, d.y, d.z, 0, 0, 0, EFFECT_RANGE)
                elseif not near and isElement(p.effect) then
                    destroyElement(p.effect)
                    p.effect = nil
                end
            end
            if d.track then
                local near = distance < d.range and not getElementData(e, "dimmskii:sceneFxOff")
                if near and not isElement(p.sound) and getTickCount() - (p.triedAt or -C.trackRetryMs) >= C.trackRetryMs then
                    p.triedAt = getTickCount()
                    local radio = getResourceFromName("dimmskii-radio")
                    local archive, index, volume
                    if radio and getResourceState(radio) == "running" then archive, index, volume = exports["dimmskii-radio"]:getTrackArchive(d.track) end
                    p.sound = archive and playSFX3D("radio", archive, index, d.x, d.y, d.z, true) or nil
                    if p.sound then
                        setElementInterior(p.sound, d.interior)
                        setSoundVolume(p.sound, volume or 1)
                        setSoundMinDistance(p.sound, 8)
                        setSoundMaxDistance(p.sound, d.range)
                    end
                elseif not near and isElement(p.sound) then
                    stopSound(p.sound)
                    p.sound, p.triedAt = nil, nil
                end
            end
        end
    end
end, 500, 0)
addEventHandler("onClientElementDestroy", root, function() stopFx(source) end)

-- The scenes this player can see (any of their peds or cars on screen and near), every 2 s.
setTimer(function()
    local seen, list = {}, {}
    local cx, cy, cz = getCameraMatrix()
    for _, kind in ipairs({ "ped", "vehicle" }) do
        for _, e in ipairs(getElementsByType(kind, root, true)) do
            local d = kind == "ped" and dataOf(e)
            local id = d and d.scene or getElementData(e, "dimmskii:scene")
            if id and not seen[id] and isElementOnScreen(e) then
                local x, y, z = getElementPosition(e)
                if getDistanceBetweenPoints3D(cx, cy, cz, x, y, z) <= C.seenRange then
                    seen[id] = true
                    list[#list + 1] = id
                end
            end
        end
    end
    if #list > 0 then triggerServerEvent("dimmskii-scenes:seen", resourceRoot, list) end
end, 2000, 0)

-- Bouncing: the driver's syncer works the hydraulics, a random pattern (wheels up or down) every
-- `bounce` ms, as LOWR does (lowr_set_hydraulics: 16 patterns of the four corners).
local HYD = { "special_control_up", "special_control_down", "special_control_left", "special_control_right" }
local nextBounce = {}
setTimer(function()
    local now = getTickCount()
    for _, car in ipairs(getElementsByType("vehicle", root, true)) do
        local period = getElementData(car, "dimmskii:bounce")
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
