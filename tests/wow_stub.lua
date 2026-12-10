-- Fake game API for the specs. Each spec dofile()s this, then loadfile()s the addon files.
SECRET = {}
StubGame = { inCombat = false, frames = {}, chat = {} }

function issecretvalue(v) return v == SECRET end
function InCombatLockdown() return StubGame.inCombat end

local Frame = {}
Frame.__index = Frame
function Frame:RegisterEvent(e) self.events[e] = true end
function Frame:SetScript(name, fn) self.scripts[name] = fn end
-- Test helper: deliver an event to the frame's OnEvent script if it registered for it.
function Frame:Fire(event, ...)
    if self.events[event] and self.scripts.OnEvent then self.scripts.OnEvent(self, event, ...) end
end

function Frame:SetAttribute(k, v) self.attrs[k] = v end
function Frame:GetAttribute(k) return self.attrs[k] end
function Frame:RegisterForClicks(...) self.clicks = { ... } end
function Frame:HookScript(name, fn) self.hooks[name] = fn end

function CreateFrame(kind, name, parent, template)
    local f = setmetatable({ kind = kind, name = name, parent = parent, template = template,
        events = {}, scripts = {}, attrs = {}, hooks = {} }, Frame)
    StubGame.frames[#StubGame.frames + 1] = f
    if name then _G[name] = f end
    return f
end

StubGame.wraps = {}
function SecureHandlerWrapScript(frame, script, header, snippet)
    StubGame.wraps[#StubGame.wraps + 1] = { frame = frame, script = script, header = header, snippet = snippet }
end
function GetTime() return StubGame.now or 0 end

DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) StubGame.chat[#StubGame.chat + 1] = msg end }

-- Item/tooltip/encounter API. Specs set StubGame.inv[slot]=itemID|SECRET, invTooltip[slot]={lines}|SECRET,
-- bags[bag]={[slot]=itemID}, bagTooltip["bag:slot"]={lines}|SECRET, counts[itemID], encounter, itemInfo[itemID]={...}.
StubGame.inv, StubGame.invTooltip, StubGame.invTexture = {}, {}, {}
StubGame.bags, StubGame.bagTooltip, StubGame.counts, StubGame.itemInfo = {}, {}, {}, {}
StubGame.encounter = false
StubGame.itemNames = {}

local function tip(lines)
    if lines == SECRET or lines == nil then return lines end
    local t = { lines = {} }
    for i, text in ipairs(lines) do t.lines[i] = { leftText = text } end
    return t
end

function GetInventoryItemID(_, slot) return StubGame.inv[slot] end
function GetInventoryItemTexture(_, slot) return StubGame.invTexture[slot] end
C_TooltipInfo = {
    GetInventoryItem = function(_, slot) return tip(StubGame.invTooltip[slot]) end,
    GetBagItem = function(bag, slot) return tip(StubGame.bagTooltip[bag .. ":" .. slot]) end,
}
C_Container = {
    GetContainerNumSlots = function(bag)
        local n = 0
        for s in pairs(StubGame.bags[bag] or {}) do n = math.max(n, s) end
        return n
    end,
    GetContainerItemID = function(bag, slot) return (StubGame.bags[bag] or {})[slot] end,
}
C_Item = {
    GetItemCount = function(id) return StubGame.counts[id] or 0 end,
    GetItemNameByID = function(id) return StubGame.itemNames[id] end,
    GetItemInfoInstant = function(id)
        local i = StubGame.itemInfo[id]
        if i then return id, nil, nil, nil, i.icon, i.classID, i.subClassID end
    end,
}
C_InstanceEncounter = { IsEncounterInProgress = function() return StubGame.encounter end }
