-- Prompts (prompts.lua): the one the player stands on is offered to /use (use_client.lua); pressing it
-- asks the server, which checks they're still on it and tells the marker's owner (onVanaPromptUse).
local current -- { marker, text }
local ID = "vana-controls:prompt"

addEvent("vana-controls:prompt", true)
addEventHandler("vana-controls:prompt", resourceRoot, function(marker, text)
    if text then
        current = { marker = marker, text = text }
        offer(ID, text)
    elseif current and current.marker == marker then
        current = nil
        withdraw(ID)
    end
end)

addEventHandler("onClientVanaUse", root, function(used)
    if used ~= ID or not current then return end
    if not isElement(current.marker) then
        current = nil
        return withdraw(ID)
    end
    triggerServerEvent("vana-controls:promptUse", resourceRoot, current.marker)
end)
