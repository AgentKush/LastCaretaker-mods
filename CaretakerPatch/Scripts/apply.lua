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
    if type(h[last]) == "boolean" then return h[last] and 1.0 or 0.0 end
    return h[last]
end

local function write(kind, object, steps, value, fix)
    local h, last = holder(object, steps)
    if kind == 7 then h[last]:Add(key_of(fix), value) elseif kind == 3 then h:Add(last.key, value) elseif type(h[last]) == "boolean" then h[last] = value ~= 0 else h[last] = value end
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
            known[address] = { placed = r.bPlaced, open = r.bPlaced and r.LastState ~= INACTIVE, link = r.LinkedAddress:ToString(), at = r.SnapshotUtc }
        end)
        -- The partner may be closed already: freed by an earlier dial that came to nothing.
        local a = known[to]
        local b = a and known[a.link]
        if not b or a.link == to or a.link == me or b.link ~= to or not a.open or not b.placed then return end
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

-- A few items name the committee they are for in a text, and the game looks the committee up by that text. Translated,
-- it names no committee: the reward is held for it for good. The game pays out what is held right after this event.
local COMMITTEES = { HAB_CARE = true, DEEP_SYS = true, FIELD_CONT = true, MEAN_AND_FRONT = true, COG_RES = true,
    CUL_AND_MEM = true, DECK_OPS = true, GOV_AND_LOG = true, POW_AND_SEC = true, TRANS_AND_DIST = true }
local MEANT_FOR = { DA_Item_TreeFruit_Pear = "HAB_CARE", DA_Item_SaussureaLanicep = "MEAN_AND_FRONT",
    DA_ReferenceCore_Nugget = "MEAN_AND_FRONT", DA_ItemLoot_CalibrationRoom_Reward_01 = "FIELD_CONT",
    DA_Item_CaretakerLastState = "DEEP_SYS", DA_Item_KeeperLastState = "DEEP_SYS", DA_Item_WardenLastState = "DEEP_SYS" }
