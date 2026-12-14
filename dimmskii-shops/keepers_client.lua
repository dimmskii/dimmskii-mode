-- What shopkeepers hold (their "dimmskii:holding" model: a weapon, a meal on its tray), kept in the right
-- hand each frame as vanilla's task_pick_up_object does, or laid on the counter ("dimmskii:counter", keepers.lua)
-- as it was held. Local objects only.
local held = {} -- ped -> object
local laid = {} -- ped -> true: its object is on the counter
local HAND = 24 -- the hand itself (PED_HANDR), as vanilla's; 25 is the fingers, bent away from it
local REACH, COUNTER = 0.6, 0.8 -- how far in front of the hand a counter is looked for, and how far below

local function update(ped)
    local model = isElement(ped) and getElementData(ped, "dimmskii:holding")
    local object = held[ped]
    if object and (not model or getElementModel(object) ~= model) then
        destroyElement(object)
        held[ped], laid[ped], object = nil, nil, nil
    end
    if model and not object then
        object = createObject(model, getElementPosition(ped))
        if object then
            setElementInterior(object, getElementInterior(ped))
            setElementDimension(object, getElementDimension(ped))
            setElementCollisionsEnabled(object, false)
            held[ped] = object
        end
    end
end

addEventHandler("onClientElementDataChange", root, function(key)
    if getElementType(source) ~= "ped" then return end
    if key == "dimmskii:holding" then update(source) elseif key == "dimmskii:counter" then laid[source] = nil end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    for _, ped in ipairs(getElementsByType("ped")) do
        if getElementData(ped, "dimmskii:holding") then update(ped) end
    end
end)

addEventHandler("onClientElementDestroy", root, function()
    if held[source] then destroyElement(held[source]); held[source], laid[source] = nil, nil end
end)

