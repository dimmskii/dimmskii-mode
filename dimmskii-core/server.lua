addEventHandler("onResourceStart", resourceRoot, function()
    setGameType("Dimmskii Mode") -- what the server browser shows
    outputServerLog("[dimmskii-core] started on " .. getServerName() .. " (MTA " .. getVersion().sortable .. ")")
end)

-- Players' script errors and warnings (client.lua), at most 30 a minute from each.
local counts = {} -- player -> { n, since }
addEvent("dimmskii-core:clientError", true)
addEventHandler("dimmskii-core:clientError", resourceRoot, function(kind, text)
    if type(kind) ~= "string" or type(text) ~= "string" then return end
    local now = getTickCount()
    local c = counts[client]
    if not c or now - c.since > 60000 then c = { n = 0, since = now } counts[client] = c end
    c.n = c.n + 1
    if c.n > 30 then return end
    outputServerLog(("[client %s] %s: %s"):format(getPlayerName(client):gsub("#%x%x%x%x%x%x", ""), kind == "ERROR" and "ERROR" or "WARNING", text:sub(1, 300)))
end)
addEventHandler("onPlayerQuit", root, function() counts[source] = nil end)

-- Debug switches (docs/debug.md): which resources run their debug checks, all of them or by topic.
-- Kept in this resource's "debug" setting (settings.xml), e.g. "dimmskii-core:stuck dimmskii-peds", and put on
-- each resource's root element as "dimmskii:debug" ("all" or "topic,topic") whenever it starts.
local TOPICS = { -- resource -> { topic = what it checks }
    ["dimmskii-core"] = { stuck = "peds near a player that stop moving or hang in the air, with what their owner last told them" },
    ["dimmskii-peds"] = { orders = "every walk or encounter order a client couldn't give, with the ped's state" },
    ["dimmskii-controls"] = { targets = "how each action found its target, or why it found none" },
    ["dimmskii-traffic"] = { telemetry = "slow traffic units and their native autopilot state (as /traffic debug)" },
    ["dimmskii-air"] = { sync = "aircraft made and removed, who flies them, taken or come down (as /air debug)" },
    ["dimmskii-trains"] = { sync = "trains made and removed, who simulates them, taken trains, and where a train's game disagrees with the timetable (as /trains debug)" },
    ["dimmskii-encounters"] = { encounters = "each encounter appearing, cleaned up, going for someone, giving up, killed" },
    ["dimmskii-services"] = { heli = "what the police helicopter's gunner does, and why not" },
    ["dimmskii-cars"] = { load = "each added model set up on a client (TXD + DFF), and the last one before a client crash" },
    ["dimmskii-wildlife"] = { brains = "what animals do (spawning, fleeing, hurt, chases, deaths, despawns) and orders a client couldn't give" },
}
local switches = {} -- resource name -> "all" | "topic,topic"

local function apply(res)
    local root = getResourceRootElement(res)
    if not root then return end
    local value = switches[getResourceName(res)]
    if value then setElementData(root, "dimmskii:debug", value)
    elseif getElementData(root, "dimmskii:debug") then removeElementData(root, "dimmskii:debug") end
end

