-- The top right of the HUD, ours in place of GTA's (hidden), drawn 1:1 as vanilla's (CHud::DrawPlayerInfo and what it
-- calls: positions, sizes, colours and fonts read from gta_sa.exe and gta-reversed Hud.cpp): the clock, the weapon
-- icon and ammo, health, armour and breath bars, money and the wanted stars. Shown with the radar (Radar.shown), so
-- whatever hides that hides this; drawn whatever the camera is (GTA leaves it out under a script camera).
local W, H = guiGetScreenSize()
local HUD = { "clock", "weapon", "ammo", "health", "armour", "breath", "money", "wanted" }
-- CHudColours
local RED, GREEN, LIGHT_BLUE, LIGHT_GRAY, GOLD = { 180, 25, 29 }, { 54, 104, 44 }, { 172, 203, 241 }, { 225, 225, 225 }, { 144, 98, 16 }

-- HUD units: SCREEN_STRETCH_X is 640 across; SCREEN_STRETCH_Y is 448 down, as SA:O sets it for the screen's shape
-- (read back from its health bar, 109 x 9 units).
local ux, uy = W / 640, H / 448
local function units()
    local ok, w, h = pcall(getPlayerHudComponentProperty, "health", "size")
    if ok and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then ux, uy = w / 109, h / 9 end
end
local function SX(v) return v * ux end
local function SY(v) return v * uy end
local function col(c, a) return tocolor(c[1], c[2], c[3], a or 255) end

local frame = 0
local function blinkOff() return math.floor(frame / 8) % 2 == 1 end -- vanilla's "each 8 frames"

local function maxHealth() return math.floor(getPedStat(localPlayer, 24) / 1000 * 176) end -- CStats: stat 24 of 1000 is 176
-- CHud::GetYPosBasedOnHealth: the rows below the health bar move up while max health is at most 100.
local function belowHealth(y, offset) return maxHealth() < 101 and y - SY(offset) or y end

-- CSprite2d::DrawBarChart with a black border, no percentage.
local function bar(x, y, w, h, percent, c)
    percent = math.max(0, math.min(100, percent))
    local fill = w * percent / 100
    dxDrawRectangle(x, y, fill, h, col(c))
    dxDrawRectangle(x + fill, y, w - fill, h, tocolor(c[1] / 2, c[2] / 2, c[3] / 2))
    local bw, bh = SX(2), SY(2)
    local black = tocolor(0, 0, 0)
    dxDrawRectangle(x, y, w, bh, black)
    dxDrawRectangle(x, y + h - bh, w, bh, black)
    dxDrawRectangle(x, y, bw, h, black)
    dxDrawRectangle(x + w - bw, y, bw, h, black)
end

local function text(x, y, s, o)
    o.unitX, o.unitY = ux, uy
    GtaFont.print(x, y, s, o)
end

-- Weapons whose icons come from their own model's textures (CHud::DrawWeaponIcon: the model's "<name>icon").
local MODELS = { [1] = 331, [2] = 333, [3] = 334, [4] = 335, [5] = 336, [6] = 337, [7] = 338, [8] = 339, [9] = 341, [10] = 321, [11] = 322,
    [12] = 323, [13] = 324, [14] = 325, [15] = 326, [16] = 342, [17] = 343, [18] = 344, [22] = 346, [23] = 347, [24] = 348, [25] = 349,
    [26] = 350, [27] = 351, [28] = 352, [29] = 353, [30] = 355, [31] = 356, [32] = 372, [33] = 357, [34] = 358, [35] = 359, [36] = 360,
    [37] = 361, [38] = 362, [39] = 363, [40] = 364, [41] = 365, [42] = 366, [43] = 367, [44] = 368, [45] = 369, [46] = 371 }
-- The models' own names (default.ide): the icon is "<name>icon". (engineGetModelNameFromID gives SA:O's friendly
-- names, "Pistol" for colt45, which only match for a few.)
local NAMES = { [321] = "gun_dildo1", [322] = "gun_dildo2", [323] = "gun_vibe1", [324] = "gun_vibe2", [325] = "flowera", [326] = "gun_cane",
    [331] = "brassknuckle", [333] = "golfclub", [334] = "nitestick", [335] = "knifecur", [336] = "bat", [337] = "shovel", [338] = "poolcue",
    [339] = "katana", [341] = "chnsaw", [342] = "grenade", [343] = "teargas", [344] = "molotov", [346] = "colt45", [347] = "silenced",
    [348] = "desert_eagle", [349] = "chromegun", [350] = "sawnoff", [351] = "shotgspa", [352] = "micro_uzi", [353] = "mp5lng", [355] = "ak47",
    [356] = "m4", [357] = "cuntgun", [358] = "sniper", [359] = "rocketla", [360] = "heatseek", [361] = "flame", [362] = "minigun",
    [363] = "satchel", [364] = "bomb", [365] = "spraycan", [366] = "fire_ex", [367] = "camera", [368] = "nvgoggles", [369] = "irgoggles",
    [371] = "gun_para", [372] = "tec9" }
