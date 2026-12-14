-- Weather by region (docs/weather.md). The server counts the hours through vanilla's lists (config/weather.lua) whether or
-- not anyone's on, so it always knows the weather anywhere; clients show the one where they are (client.lua).
-- Element data "dimmskii:weather" on our root: { step, hour (the game hour it's for), locked (a weather id or false),
-- jump (changes when it didn't just move on an hour: shown at once) }.
local KEY = "dimmskii:weather"
local core = exports["dimmskii-core"]
math.randomseed(getRealTime().timestamp + getTickCount())
local state = { step = math.random(1, 64), hour = getTime(), locked = false, jump = 0 }

local function publish() setElementData(resourceRoot, KEY, state) end

-- "rain", "9" ... -> a weather id; nothing or "auto": false (not locked); nil: no such.
local function weatherOf(text)
    text = tostring(text or ""):lower()
    if text == "" or text == "auto" or text == "false" then return false end
    local id = WeatherWords[text] or tonumber(text)
    return WeatherTypes[id] and id or nil
end

-- meta.xml settings (/gamesettings, dimmskii-core's bindSettings): locked.
state.locked = weatherOf(core:bindSettings({ locked = "string" }).locked) or false
addEventHandler("onDimmskiiSettingChange", resourceRoot, function(name, value)
    if name ~= "locked" then return end
    state.locked, state.jump = weatherOf(value) or false, state.jump + 1
    publish()
end)

-- The game clock, once a second. Moved by hand (an admin's /time, say), it's still one step.
local function tick()
    local hour = getTime()
    if hour == state.hour then return end
    if hour ~= (state.hour + 1) % 24 then state.jump = state.jump + 1 end
    state.hour, state.step = hour, state.step + 1
    publish()
end
setTimer(tick, 1000, 0)

addEventHandler("onResourceStart", resourceRoot, publish)

-- The weather at a place: the id it's turning from, the one it's turning into, how far (0-1), and the region.
function getWeatherAt(x, y)
    local region = weatherRegionAt(x, y)
    local _, minute = getTime()
    return weatherAtStep(region, state.step - 1, state.locked), weatherAtStep(region, state.step, state.locked), minute / 60, region
end

-- How much rain, fog and sand there is at a place, each 0-1.
function getConditionsAt(x, y)
    local from, to, blend = getWeatherAt(x, y)
    local c = { rain = 0, fog = 0, sand = 0 }
    local a, b = WeatherTypes[from][2], WeatherTypes[to][2]
    if a then c[a] = c[a] + 1 - blend end
    if b then c[b] = c[b] + blend end
    return c
end

-- Whether a weather is on, or coming on, at a place.
function isWeatherAt(x, y, id)
    local from, to, blend = getWeatherAt(x, y)
    return to == id or from == id and blend < 0.5
end

-- Whether one comes to a place within `hours` (CWeather::ForecastWeather, the radio's DJs).
function isWeatherComing(x, y, id, hours)
    local region = weatherRegionAt(x, y)
    for ahead = 0, hours or 0 do
        if weatherAtStep(region, state.step + ahead, state.locked) == id then return true end
    end
    return false
end

-- What our people make of it: how many civilians are out on foot, and how fast drivers go (both 0-1).
function getPedFactorAt(x, y)
    return 1 - math.sqrt(getConditionsAt(x, y).rain) * WeatherRules.pedsInRain
end

function getDriveFactorAt(x, y)
    local factor = 1
    for kind, amount in pairs(getConditionsAt(x, y)) do factor = math.min(factor, 1 - (1 - WeatherRules.drive[kind]) * amount) end
    return factor
end

-- Restricted: command.weather in the ACL.
addCommandHandler("weather", function(source, _, what)
    local console = getElementType(source) == "console"
    local function say(text) if console then outputServerLog("[weather] " .. text) else outputChatBox(text, source, 200, 200, 255) end end
    if not what then
        for _, region in ipairs(WeatherRegions) do
            local line = {}
            for ahead = 0, 3 do line[#line + 1] = WeatherTypes[weatherAtStep(region, state.step + ahead, state.locked)][1] end
            say(("%s: %s"):format(WeatherRegionNames[region], table.concat(line, "  >  ")))
        end
        return say((state.locked and "Kept as it is; /weather auto lets it change. " or "Each lasts a game hour. ") .. "/weather <sunny|clear|smog|cloudy|rain|fog|sandstorm|0-19|next|auto>")
    end
    if what == "next" then
        state.step, state.jump = state.step + 1, state.jump + 1
        publish()
        return say("On to the next hour's weather.")
    end
    local id = weatherOf(what)
    if id == nil then return say("No such weather: " .. what) end
    set("*dimmskii-weather.locked", id and tostring(id) or "auto") -- kept across restarts (onDimmskiiSettingChange applies it)
    say(id and ("Everywhere, until /weather auto: " .. WeatherTypes[id][1] .. ".") or "The weather changes by itself again.")
end, true)

-- Console-only: the lists, the regions, and that an hour turns one weather into the next without a jump.
addCommandHandler("weathertest", function(source)
    if getElementType(source) ~= "console" then return end
    local ok = true
    local function check(cond, text) if not cond then ok = false outputServerLog("[weathertest] FAIL " .. text) end end
    local wet = {}
    for _, region in ipairs(WeatherRegions) do
        local list, n = WeatherLists[region], 0
        check(#list == 64, region .. " has " .. #list .. " weathers")
        for _, id in ipairs(list) do
            check(WeatherTypes[id], region .. ": no weather " .. tostring(id))
            if WeatherTypes[id] and WeatherTypes[id][2] then n = n + 1 end
        end
        wet[#wet + 1] = ("%s %d"):format(region, n)
    end
    for _, p in ipairs({ { 2495, -1687, "la" }, { -1925, 1000, "sf" }, { 2000, 1500, "lv" }, { 0, 1800, "desert" }, { -1500, -2500, "country" }, { -2200, -2300, "country" } }) do
        check(weatherRegionAt(p[1], p[2]) == p[3], ("%d, %d is %s"):format(p[1], p[2], weatherRegionAt(p[1], p[2])))
    end
    local from, to = getWeatherAt(-1925, 1000)
    check(WeatherTypes[from] and WeatherTypes[to], "San Fierro now")
    for _, region in ipairs(WeatherRegions) do
        check(weatherAtStep(region, 63) == WeatherLists[region][64] and weatherAtStep(region, 64) == WeatherLists[region][1], region .. " goes round")
    end
    local ped, drive = getPedFactorAt(2495, -1687), getDriveFactorAt(2495, -1687)
    check(ped > 0 and ped <= 1 and drive > 0 and drive <= 1, "factors")
    outputServerLog(("[weathertest] step %d, hour %d, locked %s; hours of rain, fog or sand in 64: %s; San Fierro: %s > %s; on foot x%.2f, driving x%.2f in Los Santos"):format(
        state.step, state.hour, tostring(state.locked), table.concat(wet, ", "), WeatherTypes[from][1], WeatherTypes[to][1], ped, drive))
    outputServerLog("[weathertest] " .. (ok and "PASS" or "FAIL"))
end)
