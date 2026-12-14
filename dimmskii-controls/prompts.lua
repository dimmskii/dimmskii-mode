-- Prompts (docs/controls.md): a marker you stand on, on foot, that starts something when you press
-- /use (F / Enter), as the pool tables, arcade machines and shop counters do. (Driving activities stay
-- drive-in.) Any resource makes one of its markers a prompt and handles the use itself:
--   exports["dimmskii-controls"]:addPrompt(marker, text [, walkIn])
--   addEventHandler("onDimmskiiPromptUse", marker, function(player) ... end, false)
-- text: what pressing does, shown as "Press F to <text>". walkIn: also used the moment the player
-- walks onto it, as vanilla's shop counters are. The prompt is kept on the marker (element data
-- "dimmskii:prompt"), so it lasts as long as the marker, whatever restarts. While the player stands on it,
-- /use is offered (use_client.lua), which keeps the game's enter/exit off, so the key never also sends
-- them to a car nearby. The marker's interior counts: MTA's marker hits don't check it.
addEvent("onDimmskiiPromptUse", false)

local KEY = "dimmskii:prompt"

local function promptOf(marker)
    local p = isElement(marker) and getElementType(marker) == "marker" and getElementData(marker, KEY)
    return type(p) == "table" and type(p.text) == "string" and p or nil
end

local function fits(player, marker)
    if not isElement(player) or isPedDead(player) or getElementInterior(player) ~= getElementInterior(marker) then return false end
    return not getPedOccupiedVehicle(player) and isElementWithinMarker(player, marker)
end

function addPrompt(marker, text, walkIn)
    if not isElement(marker) or getElementType(marker) ~= "marker" or type(text) ~= "string" then return false end
    setElementData(marker, KEY, { text = text, walkIn = walkIn == true }, false)
    return true
end

addEventHandler("onMarkerHit", root, function(player, matching)
    local p = promptOf(source)
    if not p or not matching or getElementType(player) ~= "player" or not fits(player, source) then return end
    triggerClientEvent(player, "dimmskii-controls:prompt", resourceRoot, source, p.text)
    if p.walkIn then triggerEvent("onDimmskiiPromptUse", source, player) end
end)

addEventHandler("onMarkerLeave", root, function(player)
    if promptOf(source) and getElementType(player) == "player" then
        triggerClientEvent(player, "dimmskii-controls:prompt", resourceRoot, source, false)
    end
end)

addEvent("dimmskii-controls:promptUse", true)
addEventHandler("dimmskii-controls:promptUse", resourceRoot, function(marker)
    if promptOf(marker) and fits(client, marker) then triggerEvent("onDimmskiiPromptUse", marker, client) end
end)
