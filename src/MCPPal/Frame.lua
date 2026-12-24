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
local function sizeBorder(b, size)
    local k = size / 45
    b:SetSize(size * 1.4, size * 1.4)
    b.alert.ProcStartFlipbook:SetSize(150 * k, 150 * k)
    b.alert.ProcAltGlow:SetSize(49 * k, 49 * k)
end

local function newBorder(parent, anchor, size)
    local b = CreateFrame("Frame", nil, parent)
    b:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    b:SetFrameLevel(anchor:GetFrameLevel() + 2)
    b:EnableMouse(false) -- clicks pass through to the secure button
    local a = CreateFrame("Frame", nil, b, "ActionButtonSpellAlertTemplate")
    a:SetAllPoints()
    a:Show()
    b.alert = a
    sizeBorder(b, size)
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
    GameTooltip:AddLine("Macro: " .. ns.Logic.clickMacro("MCPPalSwap"), 0.6, 0.64, 0.7)
end

-- sizes and places are set by applyLayout, from the options
local function place(btn)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetAllPoints()
end

-- ---- Alert icons ----
-- Two movable icons, each with the same proc glow as the main frame's buttons:
--   A, swap back: the weapon to swap back to, while you hold a Pummeler that does nothing for you
--   B, out of charges: the battery item, while the Pummeler has 0 charges
-- Plain (non-secure) frames, so they can appear and disappear in combat. Not clickable; they only show.
-- Must stay above Frame.Create, which calls createAlert (a local is only visible below its line).
local A, B -- A: swap back (weapon icon); B: out of charges (battery icon)
local ALERT_SIZE = 56

-- one movable alert icon; its position is saved under db[pointKey]
local function createAlert(name, pointKey, label)
    local f = CreateFrame("Frame", name, UIParent)
    f.pointKey = pointKey
    f:SetSize(ALERT_SIZE, ALERT_SIZE)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.glow = newBorder(f, f, ALERT_SIZE)
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        ns.db[self.pointKey] = { point, rel, x, y }
    end)
    f:RegisterForDrag("LeftButton")
    -- shown only while unlocked, so you can see where to grab it
    f.outline = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.outline:SetPoint("TOPLEFT", -4, 4)
    f.outline:SetPoint("BOTTOMRIGHT", 4, -4)
    if f.outline.SetBackdrop then
        f.outline:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        f.outline:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3])
    end
    f.label = f.outline:CreateFontString(nil, "OVERLAY")
    f.label:SetFont(FONT, 10, "OUTLINE")
    f.label:SetPoint("TOP", f, "BOTTOM", 0, -8)
    f.label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    f.label:SetText(label .. "\ndrag to move")
    f:Hide()
    return f
end

local function placeAlert(f, scale, point)
    if not f then return end
    f:SetScale(scale)
    f:ClearAllPoints()
    f:SetPoint(point[1], UIParent, point[2], point[3], point[4])
    f:EnableMouse(not ns.db.locked)
    f.outline:SetShown(not ns.db.locked)
end

local function alertLayout()
    if not ns.db then return end
    local db = ns.db
    placeAlert(A, db.alertScale, db.alertPoint)
    placeAlert(B, db.batteryAlertScale, db.batteryAlertPoint)
end

-- live: the real alert, glowing unless grey (nothing to act on); unlocked and not live: a grey placement preview
local function showAlert(f, live, texture, grey)
    if live or not ns.db.locked then
        f.icon:SetTexture(texture)
        local l, r = ns.Logic.texCoord(ns.db.style, ns.db.zoom)
        f.icon:SetTexCoord(l, r, l, r)
        f.icon:SetDesaturated(not live or grey)
        f:Show()
    else
        f:Hide()
    end
    setBorder(f.glow, (live and not grey) and true or false, ns.db.animate)
end

-- the art follows the icon style, as the main frame: the weapon you'd swap back to, and the battery
local function alertTexture()
    local id, style = ns.state.back.main or ns.db.defaultItem, ns.db.style
    if not id then return FALLBACK_ICON end
    return style ~= "game" and ns.Icons.Texture(style, ns.Items.Shape(id)) or ns.Items.Icon(id) or FALLBACK_ICON
end

local function batteryTexture()
    if ns.db.style == "game" then return ns.Items.Icon(BATTERY) or FALLBACK_ICON end
    return ns.Icons.Texture(ns.db.style, "battery")
end

