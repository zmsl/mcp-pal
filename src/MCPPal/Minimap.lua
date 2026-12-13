-- [mod] This whole file is new (Dec 2026): the minimap button.
-- Left-click: open/close the MCP Pal options. Right-click: lock/unlock the frames (to drag the alert icons).
-- Drag: move the button around the minimap edge. Hand-rolled (no LibDBIcon), so there are no libraries to ship.
local _, ns = ...
local MinimapButton = {}
ns.MinimapButton = MinimapButton

local PUMMELER = 9449 -- the button always shows the Manual Crowd Pummeler's icon
local FALLBACK_ICON = 134400
local btn

-- angle in degrees around the minimap centre -> button position on the edge
local function place()
    local a = math.rad(ns.db.minimapAngle)
    local r = Minimap:GetWidth() / 2 + 5 -- just outside the round map, like Blizzard's own buttons
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

-- while dragging: the angle from the minimap centre to the cursor
local function follow()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local atan2 = math.atan2 or math.atan -- WoW's Lua has atan2; plain Lua 5.3+ folds it into atan
    ns.db.minimapAngle = math.deg(atan2(cy / scale - my, cx / scale - mx)) % 360
    place()
end

-- open the options, or close them if they're already open
local function toggleOptions()
    local panel = SettingsPanel
    if panel and panel:IsShown() then
        HideUIPanel(panel)
    else
        Settings.OpenToCategory(ns.Settings.categoryID)
    end
end

local function create()
    btn = CreateFrame("Button", "MCPPalMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    -- the usual round minimap-button look: dark backing, the icon, the gold ring
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- trim the item icon's own border so it sits in the ring
    icon:SetTexture(ns.Items.Icon(PUMMELER) or FALLBACK_ICON)
    local ring = btn:CreateTexture(nil, "OVERLAY")
    ring:SetSize(53, 53)
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetPoint("TOPLEFT")

    btn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            ns.db.locked = not ns.db.locked
            ns.Frame.ApplyLayout()
            ns.Print(ns.db.locked and "Frames locked." or "Frames unlocked: drag the icons, right-click again to lock.")
        else
            toggleOptions()
        end
    end)
    btn:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", follow) end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("MCP Pal")
        GameTooltip:AddLine("Left-click: options", 1, 1, 1)
        GameTooltip:AddLine("Right-click: " .. (ns.db.locked and "unlock" or "lock") .. " frames", 1, 1, 1)
        GameTooltip:AddLine("Drag: move this button", 0.6, 0.64, 0.7)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- show or hide per the "Minimap button" setting
function MinimapButton.Update()
    if not btn then return end
    btn:SetShown(ns.db.minimap)
    place()
end

ns.On("PLAYER_LOGIN", function()
    create()
    MinimapButton.Update()
end)
