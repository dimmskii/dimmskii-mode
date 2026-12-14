-- Map data (dimmskii-lib's map_data): scenes, in dimmskii-data-scenes, read by the server from its files.
-- A scene is a group of static NPCs and parked cars that's there whenever a player comes near
-- (vanilla's lowrider meet at the Unity Station car park, LOWR): a `scene` (its middle and how near is
-- near), its `sceneped`s (each standing at its spot playing its animations, or seated in one of the
-- scene's cars, or going round its `scenestop`s, as a bartender does), its `scenecar`s and its `sceneprop`s (objects,
-- effects and music, as the beach party's campfires).
MapDatasets = MapDatasets or {} -- in the game; the converter (tools/convert) has dimmskii-lib's map_data
MapDatasets.scenes = {
    resource = "dimmskii-data-scenes", file = "scenes.map", definition = "dimmskii-scenes",
    types = {
        { element = "scene", friendly = "Scene", position = true, interior = "interior", id = "id",
          fields = {
              { "radius", "number", 150, "it's there while a player is this near (m, 2D: vanilla's meet 150)" },
              { "startHour", "int", nil, "there only from this game hour (vanilla's beach party lights its fires at 22) ..." },
              { "endHour", "int", nil, "... until this one, across midnight too (none: always); it goes once nobody's looking" },
              { "gunfire", "int", nil, "a player's shot, or gun aimed at one of them, this near its middle sets them off (m, 2D; none: only a hit does)" },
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
              { "animMs", "int", nil, "each of its animations plays this long (ms; none: a random 15-30 s)" },
              { "tough", "bool", false, "attacked, it fights back (else it flees), then goes back to its spot" },
              { "weapon", "int", nil, "a gun it carries put away and draws to fight (MTA's weapon id)" },
              { "panic", "string", nil, "handsup: attacked, it stands with its hands up instead of fleeing (vanilla's bar staff)" },
              { "car", "ref", nil, "sits in this scene car instead of standing", "scenecar" },
              { "seat", "int", 0, "its seat in that car (0 the driver)" },
              { "note", "string", nil, "free-form note" },
          },
          rep = '<ped model="0" />' },
        { element = "scenestop", friendly = "Scene ped's stop", position = true, rotation = "heading", interior = "interior", id = "id",
          fields = {
              { "ped", "ref", nil, "the scene ped that goes round its stops instead of standing at its spot", "sceneped" },
              { "index", "int", 1, "the stop's place in its round (1, 2, 3 ... and back to 1)" },
              { "anims", "string", nil, "what it does there, block/name, comma-separated: each once, the last over and over" },
              { "ms", "int", 10000, "how long it stays, once there" },
              { "note", "string", nil, "free-form note" },
          },
          rep = '<marker type="cylinder" size="0.6" color="#80FF8060" />' },
        { element = "scenecar", friendly = "Scene car", position = true, rotation = "heading", interior = "interior", id = "id",
          fields = {
              { "scene", "ref", nil, "the scene it belongs to", "scene" },
              { "model", "int", 400, "vehicle model" },
              { "colors", "ints", nil, "colours from the game's palette (primary, secondary)" },
              { "hydraulics", "bool", false, "fitted with hydraulics" },
              { "upgrades", "ints", nil, "upgrades fitted (MTA's ids: 1025 offroad wheels)" },
              { "variant", "ints", nil, "which of the model's extras it has, as setVehicleVariant (none: random)" },
              { "doors", "ints", nil, "doors standing open (2 front left, 3 front right, 4 rear left, 5 rear right)" },
              { "bounce", "int", 0, "its driver bounces it on the hydraulics: a new pattern every this many ms (0: never)" },
              { "note", "string", nil, "free-form note" },
          },
          rep = '<vehicle model="400" />' },
        { element = "sceneprop", friendly = "Scene prop", position = true, rotation = "heading", interior = "interior", id = "id",
          fields = {
              { "scene", "ref", nil, "the scene it belongs to", "scene" },
              { "model", "int", nil, "object model (none: only its effect or sound)" },
              { "scale", "number", 1, "the object's size" },
              { "effect", "string", nil, "one of the game's effects, burning on here (fire ...)" },
              { "track", "int", nil, "one of the game's audio tracks, playing on here until there's trouble (its track ID: 140 the beach party's)" },
              { "range", "number", 90, "how far that track is heard (m)" },
              { "note", "string", nil, "free-form note" },
          },
          rep = '<marker type="cylinder" size="0.6" color="#FF800060" />' },
    },
    -- Scenes = { [id] = { id, x, y, z, interior, radius, enabled, note, peds = { ... }, cars = { ... }, props = { ... } or nil } };
    -- a ped with a round has stops = { { x, y, z, heading, anims, ms }, ... }
    toRecords = function(g)
        local scenes, peds, cars, stops, props = {}, {}, {}, {}, {}
        local ids = {}
        for id in pairs(g.Scenes) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local s = g.Scenes[id]
            scenes[#scenes + 1] = { id = id, x = s.x, y = s.y, z = s.z, interior = s.interior, radius = s.radius,
                startHour = s.startHour, endHour = s.endHour, gunfire = s.gunfire, enabled = s.enabled, note = s.note }
            for _, c in ipairs(s.cars) do
                cars[#cars + 1] = { id = c.id, scene = id, x = c.x, y = c.y, z = c.z, heading = c.heading, interior = s.interior,
                    model = c.model, colors = c.colors, hydraulics = c.hydraulics, upgrades = c.upgrades, variant = c.variant, doors = c.doors,
                    bounce = c.bounce, note = c.note }
            end
            for _, p in ipairs(s.peds) do
                peds[#peds + 1] = { id = p.id, scene = id, x = p.x, y = p.y, z = p.z, heading = p.heading, interior = s.interior,
                    model = p.model, anims = p.anims, animMs = p.animMs, important = p.important, tough = p.tough,
                    weapon = p.weapon, panic = p.panic,
                    car = p.car, seat = p.seat, note = p.note }
                for i, st in ipairs(p.stops or {}) do
                    stops[#stops + 1] = { id = p.id .. ".stop." .. i, ped = p.id, index = i, x = st.x, y = st.y, z = st.z, heading = st.heading,
                        interior = s.interior, anims = st.anims, ms = st.ms, note = st.note }
                end
            end
            for _, r in ipairs(s.props or {}) do
                props[#props + 1] = { id = r.id, scene = id, x = r.x, y = r.y, z = r.z, heading = r.heading, interior = s.interior,
                    model = r.model, scale = r.scale, effect = r.effect, track = r.track, range = r.range, note = r.note }
            end
        end
        return { scene = scenes, sceneped = peds, scenestop = stops, scenecar = cars, sceneprop = props }
    end,
    fromRecords = function(t)
        local scenes, stopsOf = {}, {}
        for _, r in ipairs(t.scenestop or {}) do
            if r.ped then
                stopsOf[r.ped] = stopsOf[r.ped] or {}
                table.insert(stopsOf[r.ped], r)
            end
        end
        for ped, list in pairs(stopsOf) do
            table.sort(list, function(a, b) return (a.index or 0) < (b.index or 0) end)
            local stops = {}
            for i, r in ipairs(list) do
                stops[i] = { x = r.x, y = r.y, z = r.z, heading = r.heading, anims = r.anims, ms = r.ms, note = r.note }
            end
            stopsOf[ped] = stops
        end
        for _, r in ipairs(t.scene) do
            scenes[r.id] = { id = r.id, x = r.x, y = r.y, z = r.z, interior = r.interior, radius = r.radius,
                startHour = r.startHour, endHour = r.endHour, gunfire = r.gunfire, enabled = r.enabled, note = r.note,
                peds = {}, cars = {} }
        end
        for _, r in ipairs(t.scenecar) do
            local s = scenes[r.scene]
            if s then
                table.insert(s.cars, { id = r.id, x = r.x, y = r.y, z = r.z, heading = r.heading, model = r.model, colors = r.colors,
                    hydraulics = r.hydraulics, upgrades = r.upgrades, variant = r.variant, doors = r.doors, bounce = r.bounce, note = r.note })
            end
        end
        for _, r in ipairs(t.sceneped) do
            local s = scenes[r.scene]
            if s then
                table.insert(s.peds, { id = r.id, x = r.x, y = r.y, z = r.z, heading = r.heading, model = r.model, anims = r.anims,
                    animMs = r.animMs, important = r.important, tough = r.tough, weapon = r.weapon, panic = r.panic, car = r.car, seat = r.seat, note = r.note,
                    stops = stopsOf[r.id] })
            end
        end
        for _, r in ipairs(t.sceneprop or {}) do
            local s = scenes[r.scene]
            if s then
                s.props = s.props or {}
                table.insert(s.props, { id = r.id, x = r.x, y = r.y, z = r.z, heading = r.heading, model = r.model, scale = r.scale,
                    effect = r.effect, track = r.track, range = r.range, note = r.note })
            end
        end
        return { Scenes = scenes }
    end,
}

-- In the game (not the converter): the tables the code uses.
if getElementsByType then -- in the game (the converter loads this file too): dimmskii-lib reads the data
    local ds = MapDatasets.scenes
    Scenes = ds.fromRecords((exports["dimmskii-lib"]:loadMapData(ds.resource, ds.types, ds.clients))).Scenes
end