-- called at the end of every Frame.Refresh; batteries: count in bags, left: haste countdown seconds
-- called at the end of every Frame.Refresh with the borders' state (left = haste seconds) and the battery count
local function updateAlert(s, batteries)
    local db, st = ns.db, ns.state
    local testing = st.alertTestUntil ~= nil and st.alertTestUntil > GetTime()
    -- Show in hides the alerts with the frame (st.here); the test shows them anywhere
    showAlert(A, (st.here and db.warn and ns.Logic.swapBack(s)) or testing, alertTexture())
    -- out of charges, equipped or in the bags; grey with no battery to put in, as the Battery button
    local empty = st.here and db.batteryAlert and st.charges == 0
    showAlert(B, empty or testing, batteryTexture(), not testing and batteries == 0)
    B.count:SetText(tostring(batteries))
end

-- /mcppal testwarn: show both alerts for 5 s
function Frame.TestAlert()
    ns.state.alertTestUntil = GetTime() + 5
    if ns.Sound and ns.db.sound then ns.Sound.PlaySwap() end -- the test plays the swap sound too
    Frame.Refresh()
    C_Timer.After(5.1, Frame.Refresh)
end

function Frame.Create()
    if P then return P end
    local f = CreateFrame("Frame", "MCPPalFrame", UIParent)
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
    place(b.swap)
    place(b.use)
    place(b.battery)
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
    -- charges: a tab hanging from the Use icon with three set-in slots, or three pips (placed by applyLayout)
    P.chargeTab = f:CreateTexture(nil, "ARTWORK", nil, 0)
    P.bars, P.dots = {}, {}
    for i = 1, 3 do
        P.bars[i] = f:CreateTexture(nil, "ARTWORK", nil, 1)
        P.dots[i] = f:CreateTexture(nil, "ARTWORK", nil, 0)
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
    -- the two alert icons (see "Alert icons" above), plus the battery count drawn over the glow
    A = createAlert("MCPPalAlert", "alertPoint", "Swap-back alert")
    B = createAlert("MCPPalBatteryAlert", "batteryAlertPoint", "Out of charges alert")
    local top = CreateFrame("Frame", nil, B) -- keeps the battery count above the glow
    top:SetAllPoints()
    top:SetFrameLevel(B.glow:GetFrameLevel() + 1)
    B.count = text(top, 14, "BOTTOMRIGHT", B, -3, 3) -- batteries left in your bags
    tooltip(b.swap, swapTip)
    tooltip(b.use, function()
        GameTooltip:SetInventoryItem("player", 16)
        GameTooltip:AddLine("Click: use it and start the 30 s countdown (in combat too)", 1, 1, 1)
        GameTooltip:AddLine("Macro: " .. ns.Logic.clickMacro("MCPPalUse"), 0.6, 0.64, 0.7)
        GameTooltip:AddLine("A /use macro instead? End it with /mcppal start", 0.6, 0.64, 0.7)
    end)
    tooltip(b.battery, function()
        GameTooltip:SetItemByID(BATTERY)
        GameTooltip:AddLine("Macro: " .. ns.Logic.clickMacro("MCPPalBattery"), 0.6, 0.64, 0.7)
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
    local l, r = ns.Logic.texCoord(style, db.zoom)
    P.use.icon:SetTexCoord(l, r, l, r)
    P.swap.icon:SetTexCoord(l, r, l, r)
    P.battery.icon:SetTexCoord(l, r, l, r)
    P.swap.icon:SetDesaturated(left > 0)
    P.battery.icon:SetDesaturated(n == 0)
    if n ~= lastCount then lastCount = n; P.count:SetText(tostring(n)) end

    -- the charge tab/pips belong to the Use icon, so they hide with it
    local filled = type(st.charges) == "number" and st.onSwapIn and P.use:IsShown() and math.min(st.charges, 3)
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
    -- a hidden icon gets no glow (glows are separate frames, so they
    -- don't hide with their icon); then the alert icons are updated
    setBorder(P.useBorder, useGlow and P.use:IsShown(), db.animate)
    setBorder(P.swapBorder, swapGlow and P.swap:IsShown(), db.animate)
    setBorder(P.batteryBorder, ns.Logic.batteryGlow(st.charges, n) and P.battery:IsShown(), db.animate)
    updateAlert(borderState, n)
    -- sounds and the alert text listen to the same state (Sound.lua; absent in specs that don't load it)
    if ns.Sound then ns.Sound.Refresh(borderState, st.alertTestUntil ~= nil and st.alertTestUntil > GetTime()) end

    local running = left > 0 or cdLeft > 0
    if running and not ticker then
        ticker = C_Timer.NewTicker(TICK, Frame.Refresh)
    elseif not running and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

-- Hidden while you own no Pummeler (not equipped, not in the bags) or Show in rules out where you are, unless
-- unlocked for placing. The frame is protected: decided when it runs, out of combat.
-- Also gone with all three buttons hidden (the /click macros and the alert icons still work).
local function applyShown()
    local db, id = ns.db, ns.db.swapItem
    local any = db.showSwap or db.showUse or db.showBattery
    local owns = ns.Items.MainHand() == id or ns.Items.InBags(id)
    P.frame:SetShown(any and (not db.locked or (owns and ns.state.here)))
end

local ALIGN = { top = "TOP", middle = "CENTER", bottom = "BOTTOM" } -- side icons: Use icon top/middle/bottom

local KEYS = { "swap", "use", "battery" }

-- the charge tab (its art is 64x16 per 64-unit icon) and pips (13 px at the default 56) follow the Use icon's size
local function placeCharges(size)
    local k, d = size / 64, size / 56
    P.chargeTab:SetSize(size, size / 4)
    P.chargeTab:ClearAllPoints()
    P.chargeTab:SetPoint("TOP", P.use, "BOTTOM", 0, 1) -- tucked 1 px under the icon
    for i = 1, 3 do
        local bar, dot = P.bars[i], P.dots[i]
        bar:SetSize(12.67 * k, 6.33 * k)
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", P.use, "BOTTOMLEFT", (11 + (i - 1) * 14.67) * k, 1 - 4.6 * k)
        dot:SetSize(13 * d, 13 * d)
        dot:ClearAllPoints()
        dot:SetPoint("TOP", P.use, "BOTTOM", (i - 2) * 16 * d, -4 * d)
    end
end

local function applyLayout()
    local db, f = ns.db, P.frame
    local edge = ALIGN[db.sideAlign]
    local slots = ns.Logic.slots(db.middle, db.bigSize, db.smallSize, db.spacing)
    local mid = P[db.middle]
    -- clear all three first: a button may be about to anchor to one that is still anchored to it
    for _, key in ipairs(KEYS) do P[key]:ClearAllPoints() end
    mid:SetPoint("CENTER", f, "CENTER", 0, 0)
    for _, key in ipairs(KEYS) do
        local btn, s = P[key], slots[key]
        btn:SetSize(s.size, s.size)
        if btn ~= mid then btn:SetPoint(edge, mid, edge, s.x, 0) end
        sizeBorder(P[key .. "Border"], s.size)
    end
    local w = db.bigSize + 2 * (db.spacing + db.smallSize) + 24
    f:SetSize(w, math.max(db.bigSize, db.smallSize) + 40) -- 160x96 at the defaults
    P.tab:SetWidth(math.min(130, w)) -- the drag tab never hangs past the frame
    placeCharges(slots.use.size)
    P.countdown:SetFont(FONT, math.floor(22 * slots.use.size / 56 + 0.5), "OUTLINE")
    P.count:SetFont(FONT, math.floor(12 * slots.battery.size / 32 + 0.5), "OUTLINE")
    f:SetScale(db.scale)
    f:SetAlpha(db.alpha)
    f:ClearAllPoints()
    f:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
    f:EnableMouse(not db.locked)
    f:RegisterForDrag("LeftButton") -- the lock is EnableMouse; the client rejects RegisterForDrag(nil)
    P.outline:SetShown(not db.locked)
    -- per-icon hiding. Secure buttons: shown/hidden only here, out of combat.
    -- A hidden button still answers its /click macro.
    P.swap:SetShown(db.showSwap)
    P.use:SetShown(db.showUse)
    P.battery:SetShown(db.showBattery)
    P.tab:SetShown(not db.locked)
    P.tab:EnableMouse(not db.locked)
    P.tab:RegisterForDrag("LeftButton")
    applyShown()
end

function Frame.ApplyLayout()
    if P and ns.db then ns.RunOutOfCombat("layout", applyLayout) end
    alertLayout() -- the alert icons are plain frames: fine to move in combat
    if ns.Sound then ns.Sound.Layout() end -- the alert text too
    Frame.Refresh() -- shows or hides the alerts' placement previews with the lock
end

function Frame.ApplyShown()
    if P and ns.db then ns.RunOutOfCombat("shown", applyShown) end
end

function Frame.ResetPosition()
    ns.db.point = { unpack(ns.DEFAULTS.point) }
    ns.db.alertPoint = { unpack(ns.DEFAULTS.alertPoint) } -- the alert icons reset too
    ns.db.batteryAlertPoint = { unpack(ns.DEFAULTS.batteryAlertPoint) }
    ns.db.textPoint = { unpack(ns.DEFAULTS.textPoint) }
    Frame.ApplyLayout()
end
