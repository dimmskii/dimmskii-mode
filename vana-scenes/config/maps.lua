-- Map data (vana-lib's map_data): scenes, in vana-data-scenes, read by the server from its files.
-- A scene is a group of static NPCs and parked cars that's there whenever a player comes near
-- (vanilla's lowrider meet at the Unity Station car park, LOWR): a `scene` (its middle and how near is
-- near), its `sceneped`s (each standing at its spot playing its animations, or seated in one of the
-- scene's cars) and its `scenecar`s.
MapDatasets = MapDatasets or {} -- in the game; the converter (tools/convert) has vana-lib's map_data
MapDatasets.scenes = {
    resource = "vana-data-scenes", file = "scenes.map", definition = "vana-scenes",
    types = {
        { element = "scene", friendly = "Scene", position = true, interior = "interior", id = "id",
          fields = {
              { "radius", "number", 150, "it's there while a player is this near (m, 2D: vanilla's meet 150)" },
              { "enabled", "bool", true, "there at all (false: kept for later)" },
              { "note", "string", nil, "free-form note" },
          },
          rep = '<marker type="cylinder" size="3" color="#B0B0FF60" />' },
        { element = "sceneped", friendly = "Scene ped", position = true, rotation = "heading", interior = "interior", id = "id",
          fields = {
              { "scene", "ref", nil, "the scene it belongs to", "scene" },
              { "model", "int", 0, "ped model" },
              { "anims", "string", nil, "its animations at its spot, block/name, comma-separated: played in turn (none: stands)" },
              { "important", "bool", false, "killed, it gets back up after a while (else dead until nobody sees the scene)" },
              { "tough", "bool", false, "attacked, it fights back (else it flees), then goes back to its spot" },
              { "car", "ref", nil, "sits in this scene car instead of standing", "scenecar" },
              { "seat", "int", 0, "its seat in that car (0 the driver)" },
              { "note", "string", nil, "free-form note" },
          },
          rep = '<ped model="0" />' },
        { element = "scenecar", friendly = "Scene car", position = true, rotation = "heading", interior = "interior", id = "id",
          fields = {
              { "scene", "ref", nil, "the scene it belongs to", "scene" },
              { "model", "int", 400, "vehicle model" },
              { "colors", "ints", nil, "colours from the game's palette (primary, secondary)" },
              { "hydraulics", "bool", false, "fitted with hydraulics" },
              { "bounce", "int", 0, "its driver bounces it on the hydraulics: a new pattern every this many ms (0: never)" },
              { "note", "string", nil, "free-form note" },
          },
          rep = '<vehicle model="400" />' },
    },
    -- Scenes = { [id] = { id, x, y, z, interior, radius, enabled, note, peds = { ... }, cars = { ... } } }
    toRecords = function(g)
        local scenes, peds, cars = {}, {}, {}
        local ids = {}
        for id in pairs(g.Scenes) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local s = g.Scenes[id]
            scenes[#scenes + 1] = { id = id, x = s.x, y = s.y, z = s.z, interior = s.interior, radius = s.radius, enabled = s.enabled, note = s.note }
            for _, c in ipairs(s.cars) do
                cars[#cars + 1] = { id = c.id, scene = id, x = c.x, y = c.y, z = c.z, heading = c.heading, interior = s.interior,
                    model = c.model, colors = c.colors, hydraulics = c.hydraulics, bounce = c.bounce, note = c.note }
            end
            for _, p in ipairs(s.peds) do
                peds[#peds + 1] = { id = p.id, scene = id, x = p.x, y = p.y, z = p.z, heading = p.heading, interior = s.interior,
                    model = p.model, anims = p.anims, important = p.important, tough = p.tough, car = p.car, seat = p.seat, note = p.note }
            end
        end
        return { scene = scenes, sceneped = peds, scenecar = cars }
    end,
    fromRecords = function(t)
        local scenes = {}
        for _, r in ipairs(t.scene) do
            scenes[r.id] = { id = r.id, x = r.x, y = r.y, z = r.z, interior = r.interior, radius = r.radius, enabled = r.enabled, note = r.note,
                peds = {}, cars = {} }
        end
        for _, r in ipairs(t.scenecar) do
            local s = scenes[r.scene]
            if s then
                table.insert(s.cars, { id = r.id, x = r.x, y = r.y, z = r.z, heading = r.heading, model = r.model, colors = r.colors,
                    hydraulics = r.hydraulics, bounce = r.bounce, note = r.note })
            end
        end
        for _, r in ipairs(t.sceneped) do
            local s = scenes[r.scene]
            if s then
                table.insert(s.peds, { id = r.id, x = r.x, y = r.y, z = r.z, heading = r.heading, model = r.model, anims = r.anims,
                    important = r.important, tough = r.tough, car = r.car, seat = r.seat, note = r.note })
            end
        end
        return { Scenes = scenes }
    end,
}

-- In the game (not the converter): the tables the code uses.
if getElementsByType then -- in the game (the converter loads this file too): vana-lib reads the data
    local ds = MapDatasets.scenes
    Scenes = ds.fromRecords((exports["vana-lib"]:loadMapData(ds.resource, ds.types, ds.clients))).Scenes
end
