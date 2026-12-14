-- Baggage carts, the owner's part (carts.lua decides): its driver drives to the next point, or stands.
local MAX_TRIES = 25 -- times 200 ms: ownership and streaming arrive a little after the order
local orders = {}    -- vehicle -> the latest order

local function try(order)
    local vehicle, ped = order.vehicle, order.ped
    if orders[vehicle] ~= order then return end -- a newer one came
    if not isElement(vehicle) or not isElement(ped) then orders[vehicle] = nil return end
    if isElementStreamedIn(vehicle) and isElementStreamedIn(ped) and isElementSyncer(vehicle) and isElementSyncer(ped)
        and getPedOccupiedVehicle(ped) == vehicle then
        setPedMissionActor(ped, true)
        if not order.x then
            orders[vehicle] = nil
            killPedTask(ped, "primary", 3, false)
            setPedControlState(ped, "handbrake", true)
            return
        end
        setPedControlState(ped, "handbrake", false)
        if getVehicleEngineState(vehicle) == false then setVehicleEngineState(vehicle, true) end
        if setPedDriveTo(ped, vehicle, order.x, order.y, order.z, order.speed, "straight_line", "avoid_cars") then
            orders[vehicle] = nil
            return
        end
    end
    order.tries = order.tries + 1
    if order.tries >= MAX_TRIES then
        orders[vehicle] = nil
        return triggerServerEvent("dimmskii-air:cartAgain", resourceRoot, vehicle)
    end
    setTimer(try, 200, 1, order)
end

addEvent("dimmskii-air:cart", true)
addEventHandler("dimmskii-air:cart", resourceRoot, function(vehicle, ped, x, y, z, speed)
    if not isElement(vehicle) then return end
    local order = { vehicle = vehicle, ped = ped, x = x, y = y, z = z, speed = speed, tries = 0 }
    orders[vehicle] = order
    try(order)
end)
addEventHandler("onClientElementDestroy", root, function() orders[source] = nil end)
