-- Scenes (docs/scenes.md): static NPCs and parked cars there whenever a player is near, as vanilla's
-- lowrider meet is (LOWR: loaded within 150 m of the player, gone beyond). The server makes and
-- removes them, decides what they do when attacked (the tough ones fight, staff put their hands up, the rest flee; all go back
-- once it's calm), brings important peds back up after they're killed, and puts back what's broken
-- (the dead, moved or wrecked cars) once no player sees the scene. Clients play the animations and run
-- the tasks (client.lua).
local C = SceneConfig
-- meta.xml settings (/gamesettings, dimmskii-core's bindSettings)
C.unloadMargin = exports["dimmskii-core"]:bindSettings({ scenesRemoveMargin = "number" }).scenesRemoveMargin or C.unloadMargin
addEventHandler("onDimmskiiSettingChange", resourceRoot, function(_, value) if value then C.unloadMargin = value end end)

local live = {} -- scene id -> { peds = { [i] = ped }, cars = { [i] = car }, props = { element, ... }, dead = { [i] = true }, lastSeen, alarmUntil,
                --               target (who the alarm is about), closing (since when its hours are over) }

addEvent("dimmskii-scenes:seen", true)
addEvent("dimmskii-scenes:hit", true)
addEvent("dimmskii-scenes:threat", true)

local function isPlayerNear(scene, margin)
    for _, p in ipairs(getElementsByType("player")) do
        if getElementDimension(p) == 0 and getElementInterior(p) == (scene.interior or 0) then
            local x, y = getElementPosition(p)
            if getDistanceBetweenPoints2D(x, y, scene.x, scene.y) <= scene.radius + margin then return true end
        end
    end
    return false
end

-- A scene with hours is there from startHour until endHour, across midnight too.
local function isOpen(scene)
    local from, to = scene.startHour, scene.endHour
    if not from or not to or from == to then return true end
    local hour = getTime()
    if from < to then return hour >= from and hour < to end
    return hour >= from or hour < to
end

local function openDoors(car, d)
    for _, door in ipairs(d.doors or {}) do setVehicleDoorOpenRatio(car, door, 1) end
end

local function carIndex(scene, id)
    for i, c in ipairs(scene.cars) do if c.id == id then return i end end
end

local function makeCar(scene, l, i)
    local d = scene.cars[i]
    local car = createVehicle(d.model, d.x, d.y, d.z, 0, 0, d.heading or 0)
    if not car then return end
    setElementInterior(car, scene.interior or 0)
    -- Palette colours: MTA reads four numbers as the game's palette (three or more in sixes as RGB).
    if d.colors and #d.colors > 0 then setVehicleColor(car, d.colors[1], d.colors[2] or 0, d.colors[3] or 0, d.colors[4] or 0) end
    if d.hydraulics then addVehicleUpgrade(car, 1087) end
    for _, upgrade in ipairs(d.upgrades or {}) do addVehicleUpgrade(car, upgrade) end
    if d.variant then setVehicleVariant(car, d.variant[1], d.variant[2] or 255) end
    openDoors(car, d)
    setVehicleLocked(car, true)                         -- vanilla: CARLOCK_LOCKOUT_PLAYER_ONLY
    setElementData(car, "dimmskii:managed", true, false)    -- ours: never kept by dimmskii-vehicles' registry
    setElementData(car, "dimmskii:scene", scene.id)
    if (d.bounce or 0) > 0 then setElementData(car, "dimmskii:bounce", d.bounce) end
    l.cars[i] = car
    return car
end

-- A ped at its spot (or in its seat), or at x, y, z getting up (an important one knocked down).
local function makePed(scene, l, i, x, y, z, gettingUp)
    local d = scene.peds[i]
    local ped = createPed(d.model, x or d.x, y or d.y, z or (d.z + C.pedHeight), d.heading or 0)
    if not ped then return end
    setElementInterior(ped, scene.interior or 0)
    -- What clients need: its spot, its animations (each client plays them on its own copy) and whether
    -- it's getting up. Its order (fight, flee) comes as "dimmskii:sceneOrder" when there is one.
    setElementData(ped, "dimmskii:scenePed", { scene = scene.id, x = d.x, y = d.y, z = d.z, heading = d.heading or 0, anims = d.anims, animMs = d.animMs,
        seated = d.car ~= nil, gettingUp = gettingUp and getTickCount() or nil })
    if d.weapon then giveWeapon(ped, d.weapon, 9999, false) end -- put away until there's a fight (setOrder)
    local ci = d.car and carIndex(scene, d.car)
    if ci and isElement(l.cars[ci]) then warpPedIntoVehicle(ped, l.cars[ci], d.seat or 0) end
    l.peds[i], l.dead[i] = ped, nil
    l.round[i] = nil -- a ped on a round starts it over (goRound)
    return ped
end

-- A ped with stops goes round them: at the current one ("dimmskii:sceneStop", its syncer walks it there) it
-- stays `ms`, then on to the next. One that can't get there goes on after stopLateMs.
local function goRound(scene, l, now)
    for i, d in ipairs(scene.peds) do
        local ped = d.stops and d.stops[1] and l.peds[i]
        if ped and isElement(ped) and not isPedDead(ped) then
            local r = l.round[i]
            local stop = r and d.stops[r.index]
            if r and not r.there then
                local x, y = getElementPosition(ped)
                if getDistanceBetweenPoints2D(x, y, stop.x, stop.y) <= C.stopRadius + 0.2 then r.there = now end
            end
            if not r or (r.there and now - r.there >= (stop.ms or 10000)) or now - r.since > (stop.ms or 10000) + C.stopLateMs then
                local index = r and r.index % #d.stops + 1 or 1
                stop = d.stops[index]
                l.round[i] = { index = index, since = now }
                setElementData(ped, "dimmskii:sceneStop", { n = index, since = now, x = stop.x, y = stop.y, z = stop.z, heading = stop.heading or 0,
                    anims = stop.anims })
            end
        end
    end
end

-- A prop: its object, and for its effect or track an element the clients play it from.
local function makeProp(scene, l, d)
    if d.model then
        local object = createObject(d.model, d.x, d.y, d.z, 0, 0, d.heading or 0)
        if object then
            setElementInterior(object, scene.interior or 0)
            if (d.scale or 1) ~= 1 then setObjectScale(object, d.scale) end
            setElementFrozen(object, true)
            setElementCollisionsEnabled(object, false) -- some break when touched; vanilla switches that off
            l.props[#l.props + 1] = object
        end
    end
    if d.effect or d.track then
        local fx = createElement("dimmskii-scenefx")
        setElementData(fx, "dimmskii:sceneFx", { x = d.x, y = d.y, z = d.z, interior = scene.interior or 0, effect = d.effect, track = d.track, range = d.range })
        l.props[#l.props + 1] = fx
    end
end

-- The music stops while there's trouble (vanilla's does for good).
local function setMusic(l, on)
    for _, e in ipairs(l.props) do
        if isElement(e) and getElementType(e) == "dimmskii-scenefx" then setElementData(e, "dimmskii:sceneFxOff", not on) end
    end
end

local function load(scene)
    local l = { peds = {}, cars = {}, props = {}, dead = {}, round = {}, lastSeen = 0 }
    live[scene.id] = l
    for i in ipairs(scene.cars) do makeCar(scene, l, i) end
    for i in ipairs(scene.peds) do makePed(scene, l, i) end
    for _, d in ipairs(scene.props or {}) do makeProp(scene, l, d) end
end

local function unload(id)
    local l = live[id]
    if not l then return end
    for _, e in pairs(l.peds) do if isElement(e) then destroyElement(e) end end
    for _, e in pairs(l.cars) do if isElement(e) then destroyElement(e) end end
    for _, e in ipairs(l.props) do if isElement(e) then destroyElement(e) end end
    live[id] = nil
end

local function sceneOf(element)
    local data = isElement(element) and (getElementData(element, "dimmskii:scenePed") or {})
    local id = data and (data.scene or getElementData(element, "dimmskii:scene"))
    return id and Scenes[id], id and live[id]
end

-- Its order, or none (back to its spot); a ped with a gun draws it to fight and puts it away after.
local function setOrder(ped, order, d)
    if not isElement(ped) or isPedDead(ped) then return end
    if d and d.weapon then setPedWeaponSlot(ped, order and order.mode == "fight" and getSlotFromWeapon(d.weapon) or 0) end
    setElementData(ped, "dimmskii:sceneOrder", order or false)
end

-- Unseen: everything broken is put back. Seated peds come back with their car.
local function restore(scene, l)
    for i, d in ipairs(scene.cars) do
        local car = l.cars[i]
        local moved = isElement(car) and getDistanceBetweenPoints3D(d.x, d.y, d.z, getElementPosition(car)) > C.carMoved
        if not isElement(car) or isVehicleBlown(car) or moved or getElementHealth(car) < 1000 then
            if isElement(car) then
                if moved and not isVehicleBlown(car) then
                    -- Just put back and mended: its occupants stay in it.
                    setElementPosition(car, d.x, d.y, d.z)
                    setElementRotation(car, 0, 0, d.heading or 0)
                    setElementVelocity(car, 0, 0, 0)
                    fixVehicle(car)
                    openDoors(car, d)
                else
                    destroyElement(car)
                    car = nil
                end
            end
            if not car then
                makeCar(scene, l, i)
                -- Its seated peds into it again (or new ones).
                for pi, pd in ipairs(scene.peds) do
                    if pd.car == d.id then
                        if isElement(l.peds[pi]) then destroyElement(l.peds[pi]) end
                        makePed(scene, l, pi)
                    end
                end
            elseif getElementHealth(car) < 1000 then
                fixVehicle(car)
                openDoors(car, d)
            end
        end
    end
    for i, d in ipairs(scene.peds) do
        local ped = l.peds[i]
        if not isElement(ped) or isPedDead(ped) then
            if isElement(ped) then destroyElement(ped) end
            makePed(scene, l, i)
        elseif not d.car and not d.stops and not l.alarmUntil and getDistanceBetweenPoints2D(d.x, d.y, getElementPosition(ped)) > C.displaced then
            setElementPosition(ped, d.x, d.y, d.z + C.pedHeight)
            setElementRotation(ped, 0, 0, d.heading or 0, "default", true)
        end
    end
end

setTimer(function()
    local now = getTickCount()
    for id, scene in pairs(Scenes or {}) do
        local l = live[id]
        local open = scene.enabled ~= false and isOpen(scene)
        -- Its hours over: it goes once nobody sees it, or after a while all the same.
        if l and open then l.closing = nil elseif l then l.closing = l.closing or now end
        local gone = not open and (not l or now - l.lastSeen > C.unseenMs or now - l.closing > C.closeMs)
        if not gone and isPlayerNear(scene, l and C.unloadMargin or 0) then
            if not l then
                load(scene)
            else
                if l.alarmUntil and (not isElement(l.target) or isPedDead(l.target)) then l.alarmUntil = math.min(l.alarmUntil, now + C.wonMs) end
                if l.alarmUntil and now > l.alarmUntil then
                    l.alarmUntil, l.target = nil, nil
                    for i, ped in pairs(l.peds) do setOrder(ped, false, scene.peds[i]) end -- back to their spots
                    setMusic(l, true)
                end
                if not l.alarmUntil then goRound(scene, l, now) end
                if now - l.lastSeen > C.unseenMs then restore(scene, l) end
            end
        elseif l then
            unload(id)
        end
    end
end, C.tick, 0)

-- Clients: the scenes they can see (any of it on screen, near), so nothing's put back in view.
addEventHandler("dimmskii-scenes:seen", resourceRoot, function(ids)
    if type(ids) ~= "table" then return end
    local now = getTickCount()
    for _, id in ipairs(ids) do
        if type(id) == "string" and live[id] then live[id].lastSeen = now end
    end
end)

-- The scene is alarmed: the tough ones go for the attacker, the rest flee from them (or put their hands
-- up); once it's calm (calmMs since the last hit or shot, or the attacker's dead) all go back.
local function alarm(scene, l, attacker)
    l.alarmUntil = getTickCount() + C.calmMs
    if l.target == attacker then
        -- The same trouble: only those up again since (killed and back) still need telling.
        for i, d in ipairs(scene.peds) do
            local p = l.peds[i]
            if isElement(p) and not d.car and not getElementData(p, "dimmskii:sceneOrder") then
                setOrder(p, { mode = d.tough and "fight" or d.panic == "handsup" and "handsup" or "flee", target = attacker }, d)
            end
        end
        return
    end
    l.target = attacker
    setMusic(l, false)
    for i, d in ipairs(scene.peds) do
        if not d.car then
            setOrder(l.peds[i], { mode = d.tough and "fight" or d.panic == "handsup" and "handsup" or "flee", target = attacker }, d)
        end
    end
end

-- A scene ped hit by a player (its syncer says so).
local lastHit = {}
addEventHandler("dimmskii-scenes:hit", resourceRoot, function(ped, attacker)
    local scene, l = sceneOf(ped)
    if not scene or not l or not isElement(attacker) or getElementType(attacker) ~= "player" then return end
    if lastHit[ped] and getTickCount() - lastHit[ped] < 1000 then return end
    lastHit[ped] = getTickCount()
    alarm(scene, l, attacker)
end)

-- A player fired, or aimed a gun at a scene's ped (their own client says so): a scene with `gunfire` is
-- alarmed when they're that near its middle.
addEventHandler("dimmskii-scenes:threat", resourceRoot, function()
    if isPedDead(client) or getElementDimension(client) ~= 0 then return end
    local x, y = getElementPosition(client)
    for id, l in pairs(live) do
        local scene = Scenes[id]
        if scene.gunfire and getElementInterior(client) == (scene.interior or 0) and getDistanceBetweenPoints2D(x, y, scene.x, scene.y) <= scene.gunfire then
            alarm(scene, l, client)
        end
    end
end)

-- Killed: an important ped lies a while, then gets up where it fell; the others stay dead until the
-- scene is unseen (restore).
addEventHandler("onPedWasted", root, function()
    local ped = source
    local scene, l = sceneOf(ped)
    if not scene or not l then return end
    lastHit[ped] = nil
    for i, p in pairs(l.peds) do
        if p == ped then
            l.dead[i] = true
            if scene.peds[i].important then
                setTimer(function()
                    if live[scene.id] ~= l or l.peds[i] ~= ped then return end
                    if not isElement(ped) then return makePed(scene, l, i) end -- cleaned away (/cleanpeds): back at its spot
                    local x, y, z = getElementPosition(ped)
                    destroyElement(ped)
                    -- Back in its seat if it had one and the car's still fine, else up where it fell.
                    local d = scene.peds[i]
                    local ci = d.car and carIndex(scene, d.car)
                    if ci and isElement(l.cars[ci]) and not isVehicleBlown(l.cars[ci]) then makePed(scene, l, i)
                    else makePed(scene, l, i, x, y, z + 0.5, true) end
                end, C.knockdownMs, 1)
            end
            return
        end
    end
end)

addEventHandler("onElementDestroy", root, function() lastHit[source] = nil end)

addEventHandler("onResourceStop", resourceRoot, function()
    for id in pairs(live) do unload(id) end
end)

-- Console-only: the scenes load with their peds and cars where they belong.
--   scenetest live: the loaded scenes' peds against their spots, as their syncers have them: a ped off its
--   spot or well under / over it stands in something (a made-up spot to move).
addCommandHandler("scenetest", function(source, _, what)
    if getElementType(source) ~= "console" then return end
    if what == "live" then
        for id, l in pairs(live) do
            for i, d in ipairs(Scenes[id].peds) do
                local ped, r = l.peds[i], l.round[i]
                if isElement(ped) and not d.car then
                    local spot = r and d.stops[r.index] or d
                    local x, y, z = getElementPosition(ped)
                    local syncer = getElementSyncer(ped)
                    outputServerLog(("[scenetest] %s: %.2f m off, %+.2f m high%s%s%s"):format(d.id, getDistanceBetweenPoints2D(x, y, spot.x, spot.y),
                        z - spot.z - C.pedHeight, r and (", stop " .. r.index .. " of " .. #d.stops .. (r.there and " (there)" or " (on its way)")) or "",
                        isPedDead(ped) and ", dead" or "", syncer and "" or ", nobody simulates it"))
                end
            end
        end
        return
    end
    local ok, lines = true, {}
    for id, scene in pairs(Scenes or {}) do
        local seated, tough, important, rounds = 0, 0, 0, 0
        for _, d in ipairs(scene.peds) do
            if d.car then seated = seated + 1 end
            if d.tough then tough = tough + 1 end
            if d.important then important = important + 1 end
            if d.stops then rounds = rounds + 1 end
            if d.car and not carIndex(scene, d.car) then ok = false lines[#lines + 1] = d.id .. " sits in a missing car " .. d.car end
        end
        lines[#lines + 1] = ("%s: %d peds (%d seated, %d on a round, %d tough, %d important), %d cars, radius %d m, %s"):format(id, #scene.peds, seated, rounds,
            tough, important, #scene.cars, scene.radius, live[id] and "loaded" or "not loaded")
        -- Load it here, count, and remove it again unless a player is near.
        local was = live[id]
        if not was then load(scene) end
        local l, peds, cars = live[id], 0, 0
        for _, p in pairs(l.peds) do if isElement(p) then peds = peds + 1 end end
        for _, c in pairs(l.cars) do if isElement(c) then cars = cars + 1 end end
        for i, d in ipairs(scene.peds) do
            if d.weapon and getPedWeapon(l.peds[i], getSlotFromWeapon(d.weapon)) ~= d.weapon then ok = false lines[#lines + 1] = d.id .. " has no gun " .. d.weapon end
        end
        local props = 0
        for _, d in ipairs(scene.props or {}) do props = props + (d.model and 1 or 0) + ((d.effect or d.track) and 1 or 0) end
        if #l.props ~= props then ok = false lines[#lines + 1] = ("%s: %d of %d props"):format(id, #l.props, props) end
        if peds ~= #scene.peds or cars ~= #scene.cars then ok = false end
        lines[#lines + 1] = ("  made %d of %d peds, %d of %d cars"):format(peds, #scene.peds, cars, #scene.cars)
        if not was then unload(id) end
    end
    if not next(Scenes or {}) then ok = false lines[#lines + 1] = "no scenes (dimmskii-data-scenes missing?)" end
    for _, line in ipairs(lines) do outputServerLog("[scenetest] " .. line) end
    outputServerLog("[scenetest] " .. (ok and "PASS" or "FAIL"))
end)

-- No scenes at all: dormant (docs/setup.md).
addEventHandler("onResourceStart", resourceRoot, function()
    if not next(Scenes or {}) then exports["dimmskii-core"]:setDormant("no scenes (dimmskii-data-scenes missing)") end
end)
