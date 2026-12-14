-- dimmskii-lib's server exports (docs/libraries.md): map data and the game's data files, read here for
-- every resource. Reading another resource's files takes general.ModifyOtherObjects, which only
-- dimmskii-lib asks for (meta.xml). Callers name the data resource, or the
-- retail file.

local function caller()
    return sourceResource and getResourceName(sourceResource) or "dimmskii-lib"
end

local function warn(text)
    outputServerLog("[dimmskii-lib] WARNING: " .. text)
end

-- Data resources only: dimmskii-data-* map resources.
local function isDataResource(name)
    return type(name) == "string" and name:find("^dimmskii%-data%-") ~= nil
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

-- The game's own files are all in dimmskii-retaildata/data (copied at setup: docs/setup.md), so a name is
-- enough: "peds.ide".
local RETAIL = ":dimmskii-retaildata/data/"

-- A retail file parsed as `kind`:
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

function parseGameFile(name, kind, arg)
    local parse = PARSERS[kind]
    if type(name) ~= "string" or not parse then return nil, "bad arguments" end
    if not canReadOthers() then return nil, "not allowed" end
    local text = SA.readFile(RETAIL .. name)
    if not text then
        if not reported[name] then
            reported[name] = true
            warn(("%s: dimmskii-retaildata has no %s: run tools/setup_gamefiles.py (docs/setup.md, step 3)"):format(caller(), name))
        end
        return nil, "missing"
    end
    local ok, out = pcall(parse, text, arg)
    if not ok then
        warn(("%s: %s didn't parse: %s"):format(caller(), name, tostring(out)))
        return nil, "unreadable"
    end
    return out
end

-- .ide rows indexed: SAIde.index (fields by id and by name).
function indexIdeRows(rows)
    if type(rows) ~= "table" then return nil end
    return SAIde.index(rows)
end

function gameFileExists(name)
    return type(name) == "string" and canReadOthers() and fileExists(RETAIL .. name)
end
