-- Drive-by mode (/driveby, mouse2 in a vehicle: driveby_client.lua): leaning out with a gun, for the
-- driver and every passenger alike. The state is the game's own (setPedDoingGangDriveby), which SA:O
-- already keeps per player on the server and syncs to everyone with the weapon, ammo and aim, so there's
-- no copy of it here: ask isPedDoingGangDriveby(player), on either side. It means something only in a vehicle.
local D = VehicleConfig.driveby
-- Nobody leans out of these: the game ends a drive-by at once there (CVehicle::CanPedLeanOut, 0x6D5CF0).
local CLOSED = { Helicopter = true, Plane = true, Boat = true, Train = true }

-- The slot to lean out with: the one in hand if it's a drive-by gun with ammo, else the first that is.
function drivebySlot(ped)
    local function usable(slot)
        return D.weapons[getPedWeapon(ped, slot) or 0] and (getPedTotalAmmo(ped, slot) or 0) > 0
    end
    local now = getPedWeaponSlot(ped)
    if usable(now) then return now end
    for _, slot in ipairs(D.slots) do if usable(slot) then return slot end end
end

-- On to off, off to on. False: they can't (no gun, not from this kind of vehicle, or a driver whose fire key is the vehicle's own guns).
function toggleDriveby(ped)
    local vehicle = getPedOccupiedVehicle(ped)
    if not vehicle or isPedDead(ped) then return false end
    if isPedDoingGangDriveby(ped) then return setPedDoingGangDriveby(ped, false) end
    if CLOSED[getVehicleType(vehicle)] then return false end
    if getPedOccupiedVehicleSeat(ped) == 0 and D.armed[getElementModel(vehicle)] then return false end
    local slot = drivebySlot(ped)
    if not slot then return false end
    if getPedWeaponSlot(ped) ~= slot then setPedWeaponSlot(ped, slot) end
    return setPedDoingGangDriveby(ped, true)
end

-- Console-only: driver and passengers lean out and back in, with the right gun; nobody does without one,
-- nor from a tank's driving seat.
addCommandHandler("drivebytest", function(source)
    if getElementType(source) ~= "console" then return end
    local ok = true
    local function check(what, cond)
        if not cond then ok = false end
        outputServerLog(("[drivebytest] %s %s"):format(cond and "ok  " or "FAIL", what))
    end
    local car, tank, peds = createVehicle(445, 0, 0, -60), createVehicle(432, 20, 0, -60), {}
    for seat = 0, 3 do
        local ped = createPed(0, 0, 5 + seat, -60)
        peds[#peds + 1] = ped
        warpPedIntoVehicle(ped, car, seat)
        check(("seat %d, unarmed: refused"):format(seat), not toggleDriveby(ped))
        giveWeapon(ped, 34, 10)       -- a sniper rifle: not one of them
        check(("seat %d, sniper rifle: refused"):format(seat), not toggleDriveby(ped))
        giveWeapon(ped, 22, 50)
        giveWeapon(ped, 29, 50)
        setPedWeaponSlot(ped, 0)
        check(("seat %d leans out with the MP5"):format(seat), toggleDriveby(ped) and isPedDoingGangDriveby(ped) and getPedWeaponSlot(ped) == 4)
        check(("seat %d back in"):format(seat), toggleDriveby(ped) and not isPedDoingGangDriveby(ped))
        setPedWeaponSlot(ped, 2)
        check(("seat %d keeps the pistol in hand"):format(seat), toggleDriveby(ped) and getPedWeaponSlot(ped) == 2)
    end
    local gunner = createPed(0, 0, 20, -60)
    peds[#peds + 1] = gunner
    giveWeapon(gunner, 29, 50)
    check("on foot: refused", not toggleDriveby(gunner))
    warpPedIntoVehicle(gunner, tank, 0)
    check("a tank's driver: refused", not toggleDriveby(gunner))
    local heli = createVehicle(497, 40, 0, -60)
    warpPedIntoVehicle(gunner, heli, 1)
    check("a helicopter's passenger: refused", not toggleDriveby(gunner))
    for _, e in ipairs(peds) do destroyElement(e) end
    destroyElement(heli)
    destroyElement(car)
    destroyElement(tank)
    outputServerLog("[drivebytest] " .. (ok and "PASS" or "FAIL"))
end)
