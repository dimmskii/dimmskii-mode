-- The game's text (american.gxt in dimmskii-retaildata, copied at setup: docs/setup.md), read by dimmskii-lib
-- once here (gxt.lua) and answered to every other resource through these exports:
--   exports["dimmskii-text"]:rawText(key [, table])    as stored (formatting tokens kept); nil if missing
--   exports["dimmskii-text"]:plainText(key [, table])  without its colour tokens
--   exports["dimmskii-text"]:formatText(text, ...)     ~1~ placeholders filled in order
--   exports["dimmskii-text"]:isReady()                 the file is here and read
-- Without the file dimmskii-text still runs: every key is missing (nil) and the callers fall back.
local ready = Gxt.load(exports["dimmskii-lib"]:parseGameFile("american.gxt", "text"))
if not ready then
    outputServerLog("[dimmskii-text] WARNING: american.gxt is missing or not a GXT file: no game text (docs/setup.md, step 3)")
end
-- Still answers (nil for every key, and callers fall back), but says it's dormant (/dimmskiistatus).
addEventHandler("onResourceStart", resourceRoot, function()
    if not ready then exports["dimmskii-core"]:setDormant("no american.gxt: every resource falls back to internal names") end
end)

function isReady() return ready end
function rawText(key, tableName) if ready and type(key) == "string" then return Gxt.raw(key, tableName) end end
function plainText(key, tableName) if ready and type(key) == "string" then return Gxt.get(key, tableName) end end
function formatText(text, ...) return type(text) == "string" and Gxt.format(text, ...) or "" end
