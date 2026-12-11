-- The container frame: layout, icons, charges, countdown, glow, tooltips, drag.
-- The frame and its three buttons are protected: only ApplyLayout touches them, and only out of combat.
local _, ns = ...
local Frame = {}
ns.Frame = Frame

local FONT = "Fonts\\FRIZQT__.TTF"
local GOLD = { 0.878, 0.706, 0.298 } -- #e0b44c
local FALLBACK_ICON, BATTERY = 134400, 274048
local TICK = 0.2
local P, ticker
local lastCount, lastCd, lastSwipeStart, lastSwipeDur
local borderState = {} -- reused argument for Logic.borders
local MEDIA = "Interface\\AddOns\\MCPPal\\Media\\"
local SLOT = { [true] = MEDIA .. "slot_full", [false] = MEDIA .. "slot_empty" }
local PIP = { [true] = MEDIA .. "pip_full", [false] = MEDIA .. "pip_empty" }
local TAB = { game = MEDIA .. "plain\\tab" } -- the charge tab under the icon, in the icon's own material
for _, style in ipairs({ "plain", "gilded", "engraved", "badge" }) do TAB[style] = MEDIA .. style .. "\\tab" end

-- The glow is the game's own spell alert (ActionButtonSpellAlertTemplate), sized as the game sizes it for a
-- 45 px action button: frame 1.4x the button, birth flipbook 150 px, steady glow 49 px.
local function newBorder(parent, anchor, size)
    local k = size / 45
    local b = CreateFrame("Frame", nil, parent)
    b:SetSize(size * 1.4, size * 1.4)
    b:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    b:SetFrameLevel(anchor:GetFrameLevel() + 2)
    b:EnableMouse(false) -- clicks pass through to the secure button
    local a = CreateFrame("Frame", nil, b, "ActionButtonSpellAlertTemplate")
    a:SetAllPoints()
    a:Show()
    a.ProcStartFlipbook:SetSize(150 * k, 150 * k)
    a.ProcAltGlow:SetSize(49 * k, 49 * k)
    b.alert = a
    b:Hide()
    return b
end

-- Borders are plain frames, so they may change in combat. Animated: the burst, then the 1 s loop; steady: the
-- game's still "reduced highlight" glow.
local function setBorder(b, on, animate)
    local mode = on and (animate and "anim" or "steady") or nil
    if mode == b.mode then return end
    b.mode = mode
    local a = b.alert
    a.ProcStartAnim:Stop()
    a.ProcLoop:Stop()
    if not on then return b:Hide() end
    a.ProcStartFlipbook:SetShown(animate)
    a.ProcLoopFlipbook:SetShown(animate)
    a.ProcAltGlow:SetShown(not animate)
    b:Show()
    if animate then a.ProcStartAnim:Play() end
end

local function text(parent, size, point, rel, x, y)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size, "OUTLINE")
    fs:SetShadowOffset(1, -1) -- a hard shadow under the outline keeps numbers readable on light icons
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetPoint(point, rel, point, x, y)
    return fs
end

local function plainName(id)
    local name = id and C_Item.GetItemNameByID(id)
    if type(name) ~= "string" or issecretvalue(name) then return nil end
    return name
end

local function tooltip(btn, build)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        build()
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function swapTip()
    GameTooltip:SetText("Swap weapon")
    local swapIn = plainName(ns.db.swapItem) or "the swap-in weapon"
    local back = plainName(ns.state.back.main or ns.db.defaultItem)
    if P.swap:GetAttribute("mcp-on") then
        GameTooltip:AddLine("Click: back to " .. (back or "your weapon"), 1, 1, 1)
        GameTooltip:AddLine("Next click: equip " .. swapIn, 1, 1, 1)
    else
        GameTooltip:AddLine("Click: equip " .. swapIn, 1, 1, 1)
        if back then GameTooltip:AddLine("Next click: back to " .. back, 1, 1, 1) end
    end
    GameTooltip:AddLine("Macro: /click MCPPalSwap", 0.6, 0.64, 0.7)
end

local function art(f, layer, sub, w, h, point, rel, relPoint, x, y)
    local t = f:CreateTexture(nil, layer, nil, sub)
    t:SetSize(w, h)
    t:SetPoint(point, rel, relPoint, x, y)
    return t
end

local function place(btn, parent, size, x)
    btn:SetSize(size, size)
    btn:SetPoint("CENTER", parent, "CENTER", x, 0)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetAllPoints()
end

