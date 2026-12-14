-- Armour (config/vehicles.lua: performance): what it does that handling can't. Gunfire: only a share of
-- the shots that hit an armoured car hurt it (the `gunfire` of its level), counted out evenly, so each
-- client lets the same ones through. Tyre armour: armoured tyres don't burst by the game's own rule; the hits
-- go to the server, which counts them and flattens the tyre when its armour gives out (performance.lua).
-- Military grade tyres (`tyreProof`): stopped the same, and never reported, so they never burst.
local P = VehicleConfig.performance.categories
local through = {} -- vehicle -> how much of a shot has built up

local function level(vehicle, category)
    local tune = getElementData(vehicle, "dimmskii:tune")
    return type(tune) == "table" and P[category] and P[category].levels[tune[category]] or nil
end

-- Guns: pistols to the sniper rifles, the minigun. Not explosions, fire or melee.
local function isGun(weapon) return weapon and (weapon >= 22 and weapon <= 34 or weapon == 38) end

addEventHandler("onClientVehicleDamage", root, function(attacker, weapon, _, _, _, _, tyre)
    if tyre then
        local armour = level(source, "tyrearmour")
        if not armour then return end
        cancelEvent()
        -- One client reports each hit: the shooter's own, else (peds, the road) whoever simulates the car.
        local mine = attacker == localPlayer
        if not mine and not (isElement(attacker) and getElementType(attacker) == "player") then
            mine = getVehicleController(source) == localPlayer or isElementSyncer(source)
        end
        if mine and armour.tyreHits then triggerServerEvent("dimmskii-vehicles:tyreHit", resourceRoot, source, tyre) end
        return
    end
    if not isGun(weapon) then return end
    local armour = level(source, "armour")
    if not armour or not armour.gunfire then return end
    through[source] = (through[source] or 0) + armour.gunfire
    if through[source] >= 1 then
        through[source] = through[source] - 1
    else
        cancelEvent()
    end
end)

addEventHandler("onClientElementDestroy", root, function() through[source] = nil end)
