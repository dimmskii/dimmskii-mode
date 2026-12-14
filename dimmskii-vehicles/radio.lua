-- Car radio stations. Each car with a radio has a station ("dimmskii:radio": dimmskii-radio's station ID,
-- 1..11 vanilla's, 0 off), first picked as vanilla does: one of its driver's two favourites
-- (peds.ide), else the model's default. dimmskii-radio plays it and retunes it.

local function call(resource, fn, ...)
    local res = getResourceFromName(resource)
    if not res or getResourceState(res) ~= "running" then return end
    local result = { pcall(function(...) return exports[resource][fn](exports[resource], ...) end, ...) }
    if result[1] then return unpack(result, 2) end
end

-- driverModel: the ped model choosing (as CPed::SetRadioStation), or nil for the model's default.
function assignRadio(vehicle, driverModel)
    if not isElement(vehicle) or getElementData(vehicle, "dimmskii:radio") ~= false and getElementData(vehicle, "dimmskii:radio") ~= nil then
        return false
    end
    -- An added model (dimmskii-cars) has its vanilla parent's radio, as it has the parent's everything else.
    local model = getElementModel(vehicle)
    local info = VehicleRadio[model]
    if not info and model > 611 then info = VehicleRadio[call("dimmskii-cars", "getParent", model) or model] end
    if not info or info[1] ~= "civilian" then return false end
    local station = info[2]
    if driverModel then
        local r1, r2 = call("dimmskii-population", "getPedRadio", driverModel)
        local pick = math.random() < 0.5 and r1 or r2
        if pick and pick >= 1 and pick <= 11 then station = pick end
    end
    setElementData(vehicle, "dimmskii:radio", station)
    return station
end

-- A player getting into a vehicle: its dashboard skin, chosen once (config/dashboards.lua).
addEventHandler("onVehicleEnter", root, function(player)
    if getElementType(player) ~= "player" or getElementData(source, "dimmskii:dashboard") then return end
    local model = getElementModel(source)
    if not Dashboards.none[model] then setElementData(source, "dimmskii:dashboard", Dashboards.models[model] or Dashboards.default) end
end)

-- A player getting into a car with no station yet takes its driver's favourite, as in vanilla.
addEventHandler("onVehicleEnter", root, function(player)
    if getElementType(player) ~= "player" then return end
    local driver = getVehicleOccupant(source, 0)
    assignRadio(source, driver and driver ~= player and getElementType(driver) == "ped" and getElementModel(driver) or nil)
end)
