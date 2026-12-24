dofile("tests/wow_stub.lua")
local ns
local G = StubGame

local function snippet(self, down)
    local fn = assert(loadstring("local self, button, down = ...\n" .. ns.Buttons.SWAP_SNIPPET))
    return fn(self, "LeftButton", down)
end
local function release(btn) snippet(btn, false); btn.hooks.PostClick(btn, "LeftButton", false) end

before_each(function()
    G.inCombat, G.chat, G.frames, G.wraps, G.bags, G.counts, G.itemNames = false, {}, {}, {}, {}, {}, {}
    for _, n in ipairs({ "MCPPalUse", "MCPPalSwap", "MCPPalBattery" }) do _G[n] = nil end
    ns = { db = { swapItem = 9449 },
        state = { onSwapIn = false, usedAt = nil, usedSinceEquip = false, back = {}, charges = nil } }
    ns.Print = function(m) G.chat[#G.chat + 1] = m end
    ns.RunOutOfCombat = function(_, fn) fn() end
    loadfile("src/MCPPal/Logic.lua")("MCPPal", ns)
    loadfile("src/MCPPal/Items.lua")("MCPPal", ns)
    loadfile("src/MCPPal/Buttons.lua")("MCPPal", ns)
end)

describe("Create", function()
    it("builds the three secure buttons", function()
        local b = ns.Buttons.Create("parent")
        assert.equal("MCPPalUse", b.use.name)
        assert.equal("SecureActionButtonTemplate", b.use.template)
        assert.equal("/use 16", b.use:GetAttribute("macrotext"))
        assert.equal("macro", b.use:GetAttribute("type"))
        assert.equal("/use item:274048", b.battery:GetAttribute("macrotext"))
        assert.equal("macro", b.swap:GetAttribute("type"))
        for _, f in pairs(b) do
            assert.is_false(f:GetAttribute("useOnKeyDown"))
            assert.same({ "AnyUp", "AnyDown" }, f.clicks)
        end
    end)
    it("reuses frames and wraps once", function()
        local a = ns.Buttons.Create("p")
        local b = ns.Buttons.Create("p")
        assert.equal(a.swap, b.swap)
        assert.equal(1, #G.wraps)
        assert.equal("OnClick", G.wraps[1].script)
        assert.equal(ns.Buttons.SWAP_SNIPPET, G.wraps[1].snippet)
    end)
end)

describe("SWAP_SNIPPET", function()
    it("toggles on each release and ignores presses", function()
        local s = ns.Buttons.Create("p").swap
        s:SetAttribute("text-mcp", "A"); s:SetAttribute("text-back", "B")
        snippet(s, true)
        assert.is_nil(s:GetAttribute("macrotext"))
        snippet(s, false)
        assert.equal("A", s:GetAttribute("macrotext"))
        assert.is_true(s:GetAttribute("mcp-on"))
        snippet(s, nil)
        assert.equal("B", s:GetAttribute("macrotext"))
        assert.is_nil(s:GetAttribute("mcp-on"))
    end)
end)

describe("cast on key down", function()
    after_each(function() G.cvars = {} end)
    it("a /click without its down argument is a press then: no toggle, no countdown", function()
        G.cvars.ActionButtonUseKeyDown = true
        local b = ns.Buttons.Create("p")
        ns.Buttons.Sync()
        local s, u = b.swap, b.use
        assert.is_true(s:GetAttribute("mcp-keydown"))
        s:SetAttribute("text-mcp", "A"); s:SetAttribute("text-back", "B")
        snippet(s, nil)
        assert.is_nil(s:GetAttribute("macrotext"))
        ns.state.onSwapIn, ns.state.charges, G.now = true, 2, 100
        u.hooks.PostClick(u, "LeftButton", nil)
        assert.is_nil(ns.state.usedAt)
    end)
    it("\"LeftButton 0\" (down false) is a release: it toggles and counts", function()
        G.cvars.ActionButtonUseKeyDown = true
        local b = ns.Buttons.Create("p")
        ns.Buttons.Sync()
        b.swap:SetAttribute("text-mcp", "A"); b.swap:SetAttribute("text-back", "B")
        snippet(b.swap, false)
        assert.equal("A", b.swap:GetAttribute("macrotext"))
        ns.state.onSwapIn, ns.state.charges, G.now = true, 2, 100
        b.use.hooks.PostClick(b.use, "LeftButton", false)
        assert.equal(100, ns.state.usedAt)
    end)
    it("cast on key up, down nil is a release", function()
        assert.is_true(ns.Buttons.IsRelease(nil))
        assert.is_true(ns.Buttons.IsRelease(false))
        assert.is_false(ns.Buttons.IsRelease(true))
    end)
end)

describe("Sync", function()
    it("sets equip texts from state", function()
        local s = ns.Buttons.Create("p").swap
        ns.state.back = { main = 111 }
        ns.Buttons.Sync()
        assert.equal("/equip item:9449", s:GetAttribute("text-mcp"))
        assert.equal("/equip item:111", s:GetAttribute("text-back"))
        assert.is_nil(s:GetAttribute("mcp-on"))
    end)
    it("includes the off hand and mcp-on", function()
        local s = ns.Buttons.Create("p").swap
        ns.state.back = { main = 111, off = 222 }
        ns.state.onSwapIn = true
        ns.Buttons.Sync()
        assert.equal("/equip item:111\n/equipslot 17 item:222", s:GetAttribute("text-back"))
        assert.is_true(s:GetAttribute("mcp-on"))
    end)
    it("falls back to the default weapon, then to empty", function()
        local s = ns.Buttons.Create("p").swap
        ns.db.defaultItem = 555
        ns.Buttons.Sync()
        assert.equal("/equip item:555", s:GetAttribute("text-back"))
        ns.db.defaultItem = nil
        ns.Buttons.Sync()
        assert.equal("", s:GetAttribute("text-back"))
    end)
end)

describe("Swap PostClick", function()
    it("says when there is nothing to swap back to", function()
        local s = ns.Buttons.Create("p").swap
        G.bags[0] = { [1] = 9449 }; G.counts[9449] = 1
        ns.Buttons.Sync()
        release(s) -- to the Pummeler
        assert.equal(0, #G.chat)
        release(s) -- back: nothing known
        assert.equal(1, #G.chat)
        assert.truthy(G.chat[1]:find("No weapon to swap back to yet: set a Default weapon in /mcppal.", 1, true))
    end)
    it("says when the swap-in is not in the bags", function()
        local s = ns.Buttons.Create("p").swap
        ns.state.back = { main = 111 }
        ns.Buttons.Sync()
        release(s)
        assert.truthy(G.chat[1]:find("Swap-in weapon is not in your bags.", 1, true))
        G.itemNames[9449] = "Pummeler"
        release(s); release(s)
        assert.truthy(G.chat[2]:find("Pummeler is not in your bags.", 1, true))
    end)
    it("stays quiet in combat or when the item is in the bags", function()
        local s = ns.Buttons.Create("p").swap
        ns.state.back = { main = 111 }
        ns.Buttons.Sync()
        G.counts[9449] = 1
        release(s)
        G.inCombat = true; release(s); release(s)
        assert.equal(0, #G.chat)
    end)
    it("ignores the press", function()
        local s = ns.Buttons.Create("p").swap
        ns.Buttons.Sync()
        s.hooks.PostClick(s, "LeftButton", true)
        assert.equal(0, #G.chat)
    end)
end)

describe("failed swaps", function()
    it("repeat the message and never run the opposite macro", function()
        local s = ns.Buttons.Create("p").swap
        ns.state.back = { main = 111 }
        ns.Buttons.Sync()
        release(s); release(s)
        assert.equal(2, #G.chat)
        assert.equal("/equip item:9449", s:GetAttribute("macrotext"))
    end)
    it("keep the toggle on the Pummeler when there is no back weapon", function()
        local s = ns.Buttons.Create("p").swap
        G.counts[9449] = 1
        ns.state.onSwapIn = true
        ns.Buttons.Sync()
        release(s); release(s)
        assert.equal(2, #G.chat)
        assert.equal("", s:GetAttribute("macrotext"))
        assert.is_true(s:GetAttribute("mcp-on"))
    end)
end)

describe("going back", function()
    it("says when the back weapon is not in the bags and keeps the toggle on the Pummeler", function()
        local s = ns.Buttons.Create("p").swap
        G.counts[9449] = 1
        ns.state.back, ns.state.onSwapIn = { main = 111 }, true
        G.itemNames[111] = "Old Staff"
        ns.Buttons.Sync()
        release(s) -- toggled back; 111 is not in the bags
        assert.truthy(G.chat[1]:find("Old Staff is not in your bags.", 1, true))
        assert.is_true(s:GetAttribute("mcp-on"))
        release(s)
        assert.equal(2, #G.chat)
    end)
    it("names an unknown back weapon generically", function()
        local s = ns.Buttons.Create("p").swap
        G.counts[9449] = 1
        ns.state.back, ns.state.onSwapIn = { main = 111 }, true
        ns.Buttons.Sync()
        release(s)
        assert.truthy(G.chat[1]:find("Your weapon is not in your bags.", 1, true))
    end)
    it("is quiet when the back weapon is in the bags", function()
        local s = ns.Buttons.Create("p").swap
        G.counts[111] = 1
        ns.state.back, ns.state.onSwapIn = { main = 111 }, true
        ns.Buttons.Sync()
        release(s)
        assert.equal(0, #G.chat)
        assert.is_nil(s:GetAttribute("mcp-on"))
    end)
end)

describe("Use PostClick", function()
    it("starts the countdown on a release with charges", function()
        local u = ns.Buttons.Create("p").use
        ns.state.onSwapIn, ns.state.charges, G.now = true, 2, 100
        u.hooks.PostClick(u, "LeftButton", true)
        assert.is_nil(ns.state.usedAt)
        u.hooks.PostClick(u, "LeftButton", false)
        assert.equal(100, ns.state.usedAt)
        assert.equal(100, ns.state.lastUseAt)
        assert.is_true(ns.state.usedSinceEquip)
    end)
    it("does nothing with 0 charges or off the swap-in", function()
        local u = ns.Buttons.Create("p").use
        ns.state.onSwapIn, ns.state.charges = true, 0
        u.hooks.PostClick(u, "LeftButton", false)
        ns.state.onSwapIn, ns.state.charges = false, 2
        u.hooks.PostClick(u, "LeftButton", false)
        assert.is_nil(ns.state.usedAt)
    end)
    it("a click while the game's cooldown runs (equip lockout or 3 min) starts no countdown", function()
        local u = ns.Buttons.Create("p").use
        ns.state.onSwapIn, ns.state.charges, G.now = true, 2, 100
        for _, cd in ipairs({ { 95, 30, 1 }, { 50, 180, 1 } }) do
            G.invCd = { [16] = cd }
            u.hooks.PreClick(u, "LeftButton", false)
            u.hooks.PostClick(u, "LeftButton", false)
            assert.is_nil(ns.state.usedAt)
        end
        G.invCd = nil -- ready: the click counts
        u.hooks.PreClick(u, "LeftButton", false)
        u.hooks.PostClick(u, "LeftButton", false)
        assert.equal(100, ns.state.usedAt)
    end)
    it("counts in combat with the main hand read secret, taking the Pummeler as equipped", function()
        local u = ns.Buttons.Create("p").use
        G.inv, G.now, G.invCd = { [16] = SECRET }, 100, nil
        u.hooks.PreClick(u, "LeftButton", false)
        u.hooks.PostClick(u, "LeftButton", false)
        assert.equal(100, ns.state.usedAt)
        assert.is_true(ns.state.onSwapIn and ns.state.assumeOn)
        G.inv = {}
    end)
    it("not the press that only equipped it: a fresh 30 s lockout, or a cooldown already running", function()
        local u = ns.Buttons.Create("p").use
        G.inv, G.now = { [16] = SECRET }, 100
        for _, cd in ipairs({ { 100, 30, 1 }, { 60, 180, 1 } }) do
            G.invCd = { [16] = cd }
            u.hooks.PostClick(u, "LeftButton", false)
            assert.is_nil(ns.state.usedAt)
        end
        G.invCd = { [16] = { 100, 180, 1 } } -- the 3 min cooldown this click started: it fired
        u.hooks.PostClick(u, "LeftButton", false)
        assert.equal(100, ns.state.usedAt)
        G.inv, G.invCd = {}, nil
    end)
    it("refreshes the frame when present", function()
        local u, n = ns.Buttons.Create("p").use, 0
        ns.Frame = { Refresh = function() n = n + 1 end }
        ns.state.onSwapIn = true
        u.hooks.PostClick(u, "LeftButton", nil)
        assert.equal(1, n)
    end)
end)