function Frame.Create()
    if P then return P end
    local f = CreateFrame("Frame", "MCPPalFrame", UIParent)
    f:SetSize(160, 96)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    local function dragStart() if not InCombatLockdown() then f:StartMoving() end end
    local function dragStop()
        f:StopMovingOrSizing()
        local point, _, rel, x, y = f:GetPoint()
        ns.db.point = { point, rel, x, y }
    end
    f:SetScript("OnDragStart", dragStart)
    f:SetScript("OnDragStop", dragStop)
    local b = ns.Buttons.Create(f)
    place(b.swap, f, 32, -52)
    place(b.use, f, 56, 0)
    place(b.battery, f, 32, 52)
    P = { frame = f, use = b.use, swap = b.swap, battery = b.battery }
    P.cd = CreateFrame("Cooldown", nil, b.use, "CooldownFrameTemplate")
    P.cd:SetAllPoints(b.use.icon)
    P.cd:SetHideCountdownNumbers(true) -- our own text shows the numbers (haste first, then the cooldown)
    P.cd:SetDrawEdge(false) -- as Blizzard's action buttons: the template's edge is charge-cooldown art
    P.cd:SetDrawBling(false)
    local over = CreateFrame("Frame", nil, b.use) -- keeps the haste number above the swipe
    over:SetAllPoints()
    over:SetFrameLevel(P.cd:GetFrameLevel() + 1)
    P.countdown = text(over, 22, "CENTER", b.use, 0, 0)
    P.count = text(b.battery, 12, "BOTTOMRIGHT", b.battery, -2, 2)
    -- charges: a tab hanging from the icon (its art is 64x16 per 64-unit icon) with three set-in slots, or three pips
    local size = b.use:GetWidth()
    local k = size / 64
    P.chargeTab = art(f, "ARTWORK", 0, size, size / 4, "TOP", b.use, "BOTTOM", 0, 1) -- tucked 1 px under the icon
    P.bars, P.dots = {}, {}
    for i = 1, 3 do
        local x = (11 + (i - 1) * 14.67) * k
        P.bars[i] = art(f, "ARTWORK", 1, 12.67 * k, 6.33 * k, "TOPLEFT", b.use, "BOTTOMLEFT", x, 1 - 4.6 * k)
        P.dots[i] = art(f, "ARTWORK", 0, 13, 13, "TOP", b.use, "BOTTOM", (i - 2) * 16, -4)
    end
    P.pips = P.bars
    P.useBorder = newBorder(f, b.use, 56)
    P.swapBorder = newBorder(f, b.swap, 32)
    P.batteryBorder = newBorder(f, b.battery, 32)
    -- shortcut: a solid gold outline, not a dashed one; swap for a dashed edge texture if the look matters.
    P.outline = CreateFrame("Frame", nil, f, "BackdropTemplate")
    P.outline:SetAllPoints()
    if P.outline.SetBackdrop then
        P.outline:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        P.outline:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3])
    end
    P.tab = CreateFrame("Frame", nil, f)
    P.tab:SetSize(130, 16)
    P.tab:SetPoint("TOP", f, "TOP", 0, 11)
    P.tab:SetFrameLevel(f:GetFrameLevel() + 3)
    -- the tab sits mostly outside the frame, so it takes the drag itself and moves the frame
    P.tab:SetScript("OnDragStart", dragStart)
    P.tab:SetScript("OnDragStop", dragStop)
    P.tab.bg = P.tab:CreateTexture(nil, "BACKGROUND")
    P.tab.bg:SetAllPoints()
    P.tab.bg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3])
    P.tab.label = P.tab:CreateFontString(nil, "OVERLAY")
    P.tab.label:SetFont(FONT, 11, "")
    P.tab.label:SetPoint("CENTER", P.tab, "CENTER", 0, 0)
    P.tab.label:SetTextColor(0.06, 0.07, 0.09)
    P.tab.label:SetText("MCP Pal · drag to move")
    tooltip(b.swap, swapTip)
    tooltip(b.use, function()
        GameTooltip:SetInventoryItem("player", 16)
        GameTooltip:AddLine("Macro: /click MCPPalUse", 0.6, 0.64, 0.7)
    end)
    tooltip(b.battery, function()
        GameTooltip:SetItemByID(BATTERY)
        GameTooltip:AddLine("Macro: /click MCPPalBattery", 0.6, 0.64, 0.7)
    end)
    Frame.parts = P
    return P
end

