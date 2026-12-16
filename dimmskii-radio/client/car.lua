-- Car radios: the game's own radio stays off; our stations play in the car (2D) and from running
-- cars nearby (muffled 3D). The radio keys run /radionext and /radioprevious (server actions).

local config = RadioConfig

---@type table? emitter for the car we're in
local inCarEmitter
---@type table<vehicle, table> emitters for cars heard from outside
local outsideEmitters = {}
local shownStation = { id = nil, at = 0 }
local hudWasVisible
--- True while we switch the game's radio off ourselves, so the switch isn't cancelled.
local switchingNative = false

---@param vehicle vehicle?
---@return integer? stationId nil for vehicles without a radio
local function stationOf(vehicle)
    local id = vehicle and getElementData(vehicle, "dimmskii:radio")
    return type(id) == "number" and id or nil
end

---@param id integer
local function showStationName(id)
    shownStation.id, shownStation.at = id, getTickCount()
end

--- Stops the game's radio. MTA's channel can read 0 while the game still plays (setRadioPlaybackState
--- starts it), so the track manager's mode (0-2: starting, waiting, playing) is checked too.
local function silenceNativeRadio()
    local state = getRadioPlaybackState()
    if getRadioChannel() ~= 0 or (state and state.mode and state.mode <= 2) then
        switchingNative = true
        setRadioChannel(0)
        switchingNative = false
    end
end

---@param vehicle vehicle
---@param px number
---@param py number
---@param pz number
---@return number|false distance when this car's radio can be heard from (px, py, pz)
local function audibleDistance(vehicle, px, py, pz)
    if isVehicleBlown(vehicle) or not getVehicleEngineState(vehicle) then return false end
    local id = stationOf(vehicle)
    if not id or id == 0 or not Radio.byId[id] then return false end
    local distance = getDistanceBetweenPoints3D(px, py, pz, getElementPosition(vehicle))
    return distance < config.outside.range and distance
end

