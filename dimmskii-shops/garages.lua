-- Mod garages (vanilla CARMOD; config/garages.lua): stop in a doorway in a vehicle and it's taken into
-- the garage, alone (its own dimension), for upgrades, colours and paintjobs. Highlighted items are
-- tried on the car; leaving puts back what wasn't bought. Every purchase is checked and applied here;
-- the car's new parts are kept by dimmskii-vehicles' persistence like the rest of it.
local G = GarageConfig
local prices = {}   -- shopping.dat CarMods: lowercase name -> { nametag, price }
local stock = {}    -- garage shop ("carmod1") -> { names }
local sessions = {} -- player -> { garage, index, vehicle, dimension, base, lock, occupants }
local busy = {}     -- doorway index -> player inside
local cleared = {}  -- player -> doorway they came out into (no way back in until they drive off it)
local nameOf = {}   -- upgrade ID -> name
for name, id in pairs(CarModIds) do nameOf[id] = name end
local isSpoiler = {}
for _, id in ipairs(CarSpoilerIds) do isSpoiler[id] = true end

local function loadStock()
    local root = exports["dimmskii-lib"]:parseGameFile("shopping.dat", "sections")
    if not root then return end
    local section = root.sections.prices and root.sections.prices.sections.carmods
    for _, words in ipairs(section and section.rows or {}) do
        prices[words[1]:lower()] = { words[2], tonumber(words[#words]) }
    end
    for name, s in pairs(root.sections.shops and root.sections.shops.sections or {}) do
        if name:find("^carmod") then
            stock[name] = {}
            for _, words in ipairs(s.rows) do
                if words[1] == "item" then table.insert(stock[name], words[2]:lower()) end
            end
        end
    end
end

-- dimmskii-vehicles' performance parts (engine, turbo, brakes...): its exports, or nothing without it.
local function vehicles(fn, ...)
    local res = getResourceFromName("dimmskii-vehicles")
    if not res or getResourceState(res) ~= "running" then return nil end
    local args = { ... }
    local ok, result = pcall(function() return exports["dimmskii-vehicles"][fn](exports["dimmskii-vehicles"], unpack(args)) end)
    return ok and result or nil
end

local function sameTune(a, b)
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k, v in pairs(b) do if a[k] ~= v then return false end end
    return true
end

-- The model whose parts an added model (dimmskii-cars) takes: its vanilla parent.
local function partsModel(vehicle)
    local model = getElementModel(vehicle)
    local res = getResourceFromName("dimmskii-cars")
    if not res or getResourceState(res) ~= "running" then return model end
    local ok, parent = pcall(function() return exports["dimmskii-cars"]:getParent(model) end)
    return ok and parent or model
end

-- The parts this vehicle takes (ID -> true). MTA passes every spoiler on every car, though only some
-- models have somewhere to put one (bought, it never shows): spoilers go by config/spoilers_data.lua.
local function fitsOf(vehicle)
    local fits, spoilers = {}, {}
    for _, id in ipairs(CarSpoilers[partsModel(vehicle)] or {}) do spoilers[id] = true end
    for _, id in ipairs(getVehicleCompatibleUpgrades(vehicle)) do
        if not isSpoiler[id] or spoilers[id] then fits[id] = true end
    end
    return fits
end

local function paintjobsOf(model)
    local res = getResourceFromName("dimmskii-vehicles")
    if not res or getResourceState(res) ~= "running" then return 0 end
    local ok, n = pcall(function() return exports["dimmskii-vehicles"]:getPaintjobCount(model) end)
    return ok and n or 0
end

-- What dimmskii-vehicles keeps of a car in here: the doorway it leaves from, what it has bought.
local function markKept(s)
    local g, base, list = s.garage, s.base, {}
    for id in pairs(base.upgrades) do list[#list + 1] = id end
    setElementData(s.vehicle, "dimmskii:garage", { pos = { g.x, g.y, g.z + 0.5 }, heading = g.exit, upgrades = list,
        paintjob = base.paintjob, colors = base.colours, locked = s.lock, tune = base.tune, look = base.look }, false)
end

local function say(player, text, ok)
    triggerClientEvent(player, "dimmskii-garage:result", resourceRoot, ok, text)
end

-- What the car has: upgrades (ID -> true), paintjob, colours (12 RGB values).
local function stateOf(vehicle)
    local upgrades = {}
    for _, id in ipairs(getVehicleUpgrades(vehicle)) do upgrades[id] = true end
    return { upgrades = upgrades, paintjob = getVehiclePaintjob(vehicle), colours = { getVehicleColor(vehicle, true) },
             tune = vehicles("getTune", vehicle) or {}, look = vehicles("getLook", vehicle) or {} }
end

-- The colours a car has besides its paint (dimmskii-vehicles' look.lua): any of them may be standard (nil).
local LOOKS = { "head", "tail", "wheel" }
local PAINT = { primary = 1, secondary = 2 } -- which of getVehicleColor's four
local function sameColour(a, b)
    if not a or not b then return a == b end
    return a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end
local function sameLook(a, b)
    for _, k in ipairs(LOOKS) do if not sameColour(a[k], b[k]) then return false end end
    return true
end

-- What the car (its state `base`) has in a colour target; nil: the standard one.
local function colourOf(base, target)
    local i = PAINT[target]
    if i then return { base.colours[i * 3 - 2], base.colours[i * 3 - 1], base.colours[i * 3] } end
    return base.look[target]
end

-- `base`'s colours and look with a target changed (colour nil: standard), as new tables.
local function withColour(base, target, colour)
    local colours, look = { unpack(base.colours) }, {}
    for _, k in ipairs(LOOKS) do look[k] = base.look[k] end
    local i = PAINT[target]
    if i then
        colours[i * 3 - 2], colours[i * 3 - 1], colours[i * 3] = colour[1], colour[2], colour[3]
    else
        look[target] = colour
    end
    return colours, look
end

-- A colour asked for by a client, { target, index in its palette (0: standard, not for paint) }: the
-- target and the colour (nil: standard), or nothing if there's no such thing.
local function askedColour(value)
    if type(value) ~= "table" then return end
    local target, index = value[1], tonumber(value[2])
    if PAINT[target] then
        local c = CarPalette[index]
        if c then return target, c end
    elseif G.colourPrices[target] then
        if index == 0 then return target end
        local palette = target == "wheel" and CarPalette or vehicles("getLightColours") or {}
        if palette[index] then return target, palette[index] end
    end
end

-- Whether the model shows each of the two paint colours (config/paint_data.lua; unlisted: both).
local function showsPaint(vehicle)
    local model = getElementModel(vehicle)
    local paint = CarPaint[model] or (model > 611 and CarPaint[tostring(engineGetModelName(model)):lower()])
    if paint then return { primary = paint[1], secondary = paint[2] } end
    return { primary = true, secondary = true }
end

-- Back to the state it had (before the item tried on).
local function restore(vehicle, base)
    for _, id in ipairs(getVehicleUpgrades(vehicle)) do
        if not base.upgrades[id] then removeVehicleUpgrade(vehicle, id) end
    end
    for id in pairs(base.upgrades) do addVehicleUpgrade(vehicle, id) end
    if getVehiclePaintjob(vehicle) ~= base.paintjob then setVehiclePaintjob(vehicle, base.paintjob) end
    setVehicleColor(vehicle, unpack(base.colours))
    if not sameTune(vehicles("getTune", vehicle) or {}, base.tune) then vehicles("setTuneTable", vehicle, base.tune) end
    if not sameLook(vehicles("getLook", vehicle) or {}, base.look) then vehicles("setLook", vehicle, base.look) end
end

-- Ours: taking a part off, free, first in its category when the car has one there. value: the upgrade
-- slot (a number) or the performance category (its key).
local function removeItem(value, label)
    return { key = "remove:" .. value, kind = "remove", value = value, label = "Remove " .. label, fits = true }
end

-- The garage's menu for this vehicle, a tree (config/garages.lua `menus`). A row of it is a page
-- { name, rows, [category], [fits = false, reason] }, a colour grid { name, target, price, current
-- (nil: standard), fits, reason }, or an item { key, kind, value, label, price, fits, owned }.
local function menuFor(s)
    local fits, seen, bySlot = fitsOf(s.vehicle), {}, {}
    local names = {}
    for _, n in ipairs(stock[s.garage.shop] or {}) do names[#names + 1] = n end
    for _, n in ipairs(G.everywhere) do names[#names + 1] = n end
    for _, name in ipairs(names) do
        local id, price = CarModIds[name], prices[name]
        if id and price and not seen[id] then
            seen[id] = true
            local slot = getVehicleUpgradeSlotName(id)
            bySlot[slot] = bySlot[slot] or {}
            table.insert(bySlot[slot], { key = id, kind = "part", value = id, label = exports["dimmskii-text"]:plainText(price[1]) or name, price = price[2],
                                         fits = fits[id] == true, owned = s.base.upgrades[id] == true })
        end
    end
    -- Ours: a repair, as a Pay 'n' Spray does it, only when there's something to fix.
    local repair = { name = "Repair", category = "Repair", rows = { { key = "repair", kind = "repair", value = 1, label = "Repair the vehicle",
        price = SprayConfig.price, fits = isVehicleDamaged(s.vehicle), reason = "Nothing to repair." } } }
    local categories, byName = {}, {}
    local function add(category)
        categories[#categories + 1], byName[category.name] = category, category
    end
    -- What it has, even where this garage doesn't sell it (a tuned car off the street).
    local fitted = {} -- slot name -> true
    for id in pairs(s.base.upgrades) do
        local name = getVehicleUpgradeSlotName(id)
        fitted[name] = true
        if not seen[id] then
            seen[id] = true
            local price = prices[nameOf[id]]
            bySlot[name] = bySlot[name] or {}
            table.insert(bySlot[name], { key = id, kind = "part", value = id, price = price and price[2] or 0,
                label = price and exports["dimmskii-text"]:plainText(price[1]) or nameOf[id] or tostring(id), fits = true, owned = true })
        end
    end
    for slot = 0, 16 do
        local name = getVehicleUpgradeSlotName(slot)
        if bySlot[name] then
            table.sort(bySlot[name], function(a, b) return a.price < b.price end)
            if fitted[name] then table.insert(bySlot[name], 1, removeItem(slot, name)) end
            add({ name = name, rows = bySlot[name] })
        end
    end
    -- Ours: performance parts, a category each; a level replaces the one before it.
    for _, cat in ipairs(vehicles("getTuneOptions") or {}) do
        local items = {}
        if s.base.tune[cat.key] then items[1] = removeItem(cat.key, cat.name) end
        for level, l in ipairs(cat.levels) do
            items[#items + 1] = { key = cat.key .. ":" .. level, kind = "tune", value = { cat.key, level }, label = l.name, price = l.price,
                                  fits = true, owned = s.base.tune[cat.key] == level }
        end
        add({ name = cat.name, rows = items, performance = true })
    end
    -- The tree. Categories the config doesn't name are added to its `rest` pages afterwards.
    local shows, look = showsPaint(s.vehicle), vehicles("getLook", s.vehicle) ~= nil
    local placed, rest = {}, {}
    local function categoryPage(name, label)
        local c = byName[name]
        if not c then return nil end
        placed[name] = true
        return { name = label or name, category = name, rows = c.rows }
    end
    local function colourRow(def)
        local target = def.colour
        local row = { name = def.name, target = target, price = G.colourPrices[target] or G.paintPrice, current = colourOf(s.base, target), fits = true }
        if PAINT[target] and not shows[target] then
            row.fits, row.reason = false, "This vehicle doesn't show that color."
        elseif not PAINT[target] and not look then
            row.fits, row.reason = false, "Not available."
        end
        return row
    end
    local function paintjobPage(def)
        local rows = {}
        local n = paintjobsOf(getElementModel(s.vehicle))
        if n > 0 and s.base.paintjob ~= 3 then rows[1] = removeItem("paintjob", "paint job") end
        for i = 0, n - 1 do
            rows[#rows + 1] = { key = "paintjob:" .. i, kind = "paintjob", value = i, label = "Paint Job " .. (i + 1), price = G.paintPrice, fits = true,
                                owned = s.base.paintjob == i }
        end
        return { name = def.name, rows = rows, fits = n > 0, reason = "No paint jobs for this vehicle." }
    end
    local function page(def)
        local out = { name = def.name, rows = {} }
        for _, entry in ipairs(def) do
            local row
            if type(entry) == "string" then row = categoryPage(entry)
            elseif entry.category then row = categoryPage(entry.category, entry.name)
            elseif entry.colour then row = colourRow(entry)
            elseif entry.paintjobs then row = paintjobPage(entry)
            else row = page(entry) end
            out.rows[#out.rows + 1] = row
        end
        if def.rest then rest.parts = out end
        if def.restPerformance then rest.performance = out end
        return out
    end
    local rows = { repair }
    for _, def in ipairs(G.menus) do rows[#rows + 1] = page(def) end
    for _, c in ipairs(categories) do
        local to = c.performance and rest.performance or rest.parts
        if not placed[c.name] and to then to.rows[#to.rows + 1] = categoryPage(c.name) end
    end
    for i = #rows, 1, -1 do if #rows[i].rows == 0 then table.remove(rows, i) end end
    return { title = s.garage.name, rows = rows }
end

-- Vanilla's spots are points on the ground (set_car_coordinates puts the wheels there); MTA puts a
-- car's centre at the position: dimmskii-player settles it on the floor the driver's client measures.
local function settle(player, vehicle, x, y, z)
    local res = getResourceFromName("dimmskii-player")
    if res and getResourceState(res) == "running" then
        pcall(function() exports["dimmskii-player"]:settle(player, vehicle, x, y, z) end)
    end
end

local function freeDimension()
    local used = {}
    for _, s in pairs(sessions) do used[s.dimension] = true end
    local d = G.dimensionBase
    while used[d] do d = d + 1 end
    return d
end

local function moveVehicle(vehicle, occupants, interior, dimension, x, y, z, heading)
    setElementInterior(vehicle, interior)
    setElementDimension(vehicle, dimension)
    for _, occupant in pairs(occupants) do
        if isElement(occupant) then
            setElementInterior(occupant, interior)
            setElementDimension(occupant, dimension)
        end
    end
    setElementPosition(vehicle, x, y, z + 1.5) -- above the floor until it's settled
    setElementRotation(vehicle, 0, 0, heading)
    setElementVelocity(vehicle, 0, 0, 0)
    setElementAngularVelocity(vehicle, 0, 0, 0)
end

local function enter(player, vehicle, index)
    local garage = G.garages[index]
    if not G.vehicleTypes[getVehicleType(vehicle)] then return say(player, exports["dimmskii-text"]:plainText("MODNO2") or "You cannot mod this vehicle.") end
    if G.exclusive and busy[index] and busy[index] ~= player then return say(player, G.busyText) end
    local s = { garage = garage, index = index, vehicle = vehicle, dimension = freeDimension(), lock = isVehicleLocked(vehicle),
                proof = isVehicleDamageProof(vehicle), occupants = getVehicleOccupants(vehicle), entering = true }
    sessions[player], busy[index] = s, player
    fadeCamera(player, false, 1)
    setTimer(function()
        if sessions[player] ~= s or not isElement(vehicle) then return end
        local i = garage.inside
        moveVehicle(vehicle, s.occupants, garage.interior, s.dimension, i[1], i[2], i[3], i[4])
        setElementFrozen(vehicle, true)
        setVehicleDamageProof(vehicle, true)
        settle(player, vehicle, i[1], i[2], i[3])
        setVehicleLocked(vehicle, true)
        s.base, s.entering = stateOf(vehicle), nil
        markKept(s)
        triggerClientEvent(player, "dimmskii-garage:open", resourceRoot, menuFor(s), false, { paint = CarPalette, lights = vehicles("getLightColours") or {} })
        fadeCamera(player, true, 1)
    end, 1000, 1)
end

-- Out of the garage: what wasn't bought comes off, and the car is back in the doorway facing out.
-- `now`: at once (quitting, the resource stopping), no fade.
local function leave(player, now)
    local s = sessions[player]
    if not s then return end
    sessions[player], busy[s.index], cleared[player] = nil, nil, s.index
    local function out()
        local v, g = s.vehicle, s.garage
        if not isElement(v) then return end
        if s.base then restore(v, s.base) end
        removeElementData(v, "dimmskii:garage")
        moveVehicle(v, s.occupants, 0, 0, g.x, g.y, g.z, g.exit)
        setElementFrozen(v, false)
        setVehicleDamageProof(v, s.proof)
        setVehicleLocked(v, s.lock)
        if isElement(player) then settle(player, v, g.x, g.y, g.z) end
        if isElement(player) then
            triggerClientEvent(player, "dimmskii-garage:close", resourceRoot)
            fadeCamera(player, true, 1)
        end
    end
    if now or not isElement(player) then return out() end
    fadeCamera(player, false, 1)
    setTimer(out, 1000, 1)
end

-- Takes off what the car has in an upgrade slot (value: a number), its paintjob ("paintjob") or a performance
-- category (its key), from `base` (the car's state; nil: just the car, for a try-on). True if there was something.
local function removePart(vehicle, value, base)
    if type(value) == "number" then
        local id = getVehicleUpgradeOnSlot(vehicle, value)
        if not id or id == 0 then return false end
        removeVehicleUpgrade(vehicle, id)
        if base then base.upgrades[id] = nil end
        return true
    elseif value == "paintjob" then
        if getVehiclePaintjob(vehicle) == 3 then return false end
        setVehiclePaintjob(vehicle, 3)
        if base then base.paintjob = 3 end
        return true
    elseif type(value) == "string" then
        local tune = {}
        for k, v in pairs(base and base.tune or vehicles("getTune", vehicle) or {}) do tune[k] = v end
        if not tune[value] then return false end
        tune[value] = nil
        if base then base.tune = tune end
        vehicles("setTuneTable", vehicle, tune)
        return true
    end
    return false
end

-- Trying an item on: kind "part" (ID), "colour" (see askedColour), "paintjob" (0-2),
-- "tune" ({ category, level }), "remove" (see removePart); nil: back to what the car has.
addEvent("dimmskii-garage:preview", true)
addEventHandler("dimmskii-garage:preview", resourceRoot, function(kind, value)
    local s = sessions[client]
    if not s or not s.base then return end
    restore(s.vehicle, s.base)
    if kind == "part" and type(value) == "number" then
        addVehicleUpgrade(s.vehicle, value)
    elseif kind == "colour" then
        local target, colour = askedColour(value)
        if not target then return end
        local colours, look = withColour(s.base, target, colour)
        if PAINT[target] then setVehicleColor(s.vehicle, unpack(colours)) else vehicles("setLook", s.vehicle, look) end
    elseif kind == "paintjob" and type(value) == "number" then
        setVehiclePaintjob(s.vehicle, value)
    elseif kind == "tune" and type(value) == "table" then
        local tune = {}
        for k, v in pairs(s.base.tune) do tune[k] = v end
        tune[tostring(value[1])] = tonumber(value[2])
        vehicles("setTuneTable", s.vehicle, tune)
    elseif kind == "remove" then
        removePart(s.vehicle, value)
    end
end)

addEvent("dimmskii-garage:buy", true)
addEventHandler("dimmskii-garage:buy", resourceRoot, function(kind, value)
    local s = sessions[client]
    if not s or not s.base then return end
    local v, base = s.vehicle, s.base
    if kind == "remove" then
        restore(v, base)
        if not removePart(v, value, base) then return end
        base.upgrades = stateOf(v).upgrades
        markKept(s)
        say(client, "Removed.", true)
        return triggerClientEvent(client, "dimmskii-garage:open", resourceRoot, menuFor(s), true)
    end
    local price, target, colour
    if kind == "part" then
        local name = nameOf[value]
        local p = name and prices[name]
        if not p then return end
        if not fitsOf(v)[value] then return say(client, exports["dimmskii-text"]:plainText("MODNO2") or "You cannot mod this vehicle.") end
        if base.upgrades[value] then return say(client, exports["dimmskii-text"]:plainText("CLTHNO2") or "You have already bought this item!") end
        price = p[2]
    elseif kind == "colour" then
        target, colour = askedColour(value)
        if not target or PAINT[target] and not showsPaint(v)[target] then return end
        if sameColour(colourOf(base, target), colour) then
            return say(client, PAINT[target] and exports["dimmskii-text"]:plainText("COLORNO") or "It's already this color.")
        end
        price = colour and (G.colourPrices[target] or G.paintPrice) or 0
    elseif kind == "paintjob" then
        price = G.paintPrice
    elseif kind == "repair" then
        if not isVehicleDamaged(v) then return say(client, "Nothing to repair.") end
        price = SprayConfig.price
    elseif kind == "tune" and type(value) == "table" then
        local cat, level = tostring(value[1]), tonumber(value[2])
        for _, c in ipairs(vehicles("getTuneOptions") or {}) do
            if c.key == cat and c.levels[level] then price = c.levels[level].price end
        end
        if not price then return end
        if base.tune[cat] == level then return say(client, exports["dimmskii-text"]:plainText("CLTHNO2") or "You have already bought this item!") end
    else
        return
    end
    if getPlayerMoney(client) < price then return say(client, exports["dimmskii-text"]:plainText("SHOPNO") or "You don't have enough money to buy this item.") end
    restore(v, base)
    if kind == "part" then
        if not addVehicleUpgrade(v, value) then return say(client, exports["dimmskii-text"]:plainText("MODNO2") or "You cannot mod this vehicle.") end
        -- A part in a slot replaces the one there.
        base.upgrades = stateOf(v).upgrades
    elseif kind == "colour" then
        base.colours, base.look = withColour(base, target, colour)
        if PAINT[target] then setVehicleColor(v, unpack(base.colours)) else vehicles("setLook", v, base.look) end
    elseif kind == "repair" then
        fixVehicle(v)
    elseif kind == "tune" then
        base.tune[tostring(value[1])] = tonumber(value[2])
        vehicles("setTuneTable", v, base.tune)
    else
        local n = paintjobsOf(getElementModel(v))
        if type(value) ~= "number" or value < 0 or value >= n then return end
        if base.paintjob == value then return say(client, exports["dimmskii-text"]:plainText("CLTHNO2") or "You have already bought this item!") end
        setVehiclePaintjob(v, value)
        base.paintjob = value
    end
    takePlayerMoney(client, price)
    markKept(s)
    say(client, price > 0 and ("Bought for $%d."):format(price) or "Back to standard.", true)
    triggerClientEvent(client, "dimmskii-garage:open", resourceRoot, menuFor(s), true)
end)

addEvent("dimmskii-garage:leave", true)
addEventHandler("dimmskii-garage:leave", resourceRoot, function() leave(client) end)

-- Doorways: a driver stopped in one is taken in. Coming back out lands you in it, so you're only
-- taken in again once you've been out in the world and off it.
setTimer(function()
    for _, player in ipairs(getElementsByType("player")) do
        local v = getPedOccupiedVehicle(player)
        if v and not sessions[player] and getVehicleOccupant(v, 0) == player and getElementDimension(v) == 0 and getElementInterior(v) == 0 then
            local x, y, z = getElementPosition(v)
            local inDoorway
            for i, g in ipairs(G.garages) do
                if getDistanceBetweenPoints2D(x, y, g.x, g.y) < G.radius and math.abs(z - g.z) < 3 then inDoorway = i end
            end
            if cleared[player] and cleared[player] ~= inDoorway then cleared[player] = nil end
            if inDoorway and cleared[player] ~= inDoorway then
                local vx, vy, vz = getElementVelocity(v)
                if (vx * vx + vy * vy + vz * vz) ^ 0.5 < G.stoppedSpeed then enter(player, v, inDoorway) end
            end
        end
    end
end, 250, 0)

addEventHandler("onPlayerQuit", root, function() leave(source, true) cleared[source] = nil end)
addEventHandler("onPlayerWasted", root, function() leave(source, true) end)
addEventHandler("onVehicleExplode", root, function()
    for player, s in pairs(sessions) do if s.vehicle == source then leave(player, true) end end
end)
addEventHandler("onElementDestroy", root, function()
    if getElementType(source) ~= "vehicle" then return end
    for player, s in pairs(sessions) do if s.vehicle == source then leave(player, true) end end
end)
addEventHandler("onResourceStop", resourceRoot, function()
    for player in pairs(sessions) do leave(player, true) end
end)

addEventHandler("onResourceStart", resourceRoot, function()
    loadStock()
    local m = G.marker
    for i, g in ipairs(G.garages) do
        setElementData(resourceRoot, "dimmskii:map:modgarage:" .. i, { category = "modgarage", x = g.x, y = g.y, z = g.z }, false)
        -- The door stays up, and the spot to stop on is marked.
        if g.door then setGarageOpen(g.door, true) end
        -- Where to stop to be taken in.
        createMarker(g.x, g.y, g.z - 0.6, "cylinder", m.size, m.colour[1], m.colour[2], m.colour[3], m.colour[4])
    end
end)

-- Console-only: stock and prices load, every part resolves to an ID, and a test car's menu builds.
addCommandHandler("garagetest", function(source)
    if getElementType(source) ~= "console" then return end
    local missing, counts = {}, {}
    for shop, names in pairs(stock) do
        counts[#counts + 1] = shop .. " " .. #names
        for _, n in ipairs(names) do if not CarModIds[n] or not prices[n] then missing[#missing + 1] = n end end
    end
    table.sort(counts)
    local car = createVehicle(536, 0, 0, -50) -- Blade (a lowrider)
    local cop = createVehicle(596, 5, 0, -50) -- police car
    local s = { garage = G.garages[4], vehicle = car, base = stateOf(car) }
    local m = menuFor(s)
    local fit, total = 0, 0
    local outline, at = {}, {} -- each page's rows, in words; and by name
    local function walk(page, path)
        local names = {}
        for _, r in ipairs(page.rows) do
            if r.kind then
                total = total + 1
                if r.fits then fit = fit + 1 end
            else
                names[#names + 1] = r.name .. (r.fits == false and " (grey)" or "")
                at[path .. r.name] = r
            end
        end
        if #names > 0 then outline[#outline + 1] = (path == "" and "menu" or path) .. ": " .. table.concat(names, ", ") end
        for _, r in ipairs(page.rows) do if r.rows then walk(r, path .. r.name .. " > ") end end
    end
    walk(m, "")
    for _, line in ipairs(outline) do outputServerLog("[garagetest] " .. line) end
    local roots = {}
    for i, r in ipairs(m.rows) do roots[i] = r.name end
    local menusOk = table.concat(roots, "|"):gsub("^Repair|", "") == "Body|Wheels|Performance|Lights|Paint Job & Color"
        and at["Wheels > Wheel Type"] ~= nil and at["Wheels > Wheel Color"] ~= nil and at["Lights > Lights Color > Headlights"] ~= nil
        and at["Lights > Lights Color > Taillights"] ~= nil and at["Paint Job & Color > Color 2"].fits and at["Paint Job & Color > Paint Job"].fits
        and at["Performance > Tyre armour"] ~= nil and at["Body > Wheels"] == nil
    -- The police car has no paintjobs: greyed out. An added car that only shows one colour: Color 2 greyed out.
    local paintRows = {}
    for _, r in ipairs(menuFor({ garage = G.garages[1], vehicle = cop, base = stateOf(cop) }).rows) do
        if r.name == "Paint Job & Color" then paintRows = r.rows end
    end
    menusOk = menusOk and paintRows[3] and paintRows[3].fits == false
    local adder = engineGetModelIDFromName("adder")
    if adder then
        local one = createVehicle(adder, 15, 0, -50)
        menusOk = menusOk and showsPaint(one).primary and not showsPaint(one).secondary
        destroyElement(one)
    end
    -- Colours: a light colour goes on, and restoring the car takes it off; nonsense is refused.
    local target, colour = askedColour({ "tail", 6 })
    local _, look = withColour(s.base, target, colour)
    vehicles("setLook", car, look)
    local on = sameLook(vehicles("getLook", car) or {}, look) and not sameLook(look, s.base.look)
    restore(car, s.base)
    local coloursOk = on and sameLook(vehicles("getLook", car) or {}, s.base.look) and not askedColour({ "primary", 0 })
        and not askedColour({ "boot", 1 }) and not askedColour({ "head", 9999 }) and askedColour({ "wheel", 0 }) == "wheel"
    outputServerLog(("[garagetest] menu tree as configured: %s; light colours on and off: %s"):format(tostring(menusOk), tostring(coloursOk)))
    menusOk = menusOk and coloursOk
    local copFits = 0
    for _, id in ipairs(getVehicleCompatibleUpgrades(cop)) do if id == 1087 or id == 1010 or id == 1025 then copFits = copFits + 1 end end
    -- Spoilers only where the model has somewhere to put one: a Sentinel takes the Win, a police car none.
    local sentinel = createVehicle(405, 10, 0, -50)
    local spoilersOk = fitsOf(sentinel)[1001] == true and not fitsOf(cop)[1001] and not fitsOf(car)[1000]
    destroyElement(sentinel)
    destroyElement(car)
    destroyElement(cop)
    outputServerLog(("[garagetest] stock: %s; unresolved: %s"):format(table.concat(counts, ", "), #missing == 0 and "none" or table.concat(missing, " ")))
    outputServerLog(("[garagetest] Blade at Loco Low Co.: %d of %d items fit; police car takes hydraulics, nitro, wheels: %s; spoilers by model: %s")
        :format(fit, total, copFits == 3 and "yes" or "no", spoilersOk and "yes" or "no"))
    outputServerLog("[garagetest] " .. ((#missing == 0 and fit > 0 and copFits == 3 and spoilersOk and menusOk) and "PASS" or "FAIL"))
end)
