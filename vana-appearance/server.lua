-- Players' looks (an in-game test so far: docs/appearance.md): element data `vana:appearance` on the player,
-- { face, skin, cut, cutColour, beard, beardColour }, ids from config/appearance.lua; clients draw it
-- (client.lua). Kept only while this resource runs.
local C = AppearanceConfig
local kept = {} -- serial -> look

-- A look with only things there are; anything else is the default's.
local function clean(look)
    look = type(look) == "table" and look or {}
    local function pick(list, value, default, none)
        return (value == none and none) or (type(value) == "string" and appearanceEntry(list, value) and value) or default
    end
    local d = C.default
    return { face = pick("faces", look.face, d.face), skin = pick("skins", look.skin, d.skin, "own"), cut = pick("cuts", look.cut, d.cut),
        cutColour = pick("colours", look.cutColour, d.cutColour), beard = pick("beards", look.beard, d.beard, "none"),
        beardColour = pick("colours", look.beardColour, d.beardColour) }
end

local function allowed(player) return hasObjectPermissionTo(player, "command.appearance", false) end

-- Restricted: an admin's test for now.
addCommandHandler("appearance", function(player)
    if getElementType(player) ~= "player" then return end
    if getElementModel(player) ~= 0 then return outputChatBox("Only CJ has an appearance to change.", player, 255, 200, 120) end
    triggerClientEvent(player, "vana-appearance:menu", resourceRoot)
end, true)

addEvent("vana-appearance:set", true)
addEventHandler("vana-appearance:set", resourceRoot, function(look)
    if not allowed(client) then return end
    look = look and clean(look) or nil
    kept[getPlayerSerial(client)] = look
    if look then setElementData(client, "vana:appearance", look) else removeElementData(client, "vana:appearance") end
end)

-- A client is ready: the faces that aren't in the resource's files, and the look it had.
addEvent("vana-appearance:hello", true)
addEventHandler("vana-appearance:hello", resourceRoot, function()
    for _, f in ipairs(C.faces) do
        if f.sent and fileExists(f.file) then
            local file = fileOpen(f.file, true)
            local data = fileRead(file, fileGetSize(file))
            fileClose(file)
            triggerLatentClientEvent(client, "vana-appearance:face", 500000, false, resourceRoot, f.id, data)
        end
    end
    local look = kept[getPlayerSerial(client)]
    if look then setElementData(client, "vana:appearance", look) end
end)

addEventHandler("onResourceStop", resourceRoot, function()
    for _, player in ipairs(getElementsByType("player")) do removeElementData(player, "vana:appearance") end
end)

-- Console-only: every file named in the config is there, and looks are checked.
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
    for _, f in ipairs(C.faces) do if not f.sent then need(f.file) end end
    need("mods/body/player_torso.txd")
    local d = clean({ face = "nobody", skin = 5, cut = "mohawk", beard = "none", beardColour = "pink" })
    local looks = d.face == C.default.face and d.skin == "own" and d.cut == "mohawk" and d.beard == "none" and d.beardColour == "pink"
    outputServerLog(("[appearancetest] %d cuts, %d faces, %d beards, files missing: %s; looks checked: %s; CJ's own face here: %s"):format(#C.cuts, #C.faces, #C.beards,
        #missing == 0 and "none" or table.concat(missing, ", "), tostring(looks), tostring(fileExists("local/face_cj.png"))))
    outputServerLog("[appearancetest] " .. (#missing == 0 and looks and "PASS" or "FAIL"))
end)
