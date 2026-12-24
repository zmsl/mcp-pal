-- Game reads. Every client value that can be secret is checked before use; nil means "not known".
local _, ns = ...
local Items = {}
ns.Items = Items

local BATTERY = 274048

local function plain(v)
    if issecretvalue(v) or v == nil then return nil end
    return v
end

function Items.MainHand() return plain(GetInventoryItemID("player", 16)) end
function Items.OffHand() return plain(GetInventoryItemID("player", 17)) end

local chargeTexts = {} -- reused: Refresh runs on every equipment/bag event

local function chargesFromTooltip(data)
    data = plain(data)
    if not data or type(data.lines) ~= "table" then return nil end
    local texts = wipe(chargeTexts)
    for _, line in ipairs(data.lines) do
        local t = plain(line.leftText)
        if type(t) == "string" then texts[#texts + 1] = t end
    end
    return ns.Logic.parseCharges(texts)
end

function Items.ReadCharges(itemID)
    if Items.MainHand() == itemID then
        return chargesFromTooltip(C_TooltipInfo.GetInventoryItem("player", 16))
    end
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            if plain(C_Container.GetContainerItemID(bag, slot)) == itemID then
                return chargesFromTooltip(C_TooltipInfo.GetBagItem(bag, slot))
            end
        end
    end
    return nil
end

local function count(itemID)
    return plain(C_Item.GetItemCount(itemID)) or 0
end

function Items.InBags(itemID) return count(itemID) > 0 end
function Items.BatteryCount() return count(BATTERY) end
function Items.BossFight() return plain(C_InstanceEncounter.IsEncounterInProgress()) end

function Items.Shape(itemID)
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
    return ns.Logic.weaponShape(itemID, classID, subClassID)
end

function Items.Icon(itemID)
    local _, _, _, _, icon = C_Item.GetItemInfoInstant(itemID)
    return icon
end

function Items.MainHandTexture() return plain(GetInventoryItemTexture("player", 16)) end

-- True when the main-hand ID or texture read came back secret (so "nothing equipped" would be a guess).
function Items.MainHandUnreadable()
    return issecretvalue(GetInventoryItemID("player", 16)) or issecretvalue(GetInventoryItemTexture("player", 16))
end

-- Equipping the swap-in resets the "used since equip" bookkeeping.
local function setOnSwapIn(st, on)
    if on and not st.onSwapIn then st.usedSinceEquip, st.usedAt, st.equipAt = false, nil, GetTime() end
    st.onSwapIn = on
end

-- A real use of the swap-in starts the 30 s countdown. The Use button and the charge-drop check in Refresh both
-- count a use through here.
function Items.MarkUsed()
    local st, now = ns.state, GetTime()
    st.usedAt, st.lastUseAt, st.usedSinceEquip = now, now, true
end

-- Right after a /use of the main hand: true when the swap-in's own cooldown just started a use cooldown (it fired),
-- false when the cooldown says it didn't (one already running, or a fresh 30 s equip lockout: the press equipped it),
-- nil when it can't say (a secret read, or the client hasn't started a cooldown yet).
function Items.JustUsed()
    local start, dur = GetInventoryItemCooldown("player", 16)
    if issecretvalue(start) or issecretvalue(dur) or type(dur) ~= "number" or dur <= 1.5 then return nil end
    if GetTime() - start > 1 or dur < 60 then return false end
    return true
end

-- A use of the main hand just happened (the Use button, or "/mcppal start" after your own /use): count it when it was
-- the swap-in and it fired. True when it started the countdown. With the main hand read secret (combat), the swap-in
-- is taken as equipped (state.assumeOn) until a plain read or a swap, unless its cooldown says the use did nothing.
function Items.CountUse()
    local st = ns.state
    local raw = GetInventoryItemID("player", 16)
    if issecretvalue(raw) then
        if Items.JustUsed() == false then return false end
        if not st.onSwapIn then setOnSwapIn(st, true) end
        st.assumeOn = true
    else
        if not st.onSwapIn and raw == ns.db.swapItem then Items.Refresh() end -- the equip event may be late
        if not ns.Logic.startsCountdown(st.onSwapIn, st.charges) then return false end
        if Items.JustUsed() == false then return false end
    end
    local before = { st.usedAt, st.lastUseAt, st.usedSinceEquip }
    Items.MarkUsed()
    -- the client may not show the cooldown yet at the press: look again shortly, and take the use back if the
    -- swap-in plainly didn't start its use cooldown (the /use did nothing), so no countdown, chime or alert follows
    local usedAt = st.usedAt
    C_Timer.After(Items.VERIFY_AFTER, function()
        if st.usedAt ~= usedAt or Items.UseConfirmed(usedAt) ~= false then return end
        st.usedAt, st.lastUseAt, st.usedSinceEquip = before[1], before[2], before[3]
        if ns.Frame and ns.Frame.Refresh then ns.Frame.Refresh() end
    end)
    return true
end

Items.VERIFY_AFTER = 0.6 -- seconds after a counted use to check the game started the swap-in's cooldown

-- A while after a use counted at usedAt: true when the swap-in's use cooldown started then, false when the read
-- plainly shows it didn't (no cooldown, or only the equip lockout or an older one), nil when the read is secret.
function Items.UseConfirmed(usedAt)
    local start, dur = GetInventoryItemCooldown("player", 16)
    if issecretvalue(start) or issecretvalue(dur) or type(dur) ~= "number" then return nil end
    return dur >= 60 and math.abs(start - usedAt) <= 1.5
end

-- True while the equipped swap-in cannot be used (equip lockout or its 3 min cooldown): a Use click did nothing.
function Items.SwapInLocked()
    if not ns.state.onSwapIn then return false end
    local start, dur = Items.UseCooldown()
    return start ~= nil and start + dur > GetTime()
end

-- The Use icon's swipe: the game's cooldown for the equipped swap-in when that read is plain, else the model.
function Items.UseCooldown()
    local st = ns.state
    if st.onSwapIn then
        local start, dur = GetInventoryItemCooldown("player", 16)
        if not issecretvalue(start) and not issecretvalue(dur) and type(dur) == "number" then
            if dur > 1.5 then return start, dur end -- 1.5 s or less is the global cooldown
            return nil
        end
    end
    return ns.Logic.useCooldown(st.onSwapIn, st.equipAt, st.lastUseAt, GetTime())
end

function Items.Refresh()
    local st, id = ns.state, ns.db.swapItem
    local raw = GetInventoryItemID("player", 16)
    st.boss = Items.BossFight()
    if issecretvalue(raw) then -- Ruling J: follow the Swap button's own last toggle; charges unknown; back kept
        local swap = _G.MCPPalSwap
        -- or a use counted on a secret read, which took the swap-in as equipped (state.assumeOn)
        if swap then setOnSwapIn(st, st.assumeOn or swap:GetAttribute("mcp-on") == true) end
        st.charges = nil
        return
    end
    local main = raw
    local on = main == id
    st.assumeOn = false -- a plain read: no need to assume
    setOnSwapIn(st, on)
    local before = st.charges -- charges before this read, to spot a use
    st.charges = Items.ReadCharges(id)
    -- a charge spent while equipped is a use, even one made outside the Use button (own macro,
    -- keybind); skip it when the Use button already counted this one in the last 2 s
    if on and before and st.charges and st.charges < before
        and not (st.usedAt and GetTime() - st.usedAt < 2) then
        Items.MarkUsed()
    end
    if main and not on and not InCombatLockdown() then
        local back = st.back
        back.main, back.off = main, Items.OffHand()
    end
end
