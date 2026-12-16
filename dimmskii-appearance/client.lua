-- Draws players' looks (`dimmskii:appearance`, server.lua). The haircut's model is put on as clothes of
-- our own (the hair slot, on this client: the server only knows the game's); what's on it is a shader on the
-- head's picture (head.fx). The skin colour goes on the body the same way (body.fx), which needs
-- our grey body in place of the game's: one for every CJ, so from the first look seen, every CJ's
-- body is coloured by us, with the colour of the game's own CJ unless they have a look.
local C = AppearanceConfig
local HAIR_SLOT, SUIT_SLOT, HEAD = 1, 17, "va_head"
-- The game's cuts go on as one of the game's own pairs (texture, model): SA:O only takes a pair it lists, and it lists
-- ours (va_head with our models) and the game's, never va_head with a model of the game's. The texture doesn't show:
-- head.fx draws our picture over the head whatever it was built from.
local GAME_TEXTURE = { head = "bald", highafro = "highafro", wedge = "wedge", slope = "slope", jheri = "jhericurl", cornrows = "cornrows",
    tramline = "tramline", groovecut = "groovecut", mohawk = "mohawk", afro = "afro", flattop = "flattop", elvishair = "elvishair" }
local function cutTexture(cut) return cut.game and GAME_TEXTURE[cut.model] or HEAD end
local dressed = {}   -- ped -> { sign, shaders = { ... }, hair = { texture, model } before ours }
local textures = {}  -- path -> texture (false: there's none)
local files = {}     -- TXDs and DFFs in use: the game reads them from here
local ready          -- our models and body are in the game
local showSkin = false

local function texture(path)
    if not textures[path] then textures[path] = dxCreateTexture(path) or nil end
    return textures[path]
end

-- A face's picture: one of ours, or one from dimmskii-retaildata; nil while that isn't running here,
-- false when it doesn't have it.
local function faceTexture(face)
    if not face.retail then return texture(face.file) or false end
    local path = ":dimmskii-retaildata/data/" .. face.file
    if textures[path] == nil then
        local res = getResourceFromName("dimmskii-retaildata")
        if not res or getResourceState(res) ~= "running" then return nil end
        textures[path] = fileExists(path) and dxCreateTexture(path) or false
    end
    return textures[path]
end

local function prepare()
    if ready ~= nil then return ready end
    ready = false
    local txd = engineLoadTXD("mods/cuts/" .. HEAD .. ".txd")
    if not txd or not engineAddClothingTXD(txd, HEAD .. ".txd") then
        outputDebugString("dimmskii-appearance: the game took no more clothes", 1)
        return false
    end
    files[#files + 1] = txd
    local seen = {}
    for _, cut in ipairs(C.cuts) do
        if cut.game then
            seen[cut.model] = true -- the game's own pair (cutTexture)
        elseif not seen[cut.model] then
            seen[cut.model] = true
            local dff = engineLoadDFF("mods/cuts/" .. cut.model .. ".dff")
            if dff and engineAddClothingModel(dff, cut.model .. ".dff") then
                files[#files + 1] = dff
                addClothingModel(HEAD, cut.model, HAIR_SLOT) -- false if it's still listed from a run before
            else
                outputDebugString("dimmskii-appearance: " .. cut.model .. ".dff wasn't taken", 2)
            end
        end
    end
    for _, beard in ipairs(C.beards) do
        local dff = beard.model and engineLoadDFF("mods/cuts/" .. beard.model .. ".dff")
        if dff and engineAddClothingModel(dff, beard.model .. ".dff") then
            files[#files + 1] = dff
            addClothingModel(HEAD, beard.model, SUIT_SLOT)
        elseif beard.model then
            outputDebugString("dimmskii-appearance: " .. beard.model .. ".dff wasn't taken", 2)
        end
    end
    local body = engineLoadTXD("mods/body/player_torso.txd")
    if body and engineImportTXD(body, "player_torso") then files[#files + 1] = body
    else outputDebugString("dimmskii-appearance: the body picture wasn't taken", 2) end
    ready = true
    return true
end

local function undress(ped)
    local d = dressed[ped]
    if not d then return end
    dressed[ped] = nil
    for _, shader in ipairs(d.shaders) do if isElement(shader) then destroyElement(shader) end end
    if d.hair and isElement(ped) and getElementModel(ped) == 0 then
        addPedClothes(ped, d.hair[1], d.hair[2], HAIR_SLOT)
        if getPedClothes(ped, SUIT_SLOT) == HEAD then removePedClothes(ped, SUIT_SLOT) end
    end
end

-- A beard's own piece, on or off; a suit (the same slot) stays.
local function wearBeard(ped, model)
    local texture0, worn = getPedClothes(ped, SUIT_SLOT)
    if texture0 and texture0 ~= HEAD then return false end
    if worn == model or not worn and not model then return model ~= nil end
    if worn then removePedClothes(ped, SUIT_SLOT) end
    if model then addPedClothes(ped, HEAD, model, SUIT_SLOT) end
    return model ~= nil
end

local function rgb(shader, name, c) dxSetShaderValue(shader, name, c[1] / 255, c[2] / 255, c[3] / 255) end

local function dress(ped, look, sign)
    local before = dressed[ped]
    local hair = before and before.hair
    for _, shader in ipairs(before and before.shaders or {}) do if isElement(shader) then destroyElement(shader) end end
    local d = { sign = sign, hair = hair, shaders = {} }
    dressed[ped] = d
    local function shade(file, name)
        local shader = dxCreateShader(file, 0, 0, false, "ped")
        if shader then
            d.shaders[#d.shaders + 1] = shader
            engineApplyShaderToWorldTexture(shader, name, ped)
        end
        return shader
    end
    local cut = look and appearanceEntry("cuts", look.cut)
    local face = look and appearanceEntry("faces", look.face) or C.faces[1]
    local skin = look and appearanceEntry("skins", look.skin)
    local tone = skin and skin.colour or face.tone

    local body = shade("body.fx", "cj_ped_torso")
    if body then
        rgb(body, "gSkin", tone)
        dxSetShaderValue(body, "gMarker", C.body.marker)
        dxSetShaderValue(body, "gGrey", C.body.grey)
        dxSetShaderValue(body, "gShow", showSkin and 1 or 0)
    end
    if not look then return end

    local wornTexture, wornModel = getPedClothes(ped, HAIR_SLOT)
    if not d.hair then d.hair = { wornTexture or "player_face", wornModel or "head" } end
    if wornTexture ~= cutTexture(cut) or wornModel ~= cut.model then addPedClothes(ped, cutTexture(cut), cut.model, HAIR_SLOT) end
    local beard = appearanceEntry("beards", look.beard)
    local beardColour = appearanceEntry("colours", look.beardColour).colour
    if wearBeard(ped, beard and beard.model) then
        local picture = texture("mods/facial/" .. beard.id .. ".png")
        local shader = picture and shade("beard.fx", "cj_ped_extra*")
        if shader then
            dxSetShaderValue(shader, "gBeard", picture)
            rgb(shader, "gBeardColour", beardColour)
        end
    end

    local facePicture = faceTexture(face)
    if not facePicture then return end -- CJ's own isn't here (yet): again when it is
    local head = shade("head.fx", "cj_ped_head")
    if not head then return end
    dxSetShaderValue(head, "gFace", facePicture)
    dxSetShaderValue(head, "gLight", face.light)
    if skin then
        rgb(head, "gSkin", tone)
        dxSetShaderValue(head, "gSkinOn", 1)
    end
    rgb(head, "gHairColour", appearanceEntry("colours", look.cutColour).colour)
    rgb(head, "gBeardColour", beardColour)
    local function layer(name, path)
        local picture = texture(path)
        if not picture then return end
        dxSetShaderValue(head, "g" .. name, picture)
        if name ~= "Mesh" then dxSetShaderValue(head, "g" .. name .. "On", 1) end
    end
    if not cut.bald then layer("Hair", "mods/hair/" .. (cut.picture or cut.id) .. ".png") end
    if cut.mesh then layer("Mesh", "mods/hair/" .. cut.mesh .. ".png") end
    if cut.own then layer("Own", "mods/hair/" .. cut.own .. ".png") end
    if beard and not beard.model then layer("Beard", "mods/facial/" .. beard.id .. ".png") end
end

-- Clothes change without an event (a hair of the server's put back over ours), so it's all compared
-- a few times a second.
local function check(ped)
    if getElementModel(ped) ~= 0 then return undress(ped) end
    local look = getElementData(ped, "dimmskii:appearance")
    look = type(look) == "table" and appearanceEntry("cuts", look.cut) and look or nil
    if not look and not ready then return end
    if not prepare() then return end
    if not look and dressed[ped] and dressed[ped].hair then undress(ped) end
    local _, model = getPedClothes(ped, HAIR_SLOT)
    local face = look and appearanceEntry("faces", look.face)
    local function signNow()
        local suit, piece = getPedClothes(ped, SUIT_SLOT)
        return toJSON({ look or false, look and model or false, look and suit or false, look and piece or false, showSkin,
            face and faceTexture(face) and true or false })
    end
    local sign = signNow()
    if dressed[ped] and dressed[ped].sign == sign then return end
    dress(ped, look, sign)
    -- The sign as it is now that our cut is on, or the next look at it would see a change.
    if look then
        _, model = getPedClothes(ped, HAIR_SLOT)
        dressed[ped].sign = signNow()
    end
end

setTimer(function()
    check(localPlayer)
    for _, kind in ipairs({ "player", "ped" }) do
        for _, ped in ipairs(getElementsByType(kind, root, true)) do if ped ~= localPlayer then check(ped) end end
    end
end, 200, 0)

addEventHandler("onClientElementStreamOut", root, function() if dressed[source] then undress(source) end end)
addEventHandler("onClientElementDestroy", root, function() if dressed[source] then undress(source) end end)

addEventHandler("onClientResourceStart", resourceRoot, function() triggerServerEvent("dimmskii-appearance:hello", resourceRoot) end)

-- The admins' menu (/appearance): every choice changes in place, shows at once and is kept.
local MC = exports["dimmskii-controls"]
local menu = MC:createMenu{ title = "Appearance", x = 40, y = 120, width = 420, rows = 14 }
local look, before, view, shirt, ownShirt = nil, nil, "face", "own", nil
local SHIRTS = { none = { "player_torso", "torso" }, vest = { "vest", "vest" }, tshirt = { "tshirtwhite", "tshirt" }, jacket = { "hoodyAblack", "hoodyA" } }

local function choicesOf(list, first)
    local out = { first }
    for _, e in ipairs(C[list]) do
        if not e.retail or faceTexture(e) then out[#out + 1] = { e.name, e.id } end
    end
    return out
end

local function rows()
    local colours = choicesOf("colours")
    return {
        { id = "face", label = "Face", choices = choicesOf("faces"), value = look.face },
        { id = "skin", label = "Skin color", choices = choicesOf("skins", { "The face's own", "own" }), value = look.skin },
        { id = "cut", label = "Haircut", choices = choicesOf("cuts"), value = look.cut },
        { id = "cutColour", label = "Hair color", choices = colours, value = look.cutColour },
        { id = "beard", label = "Facial hair", choices = choicesOf("beards", { "None", "none" }), value = look.beard },
        { id = "beardColour", label = "Facial hair color", choices = colours, value = look.beardColour },
        { id = "roll", label = "Roll a new face and skin" },
        { id = "off", label = "Back to how I was" },
        { heading = "To look at it" },
        { id = "view", label = "Camera", choices = { { "Face", "face" }, { "Back of the head", "back" }, { "Body", "body" } }, value = view },
        { id = "shirt", label = "Shirt (only you see it)", choices = { { "Your own", "own" }, { "None", "none" }, { "Vest", "vest" },
            { "T-shirt", "tshirt" }, { "Hoody", "jacket" } }, value = shirt },
        { id = "show", label = "Show skin in green", choices = { { "No", false }, { "Yes", true } }, value = showSkin },
    }
end

local function wearShirt()
    if not ownShirt then return end
    local s = SHIRTS[shirt] or ownShirt
    addPedClothes(localPlayer, s[1], s[2], 0)
end

addEvent("dimmskii-appearance:menu", true)
addEventHandler("dimmskii-appearance:menu", resourceRoot, function(now)
    look = now
    -- Already open: it was changed for us (rolled).
    if MC:isMenuOpen(menu) then return MC:setMenuItems(menu, rows(), (MC:getMenuSelected(menu))) end
    before = {}
    for k, v in pairs(now) do before[k] = v end
    local texture0, model0 = getPedClothes(localPlayer, 0)
    ownShirt, shirt = { texture0 or "player_torso", model0 or "torso" }, "own"
    MC:setMenuHint(menu, "Left/Right: change   Backspace: done")
    MC:setMenuItems(menu, rows(), 1)
    MC:openMenu(menu)
end)

addEventHandler("onClientDimmskiiMenuChange", menu, function(_, value, id)
    if id == "view" then view = value
    elseif id == "shirt" then shirt = value wearShirt()
    elseif id == "show" then showSkin = value
    else
        look[id] = value
        triggerServerEvent("dimmskii-appearance:set", resourceRoot, look)
    end
end, false)

addEventHandler("onClientDimmskiiMenuRun", menu, function(_, id)
    if id == "roll" then return triggerServerEvent("dimmskii-appearance:roll", resourceRoot) end
    if id ~= "off" then return end
    triggerServerEvent("dimmskii-appearance:set", resourceRoot, before)
    MC:closeMenu(menu)
end, false)

local function done()
    shirt = "own"
    wearShirt()
    ownShirt, showSkin = nil, false
    setCameraTarget(localPlayer)
end
addEventHandler("onClientDimmskiiMenuClose", menu, done, false)

-- The camera where the choice shows: in front of the face, behind it, or on the whole upper body.
addEventHandler("onClientPreRender", root, function()
    if not ownShirt then return end
    local x, y, z = getPedBonePosition(localPlayer, 8)
    if not x then return end
    local _, _, r = getElementRotation(localPlayer)
    local a = math.rad(r) + (view == "back" and math.pi + 0.5 or 0.35)
    local distance, up = view == "body" and 1.9 or 0.75, view == "body" and -0.3 or 0.05
    setCameraMatrix(x - math.sin(a) * distance, y + math.cos(a) * distance, z + up + 0.05, x, y, z + up, 0, 60)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if ownShirt then done() end
    for ped in pairs(dressed) do undress(ped) end
end)
