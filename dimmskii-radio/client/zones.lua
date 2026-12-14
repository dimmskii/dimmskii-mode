-- Music zones: speakers ([data]/dimmskii-data-radio) play their station in 3D on the shared clock. Only
-- the nearest few in range, in the player's interior, play.

local config = RadioConfig

---@type table<table, Emitter> speaker record -> its emitter
local playing = {}

---@param px number
---@param py number
---@param pz number
---@return table<table, true> speakers that should play
local function nearestSpeakers(px, py, pz)
    local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
    local inRange = {}
    for _, speaker in ipairs(Radio.speakers) do
        local distance = getDistanceBetweenPoints3D(speaker.x, speaker.y, speaker.z, px, py, pz)
        if speaker.interior == interior and dimension == 0 and distance < speaker.range and Radio.byId[speaker.station] then
            inRange[#inRange + 1] = { speaker = speaker, distance = distance }
        end
    end
    table.sort(inRange, function(a, b) return a.distance < b.distance end)
    local nearest = {}
    for i = 1, math.min(#inRange, config.speakers.nearest) do nearest[inRange[i].speaker] = true end
    return nearest
end

-- GTA plays its own music in some interiors (its audio zones: the bars' techno), over our speakers'.
-- While the player is in an interior with a speaker of ours near, it's off; elsewhere it's the game's.
local MUTE_MARGIN = 1.5 -- times the speaker's range, so it doesn't come back in a far corner of the room
local gameMusicOff = false

---@param px number
---@param py number
---@param pz number
local function muteGameMusic(px, py, pz)
    local interior, off = getElementInterior(localPlayer), false
    if interior ~= 0 and getElementDimension(localPlayer) == 0 then
        for _, speaker in ipairs(Radio.speakers) do
            if speaker.interior == interior and getDistanceBetweenPoints3D(speaker.x, speaker.y, speaker.z, px, py, pz) < speaker.range * MUTE_MARGIN then
                off = true
                break
            end
        end
    end
    if off ~= gameMusicOff then
        gameMusicOff = off
        setInteriorSoundsEnabled(not off)
    end
end

addEventHandler("onClientResourceStop", resourceRoot, function()
    if gameMusicOff then setInteriorSoundsEnabled(true) end
end)

setTimer(function()
    if not Radio.speakers then return end
    muteGameMusic(getElementPosition(localPlayer))
    local nearest = nearestSpeakers(getElementPosition(localPlayer))
    for speaker, emitter in pairs(playing) do
        if not nearest[speaker] then
            Radio.removeEmitter(emitter)
            playing[speaker] = nil
        end
    end
    for speaker in pairs(nearest) do
        playing[speaker] = playing[speaker] or Radio.addEmitter({
            station = speaker.station, x = speaker.x, y = speaker.y, z = speaker.z, interior = speaker.interior,
            dimension = 0, volume = speaker.volume, minDistance = config.speakers.minDistance, maxDistance = speaker.range,
        })
    end
end, 500, 0)
