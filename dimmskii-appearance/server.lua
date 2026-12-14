-- Players' looks (docs/appearance.md): { face, skin, cut, cutColour, beard, beardColour }, ids from
-- config/appearance.lua. The face and the skin colour are rolled at random the first time a player is seen,
-- and stay until their save is wiped; the barber (dimmskii-shops) changes the rest. Saved in the player's
-- record (dimmskii-player). What's drawn is element data `dimmskii:appearance` (client.lua): the saved look, or
-- what's being tried on.
local C = AppearanceConfig
local PARTS = { face = "faces", skin = "skins", cut = "cuts", cutColour = "colours", beard = "beards", beardColour = "colours" }
local NONE = { skin = "own", beard = "none" } -- a part's value that isn't in its list
local looks = {} -- player -> saved look

math.randomseed(getRealTime().timestamp + getTickCount())

-- A look with only things there are; anything else is the default's.
local function clean(look)
    look = type(look) == "table" and look or {}
    local out = {}
    for part, list in pairs(PARTS) do
        local v = look[part]
        out[part] = type(v) == "string" and (v == NONE[part] or appearanceEntry(list, v)) and v or C.default[part]
    end
    return out
end

local function with(look, changes)
    local out = {}
    for k, v in pairs(look) do out[k] = v end
    for k, v in pairs(changes or {}) do out[k] = v end
    return clean(out)
end

