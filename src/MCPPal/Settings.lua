-- Settings panel (Game > Options > AddOns > MCP Pal), item slots, /mcppal.
-- [mod] marks lines added or changed for the alert icons, per-icon hiding and use detection (Dec 2026).
local _, ns = ...
local Settings_ = {}
ns.Settings = Settings_
Settings_.slots = {}

local GOLD = { 0.88, 0.71, 0.3 }
local STYLES = {
    { "game", "Game" }, { "plain", "Plain" }, { "gilded", "Gilded" },
    { "engraved", "Engraved" }, { "badge", "Badge" },
}
local BAD_ID = "Enter an item ID (a number)."

local function layout() ns.RunOutOfCombat("layout", ns.Frame.ApplyLayout) end
local function refresh() ns.Frame.Refresh() end

-- value nil clears; a number or numeric string must be a positive integer.
function Settings_.SetItem(key, value)
    if value ~= nil then
        if type(value) == "string" and not value:find("^%d+$") then return false, BAD_ID end
        value = tonumber(value)
        if not value or value <= 0 or value ~= math.floor(value) then return false, BAD_ID end
    end
    if key == "swapItem" and value == nil then value = ns.DEFAULTS.swapItem end
    ns.db[key] = value
    if not InCombatLockdown() then ns.Items.Refresh() end -- so the sync sees the current weapon
    ns.RunOutOfCombat("sync", ns.Buttons.Sync)
    refresh()
    return true
end

-- Layout (docs/design: one label column, one control column, sections with a gold header and a rule).
local LX, CX, WIDTH = 16, 208, 600
local GREY, RULE = { 0.64, 0.66, 0.71 }, { 0.17, 0.19, 0.22 }
local WHITE8 = "Interface\\Buttons\\WHITE8X8"
local FLAT = { bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 }
local MEDIA = "Interface\\AddOns\\MCPPal\\Media\\"

local function text(parent, str, x, y, font)
    local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(str)
    return fs
end

-- a flat box: dark fill, 1 px border
local function box(f, bg, edge)
    if not f.SetBackdrop then return end
    f:SetBackdrop(FLAT)
    f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    f:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
end

