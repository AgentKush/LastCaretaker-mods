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
function FindAllOf(class) asked = class return there end
local function At(o) address = address + 1 local a = address o.GetAddress = function() return a end o.IsValid = o.IsValid or function() return true end return o end

local list = apply.list()
check(#list == 39, "39 fixes")
for id, f in ipairs(list) do check(f.title and f.path:find("^/Game/") and #f.steps > 0 and f.kind >= 1 and f.kind <= 8, "fix " .. id .. " is complete") end
check(LcpInfo(40, 0) == nil and LcpInfo(0, 0) == nil and LcpInfo(40, 4) == 0 and LcpInfo(1, 6) == nil, "no fix 40 or 0")
local s = apply.parse("Stages[3].ResourceProduction{11}")
check(#s == 4 and s[1] == "Stages" and s[2] == 4 and s[3] == "ResourceProduction" and s[4].key == 11, "field path")
check(not pcall(apply.parse, "A..B"), "bad field path")

local said = {}
local function pass() said = {} return apply.pass(list, function(t) said[#said + 1] = t end) end
local n = pass()
check(n.absent == 39 and #said == 0 and #loaded == 0, "nothing in memory: nothing done")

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
check(n.fixed == 39 and n.failed == 0, "all fixed on the shipped values: " .. n.fixed)
for id, f in ipairs(list) do
    local v = get[id]()
    if f.kind == 4 then check(v:ToString() == texts[f.right] and v:ToString() ~= texts[f.wrong], "right text " .. id) end
    if f.kind == 5 then check(v:ToString() == f.right, "right words " .. id) end
    if f.kind == 6 then local a, b = wrong[id]:find(f.wrong, 1, true) check(v:ToString() == wrong[id]:sub(1, a - 1) .. f.right .. wrong[id]:sub(b + 1) and not v:ToString():find(f.wrong, 1, true), "right phrase " .. id) end
    if f.kind == 1 then check((v and v.path or "") == f.right, "right reference " .. id) end
end
check(get[13]() == 0.05 and get[14]() == 25.0 and get[15]() == 25.0 and get[16]() == 1000000.0 and get[27]() == 1.0, "right numbers")
n = pass()
check(n.fine == 39 and #said == 0, "a second pass changes nothing")

-- Somebody else's values stay.
place(list[5], Obj("/Game/Other.Other")) place(list[16], 0.5) place(list[13], 0.01)
n = pass()
check(n.fine == 39 and get[5]().path == "/Game/Other.Other" and get[16]() == 0.5 and get[13]() == 0.01, "others' changes stay")
place(list[7], null)
check(pass().fine == 39, "already empty stays empty")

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
    check(#hooks == 7 and hooks[1].path == f.path, "listens once")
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
    objects[f.path] = At({}) check(pass().fixed == 1 and #hooks == 8 and #said == 2, "a blueprint loaded anew; one broken enhancer is told of")
    check(asked == "BP_Module_Enhancer_Base_C" and early.CurrentFabricationItem.Item == made, "one attached before it listened is told too")
    check(default.CurrentFabricationItem.Item == gone, "one attached to nothing: untouched")
    early.CurrentFabricationItem.Item = gone check(pass().fixed == 0 and #hooks == 8 and early.CurrentFabricationItem.Item == gone, "looked at once only")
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
    FindAllOf = function() return { { IsValid = function() return true end, RewardBoxes = { a } } } end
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
