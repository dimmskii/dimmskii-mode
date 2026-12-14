-- Map data (tools/lib/map_data.lua): hospital and police restart points, in dimmskii-data-player.
MapDatasets = MapDatasets or {} -- in the game; the converter (tools/convert) has dimmskii-lib's map_data
MapDatasets.restarts = {
    resource = "dimmskii-data-player", file = "player.map", definition = "dimmskii-player",
    types = {
        { element = "restart", friendly = "Restart point", position = true, rotation = "heading",
          fields = { { "kind", "string", "hospital", "hospital (wasted) or police (busted)" } },
          rep = '<marker type="cylinder" size="1.5" color="#FF404080" /><ped model="274" rotation="!rotation!" />' },
        exports["dimmskii-lib"]:spotSchema(),
    },
    toRecords = function(g)
        local list = {}
        for _, kind in ipairs({ "hospital", "police" }) do
            for _, r in ipairs(g.Restarts[kind]) do
                list[#list + 1] = { kind = kind, x = r.x, y = r.y, z = r.z, heading = r.heading }
            end
        end
        return { restart = list }
    end,
    fromRecords = function(t)
        local out = { hospital = {}, police = {} }
        for _, r in ipairs(t.restart) do
            table.insert(out[r.kind], { x = r.x, y = r.y, z = r.z, heading = r.heading })
        end
        return { Restarts = out, SpotRecords = t.spot or {} }
    end,
}

-- In the game (not the converter): the tables the code uses.
if getElementsByType then -- in the game (the converter loads this file too): dimmskii-lib reads the data
    local data = MapDatasets.restarts.fromRecords((exports["dimmskii-lib"]:loadMapData(MapDatasets.restarts.resource, MapDatasets.restarts.types, MapDatasets.restarts.clients)))
    Restarts = data.Restarts
    -- Positions config/player.lua takes from the map: At(id).
    -- (dimmskii-lib's spotAt / spotSet over this dataset's spot elements; see map_data.lua's At / Spots)
    local spots = MapDatasets.restarts.resource
    At = function(id, extras) return exports["dimmskii-lib"]:spotAt(spots, id, extras) end
    Spots = function(set) return exports["dimmskii-lib"]:spotSet(spots, set) end
end
