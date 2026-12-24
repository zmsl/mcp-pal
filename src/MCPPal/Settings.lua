-- Settings panel (Game > Options > AddOns > MCP Pal), item slots, /mcppal.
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
-- the width a wrapped hint is measured against: the control column of a panel narrower than WIDTH (the game's
-- options canvas can be), so a hint never takes fewer rows than it shows; ~5.5 px per character at the hint font
local HINT_WIDTH, HINT_CHAR = 330, 5.5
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
        w.y = w.y - 56
    end

    -- the one thing to know before the first fight, in gold across the full width under the title (wraps)
    function w.note(str)
        local fs = text(c, str, LX, w.y, "GameFontNormalSmall")
        fs:SetPoint("TOPRIGHT", c, "TOPRIGHT", -LX, w.y)
        fs:SetJustifyH("LEFT")
        fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        local lines = math.max(1, math.ceil(#str * HINT_CHAR / (HINT_WIDTH + CX - LX)))
        w.y = w.y - (14 + 12 * lines)
        return fs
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

    -- unit nil: a percent slider that hands onValue a fraction; else whole numbers shown with the unit
    function w.slider(label, name, lo, hi, onValue, step, unit)
        local y = w.row(label, 36)
        local sl = CreateFrame("Slider", name, c, "OptionsSliderTemplate")
        sl:SetPoint("TOPLEFT", CX, y - 12)
        sl:SetWidth(200)
        sl:SetMinMaxValues(lo, hi)
        sl:SetValueStep(step or 5)
        sl:SetObeyStepOnDrag(true)
        for _, k in ipairs({ "Low", "High", "Text" }) do -- the template's own min/max/title texts: the row says it
            local fs = name and _G[name .. k]
            if fs then fs:SetText("") end
        end
        local pct = text(c, "", CX + 214, y - 11)
        pct:SetTextColor(GREY[1], GREY[2], GREY[3])
        sl:SetScript("OnValueChanged", function(_, v)
            if unit then
                v = math.floor(v + 0.5)
                pct:SetText(v .. unit)
                return onValue(v)
            end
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
    function w.choice(label, options, current, choose, width)
        width = width or 72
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
            b:SetSize(width, 24)
            b:SetPoint("TOPLEFT", CX + (i - 1) * (width + 6), y - 4)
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

    -- a macro in a dark chip; several lines (separated by \n) make a taller chip, one line per macro line.
    -- The text is an edit box you can select and copy (click it: all selected, then Ctrl+C) but not change: any edit
    -- puts the macro back.
    function w.code(label, macro)
        local _, breaks = macro:gsub("\n", "")
        local h = 22 + breaks * 14
        local y = w.row(label, h + 6)
        local chip = CreateFrame("Frame", nil, c, "BackdropTemplate")
        box(chip, { 0.06, 0.07, 0.08 }, RULE)
        local measure = chip:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall") -- sizes the chip
        measure:SetText(macro)
        measure:Hide()
        local width = measure:GetStringWidth() + 12
        local edit = CreateFrame("EditBox", nil, chip)
        edit:SetFontObject("GameFontHighlightSmall")
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetSize(width, h - 6)
        edit:SetPoint("TOPLEFT", 8, -5)
        edit:SetText(macro)
        edit:SetCursorPosition(0)
        edit:SetScript("OnTextChanged", function(self, userInput)
            if userInput then
                self:SetText(macro)
                self:HighlightText()
            end
        end)
        edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        edit:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
        edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        chip:SetSize(width + 16, h)
        chip:SetPoint("TOPLEFT", CX, y - 3)
        chip.edit = edit
        return chip
    end

    -- grey help text under a row: wraps inside the control column (anchored to both edges, so it follows the
    -- panel's width) and takes as many rows as it needs
    function w.hint(str)
        local fs = text(c, str, CX, w.y - 2, "GameFontDisableSmall")
        fs:SetPoint("TOPRIGHT", c, "TOPRIGHT", -LX, w.y - 2)
        fs:SetJustifyH("LEFT")
        local lines = math.max(1, math.ceil(#str * HINT_CHAR / HINT_WIDTH))
        w.y = w.y - (10 + 12 * lines)
        return fs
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
    local clear = CreateFrame("Button", nil, c, "UIPanelButtonTemplate")
    clear:SetSize(24, 24)
    clear:SetPoint("TOPRIGHT", c, "TOPRIGHT", -LX, y - 12) -- on the right edge, whatever the panel's width
    -- the item's name fills the space up to the clear button; a long name is cut, never runs under it
    local name = text(c, "", CX + 140, y - 18)
    name:SetPoint("RIGHT", clear, "LEFT", -8, 0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    name:SetTextColor(GREY[1], GREY[2], GREY[3])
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
    -- the content is as wide as the panel shows it, so right-anchored text and buttons stay inside it
    scroll:SetScript("OnSizeChanged", function(_, width) if width and width > 0 then c:SetWidth(width) end end)
    local w = writer(c)

    w.title()
    Settings_.note = w.note("In combat, the 30 s countdown, alerts and sounds start only from a use MCP Pal can see: "
        .. "the Use button, or a macro with /click MCPPalUse LeftButton 0. A /use macro? End it with /mcppal start. "
        .. "Copy the macros at the bottom.")
    w.section("Frame")
    local lock = w.check("Lock position", "locked", layout)
    local scale = w.slider("Scale", "MCPPalScale", 50, 200, function(v) ns.db.scale = v; layout() end)
    local opacity = w.slider("Opacity", "MCPPalOpacity", 0, 100, function(v) ns.db.alpha = v; layout() end)
    w.button("Position", "Reset position", function() ns.Frame.ResetPosition() end)
    local minimap = w.check("Minimap button", "minimap", function() ns.MinimapButton.Update() end)

    w.gap(16)
    w.section("Visibility")
    local showInOptions = { { "anywhere", "Anywhere" }, { "group", "Party or raid" }, { "raid", "Raid only" } }
    local function setShowIn(k)
        ns.db.showIn = k
        ns.UpdateHere()
        refresh()
        ns.Frame.ApplyShown()
    end
    local showIn = w.choice("Show in", showInOptions, function() return ns.db.showIn end, setShowIn, 96)

    w.gap(16)
    w.section("Buttons")
    local showSwap = w.check("Show Swap", "showSwap", layout)
    local showUse = w.check("Show Use", "showUse", layout)
    local showBattery = w.check("Show Battery", "showBattery", layout)
    local middle = w.choice("Middle button", { { "use", "Use" }, { "swap", "Swap" } },
        function() return ns.db.middle end, function(k) ns.db.middle = k; layout() end)
    local bigSize = w.slider("Middle size", "MCPPalBigSize", 32, 96, function(v) ns.db.bigSize = v; layout() end,
        2, " px")
    local smallSize = w.slider("Side size", "MCPPalSmallSize", 20, 64, function(v) ns.db.smallSize = v; layout() end,
        2, " px")
    local spacing = w.slider("Spacing", "MCPPalSpacing", 0, 24, function(v) ns.db.spacing = v; layout() end, 1, " px")
    local sides = w.choice("Side icons", { { "top", "Top" }, { "middle", "Middle" }, { "bottom", "Bottom" } },
        function() return ns.db.sideAlign end, function(k) ns.db.sideAlign = k; layout() end)

    w.gap(16)
    w.section("Look")
    local styleOptions = {}
    for i, st in ipairs(STYLES) do
        local tex = st[1] == "game" and function() return ns.Items.Icon(ns.db.swapItem) or 134400 end
            or ns.Icons.Texture(st[1], "mcp")
        styleOptions[i] = { st[1], st[2], tex }
    end
    local zoom -- the slider below; it works on the Game style only
    local function zoomEnabled() if ns.db.style == "game" then zoom:Enable() else zoom:Disable() end end
    local styles = w.tiles("Icon style", styleOptions, function() return ns.db.style end,
        function(k) ns.db.style = k; zoomEnabled(); refresh() end)
    w.gap(4)
    zoom = w.slider("Icon zoom", "MCPPalZoom", 0, 30, function(v) ns.db.zoom = v; refresh() end, 1, "%")
    local chargeOptions = { { "bar", "Bar", MEDIA .. "preview_bar" }, { "pips", "Pips", MEDIA .. "preview_pips" } }
    local charges = w.tiles("Charges", chargeOptions, function() return ns.db.chargeStyle end,
        function(k) ns.db.chargeStyle = k; refresh() end)
    local cdNumbers = w.check("Cooldown numbers", "cdNumbers", refresh)
    local anim = w.check("Animated border", "animate", refresh)

    w.gap(16)
    w.section("Glow")
    local combat = w.check("In combat only", "combatOnly", refresh)
    local boss = w.check("Boss fights only", "bossOnly", refresh)

    w.gap(16)
    w.section("Alerts")
    local warn = w.check("Swap-back alert", "warn", refresh)
    local warnSize = w.slider("Swap-back size", "MCPPalAlertScale", 50, 300,
        function(v) ns.db.alertScale = v; layout() end)
    local battery = w.check("Out-of-charges alert", "batteryAlert", refresh)
    local batterySize = w.slider("Out-of-charges size", "MCPPalBatteryAlertScale", 50, 300,
        function(v) ns.db.batteryAlertScale = v; layout() end)
    local swapText = w.check("Alert text", "swapText", refresh)
    local textCountdown = w.check("Countdown in the text", "textCountdown", refresh)
    local textSize = w.slider("Text size", "MCPPalTextScale", 50, 300,
        function(v) ns.db.textScale = v; layout() end)
    local sound = w.check("Sounds", "sound", refresh)
    local warnSound = w.check("Chime 3 s before the end", "warnSound", refresh)
    local soundRows = {}
    local function pickSound(k)
        ns.db.soundChoice = k
        ns.Sound.PlaySwap(k)
        for _, row in ipairs(soundRows) do row.paint() end
    end
    local function currentSound() return ns.db.soundChoice end
    for r = 0, 1 do -- six sounds, three to a row
        local opts = {}
        for i = 1, 3 do
            local s = ns.Sound.LIST[r * 3 + i]
            opts[i] = { s[1], s[2] }
        end
        soundRows[r + 1] = w.choice(r == 0 and "Swap sound" or "", opts, currentSound, pickSound, 80)
    end
    w.button("Test", "Test alerts", function() ns.Frame.TestAlert() end)

    Settings_.swapText, Settings_.textCountdown, Settings_.textSize = swapText, textCountdown, textSize
    Settings_.sound, Settings_.warnSound, Settings_.soundRows = sound, warnSound, soundRows
    Settings_.scale, Settings_.opacity, Settings_.cdNumbers = scale, opacity, cdNumbers
    Settings_.styleTiles, Settings_.chargeTiles, Settings_.sideChoice = styles, charges, sides
    Settings_.minimap, Settings_.warn, Settings_.warnSize, Settings_.batteryAlert = minimap, warn, warnSize, battery
    Settings_.showUse = showUse
    Settings_.showIn, Settings_.middle, Settings_.bigSize, Settings_.smallSize = showIn, middle, bigSize, smallSize
    Settings_.spacing, Settings_.zoom = spacing, zoom

    w.gap(16)
    w.section("Weapons")
    itemRow(w, c, "swapItem", "Swap-in weapon")
    itemRow(w, c, "defaultItem", "Default weapon")
    w.hint("Drag a weapon from your bags onto a slot, or type its item ID and press Enter.")

    w.gap(16)
    w.section("Macros for your bars")
    w.hint("Click a macro to select it, then Ctrl+C to copy. Keep \"LeftButton 0\": without it a keybind can't "
        .. "press the button when you cast on key down.")
    local click = ns.Logic.clickMacro
    Settings_.codes = {}
    Settings_.codes.use = w.code("Use", click("MCPPalUse"))
    w.hint("Uses the Pummeler and starts the countdown, in combat too.")
    Settings_.codes.swap = w.code("Swap", click("MCPPalSwap"))
    Settings_.codes.battery = w.code("Battery", click("MCPPalBattery"))
    Settings_.codes.start = w.code("Own /use macro", "/mcppal start")
    w.hint("Using /use, or the item on your bar? In combat MCP Pal can't see that use, so nothing starts. "
        .. "Add /mcppal start as the macro's last line. One key to equip the Pummeler and use it:")
    Settings_.codes.oneKey = w.code("One key", "#showtooltip Manual Crowd Pummeler\n/equip Manual Crowd Pummeler\n"
        .. "/use Manual Crowd Pummeler\n/mcppal start")
    w.hint("First press equips the Pummeler, the next (after its 30 s equip lockout) uses it.")
    c:SetSize(WIDTH, -w.y + 16)

    -- re-read the db every time the panel opens
    p:SetScript("OnShow", function()
        lock:SetChecked(ns.db.locked)
        minimap:SetChecked(ns.db.minimap)
        anim:SetChecked(ns.db.animate)
        showSwap:SetChecked(ns.db.showSwap)
        showUse:SetChecked(ns.db.showUse)
        showBattery:SetChecked(ns.db.showBattery)
        boss:SetChecked(ns.db.bossOnly)
        combat:SetChecked(ns.db.combatOnly)
        cdNumbers:SetChecked(ns.db.cdNumbers)
        warn:SetChecked(ns.db.warn)
        warnSize:SetValue(math.floor(ns.db.alertScale * 100 + 0.5))
        battery:SetChecked(ns.db.batteryAlert)
        batterySize:SetValue(math.floor(ns.db.batteryAlertScale * 100 + 0.5))
        swapText:SetChecked(ns.db.swapText)
        textCountdown:SetChecked(ns.db.textCountdown)
        textSize:SetValue(math.floor(ns.db.textScale * 100 + 0.5))
        sound:SetChecked(ns.db.sound)
        warnSound:SetChecked(ns.db.warnSound)
        for _, row in ipairs(soundRows) do row.paint() end
        scale:SetValue(math.floor(ns.db.scale * 100 + 0.5))
        opacity:SetValue(math.floor(ns.db.alpha * 100 + 0.5))
        bigSize:SetValue(ns.db.bigSize)
        smallSize:SetValue(ns.db.smallSize)
        spacing:SetValue(ns.db.spacing)
        zoom:SetValue(ns.db.zoom)
        zoomEnabled()
        styles.paint()
        charges.paint()
        sides.paint()
        showIn.paint()
        middle.paint()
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
    local db = ns.db
    ns.Print(("layout: middle %s, sizes %d/%d, spacing %d, zoom %d%%; show in %s (here %s)"):format(
        db.middle, db.bigSize, db.smallSize, db.spacing, db.zoom, db.showIn, tostring(st.here)))
    ns.Print(("sounds %s (chime %s, %s), text %s (countdown %s), assumed equipped %s"):format(
        tostring(db.sound), tostring(db.warnSound), db.soundChoice, tostring(db.swapText),
        tostring(db.textCountdown), tostring(st.assumeOn)))
end

SlashCmdList["MCPPAL"] = function(msg)
    if type(msg) == "string" and msg:lower():match("^%s*status") then return status() end
    -- "/mcppal testwarn": same as the Test alerts button
    if type(msg) == "string" and msg:lower():match("^%s*testwarn") then return ns.Frame.TestAlert() end
    -- "/mcppal start": the last line of your own Pummeler macro; "/mcppal testsound": the chime, then the swap sound
    if type(msg) == "string" and msg:lower():match("^%s*start") then return ns.Sound.Start() end
    if type(msg) == "string" and msg:lower():match("^%s*testsound") then
        ns.Sound.PlayWarn()
        C_Timer.After(1.5, function() ns.Sound.PlaySwap() end)
        return
    end
    Settings.OpenToCategory(Settings_.categoryID)
end
