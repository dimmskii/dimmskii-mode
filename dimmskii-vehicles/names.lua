-- Vehicle names as the player reads them (docs/vehicles.md): the game shows its own name of the model
-- it builds a car from, so an added model (dimmskii-cars) would say its vanilla parent's ("Admiral").
-- Ours: every model's name worked out here, as vanilla does it for vanilla models (vehicles.ide's game
-- name looked up in american.gxt) and from dimmskii-cars for added ones (its label's game text, else its
-- `display`), and published on this resource's root as "dimmskii:vehicleNames" (model -> name) for the
-- vehicle name text (name_client.lua) and anything else that names a car.
local names = {}

local function text(key)
    return type(key) == "string" and key ~= "" and exports["dimmskii-text"]:plainText(key) or nil
end

local function build()
    names = {}
    local parsed = exports["dimmskii-lib"]:parseGameFile("vehicles.ide", "ide", { "cars" })
    for _, f in ipairs(parsed and parsed.cars or {}) do
        local id = tonumber(f[1])
        -- 1 id, 2 model, 3 txd, 4 type, 5 handling, 6 game name (a GXT key)
        if id then names[id] = text(f[6]) end
    end
    local cars = getResourceFromName("dimmskii-cars")
    if cars and getResourceState(cars) == "running" then
        for _, v in ipairs(exports["dimmskii-cars"]:getAddedVehicles() or {}) do
            names[v.model] = text(v.label) or v.display or v.label or names[v.parent]
        end
    end
    -- Anything still unnamed: MTA's own English name.
    for model = 400, 611 do names[model] = names[model] or getVehicleNameFromModel(model) end
    setElementData(resourceRoot, "dimmskii:vehicleNames", names)
end

-- The name of a model (or a vehicle's), as the player reads it.
function getVehicleDisplayName(vehicleOrModel)
    local model = isElement(vehicleOrModel) and getElementModel(vehicleOrModel) or tonumber(vehicleOrModel)
    return model and (names[model] or getVehicleNameFromModel(model)) or false
end

addEventHandler("onResourceStart", resourceRoot, build)
-- dimmskii-cars (re)started: its models have new IDs. dimmskii-text (re)started: the game text is back.
addEventHandler("onResourceStart", root, function(res)
    local name = getResourceName(res)
    if name == "dimmskii-cars" or name == "dimmskii-text" then build() end
end)

-- Console-only: vanilla models named as the game names them, added ones by their own name.
addCommandHandler("nametest", function(source)
    if getElementType(source) ~= "console" then return end
    local lines, ok = {}, true
    for _, model in ipairs({ 400, 445, 411, 596 }) do lines[#lines + 1] = model .. " " .. tostring(names[model]) end
    ok = ok and names[400] == "Landstalker" and names[445] == "Admiral"
    local cars = getResourceFromName("dimmskii-cars")
    local added = cars and getResourceState(cars) == "running" and exports["dimmskii-cars"]:getAddedVehicles() or {}
    local parentNamed = 0
    for _, v in ipairs(added) do
        if names[v.model] == names[v.parent] and v.display and v.display ~= names[v.parent] then parentNamed = parentNamed + 1 end
    end
    if added[1] then lines[#lines + 1] = added[1].model .. " " .. tostring(names[added[1].model]) .. " (on " .. added[1].parent .. ")" end
    ok = ok and parentNamed == 0
    outputServerLog(("[nametest] %s; %d added models, %d named as their parent: %s"):format(table.concat(lines, ", "), #added, parentNamed,
        ok and "PASS" or "FAIL"))
end)