local icons = {} -- weapon -> texture or false
local function icon(weapon)
    if icons[weapon] ~= nil then return icons[weapon] end
    local model = MODELS[weapon]
    local name = model and NAMES[model]
    local ok, found = false, nil
    -- Only the icon, by its name (wildcards, any case).
    if name then ok, found = pcall(engineGetModelTextures, model, name .. "icon") end -- raises when it can't
    local tex, names = nil, {}
    for texName, t in pairs(ok and type(found) == "table" and found or {}) do
        names[#names + 1] = tostring(texName) .. "=" .. tostring(t)
        if tostring(texName):lower() == name:lower() .. "icon" then tex = t end
    end
    -- /debug map hud: what the game gave for each weapon's icon.
    local core = getResourceFromName("dimmskii-core")
    if core and getResourceState(core) == "running" and exports["dimmskii-core"]:debugOn("hud") then
        exports["dimmskii-core"]:debugLog("hud", ("weapon %d, model %s (%s): call %s, got %s; icon %s"):format(weapon, tostring(model), tostring(name),
            ok and "ok" or ("failed: " .. tostring(found)), table.concat(names, ", "), tostring(tex)))
    end
    icons[weapon] = tex or false
    if not tex then setTimer(function() icons[weapon] = nil end, 3000, 1) end -- its textures may not be loaded yet
    return icons[weapon]
end

-- CHud::DrawAmmo: none for these, for melee and for "use" weapons.
local NO_AMMO = { [0] = true, [10] = true, [11] = true, [12] = true, [13] = true, [14] = true, [15] = true, [40] = true, [46] = true, [44] = true, [45] = true }
local function ammoText(weapon)
    if NO_AMMO[weapon] or getSlotFromWeapon(weapon) <= 1 then return end
    local total, inClip = getPedTotalAmmo(localPlayer), getPedAmmoInClip(localPlayer)
    if total - inClip >= 9999 then return end
    local clip = getWeaponProperty(weapon, "std", "maximum_clip_ammo") or 0
    if clip <= 1 or clip >= 1000 then return tostring(total) end
    if weapon == 37 then return ("%d-%d"):format(math.min(9999, math.floor((total - inClip) / 10)), math.floor(inClip / 10)) end
    return ("%d-%d"):format(math.min(9999, total - inClip), inClip)
end

-- The money counting up or down to what you have (CPlayerInfo's display money).
local shownMoney
local function countMoney()
    local money = getPlayerMoney()
    shownMoney = shownMoney or money
    local diff = money - shownMoney
    local step = math.abs(diff) > 100000 and 12345 or math.abs(diff) > 10000 and 1234 or math.abs(diff) > 1000 and 123 or math.abs(diff) > 50 and 42 or 1
    if diff ~= 0 then shownMoney = shownMoney + (diff > 0 and math.min(step, diff) or math.max(-step, diff)) end
    return shownMoney
end

-- The breath bar: in the water, short of breath, and for half a second after.
local breathUntil = 0
local function breathShown(max)
    if isElementInWater(localPlayer) or getPedOxygenLevel(localPlayer) < max then breathUntil = getTickCount() + 500 end
    return getTickCount() < breathUntil
end

-- The wanted stars fade in and out, and blink for 2 s after the level changes.
local wantedAlpha, lastLevel, changedAt = 0, 0, 0

addEventHandler("onClientRender", root, function()
    frame = frame + 1
    if not Radar.shown() or isPlayerMapVisible() then return end
    GtaFont.load()
    units()

    -- The clock (CHud::DrawClock): PRICEDOWN, light grey, right of 32 from the edge, 22 down.
    local h, m = getTime()
    text(W - SX(32), SY(22), ("%02d:%02d"):format(h, m), { style = GtaFont.PRICEDOWN, scaleX = SX(0.55), scaleY = SY(1.1), align = "right",
        edge = 2, drop = tocolor(0, 0, 0), colour = col(LIGHT_GRAY) })

    -- The weapon (CHud::DrawWeapon): the icon 47 x 58, its left edge 32 and 17.34% of the screen in from the right, 20 down;
    -- the ammo under its middle.
    local weapon = getPedWeapon(localPlayer)
    local ix, iy = W - (SX(32) + W * 0.17343046), SY(20)
    local tex = weapon == 0 and MapDraw.sprite("fist") or icon(weapon)
    if tex then dxDrawImage(ix, iy, SX(47), SY(58), tex) end
    local ammo = ammoText(weapon)
    if ammo then
        text(ix + SX(23.5), SY(43) + SY(20), ammo, { style = GtaFont.SUBTITLES, scaleX = SX(0.3), scaleY = SY(0.7), align = "center",
            proportional = true, edge = 1, drop = tocolor(0, 0, 0), colour = col(LIGHT_BLUE) })
    end

    -- Health (CHud::RenderHealthBar): red, 109 wide at the most health there can be (176), right-aligned at 141 in from
    -- the edge; blinking under 10.
    local maxH = math.max(1, maxHealth())
    local health = getElementHealth(localPlayer)
    if not (health < 10 and blinkOff()) then
        local full = SX(109)
        local width = math.floor(full * maxH / 176)
        bar(full - width + (W - SX(141)), belowHealth(SY(77), 10), width, SY(9), health * 100 / maxH, RED)
    end
    -- Armour (RenderArmorBar): light grey, 62 wide, 94 in, 48 down.
    local armour = getPedArmor(localPlayer)
    if armour >= 1 then bar(W - SX(94), belowHealth(SY(48), 3), SX(62), SY(9), armour, LIGHT_GRAY) end
    -- Breath (RenderBreathBar): light blue, under the armour; full is 1000 plus 1.5 for each point of lung capacity and stamina.
    local maxBreath = 1000 + (getPedStat(localPlayer, 225) + getPedStat(localPlayer, 22)) * 1.5
    if breathShown(maxBreath) then bar(W - SX(94), belowHealth(SY(62), 6), SX(62), SY(9), getPedOxygenLevel(localPlayer) / maxBreath * 100, LIGHT_BLUE) end

    -- Money (CHud::DrawMoney): "$00000000" green, or "-$0000000" red, 89 down.
    local money = countMoney()
    text(W - SX(32), belowHealth(SY(89), 12), money < 0 and ("-$%07d"):format(-money) or ("$%08d"):format(money), { style = GtaFont.PRICEDOWN,
        scaleX = SX(0.55), scaleY = SY(1.1), align = "right", edge = 2, drop = tocolor(0, 0, 0), colour = col(money < 0 and RED or GREEN) })

    -- Wanted stars (CHud::DrawWanted): six "]" in GOTHIC from 29 in from the edge, 18 apart, 114 down; gold ones for the
    -- level (blinking for 2 s after it changes), the rest dark and a little bigger.
    local level = getPlayerWantedLevel()
    if level ~= lastLevel then lastLevel, changedAt = level, getTickCount() end
    wantedAlpha = level > 0 and math.min(255, wantedAlpha + 20) or math.max(0, wantedAlpha - 5)
    if wantedAlpha > 0 then
        local x, y = W - SX(29), belowHealth(SY(114), 12)
        for i = 0, 5 do
            if i < level then
                if getTickCount() - changedAt > 2000 or frame % 8 < 4 then
                    text(x, y, "]", { style = GtaFont.GOTHIC, scaleX = SX(0.605), scaleY = SY(1.21), align = "right", proportional = true,
                        edge = 1, drop = tocolor(0, 0, 0, wantedAlpha), colour = col(GOLD, wantedAlpha) })
                end
            else
                text(x, y - 2 * uy, "]", { style = GtaFont.GOTHIC, scaleX = SX(0.605) * 1.2, scaleY = SY(1.21) * 1.2, align = "right",
                    proportional = true, colour = tocolor(0, 0, 0, wantedAlpha * 0.7) })
            end
            x = x - SX(18)
        end
    end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    for _, c in ipairs(HUD) do setPlayerHudComponentVisible(c, false) end
end)
addEventHandler("onClientResourceStop", resourceRoot, function()
    for _, c in ipairs(HUD) do setPlayerHudComponentVisible(c, true) end
end)
