dofile("tests/wow_stub.lua")
local ns = { db = { swapItem = 9449 }, state = { onSwapIn = false, usedAt = nil, usedSinceEquip = false, back = {} } }
loadfile("src/MCPPal/Logic.lua")("MCPPal", ns)
loadfile("src/MCPPal/Items.lua")("MCPPal", ns)
local I, G = ns.Items, StubGame

before_each(function()
    G.inCombat = false
    G.inv, G.invTooltip, G.bags, G.bagTooltip, G.counts, G.itemInfo = {}, {}, {}, {}, {}, {}
    G.encounter = false
    ns.state = { onSwapIn = false, usedAt = nil, usedSinceEquip = false, back = {} }
end)

describe("ReadCharges", function()
    it("reads the equipped item", function()
        G.inv[16], G.invTooltip[16] = 9449, { "3 Charges" }
        assert.equal(3, I.ReadCharges(9449))
    end)
    it("reads the first bag slot holding it", function()
        G.bags[2] = { [5] = 9449 }
        G.bagTooltip["2:5"] = { "No charges" }
        assert.equal(0, I.ReadCharges(9449))
    end)
    it("skips secret lines but parses the rest", function()
        G.inv[16], G.invTooltip[16] = 9449, { SECRET, "2 Charges" }
        assert.equal(2, I.ReadCharges(9449))
    end)
    it("treats a secret tooltip as no data", function()
        G.inv[16], G.invTooltip[16] = 9449, SECRET
        assert.is_nil(I.ReadCharges(9449))
    end)
end)

describe("secret reads", function()
    it("MainHand is nil and Refresh stays quiet", function()
        G.inv[16] = SECRET
        assert.is_nil(I.MainHand())
        assert.has_no.errors(I.Refresh)
        assert.is_false(ns.state.onSwapIn)
    end)
    it("BossFight is nil when secret", function()
        G.encounter = SECRET
        assert.is_nil(I.BossFight())
    end)
    it("BatteryCount is 0 when secret", function()
        G.counts[274048] = SECRET
        assert.equal(0, I.BatteryCount())
    end)
end)

describe("Shape and Icon", function()
    it("maps class info and returns the icon", function()
        G.itemInfo[5] = { icon = 77, classID = 2, subClassID = 10 }
        assert.equal("staff", I.Shape(5))
        assert.equal(77, I.Icon(5))
    end)
end)

describe("Refresh", function()
    it("a charge spent while equipped counts as a use (own macro or keybind)", function()
        G.now = 100
        G.inv[16], G.invTooltip[16] = 9449, { "3 Charges" }
        I.Refresh()
        G.now = 110
        G.invTooltip[16] = { "2 Charges" }
        I.Refresh()
        assert.equal(110, ns.state.usedAt)
        assert.is_true(ns.state.usedSinceEquip)
    end)
    it("a charge drop right after a Use click is not counted twice", function()
        G.now = 100
        G.inv[16], G.invTooltip[16] = 9449, { "3 Charges" }
        I.Refresh()
        I.MarkUsed()
        G.now = 101
        G.invTooltip[16] = { "2 Charges" }
        I.Refresh()
        assert.equal(100, ns.state.usedAt)
    end)
    it("saves back out of combat when not on the swap-in", function()
        G.inv[16], G.inv[17] = 111, 222
        I.Refresh()
        assert.same({ main = 111, off = 222 }, ns.state.back)
    end)
    it("keeps the old back in combat", function()
        ns.state.back = { main = 1, off = 2 }
        G.inCombat = true
        G.inv[16], G.inv[17] = 111, 222
        I.Refresh()
        assert.same({ main = 1, off = 2 }, ns.state.back)
    end)
    it("resets use on the change to the swap-in", function()
        ns.state.usedAt, ns.state.usedSinceEquip = 5, true
        G.inv[16], G.invTooltip[16] = 9449, { "3 Charges" }
        I.Refresh()
        assert.is_true(ns.state.onSwapIn)
        assert.is_nil(ns.state.usedAt)
        assert.is_false(ns.state.usedSinceEquip)
        assert.equal(3, ns.state.charges)
    end)
    it("keeps back when the main hand is empty", function()
        G.inv[16], G.inv[17] = 111, 222
        I.Refresh()
        G.inv[16] = nil
        I.Refresh()
        assert.same({ main = 111, off = 222 }, ns.state.back)
    end)
    it("a secret main hand does not flip state", function()
        G.inv[16], G.invTooltip[16] = 9449, { "3 Charges" }
        I.Refresh()
        ns.state.usedAt, ns.state.usedSinceEquip = 5, true
        G.inv[16] = SECRET
        I.Refresh()
        assert.is_true(ns.state.onSwapIn)
        assert.equal(5, ns.state.usedAt)
        assert.is_true(ns.state.usedSinceEquip)
    end)
    describe("secret main hand follows the Swap button (Ruling J)", function()
        local attrs
        before_each(function()
            attrs = {}
            _G.MCPPalSwap = { GetAttribute = function(_, k) return attrs[k] end }
            G.inv[16] = SECRET
        end)
        after_each(function() _G.MCPPalSwap = nil end)
        it("mcp-on true: onSwapIn true and the equip reset applies once", function()
            ns.state.usedAt, ns.state.usedSinceEquip, ns.state.charges = 5, true, 3
            attrs["mcp-on"] = true
            I.Refresh()
            assert.is_true(ns.state.onSwapIn)
            assert.is_nil(ns.state.usedAt)
            assert.is_false(ns.state.usedSinceEquip)
            assert.is_nil(ns.state.charges)
            ns.state.usedAt = 7
            I.Refresh()
            assert.equal(7, ns.state.usedAt)
        end)
        it("mcp-on unset: onSwapIn false", function()
            ns.state.onSwapIn = true
            I.Refresh()
            assert.is_false(ns.state.onSwapIn)
        end)
        it("no button yet: onSwapIn unchanged", function()
            _G.MCPPalSwap = nil
            ns.state.onSwapIn = true
            I.Refresh()
            assert.is_true(ns.state.onSwapIn)
        end)
    end)
    it("updates back in place", function()
        local back = ns.state.back
        G.inv[16], G.inv[17] = 111, 222
        I.Refresh()
        assert.equal(back, ns.state.back)
        assert.same({ main = 111, off = 222 }, back)
    end)
    it("a secret main hand makes charges unknown but keeps usedAt", function()
        G.inv[16], G.invTooltip[16] = 9449, { "3 Charges" }
        I.Refresh()
        ns.state.usedAt = 5
        G.inv[16] = SECRET
        I.Refresh()
        assert.is_true(ns.state.onSwapIn)
        assert.is_nil(ns.state.charges)
        assert.equal(5, ns.state.usedAt)
    end)
end)

