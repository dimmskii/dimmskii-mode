-- A car's colours besides its paint: headlights, tail lights and wheels, kept with the car like the
-- rest of it. The headlights' is the game's own (setVehicleHeadLightColor, synced: beam, glow and the
-- light on the road); the other two are element data `dimmskii:look` ({ tail = { r, g, b }, wheel = ... }),
-- drawn by clients (look_client.lua). A colour that isn't there is the standard one.

local function colour(c)
    if type(c) ~= "table" then return nil end
    local out = {}
    for i = 1, 3 do
        local v = tonumber(c[i])
        if not v then return nil end
        out[i] = math.max(0, math.min(255, math.floor(v)))
    end
    return out
end

function getLook(vehicle)
    local data = isElement(vehicle) and getElementData(vehicle, "dimmskii:look")
    local look = type(data) == "table" and { tail = colour(data.tail), wheel = colour(data.wheel) } or {}
    local r, g, b = getVehicleHeadLightColor(vehicle)
    if r and not (r == 255 and g == 255 and b == 255) then look.head = { r, g, b } end
    return look
end

-- The whole look at once (the garages' try-on and restore, rebuilding a kept car).
function setLook(vehicle, look)
    if not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" then return false end
    look = type(look) == "table" and look or {}
    local head, tail, wheel = colour(look.head) or { 255, 255, 255 }, colour(look.tail), colour(look.wheel)
    setVehicleHeadLightColor(vehicle, head[1], head[2], head[3])
    if tail or wheel then
        setElementData(vehicle, "dimmskii:look", { tail = tail, wheel = wheel })
    elseif getElementData(vehicle, "dimmskii:look") then
        removeElementData(vehicle, "dimmskii:look")
    end
    return true
end

-- The lights' colours, for the mod garages' grid: { { r, g, b }, ... }.
function getLightColours() return VehicleConfig.lightColours end

-- Ambient cars (tuneRandomly): now and then one with lights of another colour (config `tuning.lights`).
function randomLights(vehicle, chance)
    local L = VehicleConfig.tuning.lights
    if getVehicleType(vehicle) ~= "Automobile" or math.random() >= (chance or L.chance) then return false end
    local model = getElementModel(vehicle)
    local cars = getResourceFromName("dimmskii-cars")
    if cars and getResourceState(cars) == "running" then
        local ok, parent = pcall(function() return exports["dimmskii-cars"]:getParent(model) end)
        model = ok and parent or model
    end
    if L.never[model] then return false end
    local colours = VehicleConfig.lightColours
    local look = getLook(vehicle)
    local c, roll = colours[math.random(#colours)], math.random()
    if roll < L.both then look.head, look.tail = c, c
    elseif roll < L.both + L.headOnly then look.head = c
    else look.tail = c end
    return setLook(vehicle, look)
end
