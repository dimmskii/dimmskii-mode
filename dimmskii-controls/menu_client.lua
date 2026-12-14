-- Menus for every resource (docs/controls.md): our list menu (menu_list_client.lua) as a service. A
-- resource makes one with createMenu, gets a "dimmskii-menu" element back, fills it with rows (data), and
-- handles what the player does as events on that element:
--   local menu = exports["dimmskii-controls"]:createMenu{ title = "Shop", x = 40, y = 120, width = 360, rows = 12,
--       centred = false, labelIndent = 12, colorCoded = false,
--       hint = "Enter: buy   Backspace: leave",      -- the line under the rows (a default otherwise)
--       footer = "%money%" }                          -- before the hint; %money% is the player's cash
--   rows: { heading = "HUD" [, level = 2] }
--         { id = any, label = "Buy", right = "$100", rightColour = tocolor(...),   an entry
--           rights = { { text, colour }, ... } (several, rightmost first),
--           greyed = true (dim, still selectable), disabled = true (dim, passed over) }
--         { id = any, label = "Blip size", choices = { { "Small", 0.8 }, ... }, value = 0.8 }   a choice
--   exports["dimmskii-controls"]:setMenuItems(menu, rows [, index])   openMenu(menu)   closeMenu(menu)
--   toggleMenu(menu)   isMenuOpen(menu)   setMenuTitle(menu, title)   setMenuHint(menu, hint)
--   setMenuFooter(menu, footer)   menuMessage(menu, text, ok)   selectMenuItem(menu, index)
--   getMenuSelected(menu) -> index, id   setMenuLocked(menu, on) (input ignored: waiting on the server)
--   suspendMenu(menu, on) (still open, cursor and controls as they are, neither drawn nor taking
--   input: a view of the resource's own on top)
-- Events on the menu element (the row's index, and its id):
--   onClientDimmskiiMenuRun (index, id)           an entry accepted (Enter, a click, the pad)
--   onClientDimmskiiMenuChange (index, value, id) a choice changed (the menu already shows it)
--   onClientDimmskiiMenuSelect (index, id)        the highlighted row changed (trying things on)
--   onClientDimmskiiMenuBack ()                   Back pressed: cancelEvent() keeps the menu open (the
--                                             handler went up a level with setMenuItems); else it closes
--   onClientDimmskiiMenuClose ()                  closed, however
-- A menu goes when its resource stops (or with destroyElement). For a view of its own a resource can
-- use the same keys: menuKeyAction(key) -> "up" ... "accept", "back" or nil; menuCursor(on).
for _, name in ipairs({ "onClientDimmskiiMenuRun", "onClientDimmskiiMenuChange", "onClientDimmskiiMenuSelect", "onClientDimmskiiMenuBack",
    "onClientDimmskiiMenuClose" }) do
    addEvent(name, false)
end

local menus = {} -- element -> { list, owner, items, hint, footer }

local function idOf(m, index)
    local item = m.items[index]
    return item and item.id
end

-- Rows as given -> the list's items (the list calls run/get/set; they raise the events).
local function itemsFor(element, m, rows)
    local out = {}
    for i, r in ipairs(type(rows) == "table" and rows or {}) do
        if type(r) == "table" then
            local item = { heading = r.heading, level = r.level, label = r.label and tostring(r.label) or "", right = r.right,
                rightColour = r.rightColour, rights = r.rights, greyed = r.greyed, disabled = r.disabled, id = r.id }
            if r.heading then
                item.label = nil
            elseif type(r.choices) == "table" and #r.choices > 0 then
                item.choices, item.value = r.choices, r.value
                item.get = function() return item.value end
                item.set = function(v)
                    item.value = v
                    triggerEvent("onClientDimmskiiMenuChange", element, i, v, r.id)
                end
            else
                item.run = function() triggerEvent("onClientDimmskiiMenuRun", element, i, r.id) end
            end
            out[#out + 1] = item
        end
    end
    return out
end

function createMenu(opts)
    opts = type(opts) == "table" and opts or {}
    local element = createElement("dimmskii-menu")
    local m = { owner = sourceResource or resource, items = {}, hint = opts.hint, footer = opts.footer }
    m.list = MenuList.new{ title = opts.title or "", x = opts.x, y = opts.y, width = opts.width, rows = opts.rows, centred = opts.centred,
        labelIndent = opts.labelIndent, colorCoded = opts.colorCoded,
        hint = function() return m.hint end,
        footer = function()
            return m.footer and (m.footer:gsub("%%money%%", function() return "$" .. getPlayerMoney() end)) or nil
        end,
        onSelect = function(_, index) triggerEvent("onClientDimmskiiMenuSelect", element, index, idOf(m, index)) end,
        onBack = function()
            triggerEvent("onClientDimmskiiMenuBack", element)
            return wasEventCancelled()
        end,
        onClose = function() triggerEvent("onClientDimmskiiMenuClose", element) end,
    }
    menus[element] = m
    return element
end

local function get(element) return isElement(element) and menus[element] end

function setMenuItems(element, rows, index)
    local m = get(element)
    if not m then return false end
    m.items = itemsFor(element, m, rows)
    m.list:setItems(m.items, index)
    return true
end

function openMenu(element) local m = get(element) if m then m.list:open() end return m ~= nil end
function closeMenu(element) local m = get(element) if m then m.list:close() end return m ~= nil end
function toggleMenu(element) local m = get(element) if m then m.list:toggle() end return m ~= nil end
function isMenuOpen(element) local m = get(element) return m and m.list:isOpen() or false end
function setMenuTitle(element, title) local m = get(element) if m then m.list:setTitle(tostring(title or "")) end return m ~= nil end
function setMenuHint(element, hint) local m = get(element) if m then m.hint = hint end return m ~= nil end
function setMenuFooter(element, footer) local m = get(element) if m then m.footer = footer end return m ~= nil end
function menuMessage(element, text, ok) local m = get(element) if m then m.list:message(text, ok) end return m ~= nil end
function selectMenuItem(element, index) local m = get(element) if m and m.items[index] then m.list:select(index) end return m ~= nil end
function setMenuLocked(element, on) local m = get(element) if m then m.list.locked = on and true or nil end return m ~= nil end
function suspendMenu(element, on) local m = get(element) if m then m.list:suspend(on) end return m ~= nil end

function getMenuSelected(element)
    local m = get(element)
    if not m then return false end
    local _, index = m.list:current()
    return index, idOf(m, index)
end

function menuKeyAction(key) return type(key) == "string" and MenuInput.action(key) or nil end
function menuCursor(on) MenuInput.cursor(on == true) return true end

local function drop(element)
    local m = menus[element]
    if not m then return end
    menus[element] = nil
    m.list.onClose = nil -- its owner is going: nothing to tell
    m.list:close()
end

addEventHandler("onClientElementDestroy", root, function()
    if menus[source] then drop(source) end
end)

-- A resource stopping takes its menus with it (closing them gives the controls back).
addEventHandler("onClientResourceStop", root, function(res)
    for element, m in pairs(menus) do
        if m.owner == res then
            drop(element)
            if isElement(element) then destroyElement(element) end
        end
    end
end)

-- This resource stopping: every menu closes (controls and cursor back).
addEventHandler("onClientResourceStop", resourceRoot, function()
    for element in pairs(menus) do drop(element) end
end)
