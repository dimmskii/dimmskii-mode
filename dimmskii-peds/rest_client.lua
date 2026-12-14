-- Pedestrians resting, the client's part (rest.lua decides): every client plays their animations on its
-- own copy (MTA's animations are each client's). The ped's syncer reports when one of the game's own
-- reactions (its ambient event profile) has taken it off its seat.
local KEY = "dimmskii:rest"
local resting = {} -- ped -> { pose, stage = "down" | "stay", since }

local function play(ped, anim, loop)
    setPedAnimation(ped, anim[1], anim[2], -1, loop, false, true, not loop)
end

local function isPlaying(ped, anim)
    local block, name = getPedAnimation(ped)
    return block and block:lower() == anim[1]:lower() and (name or ""):lower() == anim[2]:lower()
end

local function settle(ped, live)
    local d = getElementData(ped, KEY)
    local pose = type(d) == "table" and RestPoses[d.pose]
    if not pose then return end
    setElementRotation(ped, 0, 0, d.heading, "default", true)
    -- Sitting down is only for those who see it happen; whoever comes later finds it seated.
    local down = live and d.entering
    resting[ped] = { pose = pose, stage = down and "down" or "stay", since = getTickCount(), told = 0 }
    play(ped, down and pose.down or pose.stay, not down)
end

addEventHandler("onClientElementDataChange", root, function(key)
    if key ~= KEY or getElementType(source) ~= "ped" or not isElementStreamedIn(source) then return end
    local value, was = getElementData(source, KEY), resting[source]
    if type(value) == "table" then return settle(source, true) end
    resting[source] = nil
    if isPedDead(source) then return end
    if value == "up" and was and was.pose.up and not IsPedBusy(source) then
        local ped = source
        setPedAnimation(ped, was.pose.up[1], was.pose.up[2], -1, false, false, true, false)
    elseif was then
        setPedAnimation(source)
    end
end)

addEventHandler("onClientElementStreamIn", root, function()
    if getElementType(source) == "ped" then settle(source, false) end
end)
addEventHandler("onClientElementStreamOut", root, function() resting[source] = nil end)
addEventHandler("onClientElementDestroy", root, function() resting[source] = nil end)
for _, ped in ipairs(getElementsByType("ped", root, true)) do settle(ped, false) end

setTimer(function()
    local now = getTickCount()
    for ped, r in pairs(resting) do
        if not isElement(ped) or isPedDead(ped) then
            resting[ped] = nil
        elseif IsPedBusy(ped) then
            if isElementSyncer(ped) and now - r.told > 2000 then
                r.told = now
                triggerServerEvent("dimmskii-peds:startled", resourceRoot, ped)
            end
        elseif r.stage == "down" then
            if now - r.since >= r.pose.down[3] then
                r.stage = "stay"
                play(ped, r.pose.stay, true)
            end
        elseif not isPlaying(ped, r.pose.stay) then
            play(ped, r.pose.stay, true)
        end
    end
end, 100, 0)
