-- dimmskii-lib's map data exports, both sides (docs/libraries.md, lib/map_data.lua for the format). The
-- server reads a dataset from its data resource's .map files, or from the running map resource when
-- clients read it too; clients read the running map resource.
--   exports["dimmskii-lib"]:loadMapData(dataResource, types [, running [, quiet]])
--       -> { [element] = { record, ... } } for each schema in `types` (data only), and true; when the
--          data resource is missing (or not running, for `running`): empty lists and false, logged
--   exports["dimmskii-lib"]:followRecords(records, firstId)   records of a linked path, in order
--   exports["dimmskii-lib"]:spotSchema()                       the `spot` element schema
--   exports["dimmskii-lib"]:spotAt(dataResource, id [, extras]) / spotSet(dataResource, set)
--       the At / Spots of map_data.lua over the data resource's spots (read with its dataset, or here
--       on first use). A missing spot is logged and comes back empty (or as `extras`, unfilled), so a
--       moved or deleted spot doesn't stop the caller's config from loading.

local function caller()
    return sourceResource and getResourceName(sourceResource) or "dimmskii-lib"
end

local function warn(text)
    if localPlayer then outputDebugString("[dimmskii-lib] " .. text, 2)
    else outputServerLog("[dimmskii-lib] WARNING: " .. text) end
end

-- Reading other resources' files (the server's .map files, game files) takes general.ModifyOtherObjects:
-- without it (dimmskii-lib's <aclrequest> not answered yet) nothing is read, and it's said once.
local deniedSaid = false
function canReadOthers()
    if localPlayer or hasObjectPermissionTo(resource, "general.ModifyOtherObjects", false) then return true end
    if not deniedSaid then
        deniedSaid = true
        warn('not allowed to read the data and game files yet, so every resource goes without them: type "aclrequest allow dimmskii-lib all" in this console, then restart the server (the resources using dimmskii-lib read their data as they start)')
    end
    return false
end

local spotCache = {} -- data resource -> { at, spots }

local function cacheSpots(resourceName, records)
    local at, spots = MapData.spotFunctions(records or {})
    spotCache[resourceName] = { at = at, spots = spots }
    return spotCache[resourceName]
end

local reported = {}
-- quiet: the caller says what's missing itself (dimmskii-paths' 64 areas: one line, not 64).
function loadMapData(resourceName, types, running, quiet)
    if type(resourceName) ~= "string" or type(types) ~= "table" then return {}, false end
    running = localPlayer ~= nil or running == true
    local byType = (running or canReadOthers()) and MapData.loadRecords(resourceName, types, running)
    if not byType then
        if not quiet and not reported[resourceName] and (running or canReadOthers()) then
            reported[resourceName] = true
            warn(("%s: no data from %s (%s; see docs/setup.md): going without it"):format(caller(), resourceName,
                running and "not running" or "missing"))
        end
        byType = {}
        for _, schema in ipairs(types) do byType[schema.element] = {} end
        return byType, false
    end
    reported[resourceName] = nil
    if byType.spot then cacheSpots(resourceName, byType.spot) end
    return byType, true
end

function followRecords(records, firstId)
    if type(records) ~= "table" then return {} end
    return MapData.follow(records, firstId)
end

function spotSchema() return MapData.spotSchema end

local function spotsOf(resourceName)
    if spotCache[resourceName] then return spotCache[resourceName] end
    local byType = type(resourceName) == "string" and (localPlayer or canReadOthers())
        and MapData.loadRecords(resourceName, { MapData.spotSchema }, localPlayer ~= nil)
    return cacheSpots(resourceName, byType and byType.spot)
end

function spotAt(resourceName, id, extras)
    local ok, out = pcall(spotsOf(resourceName).at, id, extras)
    if ok then return out end
    if not localPlayer and not canReadOthers() then return type(extras) == "table" and extras or {} end
    warn(("%s: no spot %s in %s"):format(caller(), tostring(id), tostring(resourceName)))
    return type(extras) == "table" and extras or {}
end

function spotSet(resourceName, set)
    local ok, out = pcall(spotsOf(resourceName).spots, set)
    if ok then return out end
    if not localPlayer and not canReadOthers() then return {} end
    warn(("%s: no spots in set %s in %s"):format(caller(), tostring(set), tostring(resourceName)))
    return {}
end

-- A data resource (re)started, perhaps edited: its spots are read again on next use.
addEventHandler(localPlayer and "onClientResourceStart" or "onResourceStart", root, function(res)
    spotCache[getResourceName(res)] = nil
end)
