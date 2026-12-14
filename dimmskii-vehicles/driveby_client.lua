-- Drive-by mode's keys (driveby.lua has the mode itself). The game's "Vehicle mouse look" control
-- (mouse2 unless the player moved it) runs /driveby; while it's on, in any seat:
--   the weapon keys change guns (and the radio's, often the same wheel, rest: dimmskii-radio);
--   the view is the mouse's even for those who steer with it, and looking left and right is off (in
--   this view the game takes those keys for gas and brake), except in aircraft (their rudder);
--   firing doesn't set off a driver's nitro, which is the same key;
--   single-shot guns keep to their own pace, which leaning out the game forgets;
--   the enter/exit key ends it first, so you get out as usual.
local D = VehicleConfig.driveby
local LOOK = { "vehicle_look_left", "vehicle_look_right" }
local AIRCRAFT = { Plane = true, Helicopter = true }
local NITRO_HELD = 0.97 -- just short of ready: the game never sets it off
local active            -- { vehicle, look (left and right are off), nitro (held back) }
local waiting           -- the timer between two shots

local function ready() return getPedOccupiedVehicle(localPlayer) and not isPedDead(localPlayer) end
local function on() return ready() and isPedDoingGangDriveby(localPlayer) end

-- A menu has every control off, and turns them all back on itself when it closes.
local function inMenu() return not isControlEnabled("accelerate") end

local function endWait()
    if waiting and isTimer(waiting) then killTimer(waiting) end
    if waiting and not inMenu() then toggleControl("vehicle_fire", true) end
    waiting = nil
end

local function finish()
    if not active then return end
    local was = active
    active = nil
    endWait()
    setPedControlState(localPlayer, "vehicle_mouse_look", false)
    if was.look and not inMenu() then for _, control in ipairs(LOOK) do toggleControl(control, true) end end
    if was.nitro and isElement(was.vehicle) then setVehicleNitroLevel(was.vehicle, 1) end
end

-- It can start and end without us (the server, out of ammo, pulled out of the car): followed each frame.
addEventHandler("onClientPreRender", root, function()
    if not on() then return finish() end
    local vehicle = getPedOccupiedVehicle(localPlayer)
    if active and active.vehicle ~= vehicle then finish() end
    active = active or { vehicle = vehicle, look = not AIRCRAFT[getVehicleType(vehicle)] }
    if inMenu() then return end
    setPedControlState(localPlayer, "vehicle_mouse_look", true)
    if active.look then
        for _, control in ipairs(LOOK) do if isControlEnabled(control) then toggleControl(control, false) end end
    end
    if getVehicleController(vehicle) == localPlayer and isVehicleNitroActivated(vehicle) == false
        and (getVehicleNitroLevel(vehicle) or 0) >= NITRO_HELD then
        setVehicleNitroLevel(vehicle, NITRO_HELD)
        active.nitro = true
    end
end)

-- The next gun that can be used leaning out, up or down the slots.
local function changeGun(step)
    local now = getPedWeaponSlot(localPlayer)
    for i = 1, 12 do
        local slot = (now + i * step) % 13
        if D.weapons[getPedWeapon(localPlayer, slot) or 0] and (getPedTotalAmmo(localPlayer, slot) or 0) > 0 then
            endWait()
            return setPedWeaponSlot(localPlayer, slot)
        end
    end
    return false
end

addEventHandler("onClientPlayerWeaponFire", localPlayer, function(weapon, ammo)
    if not active then return end
    if ammo == 0 then
        -- The last round: the next gun, or back in (not from inside the shot itself).
        setTimer(function()
            if on() and (getPedTotalAmmo(localPlayer) or 0) == 0 and not changeGun(1) then setPedDoingGangDriveby(localPlayer, false) end
        end, 100, 1)
    end
    local pause = D.pause[weapon]
    if pause and not waiting then
        toggleControl("vehicle_fire", false)
        waiting = setTimer(endWait, pause, 1)
    end
end)

-- Before the game sees the key: leaning out, it would throw you from the car at once.
addEventHandler("onClientKey", root, function(key, pressed)
    if pressed and active and not isCursorShowing() and not isChatBoxInputActive() and not isConsoleActive()
        and (getBoundKeys("enter_exit") or {})[key] then
        setPedDoingGangDriveby(localPlayer, false)
        finish()
    end
end)

-- However you left it: on foot there's no such thing.
addEventHandler("onClientPlayerVehicleExit", localPlayer, function()
    setPedDoingGangDriveby(localPlayer, false)
    finish()
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    bindKey("vehicle_mouse_look", "down", function()
        if ready() and not isCursorShowing() then executeCommandHandler("driveby") end
    end)
    bindKey("next_weapon", "down", function() if active then changeGun(1) end end)
    bindKey("previous_weapon", "down", function() if active then changeGun(-1) end end)
end)
addEventHandler("onClientResourceStop", resourceRoot, finish)
