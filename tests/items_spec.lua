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
