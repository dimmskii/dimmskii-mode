-- Map data (dimmskii-lib's map_data): the path graph, one map resource per area
-- ([data]/[paths]/dimmskii-data-paths-NN), read by the server from its files (paths_data.lua).
MapDatasets = MapDatasets or {} -- in the game; the converter (tools/convert) has dimmskii-lib's map_data
if not PathsData then dofile("dimmskii-paths/paths_data.lua") end -- the converter (plain Lua)
MapDatasets.paths = {
    resource = "dimmskii-data-paths-NN", file = "paths.map", definition = "dimmskii-paths", perArea = true,
    types = PathsData.schemas,
}
