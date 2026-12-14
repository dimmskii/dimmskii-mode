-- The map: permanent points other resources publish (shops, schools, races ...), drawn as radar blips
-- on each client (client.lua), so per-player legends, filters and GPS can live here later.
-- A provider puts each point on its own resource root as element data (server-only), any time, in
-- any start order:
--   setElementData(resourceRoot, "dimmskii:map:" .. id, { category | tag, x, y, z, interior (0), label }, false)
--   removeElementData(resourceRoot, "dimmskii:map:" .. id)
-- Its points go when it stops; this resource picks them all up again when it (re)starts. Clients get
-- the whole set on join and changes as they happen. Ids are shared by everyone: prefix them.
local PREFIX = "dimmskii:map:"
local points = {} -- id -> point (with .owner)
local ready = {} -- players whose client has said hello

local function send(changes)
    local to = {}
    for player in pairs(ready) do to[#to + 1] = player end
    if #to > 0 then triggerClientEvent(to, "dimmskii-map:points", resourceRoot, changes) end
end

local function resolve(p)
    if p.category and MapCategories[p.category] then return p.category end
    if p.tag then
        for _, rule in ipairs(MapEntranceCategories) do
            if p.tag:match(rule[1]) then return rule[2] end
        end
    end
end

-- A point as given (false: gone) -> the change to send, or nil when it's no point of ours.
local function take(owner, id, p)
    if p == nil or p == false then
        if not points[id] then return nil end
        points[id] = nil
        return false
    end
    if type(p) ~= "table" or not tonumber(p.x) then return nil end
    local category = resolve(p)
    if not category then return nil end
    local point = { category = category, x = p.x, y = p.y, z = p.z or 0, interior = p.interior or 0, label = p.label, owner = owner }
    points[id] = point
    return point
end

local function ownerOf(element)
    for _, res in ipairs(getResources()) do
        if getResourceState(res) == "running" and getResourceRootElement(res) == element then return getResourceName(res) end
    end
end

addEventHandler("onElementDataChange", root, function(key, _, new)
    if type(key) ~= "string" or key:sub(1, #PREFIX) ~= PREFIX or client then return end
    local owner = ownerOf(source)
    if not owner then return end
    local id = key:sub(#PREFIX + 1)
    local change = take(owner, id, new)
    if change ~= nil then send({ [id] = change }) end
end)

-- Every running resource's points (this one starting late, or again).
local function collect()
    for _, res in ipairs(getResources()) do
        if getResourceState(res) == "running" then
            local rootOf = getResourceRootElement(res)
            for key, value in pairs(rootOf and getAllElementData(rootOf) or {}) do
                if type(key) == "string" and key:sub(1, #PREFIX) == PREFIX then take(getResourceName(res), key:sub(#PREFIX + 1), value) end
            end
        end
    end
end
addEventHandler("onResourceStart", resourceRoot, collect)

-- Every point now, its category resolved: id -> { category, x, y, z, interior, label, owner }
-- (dimmskii-player's warps name them: gas.1, gas.idlewood, gas).
function getPoints() return points end

addEvent("dimmskii-map:hello", true)
addEventHandler("dimmskii-map:hello", resourceRoot, function()
    ready[client] = true
    triggerClientEvent(client, "dimmskii-map:points", resourceRoot, points, true)
end)

addEventHandler("onPlayerQuit", root, function() ready[source] = nil end)

-- A provider stopping takes its points with it.
addEventHandler("onResourceStop", root, function(res)
    local name = getResourceName(res)
    local gone = {}
    for id, p in pairs(points) do
        if p.owner == name then points[id], gone[id] = nil, false end
    end
    if next(gone) then send(gone) end
end)

addCommandHandler("maptest", function(source)
    if getElementType(source) ~= "console" then return end
    local counts, total = {}, 0
    for _, p in pairs(points) do counts[p.category] = (counts[p.category] or 0) + 1 total = total + 1 end
    local list = {}
    for c, n in pairs(counts) do list[#list + 1] = c .. " " .. n end
    table.sort(list)
    outputServerLog(("[maptest] %d points: %s"):format(total, table.concat(list, ", ")))
    outputServerLog("[maptest] " .. (total > 0 and "PASS" or "FAIL"))
end)

-- GPS for the map (mapview_client.lua): a route from the player to the road nearest a spot on the map,
-- along the vehicle paths (dimmskii-paths' findRoute). One request a second per player.
local lastRoute = {}
addEvent("dimmskii-map:route", true)
addEventHandler("dimmskii-map:route", resourceRoot, function(tx, ty)
    if type(tx) ~= "number" or type(ty) ~= "number" or math.abs(tx) > 3000 or math.abs(ty) > 3000 then return end
    local now = getTickCount()
    if lastRoute[client] and now - lastRoute[client] < 1000 then return end
    lastRoute[client] = now
    local paths = getResourceFromName("dimmskii-paths")
    if not paths or getResourceState(paths) ~= "running" then return triggerClientEvent(client, "dimmskii-map:route", resourceRoot, false) end
    local x, y, z = getElementPosition(client)
    local ok, route, length = pcall(function() return exports["dimmskii-paths"]:findRoute(x, y, z, tx, ty) end)
    triggerClientEvent(client, "dimmskii-map:route", resourceRoot, ok and route or false, ok and route and length or nil)
end)
addEventHandler("onPlayerQuit", root, function() lastRoute[source] = nil end)
