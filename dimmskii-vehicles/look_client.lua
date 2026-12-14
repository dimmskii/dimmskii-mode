-- Draws a car's light and wheel colours (look.lua). The glass and the wheels are the car's own textures
-- through a shader, only on cars that have a colour. The game's tail light glow is always red, so on a
-- car with other tail lights its light points are moved far behind it (its glow only shows from behind
-- the light) and ours shine in their place.
local UNLIT, LIT = "vehiclelights128", "vehiclelightson128"
local FAR = 500     -- how far back the game's own tail lights go
local GLOW = { on = 0.3, braking = 0.45, size = 0.25, alpha = 128 } -- after CVehicle::DoTailLightEffect
local WHEELS = 12   -- the upgrade slot
local looks = {}    -- vehicle -> { sign, shaders = { ... }, glows = { { marker, lamp, at } } }

-- Textures of a model that are its wheel's: an upgrade wheel's own ones, a car's by name ("admiral92wheel64").
-- The shared ones (vehiclegeneric256...) are on the body too, so a wheel made only of those can't be coloured.
local function wheelTextures(model, upgrade)
    local out = {}
    for _, name in ipairs(engineGetModelTextureNames(tostring(model)) or {}) do
        local n = name:lower()
        if not n:find("^vehicle") and (upgrade or n:find("wheel", 1, true)) then out[#out + 1] = name end
    end
    return out
end

-- The textures of the wheels it has now (none: they can't be coloured).
local function fittedWheels(vehicle)
    local id = getVehicleUpgradeOnSlot(vehicle, WHEELS)
    if id and id ~= 0 then return wheelTextures(id, true) end
    return wheelTextures(getElementModel(vehicle))
end

-- For the mod garages: whether the wheels it has now take a colour.
function canColourWheels(vehicle)
    return isElement(vehicle) and #fittedWheels(vehicle) > 0
end

local function drop(vehicle)
    local l = looks[vehicle]
    if not l then return end
    looks[vehicle] = nil
    for _, shader in ipairs(l.shaders) do if isElement(shader) then destroyElement(shader) end end
    for _, glow in ipairs(l.glows) do if isElement(glow.marker) then destroyElement(glow.marker) end end
    if #l.glows > 0 and isElement(vehicle) then resetVehicleDummyPositions(vehicle) end
end

local function glowsOf(vehicle, colour)
    local glows = {}
    resetVehicleDummyPositions(vehicle)
    for _, dummy in ipairs({ "light_rear_main", "light_rear_second" }) do
        local x, y, z = getVehicleDummyPosition(vehicle, dummy)
        if x and not (x == 0 and y == 0 and z == 0) then
            for _, side in ipairs(math.abs(x) < 0.05 and { 1 } or { 1, -1 }) do
                local marker = createMarker(0, 0, 0, "corona", GLOW.size, colour[1], colour[2], colour[3], 0)
                if marker then
                    attachElements(marker, vehicle, x * side, y, z)
                    -- The game's lamps: 2 rear right, 3 rear left.
                    glows[#glows + 1] = { marker = marker, lamp = x * side >= 0 and 2 or 3, at = { x * side, y, z } }
                end
            end
            setVehicleDummyPosition(vehicle, dummy, x, y - FAR, z)
        end
    end
    return glows
end

local function shade(l, file, vehicle, textures, values)
    local shader = dxCreateShader(file, 0, 0, false, "vehicle")
    if not shader then return end
    l.shaders[#l.shaders + 1] = shader
    for name, c in pairs(values) do
        if type(c) == "table" then dxSetShaderValue(shader, name, c[1] / 255, c[2] / 255, c[3] / 255) else dxSetShaderValue(shader, name, c) end
    end
    for _, name in ipairs(textures) do engineApplyShaderToWorldTexture(shader, name, vehicle) end
end

local function headOf(vehicle)
    local r, g, b = getVehicleHeadLightColor(vehicle)
    return r and not (r == 255 and g == 255 and b == 255) and { r, g, b } or nil
end

-- What its colours are drawn from, as text: when this changes, it's dressed again. (Headlights and
-- upgrades change without an event here.)
local function signOf(vehicle)
    local data = getElementData(vehicle, "dimmskii:look")
    local head = headOf(vehicle)
    if not data and not head then return nil end
    return toJSON({ data or false, head or false, getElementModel(vehicle), getVehicleUpgradeOnSlot(vehicle, WHEELS) or 0 })
end

local function dress(vehicle, sign)
    drop(vehicle)
    if not sign then return end
    local data = getElementData(vehicle, "dimmskii:look")
    local look = type(data) == "table" and data or {}
    local tail, wheel, head = look.tail, look.wheel, headOf(vehicle)
    local l = { sign = sign, shaders = {}, glows = {}, tail = tail }
    looks[vehicle] = l
    if tail then
        shade(l, "lights.fx", vehicle, { UNLIT }, { gTail = tail, gTailOn = 1 })
        l.glows = glowsOf(vehicle, tail)
    end
    if tail or head then
        shade(l, "lights.fx", vehicle, { LIT }, { gTail = tail or { 255, 0, 0 }, gTailOn = tail and 1 or 0,
            gHead = head or { 255, 255, 255 }, gHeadOn = head and 1 or 0 })
    end
    if wheel then shade(l, "wheels.fx", vehicle, fittedWheels(vehicle), { gWheel = wheel }) end
end

setTimer(function()
    for _, vehicle in ipairs(getElementsByType("vehicle", root, true)) do
        local sign = signOf(vehicle)
        if sign ~= (looks[vehicle] and looks[vehicle].sign) then dress(vehicle, sign) end
    end
end, 250, 0)

addEventHandler("onClientElementStreamOut", root, function() if looks[source] then drop(source) end end)
addEventHandler("onClientElementDestroy", root, function() if looks[source] then drop(source) end end)
-- Another resource's cars keep their own light points when this one stops.
addEventHandler("onClientResourceStop", resourceRoot, function()
    for vehicle in pairs(looks) do drop(vehicle) end
end)

-- Our tail light glow: seen from behind, stronger head-on, as the game's; brighter on the brakes.
addEventHandler("onClientPreRender", root, function()
    local cx, cy, cz = getCameraMatrix()
    for vehicle, l in pairs(looks) do
        if #l.glows > 0 then
            local driver = getVehicleController(vehicle)
            local braking = driver and getPedControlState(driver, "brake_reverse")
            local strength = not isVehicleBlown(vehicle) and (braking and GLOW.braking or areVehicleLightsOn(vehicle) and GLOW.on) or 0
            local m = strength > 0 and getElementMatrix(vehicle)
            local colour = l.tail
            for _, glow in ipairs(l.glows) do
                local facing = 0
                if m and getVehicleLightState(vehicle, glow.lamp) == 0 then
                    local o = glow.at
                    local x = m[4][1] + m[1][1] * o[1] + m[2][1] * o[2] + m[3][1] * o[3]
                    local y = m[4][2] + m[1][2] * o[1] + m[2][2] * o[2] + m[3][2] * o[3]
                    local z = m[4][3] + m[1][3] * o[1] + m[2][3] * o[2] + m[3][3] * o[3]
                    local dx, dy, dz = cx - x, cy - y, cz - z
                    local d = math.max(0.01, (dx * dx + dy * dy + dz * dz) ^ 0.5)
                    facing = -(dx * m[2][1] + dy * m[2][2] + dz * m[2][3]) / d * math.max(0, 1 - d / 150)
                end
                if facing > 0 then
                    local s = strength * (0.5 + facing)
                    setMarkerColor(glow.marker, colour[1] * s, colour[2] * s, colour[3] * s, GLOW.alpha)
                    setMarkerSize(glow.marker, GLOW.size * facing)
                    setElementInterior(glow.marker, getElementInterior(vehicle))
                    setElementDimension(glow.marker, getElementDimension(vehicle))
                else
                    setMarkerColor(glow.marker, 0, 0, 0, 0)
                end
            end
        end
    end
end)
