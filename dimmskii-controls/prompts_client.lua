-- Prompts (prompts.lua): the one the player stands on is offered to /use (use_client.lua); pressing it
-- asks the server, which checks they're still on it and tells the marker's owner (onDimmskiiPromptUse).
local current -- { marker, text }
local ID = "dimmskii-controls:prompt"

addEvent("dimmskii-controls:prompt", true)
addEventHandler("dimmskii-controls:prompt", resourceRoot, function(marker, text)
    if text then
        current = { marker = marker, text = text }
        offer(ID, text)
    elseif current and current.marker == marker then
        current = nil
        withdraw(ID)
    end
end)

addEventHandler("onClientDimmskiiUse", root, function(used)
    if used ~= ID or not current then return end
    if not isElement(current.marker) then
        current = nil
        return withdraw(ID)
    end
    triggerServerEvent("dimmskii-controls:promptUse", resourceRoot, current.marker)
end)
