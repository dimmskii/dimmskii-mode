-- The mod garage menu, in the shop menu's style (dimmskii-controls' menus): the tree of pages the server
-- sends (garages.lua `menuFor`; config/garages.lua `menus`), whose rows are more pages, parts (greyed
-- out where this vehicle can't take them) or colours, which open a grid of their own. Arrow keys (or
-- the pad, or the mouse) choose, Enter (or a click) buys, Backspace (or a right click) goes back or
-- drives out. What's highlighted is tried on the car (the server does it); the camera frames the part
-- of the car the page is about, with the lights on while it's their colour.
-- { data, path ({ page, row } for every page open, the first the whole menu), palettes, grid (the colour
--   row open in the grid), cells (its colours; false: standard), cell, previewed, rects, leaving, lit }
local menu
local C = exports["dimmskii-controls"]
local list = C:createMenu{ x = 40, y = 120, width = 380, rows = 12, footer = "%money%" }
local shown, selected = {}, 1 -- the rows shown now, the highlighted one

local function rowAt(rects, x, y)
    for i, r in pairs(rects or {}) do
        if x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4] then return i end
    end
end

-- Camera by subject: an offset from the car (its own axes: right, forward, up) to look from.
local VIEWS = {
    front = { 0, 6.2, 1.6 }, rear = { 0, -6.8, 1.7 }, side = { 5.6, 0.4, 1.1 }, top = { 3.2, -3.2, 4.2 }, default = { 4.6, 4.8, 1.9 },
}
-- By category, then colour target, then page name.
local VIEW_OF = {
    Hood = "front", Vent = "front", ["Front Bullbars"] = "front", Headlights = "front", ["Front Bumper"] = "front",
    Spoiler = "rear", ["Rear Bullbars"] = "rear", Exhaust = "rear", ["Rear Bumper"] = "rear", Nitro = "rear",
    Sideskirt = "side", Wheels = "side", Hydraulics = "side", Roof = "top",
    Engine = "front", Turbo = "front", Brakes = "side", Suspension = "side", Tyres = "side", Drivetrain = "side", ["Tyre armour"] = "side",
    wheel = "side", head = "front", tail = "rear",
    Performance = "front", Lights = "front", ["Lights Color"] = "front",
}
local GRID_COLUMNS = 16
local ARROW, OWNED, PRICE, GREY = tocolor(172, 203, 241), tocolor(172, 203, 241), tocolor(110, 190, 110), tocolor(110, 110, 110)