-- The panel writer: a cursor down the content frame; each row places its label and control and moves on.
local function writer(c)
    local w = { y = -16 }

    function w.title()
        local t = text(c, "MCP Pal", LX, w.y, "GameFontNormalHuge")
        t:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        local sub = text(c, "Swap, use and recharge the Manual Crowd Pummeler.", LX, w.y - 30)
        sub:SetTextColor(GREY[1], GREY[2], GREY[3])
        w.y = w.y - 64
    end

    function w.section(name)
        local h = text(c, name:upper(), LX, w.y, "GameFontNormalSmall")
        h:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        local rule = c:CreateTexture(nil, "ARTWORK")
        rule:SetColorTexture(RULE[1], RULE[2], RULE[3])
        rule:SetHeight(1)
        rule:SetPoint("TOPLEFT", LX, w.y - 16)
        rule:SetPoint("TOPRIGHT", -LX, w.y - 16)
        w.y = w.y - 28
    end

    -- a row of height h: the label is centred on the row, the control's top is at the returned y
    function w.row(label, h)
        local y = w.y
        text(c, label, LX, y - math.floor((h - 12) / 2))
        w.y = y - h
        return y
    end

    function w.check(label, key, after)
        local y = w.row(label, 32)
        local cb = CreateFrame("CheckButton", nil, c, "UICheckButtonTemplate")
        cb:SetSize(26, 26)
        cb:SetPoint("TOPLEFT", CX - 4, y - 3)
        cb:SetScript("OnClick", function(self)
            ns.db[key] = self:GetChecked() and true or false
            after()
        end)
        return cb
    end

    function w.slider(label, name, lo, hi, onValue)
        local y = w.row(label, 36)
        local sl = CreateFrame("Slider", name, c, "OptionsSliderTemplate")
        sl:SetPoint("TOPLEFT", CX, y - 12)
        sl:SetWidth(200)
        sl:SetMinMaxValues(lo, hi)
        sl:SetValueStep(5)
        sl:SetObeyStepOnDrag(true)
        for _, k in ipairs({ "Low", "High", "Text" }) do -- the template's own min/max/title texts: the row says it
            local fs = name and _G[name .. k]
            if fs then fs:SetText("") end
        end
        local pct = text(c, "", CX + 214, y - 11)
        pct:SetTextColor(GREY[1], GREY[2], GREY[3])
        sl:SetScript("OnValueChanged", function(_, v)
            pct:SetText(v .. "%")
            onValue(v / 100)
        end)
        return sl
    end

    function w.button(label, caption, fn)
        local y = w.row(label, 32)
        local b = CreateFrame("Button", nil, c, "UIPanelButtonTemplate")
        b:SetSize(130, 24)
        b:SetPoint("TOPLEFT", CX, y - 4)
        b:SetText(caption)
        b:SetScript("OnClick", fn)
        return b
    end

    -- picture tiles: options = { { key, caption, texture or function }, ... }; one is chosen
    function w.tiles(label, options, current, choose)
        local y = w.row(label, 84)
        local tiles = {}
        local function paint()
            for _, t in ipairs(tiles) do
                t.sel = t.key == current()
                box(t, t.sel and { 0.16, 0.14, 0.09 } or { 0.10, 0.11, 0.13 }, t.sel and GOLD or RULE)
                t.caption:SetTextColor(t.sel and 1 or GREY[1], t.sel and 1 or GREY[2], t.sel and 1 or GREY[3])
                local tex = t.texture
                if type(tex) == "function" then tex = tex() end
                t.icon:SetTexture(tex)
            end
        end
        for i, o in ipairs(options) do
            local t = CreateFrame("Button", nil, c, "BackdropTemplate")
            t:SetSize(64, 76)
            t:SetPoint("TOPLEFT", CX + (i - 1) * 72, y - 4)
            t.key, t.texture = o[1], o[3]
            t.icon = t:CreateTexture(nil, "ARTWORK")
            t.icon:SetSize(44, 44)
            t.icon:SetPoint("TOP", 0, -6)
            t.caption = t:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            t.caption:SetPoint("BOTTOM", 0, 7)
            t.caption:SetText(o[2])
            t:SetScript("OnClick", function()
                choose(o[1])
                paint()
            end)
            tiles[i] = t
        end
        tiles.paint = paint
        return tiles
    end

    -- text choices in one row: options = { { key, caption }, ... }; one is chosen
    function w.choice(label, options, current, choose)
        local y = w.row(label, 32)
        local buttons = {}
        local function paint()
            for _, b in ipairs(buttons) do
                b.sel = b.key == current()
                box(b, b.sel and { 0.16, 0.14, 0.09 } or { 0.10, 0.11, 0.13 }, b.sel and GOLD or RULE)
                b.caption:SetTextColor(b.sel and 1 or GREY[1], b.sel and 1 or GREY[2], b.sel and 1 or GREY[3])
            end
        end
        for i, o in ipairs(options) do
            local b = CreateFrame("Button", nil, c, "BackdropTemplate")
            b:SetSize(72, 24)
            b:SetPoint("TOPLEFT", CX + (i - 1) * 78, y - 4)
            b.key = o[1]
            b.caption = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            b.caption:SetPoint("CENTER")
            b.caption:SetText(o[2])
            b:SetScript("OnClick", function()
                choose(o[1])
                paint()
            end)
            buttons[i] = b
        end
        buttons.paint = paint
        return buttons
    end

    function w.code(label, macro)
        local y = w.row(label, 28)
        local chip = CreateFrame("Frame", nil, c, "BackdropTemplate")
        box(chip, { 0.06, 0.07, 0.08 }, RULE)
        local fs = chip:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", 8, 0)
        fs:SetText(macro)
        chip:SetSize(fs:GetStringWidth() + 16, 22)
        chip:SetPoint("TOPLEFT", CX, y - 3)
    end

    function w.hint(str)
        text(c, str, CX, w.y - 2, "GameFontDisableSmall")
        w.y = w.y - 22
    end

    function w.gap(px) w.y = w.y - px end
    return w
end

