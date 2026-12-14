-- Map data (dimmskii-lib's map_data): the speakers music zones are heard from, in dimmskii-data-radio. Placed
-- by hand in the Map Editor (no seed).
MapDatasets = MapDatasets or {} -- in the game; the converter (tools/convert) has dimmskii-lib's map_data
MapDatasets.radio = {
    resource = "dimmskii-data-radio", file = "radio.map", definition = "dimmskii-radio",
    types = {
        { element = "speaker", friendly = "Speaker (plays a station)", position = true, interior = "interior",
          fields = {
              { "station", "int", 101, "the station it plays (an id in dimmskii-radio's config/radio.lua)" },
              { "range", "number", 30, "heard this far away (m)" },
              { "volume", "number", 1, "0 to 1" },
              { "note", "string", nil, "free-form note" },
          },
          rep = '<marker type="corona" size="1" color="#FF40C080" />' },
    },
    toRecords = function(g) return { speaker = g.Speakers } end,
    fromRecords = function(t) return { Speakers = t.speaker } end,
}

-- In the game (not the converter): the tables the code uses.
if getElementsByType then -- in the game (the converter loads this file too): dimmskii-lib reads the data
    Speakers = MapDatasets.radio.fromRecords((exports["dimmskii-lib"]:loadMapData(MapDatasets.radio.resource, MapDatasets.radio.types, MapDatasets.radio.clients))).Speakers
end