-- Straight down from where it's held onto the counter, or a little further out over it; held at matrix `m`.
local function layBelow(ped, object, m)
    local x0, y0, z0, x1, y1, z1 = getElementBoundingBox(object)
    if not x0 then return false end
    -- Its middle, and how far it reaches below its origin, turned as it is.
    local function at(x, y, z, i) return x * m[1][i] + y * m[2][i] + z * m[3][i] + m[4][i] end
    local cx, cy, cz = (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2
    local mx, my, mz = at(cx, cy, cz, 1), at(cx, cy, cz, 2), at(cx, cy, cz, 3)
    local low = math.huge
    for _, x in ipairs({ x0, x1 }) do
        for _, y in ipairs({ y0, y1 }) do
            for _, z in ipairs({ z0, z1 }) do low = math.min(low, at(x, y, z, 3)) end
        end
    end
    local _, _, rz = getElementRotation(ped)
    local fx, fy = -math.sin(math.rad(rz)), math.cos(math.rad(rz))
    for out = 0, REACH, 0.1 do
        local x, y = mx + fx * out, my + fy * out
        local hit, _, _, hz = processLineOfSight(x, y, mz + 0.4, x, y, mz - COUNTER, true, false, false, true)
        if hit then
            setElementPosition(object, m[4][1] + fx * out, m[4][2] + fy * out, m[4][3] + hz - low + 0.01)
            return true
        end
    end
    return false
end

addEventHandler("onClientPedsProcessed", root, function()
    for ped, object in pairs(held) do
        local b = not laid[ped] and isElement(ped) and isElementStreamedIn(ped) and getElementBoneMatrix(ped, HAND)
        if b then
            setElementMatrix(object, b)
            local place = getElementData(ped, "dimmskii:counter")
            if type(place) == "table" then
                setElementPosition(object, place[1], place[2], place[3])
                laid[ped] = true
            elseif place then
                -- No counter there: it stays in the hand.
                laid[ped] = layBelow(ped, object, b) or nil
            end
        end
    end
end)

-- A keeper's sound (keepers.lua): from the player's own game files, or a recording in dimmskii-retaildata.
local sounds = {} -- ped -> its last one
addEvent("dimmskii-shops:sound", true)
addEventHandler("dimmskii-shops:sound", resourceRoot, function(ped, bank, index, file)
    if not isElement(ped) then return end
    if isElement(sounds[ped]) then stopSound(sounds[ped]) end
    local x, y, z = getElementPosition(ped)
    local sound
    if file then
        local path, res = ":dimmskii-retaildata/data/voice/" .. file, getResourceFromName("dimmskii-retaildata")
        sound = res and getResourceState(res) == "running" and fileExists(path) and playSound3D(path, x, y, z)
    else
        sound = playSFX3D("script", bank, index, x, y, z, false)
    end
    sounds[ped] = sound or nil
    if not sound then return end
    setElementInterior(sound, getElementInterior(ped))
    setElementDimension(sound, getElementDimension(ped))
    setSoundMinDistance(sound, 2)
    setSoundMaxDistance(sound, 25)
end)

-- A customer being sick at a fast food counter (keepers.lua): vanilla's PUKE effect at their mouth.
addEvent("dimmskii-shops:puke", true)
addEventHandler("dimmskii-shops:puke", resourceRoot, function(player, x, y, z)
    if not isElement(player) or not isElementStreamedIn(player) then return end
    local _, _, rz = getElementRotation(player)
    local h = math.rad(rz)
    local fx = createEffect("puke", x - math.sin(h) * 0.35, y + math.cos(h) * 0.35, z + 0.6, -90, 0, rz)
    if fx then setTimer(function() if isElement(fx) then destroyElement(fx) end end, 4000, 1) end
end)

-- Robbing a shop: aiming a gun at the keeper, shooting in the shop, or hurting the keeper tells the
-- server (keepers.lua decides). Aiming is reported twice a second while it lasts.
local function keeperNear()
    local x, y, z = getElementPosition(localPlayer)
    for _, ped in ipairs(getElementsByType("ped", root, true)) do
        if getElementData(ped, "dimmskii:keeper") and getElementInterior(ped) == getElementInterior(localPlayer) then
            local px, py, pz = getElementPosition(ped)
            if getDistanceBetweenPoints3D(x, y, z, px, py, pz) < 25 then return ped end
        end
    end
end

setTimer(function()
    local slot = getPedWeaponSlot(localPlayer)
    if slot < 2 or slot > 7 or not getPedControlState(localPlayer, "aim_weapon") then return end
    local target = getPedTarget(localPlayer)
    if isElement(target) and getElementType(target) == "ped" and getElementData(target, "dimmskii:keeper") and not isPedDead(target) then
        triggerServerEvent("dimmskii-shops:threat", resourceRoot, target, "aim")
    end
end, 500, 0)

local lastShot = 0
addEventHandler("onClientPlayerWeaponFire", localPlayer, function(weapon)
    if weapon < 22 or getElementInterior(localPlayer) == 0 or getTickCount() - lastShot < 1000 then return end
    local keeper = keeperNear()
    if keeper then
        lastShot = getTickCount()
        triggerServerEvent("dimmskii-shops:threat", resourceRoot, keeper, "shot")
    end
end)

addEventHandler("onClientPedDamage", root, function(attacker)
    if attacker == localPlayer and getElementData(source, "dimmskii:keeper") then
        triggerServerEvent("dimmskii-shops:threat", resourceRoot, source, "hurt")
    end
end)

-- The Ammu-Nation clerk fights back (vanilla AMUNAT): from behind the counter, run by our client.
addEvent("dimmskii-shops:keeperAttack", true)
addEventHandler("dimmskii-shops:keeperAttack", resourceRoot, function(ped, target)
    local tries = 0
    local function go()
        tries = tries + 1
        if not isElement(ped) or isPedDead(ped) or not isElement(target) then return end
        if not (isElementStreamedIn(ped) and isElementSyncer(ped)) then
            if tries < 30 then setTimer(go, 200, 1) end
            return
        end
        setPedStayInSamePlace(ped, true)
        setPedKillOnFoot(ped, target)
    end
    go()
end)
