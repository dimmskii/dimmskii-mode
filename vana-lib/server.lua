-- vana-lib's server exports (docs/libraries.md): map data and the game's data files, read here for
-- every resource. Reading another resource's files takes general.ModifyOtherObjects, which only
-- vana-lib asks for (meta.xml). Callers name the files: their own data resources and data/ folders.

local function caller()
    return sourceResource and getResourceName(sourceResource) or "vana-lib"
end

local function warn(text)
    outputServerLog("[vana-lib] WARNING: " .. text)
end

-- Data resources only: vana-data-* map resources.
local function isDataResource(name)
    return type(name) == "string" and name:find("^vana%-data%-") ~= nil
end

-- Map data (the rest is in mapdata.lua) ---------------------------------------------------------

-- A map resource's elements read from its .map files, as their attributes (strings, as written):
-- { [element name] = { attributes, ... } }. False when it's missing.
function mapFileElements(resourceName)
    if not isDataResource(resourceName) or not canReadOthers() then return false end
    return MapData.readMapFiles(resourceName)
end

function recordFromAttributes(schema, attributes) return MapData.fromAttributes(schema, attributes) end
function recordToAttributes(schema, record) return MapData.toAttributes(schema, record) end

-- The game's data files -------------------------------------------------------------------------

-- A game file (a path like ":vana-population/data/peds.ide") parsed as `kind`:
--   "ide"       SAIde.parse(text, arg = wanted sections)       "rows"     SADat.rows(text)
--   "popcycle"  SADat.popcycle(text, arg = section names)        "zones"    SADat.zones(text)
--   "sections"  SADat.sections(text) (shopping.dat)              "text"     the file as a string
-- nil and why when the file is missing or unreadable (logged once per file).
local reported = {}
local PARSERS = {
    ide = function(text, arg) return SAIde.parse(text, arg) end,
    rows = function(text) return SADat.rows(text) end,
    popcycle = function(text, arg) return SADat.popcycle(text, arg) end,
    zones = function(text) return SADat.zones(text) end,
    sections = function(text) return SADat.sections(text) end,
    text = function(text) return text end,
}

function parseGameFile(path, kind, arg)
    local parse = PARSERS[kind]
    if type(path) ~= "string" or not parse then return nil, "bad arguments" end
    if not canReadOthers() then return nil, "not allowed" end
    local text = SA.readFile(path)
    if not text then
        if not reported[path] then
            reported[path] = true
            warn(("%s: %s is missing: copy it from your game (docs/setup.md, tools/setup_gamefiles.py)"):format(caller(), path))
        end
        return nil, "missing"
    end
    local ok, out = pcall(parse, text, arg)
    if not ok then
        warn(("%s: %s didn't parse: %s"):format(caller(), path, tostring(out)))
        return nil, "unreadable"
    end
    return out
end

-- .ide rows indexed: SAIde.index (fields by id and by name).
function indexIdeRows(rows)
    if type(rows) ~= "table" then return nil end
    return SAIde.index(rows)
end

function gameFileExists(path)
    return type(path) == "string" and fileExists(path)
end