describe("UseCooldown", function()
    local cd = function() return { I.UseCooldown() } end
    before_each(function() G.invCd, G.now = {}, 150 end)
    it("a plain game read on the swap-in wins", function()
        ns.state.onSwapIn, ns.state.lastUseAt = true, 140
        G.invCd[16] = { 50, 175, 1 }
        assert.same({ 50, 175 }, cd())
    end)
    it("a plain idle read means ready, whatever the model says", function()
        ns.state.onSwapIn, ns.state.lastUseAt = true, 140
        assert.same({}, cd())
    end)
    it("the global cooldown is not the item cooldown", function()
        ns.state.onSwapIn, ns.state.equipAt = true, 10
        G.invCd[16] = { 149, 1.5, 1 }
        assert.same({}, cd())
    end)
    it("a secret read falls back to the model", function()
        ns.state.onSwapIn, ns.state.equipAt = true, 140
        G.invCd[16] = { SECRET, SECRET, SECRET }
        assert.same({ 140, 30 }, cd())
    end)
    it("off the swap-in the model gives the use cooldown", function()
        ns.state.onSwapIn, ns.state.lastUseAt = false, 100
        G.invCd[16] = { 0, 0, 1 }
        assert.same({ 100, 180 }, cd())
    end)
    it("equipping the swap-in records the time; the last use survives it", function()
        G.inv[16], G.invTooltip[16], ns.state.lastUseAt = 9449, { "2 Charges" }, 120
        I.Refresh()
        assert.equal(150, ns.state.equipAt)
        assert.equal(120, ns.state.lastUseAt)
    end)
end)

describe("CountUse", function()
    before_each(function()
        G.afters, G.invCd, G.now = {}, nil, 100
        ns.state.onSwapIn, ns.state.charges = true, 3
    end)
    local function later(t)
        G.now = t
        for _, a in ipairs(G.afters) do a.fn() end
    end
    it("keeps a use when the Pummeler went on its 3 min cooldown", function()
        assert.is_true(I.CountUse())
        assert.equal(I.VERIFY_AFTER, G.afters[1].delay)
        G.invCd = { [16] = { 100, 180, 1 } }
        later(100.6)
        assert.equal(100, ns.state.usedAt)
    end)
    it("takes a use back when the Pummeler plainly never went on its cooldown", function()
        ns.state.usedAt, ns.state.lastUseAt = 20, 20 -- an older use
        assert.is_true(I.CountUse())
        later(100.6) -- still no cooldown: the /use did nothing
        assert.same({ 20, 20, false }, { ns.state.usedAt, ns.state.lastUseAt, ns.state.usedSinceEquip })
        ns.state.usedAt, ns.state.usedSinceEquip = nil, false
        assert.is_true(I.CountUse())
        G.invCd = { [16] = { 70, 180, 1 } } -- an older cooldown, not this press
        later(100.6)
        assert.is_nil(ns.state.usedAt)
    end)
    it("keeps the use when the cooldown read is secret, or a newer use replaced it", function()
        assert.is_true(I.CountUse())
        G.invCd = { [16] = { SECRET, SECRET, 1 } }
        later(100.6)
        assert.equal(100, ns.state.usedAt)
        G.invCd = nil
        G.now = 130
        I.MarkUsed()
        later(130.6)
        assert.equal(130, ns.state.usedAt)
    end)
end)
