-- Map data (dimmskii-lib's map_data): the places pedestrians sit or lie down at, in dimmskii-data-peds,
-- read by the server from its files (rest.lua).
MapDatasets = MapDatasets or {} -- in the game; the converter (tools/convert) has dimmskii-lib's map_data
MapDatasets.rest = {
    resource = "dimmskii-data-peds", file = "rest.map", definition = "dimmskii-peds",
    types = {
        { element = "restspot", friendly = "Resting place", position = true, rotation = "heading",
          fields = {
              { "kind", "string", "seat", "seat (a bench or lounger), step, towel (one is laid down on the sand) or grass" },
              { "pitch", "number", 0, "a towel's slope along it (degrees)" },
              { "roll", "number", 0, "and across it" },
              { "enabled", "bool", true, "used at all" },
          },
          rep = '<ped model="0" />' },
    },
    -- RestSpots = { { kind, x, y, z, heading, pitch, roll, enabled }, ... }: a seat's is where its user's feet are, facing away from it
    toRecords = function(g)
        local list = {}
        for _, s in ipairs(g.RestSpots) do
            list[#list + 1] = { kind = s.kind, x = s.x, y = s.y, z = s.z, heading = s.heading, pitch = s.pitch, roll = s.roll, enabled = s.enabled }
        end
        return { restspot = list }
    end,
    fromRecords = function(t)
        local list = {}
        for _, r in ipairs(t.restspot) do
            list[#list + 1] = { kind = r.kind, x = r.x, y = r.y, z = r.z, heading = r.heading, pitch = r.pitch, roll = r.roll, enabled = r.enabled }
        end
        return { RestSpots = list }
    end,
}

-- In the game (not the converter): the tables the code uses.
if getElementsByType then -- in the game (the converter loads this file too): dimmskii-lib reads the data
    local ds = MapDatasets.rest
    RestSpots = ds.fromRecords((exports["dimmskii-lib"]:loadMapData(ds.resource, ds.types, ds.clients))).RestSpots
end