function after.TotalItemsCollected(id, collector, _, early)
    if early then return end -- what is held is looked at when a rocket comes in
    local lost = {}
    for _, player in ipairs(FindAllOf("VoyagePlayerState") or {}) do
        if player:IsValid() then
            player.PlayerGameProgress.CommitteeHeldRewards:ForEach(function(name, rewards)
                if COMMITTEES[name:get():ToString()] then return end
                local items = rewards:get().Items
                items:ForEach(function(item, count)
                    local to = MEANT_FOR[item:get():GetFName():ToString()]
                    if to then lost[#lost + 1] = { items = items, item = item:get(), count = count:get(), to = to } end
                end)
            end)
        end
    end
    if #lost == 0 or LcpFix(id, 0.0) ~= 1 then return end
    -- All are taken out before the first is put back: a new entry can move the others.
    for _, one in ipairs(lost) do one.items:Remove(one.item) end
    local committees = StaticFindObject("/Script/Voyage.Default__VoyageCommitteeLibrary")
    for _, one in ipairs(lost) do committees:HoldCommitteeReward(collector, FName(one.to), nil, one.item, one.count) end
end

-- Quest checks are asked many times a second: each one looks again once a second at most.
local asked = {}
local function lately(logic, look)
    local key, now = logic:GetAddress(), os.clock()
    local last = asked[key]
    if not last or now - last.at >= 1 then last = { at = now, yes = look() } asked[key] = last end
    return last.yes
end

local function player_state()
    for _, controller in ipairs(FindAllOf("VoyagePlayerController") or {}) do
        if controller:IsValid() and controller:IsLocalPlayerController() and controller.PlayerState:IsValid() then return controller.PlayerState, controller end
    end
end

-- The quest goes through the samples it takes for sent ones, and each overwrites the answer of the one before.
-- That list has every sample ever scanned in it, so the time of sending is asked for each.
function after.HasSampleBeenSent(id, logic, _, early)
    if early or logic.HasSampleBeenSent then return end
    local sent = lately(logic, function()
        local player, controller = player_state()
        if not player then return false end
        local kinds, any, samples = {}, false, {}
        logic.SampleType:ForEach(function(_, kind) kinds[kind:get()] = true any = true end)
        local only = not any and logic.SampleDataAsset:IsValid() and logic.SampleDataAsset:GetAddress()
        StaticFindObject("/Script/Voyage.Default__VoyageBlueprintUIFunctionLibrary"):GetSentSamplesAssets(controller, samples)
        for _, sample in pairs(samples) do
            sample = plain(sample)
            if sample:IsValid() and (kinds[sample.SampleType] or sample:GetAddress() == only) then
                local times = {}
                player:GetSampleCollectData(sample, times)
                if (times.SentTimeUtc or 0) ~= 0 then return true end
            end
        end
        return false
    end)
    if sent and LcpFix(id, 0.0) == 1 then return { bSuccess = true } end
end

-- The quest only hears of rockets that come in after it began. What is still held for a committee did come in.
function after.HasCollectedAllItems(id, logic, _, early)
    if early or logic.HasCollectedAllItems then return end
    local came = lately(logic, function()
        local player, held, heard, any = player_state(), {}, {}, false
        if not player then return false end
        player.PlayerGameProgress.CommitteeHeldRewards:ForEach(function(_, rewards)
            rewards:get().Items:ForEach(function(item, count)
                local key = item:get():GetAddress()
                held[key] = (held[key] or 0) + count:get()
            end)
        end)
        -- What the quest heard itself is saved, its answer is not.
        logic.TotalItemsCollected:ForEach(function(item, count) heard[item:get():GetAddress()] = count:get() end)
        local all = true
        logic.RequiredItems:ForEach(function(item, count)
            any = true
            local key = item:get():GetAddress()
            if math.max(held[key] or 0, heard[key] or 0) < count:get() then all = false end
        end)
        return any and all
    end)
    if came and LcpFix(id, 0.0) == 1 then return { bSuccess = true } end
end

-- The launch destroys all that lies in the rocket, and counts afterwards. Only what lies still is there for one more
-- moment and gets counted. This runs right before that: what still moves is put to rest.
function after.IsLaunching(id, rocket, _, early)
    if early or LcpFix(id, 0.0) ~= 1 then return end
    local part, none, inside = StaticFindObject("/Script/Engine.PrimitiveComponent"), FName("None"), {}
    rocket:GetActorsInsideRocket(inside)
    for _, actor in pairs(inside) do
        actor = plain(actor)
        if actor:IsValid() then
            for _, one in pairs(actor:K2_GetComponentsByClass(part)) do
                one = plain(one)
                if one:IsValid() and one:IsSimulatingPhysics(none) and one:IsAnyRigidBodyAwake() then one:PutRigidBodyToSleep(none) end
            end
        end
    end
end

-- The game asks whether 0 is more than 3 and 7, where it means the rain. Its own function adds the tag of light rain
-- and takes the other two off, so it is asked again with the right name in that place.
local raining = false
function after.CurrentWeatherTags(id, scanner, _, early)
    if early or raining or not scanner.UDW:IsValid() then return end
    local weather = scanner.UDW["Local Weather State"]
    local rain = weather.Rain
    if weather.Snow > 0 or rain <= 3 or LcpFix(id, 0.0) ~= 1 then return end
    local light, medium, hard = scanner.WeatherTagRainLight, scanner.WeatherTagRainMedium, scanner.WeatherTagRainHard
    local names = { light.TagName:ToString(), medium.TagName:ToString(), hard.TagName:ToString() }
    local has = {}
    scanner.CurrentWeatherTags.GameplayTags:ForEach(function(_, tag) has[tag:get().TagName:ToString()] = true end)
    raining = true
    local ok, why = pcall(function()
        medium.TagName, hard.TagName = FName("None"), FName("None")
        for i, least in ipairs({ 3, 7 }) do
            if rain > least and not has[names[i + 1]] then
                light.TagName = FName(names[i + 1])
                scanner:GetTagsFromWeather()
            end
        end
    end)
    light.TagName, medium.TagName, hard.TagName = FName(names[1]), FName(names[2]), FName(names[3])
    raining = false
    if not ok then error(why, 0) end
end

-- The boom box saves its volume, and hands it to its player only when the slider is moved. Every song starts half a
-- second after this, so the first sound is right already.
function after.ModTracker(id, box)
    local player = box.ModTracker
    if box.Volume >= 1 or not player:IsValid() or LcpFix(id, 0.0) ~= 1 then return end
    player:SetMasterVolume(box.Volume)
end

-- The rocket console asks the first fuel line for all three, and the rocket never tells it of a change. The list is put
-- right after the console wrote it, and the console is sent to look again when a line was plugged in or pulled out.
local every, seen = {}, {} -- what is looked at again on every pass; the lines of a console as they were last time
local function fuel_lines(console)
    local rocket, on = console.RocketRef, {}
    if not rocket:IsValid() then return end
    for i = 0, 2 do on[i + 1] = rocket["VoyageModuleSocketView" .. i]:IsSocketConnectedOrHasCable() and "Connected" or "Disconnected" end
    return on
end
function after.FuelLineArray(id, console, _, early)
    if early then return end
    local on, lines = fuel_lines(console), console.FuelLineArray
    if not on or #lines ~= 3 or (on[1] == on[2] and on[2] == on[3]) or LcpFix(id, 0.0) ~= 1 then return end
    for i = 2, 3 do
        if on[i] ~= on[1] then lines[i].Value = entry("/Game/LocalizationStringTables/ST_Modules.ST_Modules#" .. on[i]) end
    end
    console:UpdateConnectionsTexts(lines)
end
function every.FuelLineArray()
    for _, console in ipairs(FindAllOf("BP_Rocket_Screen_World_C") or {}) do
        local on = console:IsValid() and fuel_lines(console)
        if on then
            local key, now = console:GetAddress(), table.concat(on, " ")
            if seen[key] ~= now then seen[key] = now console:UpdateConnections() end
        end
    end
end

-- The drone turns by what the mouse or stick says, past the options. The game has added that already: only the rest is.
local function look(id, drone, value, early, axis, turn)
    if early or not value or not drone.IsActive or drone.IsSnapped then return end
    local pilot = drone:GetController()
    if not pilot:IsValid() then return end
    local right = StaticFindObject("/Script/Voyage.Default__VoyageMiscBlueprintFunctionLibrary"):CalculateCameraMovementValue(pilot, { X = axis == "X" and value or 0.0, Y = axis == "Y" and value or 0.0 })[axis]
    if right ~= value and LcpFix(id, 0.0) == 1 then drone[turn](drone, right - value) end
end
function after.OnLookUpChanged(id, drone, value, early) look(id, drone, value, early, "Y", "AddControllerPitchInput") end
function after.OnLookRightChanged(id, drone, value, early) look(id, drone, value, early, "X", "AddControllerYawInput") end

-- The quest counts what a fabricator finishes while it asks, not what stands already. An Eden frame cannot be taken
-- down to build it again. (What is shown while placing is no building: it is made of bare meshes.) Far from the
-- player the game puts a stand-in of another class in a building's place: that counts too.
local BUILT_AS = { DA_Building_Eden_Frame_Small = { "BP_Eden_Frame_Small_C", "BP_Eden_Frame_Small_Unloaded_C" },
    DA_Building_Eden_Tile_Floor_8x8_Beam_Pillar_Farm = { "BP_Eden_Tile_8x8_Farm_D_C", "BP_Eden_Tile_Unloaded_8x8_Farm_D_C" } }
function after.FinishCount(id, logic, _, early)
    if early or logic.NeedsFinishCount ~= 1 or logic.FinishCount >= 1 or not logic.Item:IsValid() then return end
    local classes = BUILT_AS[logic.Item:GetFName():ToString()]
    local stands = classes and lately(logic, function()
        for _, class in ipairs(classes) do
            for _, building in ipairs(FindAllOf(class) or {}) do
                if building:IsValid() and not building:GetFullName():find("Default__", 1, true) then return true end
            end
        end
        return false
    end)
    if stands and LcpFix(id, 0.0) == 1 then return { bSuccess = true } end
end

-- The quest wants a human in space with the Star Child profession. The gold memory it is about can go into a human of
-- another profession, and then there is no second one: that human counts too, once launched.
local DELIVERED = 3
function after.ComparisonValueA(id, logic, quest, early)
    if early or not quest or not quest:IsValid() then return end
    local count = logic.ComparisonValueA
    if not count:IsValid() or count:GetClass():GetFName():ToString() ~= "BP_QuestLogic_CountHumansInSpaceWithTrait_C" then return end
    if not count.TraitType:IsValid() or count.TraitType:GetFName():ToString() ~= "DA_Profession_StarChild" then return end
    local sent = lately(logic, function()
        local owner, yes = quest:GetQuestOwner(), false -- the game's own count asks the player at this PC; in co-op the quest may be another's
        if not owner:IsValid() or not owner.PlayerState:IsValid() then return false end
        owner.PlayerState.PlayerGameProgress.HumanGrow:ForEach(function(_, human)
            human = human:get()
            if yes or human.Type ~= DELIVERED or human.UniqueID:ToString() == "" then return end
            human.Properties:ForEach(function(property, value)
                property = property:get()
                if property:IsValid() and property:GetFName():ToString() == "DA_Human_Property_StarChild" and value:get() > 0 then yes = true end
            end)
        end)
        return yes
    end)
    if sent and LcpFix(id, 0.0) == 1 then return { bSuccess = true } end
end

-- The grinder takes the next item only when its work meter is exactly 0. It works that off in steps of 0.1, which has
-- no exact value: now and then a rest stays that is too small for the game to take away, and it waits for ever.
local WORK, REST = 8, 1e-10 -- the game skips what is less than 1e-9 of a step
function after.GrinderMeter(id, grinder)
    if grinder:GetFullName():find("Default__", 1, true) or not grinder:HasAuthority() or not grinder.ModuleComponent:IsValid() then return end
    local left = grinder.ModuleComponent:GetResourceAmount(WORK)
    if left > 0 and left <= REST and LcpFix(id, 0.0) == 1 then grinder.ModuleComponent:ClearResource(WORK) end
end
function every.GrinderMeter(id)
    for _, grinder in ipairs(FindAllOf("BP_Module_Dumpster_C") or {}) do
        if grinder:IsValid() then after.GrinderMeter(id, grinder) end
    end
end

-- A save holds the ship's paint twice: in the paint slots, and as the cargo of the ship's module. Without this mod the
-- game paints the ship from the second when it loads, and with the fix it no longer writes that one: done here.
local function same(one, other)
    if #one ~= #other then return false end
    local yes = true
    one:ForEach(function(slot, item)
        slot, item = slot:get(), item:get()
        if not yes then return end
        if not other:Contains(slot) then yes = false return end
        local there = plain(other:Find(slot))
        yes = there.AssetName:ToString() == item.AssetName:ToString() and there.Data.ItemCount == item.Data.ItemCount
    end)
    return yes
end

function every.ConfigData()
    for _, ship in ipairs(FindAllOf("BP_Boat_Barge_C") or {}) do
        if ship:IsValid() and not ship:GetFullName():find("Default__", 1, true) and ship:HasAuthority() then
            local module, paint = ship.VoyageModule, ship.VoyagePaintInventory
            if module:IsValid() and paint:IsValid() and not module.ConfigData.bAllowOwnerInventoryUsage and not same(paint.Items, module.Items) then
                module.Items = paint.Items -- UE4SS copies each entry
            end
        end
    end
end

-- Listens to the event once; again when the game has loaded the blueprint anew.
local function listen(id, fix, event, say)
    if fix.heard == event:GetAddress() then
        local again = every[fix.steps[1]]
        if again then again(id) end
        return "fine"
    end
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

local function do_one(id, list, say)
    local fix = list[id]
    local ok, what, why = pcall(M.one, id, list, say)
    if not ok then what, why = "failed", what end
    if what == "fixed" then say("fixed: " .. fix.title)
    elseif what == "failed" and not fix.told then
        fix.told = true
        say("could not fix: " .. fix.title .. " (" .. tostring(why) .. ")")
    end
    return what
end

-- All fixes once. say(text) is told of what was fixed and, once each, of what could not be.
function M.pass(list, say)
    local n = { fixed = 0, fine = 0, absent = 0, failed = 0 }
    for id in ipairs(list) do
        local what = do_one(id, list, say)
        n[what] = n[what] + 1
        local fix = list[id]
        local again = fix.kind ~= 8 and what ~= "absent" and every[fix.steps[1]] -- a kind 8 asks for its own, in listen
        if again then
            local ok, why = pcall(again, id)
            if not ok and not fix.told then
                fix.told = true
                say("could not fix: " .. fix.title .. " (" .. tostring(why) .. ")")
            end
        end
    end
    return n
end

-- A ship looks once, when it is made, at what it holds: its pattern has to be right before that, seconds after it is loaded.
function M.soon(list, say)
    for id, fix in ipairs(list) do
        if fix.path:find(":VoyageModule_GEN_VARIABLE", 1, true) then do_one(id, list, say) end
    end
end

return M
