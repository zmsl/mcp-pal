-- Game reads. Every client value that can be secret is checked before use; nil means "not known".
local _, ns = ...
local Items = {}
ns.Items = Items

local BATTERY = 274048

local function plain(v)
    if v == nil or issecretvalue(v) then return nil end
    return v
end

function Items.MainHand() return plain(GetInventoryItemID("player", 16)) end
function Items.OffHand() return plain(GetInventoryItemID("player", 17)) end

local function chargesFromTooltip(data)
    data = plain(data)
    if not data or type(data.lines) ~= "table" then return nil end
    local texts = {}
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

function Items.Refresh()
    local st, id = ns.state, ns.db.swapItem
    local raw = GetInventoryItemID("player", 16)
    local main = plain(raw)
    st.boss = Items.BossFight()
    if raw ~= nil and main == nil then -- secret read: leave onSwapIn, use flags and back alone; charges unknown
        st.charges = nil
        return
    end
    local on = main == id
    if on and not st.onSwapIn then
        st.usedSinceEquip, st.usedAt = false, nil
    end
    st.onSwapIn = on
    st.charges = Items.ReadCharges(id)
    if main and not on and not InCombatLockdown() then
        st.back = { main = main, off = Items.OffHand() }
    end
end
