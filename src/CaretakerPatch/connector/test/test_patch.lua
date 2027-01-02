-- The real Lua and the real DLLs against a make-believe game.
package.path = SCRIPTS .. "\\?.lua;" .. package.path
local apply = require("apply")
local checks = 0
local function check(ok, what) checks = checks + 1 if not ok then error("FAIL " .. what, 2) end end

local objects, loaded, loadable = {}, {}, {}
local function Obj(path) return setmetatable({ path = path }, { __index = { IsValid = function() return true end, GetFullName = function() return "VoyageItem " .. path end } }) end
local null = { IsValid = function() return false end }
function StaticFindObject(p) return objects[p] or null end
function LoadAsset(p) loaded[#loaded + 1] = p if loadable[p] then objects[p] = Obj(p) end end
local function Map(t) return { t = t, Contains = function(s, k) return s.t[k] ~= nil end, Find = function(s, k) return s.t[k] or error("missing") end, Add = function(s, k, v) s.t[k] = v end } end

-- The game's texts: one language at a time.
local texts = {}
local function Text(s) return { ToString = function() return s end } end
function FName(s) return s end
objects["/Script/Engine.Default__KismetTextLibrary"] = { IsValid = function() return true end,
    Conv_StringToText = function(_, s) return Text(s) end,
    TextFromStringTable = function(_, tab, key) return Text(texts[tab .. "#" .. key] or "<MISSING STRING TABLE ENTRY>") end }

local hooks, address = {}, 0
function RegisterHook(path, f) hooks[#hooks + 1] = { path = path, f = f } end
local there, asked = nil, nil -- what is in the world already
function FindAllOf(class) if class == "BP_Rocket_Screen_World_C" or class == "BP_Module_Dumpster_C" or class == "BP_Boat_Barge_C" then return end asked = class return there end -- no rocket consoles, grinders or ships, which are asked for on every pass
local function At(o) address = address + 1 local a = address o.GetAddress = function() return a end o.IsValid = o.IsValid or function() return true end return o end

local list = apply.list()
check(#list == 56, "56 fixes")
for id, f in ipairs(list) do check(f.title and f.path:find("^/Game/") and #f.steps > 0 and f.kind >= 1 and f.kind <= 8, "fix " .. id .. " is complete") end
check(LcpInfo(57, 0) == nil and LcpInfo(0, 0) == nil and LcpInfo(57, 4) == 0 and LcpInfo(1, 6) == nil, "no fix 57 or 0")
local s = apply.parse("Stages[3].ResourceProduction{11}")
check(#s == 4 and s[1] == "Stages" and s[2] == 4 and s[3] == "ResourceProduction" and s[4].key == 11, "field path")
check(not pcall(apply.parse, "A..B"), "bad field path")

local said = {}
local function pass() said = {} return apply.pass(list, function(t) said[#said + 1] = t end) end
local n = pass()
check(n.absent == 56 and #said == 0 and #loaded == 0, "nothing in memory: nothing done")

-- The game as it ships (WRONG comes from the exported data).
local function place(f, value)
    local o = objects[f.path] or Obj(f.path)
    objects[f.path] = o
    local h = o
    for i = 1, #f.steps - 1 do
        local k = f.steps[i]
        if rawget(h, k) == nil then
            local nxt = type(f.steps[i + 1]) == "table" and Map({}) or {}
            if math.type(k) then for j = #h + 1, k do h[j] = nxt end end
            h[k] = nxt
        end
        h = h[k]
    end
    local last = f.steps[#f.steps]
    if type(last) == "table" then h.t[last.key] = value else h[last] = value end
    return function() if type(last) == "table" then return h.t[last.key] else return h[last] end end
end
for id, f in ipairs(list) do if f.kind == 1 then loadable[f.right] = true end end
local wrong = dofile(WRONG_FILE or (SCRIPTS .. "\\..\\..\\..\\connector\\out\\wrong.lua"))
local get = {}
for id, f in ipairs(list) do
    local w = wrong[id]
    if f.kind == 4 then check(w == f.wrong, "wrong text " .. id) texts[f.wrong] = texts[f.wrong] or "wrong words " .. id texts[f.right] = texts[f.right] or "right words " .. id get[id] = place(f, Text(texts[w]))
    elseif f.kind == 7 then loadable[f.right] = true local m = Map({}) place(f, m) get[id] = function() return objects[f.right] and m.t[objects[f.right]] end
    elseif f.kind == 8 then objects[f.path] = At({}) check(w == 0.0, "wrong behaviour " .. id) get[id] = function() end
    elseif f.kind >= 5 then get[id] = place(f, Text(w))
    elseif f.kind == 1 then get[id] = place(f, w == "" and null or Obj(w)) else get[id] = place(f, w) end
end
n = pass()
for _, t in ipairs(said) do if t:find("could not") then print(t) end end
check(n.fixed == 56 and n.failed == 0, "all fixed on the shipped values: " .. n.fixed)
for id, f in ipairs(list) do
    local v = get[id]()
    if f.kind == 4 then check(v:ToString() == texts[f.right] and v:ToString() ~= texts[f.wrong], "right text " .. id) end
    if f.kind == 5 then check(v:ToString() == f.right, "right words " .. id) end
    if f.kind == 6 then local a, b = wrong[id]:find(f.wrong, 1, true) check(v:ToString() == wrong[id]:sub(1, a - 1) .. f.right .. wrong[id]:sub(b + 1) and not v:ToString():find(f.wrong, 1, true), "right phrase " .. id) end
    if f.kind == 1 then check((v and v.path or "") == f.right, "right reference " .. id) end
end
check(get[13]() == 0.05 and get[14]() == 25.0 and get[15]() == 25.0 and get[16]() == 1000000.0 and get[27]() == 1.0, "right numbers")
n = pass()
check(n.fine == 56 and #said == 0, "a second pass changes nothing")

-- Somebody else's values stay.
place(list[5], Obj("/Game/Other.Other")) place(list[16], 0.5) place(list[13], 0.01)
n = pass()
check(n.fine == 56 and get[5]().path == "/Game/Other.Other" and get[16]() == 0.5 and get[13]() == 0.01, "others' changes stay")
place(list[7], null)
check(pass().fine == 56, "already empty stays empty")

-- A map entry under an asset: another value there stays, other entries stay, no asset: untouched.
do
    local f = list[27]
    local key, other = objects[f.right], Obj("/Game/Other.Table")
    local m = Map({ [key] = 0.5 }) place(f, m) check(pass().fixed == 0 and m.t[key] == 0.5, "somebody's own chance stays")
    m = Map({ [other] = 0.3 }) place(f, m) check(pass().fixed == 1 and m.t[key] == 1.0 and m.t[other] == 0.3, "added beside another entry")
    objects[f.right] = nil loadable[f.right] = nil
    m = Map({}) place(f, m) n = pass() check(n.failed == 1 and #said == 1 and next(m.t) == nil, "the table is not to be had: failed, untouched")
    objects[f.right], f.told = key, nil check(pass().fixed == 1 and m.t[key] == 1.0, "fixed once it is there")
    check(LcpFixRef(27, "x") == -1 and LcpFix(27, 0.0) == 1 and LcpFix(27, 1.0) == 0, "an entry is a number")
end

-- A behaviour: listens once, puts right only what is wrong, listens again to a blueprint loaded anew.
do
    local f = list[31]
    check(#hooks == 19 and hooks[1].path == f.path, "listens once")
    local gone = At({ IsValid = function() return false end })
    local made, older = At({}), At({})
    local function run(known, queue, fab)
        local e = { CurrentFabricationItem = { Item = known }, Fabricator = fab or At({ ItemQueue = queue }) }
        hooks[1].f({ get = function() return e end })
        return e.CurrentFabricationItem.Item
    end
    check(run(gone, { { Item = made } }) == made, "told what is being made")
    check(run(older, { { Item = made }, { Item = older } }) == made, "not an older craft")
    check(run(made, { { Item = made } }) == made, "already right")
    check(run(older, {}) == older and run(older, nil, gone) == older and run(older, { { Item = gone } }) == older, "nothing being made, or taken off: untouched")
    said = {} hooks[1].f({ get = function() error("gone") end }) hooks[1].f({ get = function() error("gone") end })
    check(#said == 0 or #said == 1, "an error there does not reach the game")
    f.told = nil
    local early = At({ CurrentFabricationItem = { Item = gone }, Fabricator = At({ ItemQueue = { { Item = made } } }) })
    local default = At({ CurrentFabricationItem = { Item = gone }, Fabricator = gone })
    there = { gone, default, At({}), early } said = {}
    objects[f.path] = At({}) check(pass().fixed == 1 and #hooks == 20 and #said == 2, "a blueprint loaded anew; one broken enhancer is told of")
    check(asked == "BP_Module_Enhancer_Base_C" and early.CurrentFabricationItem.Item == made, "one attached before it listened is told too")
    check(default.CurrentFabricationItem.Item == gone, "one attached to nothing: untouched")
    early.CurrentFabricationItem.Item = gone check(pass().fixed == 0 and #hooks == 20 and early.CurrentFabricationItem.Item == gone, "looked at once only")
    there, f.told = nil, nil
    check(LcpFix(31, 0.0) == 1 and LcpFix(31, 1.0) == 0 and LcpFixRef(31, "x") == -1, "asked with a number")
end

-- An enhancer that moved: only another fabricator's cancel, during a craft on its own, locks it again.
do
    local f = list[32]
    check(hooks[2].path == f.path, "listens to the cancel")
    local gone = At({ IsValid = function() return false end })
    local new, old = At({ ItemQueue = { {} } }), At({ ItemQueue = {} })
    local function cancel(own, source)
        local calls = {}
        local e = { Fabricator = own, UpdateInteractEnabled = function(_, on) calls[#calls + 1] = on end }
        hooks[2].f({ get = function() return e end }, { get = function() return source end })
        return #calls == 1 and calls[1] == false, #calls
    end
    check(cancel(new, old), "a cancel on the old one: locked again")
    for what, c in pairs({ ["its own cancel"] = { new, new }, ["nothing being made"] = { old, new }, ["taken off"] = { gone, old }, ["no source"] = { new, gone } }) do
        local _, calls = cancel(c[1], c[2]) check(calls == 0, what .. ": left alone")
    end
    f.told = nil hooks[2].f({ get = function() return { Fabricator = new } end }) check(not f.told, "no source given: no error")
    check(LcpFix(32, 0.0) == 1 and LcpFix(32, 1.0) == 0, "asked with a number")
end

-- Two gates saved with their link open and far away: the record of the dialled one is put right, and the
-- link they come back with is closed. Every other pair, and every other link, is left alone.
do
    check(hooks[3].path == list[35].path, "listens to the gates")
    local function S(s) return { ToString = function() return s end } end
    local function P(v) return { get = function() return v end } end
    local before, rec, gates = FindAllOf, nil, nil
    local all = At({ BuiltPortals = { ForEach = function(_, f) for k, v in pairs(rec) do f(P(S(k)), P(v)) end end } })
    function FindAllOf(class) return class == "VoyagePortalSubsystem" and { all } or class == "VoyagePortalComponent" and gates or nil end
    local function R(link, state, age, placed) return { bPlaced = placed ~= false, LastState = state, LinkedAddress = S(link), SnapshotUtc = os.time() - (age or 1000) } end
    local function G(name, state, target, pending)
        local g = At({ PortalState = state, TargetDestination = { Address = S(target or "") }, PendingDestination = { Address = S(pending or "") }, lost = 0 })
        g.GetPortalAddress = function() return S(name) end
        g.LoseConnection = function(o) o.lost = o.lost + 1 o.PortalState = 1 end
        return g
    end
    local function event(g) hooks[3].f(P(At({})), P(g)) end
    local function dial(records, others, to)
        rec = records local c = G("C", 2, "", to or "A") gates = { c } for _, o in ipairs(others or {}) do gates[#gates + 1] = o end
        event(c) return c
    end
    local function stuck(age) return { A = R("B", 4, age), B = R("A", 4, age), C = R("", 1) } end
    local c = dial(stuck())
    check(rec.A.LastState == 1 and rec.B.LastState == 4 and rec.C.LastState == 1, "the dialled gate is free, nothing else is written")
    c.PortalState = 3 c.TargetDestination.Address = S("A")
    local a, b = G("A", 4, "B"), G("B", 4, "A") gates = { c, a, b }
    event(b) event(a) check(a.lost == 1 and b.lost == 1 and c.lost == 0, "both come back: the old link is closed, the dialling gate is not touched")
    a.PortalState = 4 a.TargetDestination.Address = S("C") event(a) b.PortalState = 4 event(b) check(a.lost == 1 and b.lost == 1, "once only: the new link stays")
    for what, t in pairs({
        ["still within its time"] = { stuck(299) }, ["one end written lately"] = { { A = R("B", 4), B = R("A", 4, 10) } },
        ["the dialled gate is here"] = { stuck(), { G("A", 4, "B") } }, ["its partner is here"] = { stuck(), { G("B", 4, "A") } },
        ["the partner is closed"] = { { A = R("B", 4), B = R("", 1) } }, ["the partner has another link"] = { { A = R("B", 4), B = R("D", 4), D = R("B", 4) } },
        ["no such partner"] = { { A = R("B", 4) } }, ["linked with the dialling gate"] = { { A = R("C", 4), C = R("A", 4) } },
        ["taken down"] = { { A = R("B", 4, 1000, false), B = R("A", 4) } }, ["the partner taken down"] = { { A = R("B", 4), B = R("A", 4, 1000, false) } },
        ["linked with itself"] = { { A = R("A", 4) } }, ["an unknown gate"] = { stuck(), {}, "Z" } }) do
        local was = {} for k, v in pairs(t[1]) do was[k] = v.LastState end
        local d = dial(t[1], t[2], t[3]) for k, v in pairs(rec) do check(v.LastState == was[k], what .. ": left alone") end
        d.PortalState = 4 d.TargetDestination.Address = S("A") local g = G("A", 4, "B") gates = { d, g } event(g) check(g.lost == 0, what .. ": no link closed")
    end
    for what, f in pairs({ ["the dial was given up"] = function(d) d.PortalState = 1 end, ["it dials elsewhere now"] = function(d) d.PortalState = 4 d.TargetDestination.Address = S("Z") end, ["another world"] = function() gates = {} end }) do
        local d = dial(stuck()) d.PortalState = 3 d.TargetDestination.Address = S("A") local g = G("A", 4, "B") gates = { d } f(d) gates[#gates + 1] = g
        event(g) check(g.lost == 0, what .. ": the link stays")
    end
    c = dial(stuck()) c.PortalState = 3 c.TargetDestination.Address = S("A") a = G("A", 4, "C") gates = { c, a } event(a) check(a.lost == 0, "already linked with the dialling gate: stays")
    -- Given up and dialled again, by the same gate, by another, or to the other one of the pair.
    for what, t in pairs({ ["dialled again"] = { "C", "A" }, ["another gate dials"] = { "D", "A" }, ["the partner is dialled"] = { "D", "B" } }) do
        c = dial(stuck()) c.PortalState = 1 local d = t[1] == "C" and c or G(t[1], 1) d.PortalState = 2 d.PendingDestination.Address = S(t[2]) gates = { c, d } event(d)
        d.PortalState = 3 d.TargetDestination.Address = S(t[2]) a, b = G("A", 4, "B"), G("B", 4, "A") gates = { c, d, a, b } event(a) event(b)
        check(a.lost == 1 and b.lost == 1 and d.lost == 0, what .. ": the old link is closed")
    end
    -- The first dial came to nothing (no power, say): the partner is still marked, and must be free when dialled.
    c = dial(stuck()) c.PortalState = 1 check(rec.A.LastState == 1 and rec.B.LastState == 4, "only the dialled one so far")
    c.PortalState = 2 c.PendingDestination.Address = S("B") event(c) check(rec.B.LastState == 1, "the partner is free too when dialled later")
    c = dial({ A = R("B", 1), B = R("A", 4) }, {}, "B") check(rec.B.LastState == 1 and rec.A.LastState == 1, "and after a save in between")
    c = dial(stuck()) c.PortalState = 4 c.TargetDestination.Address = S("A") a = G("A", 4, "B") gates = { c, a } event(a) check(a.lost == 1, "the dialling gate is open by now: the old link is closed")
    c = dial(stuck()) c.PortalState = 5 c.TargetDestination.Address = S("A") a = G("A", 4, "B") gates = { c, a } event(a) check(a.lost == 0, "the dialling gate is closing by now: the link stays")
    -- The partner came back closed and is used for something else.
    c = dial(stuck()) c.PortalState = 4 c.TargetDestination.Address = S("A") b = G("B", 2, "", "D") gates = { c, b } event(b) b.PortalState = 4 b.TargetDestination.Address = S("D") event(b) check(b.lost == 0, "a new link of the partner stays")
    c = dial(stuck()) c.PortalState = 4 c.TargetDestination.Address = S("A") b = G("B", 4, "D") gates = { c, b } event(b) check(b.lost == 0, "dialled by another gate: stays")
    c = dial(stuck()) c.PortalState = 4 c.TargetDestination.Address = S("A") b = G("B", 2, "", "A") gates = { c, b } event(b) b.PortalState = 4 b.TargetDestination.Address = S("A") event(b) check(b.lost == 0, "a new link to the old partner stays")
    rec = stuck() c = G("C", 4, "A") gates = { c } event(c) check(rec.A.LastState == 4, "only when dialling")
    list[35].told = nil hooks[3].f(P(At({})), nil) check(not list[35].told, "no gate given: no error")
    check(LcpFix(35, 0.0) == 1 and LcpFix(35, 1.0) == 0, "asked with a number")
    -- Another save loaded: the hook from before is still called, and must not undo what the new one noted.
    objects[list[35].path] = At({}) check(pass().fixed == 1 and hooks[#hooks].path == list[35].path, "listens again after a reload")
    local old, new = hooks[3].f, hooks[#hooks].f
    local function both(g) old(P(At({})), P(g)) new(P(At({})), P(g)) old(P(At({})), P(g)) end
    rec = stuck() c = G("C", 2, "", "A") gates = { c } both(c) check(rec.A.LastState == 1, "freed after a reload")
    c.PortalState = 3 c.TargetDestination.Address = S("A") a = G("A", 4, "B") gates = { c, a } both(a) check(a.lost == 1, "and its old link is closed, once")
    rec = stuck() c = G("C", 2, "", "A") gates = { c } old(P(At({})), P(c)) check(rec.A.LastState == 4, "the old hook does nothing by itself")
    FindAllOf = before
end

-- A rocket loaded with its door open, a pod that packs, and goggles taken off.
do
    local function P(v) return { get = function() return v end } end
    local before, later = FindAllOf, {}
    function ExecuteInGameThreadWithDelay(ms, f) later[#later + 1] = { ms = ms, f = f } end
    check(hooks[4].path == list[36].path and hooks[5].path == list[37].path and hooks[6].path == list[38].path, "listens to the three")
    local function rocket(open, at, playing)
        local set = {}
        hooks[4].f(P({ bIsDoorOpen = open, SetDoorTimeline = function(_, t) set[#set + 1] = t end, Timeline = { IsValid = function() return true end, IsPlaying = function() return playing end, GetTimelineLength = function() return 2.0 end, GetPlaybackPosition = function() return at end } }))
        return #set, set[1]
    end
    local n, t = rocket(true, 1.0) check(n == 1 and t == 2.0, "the door goes all the way")
    check(rocket(true, 2.0) == 0 and rocket(false, 0.0) == 0 and rocket(true, 1.0, true) == 0, "open, closed or moving: left alone")
    local function box(name, free) return { IsValid = function() return true end, GetFullName = function() return name end, VoyageInventoryWeightLimited = { bAllowBeyondWeightLimit = free } } end
    local function free(b) return b.VoyageInventoryWeightLimited.bAllowBeyondWeightLimit end
    local a, b, other, mine = box("a", false), box("b", false), box("other", true), box("mine", true)
    FindAllOf = function(class) return class == "BP_RocketReward_InventoryBox_C" and { a, b, other, mine } or nil end
    hooks[5].f(P({ RewardBoxes = { a, b, mine } }))
    check(free(a) and free(b) and #later == 1 and later[1].ms == 500, "no limit while it packs")
    later[1].f() check(free(a) and free(b) and #later == 2 and later[2].ms == 500, "still none after the first wait")
    later[2].f() check(not free(a) and not free(b), "the limit is back") check(free(other) and free(mine), "a box without a limit keeps it so")
    hooks[5].f(P({ RewardBoxes = { mine } })) hooks[5].f(P({ RewardBoxes = {} })) check(#later == 2, "nothing lifted: nothing to put back")
    FindAllOf = function(class) return class ~= "BP_Module_Dumpster_C" and class ~= "BP_Boat_Barge_C" and { { IsValid = function() return true end, RewardBoxes = { a } } } or nil end
    objects[list[37].path] = At({}) check(pass().fixed == 1 and not free(a) and #later == 2, "a pod that was there before is left alone")
    FindAllOf = before
    local gone, cleared = { IsValid = function() return false end }, {}
    local camera = { IsValid = function() return true end, ClearOverridePPBlends = function(_, key) cleared[#cleared + 1] = key end }
    local function off(c) hooks[6].f(P({}), c and P(c)) end
    off({ IsValid = function() return true end, PlayerCameraManager = camera }) check(#cleared == 1 and cleared[1] == "Nightvision", "the picture is cleared")
    off({ IsValid = function() return true end, PlayerCameraManager = gone }) off(gone) off(nil) check(#cleared == 1 and not list[38].told, "nobody there: no error")
    for id = 36, 39 do check(LcpFix(id, 0.0) == 1 and LcpFix(id, 1.0) == 0 and not list[id].told, "asked with a number " .. id) end
end

-- A quest that asks one seed for all of them.
do
    local before, clock, now, looks = FindAllOf, os.clock, 1000, 0
    os.clock = function() return now end
    check(hooks[7].path == list[39].path, "listens to the quest")
    local gone = { IsValid = function() return false end }
    local function bed(class) return { IsValid = function() return true end, GetClass = function() return { GetFName = function() return { ToString = function() return class end } end } end } end
    local small, pot = bed("BP_Eden_FarmingSeedBed_Small_C"), bed("BP_Pot_C")
    local function seed(on, where) return { IsValid = function() return true end, Growing = on, GetAttachParentActor = function() return where end } end
    local seeds
    FindAllOf = function(class) looks = looks + 1 return class == "BP_FarmingSeed_C" and seeds or nil end
    local function ask(list) if list then seeds, now = list, now + 1 end return hooks[7].f({ get = function() return {} end }, { get = function() return nil end }) end
    local r = ask({ seed(false, small), seed(true, small) }) check(r and r.bSuccess == true and next(r, next(r)) == nil, "the second one grows: yes")
    for what, t in pairs({ ["none grows"] = { seed(false, small) }, ["elsewhere"] = { seed(true, pot) }, ["planted nowhere"] = { seed(true, gone) }, ["gone"] = { gone }, ["none there"] = {} }) do
        check(ask(t) == nil, what .. ": the quest's own answer stays")
    end
    ask({ seed(true, small) }) looks, seeds = 0, {} now = now + 0.9 check(ask().bSuccess and looks == 0, "looks once a second at most")
    now = now + 0.2 check(ask() == nil and looks == 1, "and then again")
    seeds, now = { { IsValid = function() error("broken") end } }, now + 1 check(ask() == nil and list[39].told, "an error there leaves the answer alone") list[39].told = nil
    FindAllOf, os.clock = before, clock
end

-- Rewards held under a committee's translated name go to the committee; all others stay where they are.
do
    local before = FindAllOf
    check(hooks[8].path == list[40].path, "listens to the rocket's cargo")
    local function P(v) return { get = function() return v end } end
    local function S(s) return { ToString = function() return s end } end
    local function item(name) return { GetFName = function() return S(name) end } end
    local pear, core, flower, mine = item("DA_Item_TreeFruit_Pear"), item("DA_ReferenceCore_Nugget"), item("DA_Item_SaussureaLanicep"), item("DA_Item_Mine")
    local order, held
    local function Items(t) return { t = t, ForEach = function(_, f) for k, v in pairs(t) do f(P(k), P(v)) end end, Remove = function(_, k) order[#order + 1] = "out" t[k] = nil end } end
    local function player() return { IsValid = function() return true end, PlayerGameProgress = { CommitteeHeldRewards = { ForEach = function(_, f) for k, v in pairs(held) do f(P(S(k)), P({ Items = v })) end end } } } end
    objects["/Script/Voyage.Default__VoyageCommitteeLibrary"] = { IsValid = function() return true end, HoldCommitteeReward = function(_, world, name, asset, what, count)
        check(world and asset == nil, "held by the game itself") order[#order + 1] = "in"
        held[name] = held[name] or Items({}) held[name].t[what] = (held[name].t[what] or 0) + count end }
    FindAllOf = function(class) return class == "VoyagePlayerState" and { { IsValid = function() return false end }, player() } or class == "BP_RocketCollector_C" and there or nil end
    local function rocket(t) order, held = {}, {} for k, v in pairs(t) do held[k] = Items(v) end hooks[8].f(P({})) return #order end
    check(rocket({ ["Habitat-Pflege"] = { [pear] = 3 }, ["Medio e frontale"] = { [core] = 2, [flower] = 1 } }) == 6, "three are moved")
    check(held.HAB_CARE.t[pear] == 3 and held.MEAN_AND_FRONT.t[core] == 2 and held.MEAN_AND_FRONT.t[flower] == 1, "each to its own committee")
    check(next(held["Habitat-Pflege"].t) == nil and table.concat(order, " ") == "out out out in in in", "all are out before the first is put back")
    rocket({ ["Habitat-Pflege"] = { [pear] = 3 }, HAB_CARE = { [pear] = 4 } }) check(held.HAB_CARE.t[pear] == 7, "added to what is held there")
    for what, t in pairs({ ["in English"] = { HAB_CARE = { [pear] = 3 } }, ["for another committee"] = { DECK_OPS = { [pear] = 3 } }, ["an unknown item"] = { ["Habitat-Pflege"] = { [mine] = 1 } }, ["nothing held"] = {} }) do
        check(rocket(t) == 0, what .. ": left alone")
    end
    order, held = {}, { ["Habitat-Pflege"] = Items({ [pear] = 1 }) }
    there = { { IsValid = function() return true end } } objects[list[40].path] = At({}) check(pass().fixed == 1 and #order == 0, "nothing is moved before a rocket comes in")
    there = nil check(LcpFix(40, 0.0) == 1 and LcpFix(40, 1.0) == 0 and not list[40].told, "asked with a number 40")
    FindAllOf = before
end

-- Two quest checks that say no to what was done: only their answer is put right, nothing is written.
do
    local before, clock, now = FindAllOf, os.clock, 5000
    os.clock = function() return now end
    local function P(v) return { get = function() return v end } end
    local function List(t) return { ForEach = function(_, f) for k, v in pairs(t) do f(P(k), P(v)) end end } end
    for i, id in ipairs({ 41, 42 }) do check(hooks[8 + i].path == list[id].path, "listens to quest check " .. id) end
    local function ask(n, logic) At(logic) now = now + 1 local had = {} for k, v in pairs(logic) do had[k] = v end
        local r = hooks[8 + n].f(P(logic), P(nil)) for k, v in pairs(logic) do check(had[k] == v, "the quest is not written to") end
        check(r == nil or (r.bSuccess == true and next(r, next(r)) == nil), "a yes or the quest's own answer") return r ~= nil end
    local gone = { IsValid = function() return false end }
    local sent, held, mine, looks = {}, {}, true, 0
    local player = { IsValid = function() return true end, PlayerGameProgress = { CommitteeHeldRewards = { ForEach = function(_, f) looks = looks + 1 for k, v in pairs(held) do f(P(k), P({ Items = List(v) })) end end } } }
    local pc = { IsValid = function() return true end, IsLocalPlayerController = function() return mine end, PlayerState = player }
    FindAllOf = function(class) return class == "VoyagePlayerController" and { gone, pc } or nil end
    objects["/Script/Voyage.Default__VoyageBlueprintUIFunctionLibrary"] = { IsValid = function() return true end, GetSentSamplesAssets = function(_, who, out) check(who == pc, "of this player") for i, v in ipairs(sent) do out[i] = v end end }
    local function sample(kind, at) return At({ IsValid = function() return true end, SampleType = kind, at = at or 1700000000 }) end
    player.GetSampleCollectData = function(_, which, out) out.CollectedTimeUtc, out.SentTimeUtc = 1, which.at end
    local function samples(flag, ...) return ask(1, { HasSampleBeenSent = flag, SampleType = List({ ... }), SampleDataAsset = gone }) end
    sent = { sample(1), sample(3) } check(samples(false, 1) and samples(false, 3) and samples(false, 7, 1), "any sample sent counts")
    check(not samples(false, 2) and not samples(false), "another kind does not")
    sent = { sample(1, 0) } check(not samples(false, 1), "scanned, and not sent yet") sent = { sample(1, 0), sample(1) } check(samples(false, 1), "one of two is sent")
    check(ask(1, { HasSampleBeenSent = false, SampleType = List({}), SampleDataAsset = sent[2] }) and not ask(1, { HasSampleBeenSent = false, SampleType = List({}), SampleDataAsset = sent[1] }), "one certain sample") check(not samples(true, 1), "already yes: left alone")
    sent = { gone, sample(1) } check(samples(false, 1) and not samples(false, 3), "a sample that is gone")
    sent = {} check(not samples(false, 1), "nothing sent")
    local pear, core = At({}), At({})
    local function cargo(flag, want, heard) return ask(2, { HasCollectedAllItems = flag, RequiredItems = List(want), TotalItemsCollected = List(heard or {}) }) end
    held = { HAB_CARE = { [pear] = 1 }, ["Habitat-Pflege"] = { [pear] = 1 }, MEAN_AND_FRONT = { [core] = 1 } }
    check(cargo(false, { [pear] = 2 }) and cargo(false, { [pear] = 1, [core] = 1 }), "what is held did come in")
    check(not cargo(false, { [pear] = 3 }) and not cargo(false, { [pear] = 1, [core] = 2 }) and not cargo(false, {}), "too little, or nothing asked for")
    check(cargo(false, { [pear] = 3 }, { [pear] = 3 }) and not cargo(false, { [pear] = 3 }, { [pear] = 2 }), "what it heard itself counts, and not twice")
    check(not cargo(true, { [pear] = 1 }), "already yes: left alone")
    local quest = At({ HasCollectedAllItems = false, RequiredItems = List({ [pear] = 1 }), TotalItemsCollected = List({}) }) looks = 0
    for _ = 1, 50 do check(hooks[10].f(P(quest)).bSuccess, "the same answer") end check(looks == 1, "looks once a second at most") now = now + 1 hooks[10].f(P(quest)) check(looks == 2, "and then again")
    mine = false sent = { sample(1) } check(not samples(false, 1) and not cargo(false, { [pear] = 1 }), "no player here: left alone")
    for id = 41, 42 do check(LcpFix(id, 0.0) == 1 and LcpFix(id, 1.0) == 0 and not list[id].told, "asked with a number " .. id) end
    there = { { IsValid = function() return true end } } FindAllOf = function(class) return class ~= "BP_Module_Dumpster_C" and class ~= "BP_Boat_Barge_C" and there or nil end
    for id = 41, 42 do objects[list[id].path] = At({}) end check(pass().fixed == 2 and #said == 2, "the quests in the game's own files are not looked at") there = nil
    FindAllOf, os.clock = before, clock
end

-- Cargo that moves is put to rest before the launch; hard rain is asked for under the name of light rain.
do
    local before = FindAllOf
    local function P(v) return { get = function() return v end } end
    check(hooks[11].path == list[43].path and hooks[12].path == list[44].path, "listens to the launch and the weather")
    local rested = 0
    local function part(physics, awake) return { IsValid = function() return true end, IsSimulatingPhysics = function() return physics end, IsAnyRigidBodyAwake = function() return awake end, PutRigidBodyToSleep = function(_, name) check(physics and awake and name == "None", "only what moves") rested = rested + 1 end } end
    local function cargo(...) local parts = { ... } return { IsValid = function() return true end, K2_GetComponentsByClass = function(_, class) check(class == "parts", "its parts") return parts end } end
    local gone = { IsValid = function() return false end }
    objects["/Script/Engine.PrimitiveComponent"] = "parts"
    local rocket = At({ GetActorsInsideRocket = function(_, out) for i, v in ipairs({ cargo(part(true, true), gone), gone, cargo(part(true, false)), cargo(part(false, true)), cargo(), cargo(part(false, false), part(true, true)) }) do out[i] = v end end })
    check(hooks[11].f(P(rocket)) == nil and rested == 2, "what moves is put to rest, and nothing else") hooks[11].f(P(At({ GetActorsInsideRocket = function() end }))) check(rested == 2, "an empty rocket")
    local function name(s) return { ToString = function() return s end } end
    local plain_name = FName FName = name
    local scanner, asked, breaks
    local function tag(s) return { TagName = name(s) } end
    local function text(t) return type(t.TagName) == "string" and t.TagName or t.TagName:ToString() end
    scanner = At({ has = {}, UDW = { IsValid = function() return true end, ["Local Weather State"] = { Rain = 0, Snow = 0 } }, WeatherTagRainLight = tag("L"), WeatherTagRainMedium = tag("M"), WeatherTagRainHard = tag("H") })
    scanner.CurrentWeatherTags = { GameplayTags = { ForEach = function(_, f) for k in pairs(scanner.has) do f(nil, P(tag(k))) end end } }
    function scanner:GetTagsFromWeather() asked = asked + 1 if breaks then error("broken") end
        if self.UDW["Local Weather State"].Rain > 0 then self.has[text(self.WeatherTagRainLight)] = true end
        self.has[text(self.WeatherTagRainMedium)] = nil self.has[text(self.WeatherTagRainHard)] = nil hooks[12].f(P(self)) end
    local function tags(rain, snow) scanner.has, asked = {}, 0 scanner.UDW["Local Weather State"].Rain, scanner.UDW["Local Weather State"].Snow = rain, snow or 0 scanner:GetTagsFromWeather()
        check(text(scanner.WeatherTagRainLight) == "L" and text(scanner.WeatherTagRainMedium) == "M" and text(scanner.WeatherTagRainHard) == "H", "the names are back")
        return (scanner.has.L and "L" or "") .. (scanner.has.M and "M" or "") .. (scanner.has.H and "H" or "") end
    check(tags(0) == "" and tags(2) == "L" and tags(3) == "L" and asked == 1, "light rain as before") check(tags(3.5) == "LM" and asked == 2, "more rain") check(tags(7) == "LM" and tags(7.5) == "LMH" and asked == 3, "a storm")
    check(tags(10, 1) == "L" and asked == 1, "snow is left to the game") check(tags(1) == "L", "and it goes away again")
    scanner.has, asked = { L = true, M = true, H = true }, 0 scanner.UDW["Local Weather State"].Rain, scanner.UDW["Local Weather State"].Snow = 10, 0 hooks[12].f(P(scanner)) check(asked == 0, "a game that does it itself is left alone")
    scanner.has, breaks = {}, true said = {} hooks[12].f(P(scanner)) breaks = false check(list[44].told and #said == 1 and tags(10) == "LMH", "an error is told of once, and the names are back") list[44].told = nil
    scanner.UDW.IsValid = function() return false end scanner.has, asked = {}, 0 hooks[12].f(P(scanner)) check(asked == 0, "no weather") FName = plain_name
    FindAllOf = before
end

-- The boom box: its own volume to its player, and nothing at full volume or without a player.
do
    local function P(v) return { get = function() return v end } end
    local gone = { IsValid = function() return false end }
    check(hooks[13].path == list[49].path, "listens to the boom box")
    local set = {}
    local player = At({ SetMasterVolume = function(_, v) set[#set + 1] = v end })
    hooks[13].f(P(At({ Volume = 0.3, ModTracker = player }))) check(#set == 1 and set[1] == 0.3, "the saved volume is used")
    hooks[13].f(P(At({ Volume = 0.0, ModTracker = player }))) check(#set == 2 and set[2] == 0.0, "silent stays silent")
    hooks[13].f(P(At({ Volume = 1.0, ModTracker = player }))) check(#set == 2, "full volume is left alone")
    hooks[13].f(P(At({ Volume = 0.3, ModTracker = gone }))) check(#set == 2 and not list[49].told, "no player, nothing done")
end

-- The rocket console: each line by itself, and a second look only when a line changed.
do
    local before = FindAllOf
    local function P(v) return { get = function() return v end } end
    local gone = { IsValid = function() return false end }
    local st = "/Game/LocalizationStringTables/ST_Modules.ST_Modules#"
    texts[st .. "Connected"], texts[st .. "Disconnected"] = "verbunden", "getrennt"
    check(hooks[14].path == list[50].path, "listens to the console")
    list[50].told = nil -- tests above hand out things that are no consoles
    local plugged, shown, asks = { false, false, true }, 0, 0
    local function socket(i) return { IsSocketConnectedOrHasCable = function() return plugged[i] end } end
    local rocket = At({ VoyageModuleSocketView0 = socket(1), VoyageModuleSocketView1 = socket(2), VoyageModuleSocketView2 = socket(3) })
    local console = At({ RocketRef = rocket, UpdateConnectionsTexts = function() shown = shown + 1 end })
    local function game() local w = Text(plugged[1] and "verbunden" or "getrennt") console.FuelLineArray = { { Value = w }, { Value = w }, { Value = w } } end
    local function now() return console.FuelLineArray[1].Value:ToString() .. " " .. console.FuelLineArray[2].Value:ToString() .. " " .. console.FuelLineArray[3].Value:ToString() end
    function console.UpdateConnections() asks = asks + 1 game() hooks[14].f(P(console)) end
    game() hooks[14].f(P(console)) check(now() == "getrennt getrennt verbunden" and shown == 1, "only the third line is connected")
    plugged = { true, false, false } game() hooks[14].f(P(console)) check(now() == "verbunden getrennt getrennt" and shown == 2, "only the first line is connected")
    plugged = { true, true, true } game() hooks[14].f(P(console)) check(now() == "verbunden verbunden verbunden" and shown == 2, "all alike: left alone")
    console.FuelLineArray = { { Value = Text("x") } } plugged = { true, false, false } hooks[14].f(P(console)) check(shown == 2, "another number of lines: untouched")
    hooks[14].f(P(At({ RocketRef = gone, FuelLineArray = {} }))) check(shown == 2 and not list[50].told, "no rocket, nothing done")
    FindAllOf = function(class) return class == "BP_Rocket_Screen_World_C" and { gone, At({ RocketRef = gone }), console } or nil end
    plugged = { false, false, false } pass() check(asks == 1, "looked at on the first pass") pass() check(asks == 1, "nothing changed: not asked again")
    plugged = { false, true, false } pass() check(asks == 2 and now() == "getrennt verbunden getrennt", "a cable was plugged in")
    plugged = { false, false, false } pass() check(asks == 3 and now() == "getrennt getrennt getrennt", "and pulled out")
    FindAllOf = before
end

-- The photo drone: the rest of what the options make of it is added, and only in flight.
do
    local function P(v) return { get = function() return v end } end
    check(hooks[15].path == list[51].path and hooks[16].path == list[52].path, "listens to the drone")
    local f, gone = { X = 1, Y = 1 }, { IsValid = function() return false end }
    objects["/Script/Voyage.Default__VoyageMiscBlueprintFunctionLibrary"] = { IsValid = function() return true end, CalculateCameraMovementValue = function(_, _, v) return { X = v.X * f.X, Y = v.Y * f.Y } end }
    local up, side, pilot = 0, 0, At({})
    local d = At({ IsActive = true, IsSnapped = false, GetController = function() return pilot end, AddControllerPitchInput = function(_, v) up = up + v end, AddControllerYawInput = function(_, v) side = side + v end })
    local function move(v) up, side = v, v hooks[15].f(P(d), P(v)) hooks[16].f(P(d), P(v)) return up, side end
    local a, b = move(2.0) check(a == 2 and b == 2, "options untouched: nothing added")
    f = { X = 1, Y = -1 } a, b = move(2.0) check(a == -2 and b == 2, "Invert Y") f = { X = -1, Y = 1 } a, b = move(2.0) check(a == 2 and b == -2, "Invert X")
    f = { X = 0.5, Y = 0.5 } a, b = move(-4.0) check(a == -2 and b == -2, "half speed")
    d.IsSnapped = true a, b = move(4.0) check(a == 4 and b == 4, "attached: nothing") d.IsSnapped, d.IsActive = false, false a = move(4.0) check(a == 4, "not in flight: nothing")
    d.IsActive, pilot = true, gone a = move(4.0) check(a == 4 and not list[51].told, "no pilot: nothing")
end

-- First Roots: a frame or growing bed that stands counts, nothing else does.
do
    local before, clock, t = FindAllOf, os.clock, 9000
    local function P(v) return { get = function() return v end } end
    os.clock = function() return t end
    check(hooks[17].path == list[53].path, "listens to the building task")
    local function item(name) return At({ GetFName = function() return { ToString = function() return name end } end }) end
    local function ask(name, done, needs) t = t + 2 return hooks[17].f(P(At({ Item = name and item(name) or { IsValid = function() return false end }, FinishCount = done or 0, NeedsFinishCount = needs or 1 }))) end
    local world = {}
    local function B(name) return At({ GetFullName = function() return name end }) end
    FindAllOf = function(class) return world[class] end
    local FRAME, BED = "DA_Building_Eden_Frame_Small", "DA_Building_Eden_Tile_Floor_8x8_Beam_Pillar_Farm"
    check(ask(FRAME) == nil and ask(BED) == nil, "nothing stands")
    world = { BP_Eden_Frame_Small_C = { { IsValid = function() return false end }, B("X /Game/Y.Default__BP_Eden_Frame_Small_C") } } check(ask(FRAME) == nil, "the blueprint's own default is no building")
    world = { BP_Eden_Frame_Small_C = { B("X /World.Frame_1") } }
    check(ask(FRAME).bSuccess == true and ask(BED) == nil, "the frame counts for the frame only")
    check(ask("DA_Module_Battery") == nil and ask(nil) == nil and ask(FRAME, 1) == nil and ask(FRAME, 0, 2) == nil, "another item, none, done, or more than one wanted: the game's own answer")
    world = { BP_Eden_Tile_Unloaded_8x8_Farm_D_C = { B("X /World.Bed_1") } } check(ask(BED).bSuccess == true and ask(FRAME) == nil, "a bed far away counts")
    world = { BP_Eden_Frame_Small_Unloaded_C = { B("X /World.Frame_2") } } check(ask(FRAME).bSuccess == true and ask(BED) == nil, "a frame far away counts")
    FindAllOf, os.clock = before, clock
    check(not list[53].told, "no errors")
end

-- The grinder's work meter: a rest too small to be worked off is taken away, on every pass and when the lid moves.
do
    local before, grinders = FindAllOf, {}
    FindAllOf = function(class) if class == "BP_Module_Dumpster_C" then return grinders end end
    local function G(work, name, host)
        local m = At({ GetResourceAmount = function(s, k) return k == 8 and s.work or 5 end, ClearResource = function(s, k) s.cleared = (s.cleared or "") .. k s.work = 0 end, work = work })
        return At({ ModuleComponent = m, GetFullName = function() return name or "X /World.Grinder_1" end, HasAuthority = function() return host ~= false end })
    end
    check(hooks[18].path == list[54].path, "listens to the grinder's lid")
    local stuck, busy, idle, guest, own = G(8.674e-19), G(0.0035), G(0), G(1e-16, nil, false), G(1e-16, "X /Game/Y.Default__BP_Module_Dumpster_C")
    local edge, over, gone = G(1e-10), G(1.1e-10), { IsValid = function() return false end }
    grinders = { gone, stuck, busy, idle, guest, own, edge, over } pass()
    check(stuck.ModuleComponent.cleared == "8" and edge.ModuleComponent.cleared == "8", "the rest is taken away, and only the meter")
    for _, g in ipairs({ busy, idle, guest, own, over }) do check(not g.ModuleComponent.cleared, "others are left alone") end
    local late = G(2e-15) hooks[18].f({ get = function() return late end }) check(late.ModuleComponent.cleared == "8", "when the lid moves too")
    FindAllOf = before check(not list[54].told, "no errors")
end

-- True Choices: a launched human with the gold memory counts whatever the profession, for the one whose quest it is.
do
    local clock, t = os.clock, 20000
    local function P(v) return { get = function() return v end } end
    local function N(name) return At({ GetFName = function() return Text(name) end }) end
    os.clock = function() return t end
    check(hooks[19].path == list[55].path, "listens to the comparison")
    local GOLD, none = "DA_Human_Property_StarChild", { IsValid = function() return false end }
    local function each(list) return { ForEach = function(_, f) for i, v in ipairs(list) do f(P(i), P(v)) end end } end
    local function human(kind, id, ...) local have = { ... } return { Type = kind, UniqueID = Text(id), Properties = { ForEach = function(_, f) for i = 1, #have, 2 do f(P(have[i] and N(have[i]) or none), P(have[i + 1])) end end } } end
    local function owner(...) local l = { ... } return At({ PlayerState = At({ PlayerGameProgress = { HumanGrow = each(l) } }) }) end
    local function counter(class, trait) return At({ GetClass = function() return N(class) end, TraitType = trait and N(trait) or none }) end
    local COUNT, STAR = "BP_QuestLogic_CountHumansInSpaceWithTrait_C", "DA_Profession_StarChild"
    local function ask(who, a) t = t + 2 return hooks[19].f(P(At({ ComparisonValueA = a or counter(COUNT, STAR) })), P(At({ GetQuestOwner = function() return who end }))) end
    local gold = human(3, "A", "DA_Human_Property_Health", 0.5, GOLD, 1.0)
    check(ask(owner(gold)).bSuccess == true and ask(owner(human(3, "B", "DA_Human_Property_Health", 1.0), gold)).bSuccess == true, "launched with the gold memory, alone or after another")
    for _, h in ipairs({ human(1, "A", GOLD, 1.0), human(0, "A", GOLD, 1.0), human(3, "", GOLD, 1.0), human(3, "A", GOLD, 0.0), human(3, "A", "DA_Human_Property_Health", 1.0), human(3, "A", false, 1.0) }) do check(ask(owner(h)) == nil, "not launched, no name, or without the gold memory") end
    check(ask(owner()) == nil and ask(none) == nil and ask(At({ PlayerState = none })) == nil, "nobody, or no owner")
    check(ask(owner(gold), none) == nil and ask(owner(gold), counter("BP_QuestLogic_Literal_C", STAR)) == nil and ask(owner(gold), counter(COUNT, "DA_Profession_Professor")) == nil and ask(owner(gold), counter(COUNT)) == nil, "other comparisons are left alone")
    os.clock = clock check(not list[55].told, "no errors")
end

-- A yes or no: the ship's paint is no cargo.
do
    local config = objects[list[56].path].ConfigData
    config.bAllowOwnerInventoryUsage = true
    pass() check(config.bAllowOwnerInventoryUsage == false, "yes becomes no, not a number")
    check(pass().fine == 56 and config.bAllowOwnerInventoryUsage == false, "no stays no")
    -- Looked at more often than the rest, and alone.
    local told = {}
    local function soon() apply.soon(list, function(t) told[#told + 1] = t end) end
    config.bAllowOwnerInventoryUsage = true
    local one, seen = apply.one, {} apply.one = function(id, ...) seen[#seen + 1] = id return one(id, ...) end
    soon() check(config.bAllowOwnerInventoryUsage == false and #told == 1 and told[1]:find("paint", 1, true), "done soon, and said")
    soon() check(#told == 1, "said once")
    local pattern = objects[list[56].path] objects[list[56].path] = nil soon() check(#told == 1, "not loaded: nothing") objects[list[56].path] = pattern
    apply.one = one check(#seen == 3 and seen[1] == 56 and seen[3] == 56, "no other fix is looked at that often")
end

-- The second copy of the ship's paint is kept like the first.
do
    local function TMap(t)
        local m = setmetatable({ t = t }, { __len = function(s) local n = 0 for _ in pairs(s.t) do n = n + 1 end return n end })
        m.Contains = function(s, k) return s.t[k] ~= nil end
        m.Find = function(s, k) return s.t[k] end
        m.ForEach = function(s, f) for k, v in pairs(s.t) do f({ get = function() return k end }, { get = function() return v end }) end end
        return m
    end
    local function paint(name, count) return { AssetName = Text(name), Data = { ItemCount = count or 1 } } end
    local wrote
    local function ship(items, copy, flag, name, host) -- only what is written to Items counts
        local module = At(setmetatable({ ConfigData = { bAllowOwnerInventoryUsage = flag or false } }, { __index = function(_, k) if k == "Items" then return copy end end, __newindex = function(o, k, v) if k ~= "Items" then rawset(o, k, v) return end wrote = wrote + 1 copy = v end }))
        return At({ GetFullName = function() return name or "BP_Boat_Barge_C 868" end, HasAuthority = function() return host ~= false end, VoyageModule = module, VoyagePaintInventory = At({ Items = TMap(items) }) }), function() return copy end
    end
    local find_all, ships = FindAllOf, nil
    FindAllOf = function(class) if class == "BP_Boat_Barge_C" then return ships end return find_all(class) end
    local function run(...) wrote = 0 local s, copy = ship(...) ships = { s } pass() check(#said == 0, "no errors: " .. tostring(said[1])) return wrote, copy() end
    local red, blue = paint("Red"), paint("Blue")
    local n1, c = run({ [0] = red, [2] = blue }, TMap({}))
    check(n1 == 1 and c.t[0] == red and c.t[2] == blue, "new paint is copied")
    check(run({ [0] = red }, TMap({ [0] = paint("Red") })) == 0, "the same: left alone")
    check(run({ [0] = red }, TMap({ [0] = paint("Blue") })) == 1, "another paint")
    check(run({ [0] = red }, TMap({ [1] = paint("Red") })) == 1, "another slot")
    check(run({ [0] = red }, TMap({ [0] = paint("Red", 2) })) == 1, "another count")
    check(run({}, TMap({ [0] = red })) == 1, "paint taken off")
    check(run({}, TMap({})) == 0, "no paint at all")
    check(run({ [0] = red }, TMap({}), true) == 0, "the game keeps this one itself")
    check(run({ [0] = red }, TMap({}), false, "BP_Boat_Barge_C Default__x") == 0, "not the class itself")
    check(run({ [0] = red }, TMap({}), false, nil, false) == 0, "not for a guest")
    ships = { { IsValid = function() return false end } } pass() check(#said == 0, "a ship that is gone")
    ships = { At({ GetFullName = function() error("boom") end }) } pass() check(#said == 1 and said[1]:find("paint", 1, true), "an error is told") pass() check(#said == 0, "once")
    list[56].told = nil ships = nil FindAllOf = find_all
end

-- A right asset that is not to be had: that one fails, told once, the value is untouched.
place(list[1], Obj(wrong[1])) objects[list[1].right] = nil loadable[list[1].right] = nil
n = pass()
check(n.failed == 1 and #said == 1 and get[1]().path == wrong[1], "missing asset: failed, untouched")
n = pass()
check(n.failed == 1 and #said == 0, "told only once")
-- The game changed shape: an error in one fix does not stop the others.
objects[list[16].path] = Obj(list[16].path) place(list[6], Obj(wrong[6]))
n = pass()
check(n.failed == 2 and n.fixed == 1, "a changed layout fails alone")

-- Texts: another language, a corrected table, a mod's own words, a missing entry.
objects[list[16].path] = nil objects[list[1].path] = nil
local x = list[17]
texts[x.wrong], texts[x.right] = "Gas auf Deutsch", "Daten auf Deutsch"
local shown = place(x, Text("Gas auf Deutsch"))
check(pass().fixed == 1 and shown():ToString() == "Daten auf Deutsch", "works in another language")
place(x, Text("my own words")) n = pass() check(n.fixed == 0 and n.failed == 0 and shown():ToString() == "my own words", "another text stays")
texts[x.wrong] = texts[x.right] place(x, Text(texts[x.right])) check(pass().fixed == 0, "both entries the same: nothing to do")
texts[x.wrong], texts[x.right] = "gas", nil place(x, Text("gas")) n = pass()
check(n.failed == 1 and shown():ToString() == "gas", "the right entry is missing: failed, untouched")
place(x, Text("<MISSING STRING TABLE ENTRY>")) check(pass().fixed == 0, "a missing text is not taken for the wrong one")

-- Plain words: a translation and another mod's words stay, a phrase at either end works.
for _, id in ipairs({ 18, 19, 25 }) do
    for _, other in ipairs({ "Eine Übersetzung", "", "x" .. list[id].right }) do
        local g = place(list[id], Text(other)) n = pass()
        check(n.fixed == 0 and g():ToString() == other, "other words stay " .. id)
    end
end
local pg = place(list[25], Text(list[25].wrong)) check(pass().fixed == 1 and pg():ToString() == list[25].right, "phrase is the whole text")
place(list[25], Text(list[25].wrong:sub(1, -2))) check(pass().fixed == 0, "a cut-off phrase stays")
place(list[19], Text("My Blueprint")) check(pass().fixed == 0, "only the exact name")
check(LcpFix(18, 1.0) == -1 and LcpFix(17, 1.0) == -1 and LcpFixRef(17, x.wrong) == 1 and LcpFixRef(17, x.right) == 0 and LcpFix(1, 1.0) == -1 and LcpFixRef(16, "x") == -1 and LcpFix("x", 1.0) == nil and LcpFixRef(1, nil) == nil and LcpFix(-1, 1.0) == nil, "wrong input")
check(LcpFixRef(1, ("x"):rep(100000)) == 0, "a very long path")
check(LcpSelfTest() and LcpFix(16, 0.0) == 1, "fault in Blood comes back as an error")
print(checks .. " checks ok")