-- A face and a skin colour, each from everything there is here (CJ's own face: if its file is).
local function roll()
    local faces, skins = {}, { "own" }
    for _, f in ipairs(C.faces) do
        if not f.retail or exports["dimmskii-lib"]:gameFileExists(f.file) then faces[#faces + 1] = f.id end
    end
    for _, s in ipairs(C.skins) do skins[#skins + 1] = s.id end
    return { face = faces[math.random(#faces)], skin = skins[math.random(#skins)] }
end

-- What a part can be, in order: { id, name }.
function getChoices(part)
    local out = {}
    for _, e in ipairs(C[PARTS[part] or ""] or {}) do out[#out + 1] = { id = e.id, name = e.name } end
    return out
end

function getLook(player) return looks[player] end

-- Changes parts of a player's look (a table of part -> id), for good.
function setLook(player, changes)
    if not looks[player] then return false end
    looks[player] = with(looks[player], changes)
    setElementData(player, "dimmskii:appearance", looks[player])
    return exports["dimmskii-player"]:setAppearance(player, looks[player])
end

-- Shows the player's look with parts changed, without keeping it; no changes: as it's saved.
function showLook(player, changes)
    if not looks[player] then return false end
    return setElementData(player, "dimmskii:appearance", with(looks[player], changes))
end

-- Whether a part would show on the player as they are; false and why not.
function canWear(player, part, id)
    local look = looks[player]
    if not look then return false, "Not now." end
    local cut, beard = appearanceEntry("cuts", look.cut), part == "beard" and appearanceEntry("beards", id)
    if part == "cutColour" and cut.bald and not cut.mesh then return false, "You have no hair to color." end
    if part == "beardColour" and look.beard == "none" then return false, "You have no facial hair to color." end
    if beard and beard.model and getPedClothes(player, 17) then return false, "That doesn't fit with your suit." end
    if beard and not beard.model and cut.face then return false, "That doesn't go with your haircut." end
    return true
end

-- The player's look from their record, or a new one for a player who has none.
local function load(player)
    if not isElement(player) then return end
    if not looks[player] then
        local loaded, saved = exports["dimmskii-player"]:getAppearance(player)
        if not loaded then return setTimer(load, 1000, 1, player) end
        if saved then
            looks[player] = clean(saved)
        else
            looks[player] = clean(roll())
            -- A haircut of the game's they already had.
            local worn = getPedClothes(player, 1)
            if worn and appearanceEntry("cuts", worn:lower()) then looks[player].cut = worn:lower() end
            exports["dimmskii-player"]:setAppearance(player, looks[player])
        end
    end
    setElementData(player, "dimmskii:appearance", looks[player])
end

-- A client is ready to draw.
addEvent("dimmskii-appearance:hello", true)
addEventHandler("dimmskii-appearance:hello", resourceRoot, function() load(client) end)

addEventHandler("onPlayerQuit", root, function() looks[source] = nil end)

addEventHandler("onResourceStop", resourceRoot, function()
    for _, player in ipairs(getElementsByType("player")) do removeElementData(player, "dimmskii:appearance") end
end)

-- The admins' menu (client.lua): changes anything, the face and skin too.
local function allowed(player) return hasObjectPermissionTo(player, "command.appearance", false) end

addCommandHandler("appearance", function(player)
    if getElementType(player) ~= "player" then return end
    if getElementModel(player) ~= 0 then return outputChatBox("Only CJ has an appearance to change.", player, 255, 200, 120) end
    if looks[player] then triggerClientEvent(player, "dimmskii-appearance:menu", resourceRoot, looks[player]) end
end, true)

addEvent("dimmskii-appearance:set", true)
addEventHandler("dimmskii-appearance:set", resourceRoot, function(look)
    if allowed(client) and type(look) == "table" then setLook(client, look) end
end)

addEvent("dimmskii-appearance:roll", true)
addEventHandler("dimmskii-appearance:roll", resourceRoot, function()
    if not allowed(client) or not setLook(client, roll()) then return end
    triggerClientEvent(client, "dimmskii-appearance:menu", resourceRoot, looks[client])
end)

-- Console-only: every file named in the config is there, and looks are checked and rolled right.
addCommandHandler("appearancetest", function(source)
    if getElementType(source) ~= "console" then return end
    local missing = {}
    local function need(path) if not fileExists(path) then missing[#missing + 1] = path end end
    for _, c in ipairs(C.cuts) do
        need("mods/cuts/" .. c.model .. ".dff")
        if not c.bald then need("mods/hair/" .. (c.picture or c.id) .. ".png") end
        for _, extra in pairs({ c.mesh, c.own }) do need("mods/hair/" .. extra .. ".png") end
        if c.face then need(c.face.file) end
    end
    for _, b in ipairs(C.beards) do
        need("mods/facial/" .. b.id .. ".png")
        if b.model then need("mods/cuts/" .. b.model .. ".dff") end
    end
    for _, f in ipairs(C.faces) do if not f.retail then need(f.file) end end
    need("mods/body/player_torso.txd")
    -- Models fill whole 2048-byte sectors: the game reads to the end of the last one, and crashes if the file doesn't.
    local short = {}
    for _, list in ipairs({ C.cuts, C.beards }) do
        for _, e in ipairs(list) do
            local file = e.model and fileOpen("mods/cuts/" .. e.model .. ".dff", true)
            if file then
                if fileGetSize(file) % 2048 ~= 0 then short[#short + 1] = e.model end
                fileClose(file)
            end
        end
    end
    local d = clean({ face = "nobody", skin = 5, cut = "mohawk", beard = "none", beardColour = "pink" })
    local checked = d.face == C.default.face and d.skin == "own" and d.cut == "mohawk" and d.beard == "none" and d.beardColour == "pink"
    -- Rolls: always something there is, and everything there is comes up.
    local ownFace = exports["dimmskii-lib"]:gameFileExists("face_cj.png")
    local pairsSeen, count = {}, 0
    for _ = 1, 2000 do
        local r = roll()
        local whole = clean(r)
        checked = checked and whole.face == r.face and whole.skin == r.skin and (ownFace or r.face ~= "cj")
        local key = r.face .. "/" .. r.skin
        if not pairsSeen[key] then pairsSeen[key], count = true, count + 1 end
    end
    local all = (ownFace and #C.faces or #C.faces - 1) * (#C.skins + 1)
    checked = checked and count == all
    outputServerLog(("[appearancetest] %d cuts, %d faces, %d beards, files missing: %s; looks checked: %s; rolls: %d of %d faces and skins; CJ's own face here: %s")
        :format(#C.cuts, #C.faces, #C.beards, #missing == 0 and "none" or table.concat(missing, ", "), tostring(checked), count, all, tostring(ownFace)))
    if #short > 0 then outputServerLog("[appearancetest] models not padded to 2048 bytes: " .. table.concat(short, ", ")) end
    outputServerLog("[appearancetest] " .. (#missing == 0 and #short == 0 and checked and "PASS" or "FAIL"))
end)
