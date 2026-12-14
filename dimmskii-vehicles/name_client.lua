-- The vehicle name, ours in place of GTA's (hidden): the game names a car by the model it's built
-- from, so an added model said its vanilla parent's name. Ours reads the name from names.lua (the
-- server's "dimmskii:vehicleNames") and draws it as vanilla's CHud::DrawVehicleName does: the game's own
-- menu font through SA:O's native text, green, right-aligned above the radar at the bottom right
-- (script space 608, 344), fading in over 1 s, shown 3 s, fading out over 1 s; a new name while one
-- shows fades that one out first. Shown on getting into any seat, gone at once on getting out.
local FADE_MS, SHOW_MS = 1000, 3000
local GREEN = { 54, 104, 44 } -- HUD_COLOUR_GREEN
local X, Y = 608, 344          -- SCREEN_STRETCH_FROM_RIGHT(32), SCREEN_STRETCH_FROM_BOTTOM(104) in 640 x 448

local state = "none" -- none, fadeIn, show, fadeOut, switch
local shown, pending -- the name drawn, the one to draw next
local fade, showFor = 0, 0
local textHandle, drawHandle, failed

local function nameOf(vehicle)
    local names = getElementData(resourceRoot, "dimmskii:vehicleNames")
    local model = getElementModel(vehicle)
    return type(names) == "table" and names[model] or getVehicleNameFromModel(model) or ""
end

-- GTA's text takes ASCII and its own tokens only.
local function clean(s) return (tostring(s):gsub("[~%[%]%^]", ""):gsub("[\128-\255]", "")) end

local function rgba(alpha, rgb)
    rgb = rgb or GREEN
    return ((rgb[1] * 256 + rgb[2]) * 256 + rgb[3]) * 256 + math.floor(alpha)
end
local BLACK = { 0, 0, 0 }

-- The native text, made once; false and said once when the game won't take it (nothing drawn then:
-- the name is a nicety, not worth a DX stand-in in another font).
-- Made with the first name to show: native text can't be empty. width only has to be valid for
-- right-aligned text (script text never sets GTA's right-justify wrap).
local function ensure(content)
    if textHandle and drawHandle then return true end
    if failed or not content or content == "" then return false end
    local why
    textHandle, why = createNativeUI("text", { name = "dimmskii-vehiclename", content = content })
    if textHandle then
        drawHandle, why = createNativeUI("drawText", { text = textHandle, x = X, y = Y, width = 200, scaleX = 1.0, scaleY = 3.0,
            font = 2, alignment = 2, outline = 2, dropColor = rgba(0, BLACK), proportional = true, color = rgba(0), visible = false })
    end
    if not (textHandle and drawHandle) then
        failed = true
        outputDebugString("[dimmskii-vehicles] the game refused the vehicle name text (" .. tostring(why) .. "): no vehicle names", 2)
        return false
    end
    return true
end

local function draw(alpha)
    if not (textHandle and drawHandle) then return end
    if alpha <= 0 or not shown then
        updateNativeUI(drawHandle, { visible = false })
        return
    end
    updateNativeUI(drawHandle, { color = rgba(alpha), dropColor = rgba(alpha, BLACK), visible = true })
end

local function setText(name)
    shown = clean(name)
    if shown == "" then shown = nil return end
    if textHandle then updateNativeUI(textHandle, { content = shown }) else ensure(shown) end
end

local function announce(name)
    if not name or name == "" then return end
    if state == "none" then
        state, fade, showFor = "fadeIn", 0, 0
        setText(name)
    else
        state, pending, showFor = "switch", name, 0
    end
end

local function stop()
    state, shown, pending, fade, showFor = "none", nil, nil, 0, 0
    draw(0)
end

addEventHandler("onClientPlayerVehicleEnter", localPlayer, function(vehicle) announce(nameOf(vehicle)) end)
addEventHandler("onClientPlayerVehicleExit", localPlayer, stop)
addEventHandler("onClientPlayerWasted", localPlayer, stop)

addEventHandler("onClientPreRender", root, function(ms)
    if state == "none" then return end
    if state == "fadeIn" then
        fade = fade + ms
        if fade >= FADE_MS then fade, state = FADE_MS, "show" end
    elseif state == "show" then
        showFor = showFor + ms
        if showFor > SHOW_MS then state = "fadeOut" end
    elseif state == "fadeOut" then
        fade = fade - ms
        if fade <= 0 then return stop() end
    elseif state == "switch" then
        fade = fade - ms
        if fade <= 0 then
            fade, state = 0, "fadeIn"
            setText(pending)
            pending = nil
        end
    end
    draw(fade / FADE_MS * 255)
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    setPlayerHudComponentVisible("vehicle_name", false)
    local vehicle = getPedOccupiedVehicle(localPlayer)
    if vehicle then announce(nameOf(vehicle)) end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    setPlayerHudComponentVisible("vehicle_name", true)
end)
