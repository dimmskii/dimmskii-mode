-- Actions on other players, open to everyone (the gate in server.lua applies as to any action).
local lastGift = {} -- player -> tick

local function savePlayer(player)
    local res = getResourceFromName("dimmskii-player")
    if res and getResourceState(res) == "running" then pcall(function() exports["dimmskii-player"]:savePlayer(player) end) end
end

local function plainName(player) return (getPlayerName(player):gsub("#%x%x%x%x%x%x", "")) end

local ACTIONS = {
    { name = "givemoney", aliases = { "pay" }, label = "Give money", usage = "<amount> [player]",
      summary = "Hand some of your cash to a player next to you",
      targets = { "player" }, reach = 4,
      params = { { "amount", "number", true }, { "player", "target", false } },
      run = "giveMoneyAction" },
    { name = "leave", aliases = { "stopactivity", "leaveactivity" }, label = "Stop what you're doing", usage = "",
      summary = "Stop what you're doing: dancing, a game, a job, a race, a workout",
      self = true, labelBy = "leaveLabel", available = "leaveAvailable", run = "leaveAction" },
}

-- dimmskii-controls' own actions (server.lua collects them as everyone else's).
function getActions() return ACTIONS end

function giveMoneyAction(_, player, target, args)
    local amount = math.floor(args.amount or 0)
    if amount < 1 then return false, "Give at least $1." end
    if getPlayerMoney(player) < amount then return false, "You don't have that much money." end
    local now = getTickCount()
    if lastGift[player] and now - lastGift[player] < 2000 then return false, "Wait a moment." end
    lastGift[player] = now
    takePlayerMoney(player, amount)
    givePlayerMoney(target, amount)
    savePlayer(player)
    savePlayer(target)
    status(target, ("%s gave you $%d."):format(plainName(player), amount))
    return ("You gave %s $%d."):format(plainName(target), amount)
end

-- /leave: whatever the player is in the middle of, ended. Any resource that keeps a player busy exports
--   getDoing(player)    what leaving it is called ("Stop dancing"), or false: they're not busy with it
--   leaveDoing(player)  ends it: the message to show (or nil), or false and why
-- and is asked here each time, so nothing has to be reported or cleared.
local function doing(player)
    for _, res in ipairs(getResources()) do
        if getResourceState(res) == "running" then
            for _, fn in ipairs(getResourceExportedFunctions(res) or {}) do
                if fn == "getDoing" then
                    local ok, label = pcall(call, res, "getDoing", player)
                    if ok and type(label) == "string" then return res, label end
                end
            end
        end
    end
end

function leaveLabel(_, player)
    local _, label = doing(player)
    return label
end

function leaveAvailable(_, player) return doing(player) ~= nil end

function leaveAction(_, player)
    local res = doing(player)
    if not res then return false, "You're not in the middle of anything." end
    return call(res, "leaveDoing", player)
end

addEventHandler("onPlayerQuit", root, function() lastGift[source] = nil end)
