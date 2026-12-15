-- The game's own text, drawn as the game draws it (CFont, gta-reversed Font.cpp): its two font textures
-- (fonts.txd: font2 for GOTHIC and MENU, font1 for SUBTITLES and PRICEDOWN) and their widths (fonts.dat), both
-- copied from the player's game at setup (dimmskii-retaildata). Without them: MTA's nearest fonts.
GtaFont = { GOTHIC = 0, SUBTITLES = 1, MENU = 2, PRICEDOWN = 3 }
local textures, widths -- [0] font2, [1] font1; { [0|1] = { prop = { [id] = n }, unprop, space } }
local tried = -math.huge

local function parseDat(text)
    local out, id, section, row = {}, nil, nil, 0
    for line in (text .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        line = line:gsub("#.*", ""):match("^%s*(.-)%s*$")
        if line ~= "" then
            if line:sub(1, 1) == "[" then
                section, row = line, 0
            elseif section == "[FONT_ID]" then
                id = tonumber(line)
                out[id] = { prop = {}, unprop = 27, space = 0 }
            elseif section == "[PROP]" and id then
                for n in line:gmatch("%-?%d+") do
                    out[id].prop[row] = tonumber(n)
                    row = row + 1
                end
            elseif section == "[UNPROP]" and id then
                out[id].unprop = tonumber(line) or 27
            elseif section == "[REPLACEMENT_SPACE_CHAR]" and id then
                out[id].space = tonumber(line) or 0
            end
        end
    end
    return out
end

-- Loaded once dimmskii-retaildata runs here; asked again every few seconds until then.
function GtaFont.load()
    if textures or getTickCount() - tried < 5000 then return textures ~= nil end
    tried = getTickCount()
    local res = getResourceFromName("dimmskii-retaildata")
    if not res or getResourceState(res) ~= "running" then return false end
    local txd = exports["dimmskii-lib"]:loadGameTxd("fonts.txd")
    local path = ":dimmskii-retaildata/data/fonts.dat"
    local f = txd and fileExists(path) and fileOpen(path, true)
    if not f then return false end
    local dat = parseDat(fileRead(f, fileGetSize(f)))
    fileClose(f)
    if not (txd.font1 and txd.font2 and dat[0] and dat[1]) then return false end
    textures, widths = { [0] = txd.font2, [1] = txd.font1 }, dat
    return true
end
function GtaFont.ready() return textures ~= nil end

-- CFont::FindSubFontCharacter: the PRICEDOWN and MENU fonts are the bottom halves of the textures.
local function subFont(id, pricedown)
    if pricedown then
        if id == 1 then return 208 elseif id == 4 then return 93 elseif id == 7 then return 206 elseif id == 8 or id == 9 then return id + 86
        elseif id == 14 then return 207 elseif id == 26 then return 154 end
    end
    if id == 6 then return 10 end
    if id >= 16 and id <= 25 then return id + 128 end
    if id == 31 then return 91 end
    if id >= 33 and id <= 58 then return id + 122 end
    if id == 62 then return 32 end
    if id >= 65 and id <= 90 then return id + 90 end
    if id >= 96 and id <= 118 then return id + 85 end
    if id >= 119 and id <= 140 then return id + 62 end
    if id >= 141 and id <= 142 then return 204 end
    if id == 143 then return 205 end
    return id
end

local function glyph(char, style)
    local id = (char:byte() - 32) % 256
    if style == GtaFont.GOTHIC or style == GtaFont.SUBTITLES then
        if id == 145 then return 64 elseif id > 155 then return 0 end
        return id
    end
    return subFont(id, style == GtaFont.PRICEDOWN)
end

local function textureOf(style) return (style == GtaFont.GOTHIC or style == GtaFont.MENU) and 0 or 1 end

local function propValue(font, id, proportional)
    local w = widths[font]
    if not proportional then return w.unprop end
    if id == 208 then return w.space elseif id == 209 then return w.unprop end
    return w.prop[id] or w.unprop
end

-- CFont::GetStringWidth for one word: each letter's width plus the outline, times the scale.
function GtaFont.width(text, o)
    local font, total = textureOf(o.style), 0
    for i = 1, #text do
        local id = glyph(text:sub(i, i), o.style)
        if id == 63 then id = 0 end
        total = total + (propValue(font, id, o.proportional) + (o.edge or 0)) * o.scaleX
    end
    return total
end

local function drawRun(x, y, text, o, colour)
    local font = textureOf(o.style)
    local tex = textures[font]
    local tw, th = dxGetMaterialSize(tex)
    for i = 1, #text do
        local id = glyph(text:sub(i, i), o.style)
        local letter = id
        if letter == 63 or (o.style == GtaFont.PRICEDOWN and letter == 0xD0) then letter = 0 end
        if letter ~= 0 then
            local u, vBase = (letter % 16) / 16, math.floor(letter / 16) / 12.8
            local v1, v2, h = vBase + 0.0021, vBase + 0.076025, 20
            if letter >= 0xC0 then v2, h = vBase + 0.078125 - 0.016, 16 end
            dxDrawImageSection(x, y, 32 * o.scaleX, h * o.scaleY, u * tw, v1 * th, 0.0615 * tw, (v2 - v1) * th, tex, 0, 0, 0, colour)
        end
        x = x + propValue(font, id == 63 and 0 or id, o.proportional) * o.scaleX
    end
end

-- One line as CFont::PrintString does it: aligned (o.align "left", "right", "center" on x), the outline (o.edge: 8
-- copies o.edge pixels-in-640 away in o.drop) or the shadow (o.shadow), then the text. Colours are tocolor values;
-- o.unitX / o.unitY: the screen's pixels per 640 / 448 HUD unit.
function GtaFont.print(x, y, text, o)
    if not textures then
        local sw = dxGetTextWidth(text, o.scaleY * 0.5, o.style == GtaFont.PRICEDOWN and "pricedown" or "default-bold")
        local dx = o.align == "right" and x - sw or o.align == "center" and x - sw / 2 or x
        dxDrawText(text, dx, y, dx, y, o.colour, o.scaleY * 0.5, o.style == GtaFont.PRICEDOWN and "pricedown" or "default-bold")
        return
    end
    local width = GtaFont.width(text, o)
    if o.align == "right" then x = x - width elseif o.align == "center" then x = x - width / 2 end
    if (o.shadow or 0) > 0 then
        drawRun(x + o.shadow * o.unitX, y + o.shadow * o.unitY, text, o, o.drop)
    elseif (o.edge or 0) > 0 then
        local ex, ey = o.edge * o.unitX, o.edge * o.unitY
        for _, d in ipairs({ { 1, -1 }, { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
            drawRun(x + d[1] * ex, y + d[2] * ey, text, o, o.drop)
        end
    end
    drawRun(x, y, text, o, o.colour)
end
