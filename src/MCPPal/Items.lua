-- Game reads. Every client value that can be secret is checked before use; nil means "not known".
-- [mod] marks lines added or changed for the alert icons, per-icon hiding and use detection (Dec 2026).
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
    if not on then st.warnPending = false end -- [mod] already swapped back: nothing to warn about
    if on ~= st.onSwapIn then st.alertOn = false end -- [mod] any swap clears the swap-back icon
    st.onSwapIn = on
end

-- [mod] A real use of the swap-in: starts the 30 s countdown and arms the swap-back alert.
-- Both the Use button and the charge-drop check below call this, so a use is counted the same way either way.
function Items.MarkUsed()
    local st, now = ns.state, GetTime()
    st.usedAt, st.lastUseAt, st.usedSinceEquip, st.warnPending = now, now, true, true
    st.alertOn = false -- [mod] used again while the alert was up: a fresh buff, so no "swap back" yet
end

-- [mod] True when the equipped swap-in can't be used right now (equip lockout or its own cooldown),
-- so a click on Use did nothing. Reads the game's cooldown when plain, else the 30 s equip lockout
-- (the same 30 s as EQUIP_LOCK in Logic.lua).
function Items.SwapInLocked()
    local st = ns.state
    if not st.onSwapIn then return false end
    local start, dur = GetInventoryItemCooldown("player", 16)
    if not issecretvalue(start) and not issecretvalue(dur) and type(dur) == "number" then
        return dur > 1.5 and start + dur > GetTime() -- 1.5 s or less is the global cooldown
    end
    return st.equipAt ~= nil and GetTime() - st.equipAt < 30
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
        if swap then setOnSwapIn(st, swap:GetAttribute("mcp-on") == true) end
        st.charges = nil
        return
    end
    local main = raw
    local on = main == id
    setOnSwapIn(st, on)
    local before = st.charges -- [mod] charges before this read, to spot a use
    st.charges = Items.ReadCharges(id)
    -- [mod] a charge spent while equipped is a use, even one made outside the Use button (own macro,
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
