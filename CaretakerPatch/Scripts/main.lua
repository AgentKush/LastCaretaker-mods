-- Unofficial patch for The Last Caretaker. The list of fixes and what they decide is in
-- dlls/lcp_core.dll, written in Blood. Nothing is changed on disk or in a save.
local EVERY_MS = 5000 -- the game loads and unloads its data: looked at again this often
local SOON_MS = 250 -- and what must be right before a thing is made from it

local function say(text) print("[CaretakerPatch] " .. text .. "\n") end

if not (LcpVersion and LcpVersion()) then return say("its DLLs did not load: nothing is patched") end
if not LcpSelfTest() then return say("the Blood part failed its self-test: nothing is patched") end

local apply = require("apply")
local list = apply.list()
say(#list .. " fixes known")

LoopInGameThreadWithDelay(SOON_MS, function() apply.soon(list, say) end)

local last
local kept = 0
LoopInGameThreadWithDelay(EVERY_MS, function()
    local n = apply.pass(list, say)
    local now = ("%d right, %d not loaded now, %d failed"):format(n.fixed + n.fine, n.absent, n.failed)
    if now ~= last then say(now) end
    last = now
    while kept < LcpGuard() do
        kept = kept + 1
        local text = LcpGuard(kept)
        if text then say("kept the game from crashing: " .. text) end
    end
end)
