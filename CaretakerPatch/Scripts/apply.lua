-- Reads the values the fixes are about, asks the Blood part what to do, writes the answer
-- and reads it back. Every engine call is behind a pcall: a fix that cannot be done is
-- reported once and the others go on.
local M = {}

-- "Stages[3].ResourceProduction{11}" -> "Stages", 4, "ResourceProduction", {key = 11}. UE4SS counts arrays from 1.
function M.parse(field)
    local steps, at = {}, 1
    while at <= #field do
        local name, stop = field:match("^%.?([%a_][%w_]*)()", at)
        local index, stop2 = field:match("^%[(%d+)%]()", at)
        local key, stop3 = field:match("^{(%d+)}()", at)
        if name then steps[#steps + 1] = name at = stop
        elseif index then steps[#steps + 1] = math.tointeger(index) + 1 at = stop2
        elseif key then steps[#steps + 1] = { key = math.tointeger(key) } at = stop3
        else error("bad field " .. field) end
    end
    return steps
end

-- The thing that holds the last step.
local function holder(object, steps)
    local h = object
    for i = 1, #steps - 1 do
        local step = steps[i]
        if math.type(step) and #h < step then error("only " .. #h .. " entries, wanted " .. step) end
        h = h[step]
    end
    return h, steps[#steps]
end

local function plain(v)
    if type(v) == "userdata" and v.get then return v:get() end
    return v
end

local function path_of(object)
    if not object or not object:IsValid() then return "" end
    return (object:GetFullName():gsub("^%S+ ", ""))
end

-- "table#key" -> the text in the game's own language, or nil when there is no such entry
local function entry(name)
    local tab, key = name:match("^(.+)#(.+)$")
    local text = StaticFindObject("/Script/Engine.Default__KismetTextLibrary"):TextFromStringTable(FName(tab), key)
    local s = text:ToString()
    if s ~= "" and not s:find("MISSING STRING TABLE", 1, true) then return text, s end
end

-- A text does not say which entry it came from: compared with the two entries, the right one first.
local function read_text(fix, h, last)
    local now = h[last]:ToString()
    for _, name in ipairs({ fix.right, fix.wrong }) do
        local _, s = entry(name)
        if s == now then return name end
    end
    return ""
end

local function find(path)
    local object = StaticFindObject(path)
    if object and object:IsValid() then return object end
end

-- The asset a map entry is filed under.
local function key_of(fix)
    if not find(fix.right) then LoadAsset(fix.right) end
    return find(fix.right) or error("not found: " .. fix.right, 0)
end

local function read(kind, object, steps, fix)
    local h, last = holder(object, steps)
    if kind == 7 then
        local key = key_of(fix)
        return h[last]:Contains(key) and plain(h[last]:Find(key)) or 0.0
    end
    if kind == 4 then return read_text(fix, h, last) end
    if kind == 5 or kind == 6 then return h[last]:ToString() end
    if kind == 1 then return path_of(h[last]) end
    if kind == 3 then return h:Contains(last.key) and plain(h:Find(last.key)) or 0.0 end
    return h[last]
end

local function write(kind, object, steps, value, fix)
    local h, last = holder(object, steps)
    if kind == 7 then h[last]:Add(key_of(fix), value) elseif kind == 3 then h:Add(last.key, value) else h[last] = value end
end

-- What a behaviour fix does after the game's own event. The enhancer only learns what is being
-- made when a craft starts: attached later, it is told here. The craft in hand is the first in the queue.
local after = {}
function after.CurrentFabricationItem(id, enhancer)
    local fabricator = enhancer.Fabricator
    if not fabricator:IsValid() or #fabricator.ItemQueue < 1 then return end
    local item = fabricator.ItemQueue[1].Item
    if not item:IsValid() then return end
    local known = enhancer.CurrentFabricationItem.Item
    local right = known:IsValid() and known:GetAddress() == item:GetAddress()
    if LcpFix(id, right and 1.0 or 0.0) == 1 then enhancer.CurrentFabricationItem.Item = item end
end

-- A moved enhancer still hears the fabricator it came from: a craft cancelled there unlocked it in
-- the middle of a craft on the new one. Its own fabricator's cancel unlocks it as before.
function after.InteractEnabled(id, enhancer, source)
    local own = enhancer.Fabricator
    if not own:IsValid() or not source or not source:IsValid() or #own.ItemQueue < 1 then return end
    if LcpFix(id, own:GetAddress() == source:GetAddress() and 1.0 or 0.0) == 1 then enhancer:UpdateInteractEnabled(false) end
end

-- A game saved while a link between two built gates was open keeps "linked" in both their records. Loaded far
-- from them, neither gate is there to run its time out, and both answer "Destination is busy" to every other
-- gate for good. When a gate dials one of such a pair, the record is put right before the game looks at it.
-- The two come back into the world with the old link when the dialling gate opens: it is closed then.
local LINK_SECONDS = 300 -- how long a built gate's link lasts (DA_Portal_Config_Player)
local INACTIVE, HANDSHAKE, CLOSING = 1, 2, 5
local freed = {} -- address of a gate with an old link -> the gate that link goes to

local function gate(address)
    for _, one in ipairs(FindAllOf("VoyagePortalComponent") or {}) do
        if one:IsValid() and one:GetPortalAddress():ToString() == address then return one end
    end
end

-- Is a gate outside the pair opening, or open, to one of the two?
local function wanted(one, other)
    for _, g in ipairs(FindAllOf("VoyagePortalComponent") or {}) do
        if g:IsValid() and g.PortalState > HANDSHAKE and g.PortalState < CLOSING then
            local name, to = g:GetPortalAddress():ToString(), g.TargetDestination.Address:ToString()
            if name ~= one and name ~= other and (to == one or to == other) then return true end
        end
    end
    return false
end

local function records(work)
    for _, all in ipairs(FindAllOf("VoyagePortalSubsystem") or {}) do
        if all:IsValid() then all.BuiltPortals:ForEach(function(address, record) work(address:get():ToString(), record:get()) end) end
    end
end

function after.BuiltPortals(id, _, portal)
    if not portal or not portal:IsValid() then return end
    local me, state = portal:GetPortalAddress():ToString(), portal.PortalState
    if state == HANDSHAKE then
        freed[me] = nil -- it is here and closed: what it opens now is a new link
        local to, known = portal.PendingDestination.Address:ToString(), {}
        records(function(address, r)
            known[address] = { open = r.bPlaced and r.LastState ~= INACTIVE, link = r.LinkedAddress:ToString(), at = r.SnapshotUtc }
        end)
        local a = known[to]
        local b = a and known[a.link]
        if not b or a.link == to or a.link == me or b.link ~= to or not a.open or not b.open then return end
        if os.time() - math.max(a.at, b.at) <= LINK_SECONDS or gate(to) or gate(a.link) then return end
        if LcpFix(id, 0.0) ~= 1 then return end
        records(function(address, r) if address == to then r.LastState = INACTIVE end end)
        freed[to], freed[a.link] = a.link, to
    elseif state ~= INACTIVE and freed[me] then
        local old = freed[me]
        freed[me] = nil
        if portal.TargetDestination.Address:ToString() == old and wanted(me, old) then portal:LoseConnection() end
    end
end

-- After a load the door of a rocket is put at second 1 of its opening, which takes 2.
function after.bIsDoorOpen(id, rocket)
    local opening = rocket.Timeline
    if not rocket.bIsDoorOpen or not opening:IsValid() or opening:IsPlaying() then return end
    local all = opening:GetTimelineLength()
    if LcpFix(id, opening:GetPlaybackPosition() > all - 0.01 and 1.0 or 0.0) == 1 then rocket:SetDoorTimeline(all) end
end

-- A pod puts its cargo into its boxes one tick after they appear, and loses what is over their weight limit.
-- The limit is lifted for that moment only: afterwards they are ordinary boxes again, and may be over it.
local PACKED_MS = 500 -- waited twice: after a freeze the first wait is over at once, before the pod has packed
function after.RewardBoxes(id, pod, _, early)
    if early then return end -- packed long ago
    local lifted, any = {}, false
    for i = 1, #pod.RewardBoxes do
        local box = pod.RewardBoxes[i]
        if box:IsValid() and LcpFix(id, box.VoyageInventoryWeightLimited.bAllowBeyondWeightLimit and 1.0 or 0.0) == 1 then
            box.VoyageInventoryWeightLimited.bAllowBeyondWeightLimit = true
            lifted[box:GetFullName()], any = true, true
        end
    end
    if not any then return end
    local function limit()
        for _, box in ipairs(FindAllOf("BP_RocketReward_InventoryBox_C") or {}) do
            if box:IsValid() and lifted[box:GetFullName()] then box.VoyageInventoryWeightLimited.bAllowBeyondWeightLimit = false end
        end
    end
    ExecuteInGameThreadWithDelay(PACKED_MS, function() ExecuteInGameThreadWithDelay(PACKED_MS, limit) end)
end

-- Taken off while on, the goggles put their picture on the camera once more before they note that they are off.
function after.bIsNighVisionEnabled(id, _, controller)
    if not controller or not controller:IsValid() then return end
    local camera = controller.PlayerCameraManager
    if camera:IsValid() and LcpFix(id, 0.0) == 1 then camera:ClearOverridePPBlends(FName("Nightvision")) end
end

-- The quest looks at one seed and gives its answer for all. What is returned here replaces the answer.
-- It may be asked many times a second, so the seeds are looked at once a second at most.
local looked, growing = nil, false
function after.Growing(id, _, _, early)
    if early then return end
    if not looked or os.clock() - looked >= 1 then
        looked, growing = os.clock(), false
        for _, seed in ipairs(FindAllOf("BP_FarmingSeed_C") or {}) do
            if seed:IsValid() and seed.Growing then
                local bed = seed:GetAttachParentActor()
                if bed:IsValid() and bed:GetClass():GetFName():ToString() == "BP_Eden_FarmingSeedBed_Small_C" then growing = true break end
            end
        end
    end
    if growing and LcpFix(id, 0.0) == 1 then return { bSuccess = true } end
end

-- Listens to the event once; again when the game has loaded the blueprint anew.
local function listen(id, fix, event, say)
    if fix.heard == event:GetAddress() then return "fine" end
    local work = after[fix.steps[1]] or error("no such behaviour: " .. fix.steps[1], 0)
    local function try(who)
        local ok, why = pcall(function() return work(id, who()) end)
        if not ok and not fix.told then
            fix.told = true
            say("could not fix: " .. fix.title .. " (" .. tostring(why) .. ")")
        end
        if ok then return why end
    end
    -- UE4SS keeps the hook of the blueprint that was loaded before: only the newest one may act, or all is done twice.
    fix.turn = (fix.turn or 0) + 1
    local turn = fix.turn
    RegisterHook(fix.path, function(context, first)
        if fix.turn ~= turn then return end
        return try(function() return context:get(), first and first:get() end)
    end)
    fix.heard = event:GetAddress()
    -- The game loads the blueprint with the first of its kind: one that was there before this heard of it is looked at now.
    for _, one in ipairs(FindAllOf(fix.path:match("([^.:]+):")) or {}) do
        if one:IsValid() then try(function() return one, nil, true end) end
    end
    return "fixed"
end

-- One fix -> "fixed", "fine" (nothing wrong there), "absent" (not in memory now) or "failed", why
function M.one(id, list, say)
    local fix = list[id]
    local object = find(fix.path)
    if not object then return "absent" end
    if fix.kind == 8 then return listen(id, fix, object, say) end
    local now = read(fix.kind, object, fix.steps, fix)
    if fix.kind == 4 then
        if LcpFixRef(id, now) ~= 1 then return "fine" end
        local text = entry(fix.right)
        if not text then return "failed", "not found: " .. fix.right end
        write(4, object, fix.steps, text)
        if read(4, object, fix.steps, fix) ~= fix.right then return "failed", "still the old text" end
    elseif fix.kind == 5 or fix.kind == 6 then
        if LcpFixRef(id, now) ~= 1 then return "fine" end
        local words = fix.right
        if fix.kind == 6 then
            local from, to = now:find(fix.wrong, 1, true)
            words = now:sub(1, from - 1) .. fix.right .. now:sub(to + 1)
        end
        write(5, object, fix.steps, StaticFindObject("/Script/Engine.Default__KismetTextLibrary"):Conv_StringToText(words))
        if read(5, object, fix.steps) ~= words then return "failed", "still the old words" end
    elseif fix.kind == 1 then
        if LcpFixRef(id, now) ~= 1 then return "fine" end
        local right
        if fix.right ~= "" then
            right = find(fix.right)
            if not right then LoadAsset(fix.right) right = find(fix.right) end
            if not right then return "failed", "not found: " .. fix.right end
        end
        write(1, object, fix.steps, right)
        now = read(1, object, fix.steps)
        if now ~= fix.right then return "failed", "still " .. now end
    else
        local what, value = LcpFix(id, now)
        if what ~= 1 then return "fine" end
        write(fix.kind, object, fix.steps, value, fix)
        now = read(fix.kind, object, fix.steps, fix)
        if LcpFix(id, now) ~= 0 or math.abs(now - value) > 1e-6 then return "failed", "still " .. tostring(now) end
    end
    return "fixed"
end

function M.list()
    local list = {}
    for id = 1, LcpCount() or 0 do
        list[id] = { title = LcpInfo(id, 0), path = LcpInfo(id, 1), steps = M.parse(LcpInfo(id, 2)), right = LcpInfo(id, 3), kind = LcpInfo(id, 4), wrong = LcpInfo(id, 5) }
    end
    return list
end

-- All fixes once. say(text) is told of what was fixed and, once each, of what could not be.
function M.pass(list, say)
    local n = { fixed = 0, fine = 0, absent = 0, failed = 0 }
    for id, fix in ipairs(list) do
        local ok, what, why = pcall(M.one, id, list, say)
        if not ok then what, why = "failed", what end
        n[what] = n[what] + 1
        if what == "fixed" then say("fixed: " .. fix.title)
        elseif what == "failed" and not fix.told then
            fix.told = true
            say("could not fix: " .. fix.title .. " (" .. tostring(why) .. ")")
        end
    end
    return n
end

return M
