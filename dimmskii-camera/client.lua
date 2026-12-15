-- First-person views (docs/camera.md), on the game's own change-camera key: on foot where its three views wrap
-- round (far, middle, close, ours, far again), in a vehicle from the eyes just before its hood view
-- (BUMPER). Nothing to configure: the key just goes through one more. A script camera (setCameraMatrix each
-- frame) at the head, the head shrunk to nothing on this client only (its bone; the game's "headless" sprays blood); GTA steers walking by the active camera, so walking
-- follows the view. Aiming stays in first person (ours: aiming down the sights): GTA sends a shot along the active
-- camera's front, nudged to its crosshair point (CCamera::Find3rdPersonCamTargetVector), so it goes where our crosshair
-- is drawn. The weapons with first-person aim of their own (scopes) hand back the game's aiming camera instead.
local ON_FOOT, IN_VEHICLE = "foot", "vehicle"
local BUMPER = 0                       -- eVehicleCamMode: the hood view
local HEAD = 8                         -- the head bone
local EYES_FORWARD, EYES_UP = 0.09, 0.06 -- m from the head bone to between the eyes (ours)
local SEAT_FORWARD, SEAT_UP = 0.05, 0.08 -- the same in a vehicle, where the head bobs less
local SENSITIVITY = 0.15               -- degrees per pixel of mouse
local PITCH = { -80, 80 }
local NEAR_CLIP = 0.05
local RECENTRE_MS = 1500               -- in a vehicle: no mouse this long while moving, the view swings back to the front
local TURN_BODY = 70                   -- on foot, standing: look further round than this and the body turns

local FOV, AIM_FOV = 70, 55 -- aiming down the sights zooms in a little (ours)
local fov = FOV
local adsOn = false      -- aiming down the sights now: our crosshair is drawn
local mode               -- nil (the game's own), ON_FOOT or IN_VEHICLE: ours, chosen with the key
local wantFoot, wantVehicle = false, false -- what the key chose, kept like the game keeps its zoom
local yaw, pitch = 0, 0  -- on foot: world heading; in a vehicle: from the vehicle's front
local lastMouse = 0
local footReturn = 3     -- the on-foot view ours hands back to (the one the cycle wrapped to)
local startedAt = 0      -- the press that started ours mustn't also end it
local lastVehicleMode, lastPedMode
local quietUntil = 0     -- view mode changes until then are ours (leaving first person), not the key's
local settle             -- the game's view to put back next frame on leaving: { vehicle mode } or { nil, ped mode }
local busy               -- another script has the camera: we wait until it gives it back
local lastMatrix
local handingBack        -- aiming: the game's aiming camera is told our direction until it takes it

-- The head (and what's on it), shrunk to nothing on this client after each animation update, while we look out of it.
local headHidden = false
function hideHead(on) headHidden = on end
addEventHandler("onClientPedsProcessed", root, function()
    if not headHidden or not isElementStreamedIn(localPlayer) then return end
    local m = getElementBoneMatrix(localPlayer, HEAD)
    if not m then return end
    for axis = 1, 3 do
        for k = 1, 3 do m[axis][k] = m[axis][k] * 0.001 end
    end
    setElementBoneMatrix(localPlayer, HEAD, m)
    updateElementRpHAnim(localPlayer)
end)

local function enabled()
    local res = getResourceFromName("dimmskii-controls")
    return not (res and getResourceState(res) == "running" and exports["dimmskii-controls"]:getPreference("camera.firstPerson") == false)
end

-- /debug camera modes: what the key does, in the server log.
local function trace(text)
    local core = getResourceFromName("dimmskii-core")
    if core and getResourceState(core) == "running" and exports["dimmskii-core"]:debugOn("modes") then exports["dimmskii-core"]:debugLog("modes", text) end
end

local function stop()
    busy, handingBack, adsOn, fov = nil, nil, false, FOV -- whatever ours was waiting for goes with it
    if not mode then return end
    trace("ours off (" .. mode .. ")")
    mode = nil
    hideHead(false)
    resetNearClipDistance()
    setCameraTarget(localPlayer)
    lastMatrix = nil
end

local function start(kind)
    mode, startedAt = kind, getTickCount()
    trace("ours on (" .. kind .. ")")
    hideHead(true)
    setNearClipDistance(NEAR_CLIP)
    local _, _, rz = getElementRotation(localPlayer)
    yaw, pitch = kind == ON_FOOT and rz or 0, 0
    if kind == ON_FOOT then
        local cy = getCameraAimDirection() -- the game's own heading, if it says
        if cy then yaw = cy end
    end
end

function isFirstPerson() return mode ~= nil end

-- Into ours: the key, as the game counts it (its view modes change while its camera is on). Ours goes in where the
-- cycle wraps on foot, and in place of the step into the hood view in a vehicle.
local function onModeChange(vehicleMode, pedMode, inVehicle)
    trace(("the game's view: vehicle %s -> %s, on foot %s -> %s; %s, ours %s, quiet %s, enabled %s"):format(tostring(lastVehicleMode), tostring(vehicleMode),
        tostring(lastPedMode), tostring(pedMode), inVehicle and "in a vehicle" or "on foot", tostring(mode), tostring(getTickCount() < quietUntil), tostring(enabled())))
    if mode or getTickCount() < quietUntil or not enabled() then return end
    if inVehicle and vehicleMode == BUMPER and lastVehicleMode ~= BUMPER then
        wantVehicle = true
        start(IN_VEHICLE)
    elseif not inVehicle and lastPedMode and math.abs(pedMode - lastPedMode) >= 2 then
        -- The game's zoom (1-3) wrapping round, either way: ours sits between the last view and the first again. The
        -- game is already on that first one underneath; leaving ours it stays there.
        wantFoot, footReturn = true, pedMode
        start(ON_FOOT)
    end
end

-- Out of ours: the same key, read directly (the game may not count it while a script has the camera). On to the
-- game's next view: the hood view in a vehicle, the closest on foot.
bindKey("change_camera", "down", function()
    trace(("the key: ours %s, busy %s, aiming %s, %d ms since ours came on"):format(tostring(mode), tostring(busy), tostring(handingBack), getTickCount() - startedAt))
    if not mode or busy or handingBack or getTickCount() - startedAt < 400 then return end
    if mode == IN_VEHICLE then wantVehicle, settle = false, { BUMPER } else wantFoot, settle = false, { nil, footReturn } end
    stop()
    quietUntil = getTickCount() + 400
end)

addEventHandler("onClientCursorMove", root, function(_, _, ax, ay)
    if not mode or isCursorShowing() or isMTAWindowActive() then return end
    local w, h = guiGetScreenSize()
    local dx, dy = ax - w / 2, ay - h / 2
    if dx == 0 and dy == 0 then return end
    yaw = (yaw - dx * SENSITIVITY) % 360
    pitch = math.max(PITCH[1], math.min(PITCH[2], pitch - dy * SENSITIVITY))
    lastMouse = getTickCount()
end)

local function headPoint(forward, up, heading)
    local x, y, z = getPedBonePosition(localPlayer, HEAD)
    if not x then return end
    local h = math.rad(heading)
    return x - math.sin(h) * forward, y + math.cos(h) * forward, z + up
end

local function look(x, y, z, heading, tilt)
    local h, p = math.rad(heading), math.rad(tilt)
    local tx, ty, tz = x - math.sin(h) * math.cos(p) * 10, y + math.cos(h) * math.cos(p) * 10, z + math.sin(p) * 10
    setCameraMatrix(x, y, z, tx, ty, tz, 0, fov)
    lastMatrix = { x, y, z }
end

-- In a vehicle: the look turned (yaw from its front, pitch) in the vehicle's own frame, so it pitches and rolls with it.
local function lookFrom(vehicle, x, y, z, offset, tilt)
    local m = getElementMatrix(vehicle)
    local h, p = math.rad(offset), math.rad(tilt)
    local lx, ly, lz = -math.sin(h) * math.cos(p), math.cos(h) * math.cos(p), math.sin(p) -- in the vehicle's frame
    local fx = m[1][1] * lx + m[2][1] * ly + m[3][1] * lz
    local fy = m[1][2] * lx + m[2][2] * ly + m[3][2] * lz
    local fz = m[1][3] * lx + m[2][3] * ly + m[3][3] * lz
    -- Roll: how far the view's right-hand side dips, with the vehicle's up for "up".
    local ux, uy, uz = m[3][1], m[3][2], m[3][3]
    local rx, ry, rz = fy * uz - fz * uy, fz * ux - fx * uz, fx * uy - fy * ux
    local len = math.sqrt(rx * rx + ry * ry + rz * rz)
    local roll = len > 0.001 and math.deg(math.asin(math.max(-1, math.min(1, rz / len)))) or 0
    setCameraMatrix(x, y, z, x + fx * 10, y + fy * 10, z + fz * 10, roll, 70)
    lastMatrix = { x, y, z }
end

-- Weapons whose aiming is first person already (sniper rifle, rocket launchers, camera): the game's own view.
local SCOPED = { [34] = true, [35] = true, [36] = true, [43] = true }
-- Where the game's crosshair sits (CCamera::m_f3rdPersonCHairMultX / Y), so shots go where ours is drawn.
local CROSSHAIR_X, CROSSHAIR_Y = 0.53, 0.4
addEventHandler("onClientRender", root, function()
    if not adsOn then return end
    local w, h = guiGetScreenSize()
    local x, y, s = w * CROSSHAIR_X, h * CROSSHAIR_Y, math.max(2, h / 240)
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        dxDrawLine(x + d[1] * s * 2, y + d[2] * s * 2, x + d[1] * s * 5, y + d[2] * s * 5, tocolor(0, 0, 0, 160), s * 0.9 + 2)
        dxDrawLine(x + d[1] * s * 2, y + d[2] * s * 2, x + d[1] * s * 5, y + d[2] * s * 5, tocolor(255, 255, 255, 230), s * 0.9)
    end
end)

local function aiming()
    local slot = getPedWeaponSlot(localPlayer)
    return slot >= 2 and slot <= 9 and getPedControlState(localPlayer, "aim_weapon")
end

addEventHandler("onClientPreRender", root, function()
    local vehicle = getPedOccupiedVehicle(localPlayer)
    local vehicleMode, pedMode = getCameraViewMode()
    if vehicleMode and (vehicleMode ~= lastVehicleMode or pedMode ~= lastPedMode) and not busy and not handingBack then
        onModeChange(vehicleMode, pedMode, vehicle and true or false)
    end
    if settle then
        setCameraViewMode(settle[1], settle[2])
        settle = nil
        vehicleMode, pedMode = getCameraViewMode()
    end
    lastVehicleMode, lastPedMode = vehicleMode, pedMode

    -- Which of ours, if any: the one the key chose for where we are.
    local want = (vehicle and wantVehicle and IN_VEHICLE) or (not vehicle and wantFoot and ON_FOOT) or nil
    if isPedDead(localPlayer) or not enabled() then want = nil end
    if want ~= mode and not handingBack then
        stop()
        if want then start(want) end
    end
    if not mode then return end

    -- Another script took the camera (a shop, a cutscene): it's theirs until they give it back.
    local cx, cy, cz = getCameraMatrix()
    if busy then
        if getCameraTarget() ~= localPlayer and getCameraTarget() ~= vehicle then return end
        busy = nil
    elseif lastMatrix and not handingBack and getDistanceBetweenPoints3D(cx, cy, cz, lastMatrix[1], lastMatrix[2], lastMatrix[3]) > 3 then
        busy = true
        trace("another script has the camera: waiting")
        hideHead(false)
        resetNearClipDistance()
        return
    end

    if mode == ON_FOOT then
        -- Aiming down the sights: ours stays, the body squared up to the view, our crosshair where the shots go.
        local ads = aiming() and not SCOPED[getPedWeapon(localPlayer)]
        adsOn = ads
        fov = ads and AIM_FOV or FOV
        if ads then
            setElementRotation(localPlayer, 0, 0, yaw, "default", true)
        end
        -- Scoped weapons: the game's own aiming view, turned our way; back to ours when the aim's let go.
        if aiming() and not ads then
            if not handingBack then
                handingBack = true
                hideHead(false)
                setCameraTarget(localPlayer)
            end
            local ay, ap = getCameraAimDirection()
            if ay and handingBack == true then
                setCameraAimDirection(yaw, pitch)
                handingBack = "aiming"
            elseif ay then
                yaw, pitch = ay, ap
            end
            lastMatrix = nil
            return
        elseif handingBack then
            handingBack = nil
            hideHead(true)
        end
        -- Standing still and looking well round: the body turns to the view.
        local _, _, rz = getElementRotation(localPlayer)
        if ads then rz = yaw end
        local diff = (yaw - rz + 180) % 360 - 180
        local vx, vy = getElementVelocity(localPlayer)
        if math.abs(diff) > TURN_BODY and vx * vx + vy * vy < 0.0001 and isPedOnGround(localPlayer) then
            setElementRotation(localPlayer, 0, 0, yaw - (diff > 0 and TURN_BODY or -TURN_BODY), "default", true)
        end
        local x, y, z = headPoint(EYES_FORWARD, EYES_UP, yaw)
        if x then look(x, y, z, yaw, pitch) end
    else
        local _, _, vz = getElementRotation(vehicle)
        -- The game's look-behind and look-left/right keys, as in its own views; else back to the front after a while.
        local offset = yaw
        local back, left, right = getPedControlState(localPlayer, "vehicle_look_behind"),
            getPedControlState(localPlayer, "vehicle_look_left"), getPedControlState(localPlayer, "vehicle_look_right")
        if back or (left and right) then offset = 180
        elseif left then offset = 90
        elseif right then offset = -90
        else
            local vx, vy, vzz = getElementVelocity(vehicle)
            if getTickCount() - lastMouse > RECENTRE_MS and (vx * vx + vy * vy + vzz * vzz) > 0.0004 then
                yaw = yaw * 0.9 + 0 * 0.1
                yaw = math.abs(yaw) < 0.5 and 0 or yaw
                pitch = pitch * 0.9
            end
            if yaw > 180 then yaw = yaw - 360 end
        end
        local x, y, z = headPoint(SEAT_FORWARD, SEAT_UP, vz)
        if x then lookFrom(vehicle, x, y, z, offset, pitch) end
    end
end)

addEventHandler("onClientPlayerWasted", localPlayer, function() stop() end)
addEventHandler("onClientResourceStop", resourceRoot, function() stop() end)
