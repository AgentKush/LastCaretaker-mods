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
check(#list == 34, "34 fixes")
for id, f in ipairs(list) do check(f.title and f.path:find("^/Game/") and #f.steps > 0 and f.kind >= 1 and f.kind <= 8, "fix " .. id .. " is complete") end
check(LcpInfo(35, 0) == nil and LcpInfo(0, 0) == nil and LcpInfo(35, 4) == 0 and LcpInfo(1, 6) == nil, "no fix 35 or 0")
local s = apply.parse("Stages[3].ResourceProduction{11}")
check(#s == 4 and s[1] == "Stages" and s[2] == 4 and s[3] == "ResourceProduction" and s[4].key == 11, "field path")
check(not pcall(apply.parse, "A..B"), "bad field path")

local said = {}
local function pass() said = {} return apply.pass(list, function(t) said[#said + 1] = t end) end
local n = pass()
check(n.absent == 34 and #said == 0 and #loaded == 0, "nothing in memory: nothing done")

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
check(n.fixed == 34 and n.failed == 0, "all fixed on the shipped values: " .. n.fixed)
for id, f in ipairs(list) do
    local v = get[id]()
    if f.kind == 4 then check(v:ToString() == texts[f.right] and v:ToString() ~= texts[f.wrong], "right text " .. id) end
    if f.kind == 5 then check(v:ToString() == f.right, "right words " .. id) end
    if f.kind == 6 then local a, b = wrong[id]:find(f.wrong, 1, true) check(v:ToString() == wrong[id]:sub(1, a - 1) .. f.right .. wrong[id]:sub(b + 1) and not v:ToString():find(f.wrong, 1, true), "right phrase " .. id) end
    if f.kind == 1 then check((v and v.path or "") == f.right, "right reference " .. id) end
end
check(get[13]() == 0.05 and get[14]() == 25.0 and get[15]() == 25.0 and get[16]() == 1000000.0 and get[27]() == 1.0, "right numbers")
n = pass()
check(n.fine == 34 and #said == 0, "a second pass changes nothing")

-- Somebody else's values stay.
place(list[5], Obj("/Game/Other.Other")) place(list[16], 0.5) place(list[13], 0.01)
n = pass()
check(n.fine == 34 and get[5]().path == "/Game/Other.Other" and get[16]() == 0.5 and get[13]() == 0.01, "others' changes stay")
place(list[7], null)
check(pass().fine == 34, "already empty stays empty")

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
    check(#hooks == 2 and hooks[1].path == f.path, "listens once")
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
    objects[f.path] = At({}) check(pass().fixed == 1 and #hooks == 3 and #said == 2, "a blueprint loaded anew; one broken enhancer is told of")
    check(asked == "BP_Module_Enhancer_Base_C" and early.CurrentFabricationItem.Item == made, "one attached before it listened is told too")
    check(default.CurrentFabricationItem.Item == gone, "one attached to nothing: untouched")
    early.CurrentFabricationItem.Item = gone check(pass().fixed == 0 and #hooks == 3 and early.CurrentFabricationItem.Item == gone, "looked at once only")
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