local function top() return menu.path[#menu.path] end

-- Wheels: whether the ones on the car take a colour is only known here (their textures; dimmskii-vehicles).
local function wheelsTakeColour()
    local res = getResourceFromName("dimmskii-vehicles")
    local v = getPedOccupiedVehicle(localPlayer)
    if not v or not res or getResourceState(res) ~= "running" then return false end
    return exports["dimmskii-vehicles"]:canColourWheels(v) == true
end

local function checkWheels(rows)
    for _, r in ipairs(rows) do
        if r.target == "wheel" and r.fits and not wheelsTakeColour() then
            r.fits, r.reason = false, "These wheels can't be colored."
        elseif r.rows then checkWheels(r.rows) end
    end
end

-- The highlighted item or colour, tried on the car (or nothing tried on).
local function preview()
    if not menu then return end
    local kind, value
    if menu.grid then
        kind, value = "colour", { menu.grid.target, menu.cells.first + menu.cell - 1 }
    else
        local r = shown[selected]
        if r and r.kind and r.fits and r.kind ~= "repair" then kind, value = r.kind, r.value end
    end
    local id = kind and (kind .. ":" .. (type(value) == "table" and table.concat(value, ",") or value)) or "none"
    if id ~= menu.previewed then
        menu.previewed = id
        triggerServerEvent("dimmskii-garage:preview", resourceRoot, kind, value)
    end
end

-- What the camera looks at: the colour in the grid, the page open, or the page or colour highlighted.
local function subject()
    if menu.grid then return menu.grid end
    local page, r = top().page, shown[selected]
    if page.category then return page end
    return r and (r.rows or r.target) and r or page
end

local function view()
    local s = subject()
    return VIEW_OF[s.category or s.target or s.name] or "default"
end

-- The lights on (only for us) while their colour is what it's about; then as they were.
local function lightUp(v)
    local target = subject().target
    local on = not menu.leaving and (target == "head" or target == "tail")
    if on and not menu.lit then
        menu.lit = { vehicle = v, was = getVehicleOverrideLights(v) }
        setVehicleOverrideLights(v, 2)
    elseif not on and menu.lit then
        if isElement(menu.lit.vehicle) then setVehicleOverrideLights(menu.lit.vehicle, menu.lit.was) end
        menu.lit = nil
    end
end

local function titleOf()
    local name = menu.grid and menu.grid.name or #menu.path > 1 and top().page.name
    return name and menu.data.title .. ": " .. name or menu.data.title
end

local function refresh(index)
    C:setMenuTitle(list, titleOf())
    local rows = top().page.rows
    C:setMenuHint(list, menu.leaving and "Driving out..." or ((rows[1] and (rows[1].kind) and "Enter: buy" or "Enter: open")
        .. (#menu.path == 1 and "   Backspace: drive out" or "   Backspace: back")))
    shown = rows
    local data = {}
    for i, r in ipairs(rows) do
        local right, colour
        if r.owned then right, colour = "OWNED", OWNED
        elseif r.fits == false then right, colour = "N/A", GREY
        elseif r.rows or r.target then right, colour = ">", ARROW
        elseif r.price then right, colour = "$" .. r.price, PRICE end
        data[i] = { label = r.label or r.name, right = right, rightColour = colour, greyed = r.fits == false }
    end
    C:setMenuItems(list, data, index)
end

local function openGrid(r)
    menu.grid, menu.cell = r, 1
    -- Paint always has a colour; the others start with the standard one (index 0).
    local paint = r.target == "primary" or r.target == "secondary"
    menu.cells = { first = paint and 1 or 0 }
    if not paint then menu.cells[1] = false end
    for _, c in ipairs((r.target == "head" or r.target == "tail") and menu.palettes.lights or menu.palettes.paint) do menu.cells[#menu.cells + 1] = c end
    -- It opens on the colour the car has, if that's one of these.
    local now = r.current
    for i, c in ipairs(menu.cells) do
        if now and c and c[1] == now[1] and c[2] == now[2] and c[3] == now[3] then menu.cell = i break end
    end
    C:suspendMenu(list, true)
    preview()
end

local function choose(r)
    if r.fits == false then
        C:menuMessage(list, r.reason or "This part doesn't fit this vehicle.", false)
    elseif r.rows then
        top().row = selected
        menu.path[#menu.path + 1] = { page = r, row = 1 }
        refresh(1)
    elseif r.target then
        openGrid(r)
    elseif r.kind then
        triggerServerEvent("dimmskii-garage:buy", resourceRoot, r.kind, r.value)
    end
end

-- Back: up a page, on the row you came from; at the top, drive out.
local function back()
    if #menu.path > 1 then
        menu.path[#menu.path] = nil
        refresh(top().row)
    else
        menu.leaving = true
        C:setMenuLocked(list, true)
        C:setMenuHint(list, "Driving out...")
        triggerServerEvent("dimmskii-garage:leave", resourceRoot)
    end
end

-- The same pages open in a new menu from the server (something was bought or taken off): by name, up
-- to the first one that's gone (a category with nothing left in it).
local function reopen(data)
    local old = menu.path
    menu.data, menu.path = data, { { page = data, row = old[1].row } }
    for i = 2, #old do
        local found
        for _, r in ipairs(top().page.rows) do if r.rows and r.name == old[i].page.name then found = r end end
        if not found then return false end
        menu.path[i] = { page = found, row = old[i].row }
    end
    return true
end

addEventHandler("onClientDimmskiiMenuSelect", list, function(index)
    selected = index
    preview()
end, false)
addEventHandler("onClientDimmskiiMenuRun", list, function(index)
    selected = index
    if menu and shown[index] then choose(shown[index]) end
end, false)
-- Back never closes it: up a level, or drive out (the server closes it).
addEventHandler("onClientDimmskiiMenuBack", list, function()
    if menu then back() end
    cancelEvent()
end, false)

addEvent("dimmskii-garage:open", true)
addEventHandler("dimmskii-garage:open", resourceRoot, function(data, refreshOnly, palettes)
    checkWheels(data.rows)
    if refreshOnly and menu then
        -- Bought or taken off: on the same item still (a Remove row comes and goes above it).
        local was = shown[selected]
        local same = reopen(data)
        if menu.grid then
            for _, r in ipairs(top().page.rows) do if r.target == menu.grid.target then menu.grid = r end end
            shown = top().page.rows
            return
        end
        local index = same and selected or top().row
        for i, r in ipairs(top().page.rows) do if same and was and was.key and r.key == was.key then index = i end end
        return refresh(index)
    end
    menu = { data = data, path = { { page = data, row = 1 } }, palettes = palettes }
    refresh(1)
    C:openMenu(list)
end)

addEvent("dimmskii-garage:close", true)
addEventHandler("dimmskii-garage:close", resourceRoot, function()
    if not menu then return end
    if menu.grid then C:suspendMenu(list, false) end
    if menu.lit and isElement(menu.lit.vehicle) then setVehicleOverrideLights(menu.lit.vehicle, menu.lit.was) end
    menu = nil
    C:setMenuLocked(list, false)
    C:closeMenu(list)
    setCameraTarget(localPlayer)
end)

addEvent("dimmskii-garage:result", true)
addEventHandler("dimmskii-garage:result", resourceRoot, function(ok, text)
    if menu then
        menu.message, menu.messageOk, menu.messageAt = text, ok, getTickCount()
        C:menuMessage(list, text, ok)
    else
        -- Outside the menu (driving in with a bike, a boat...): the game's subtitle, as vanilla says it.
        local res = getResourceFromName("dimmskii-controls")
        if res and getResourceState(res) == "running" then exports["dimmskii-controls"]:subtitle(text, 4000) else outputChatBox(text, 255, 200, 120) end
    end
end)

-- The colour grid: its own keys and clicks while the list is suspended.
local function leaveGrid()
    menu.grid = nil
    C:suspendMenu(list, false)
    refresh(selected)
    preview()
end

local function buyColour()
    triggerServerEvent("dimmskii-garage:buy", resourceRoot, "colour", { menu.grid.target, menu.cells.first + menu.cell - 1 })
end

addEventHandler("onClientKey", root, function(key, pressed)
    if not menu or not menu.grid or not pressed or menu.leaving then return end
    local n = #menu.cells
    local action = C:menuKeyAction(key)
    if action == "left" then menu.cell = (menu.cell - 2) % n + 1
    elseif action == "right" then menu.cell = menu.cell % n + 1
    elseif action == "up" then menu.cell = (menu.cell - 1 - GRID_COLUMNS) % n + 1
    elseif action == "down" then menu.cell = (menu.cell - 1 + GRID_COLUMNS) % n + 1
    elseif action == "accept" then buyColour()
    elseif action == "back" then
        leaveGrid()
        return cancelEvent()
    else return end
    preview()
    cancelEvent()
end)

addEventHandler("onClientCursorMove", root, function(_, _, x, y)
    if not menu or not menu.grid then return end
    local i = rowAt(menu.rects, x, y)
    if i and i ~= menu.cell then
        menu.cell = i
        preview()
    end
end)

addEventHandler("onClientClick", root, function(button, state, x, y)
    if not menu or not menu.grid or state ~= "up" then return end
    if button == "right" then return leaveGrid() end
    local i = button == "left" and rowAt(menu.rects, x, y)
    if i then
        menu.cell = i
        preview()
        buyColour()
    end
end)

addEventHandler("onClientRender", root, function()
    if not menu then return end
    -- The camera on the part of the car this is about.
    local v = getPedOccupiedVehicle(localPlayer)
    if v then
        lightUp(v)
        local o = VIEWS[view()]
        local m = getElementMatrix(v)
        local cx = m[4][1] + m[1][1] * o[1] + m[2][1] * o[2] + m[3][1] * o[3]
        local cy = m[4][2] + m[1][2] * o[1] + m[2][2] * o[2] + m[3][2] * o[3]
        local cz = m[4][3] + m[1][3] * o[1] + m[2][3] * o[2] + m[3][3] * o[3]
        setCameraMatrix(cx, cy, cz, m[4][1], m[4][2], m[4][3] + 0.3)
    end
    if not menu.grid then return end
    local _, sh = guiGetScreenSize()
    local s = sh / 720
    local x, y = 40 * s, 120 * s
    local row = 26 * s
    local head = row * 1.8 -- the title above the cells
    local pal = menu.cells
    local cell = 20 * s
    local rowsN = math.ceil(#pal / GRID_COLUMNS)
    local gw = cell * GRID_COLUMNS + 24 * s
    menu.rects = {}
    dxDrawRectangle(x, y, gw, head + cell * rowsN + row * 1.4, tocolor(0, 0, 0, 190))
    local scale = math.min(1.4 * s, (gw - 24 * s) / math.max(1, dxGetTextWidth(titleOf(), 1, "bankgothic")))
    dxDrawText(titleOf(), x + 12 * s, y, x + gw, y + head, tocolor(172, 203, 241), scale, "bankgothic", "left", "center")
    for i, c in ipairs(pal) do
        local cx = x + 12 * s + ((i - 1) % GRID_COLUMNS) * cell
        local cy = y + head + math.floor((i - 1) / GRID_COLUMNS) * cell
        menu.rects[i] = { cx - 2 * s, cy - 2 * s, cx - 2 * s + cell, cy - 2 * s + cell }
        if i == menu.cell then dxDrawRectangle(cx - 2 * s, cy - 2 * s, cell, cell, tocolor(255, 255, 255)) end
        local w = cell - 4 * s
        if c then
            dxDrawRectangle(cx, cy, w, w, tocolor(c[1], c[2], c[3]))
        else -- the standard one: a crossed-out square
            dxDrawRectangle(cx, cy, w, w, tocolor(30, 30, 30))
            dxDrawLine(cx, cy, cx + w, cy + w, tocolor(230, 60, 60), 2 * s)
            dxDrawLine(cx, cy + w, cx + w, cy, tocolor(230, 60, 60), 2 * s)
        end
    end
    local by = y + head + cell * rowsN + row * 0.1
    if menu.message and getTickCount() - menu.messageAt < 2500 then
        dxDrawText(menu.message, x + 12 * s, by, x + gw, by + row, menu.messageOk and tocolor(120, 255, 120) or tocolor(255, 120, 120), 1 * s, "default-bold", "left", "center")
    else
        dxDrawText(("$%d   |   Arrows: choose   Enter: %s   Backspace: back"):format(getPlayerMoney(),
            menu.cells[menu.cell] and "$" .. menu.grid.price or "standard, free"),
            x + 12 * s, by, x + gw, by + row, tocolor(200, 200, 200), 1 * s, "default", "left", "center")
    end
end)