-- Getting in or out, the car's radio moves between inside (2D) and outside (3D), never stopping one and starting the
-- other on the same frame: that is the moment the audio library crashed (2026-12-16, in BASS's decoding thread).
-- Getting out, the outside one starts as the player starts getting out and the inside one stops once they're out;
-- without that start (missed), the outside one waits HANDOVER_MS. Getting in, the inside one starts at once and the
-- outside one plays on for OVERLAP_MS. Either way the two overlap instead of cutting.
local HANDOVER_MS, OVERLAP_MS = 1000, 1000
local fading = {} -- outside emitters on their way out: emitter -> when it stops
local exiting, exitingSince -- the car the player has started getting out of, and when (onClientVehicleStartExit)
local EXIT_MS = 5000         -- still in it this long after starting to get out: they didn't

-- Jumping out of a moving car: the inside radio stops as the jump starts, not when the fall and roll are over (the car
-- counts as ours until then). The outside one starts on the next tick, a frame or more later.
local BAIL_SPEED = 3 -- m/s
local bailing        -- the car being jumped out of

addEventHandler("onClientVehicleStartExit", root, function(ped)
    if ped ~= localPlayer then return end
    exiting, exitingSince = source, getTickCount()
    local vx, vy, vz = getElementVelocity(source)
    if (vx * vx + vy * vy + vz * vz) * 2500 > BAIL_SPEED ^ 2 then
        bailing = source
        if inCarEmitter then
            Radio.removeEmitter(inCarEmitter)
            inCarEmitter = nil
        end
    end
end)
local occupied, lastVehicle, handoverUntil = nil, nil, 0 -- the car we're in, the one we were in, when the next radio may start

local function updateInCarEmitter(vehicle)
    local id = stationOf(vehicle)
    local playing = id and id ~= 0 and Radio.byId[id] and getVehicleEngineState(vehicle) and not isVehicleBlown(vehicle)
    if playing and not inCarEmitter and getTickCount() < handoverUntil then playing = false end
    if bailing and bailing == vehicle then playing = false end
    if playing then
        inCarEmitter = inCarEmitter or Radio.addEmitter({ station = id, volume = config.car.volume })
        Radio.setEmitterStation(inCarEmitter, id)
    elseif inCarEmitter then
        Radio.removeEmitter(inCarEmitter)
        inCarEmitter = nil
    end
end

local function updateOutsideEmitters(ownVehicle)
    local px, py, pz = getElementPosition(localPlayer)
    local audible = {}
    for _, vehicle in ipairs(getElementsByType("vehicle", root, true)) do
        local distance = vehicle ~= ownVehicle and audibleDistance(vehicle, px, py, pz)
        if distance then audible[#audible + 1] = { vehicle = vehicle, distance = distance } end
    end
    table.sort(audible, function(a, b) return a.distance < b.distance end)

    -- A car keeps its radio playing until it's out of earshot (or ours now); a free place goes to the nearest without
    -- one. Not re-picking the nearest few every time keeps sounds from being started and stopped as traffic passes.
    local heard, count = {}, 0
    for _, a in ipairs(audible) do heard[a.vehicle] = true end
    -- The car being got out of is heard from outside already, ahead of the others.
    if exiting and exiting == ownVehicle and isElement(exiting) and audibleDistance(exiting, px, py, pz) then
        heard[exiting] = true
        if not outsideEmitters[exiting] then
            local outside = config.outside
            outsideEmitters[exiting] = Radio.addEmitter({ station = stationOf(exiting), element = exiting, volume = outside.volume,
                minDistance = outside.minDistance, maxDistance = outside.range, muffle = outside.muffle, resync = false })
        end
    end
    for vehicle, emitter in pairs(outsideEmitters) do
        if not isElement(vehicle) or not heard[vehicle] then
            Radio.removeEmitter(emitter)
            outsideEmitters[vehicle] = nil
        else
            count = count + 1
            Radio.setEmitterStation(emitter, stationOf(vehicle))
        end
    end
    local outside = config.outside
    for _, a in ipairs(audible) do
        if count >= outside.nearest then break end
        local vehicle = a.vehicle
        if not outsideEmitters[vehicle] and not (vehicle == lastVehicle and getTickCount() < handoverUntil) then
            outsideEmitters[vehicle] = Radio.addEmitter({ station = stationOf(vehicle), element = vehicle, volume = outside.volume,
                minDistance = outside.minDistance, maxDistance = outside.range, muffle = outside.muffle, resync = false })
            count = count + 1
        end
    end
end

local function loadVolume()
    if not fileExists("@settings.json") then return end
    local file = fileOpen("@settings.json", true)
    if not file then return end
    local settings = fromJSON(fileRead(file, fileGetSize(file)) or "")
    fileClose(file)
    if type(settings) == "table" and type(settings.volume) == "number" then
        Radio.volume = math.max(0, math.min(1, settings.volume))
    end
end

local function saveVolume()
    local file = fileCreate("@settings.json")
    if not file then return end
    fileWrite(file, toJSON({ volume = Radio.volume }))
    fileClose(file)
end

addEventHandler("onClientPlayerRadioSwitch", localPlayer, function(channel)
    if channel ~= 0 and not switchingNative then cancelEvent() end
end)

addEventHandler("onClientPlayerVehicleEnter", localPlayer, function(vehicle)
    local id = stationOf(vehicle)
    if id then showStationName(id) end
end)

addEventHandler("onClientElementDataChange", root, function(key, old, new)
    if key == "dimmskii:radio" and source == getPedOccupiedVehicle(localPlayer) and type(new) == "number" and new ~= old then
        showStationName(new)
    end
end)

setTimer(function()
    silenceNativeRadio()
    local vehicle = getPedOccupiedVehicle(localPlayer) or nil
    if exiting and (exiting ~= vehicle or getTickCount() - exitingSince > EXIT_MS) then
        if exiting == vehicle and outsideEmitters[vehicle] then -- stayed in: its outside radio goes again
            fading[outsideEmitters[vehicle]] = getTickCount()
            outsideEmitters[vehicle] = nil
        end
        exiting, bailing = nil, nil
    end
    if vehicle ~= occupied then
        -- Out: the inside radio stops now and the outside one waits for the handover (the car we left is kept as
        -- lastVehicle for that). In: the inside one starts now, the outside one plays on a moment.
        handoverUntil = vehicle and 0 or getTickCount() + HANDOVER_MS
        lastVehicle, occupied = occupied, vehicle
        if inCarEmitter then
            Radio.removeEmitter(inCarEmitter)
            inCarEmitter = nil
        end
        if vehicle and outsideEmitters[vehicle] then
            fading[outsideEmitters[vehicle]] = getTickCount() + OVERLAP_MS
            outsideEmitters[vehicle] = nil
        end
    end
    for emitter, stopAt in pairs(fading) do
        if getTickCount() >= stopAt then
            Radio.removeEmitter(emitter)
            fading[emitter] = nil
        end
    end
    updateInCarEmitter(vehicle)
    updateOutsideEmitters(vehicle)
end, 250, 0)

addEventHandler("onClientRender", root, function()
    if not shownStation.id or not getPedOccupiedVehicle(localPlayer) then return end
    local hud = config.hud
    local elapsed = getTickCount() - shownStation.at
    if elapsed > hud.showMs + hud.fadeMs then
        shownStation.id = nil
        return
    end
    local alpha = elapsed < hud.showMs and 255 or 255 * (1 - (elapsed - hud.showMs) / hud.fadeMs)
    local def = Radio.byId[shownStation.id]
    local colour = def and hud.colour or hud.offColour
    local text = def and def.name or "Radio Off"
    local screenWidth, screenHeight = guiGetScreenSize()
    local scale = screenHeight / 448
    local y = hud.y * scale
    dxDrawText(text, 2, y + 2, screenWidth + 2, y + 2, tocolor(0, 0, 0, alpha), hud.scale * scale, hud.font, "center", "top")
    dxDrawText(text, 0, y, screenWidth, y, tocolor(colour[1], colour[2], colour[3], alpha), hud.scale * scale, hud.font, "center", "top")
end)

-- The game's radio volume can't be read, so ours is a setting of its own.
addCommandHandler("radiovolume", function(_, value)
    local volume = tonumber(value)
    if volume then
        Radio.volume = math.max(0, math.min(100, volume)) / 100
        Radio.refreshVolume()
        saveVolume()
    end
    outputChatBox(("Radio volume: %d%s"):format(math.floor(Radio.volume * 100 + 0.5), volume and "" or " (use /radiovolume 0-100)"))
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    -- A control name binds only to a function (a command bind needs a real key, and failed silently):
    -- the radio controls, wherever the player has them, run the actions' commands, in a vehicle only
    -- (on foot, and leaning out for a drive-by, the same wheel switches weapons).
    local function tuning() return getPedOccupiedVehicle(localPlayer) and not isPedDoingGangDriveby(localPlayer) end
    bindKey("radio_next", "down", function() if tuning() then executeCommandHandler("radionext") end end)
    bindKey("radio_previous", "down", function() if tuning() then executeCommandHandler("radioprevious") end end)
    loadVolume()
    hudWasVisible = isPlayerHudComponentVisible("radio")
    setPlayerHudComponentVisible("radio", false)
    silenceNativeRadio()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if hudWasVisible ~= nil then setPlayerHudComponentVisible("radio", hudWasVisible) end
end)