function Frame.Refresh()
    if not P or not ns.db then return end
    local db, st, Items, Icons = ns.db, ns.state, ns.Items, ns.Icons
    local style = db.style
    local left = ns.Logic.countdownLeft(st.usedAt, GetTime())

    local main, tex = Items.MainHand(), nil
    if style ~= "game" and main then tex = Icons.Texture(style, Items.Shape(main)) end
    tex = tex or Items.MainHandTexture()
    -- a secret read says nothing about the weapon: keep the last centre texture instead of the fallback
    if tex or not P.centre or not Items.MainHandUnreadable() then P.centre = tex or FALLBACK_ICON end
    P.use.icon:SetTexture(P.centre)
    P.swap.icon:SetTexture(style == "game" and Icons.SWAP_GAME or Icons.Texture(style, "swap"))
    local n = Items.BatteryCount()
    P.battery.icon:SetTexture(style == "game" and (Items.Icon(BATTERY) or FALLBACK_ICON)
        or Icons.Texture(style, "battery"))
    P.swap.icon:SetDesaturated(left > 0)
    P.battery.icon:SetDesaturated(n == 0)
    if n ~= lastCount then lastCount = n; P.count:SetText(tostring(n)) end

    local filled = type(st.charges) == "number" and st.onSwapIn and math.min(st.charges, 3)
    local bar, other = db.chargeStyle ~= "pips"
    local art_ = bar and SLOT or PIP
    if bar then P.pips, other = P.bars, P.dots else P.pips, other = P.dots, P.bars end
    P.chargeTab:SetShown(bar and filled and true or false)
    if bar and filled then P.chargeTab:SetTexture(TAB[style]) end
    for i, pip in ipairs(P.pips) do
        pip:SetShown(filled and true or false)
        if filled then pip:SetTexture(art_[i <= filled]) end
        other[i]:SetShown(false)
    end

    local swipeStart, swipeDur = Items.UseCooldown()
    local cdLeft = 0
    if swipeStart and db.cdNumbers then cdLeft = swipeStart + swipeDur - GetTime() end
    -- one number on the icon: the haste countdown while it runs, else the cooldown left
    local label = ""
    if left > 0 then label = tostring(math.ceil(left)) elseif cdLeft > 0 then label = ns.Logic.cooldownText(cdLeft) end
    if label ~= lastCd then lastCd = label; P.countdown:SetText(label) end

    if swipeStart ~= lastSwipeStart or swipeDur ~= lastSwipeDur then
        lastSwipeStart, lastSwipeDur = swipeStart, swipeDur
        if swipeStart then P.cd:SetCooldown(swipeStart, swipeDur) else P.cd:Clear() end
    end

    borderState.bossOnly, borderState.boss, borderState.onSwapIn = db.bossOnly, st.boss, st.onSwapIn
    borderState.combatOnly, borderState.combat = db.combatOnly, st.combat
    borderState.usedSinceEquip, borderState.charges, borderState.left = st.usedSinceEquip, st.charges, left
    local useGlow, swapGlow = ns.Logic.borders(borderState)
    setBorder(P.useBorder, useGlow, db.animate)
    setBorder(P.swapBorder, swapGlow, db.animate)
    setBorder(P.batteryBorder, ns.Logic.batteryGlow(st.charges, n), db.animate)

    local running = left > 0 or cdLeft > 0
    if running and not ticker then
        ticker = C_Timer.NewTicker(TICK, Frame.Refresh)
    elseif not running and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

-- Hidden while you own no Pummeler (not equipped, not in the bags), unless unlocked for placing. The frame is
-- protected: decided when it runs, out of combat.
local function applyShown()
    local id = ns.db.swapItem
    P.frame:SetShown(not ns.db.locked or ns.Items.MainHand() == id or ns.Items.InBags(id))
end

local ALIGN = { top = "TOP", middle = "CENTER", bottom = "BOTTOM" } -- side icons: Use icon top/middle/bottom

local function applyLayout()
    local db, f = ns.db, P.frame
    local edge = ALIGN[db.sideAlign]
    P.swap:ClearAllPoints()
    P.swap:SetPoint(edge, P.use, edge, -52, 0)
    P.battery:ClearAllPoints()
    P.battery:SetPoint(edge, P.use, edge, 52, 0)
    f:SetScale(db.scale)
    f:SetAlpha(db.alpha)
    f:ClearAllPoints()
    f:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
    f:EnableMouse(not db.locked)
    f:RegisterForDrag("LeftButton") -- the lock is EnableMouse; the client rejects RegisterForDrag(nil)
    P.outline:SetShown(not db.locked)
    P.tab:SetShown(not db.locked)
    P.tab:EnableMouse(not db.locked)
    P.tab:RegisterForDrag("LeftButton")
    applyShown()
end

function Frame.ApplyLayout()
    if P and ns.db then ns.RunOutOfCombat("layout", applyLayout) end
end

function Frame.ApplyShown()
    if P and ns.db then ns.RunOutOfCombat("shown", applyShown) end
end

function Frame.ResetPosition()
    ns.db.point = { unpack(ns.DEFAULTS.point) }
    Frame.ApplyLayout()
end