local function save()
    local parts = {}
    for name, value in pairs(switches) do parts[#parts + 1] = value == "all" and name or (name .. ":" .. value) end
    table.sort(parts)
    set("debug", table.concat(parts, " "))
end

-- Turns a resource's debug on ("all", or a list of topics) or off (nil), at once and for good.
function setDebug(name, value)
    if type(name) ~= "string" then return false end
    switches[name] = value
    save()
    local res = getResourceFromName(name)
    if res and getResourceState(res) == "running" then apply(res) end
    return true
end

function isDebugOn(name, topic)
    local v = switches[name]
    return v == "all" or (v ~= nil and type(topic) == "string" and ("," .. v .. ","):find("," .. topic .. ",", 1, true) ~= nil)
end

-- For the resource calling (either side, client.lua too):
--   exports["dimmskii-core"]:debugOn(topic)          its topic is on
--   exports["dimmskii-core"]:debugLog(topic, text)   a line in the server log ("[debug dimmskii-peds:orders] ...")
-- (sourceResource is only right during an export call: dimmskii-core's own code uses isDebugOn.)
local function callerName() return sourceResource and getResourceName(sourceResource) or "dimmskii-core" end
function debugOn(topic) return isDebugOn(callerName(), topic) end
function debugLog(topic, text)
    outputServerLog(("[debug %s:%s] %s"):format(callerName(), tostring(topic), tostring(text)))
end

addEventHandler("onResourceStart", root, function(res)
    if res == resource then
        for word in tostring(get("debug") or ""):gmatch("%S+") do
            local name, topics = word:match("^([^:]+):?(.*)$")
            if name then switches[name] = topics ~= "" and topics or "all" end
        end
        for _, r in ipairs(getResources()) do
            if getResourceState(r) == "running" then apply(r) end
        end
    else
        apply(res)
    end
end)

-- /debug [resource|all] [on|off|topic,topic]. Restricted: command.debug.
addCommandHandler("debug", function(source, _, target, value)
    local function reply(msg)
        if getElementType(source) == "console" then outputServerLog("[debug] " .. msg) else outputChatBox(msg, source, 200, 200, 255) end
    end
    if not target then
        local names = {}
        for name in pairs(TOPICS) do names[#names + 1] = name end
        table.sort(names)
        for _, name in ipairs(names) do
            local topics = {}
            for topic, what in pairs(TOPICS[name]) do topics[#topics + 1] = topic .. " (" .. what .. ")" end
            reply(("%s: %s  -  %s"):format(name, switches[name] or "off", table.concat(topics, "; ")))
        end
        return reply("Usage: /debug <resource|all> on|off|<topic,topic>")
    end
    if not target:find("^dimmskii%-") and target ~= "all" then target = "dimmskii-" .. target end
    if not value then return reply(("%s: %s"):format(target, switches[target] or "off")) end
    value = value:lower()
    local setTo = (value == "off") and nil or (value == "on" or value == "all") and "all" or value
    if target == "all" then
        for name in pairs(TOPICS) do setDebug(name, setTo) end
        return reply("Debug " .. (setTo and "on" or "off") .. " for every resource with checks.")
    end
    if setTo and setTo ~= "all" and TOPICS[target] then
        for topic in setTo:gmatch("[^,]+") do
            if not TOPICS[target][topic] then return reply(("%s has no topic %s."):format(target, topic)) end
        end
    end
    setDebug(target, setTo)
    reply(("%s debug: %s"):format(target, setTo or "off"))
end, true)

-- Settings (docs/setup.md): a resource's levers are MTA's own resource settings, the public ones
-- ("*name"; MTA's "@" is private: no other resource could read it) in its meta.xml, changed values kept
-- in settings.xml. A resource binds them here:
--   for name, value in pairs(exports["dimmskii-core"]:bindSettings({ density = "number", enabled = "bool" })) do
--       CONFIG[name] = value end            -- the settings it has, typed (missing ones left out)
--   addEventHandler("onDimmskiiSettingChange", resourceRoot, function(name, value) CONFIG[name] = value end)
-- and changes one itself with MTA's set("*resource.name", value) (the resource named, or the change isn't
-- announced as its), as /gamesettings does: either way the change
-- arrives as onDimmskiiSettingChange on its resource root.
addEvent("onDimmskiiSettingChange", false)
local bound = {} -- resource name -> { name -> kind }

local function readSetting(resName, name, kind)
    local v = get(resName .. "." .. name)
    if type(v) == "table" then v = v[1] end
    if v == nil or v == false and kind ~= "bool" then return nil end
    if kind == "number" then return tonumber(v) end
    if kind == "bool" then
        if v == true or v == "true" or v == 1 or v == "1" then return true end
        if v == false or v == "false" or v == 0 or v == "0" then return false end
        return nil
    end
    return tostring(v)
end

-- Streaming settings (how near things appear, where they're removed, how many) are named alike in every resource:
-- <thing>AppearMin, <thing>AppearMax, <thing>Remove, <thing>Max (docs/setup.md). Listed in that order.
local PARTS = { "AppearMin", "AppearMax", "RemoveMargin", "Remove", "MaxTotal", "MaxDay", "MaxNight", "Max" }
local ORDER = { AppearMin = 1, AppearMax = 2, Remove = 3, RemoveMargin = 3, Max = 4, MaxDay = 5, MaxNight = 6, MaxTotal = 7 }
local function streamingPart(name)
    for _, part in ipairs(PARTS) do
        if #name > #part and name:sub(-#part) == part then return name:sub(1, -#part - 1), part end
    end
end

-- The names in a list's order: the streaming ones by thing at the end, the rest before them by name.
local function ordered(list)
    local keys = {}
    for k in pairs(list) do keys[#keys + 1] = k end
    local function rank(k)
        local thing, part = streamingPart(k)
        return thing and 1 or 0, thing or k, part and ORDER[part] or 0
    end
    table.sort(keys, function(a, b)
        local a1, a2, a3 = rank(a)
        local b1, b2, b3 = rank(b)
        if a1 ~= b1 then return a1 < b1 elseif a2 ~= b2 then return a2 < b2 end
        return a3 < b3
    end)
    return keys
end

-- Why a value can't be: not a number, or a thing that would appear where it's already removed.
local function whyNot(list, name, kind, value)
    if kind ~= "number" then return end
    value = tonumber(value)
    if not value or value ~= value or value < 0 or value == math.huge then return "that isn't a number from 0 up" end
    local thing, part = streamingPart(name)
    if not thing or not ORDER[part] or ORDER[part] > 3 or part == "RemoveMargin" then return end
    local function of(other) return part == other and value or tonumber(list[thing .. other] or nil) end
    local near, far, gone = of("AppearMin"), of("AppearMax"), of("Remove")
    if near and far and near >= far then return ("%sAppearMin (%g) has to be less than %sAppearMax (%g)"):format(thing, near, thing, far) end
    if far and gone and far >= gone then return ("%sAppearMax (%g) has to be less than %sRemove (%g)"):format(thing, far, thing, gone) end
end

-- was: settings that had another name (new -> old): a value kept under the old one moves over, once.
function bindSettings(fields, was)
    if not sourceResource or type(fields) ~= "table" then return {} end
    local resName = getResourceName(sourceResource)
    for name, old in pairs(type(was) == "table" and was or {}) do
        local value = readSetting(resName, old, "string")
        if value and value ~= "" then
            set("*" .. resName .. "." .. name, value)
            set("*" .. resName .. "." .. old, "")
        end
    end
    bound[resName] = {}
    local values = {}
    for name, kind in pairs(fields) do
        if type(name) == "string" then
            bound[resName][name] = kind
            values[name] = readSetting(resName, name, kind)
        end
    end
    return values
end

-- The bound settings of a resource: name -> current value (false when unset).
function getSettings(resName)
    local fields = bound[resName]
    if not fields then return nil end
    local out = {}
    for name, kind in pairs(fields) do
        local v = readSetting(resName, name, kind)
        if v == nil then v = false end
        out[name] = v
    end
    return out
end

-- Sets one (public, kept in settings.xml); returns ok, the value now in force (or why not).
function setSetting(resName, name, value)
    local fields = bound[resName]
    if not fields or not fields[name] then return false end
    local why = whyNot(getSettings(resName), name, fields[name], value)
    if why then return false, why end
    local ok = set("*" .. resName .. "." .. name, tostring(value))
    return ok, readSetting(resName, name, fields[name])
end

addEventHandler("onSettingChange", root, function(setting)
    local resName, name = setting:match("^[%*@#]?([^%.]+)%.(.+)$")
    local fields = resName and bound[resName]
    if not fields or not fields[name] then return end
    local res = getResourceFromName(resName)
    if res and getResourceState(res) == "running" then
        triggerEvent("onDimmskiiSettingChange", getResourceRootElement(res), name, readSetting(resName, name, fields[name]))
    end
end)

addEventHandler("onResourceStop", root, function(res) bound[getResourceName(res)] = nil end)

-- /gamesettings [resource] [name value]: the bound settings of our resources. Restricted: command.gamesettings.
addCommandHandler("gamesettings", function(source, _, target, name, value)
    local function reply(msg)
        if getElementType(source) == "console" then outputServerLog("[gamesettings] " .. msg) else outputChatBox(msg, source, 200, 200, 255) end
    end
    if not target then
        local names = {}
        for resName in pairs(bound) do names[#names + 1] = resName end
        table.sort(names)
        reply("With settings: " .. (#names > 0 and table.concat(names, ", ") or "none running"))
        return reply("Usage: /gamesettings <resource> [<name> <value>], or /gamesettings streaming: how near everything appears, and how many")
    end
    if target == "streaming" then
        local names = {}
        for resName in pairs(bound) do names[#names + 1] = resName end
        table.sort(names)
        for _, resName in ipairs(names) do
            local list, line = getSettings(resName), {}
            for _, k in ipairs(ordered(list)) do if streamingPart(k) then line[#line + 1] = k .. " = " .. tostring(list[k]) end end
            if #line > 0 then reply(resName:gsub("^dimmskii%-", "") .. ": " .. table.concat(line, ", ")) end
        end
        return
    end
    if not target:find("^dimmskii%-") then target = "dimmskii-" .. target end
    local list = getSettings(target)
    if not list then return reply(target .. " isn't running, or has no settings.") end
    if not name then
        local keys = ordered(list)
        for i, k in ipairs(keys) do keys[i] = k .. " = " .. tostring(list[k]) end
        return reply(target .. ": " .. table.concat(keys, ", "))
    end
    if list[name] == nil then return reply(("%s has no setting %s."):format(target, name)) end
    if not value then return reply(("%s %s = %s"):format(target, name, tostring(list[name]))) end
    local saved, now = setSetting(target, name, value)
    if not saved then return reply(("Couldn't set %s %s%s."):format(target, name, now and ": " .. now or "")) end
    reply(("%s %s = %s (saved)"):format(target, name, tostring(now)))
    local _, part = streamingPart(name)
    if part == "AppearMax" and now > 250 then reply("MTA only shows vehicles and peds within 250 m, so beyond that it costs but isn't seen.") end
end, true)

-- Console-only: every setting a resource binds can be read here, and one can be changed and put back.
addCommandHandler("settingstest", function(source)
    if getElementType(source) ~= "console" then return end
    local unread, n = {}, 0
    for resName, fields in pairs(bound) do
        for name, kind in pairs(fields) do
            n = n + 1
            if readSetting(resName, name, kind) == nil then unread[#unread + 1] = resName .. "." .. name end
        end
    end
    table.sort(unread)
    local changed = "nothing to change"
    local ok = #unread == 0 and n > 0
    if ok and bound["dimmskii-traffic"] then
        local before = readSetting("dimmskii-traffic", "density", "number")
        local _, now = setSetting("dimmskii-traffic", "density", 0.5)
        local _, back = setSetting("dimmskii-traffic", "density", before)
        ok = now == 0.5 and back == before
        changed = tostring(ok)
        -- Ones that contradict each other, or aren't numbers, are refused and nothing changes.
        local gone = readSetting("dimmskii-traffic", "carsRemove", "number")
        local refused = not setSetting("dimmskii-traffic", "carsRemove", 10) and not setSetting("dimmskii-traffic", "carsAppearMin", "near")
            and readSetting("dimmskii-traffic", "carsRemove", "number") == gone
        ok = ok and refused
        changed = changed .. "; nonsense refused: " .. tostring(refused)
    end
    outputServerLog(("[settingstest] %d settings; unreadable: %s; one changed and put back: %s"):format(n, #unread == 0 and "none" or table.concat(unread, ", "), changed))
    outputServerLog("[settingstest] " .. (ok and "PASS" or "FAIL"))
end)

-- Debug lines from clients (the client debugLog export), while their switch is on: 60 a minute each.
local debugCounts = {}
addEvent("dimmskii-core:debug", true)
addEventHandler("dimmskii-core:debug", root, function(name, topic, text)
    if type(name) ~= "string" or type(topic) ~= "string" or type(text) ~= "string" or not isDebugOn(name, topic) then return end
    local now = getTickCount()
    local c = debugCounts[client]
    if not c or now - c.since > 60000 then c = { n = 0, since = now } debugCounts[client] = c end
    c.n = c.n + 1
    if c.n > 60 then return end
    outputServerLog(("[debug %s:%s] %s: %s"):format(name, topic, (getPlayerName(client):gsub("#%x%x%x%x%x%x", "")), text:sub(1, 400)))
end)
addEventHandler("onPlayerQuit", root, function() debugCounts[source] = nil end)

-- Stuck peds (client.lua, topic dimmskii-core:stuck): what the client sees, then what the resources that
-- run the ped last told it (their describePed export).
local DESCRIBERS = { "dimmskii-peds", "dimmskii-services" }
addEvent("dimmskii-core:stuck", true)
addEventHandler("dimmskii-core:stuck", resourceRoot, function(ped, seen)
    if not isDebugOn("dimmskii-core", "stuck") or not isElement(ped) or getElementType(ped) ~= "ped" or type(seen) ~= "string" then return end
    local syncer = getElementSyncer(ped)
    local parts = { ("syncer %s"):format(isElement(syncer) and (getPlayerName(syncer):gsub("#%x%x%x%x%x%x", "")) or "none") }
    for _, name in ipairs(DESCRIBERS) do
        local res = getResourceFromName(name)
        if res and getResourceState(res) == "running" then
            local ok, text = pcall(call, res, "describePed", ped)
            if ok and type(text) == "string" then parts[#parts + 1] = name .. ": " .. text end
        end
    end
    local x, y, z = getElementPosition(ped)
    outputServerLog(("[debug dimmskii-core:stuck] ped %s model %d at %.1f, %.1f, %.1f int %d: %s | %s"):format(tostring(ped):sub(-8), getElementModel(ped),
        x, y, z, getElementInterior(ped), seen:sub(1, 300), table.concat(parts, "; ")))
end)

-- ACL requests (docs/setup.md): a resource of ours whose <aclrequest> hasn't been answered on this
-- server works without those rights (and says what it goes without). One line says how to allow them.
local function checkRequests(res)
    local name = getResourceName(res)
    if not name:find("^dimmskii%-") then return end
    local waiting = {}
    for _, r in ipairs(getResourceACLRequests(res) or {}) do
        if r.pending and not hasObjectPermissionTo(res, r.name, false) then waiting[#waiting + 1] = r.name end
    end
    if #waiting > 0 then
        -- dimmskii-lib reads everyone's data as they start: after it, everything restarts (docs/libraries.md).
        local after = name == "dimmskii-lib" and "restart the server" or ('"restart ' .. name .. '"')
        outputServerLog(("[dimmskii-core] %s asks for %s: type \"aclrequest allow %s all\" in this console, then %s"):format(
            name, table.concat(waiting, ", "), name, after))
    end
end

addEventHandler("onResourceStart", root, function(res)
    if res ~= resource then return checkRequests(res) end
    for _, r in ipairs(getResources()) do
        if getResourceState(r) == "running" or r == resource then checkRequests(r) end
    end
end)

-- Dormant resources (docs/setup.md): a resource whose essential data is missing stays running but
-- does nothing, says why once, and says so on its resource root (element data "dimmskii:dormant", synced:
-- its clients see it too). Restarted with its data, it's active again.
--   exports["dimmskii-core"]:setDormant(reason)   the resource calling goes dormant (false: active again)
--   exports["dimmskii-core"]:isActive(name)        running and not dormant (a dependency check)
--   exports["dimmskii-core"]:dormantReason(name)   why it's dormant, or false
local function rootOf(name)
    local res = getResourceFromName(name)
    return res and getResourceState(res) == "running" and getResourceRootElement(res) or nil
end

function setDormant(reason)
    if not sourceResource then return false end
    local name, rootEl = getResourceName(sourceResource), getResourceRootElement(sourceResource)
    reason = type(reason) == "string" and reason ~= "" and reason or nil
    if reason == getElementData(rootEl, "dimmskii:dormant") then return true end
    if reason then
        setElementData(rootEl, "dimmskii:dormant", reason)
        outputServerLog(("[dimmskii-core] %s is dormant: %s (it runs, doing nothing, until restarted with what it needs)"):format(name, reason))
    elseif getElementData(rootEl, "dimmskii:dormant") then
        removeElementData(rootEl, "dimmskii:dormant")
        outputServerLog(("[dimmskii-core] %s is active again"):format(name))
    end
    return true
end

function dormantReason(name)
    local rootEl = type(name) == "string" and rootOf(name)
    return rootEl and getElementData(rootEl, "dimmskii:dormant") or false
end

function isActive(name)
    local rootEl = type(name) == "string" and rootOf(name)
    return rootEl ~= nil and rootEl ~= false and not getElementData(rootEl, "dimmskii:dormant")
end

-- /status: every resource of ours, running, dormant (and why), stopped or failed to load.
-- Restricted: command.status (dimmskii-player grants it to Admin); works at the console.
addCommandHandler("status", function(source)
    local function reply(msg)
        if getElementType(source) == "console" then outputServerLog("[status] " .. msg) else outputChatBox(msg, source, 200, 200, 255) end
    end
    local list = {}
    for _, res in ipairs(getResources()) do
        local name = getResourceName(res)
        if name:find("^dimmskii%-") and not name:find("^dimmskii%-data%-") then list[#list + 1] = res end
    end
    table.sort(list, function(a, b) return getResourceName(a) < getResourceName(b) end)
    local tally = {}
    for _, res in ipairs(list) do
        local name, state = getResourceName(res), getResourceState(res)
        local why = state == "running" and dormantReason(name)
        local word = why and "dormant" or state
        tally[word] = (tally[word] or 0) + 1
        if word ~= "running" then
            local detail = why or (state == "failed to load" and getResourceLoadFailureReason(res)) or ""
            reply(("%s: %s%s"):format(name, word, detail ~= "" and (" (" .. detail .. ")") or ""))
        end
    end
    local parts = {}
    for word, n in pairs(tally) do parts[#parts + 1] = n .. " " .. word end
    table.sort(parts)
    reply(table.concat(parts, ", "))
end, true)

-- Cleaning up the dead (docs/setup.md): bodies stay until their resource removes them, and some never
-- do (a car destroyed with its dead inside left them hanging in the air). Restricted:
-- command.cleanpeds (dimmskii-player grants it to Admin); works at the console.
--   /cleanpeds          every dead ped
--   /cleanpeds <metres> the dead within that range of you
-- And on its own every autoCleanMinutes (settings, /gamesettings dimmskii-core; 0: off), the dead with no player
-- within autoCleanRange m, so nobody sees a body vanish.
local function cleanDead(keepNear, around, within)
    local players = getElementsByType("player")
    local removed = 0
    for _, ped in ipairs(getElementsByType("ped")) do
        if isPedDead(ped) then
            local x, y, z = getElementPosition(ped)
            local take = true
            if around then
                take = getDistanceBetweenPoints3D(x, y, z, around[1], around[2], around[3]) <= within
            elseif keepNear then
                for _, p in ipairs(players) do
                    if getElementDimension(p) == getElementDimension(ped) then
                        local px, py = getElementPosition(p)
                        if getDistanceBetweenPoints2D(x, y, px, py) <= keepNear then take = false break end
                    end
                end
            end
            if take then
                destroyElement(ped)
                removed = removed + 1
            end
        end
    end
    return removed
end

addCommandHandler("cleanpeds", function(source, _, range)
    local function reply(msg)
        if getElementType(source) == "console" then outputServerLog("[cleanpeds] " .. msg) else outputChatBox(msg, source, 200, 200, 255) end
    end
    range = tonumber(range)
    if range and getElementType(source) ~= "player" then return reply("A range is around you: from the console, /cleanpeds alone.") end
    local around = range and { getElementPosition(source) }
    reply(("Removed %d dead peds%s."):format(cleanDead(nil, around, range), range and (" within " .. range .. " m") or ""))
end, true)

local cleanSettings = { autoCleanMinutes = "number", autoCleanRange = "number" }
bound["dimmskii-core"] = cleanSettings -- listed and set by /gamesettings like everyone's
local autoTimer
local function scheduleClean()
    if isTimer(autoTimer) then killTimer(autoTimer) end
    local minutes = readSetting("dimmskii-core", "autoCleanMinutes", "number") or 30
    if minutes <= 0 then return end
    autoTimer = setTimer(function()
        local removed = cleanDead(readSetting("dimmskii-core", "autoCleanRange", "number") or 100)
        if removed > 0 then outputServerLog(("[dimmskii-core] cleaned up %d dead peds nobody was near"):format(removed)) end
    end, minutes * 60000, 0)
end
addEventHandler("onResourceStart", resourceRoot, scheduleClean)
addEventHandler("onDimmskiiSettingChange", resourceRoot, function(name)
    if cleanSettings[name] then scheduleClean() end
end)
