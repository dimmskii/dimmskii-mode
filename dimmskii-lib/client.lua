-- dimmskii-lib's client exports (docs/libraries.md): the game's texture dictionaries as dx textures
-- (map data: mapdata.lua).

-- Textures -----------------------------------------------------------------------------------------

local owned = {} -- resource -> { texture, ... }: freed when that resource stops

-- A texture dictionary (a .txd any resource serves, e.g. ":dimmskii-retaildata/data/hud.txd") as dx
-- textures: { [lowercase name] = texture }; nil when it's missing or not one. The textures are made
-- here and live until the resource asking stops.
function loadTxd(path)
    if type(path) ~= "string" then return nil end
    local textures = SATxd.parse(SA.readFile(path))
    if not textures then return nil end
    local who = sourceResource or getThisResource()
    owned[who] = owned[who] or {}
    local out = {}
    for name, tex in pairs(textures) do
        local t = tex.dds and dxCreateTexture(tex.dds)
        if t then
            out[name] = t
            table.insert(owned[who], t)
        end
    end
    return out
end

-- One of the game's own TXDs in dimmskii-retaildata (copied at setup): "hud.txd", "LD_BEAT.txd",
-- "radar/radar00.txd" ... As loadTxd; nil while dimmskii-retaildata isn't running here (not started yet on
-- this client: ask again later), false when it doesn't have that file (it won't come: go without).
function loadGameTxd(file)
    local res = getResourceFromName("dimmskii-retaildata")
    if type(file) ~= "string" or not res or getResourceState(res) ~= "running" then return nil end
    return loadTxd(":dimmskii-retaildata/data/" .. file) or false -- owned by the resource asking (sourceResource)
end

addEventHandler("onClientResourceStop", root, function(res)
    for _, t in ipairs(owned[res] or {}) do
        if isElement(t) then destroyElement(t) end
    end
    owned[res] = nil
end)