-- One weapon row: a drop slot, the item ID, the item's name and a clear button; errors show under the ID.
local function itemRow(w, c, key, label)
    local y = w.row(label, 56)
    local b = CreateFrame("Button", nil, c, "BackdropTemplate")
    b:SetSize(40, 40)
    b:SetPoint("TOPLEFT", CX, y - 4)
    box(b, { 0.06, 0.07, 0.08 }, { 0.29, 0.31, 0.35 })
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.plus = b:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
    b.plus:SetPoint("CENTER")
    b.plus:SetText("+")
    local edit = CreateFrame("EditBox", nil, c, "InputBoxTemplate")
    edit:SetSize(70, 24)
    edit:SetPoint("TOPLEFT", CX + 58, y - 12)
    edit:SetAutoFocus(false)
    edit:SetNumeric(false) -- numeric boxes drop bad text silently; we want the message
    local name = text(c, "", CX + 140, y - 18)
    name:SetTextColor(GREY[1], GREY[2], GREY[3])
    local clear = CreateFrame("Button", nil, c, "UIPanelButtonTemplate")
    clear:SetSize(24, 24)
    clear:SetPoint("TOPLEFT", WIDTH - LX - 24, y - 12)
    clear:SetText("×")
    local err = text(c, "", CX + 52, y - 40, "GameFontRedSmall")
    local slot = { button = b, edit = edit, clear = clear, err = err, name = name }
    Settings_.slots[key] = slot

    function slot.Update()
        local id = ns.db[key]
        b.icon:SetTexture(id and ns.Items.Icon(id) or nil)
        b.icon:SetShown(id ~= nil)
        b.plus:SetShown(id == nil)
        edit:SetText(id and tostring(id) or "")
        local n = id and C_Item.GetItemNameByID(id)
        name:SetText(type(n) == "string" and not issecretvalue(n) and n or "")
    end
    local function apply(value)
        local ok, msg = Settings_.SetItem(key, value)
        err:SetText(ok and "" or msg)
        slot.Update()
    end
    local function drop()
        local kind, id = GetCursorInfo()
        if kind == "item" then
            apply(id)
            ClearCursor()
        end
    end
    b:SetScript("OnReceiveDrag", drop)
    b:SetScript("OnClick", drop)
    b:SetScript("OnEnter", function(self)
        local id = ns.db[key]
        if not id then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(id)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    edit:SetScript("OnEnterPressed", function(self)
        local t = self:GetText()
        apply(t ~= "" and t or nil)
        self:ClearFocus()
    end)
    clear:SetScript("OnClick", function() apply(nil) end)
end

local function build()
    local p = CreateFrame("Frame")
    local scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -4)
    scroll:SetPoint("BOTTOMRIGHT", -28, 4)
    local c = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(c)
    local w = writer(c)

    w.title()
    w.section("Frame")
    local lock = w.check("Lock position", "locked", layout)
    local scale = w.slider("Scale", "MCPPalScale", 50, 200, function(v) ns.db.scale = v; layout() end)
    local opacity = w.slider("Opacity", "MCPPalOpacity", 0, 100, function(v) ns.db.alpha = v; layout() end)
    w.button("Position", "Reset position", function() ns.Frame.ResetPosition() end)
    local minimap = w.check("Minimap button", "minimap", function() ns.MinimapButton.Update() end) -- [mod]
    Settings_.scale, Settings_.opacity = scale, opacity

    w.gap(16)
    w.section("Look")
    local styleOptions = {}
    for i, st in ipairs(STYLES) do
        local tex = st[1] == "game" and function() return ns.Items.Icon(ns.db.swapItem) or 134400 end
            or ns.Icons.Texture(st[1], "mcp")
        styleOptions[i] = { st[1], st[2], tex }
    end
    local styles = w.tiles("Icon style", styleOptions, function() return ns.db.style end,
        function(k) ns.db.style = k; refresh() end)
    w.gap(4)
    local chargeOptions = { { "bar", "Bar", MEDIA .. "preview_bar" }, { "pips", "Pips", MEDIA .. "preview_pips" } }
    local charges = w.tiles("Charges", chargeOptions, function() return ns.db.chargeStyle end,
        function(k) ns.db.chargeStyle = k; refresh() end)
    local sides = w.choice("Side icons", { { "top", "Top" }, { "middle", "Middle" }, { "bottom", "Bottom" } },
        function() return ns.db.sideAlign end, function(k) ns.db.sideAlign = k; layout() end)
    local cdNumbers = w.check("Cooldown numbers", "cdNumbers", refresh)
    local anim = w.check("Animated border", "animate", refresh)

    -- [mod] new "Icons" section: show/hide each main-frame icon
    w.gap(16)
    w.section("Icons")
    local showSwap = w.check("Show Swap icon", "showSwap", layout)
    local showUse = w.check("Show Use icon", "showUse", layout)
    local showBattery = w.check("Show Battery icon", "showBattery", layout)
    w.hint("Hide all three to remove the frame completely; the alerts and /click macros still work.")
    Settings_.styleTiles, Settings_.chargeTiles, Settings_.sideChoice = styles, charges, sides
    Settings_.cdNumbers = cdNumbers

    w.gap(16)
    w.section("Glow")
    local combat = w.check("In combat only", "combatOnly", refresh)
    local boss = w.check("Boss fights only", "bossOnly", refresh)

    w.gap(16)
    w.section("Warning") -- [mod] new section: the two alert icons and the test button
    local warn = w.check("Swap-back alert icon", "warn", refresh)
    local alertSize = w.slider("Alert icon size", "MCPPalAlertScale", 50, 300,
        function(v) ns.db.alertScale = v; layout() end)
    local battery = w.check("Out of charges alert icon", "batteryAlert", refresh)
    local batterySize = w.slider("Battery icon size", "MCPPalBatteryAlertScale", 50, 300,
        function(v) ns.db.batteryAlertScale = v; layout() end)
    w.button("Test", "Test alerts", function() ns.Frame.TestAlert() end)
    w.hint("Shows both icons for 5 s. Unlock the frame (top of this panel) to drag them. Also: /mcppal testwarn")

    w.gap(16)
    w.section("Weapons")
    itemRow(w, c, "swapItem", "Swap-in weapon")
    itemRow(w, c, "defaultItem", "Default weapon")
    w.hint("Drag a weapon from your bags onto a slot, or type its item ID and press Enter.")

    w.gap(16)
    w.section("Macros for your bars")
    w.code("Use", "/click MCPPalUse")
    w.code("Swap", "/click MCPPalSwap")
    w.code("Battery", "/click MCPPalBattery")
    c:SetSize(WIDTH, -w.y + 16)

    -- re-read the db every time the panel opens
    p:SetScript("OnShow", function()
        lock:SetChecked(ns.db.locked)
        minimap:SetChecked(ns.db.minimap) -- [mod]
        anim:SetChecked(ns.db.animate)
        showSwap:SetChecked(ns.db.showSwap) -- [mod] the new settings, read back on open (through the next 2)
        showUse:SetChecked(ns.db.showUse)
        showBattery:SetChecked(ns.db.showBattery)
        boss:SetChecked(ns.db.bossOnly)
        combat:SetChecked(ns.db.combatOnly)
        cdNumbers:SetChecked(ns.db.cdNumbers)
        warn:SetChecked(ns.db.warn) -- [mod] the new alert settings (through batterySize)
        alertSize:SetValue(math.floor(ns.db.alertScale * 100 + 0.5))
        battery:SetChecked(ns.db.batteryAlert)
        batterySize:SetValue(math.floor(ns.db.batteryAlertScale * 100 + 0.5))
        scale:SetValue(math.floor(ns.db.scale * 100 + 0.5))
        opacity:SetValue(math.floor(ns.db.alpha * 100 + 0.5))
        styles.paint()
        charges.paint()
        sides.paint()
        for _, slot in pairs(Settings_.slots) do slot.Update() end
    end)
    return p
