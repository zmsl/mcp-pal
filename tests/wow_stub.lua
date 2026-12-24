-- Fake game API for the specs. Each spec dofile()s this, then loadfile()s the addon files.
-- A secret raises on any compare or arithmetic, like the client's, so a missing issecretvalue() fails the specs.
SECRET = newproxy(true)
do
    local boom = function() error("attempt to compare or compute on a secret value", 2) end
    local mt = getmetatable(SECRET)
    for _, k in ipairs({ "__eq", "__lt", "__le", "__add", "__sub", "__mul", "__div", "__concat", "__unm", "__len" }) do
        mt[k] = boom
    end
end
StubGame = { inCombat = false, frames = {}, chat = {} }

function issecretvalue(v) return rawequal(v, SECRET) end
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

local function new(kind, name, parent, template)
    return setmetatable({ kind = kind, name = name, parent = parent, template = template,
        events = {}, scripts = {}, attrs = {}, hooks = {}, shown = true }, Frame)
end

function CreateFrame(kind, name, parent, template)
    local f = new(kind, name, parent, template)
    StubGame.frames[#StubGame.frames + 1] = f
    if template == "ActionButtonSpellAlertTemplate" then
        for _, k in ipairs({ "ProcStartFlipbook", "ProcLoopFlipbook", "ProcAltGlow" }) do
            f[k] = new("Texture", nil, f)
        end
        for _, k in ipairs({ "ProcStartAnim", "ProcLoop" }) do
            f[k] = { Play = function(g) g.playing = true end, Stop = function(g) g.playing = false end }
        end
    end
    if name then _G[name] = f end
    return f
end

-- Visual API: records what Frame.lua sets so specs can read it back.
function Frame:CreateTexture() return new("Texture", nil, self) end
function Frame:CreateFontString() return new("FontString", nil, self) end
function Frame:SetTexture(t) self.texture = t end
function Frame:SetTexCoord(...) self.coord = { ... } end
function Frame:SetDesaturated(d) self.desat = d end
function Frame:SetText(t) self.text = t end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:SetShown(v) self.shown = v and true or false end
function Frame:IsShown() return self.shown end
function Frame:SetScale(v) self.scale = v end
function Frame:SetAlpha(v) self.alpha = v end
function Frame:SetPoint(...) self.point = { ... } end
function Frame:GetPoint() return unpack(self.point) end
function Frame.GetFrameLevel() return 1 end
function Frame:StartMoving() self.moving = true end
function Frame:StopMovingOrSizing() self.moving = false end
function Frame:EnableMouse(v) self.mouse = v end
function Frame:RegisterForDrag(...)
    -- the client rejects an explicit nil or any non-string ("Usage: self:RegisterForDrag(buttons)")
    for i = 1, select("#", ...) do
        if type((select(i, ...))) ~= "string" then error("Usage: self:RegisterForDrag(buttons)", 2) end
    end
    self.drag = ...
end
function Frame:GetScript(n) return self.scripts[n] end
function Frame:SetCooldown(start, dur) self.cd = { start, dur } end
function Frame:Clear() self.cd = nil end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:GetWidth() return self.w or 0 end
function Frame:SetFont(_, size) self.fontSize = size end
function Frame:Enable() self.enabled = true end
function Frame:Disable() self.enabled = false end

-- group and instance: specs set StubGame.raid, StubGame.group, StubGame.instance ("none", "party", "raid", "pvp", ...)
function IsInRaid() return StubGame.raid or false end
function IsInGroup() return StubGame.group or StubGame.raid or false end
function IsInInstance() local t = StubGame.instance or "none"; return t ~= "none", t end
for _, n in ipairs({ "SetFrameLevel", "SetAllPoints", "SetMovable", "SetClampedToScreen", "ClearAllPoints",
    "SetJustifyH", "SetTextColor", "SetColorTexture", "SetBackdrop",
    "SetBackdropBorderColor", "SetFrameStrata", "SetHideCountdownNumbers", "SetDrawEdge", "SetDrawBling",
    "SetShadowOffset", "SetShadowColor" }) do
    Frame[n] = function() end
end

UIParent = new("Frame")
Minimap = new("Frame")
function Frame.GetCenter() return 100, 100 end
function Frame.GetEffectiveScale() return 1 end
function Frame:SetHighlightTexture(t) self.highlight = t end
function GetCursorPosition() return StubGame.cursorX or 0, StubGame.cursorY or 0 end
SettingsPanel = new("Frame")
SettingsPanel.shown = false
function HideUIPanel(f) f.shown = false end
GameTooltip = { lines = {} }
function GameTooltip:SetOwner(o) self.owner, self.lines, self.shown = o, {}, false end
function GameTooltip:SetText(t) self.lines[#self.lines + 1] = t end
function GameTooltip:AddLine(t) self.lines[#self.lines + 1] = t end
function GameTooltip:SetInventoryItem(_, slot) self.lines[#self.lines + 1] = "inv:" .. slot end
function GameTooltip:SetItemByID(id) self.lines[#self.lines + 1] = "item:" .. id end
function GameTooltip:Show() self.shown = true end
function GameTooltip:Hide() self.shown = false end

StubGame.tickers, StubGame.errors = {}, {}
C_Timer = { NewTicker = function(interval, fn)
    local t = { interval = interval, fn = fn, cancelled = false }
    function t:Cancel() self.cancelled = true end
    StubGame.tickers[#StubGame.tickers + 1] = t
    return t
end, After = function(delay, fn) StubGame.afters[#StubGame.afters + 1] = { delay = delay, fn = fn } end }
StubGame.afters = {}
function geterrorhandler() return function(e) StubGame.errors[#StubGame.errors + 1] = e end end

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
    if lines == nil or rawequal(lines, SECRET) then return lines end
    local t = { lines = {} }
    for i, text in ipairs(lines) do t.lines[i] = { leftText = text } end
    return t
end

function GetInventoryItemID(_, slot) return StubGame.inv[slot] end
function GetInventoryItemTexture(_, slot) return StubGame.invTexture[slot] end
function GetInventoryItemCooldown(_, slot)
    local c = StubGame.invCd and StubGame.invCd[slot]
    if c then return c[1], c[2], c[3] end
    return 0, 0, 1
end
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

-- Settings panel API (additive). Specs set StubGame.cursor = { "item", id } and read StubGame.openedCategory.
StubGame.cursor, StubGame.registered = nil, {}
function GetCursorInfo() if StubGame.cursor then return unpack(StubGame.cursor) end end
function ClearCursor() StubGame.cursor = nil end
Settings = {
    RegisterCanvasLayoutCategory = function(panel, name)
        return { panel = panel, name = name, GetID = function() return 42 end }
    end,
    RegisterAddOnCategory = function(cat) StubGame.registered[#StubGame.registered + 1] = cat end,
    OpenToCategory = function(id) StubGame.openedCategory = id end,
}
SlashCmdList = {}
function Frame:SetChecked(v) self.checked = v end
function Frame:GetChecked() return self.checked end
function Frame:SetValue(v) self.value = v end
function Frame:GetValue() return self.value end
function Frame:GetText() return self.text or "" end
function Frame:GetStringWidth() return #(self.text or "") * 6 end
function Frame:SetScrollChild(child) self.child = child end
for _, n in ipairs({ "SetNumeric", "SetAutoFocus", "SetMinMaxValues", "SetValueStep", "SetObeyStepOnDrag", "ClearFocus",
    "SetNormalTexture", "SetMaxLetters", "SetWidth", "SetCursor", "SetHeight", "SetBackdropColor" }) do
    Frame[n] = function() end
end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function Frame:SetWordWrap(v) self.wrap = v end
function Frame:SetMultiLine(v) self.multiLine = v end
function Frame:SetFontObject(f) self.fontObject = f end
function Frame:SetCursorPosition(n) self.cursor = n end
function Frame:HighlightText(a, b) self.highlight = { a, b } end

-- CVars: specs set StubGame.cvars[name] = true/false
StubGame.cvars = {}
function GetCVarBool(name) return StubGame.cvars[name] and true or false end

-- Sounds: every play is recorded in StubGame.sounds as { kind, what, channel }.
StubGame.sounds = {}
SOUNDKIT = { RAID_WARNING = 8959, READY_CHECK = 8960 }
function PlaySound(kit, channel) StubGame.sounds[#StubGame.sounds + 1] = { "kit", kit, channel } end
function PlaySoundFile(file, channel) StubGame.sounds[#StubGame.sounds + 1] = { "file", file, channel } end
