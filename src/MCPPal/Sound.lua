-- Sounds, the alert text and "/mcppal start".
--   A heads-up chime a few seconds before the haste countdown ends, and a swap sound when it ends (when the
--   swap-back alert comes on). A movable line of text: the countdown while it runs, then "SWAP WEAPON".
--   "/mcppal start" counts a use from your own macro, in combat too (the charge-drop check can't read a secret).
-- The countdown and the swap-back rule are MCP Pal's own (Logic.countdownLeft, Logic.swapBack): this file only
-- listens to them, from Frame.Refresh.
local _, ns = ...
local Sound = {}
ns.Sound = Sound

Sound.WARN_AT = 3 -- seconds of haste left when the chime plays

local DIR = "Interface\\AddOns\\MCPPal\\Media\\sounds\\"
-- key (Core.lua SOUNDS), caption, file in Media\sounds; no file: the game's raid warning
Sound.LIST = {
    { "klaxon", "Klaxon", "klaxon.ogg" },
    { "airhorn", "Air horn", "airhorn.ogg" },
    { "beeps", "Beeps", "beeps.ogg" },
    { "siren", "Siren", "siren.ogg" },
    { "sonar", "Sonar", "sonar.ogg" },
    { "raid", "Raid horn" },
}
local BY_KEY = {}
for _, s in ipairs(Sound.LIST) do BY_KEY[s[1]] = s end

-- The Master channel: heard with the game's sound effects turned down.
function Sound.PlaySwap(key)
    local s = BY_KEY[key or ns.db.soundChoice] or BY_KEY.klaxon
    if s[3] then
        PlaySoundFile(DIR .. s[3], "Master")
    else
        PlaySound(SOUNDKIT.RAID_WARNING, "Master")
    end
end

function Sound.PlayWarn() PlaySound(SOUNDKIT.READY_CHECK, "Master") end

-- ---- Alert text ----
-- Plain frame: shows and hides in combat, not clickable; dragged while unlocked, as the alert icons.
local FONT = "Fonts\\FRIZQT__.TTF"
local GOLD = { 0.878, 0.706, 0.298 } -- #e0b44c
local T

local function createText()
    local f = CreateFrame("Frame", "MCPPalAlertText", UIParent)
    f:SetSize(280, 44)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        ns.db.textPoint = { point, rel, x, y }
    end)
    f:RegisterForDrag("LeftButton")
    f.text = f:CreateFontString(nil, "OVERLAY")
    f.text:SetFont(FONT, 32, "THICKOUTLINE")
    f.text:SetPoint("CENTER", f, "CENTER", 0, 0)
    f.text:SetTextColor(1, 0.49, 0.04) -- druid orange: it has to stand out from the gold icons
    f.outline = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.outline:SetAllPoints()
    if f.outline.SetBackdrop then
        f.outline:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        f.outline:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3])
    end
    f:Hide()
    return f
end

local function textFrame()
    T = T or createText()
    return T
end

-- From Frame.ApplyLayout: size, place, and drag with the lock.
function Sound.Layout()
    if not ns.db then return end
    local f, db = textFrame(), ns.db
    f:SetScale(db.textScale)
    f:ClearAllPoints()
    f:SetPoint(db.textPoint[1], UIParent, db.textPoint[2], db.textPoint[3], db.textPoint[4])
    f:EnableMouse(not db.locked)
    f.outline:SetShown(not db.locked)
end

-- live text, or unlocked: a faded placement preview
local function showText(msg, live)
    local f = textFrame()
    if not msg and not ns.db.locked then msg = "SWAP WEAPON" end
    if not msg then return f:Hide() end
    f.text:SetText(msg)
    f:SetAlpha(live and 1 or 0.5)
    f:Show()
end

-- From every Frame.Refresh, with the borders' state (s.left = haste seconds) and the test flag.
function Sound.Refresh(s, testing)
    local db, st = ns.db, ns.state
    local swapBack = ns.Logic.swapBack(s)
    if db.sound and st.here then
        -- the chime only while the swap-in is still in hand: swapped back early, there is nothing to warn about
        if s.onSwapIn and ns.Logic.warnDue(s.left, Sound.WARN_AT, st.usedAt, st.warnedAt) then
            st.warnedAt = st.usedAt
            if db.warnSound then Sound.PlayWarn() end
        end
        if ns.Logic.swapSoundDue(st.swapBackWas, swapBack, s.usedSinceEquip) then Sound.PlaySwap() end
    end
    st.swapBackWas = swapBack
    local msg = db.swapText and st.here and ns.Logic.alertText(swapBack, db.textCountdown, s) or nil
    if testing then msg = "SWAP WEAPON" end
    showText(msg, msg ~= nil)
end

-- ---- "/mcppal start" ----
-- The last line of your own macro, after /use: counts the use by the same rules as the Use button (Items.CountUse).
-- Not the press that equips the swap-in, nor one whose /use did nothing (its cooldown says so).
function Sound.Start()
    if not ns.Items.CountUse() then return false end
    ns.Frame.Refresh()
    return true
end

-- A main-hand swap clears an assumed swap-in, even while the main hand read stays secret: it was the swap-in that was
-- in hand (it had just been used, and the equip lockout keeps its own equip 30 s before any use), so it went away.
ns.On("PLAYER_EQUIPMENT_CHANGED", function(slot)
    local st = ns.state
    if not st.assumeOn then return end
    if not issecretvalue(slot) and slot ~= 16 and slot ~= 17 then return end
    st.assumeOn = false
    st.onSwapIn = false
    if ns.Frame then ns.Frame.Refresh() end
end)
