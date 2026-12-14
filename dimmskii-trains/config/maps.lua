-- Map data (dimmskii-lib's map_data): the railway tracks, in dimmskii-data-trains, read by the server from its
-- files. tracks.map is converted from the game's tracks*.dat by tools/convert/tracks_to_maps.lua;
-- crossings.map and platforms.map are worked out from it and the path graph by
-- tools/convert/track_places.lua (tracks_data.lua).
MapDatasets = MapDatasets or {} -- in the game; the converter (tools/convert) has dimmskii-lib's map_data
if not TracksData then dofile("dimmskii-trains/tracks_data.lua") end -- the converter (plain Lua)
local types = {}
for _, schema in ipairs(TracksData.schemas) do types[#types + 1] = schema end
for _, schema in ipairs(TracksData.placeSchemas) do types[#types + 1] = schema end
MapDatasets.trains = {
    resource = TracksData.resource, file = "tracks.map", definition = "dimmskii-trains",
    types = types,
    fromRecords = function(t) return { TrackNodes = t.tracknode, TrackCrossings = t.trackcrossing, PlatformSpots = t.platformspot } end,
}

-- In the game (not the converter): the tracks, built, and the places along them.
if getElementsByType then -- in the game (the converter loads this file too): dimmskii-lib reads the data
    local data = MapDatasets.trains.fromRecords((exports["dimmskii-lib"]:loadMapData(MapDatasets.trains.resource, MapDatasets.trains.types, MapDatasets.trains.clients)))
    local why
    Tracks, why = TracksData.build(data.TrackNodes)
    if not Tracks then outputServerLog("[dimmskii-trains] WARNING: the track data is broken: " .. tostring(why)) Tracks = {} end
    TrackCrossings, PlatformSpots = data.TrackCrossings or {}, data.PlatformSpots or {}
end
