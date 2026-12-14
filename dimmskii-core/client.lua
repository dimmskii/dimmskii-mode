-- Players' script errors and warnings, sent to the server log (server.lua): client errors otherwise
-- only show in that player's own debug view, so nobody running the server sees them.
local sent, windowStart = 0, 0
local last = {} -- message -> tick it was last sent

addEventHandler("onClientDebugMessage", root, function(message, level, file, line)
    if level ~= 1 and level ~= 2 then return end
    local now = getTickCount()
    if now - windowStart > 10000 then sent, windowStart = 0, now end
    local text = ("%s%s: %s"):format(file or "?", line and (":" .. line) or "", message)
    if sent >= 20 or (last[text] and now - last[text] < 5000) then return end
    sent, last[text] = sent + 1, now
    triggerServerEvent("dimmskii-core:clientError", resourceRoot, level == 1 and "ERROR" or "WARNING", text:sub(1, 300))
end)

-- Debug (topic dimmskii-core:stuck, docs/debug.md): every 2 s, peds near the player that haven't moved
-- 0.3 m in 6 s, or hang in the air without falling, are reported once each (until they move again):
-- who simulates them, frozen, ground, task, animation. The server adds what their owner last told them.
local CHECK_MS, STILL_MS, RANGE = 2000, 6000, 80
local watched = {} -- ped -> { x, y, z, since, reported }
-- Standing still on purpose: playing an animation, fighting, shooting, being hit (not reported).
local MEANT = { "KILL_PED", "GUN", "FIGHT", "HIT", "SHOOT" }

local function meantToStand(ped)
    if getPedAnimation(ped) then return true end -- an animation of ours (a medic's CPR, a dance)
    if getElementData(ped, "dimmskii:animal") then return true end -- wildlife idles where it stands (dimmskii-wildlife:brains)
    if getElementData(ped, "dimmskii:train") == "waiting" then return true end -- waiting for the train (dimmskii-trains)
    local task, simplest = tostring(getPedTask(ped, "primary", 3)), tostring(getPedSimplestTask(ped))
    for _, part in ipairs(MEANT) do
        if task:find(part, 1, true) or simplest:find(part, 1, true) then return true end
    end
    return false
end

local function describe(ped)
    local x, y, z = getElementPosition(ped)
    local vx, vy, vz = getElementVelocity(ped)
    local ground = getGroundPosition(x, y, z + 1)
    local block, anim = getPedAnimation(ped)
    local tags = {}
    for _, key in ipairs({ "dimmskii:ambient", "dimmskii:service", "dimmskii:keeper" }) do
        local v = getElementData(ped, key)
        if v then tags[#tags + 1] = key:sub(#"dimmskii:" + 1) .. "=" .. tostring(v) end
    end
    return ("mine %s, frozen %s, on ground %s, ground %s, speed %.2f, task %s / %s, anim %s, health %d%s"):format(
        tostring(isElementSyncer(ped)), tostring(isElementFrozen(ped)), tostring(isPedOnGround(ped)),
        ground and ground ~= 0 and ("%.1f below"):format(z - ground) or "not loaded",
        math.sqrt(vx * vx + vy * vy + vz * vz) * 50,
        tostring(getPedTask(ped, "primary", 3)), tostring(getPedSimplestTask(ped)),
        block and (block .. "/" .. tostring(anim)) or "none", getElementHealth(ped),
        #tags > 0 and (", " .. table.concat(tags, " ")) or "")
end

setTimer(function()
    if not switchOn(resource, "stuck") then
        watched = {}
        return
    end
    local now = getTickCount()
    local px, py, pz = getElementPosition(localPlayer)
    local seen = {}
    for _, ped in ipairs(getElementsByType("ped", root, true)) do
        if not isPedDead(ped) and not getPedOccupiedVehicle(ped) then
            local x, y, z = getElementPosition(ped)
            if getDistanceBetweenPoints3D(x, y, z, px, py, pz) < RANGE then
                seen[ped] = true
                local w = watched[ped]
                if not w or getDistanceBetweenPoints3D(x, y, z, w.x, w.y, w.z) > 0.3 then
                    watched[ped] = { x = x, y = y, z = z, since = now }
                else
                    local _, _, vz = getElementVelocity(ped)
                    local hanging = not isPedOnGround(ped) and math.abs(vz) < 0.01
                    if not w.reported and (now - w.since >= STILL_MS or (hanging and now - w.since >= CHECK_MS)) and (hanging or not meantToStand(ped)) then
                        w.reported = true
                        triggerServerEvent("dimmskii-core:stuck", resourceRoot, ped, (hanging and "HANGING, " or "still, ") .. describe(ped))
                    end
                end
            end
        end
    end
    for ped in pairs(watched) do if not seen[ped] then watched[ped] = nil end end
end, CHECK_MS, 0)

-- Debug switches for the resource calling (server.lua has the same on the server): the switch is
-- on its resource root as "dimmskii:debug" ("all" or "topic,topic"). sourceResource is only right during
-- an export call (after one, MTA's call() leaves it holding a stale value), so this resource's own
-- checks use switchOn(resource, topic).
function switchOn(res, topic)
    local rootOf = res and getResourceRootElement(res)
    local v = rootOf and getElementData(rootOf, "dimmskii:debug")
    return v == "all" or (type(v) == "string" and type(topic) == "string" and ("," .. v .. ","):find("," .. topic .. ",", 1, true) ~= nil)
end

function debugOn(topic) return switchOn(sourceResource, topic) end

function debugLog(topic, text)
    triggerServerEvent("dimmskii-core:debug", localPlayer, getResourceName(sourceResource), tostring(topic), tostring(text))
end
