-- The game's text (data/american.gxt, copied from your GTA:SA install, see docs/setup.md), read
-- once here (gxt.lua) and answered to every other resource through these exports:
--   exports["vana-text"]:rawText(key [, table])    as stored (formatting tokens kept); nil if missing
--   exports["vana-text"]:plainText(key [, table])  without its colour tokens
--   exports["vana-text"]:formatText(text, ...)     ~1~ placeholders filled in order
--   exports["vana-text"]:isReady()                 the file is here and read
-- Without the file vana-text still runs: every key is missing (nil) and the callers fall back.
local ready = Gxt.load("data/american.gxt")
if not ready then
    outputServerLog("[vana-text] WARNING: data/american.gxt is missing or not a GXT file: no game text (docs/setup.md, tools/setup_gamefiles.py)")
end
-- Still answers (nil for every key, and callers fall back), but says it's dormant (/vanastatus).
addEventHandler("onResourceStart", resourceRoot, function()
    if not ready then exports["vana-core"]:setDormant("no american.gxt: every resource falls back to internal names") end
end)

function isReady() return ready end
function rawText(key, tableName) if ready and type(key) == "string" then return Gxt.raw(key, tableName) end end
function plainText(key, tableName) if ready and type(key) == "string" then return Gxt.get(key, tableName) end end
function formatText(text, ...) return type(text) == "string" and Gxt.format(text, ...) or "" end