end

ns.On("PLAYER_LOGIN", function()
    local panel = build()
    local cat = Settings.RegisterCanvasLayoutCategory(panel, "MCP Pal")
    Settings.RegisterAddOnCategory(cat)
    Settings_.categoryID = cat:GetID()
end)

SLASH_MCPPAL1 = "/mcppal"
-- "/mcppal status": what MCP Pal believes next to a fresh read, for bug reports.
local function status()
    local st, I = ns.state, ns.Items
    ns.Print(("main hand %s, swap-in %s, equipped %s, charges %s (read now: %s), cooldown %s"):format(
        tostring(I.MainHand()), tostring(ns.db.swapItem), tostring(st.onSwapIn), tostring(st.charges),
        tostring(I.ReadCharges(ns.db.swapItem)), tostring((I.UseCooldown()))))
    local P = ns.Frame.parts
    ns.Print(("glow: combat %s (only %s), boss %s (only %s), used %s; use %s, swap %s, battery %s"):format(
        tostring(st.combat), tostring(ns.db.combatOnly), tostring(st.boss), tostring(ns.db.bossOnly),
        tostring(st.usedSinceEquip), tostring(P and P.useBorder:IsShown()), tostring(P and P.swapBorder:IsShown()),
        tostring(P and P.batteryBorder:IsShown())))
end

SlashCmdList["MCPPAL"] = function(msg)
    if type(msg) == "string" and msg:lower():match("^%s*status") then return status() end
    -- [mod] "/mcppal testwarn": same as the Test alerts button
    if type(msg) == "string" and msg:lower():match("^%s*testwarn") then return ns.Frame.TestAlert() end
    Settings.OpenToCategory(Settings_.categoryID)
end
