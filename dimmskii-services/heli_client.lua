-- The police (and news) helicopter, flown by its owner's client (docs/services.md). It circles its target side-on, the
-- gunner's side to them, tighter between tall buildings, keeps up with a car, goes over what stands in its way, and leans and turns no
-- faster than a helicopter would. With the target out of sight and under a roof it waits where it last saw
-- them. The gunner fires in bursts while there's a clear line. Distances in m, speeds in m/s.
local FLY = { top = 48, accel = 12, climb = 16, sink = 8, clearance = 10, scanMs = 250, ahead = { 0, 8, 16, 26, 38, 50 }, turn = 80, waitUp = 14, tighter = { 1, 0.7, 0.45, 0.2 } }
local SIGHT, FIRE_RANGE, VOICE_RANGE = 200, 85, 90
local HIDDEN_MS = 2000 -- unseen for this long: lost
local POLICE_HELICOPTER = 174 -- the game's speech context: the announcer's lines from the air
local SHOT_MS, READY_MS = 100, 300 -- between shots; from the gun appearing to the first

local helis = {} -- vehicle -> { crew, target, leaving, news, opts, v, seen, ... }

-- opts: out, up (the circle), burst, pause (ms; by the target's stars), from config/wanted.lua.
-- The gun: the game lets nobody lean out of a helicopter (CVehicle::CanPedLeanOut, 0x6D5CF0: nor a plane, boat or
-- train), so a drive-by order ends at once there. The gunner's gun is MTA's own (createWeapon) at the door instead. The flying client says
-- when; the server has every client near fire the burst (dimmskii-services:heliFire), each judging its own player's hits.
addEvent("dimmskii-services:heli", true)
addEventHandler("dimmskii-services:heli", resourceRoot, function(vehicle, crew, target, leaving, news, opts)
    if not vehicle then return end
    local h = helis[vehicle] or { turned = -math.huge, scanned = -math.huge, seenAt = -math.huge }
    h.crew, h.target, h.leaving, h.news, h.opts = crew, target, leaving, news, opts
    helis[vehicle] = h
end)

-- What the gunner does and why not (/debug services heli), each thing said at most every 2 s.
local function tell(h, text)
    local now = getTickCount()
    if not exports["dimmskii-core"]:debugOn("heli") or (h.told or {})[text:sub(1, 12)] and now - h.told[text:sub(1, 12)] < 2000 then return end
    h.told = h.told or {}
    h.told[text:sub(1, 12)] = now
    exports["dimmskii-core"]:debugLog("heli", text)
end

function forgetHeli(vehicle)
    local h = helis[vehicle]
    if not h then return end
    if isElement(h.light) then destroyElement(h.light) end
    helis[vehicle] = nil
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- The height of what stands at a point (roofs, not what's under them), looking down from well above.
local function topAt(x, y, from, to)
    local hit, _, _, z = processLineOfSight(x, y, from, x, y, to, true, false, false, true, false)
    return hit and z
end

-- The widest circle round its target with nothing standing in it at its height; as wide as ever if there's none
-- (then it's over the top of it all).
local function roomFor(h, cx, cy, cz)
    local level = cz + h.opts.up - 5
    for _, share in ipairs(FLY.tighter) do
        local out, free = h.opts.out * share, true
        for i = 0, 11 do
            local a = i * math.pi / 6
            if topAt(cx + math.cos(a) * (out + 4), cy + math.sin(a) * (out + 4), cz + 200, level) then free = false break end
        end
        if free then return out end
    end
    return h.opts.out
end

-- What's seen and what's in the way, a few times a second.
local function scan(vehicle, h, x, y, z, now)
    local target = h.target
    local tx, ty, tz = getElementPosition(target)
    local outside = getElementInterior(target) == getElementInterior(vehicle) and getElementDimension(target) == getElementDimension(vehicle)
    local distance = getDistanceBetweenPoints3D(x, y, z, tx, ty, tz)
    h.clear = outside and distance < SIGHT and isLineOfSightClear(x, y, z - 1.5, tx, ty, tz + 0.5, true, false, false, true, false, false, false, vehicle)
    -- A building between on the way doesn't hide anyone under the open sky.
    if h.clear or outside and isLineOfSightClear(tx, ty, tz + 1.5, tx, ty, tz + 80, true, false, false, true) then h.seenAt = now end
    h.hidden = not outside or now - h.seenAt > HIDDEN_MS
    if not h.hidden or not h.centre then
        if outside then h.centre = { tx, ty, tz } else h.centre = h.centre or { x, y, z - h.opts.up } end
    end

    h.out = roomFor(h, h.centre[1], h.centre[2], h.centre[3])

    -- The way ahead, and a little to each side of it.
    local vx, vy = h.v[1], h.v[2]
    local speed = math.sqrt(vx * vx + vy * vy)
    local dx, dy = (h.goal and h.goal[1] or x) - x, (h.goal and h.goal[2] or y) - y
    if speed > 8 then dx, dy = vx, vy end
    local length = math.max(0.1, math.sqrt(dx * dx + dy * dy))
    dx, dy = dx / length, dy / length
    local from, to = math.max(z, h.centre[3]) + 200, h.centre[3] - 5
    local top, left, right
    local function higher(old, d, side)
        local t = topAt(x + dx * d - dy * side, y + dy * d + dx * side, from, to)
        return t and (not old or t > old) and t or old
    end
    for i, d in ipairs(FLY.ahead) do
        top = higher(top, d, 0)
        if i <= 3 then left, right = higher(left, d, 7), higher(right, d, -7) end
    end
    -- Too tall to be level with, on one side: edge away from it. On both: over the top.
    local level = h.centre[3] + h.opts.up - 5
    left, right = left and left > level and left, right and right > level and right
    h.push = { 0, 0 }
    if left and right then
        top = math.max(top or 0, math.min(left, right))
    elseif left or right then
        local away = left and 7 or -7
        h.push = { dy * away, -dx * away }
    end
    h.top = top
    -- Something straight ahead at this height: stop, and up.
    local reach = 6 + speed
    h.wall = speed > 1 and not isLineOfSightClear(x, y, z, x + dx * reach, y + dy * reach, z + h.v[3] * 0.5, true, false, false, true, false, false, false, vehicle)
    -- Circling into something tall: back round the other way rather than up and down its side.
    if top and not h.leaving and top > h.centre[3] + h.opts.up + 15 and now - h.turned > 4000
        and getDistanceBetweenPoints2D(x, y, h.centre[1], h.centre[2]) < h.out * 1.6 then
        h.dir, h.turned = -h.dir, now
    end
end

local function gun(vehicle, h, distance, now)
    local gunner, target = h.crew[2], h.target
    if h.news or not isElement(gunner) or isPedDead(gunner) then return end
    if h.leaving or not h.clear or h.hidden or distance > FIRE_RANGE or isPedDead(target) then
        tell(h, ("not firing: clear %s, hidden %s, %.0f m off, leaving %s"):format(tostring(h.clear), tostring(h.hidden), distance, tostring(h.leaving)))
        h.nextBurst = math.max(h.nextBurst or 0, now + 1000) -- takes a moment to aim once there's a line again
    elseif now >= (h.nextBurst or 0) then
        h.nextBurst = now + READY_MS + h.opts.burst + h.opts.pause * (0.8 + math.random() * 0.4)
        triggerServerEvent("dimmskii-services:heliBurst", resourceRoot, vehicle)
    end
end

local guns = {} -- vehicle -> { gunner, target, from, till, next, spread, weapon, shots, hits }

local function putAway(vehicle)
    local g = guns[vehicle]
    guns[vehicle] = nil
    if not g then return end
    if isElement(g.weapon) then destroyElement(g.weapon) end
    tell(g, ("burst: %d shots, %d hit you"):format(g.shots, g.hits))
end

addEvent("dimmskii-services:heliFire", true)
addEventHandler("dimmskii-services:heliFire", resourceRoot, function(vehicle, gunner, target, ms, damage, spread)
    if not isElement(vehicle) or not isElementStreamedIn(vehicle) or not isElement(target) then return end
    putAway(vehicle)
    local x, y, z = getElementPosition(vehicle)
    local weapon = createWeapon("mp5", x, y, z)
    if not weapon then return end
    setElementCollisionsEnabled(weapon, false)
    setWeaponProperty(weapon, "damage", damage)
    setWeaponFlags(weapon, "shoot_if_out_of_range", true)
    setWeaponFlags(weapon, "shoot_if_blocked", true)
    local now = getTickCount()
    guns[vehicle] = { gunner = gunner, target = target, from = now + READY_MS, till = now + READY_MS + ms, next = 0, spread = spread, weapon = weapon, shots = 0, hits = 0 }
end)

-- The gun's place: out of the right door, or where the line to the target leaves the helicopter if that's in its way.
local function muzzle(vehicle, tx, ty, tz)
    local m = getElementMatrix(vehicle)
    local x, y, z = m[4][1] + m[1][1] * 1.7 + m[2][1] * 0.7, m[4][2] + m[1][2] * 1.7 + m[2][2] * 0.7, m[4][3] + m[1][3] * 1.7 + m[2][3] * 0.7 - 0.1
    local hit, _, _, _, element = processLineOfSight(x, y, z, tx, ty, tz, false, true, false, false)
    if hit and element == vehicle then
        local dx, dy, dz = tx - m[4][1], ty - m[4][2], tz - m[4][3]
        local d = math.max(0.1, math.sqrt(dx * dx + dy * dy + dz * dz))
        x, y, z = m[4][1] + dx / d * 5.5, m[4][2] + dy / d * 5.5, m[4][3] + dz / d * 5.5
    end
    return x, y, z
end

addEventHandler("onClientPreRender", root, function()
    local now = getTickCount()
    for vehicle, g in pairs(guns) do
        if now > g.till or not isElement(vehicle) or not isElement(g.weapon) or not isElement(g.target) or not isElement(g.gunner) or isPedDead(g.gunner)
            or getElementInterior(g.target) ~= 0 then
            putAway(vehicle)
        else
            local tx, ty, tz = getElementPosition(g.target)
            local x, y, z = muzzle(vehicle, tx, ty, tz)
            setElementPosition(g.weapon, x, y, z)
            setWeaponTarget(g.weapon, tx, ty, tz)
            if now >= g.from and now >= g.next then
                g.next, g.shots = now + SHOT_MS, g.shots + 1
                -- Off by as much as it's far, more at a moving target; on past it, to the ground.
                local vx, vy, vz = getElementVelocity(getPedOccupiedVehicle(g.target) or g.target)
                local off = g.spread * getDistanceBetweenPoints3D(x, y, z, tx, ty, tz) * (1 + math.sqrt(vx * vx + vy * vy + vz * vz) * 50 / 15)
                local a, b = math.random() * 2 * math.pi, math.sqrt(math.random()) * off
                tx, ty, tz = tx + math.cos(a) * b, ty + math.sin(a) * b, tz + (math.random() * 2 - 1) * off * 0.5
                setWeaponTarget(g.weapon, x + (tx - x) * 1.4, y + (ty - y) * 1.4, z + (tz - z) * 1.4)
                fireWeapon(g.weapon)
            end
        end
    end
end)

addEventHandler("onClientWeaponFire", root, function(hit)
    for _, g in pairs(guns) do
        if g.weapon == source and hit and (hit == localPlayer or hit == getPedOccupiedVehicle(localPlayer)) then g.hits = g.hits + 1 end
    end
end)

local function shout(h, distance, now)
    local pilot = h.crew[1]
    if h.news or h.leaving or not h.clear or distance > VOICE_RANGE or now < (h.nextLine or 0) then return end
    if not h.voiced then
        h.voiced = true
        setPedVoice(pilot, "PED_TYPE_GFD", "VOICE_GFD_POL_ANN")
    end
    playPedVoiceLine(pilot, POLICE_HELICOPTER, 1)
    h.nextLine = now + 15000 + math.random(10000)
end

local function fly(vehicle, h, dt, now)
    local x, y, z = getElementPosition(vehicle)
    if not h.v then -- ours from now on: as it was going
        local vx, vy, vz = getElementVelocity(vehicle)
        local _, _, rz = getElementRotation(vehicle)
        h.v, h.yaw, h.yawRate, h.pitch, h.roll, h.dir = { vx * 50, vy * 50, vz * 50 }, rz, 0, 0, 0, h.dir or -1
    end
    local v = h.v
    if now - h.scanned >= FLY.scanMs then
        h.scanned = now
        scan(vehicle, h, x, y, z, now)
        -- Sent in inside a building or a hill (the server can't see them): on top of it.
        local roof = not h.placed and topAt(x, y, z + 200, z - 2)
        if roof then z = roof + FLY.clearance end
        h.placed = true
    end
    local cx, cy, cz = h.centre[1], h.centre[2], h.centre[3]
    local mx, my = 0, 0 -- the target's own movement
    if not h.hidden then
        cx, cy, cz = getElementPosition(h.target)
        local tv = { getElementVelocity(getPedOccupiedVehicle(h.target) or h.target) }
        mx, my = tv[1] * 50, tv[2] * 50
    end

    -- Where to: round the circle from here, or straight away when leaving.
    local out, height = h.out, cz + h.opts.up + (h.hidden and FLY.waitUp or 0)
    local rx, ry = x - cx, y - cy
    local away = math.max(0.1, math.sqrt(rx * rx + ry * ry))
    local wx, wy
    if h.leaving then
        wx, wy, height = rx / away * 30, ry / away * 30, cz + 60
        h.goal = { x + wx, y + wy }
    else
        local a = math.atan2(ry, rx) + h.dir * 0.35
        h.goal = { cx + math.cos(a) * out, cy + math.sin(a) * out }
        local gx, gy = h.goal[1] - x, h.goal[2] - y
        local d = math.max(0.1, math.sqrt(gx * gx + gy * gy))
        -- No faster than it can still stop in time.
        local speed = math.min(d * 0.8, 0.8 * math.sqrt(2 * FLY.accel * d))
        wx, wy = mx + gx / d * speed, my + gy / d * speed
    end
    local wanted = math.sqrt(wx * wx + wy * wy)
    local most = FLY.top
    if h.wall then most = 0 elseif h.top and z < h.top + 3 then most = 6 end -- up first, then over
    if wanted > most then wx, wy = wx / wanted * most, wy / wanted * most end
    wx, wy = wx + h.push[1], wy + h.push[2]
    if h.top then height = math.max(height, h.top + FLY.clearance) end
    if h.wall then height = math.max(height, z + 15) end
    local wz = clamp((height - z) * 0.9, -FLY.sink, FLY.climb)

    -- Speed changes as fast as it can lean (braking for a wall, twice that).
    local ax, ay = wx - v[1], wy - v[2]
    local a, limit = math.sqrt(ax * ax + ay * ay), FLY.accel * (h.wall and 2 or 1) * dt
    if a > limit then ax, ay = ax / a * limit, ay / a * limit end
    v[1], v[2] = v[1] + ax, v[2] + ay
    v[3] = v[3] + clamp(wz - v[3], -10 * dt, 12 * dt)

    -- The nose: along the way when going fast or far off, else the gunner's (right) side to the target.
    local speed = math.sqrt(v[1] * v[1] + v[2] * v[2])
    h.along = h.leaving or away > h.opts.out * 2 or speed > (h.along and 10 or 15)
    local face = h.yaw
    if not h.along then face = math.deg(math.atan2(cy - y, cx - x)) elseif speed > 2 then face = math.deg(math.atan2(-v[1], v[2])) end
    local off = (face - h.yaw + 180) % 360 - 180
    h.yawRate = h.yawRate + clamp(clamp(off * 2, -FLY.turn, FLY.turn) - h.yawRate, -120 * dt, 120 * dt)
    h.yaw = (h.yaw + h.yawRate * dt) % 360

    -- Leaning into where it's going and how it speeds up.
    local yaw = math.rad(h.yaw)
    local fx0, fy0, rx0, ry0 = -math.sin(yaw), math.cos(yaw), math.cos(yaw), math.sin(yaw)
    local gain = dt > 0 and 0.8 / dt or 0
    local forward = (v[1] * fx0 + v[2] * fy0) * 0.25 + (ax * fx0 + ay * fy0) * gain
    local right = (v[1] * rx0 + v[2] * ry0) * 0.25 + (ax * rx0 + ay * ry0) * gain
    local ease = math.min(1, dt * 2.5)
    h.pitch = h.pitch + (clamp(-forward, -18, 12) - h.pitch) * ease
    h.roll = h.roll + (clamp(right, -18, 18) - h.roll) * ease

    local p, b = math.rad(h.pitch), math.rad(h.roll)
    local fx, fy, fz = fx0 * math.cos(p), fy0 * math.cos(p), math.sin(p)
    local ux, uy, uz = ry0 * fz, -rx0 * fz, rx0 * fy - ry0 * fx -- right x forward
    local sx, sy, sz = rx0 * math.cos(b) - ux * math.sin(b), ry0 * math.cos(b) - uy * math.sin(b), -uz * math.sin(b)
    ux, uy, uz = sy * fz - sz * fy, sz * fx - sx * fz, sx * fy - sy * fx
    setElementMatrix(vehicle, { { sx, sy, sz, 0 }, { fx, fy, fz, 0 }, { ux, uy, uz, 0 }, { x, y, z, 1 } })
    setElementVelocity(vehicle, v[1] / 50, v[2] / 50, v[3] / 50)
    setElementAngularVelocity(vehicle, 0, 0, 0)
    setVehicleRotorSpeed(vehicle, 0.2)

    local distance = getDistanceBetweenPoints3D(x, y, z, getElementPosition(h.target))
    gun(vehicle, h, distance, now)
    shout(h, distance, now)

    local hour = getTime()
    if not h.news and not h.leaving and (hour >= 20 or hour < 6) then
        if not isElement(h.light) then h.light = createSearchLight(x, y, z, cx, cy, cz, 0.5, 6) end
        if h.light then
            setSearchLightStartPosition(h.light, x, y, z - 1)
            setSearchLightEndPosition(h.light, cx, cy, cz)
        end
    elseif isElement(h.light) then
        destroyElement(h.light)
        h.light = nil
    end
end

addEventHandler("onClientPreRender", root, function(msPassed)
    local now = getTickCount()
    for vehicle, h in pairs(helis) do
        local pilot = h.crew and h.crew[1]
        if not isElement(vehicle) or not isElement(h.target) then
            forgetHeli(vehicle)
        elseif not isElement(pilot) or isPedDead(pilot) or getPedOccupiedVehicle(pilot) ~= vehicle then
            -- No pilot, no flying: let it come down.
            forgetHeli(vehicle)
        elseif isElementSyncer(vehicle) and isElementStreamedIn(vehicle) then
            fly(vehicle, h, math.min(0.1, msPassed / 1000), now)
        elseif h.v then
            -- Someone else's, or out of sight (we're indoors): from where it is then.
            h.v = nil
            if isElement(h.light) then destroyElement(h.light) h.light = nil end
        end
    end
end)

addEventHandler("onClientElementDestroy", root, function() if helis[source] then forgetHeli(source) end end)
