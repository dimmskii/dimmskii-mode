-- Shows the weather of the region the camera's in. As vanilla, crossing into another region takes over with the
-- next game hour, turning from what there is into that region's; going far at once (a warp, a respawn) or
-- an admin's change shows it right away. MTA turns one weather into another over a whole game hour, from the next
-- one (setWeatherBlended), so each hour's is asked for during the hour before.
local KEY = "dimmskii:weather"
local FAR = 300 -- moved this far (m) since the last look: not on foot or by car
local state
local region, lastX, lastY
local jump, asked

-- The step for the hour on our own clock, which can be a little ahead of the server's news or behind it.
local function stepNow()
    local hour = getTime()
    return state.step + (hour - state.hour + 36) % 24 - 12
end

local function showNow()
    local _, minute = getTime()
    setWeather(weatherAtStep(region, stepNow() - (minute < 30 and 1 or 0), state.locked))
    asked = nil
end

local function look()
    if not state then return end
    local x, y, z = getCameraMatrix()
    local moved = false
    -- Interiors are up in the sky somewhere else: the weather is still that of the door.
    if getElementInterior(localPlayer) == 0 and z < 950 then
        moved = not lastX or getDistanceBetweenPoints2D(x, y, lastX, lastY) > FAR
        region, lastX, lastY = weatherRegionAt(x, y), x, y
    end
    region = region or "la"
    if moved or jump ~= state.jump then
        jump = state.jump
        showNow()
    end
    -- MTA starts the turn at the hour's first frame: not asked for right on it.
    local hour, minute = getTime()
    if minute < 1 then return end
    local id = weatherAtStep(region, stepNow() + 1, state.locked)
    local ask = hour .. ":" .. id
    if ask ~= asked then
        asked = ask
        setWeatherBlended(id)
    end
end

local function news()
    local data = getElementData(resourceRoot, KEY)
    if type(data) == "table" then state = data end
end

addEventHandler("onClientElementDataChange", resourceRoot, function(key)
    if key ~= KEY then return end
    news()
    look()
end, false)

addEventHandler("onClientResourceStart", resourceRoot, function()
    news()
    look()
    setTimer(look, 500, 0)
end)

addEventHandler("onClientResourceStop", resourceRoot, function() setWeather(0) end)
