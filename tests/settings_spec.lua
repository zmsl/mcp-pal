dofile("tests/wow_stub.lua")
local ns = {}
loadfile("src/MCPPal/Core.lua")("MCPPal", ns)
local hub = StubGame.frames[#StubGame.frames]
for _, f in ipairs({ "Logic", "Items", "Icons", "Buttons", "Frame", "Settings" }) do
    loadfile("src/MCPPal/" .. f .. ".lua")("MCPPal", ns)
end

local syncs
local function has(t, v) for _, x in ipairs(t) do if x == v then return true end end end
local function setup()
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
        assert.truthy(StubGame.chat[#StubGame.chat - 1]:find("swap-in 9449, equipped true, charges nil", 1, true))
        local glow = StubGame.chat[#StubGame.chat]
        assert.truthy(glow:find("glow: combat false (only true), boss false (only true)", 1, true))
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
    it("scale slider writes db as a fraction", function()
        ns.Settings.scale.scripts.OnValueChanged(ns.Settings.scale, 150)
        assert.equal(1.5, ns.db.scale)
    end)
end)
