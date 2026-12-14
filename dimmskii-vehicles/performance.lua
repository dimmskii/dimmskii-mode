-- Performance parts (config/vehicles.lua `performance`): a car's tune is element data `dimmskii:tune`
-- (category -> level, synced: the turbo's whine is played by clients), kept with the car like its
-- colours. Its handling is always worked out from the model's handling with the tune's levels on top,
-- so levels never compound and a rebalanced config applies to every car. The model's handling is
-- getModelHandling's: an added model's own (dimmskii-cars sets it), not its vanilla parent's, which
-- getOriginalHandling would give (a fast added car tuned dropped back to its parent's speed).
local P = VehicleConfig.performance
local touched = {} -- every handling property any level changes
for _, cat in pairs(P.categories) do
    for _, level in ipairs(cat.levels) do
        for prop in pairs(level.mul or {}) do touched[prop] = true end
        for prop in pairs(level.set or {}) do touched[prop] = true end
    end
end

local function copy(t)
    local out = {}
    for k, v in pairs(type(t) == "table" and t or {}) do out[k] = v end
    return out
end

function getTune(vehicle)
    return copy(isElement(vehicle) and getElementData(vehicle, "dimmskii:tune"))
end

-- The handling the tune gives this car: the original values of everything any level touches, then
-- each level's multipliers and settings.
local function applyTune(vehicle, tune)
    local original = getModelHandling(getElementModel(vehicle))
    if not original then return end
    local values = {}
    for prop in pairs(touched) do values[prop] = original[prop] end
    for name, level in pairs(tune) do
        local def = P.categories[name] and P.categories[name].levels[level]
        if def then
            for prop, m in pairs(def.mul or {}) do
                if type(values[prop]) == "number" then values[prop] = values[prop] * m end
            end
            for prop, v in pairs(def.set or {}) do values[prop] = v end
        end
    end
    for prop, v in pairs(values) do
        if v ~= nil then setVehicleHandling(vehicle, prop, v) end
    end
end

-- Tyre armour: the level fitted, or nil.
local function tyreArmour(vehicle)
    local tune = getElementData(vehicle, "dimmskii:tune")
    local cat = P.categories.tyrearmour
    return cat and type(tune) == "table" and cat.levels[tune.tyrearmour] or nil
end

-- Armoured tyres: every client stops them bursting on its own and reports the hits (armour_client.lua);
-- they're counted here, so everyone sees the same tyre go, on the hit its armour gives out.
local tyreHits = {} -- vehicle -> { [tyre 0-3] = hits }
addEvent("dimmskii-vehicles:tyreHit", true)
addEventHandler("dimmskii-vehicles:tyreHit", resourceRoot, function(vehicle, tyre)
    if not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" or type(tyre) ~= "number" or tyre < 0 or tyre > 3 or tyre % 1 ~= 0 then return end
    local armour = tyreArmour(vehicle)
    if not armour or not armour.tyreHits then return end
    local states = { getVehicleWheelStates(vehicle) }
    if states[tyre + 1] ~= 0 then return end
    local hits = tyreHits[vehicle] or {}
    tyreHits[vehicle] = hits
    hits[tyre] = (hits[tyre] or 0) + 1
    if hits[tyre] <= armour.tyreHits then return end
    hits[tyre] = nil
    states[tyre + 1] = 1 -- flat
    setVehicleWheelStates(vehicle, unpack(states))
end)
addEventHandler("onElementDestroy", root, function() tyreHits[source] = nil end)

-- The whole tune at once (the garages' try-on and restore, rebuilding a kept car). Unknown categories
-- and levels are dropped; level 0 is stock.
function setTuneTable(vehicle, tune)
    if not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" then return false end
    local clean = {}
    for name, level in pairs(type(tune) == "table" and tune or {}) do
        local cat = P.categories[name]
        level = tonumber(level)
        if cat and level and cat.levels[level] then clean[name] = level end
    end
    local before = getTune(vehicle).tyrearmour
    setElementData(vehicle, "dimmskii:tune", next(clean) and clean or nil)
    applyTune(vehicle, clean)
    if before ~= clean.tyrearmour then tyreHits[vehicle] = nil end -- new tyres
    return true
end

function setTune(vehicle, category, level)
    local tune = getTune(vehicle)
    tune[category] = (level or 0) > 0 and level or nil
    return setTuneTable(vehicle, tune)
end

-- For the mod garages: the categories in order, each { key, name, levels = { { name, price } } }.
function getTuneOptions()
    local out = {}
    for _, key in ipairs(P.order) do
        local cat = P.categories[key]
        local levels = {}
        for i, l in ipairs(cat.levels) do levels[i] = { name = l.name, price = l.price } end
        out[#out + 1] = { key = key, name = cat.name, levels = levels }
    end
    return out
end

-- Console-only: a car tuned and untuned gets back exactly its model's handling, and stage 3 + turbo
-- multiply as configured.
addCommandHandler("performancetest", function(source)
    if getElementType(source) ~= "console" then return end
    local v = createVehicle(411, 0, 0, -60)
    local original = getModelHandling(411)
    setTuneTable(v, { engine = 3, turbo = 1, brakes = 2, drivetrain = 1, armour = 2, lightweight = 1 })
    local h = getVehicleHandling(v)
    local accel = original.engineAcceleration * 1.32 * 1.25
    local mass = original.mass * 1.12 * 0.88
    local ok = math.abs(h.engineAcceleration - accel) < 0.01 and h.driveType == "awd" and h.ABS == true and math.abs(h.mass - mass) < 1
    setTuneTable(v, {})
    local back = getVehicleHandling(v)
    for prop in pairs(touched) do
        if back[prop] ~= original[prop] and not (type(back[prop]) == "number" and math.abs(back[prop] - original[prop]) < 1e-4) then
            ok = false
            outputServerLog("[performancetest] " .. prop .. " not restored: " .. tostring(back[prop]) .. " vs " .. tostring(original[prop]))
        end
    end
    -- Armour: crash damage by level, and each level says what it does to gunfire and tyres.
    setTuneTable(v, { armour = 3, tyrearmour = 3 })
    local hard = math.abs(getVehicleHandling(v).collisionDamageMultiplier - original.collisionDamageMultiplier * 0.12) < 0.01
    local told = getTune(v).tyrearmour == 3 and tyreArmour(v).tyreProof == true
    for _, l in ipairs(P.categories.armour.levels) do told = told and type(l.gunfire) == "number" end
    for _, l in ipairs(P.categories.tyrearmour.levels) do told = told and (l.tyreProof or type(l.tyreHits) == "number") end
    setTuneTable(v, {})
    told = told and tyreArmour(v) == nil
    outputServerLog(("[performancetest] military grade: crash damage x0.12 %s, levels complete %s"):format(tostring(hard), tostring(told)))
    ok = ok and hard and told
    destroyElement(v)
    -- An added model (dimmskii-cars) tunes from its own handling, not its vanilla parent's: stage 1
    -- engine raises its own acceleration, and stock gives it back.
    local cars = getResourceFromName("dimmskii-cars")
    local added = cars and getResourceState(cars) == "running" and (exports["dimmskii-cars"]:getAddedVehicles() or {})[1]
    if added then
        local own, parent = getModelHandling(added.model), getOriginalHandling(added.parent)
        local car = createVehicle(added.model, 0, 0, -60)
        if car and own then
            setTuneTable(car, { engine = 1 })
            local tuned = getVehicleHandling(car).engineAcceleration
            setTuneTable(car, {})
            local stock = getVehicleHandling(car).engineAcceleration
            local fine = tuned > own.engineAcceleration and math.abs(stock - own.engineAcceleration) < 1e-4
            outputServerLog(("[performancetest] added %s (%d on %d): own acceleration %.2f (parent's %.2f), engine 1 %.2f, stock %.2f: %s")
                :format(added.name, added.model, added.parent, own.engineAcceleration, parent and parent.engineAcceleration or -1, tuned, stock,
                fine and "ok" or "FAIL"))
            ok = ok and fine
            destroyElement(car)
        end
    end
    outputServerLog("[performancetest] " .. (ok and "PASS" or "FAIL"))
end)
