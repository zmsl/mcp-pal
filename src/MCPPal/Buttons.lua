-- The three secure buttons. Everything here that changes them runs out of combat.
local _, ns = ...

local Buttons = {}
ns.Buttons = Buttons

-- Body of a restricted-environment OnClick pre-handler (self, button, down): only self:Get/SetAttribute.
-- Acts on the release only, the one event a useOnKeyDown-false button fires on. A /click with no down argument
-- comes as down nil, which the client reads as a press when you cast on key down ("mcp-keydown", set by Sync from
-- the ActionButtonUseKeyDown CVar): the button does nothing then, so the toggle must not move either.
Buttons.SWAP_SNIPPET = [[
if down or (down == nil and self:GetAttribute("mcp-keydown")) then return end
if self:GetAttribute("mcp-on") then
    self:SetAttribute("macrotext", self:GetAttribute("text-back"))
    self:SetAttribute("mcp-on", nil)
else
    self:SetAttribute("macrotext", self:GetAttribute("text-mcp"))
    self:SetAttribute("mcp-on", true)
end
]]

local frames

local function make(name, parent, macro)
    local b = _G[name] or CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "macro")
    if macro then b:SetAttribute("macrotext", macro) end
    return b
end

-- Whether you cast on key down (the ActionButtonUseKeyDown CVar, on by default). Newer clients keep the reader in
-- C_CVar; with neither reader, take the default.
function Buttons.KeyDown()
    local read = (C_CVar and C_CVar.GetCVarBool) or GetCVarBool
    if not read then return true end
    local v = read("ActionButtonUseKeyDown")
    if issecretvalue(v) then return true end
    return v and true or false
end

-- The click the button acts on: the release. down nil (a /click without its down argument) is a release only
-- when you cast on key up; cast on key down, the client takes it for a press and the button does nothing.
function Buttons.IsRelease(down)
    if down == nil then return not Buttons.KeyDown() end
    return not down
end

-- With AnyUp+AnyDown a mouse click runs PostClick twice; only the release counts.
local function hookOnce(b, fn)
    if b.mcpHooked then return end
    b.mcpHooked = true
    b:HookScript("PostClick", function(self, _, down)
        if Buttons.IsRelease(down) then fn(self) end
    end)
end

local function onUse(self)
    if self.mcpLocked then return end -- the click landed during the lockout: nothing was used
    -- Items.CountUse: the same rules as "/mcppal start", so the click counts in combat too
    if ns.Items.CountUse() and ns.Frame and ns.Frame.Refresh then ns.Frame.Refresh() end
end

local function notInBags(id)
    local name = C_Item.GetItemNameByID(id)
    if type(name) ~= "string" or issecretvalue(name) then name = nil end
    return name
end

local function onSwap(self)
    if InCombatLockdown() then return end
    if self:GetAttribute("mcp-on") then -- the snippet just switched to the swap-in
        if not ns.Items.InBags(ns.db.swapItem) then
            ns.Print((notInBags(ns.db.swapItem) or "Swap-in weapon") .. " is not in your bags.")
            Buttons.Sync() -- nothing was equipped: put the toggle back
        end
    elseif self:GetAttribute("text-back") == "" then
        ns.Print("No weapon to swap back to yet: set a Default weapon in /mcppal.")
        Buttons.Sync()
    else -- went back: the weapon must still be in the bags
        local back = ns.state.back.main or ns.db.defaultItem
        if back and not ns.Items.InBags(back) then
            ns.Print((notInBags(back) or "Your weapon") .. " is not in your bags.")
            Buttons.Sync()
        end
    end
end

function Buttons.Create(parent)
    if frames then return frames end
    local swap = make("MCPPalSwap", parent)
    swap:SetAttribute("text-mcp", "")
    swap:SetAttribute("text-back", "")
    swap:SetAttribute("mcp-keydown", Buttons.KeyDown() or nil)
    local header = CreateFrame("Frame", nil, nil, "SecureHandlerBaseTemplate")
    SecureHandlerWrapScript(swap, "OnClick", header, Buttons.SWAP_SNIPPET)
    local use = make("MCPPalUse", parent, "/use 16")
    -- before the macro runs: note whether the weapon could be used at all (read by onUse)
    use:HookScript("PreClick", function(self, _, down)
        if Buttons.IsRelease(down) then self.mcpLocked = ns.Items.SwapInLocked() end
    end)
    hookOnce(use, onUse)
    hookOnce(swap, onSwap)
    frames = { use = use, swap = swap, battery = make("MCPPalBattery", parent, "/use item:274048") }
    return frames
end

local function doSync()
    if not frames then return end
    local back, swap = ns.state.back, frames.swap
    swap:SetAttribute("text-mcp", ns.Logic.equipMacro(ns.db.swapItem))
    swap:SetAttribute("text-back", ns.Logic.backMacro(back.main or ns.db.defaultItem, back.main and back.off) or "")
    swap:SetAttribute("mcp-on", ns.state.onSwapIn or nil)
    swap:SetAttribute("mcp-keydown", Buttons.KeyDown() or nil) -- the snippet reads it
end

function Buttons.Sync() ns.RunOutOfCombat("sync", doSync) end
