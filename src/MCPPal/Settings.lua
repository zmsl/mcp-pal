-- Settings panel (Game > Options > AddOns > MCP Pal), item slots, /mcppal.
local _, ns = ...
local Settings_ = {}
ns.Settings = Settings_
Settings_.slots = {}

local GOLD = { 0.88, 0.71, 0.3 }
local STYLES = {
    { "game", "Game icons" }, { "plain", "Plain" }, { "gilded", "Gilded" },
    { "engraved", "Engraved" }, { "badge", "Coloured badge" },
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

local function label(parent, text, x, y, size)
    local fs = parent:CreateFontString(nil, "ARTWORK", size or "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end

local function header(parent, text, y)
    local fs = label(parent, text, 16, y, "GameFontNormal")
    fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
end

local function checkbox(parent, text, y, key, after)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 16, y + 4)
    label(parent, text, 46, y)
    cb:SetScript("OnClick", function(self)
        ns.db[key] = self:GetChecked() and true or false
        after()
    end)
    return cb
end

local function itemSlot(parent, key, text, y)
    label(parent, text, 16, y - 12)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(40, 40)
    b:SetPoint("TOPLEFT", 170, y)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.plus = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    b.plus:SetPoint("CENTER")
    b.plus:SetText("+")
    local edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    edit:SetSize(80, 24)
    edit:SetPoint("TOPLEFT", 232, y - 8)
    edit:SetAutoFocus(false)
    edit:SetNumeric(false) -- numeric boxes drop bad text silently; we want the message
    local clear = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    clear:SetSize(28, 24)
    clear:SetPoint("TOPLEFT", 324, y - 8)
    clear:SetText("×")
    local err = label(parent, "", 232, y - 36, "GameFontRedSmall")
    local slot = { button = b, edit = edit, clear = clear, err = err }
    Settings_.slots[key] = slot

    function slot.Update()
        local id = ns.db[key]
        b.icon:SetTexture(id and ns.Items.Icon(id) or nil)
        b.icon:SetShown(id ~= nil)
        b.plus:SetShown(id == nil) -- empty: "+" (dashed border is part of the template art)
        edit:SetText(id and tostring(id) or "")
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
    local t = label(p, "MCP Pal", 16, -16, "GameFontNormalHuge")
    t:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

    header(p, "DISPLAY", -50)
    local lock = checkbox(p, "Lock position", -76, "locked", function() layout() end)
    label(p, "Scale", 16, -108)
    local s = CreateFrame("Slider", "MCPPalScale", p, "OptionsSliderTemplate")
    s:SetPoint("TOPLEFT", 170, -108)
    s:SetWidth(200)
    s:SetMinMaxValues(50, 200)
    s:SetValueStep(5)
    s:SetObeyStepOnDrag(true)
    local pct = label(p, "", 380, -108)
    s:SetScript("OnValueChanged", function(_, v)
        pct:SetText(v .. "%")
        ns.db.scale = v / 100
        layout()
    end)
    Settings_.scale = s

    label(p, "Opacity", 16, -142)
    local op = CreateFrame("Slider", "MCPPalOpacity", p, "OptionsSliderTemplate")
    op:SetPoint("TOPLEFT", 170, -142)
    op:SetWidth(200)
    op:SetMinMaxValues(0, 100)
    op:SetValueStep(5)
    op:SetObeyStepOnDrag(true)
    local opct = label(p, "", 380, -142)
    op:SetScript("OnValueChanged", function(_, v)
        opct:SetText(v .. "%")
        ns.db.alpha = v / 100
        layout()
    end)
    Settings_.opacity = op
    label(p, "At 0% the frame is invisible but still works: clicks and /click macros go through.", 16, -164,
        "GameFontDisableSmall")

    label(p, "Icon style", 16, -184)
    local radios = {}
    for i, st in ipairs(STYLES) do
        local r = CreateFrame("CheckButton", nil, p, "UIRadioButtonTemplate")
        r:SetPoint("TOPLEFT", 16 + (i - 1) * 120, -206)
        label(p, st[2], 40 + (i - 1) * 120, -210)
        r:SetScript("OnClick", function()
            ns.db.style = st[1]
            for _, o in ipairs(radios) do o.btn:SetChecked(o.key == st[1]) end
            refresh()
        end)
        radios[i] = { btn = r, key = st[1] }
    end
    label(p, "Game icons uses the items' own icons; the others draw MCP Pal's icon set.", 16, -236,
        "GameFontDisableSmall")
    local anim = checkbox(p, "Animated border", -260, "animate", refresh)
    label(p, "Charges", 230, -264)
    local chargeRadios = {}
    for i, o in ipairs({ { "bar", "Bar" }, { "pips", "Pips" } }) do
        local r = CreateFrame("CheckButton", nil, p, "UIRadioButtonTemplate")
        r:SetPoint("TOPLEFT", 290 + (i - 1) * 80, -260)
        label(p, o[2], 314 + (i - 1) * 80, -264)
        r:SetScript("OnClick", function()
            ns.db.chargeStyle = o[1]
            for _, c in ipairs(chargeRadios) do c.btn:SetChecked(c.key == o[1]) end
            refresh()
        end)
        chargeRadios[i] = { btn = r, key = o[1] }
    end
    Settings_.chargeRadios = chargeRadios
    local reset = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    reset:SetSize(120, 24)
    reset:SetPoint("TOPLEFT", 16, -290)
    reset:SetText("Reset position")
    reset:SetScript("OnClick", function() ns.Frame.ResetPosition() end)

    header(p, "GLOW", -330)
    local boss = checkbox(p, "Glow only in boss fights", -356, "bossOnly", refresh)

    header(p, "WEAPONS", -396)
    itemSlot(p, "swapItem", "Swap-in weapon", -422)
    itemSlot(p, "defaultItem", "Default weapon", -486)
    label(p, "Drag a weapon from your bags onto a slot, or type its item ID. The default weapon is only used until "
        .. "MCP Pal has seen you wield another weapon.", 16, -548, "GameFontDisableSmall")

    header(p, "MACROS FOR YOUR BARS", -586)
    label(p, "Use: /click MCPPalUse   Swap: /click MCPPalSwap   Battery: /click MCPPalBattery", 16, -612)
    label(p, "Icons from game-icons.net by Lorc and Delapouite, CC BY 3.0.", 16, -648, "GameFontDisableSmall")

    -- re-read the db every time the panel opens
    p:SetScript("OnShow", function()
        lock:SetChecked(ns.db.locked)
        anim:SetChecked(ns.db.animate)
        boss:SetChecked(ns.db.bossOnly)
        s:SetValue(math.floor(ns.db.scale * 100 + 0.5))
        op:SetValue(math.floor(ns.db.alpha * 100 + 0.5))
        for _, o in ipairs(radios) do o.btn:SetChecked(o.key == ns.db.style) end
        for _, o in ipairs(chargeRadios) do o.btn:SetChecked(o.key == ns.db.chargeStyle) end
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
end

SlashCmdList["MCPPAL"] = function(msg)
    if type(msg) == "string" and msg:lower():match("^%s*status") then return status() end
    Settings.OpenToCategory(Settings_.categoryID)
end
