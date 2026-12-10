dofile("tests/wow_stub.lua")
local ns = {}
loadfile("src/MCPPal/Core.lua")("MCPPal", ns)
local hub = StubGame.frames[#StubGame.frames]
for _, f in ipairs({ "Logic", "Items", "Icons", "Buttons", "Frame" }) do
    loadfile("src/MCPPal/" .. f .. ".lua")("MCPPal", ns)
end

describe("login in combat (a /reload mid-fight)", function()
    it("builds the secure frame only after combat ends", function()
        StubGame.inCombat, StubGame.errors = true, {}
        hub:Fire("ADDON_LOADED", "MCPPal")
        hub:Fire("PLAYER_LOGIN")
        assert.is_nil(_G.MCPPalUse)
        assert.has_no.errors(function() ns.Frame.Refresh() end)
        StubGame.inCombat = false
        hub:Fire("PLAYER_REGEN_ENABLED")
        assert.is_not_nil(_G.MCPPalUse)
        assert.same({}, StubGame.errors)
    end)
end)
