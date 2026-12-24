dofile("tests/wow_stub.lua")
local ns = {}
loadfile("src/MCPPal/Core.lua")("MCPPal", ns)
local hub = StubGame.frames[#StubGame.frames]
for _, f in ipairs({ "Logic", "Items", "Icons", "Buttons", "Frame", "Sound", "Settings", "Minimap" }) do
    loadfile("src/MCPPal/" .. f .. ".lua")("MCPPal", ns)
end

local syncs
local function has(t, v) for _, x in ipairs(t) do if x == v then return true end end end
local applyShown = ns.Frame.ApplyShown
local function setup()
    ns.Frame.ApplyShown = applyShown
    StubGame.inCombat, StubGame.cursor, StubGame.openedCategory = false, nil, nil
    ns.db = ns.LoadDB(nil)
    syncs = 0
    ns.Buttons.Sync = function() syncs = syncs + 1 end
    ns.Frame.Refresh = function() end
end

describe("SetItem", function()
    before_each(setup)
    it("rejects text and non-positive numbers", function()
        local ok, err = ns.Settings.SetItem("swapItem", "abc")
        assert.is_false(ok)
        assert.equal("Enter an item ID (a number).", err)
        assert.is_false((ns.Settings.SetItem("defaultItem", -3)))
        assert.equal(9449, ns.db.swapItem)
    end)
    it("rejects strings that are not plain digits", function()
        for _, bad in ipairs({ "0x10", "1e3", " 5", "5.0", "-4" }) do
            local ok, err = ns.Settings.SetItem("defaultItem", bad)
            assert.is_false(ok)
            assert.equal("Enter an item ID (a number).", err)
        end
        assert.is_nil(ns.db.defaultItem)
    end)
    it("refreshes the item state before syncing", function()
        local order = {}
        local refresh, sync = ns.Items.Refresh, ns.Buttons.Sync
        ns.Items.Refresh = function() order[#order + 1] = "items" end
        ns.Buttons.Sync = function() order[#order + 1] = "sync" end
        ns.Settings.SetItem("defaultItem", 12)
        ns.Items.Refresh, ns.Buttons.Sync = refresh, sync
        assert.same({ "items", "sync" }, order)
    end)
    it("stores a numeric string", function()
        assert.is_true(ns.Settings.SetItem("defaultItem", "12345"))
        assert.equal(12345, ns.db.defaultItem)
    end)
    it("nil clears; swapItem falls back to the Pummeler", function()
        ns.db.swapItem, ns.db.defaultItem = 777, 5
        ns.Settings.SetItem("swapItem", nil)
        ns.Settings.SetItem("defaultItem", nil)
        assert.equal(9449, ns.db.swapItem)
        assert.is_nil(ns.db.defaultItem)
    end)
    it("in combat stores at once, queues a sync, and syncs only after combat", function()
        local keys, real = {}, ns.RunOutOfCombat
        ns.RunOutOfCombat = function(key, fn) keys[#keys + 1] = key; return real(key, fn) end
        StubGame.inCombat = true
        ns.Settings.SetItem("swapItem", 555)
        ns.RunOutOfCombat = real
        assert.equal(555, ns.db.swapItem)
        assert.is_true(has(keys, "sync"))
        assert.equal(0, syncs)
        StubGame.inCombat = false
        hub:Fire("PLAYER_REGEN_ENABLED")
        assert.is_true(syncs >= 1)
    end)
end)

describe("panel", function()
    before_each(function()
        setup()
        hub:Fire("PLAYER_LOGIN")
    end)
    it("registers the category and /mcppal opens it", function()
        assert.equal("MCP Pal", StubGame.registered[1].name)
        assert.equal(42, ns.Settings.categoryID)
        SlashCmdList.MCPPAL()
        assert.equal(42, StubGame.openedCategory)
    end)
    it("/mcppal status prints the stored state next to a fresh read", function()
        StubGame.chat, StubGame.openedCategory = {}, nil
        ns.state.onSwapIn, ns.state.charges = true, nil
        SlashCmdList.MCPPAL(" Status")
        assert.is_nil(StubGame.openedCategory)
        assert.truthy(StubGame.chat[#StubGame.chat - 2]:find("swap-in 9449, equipped true, charges nil", 1, true))
        local glow = StubGame.chat[#StubGame.chat - 1]
        assert.truthy(glow:find("glow: combat false (only true), boss false (only true)", 1, true))
        assert.truthy(StubGame.chat[#StubGame.chat]:find(
            "layout: middle use, sizes 56/32, spacing 8, zoom 0%; show in anywhere (here true)", 1, true))
    end)
    it("a dragged item sets the slot and clears the cursor", function()
        StubGame.cursor = { "item", 1234 }
        ns.Settings.slots.defaultItem.button.scripts.OnReceiveDrag()
        assert.equal(1234, ns.db.defaultItem)
        assert.is_nil(StubGame.cursor)
    end)
    it("a dragged spell changes nothing", function()
        StubGame.cursor = { "spell", 1 }
        ns.Settings.slots.defaultItem.button.scripts.OnReceiveDrag()
        assert.is_nil(ns.db.defaultItem)
        assert.is_not_nil(StubGame.cursor)
    end)
    it("the edit box applies on Enter and shows the error", function()
        local s = ns.Settings.slots.swapItem
        s.edit.text = "oops"
        s.edit.scripts.OnEnterPressed(s.edit)
        assert.equal("Enter an item ID (a number).", s.err.text)
        s.edit.text = "321"
        s.edit.scripts.OnEnterPressed(s.edit)
        assert.equal(321, ns.db.swapItem)
        assert.equal("", s.err.text)
    end)
    it("the clear button resets", function()
        ns.db.defaultItem = 5
        ns.Settings.slots.defaultItem.clear.scripts.OnClick()
        assert.is_nil(ns.db.defaultItem)
    end)
    it("opacity slider writes db as a fraction, down to 0, and the frame takes it", function()
        ns.Settings.opacity.scripts.OnValueChanged(ns.Settings.opacity, 0)
        assert.equal(0, ns.db.alpha)
        ns.Settings.opacity.scripts.OnValueChanged(ns.Settings.opacity, 40)
        assert.equal(0.4, ns.db.alpha)
        assert.equal(0.4, ns.Frame.parts.frame.alpha)
    end)
    it("icon style tiles pick the style and mark the chosen one", function()
        local tiles = ns.Settings.styleTiles
        assert.equal(5, #tiles)
        tiles[2].scripts.OnClick()
        assert.equal("plain", ns.db.style)
        assert.is_true(tiles[2].sel)
        assert.is_false(tiles[4].sel)
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\plain\\mcp", tiles[2].icon.texture)
    end)
    it("the Game tile shows the swap-in weapon's own icon", function()
        ns.Settings.styleTiles.paint()
        assert.equal(134400, ns.Settings.styleTiles[1].icon.texture)
        StubGame.itemInfo = { [9449] = { icon = 555 } }
        ns.Settings.styleTiles.paint()
        assert.equal(555, ns.Settings.styleTiles[1].icon.texture)
    end)
    it("charge tiles pick Bar or Pips", function()
        local tiles = ns.Settings.chargeTiles
        tiles[2].scripts.OnClick()
        assert.equal("pips", ns.db.chargeStyle)
        assert.is_true(tiles[2].sel and not tiles[1].sel)
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\preview_bar", tiles[1].icon.texture)
    end)
    it("the panel scrolls one content frame tall enough for every row", function()
        local scroll
        for _, f in ipairs(StubGame.frames) do if f.template == "UIPanelScrollFrameTemplate" then scroll = f end end
        assert.is_not_nil(scroll.child)
        assert.is_true(scroll.child.h > 600)
    end)
    it("the swap-in row shows the weapon's name; the panel carries no credit or hint lines", function()
        StubGame.itemNames = { [9449] = "Manual Crowd Pummeler" }
        ns.Settings.slots.swapItem.Update()
        assert.equal("Manual Crowd Pummeler", ns.Settings.slots.swapItem.name.text)
        for _, f in ipairs(StubGame.frames) do
            assert.is_nil(tostring(f.text or ""):find("game-icons", 1, true))
        end
    end)
    it("side icon choice stores top/middle/bottom and moves the icons", function()
        local c = ns.Settings.sideChoice
        assert.equal(3, #c)
        c[1].scripts.OnClick()
        assert.equal("top", ns.db.sideAlign)
        assert.is_true(c[1].sel and not c[2].sel)
        assert.equal("TOP", ns.Frame.parts.swap.point[1])
    end)
    it("the Cooldown numbers checkbox stores the option", function()
        ns.Settings.cdNumbers.checked = false
        ns.Settings.cdNumbers.scripts.OnClick(ns.Settings.cdNumbers)
        assert.is_false(ns.db.cdNumbers)
    end)
    it("the panel has the new rows: minimap, Show Use, both alerts", function()
        ns.Settings.minimap.checked = false
        ns.Settings.minimap.scripts.OnClick(ns.Settings.minimap)
        assert.is_false(ns.db.minimap)
        assert.is_false(_G.MCPPalMinimapButton.shown)
        ns.Settings.showUse.checked = false
        ns.Settings.showUse.scripts.OnClick(ns.Settings.showUse)
        assert.is_false(ns.Frame.parts.use.shown)
        ns.Settings.warn.checked = false
        ns.Settings.warn.scripts.OnClick(ns.Settings.warn)
        assert.is_false(ns.db.warn)
        ns.Settings.warnSize.scripts.OnValueChanged(ns.Settings.warnSize, 150)
        assert.equal(1.5, ns.db.alertScale)
        assert.equal(1.5, _G.MCPPalAlert.scale)
    end)
    it("the panel carries no hint lines beyond the weapons one", function()
        local hints = 0
        for _, f in ipairs(StubGame.frames) do
            for _, k in pairs(f) do
                if type(k) == "table" and k.kind == "FontString" and type(k.text) == "string"
                    and k.text:find("macros still work", 1, true) then hints = hints + 1 end
            end
        end
        assert.equal(0, hints)
    end)
    it("the sound rows pick and play a sound; the text and sound boxes store their options", function()
        StubGame.sounds = {}
        local rows = ns.Settings.soundRows
        assert.same({ 3, 3 }, { #rows[1], #rows[2] })
        rows[2][1].scripts.OnClick() -- Siren
        assert.equal("siren", ns.db.soundChoice)
        assert.is_true(rows[2][1].sel and not rows[1][1].sel)
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\sounds\\siren.ogg", StubGame.sounds[1][2])
        for _, k in ipairs({ "swapText", "textCountdown", "sound", "warnSound" }) do
            ns.Settings[k].checked = false
            ns.Settings[k].scripts.OnClick(ns.Settings[k])
            assert.is_false(ns.db[k])
        end
        ns.Settings.textSize.scripts.OnValueChanged(ns.Settings.textSize, 200)
        assert.equal(2, ns.db.textScale)
    end)
    it("the panel opens with the note on how the countdown starts in combat", function()
        local note = ns.Settings.note.text
        assert.truthy(note:find("/click MCPPalUse LeftButton 0", 1, true) and note:find("/mcppal start", 1, true))
    end)
    it("the macros can be selected to copy, and an edit puts them back", function()
        local box = ns.Settings.codes.oneKey.edit
        assert.equal("#showtooltip Manual Crowd Pummeler\n/equip Manual Crowd Pummeler\n/use Manual Crowd Pummeler"
            .. "\n/mcppal start", box.text)
        box.scripts.OnEditFocusGained(box)
        assert.same({}, box.highlight) -- all selected
        box.text = "/cast Moonfire"
        box.scripts.OnTextChanged(box, true)
        assert.equal("/click MCPPalUse LeftButton 0", ns.Settings.codes.use.edit.text)
        assert.truthy(box.text:find("/equip Manual Crowd Pummeler", 1, true))
        assert.equal("/mcppal start", ns.Settings.codes.start.edit.text)
    end)
    it("/mcppal start counts a use, not the panel; /mcppal testsound plays the chime", function()
        local real, n = ns.Sound.Start, 0
        ns.Sound.Start = function() n = n + 1 end
        StubGame.openedCategory = nil
        SlashCmdList.MCPPAL("start")
        ns.Sound.Start = real
        assert.equal(1, n)
        assert.is_nil(StubGame.openedCategory)
        StubGame.sounds = {}
        SlashCmdList.MCPPAL("testsound")
        assert.equal(SOUNDKIT.READY_CHECK, StubGame.sounds[1][2])
        assert.is_nil(StubGame.openedCategory)
    end)
    it("/mcppal testwarn runs the alert test, not the panel", function()
        local real, n = ns.Frame.TestAlert, 0
        ns.Frame.TestAlert = function() n = n + 1 end
        StubGame.openedCategory = nil
        SlashCmdList.MCPPAL(" TestWarn")
        ns.Frame.TestAlert = real
        assert.equal(1, n)
        assert.is_nil(StubGame.openedCategory)
    end)
    it("minimap button: left-click opens the options, right-click toggles the lock", function()
        local b = _G.MCPPalMinimapButton
        StubGame.openedCategory = nil
        b.scripts.OnClick(b, "LeftButton")
        assert.equal(42, StubGame.openedCategory)
        local was = ns.db.locked
        b.scripts.OnClick(b, "RightButton")
        assert.equal(not was, ns.db.locked)
    end)
    it("scale slider writes db as a fraction", function()
        ns.Settings.scale.scripts.OnValueChanged(ns.Settings.scale, 150)
        assert.equal(1.5, ns.db.scale)
    end)
    it("Show in stores the choice and hides the frame outside a group", function()
        ns.Frame.Refresh, ns.Frame.ApplyShown = function() end, function() end
        StubGame.raid, StubGame.group, StubGame.instance = false, false, "none"
        local c = ns.Settings.showIn
        assert.equal(3, #c)
        c[3].scripts.OnClick()
        assert.equal("raid", ns.db.showIn)
        assert.is_false(ns.state.here)
        c[1].scripts.OnClick()
        assert.is_true(ns.state.here)
    end)
    it("Middle button and the size sliders store whole pixels and move the buttons", function()
        ns.Settings.middle[2].scripts.OnClick()
        assert.equal("swap", ns.db.middle)
        assert.equal("CENTER", ns.Frame.parts.swap.point[1])
        assert.equal(ns.Frame.parts.frame, ns.Frame.parts.swap.point[2])
        ns.Settings.bigSize.scripts.OnValueChanged(ns.Settings.bigSize, 63.9999)
        assert.equal(64, ns.db.bigSize)
        assert.equal(64, ns.Frame.parts.swap.w)
        ns.Settings.smallSize.scripts.OnValueChanged(ns.Settings.smallSize, 40)
        ns.Settings.spacing.scripts.OnValueChanged(ns.Settings.spacing, 4)
        assert.equal(40, ns.Frame.parts.use.w)
        assert.equal(-(32 + 4 + 20), ns.Frame.parts.use.point[4])
    end)
    it("Icon zoom stores the percent and is enabled only for the Game style", function()
        ns.Settings.zoom.scripts.OnValueChanged(ns.Settings.zoom, 12)
        assert.equal(12, ns.db.zoom)
        ns.db.style = "engraved"
        local panel
        for _, f in ipairs(StubGame.frames) do if f.scripts.OnShow and f.kind == "Frame" then panel = f end end
        panel.scripts.OnShow()
        assert.is_false(ns.Settings.zoom.enabled)
        ns.Settings.styleTiles[1].scripts.OnClick() -- Game
        assert.equal("game", ns.db.style)
        assert.is_true(ns.Settings.zoom.enabled)
    end)
end)
