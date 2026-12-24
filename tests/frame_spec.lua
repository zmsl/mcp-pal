dofile("tests/wow_stub.lua")
local ns = {}
loadfile("src/MCPPal/Core.lua")("MCPPal", ns)
local hub = StubGame.frames[#StubGame.frames]
for _, f in ipairs({ "Logic", "Items", "Icons", "Buttons", "Frame" }) do
    loadfile("src/MCPPal/" .. f .. ".lua")("MCPPal", ns)
end
local PUMMELER = 9449

local P
local function setup()
    StubGame.inCombat, StubGame.now, StubGame.errors = false, 100, {}
    StubGame.inv, StubGame.invTexture, StubGame.invTooltip, StubGame.counts = {}, {}, {}, {}
    StubGame.itemInfo = { [274048] = { icon = 777 }, [1234] = { icon = 5, classID = 2, subClassID = 10 } }
    StubGame.itemNames = { [PUMMELER] = "Manual Crowd Pummeler", [1234] = "Old Staff" }
    StubGame.encounter = false
    ns.state.onSwapIn, ns.state.usedAt, ns.state.usedSinceEquip = false, nil, false
    ns.state.charges, ns.state.back, ns.state.boss, ns.state.combat = nil, {}, nil, true
    ns.db = ns.LoadDB(nil)
    StubGame.raid, StubGame.group, StubGame.instance = false, false, "none"
    ns.state.here, ns.state.alertTestUntil = true, nil
    hub:Fire("ADDON_LOADED", "Other")
    P = ns.Frame.Create()
    ns.Frame.ApplyLayout()
end

local function pipsFilled()
    local n = 0
    for _, p in ipairs(P.pips) do if p.shown and tostring(p.texture):find("_full$") then n = n + 1 end end
    return n
end

describe("Refresh icons", function()
    before_each(setup)
    it("engraved + staff main hand uses the engraved staff icon", function()
        StubGame.inv[16] = 1234
        ns.Frame.Refresh()
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\engraved\\staff", P.use.icon.texture)
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\engraved\\swap", P.swap.icon.texture)
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\engraved\\battery", P.battery.icon.texture)
    end)
    it("game style uses the main-hand texture and game icons", function()
        ns.db.style = "game"
        StubGame.inv[16], StubGame.invTexture[16] = 1234, 4242
        ns.Frame.Refresh()
        assert.equal(4242, P.use.icon.texture)
        assert.equal(638663, P.swap.icon.texture)
        assert.equal(777, P.battery.icon.texture)
    end)
    it("an unknown weapon type falls back to the main-hand texture", function()
        StubGame.itemInfo[55] = { icon = 9, classID = 2, subClassID = 19 } -- wand
        StubGame.inv[16], StubGame.invTexture[16] = 55, 4243
        ns.Frame.Refresh()
        assert.equal(4243, P.use.icon.texture)
    end)
end)

describe("Refresh state", function()
    before_each(setup)
    it("hides the charges when they are unknown", function()
        ns.state.onSwapIn, ns.state.charges = true, nil
        ns.Frame.Refresh()
        assert.is_false(P.pips[1].shown)
        assert.is_false(P.chargeTab.shown)
    end)
    it("hides the charges off the Pummeler; 0 charges shows three empty slots on the tab", function()
        ns.state.onSwapIn, ns.state.charges = false, 3
        ns.Frame.Refresh()
        assert.is_false(P.pips[1].shown or P.chargeTab.shown)
        ns.state.onSwapIn, ns.state.charges = true, 0
        ns.Frame.Refresh()
        assert.is_true(P.chargeTab.shown and P.pips[3].shown)
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\slot_empty", P.pips[3].texture)
        assert.equal(0, pipsFilled())
    end)
    it("the tab follows the icon style; game icons use the plain tab", function()
        ns.state.onSwapIn, ns.state.charges = true, 2
        ns.Frame.Refresh()
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\engraved\\tab", P.chargeTab.texture)
        ns.db.style = "game"
        ns.Frame.Refresh()
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\plain\\tab", P.chargeTab.texture)
    end)
    it("the Pips setting shows the circles and hides the tab", function()
        ns.state.onSwapIn, ns.state.charges = true, 1
        ns.db.chargeStyle = "pips"
        ns.Frame.Refresh()
        assert.equal(P.dots, P.pips)
        assert.equal(1, pipsFilled())
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\pip_empty", P.dots[2].texture)
        assert.is_false(P.bars[1].shown or P.chargeTab.shown)
        ns.db.chargeStyle = "bar"
        ns.Frame.Refresh()
        assert.is_false(P.dots[1].shown)
        assert.equal(1, pipsFilled())
    end)
    it("the tab is the icon's width and a quarter of its height, tucked under it", function()
        assert.equal(56, P.chargeTab.w)
        assert.equal(14, P.chargeTab.h)
        assert.same({ "TOP", P.use, "BOTTOM", 0, 1 }, P.chargeTab.point)
    end)
    it("fills pips from charges", function()
        ns.state.onSwapIn, ns.state.charges = true, 2
        ns.Frame.Refresh()
        assert.is_true(P.pips[3].shown)
        assert.equal(2, pipsFilled())
    end)
    it("shows the countdown and desaturates Swap while it runs", function()
        ns.state.onSwapIn, ns.state.charges, ns.state.usedAt = true, 3, 100 - 30 + 17.2
        ns.Frame.Refresh()
        assert.equal("18", P.countdown.text)
        assert.is_true(P.swap.icon.desat)
        assert.equal(1, #StubGame.tickers)
        StubGame.now = 200
        StubGame.tickers[1].fn()
        assert.equal("", P.countdown.text)
        assert.is_false(P.swap.icon.desat)
        assert.is_true(StubGame.tickers[1].cancelled)
    end)
    it("desaturates Battery at count 0 and shows the count", function()
        ns.Frame.Refresh()
        assert.is_true(P.battery.icon.desat)
        StubGame.counts[274048] = 3
        ns.Frame.Refresh()
        assert.is_false(P.battery.icon.desat)
        assert.equal("3", P.count.text)
    end)
end)

describe("borders", function()
    before_each(setup)
    it("a ready Pummeler (boss only, boss true) glows Use, not Swap", function()
        ns.state.onSwapIn, ns.state.charges, ns.state.boss = true, 3, true
        ns.Frame.Refresh()
        assert.is_true(P.useBorder.shown)
        assert.is_false(P.swapBorder.shown)
        local a = P.useBorder.alert
        assert.equal("ActionButtonSpellAlertTemplate", a.template)
        assert.is_true(a.ProcStartAnim.playing)
        assert.is_true(a.ProcLoopFlipbook.shown)
        assert.is_false(a.ProcAltGlow.shown)
    end)
    it("animate off shows the game's steady glow and plays nothing", function()
        ns.db.animate = false
        ns.state.onSwapIn, ns.state.charges, ns.state.boss = true, 3, true
        ns.Frame.Refresh()
        local a = P.useBorder.alert
        assert.is_true(P.useBorder.shown)
        assert.is_true(a.ProcAltGlow.shown)
        assert.is_false(a.ProcLoopFlipbook.shown)
        assert.is_falsy(a.ProcStartAnim.playing)
    end)
    it("a refresh while glowing does not restart the burst; hiding stops the loop", function()
        ns.state.onSwapIn, ns.state.charges, ns.state.boss = true, 3, true
        ns.Frame.Refresh()
        local a = P.useBorder.alert
        a.ProcStartAnim.playing, a.ProcLoop.playing = false, true -- the burst has finished into the loop
        ns.Frame.Refresh()
        assert.is_false(a.ProcStartAnim.playing)
        assert.is_true(a.ProcLoop.playing)
        ns.state.usedSinceEquip, ns.state.usedAt = true, 100
        ns.Frame.Refresh()
        assert.is_false(P.useBorder.shown)
        assert.is_false(a.ProcLoop.playing)
    end)
    it("Battery glows for an empty Pummeler with batteries, out of combat and outside boss fights", function()
        ns.state.combat, ns.state.boss, ns.state.charges = false, false, 0
        StubGame.counts = { [274048] = 3 }
        ns.Frame.Refresh()
        assert.is_true(P.batteryBorder.shown)
        StubGame.counts = { [274048] = 0 }
        ns.Frame.Refresh()
        assert.is_false(P.batteryBorder.shown)
    end)
    it("glow is sized as the game sizes it, 1.4x the button", function()
        assert.equal(56 * 1.4, P.useBorder.w)
        assert.equal(32 * 1.4, P.swapBorder.w)
    end)
    it("Swap glows when the Pummeler is out of the weapon slot and boss only is met", function()
        ns.state.boss = true
        ns.Frame.Refresh()
        assert.is_true(P.swapBorder.shown)
        assert.is_false(P.useBorder.shown)
    end)
    it("combat only: the glow follows the combat events", function()
        StubGame.encounter = true -- the Pummeler is in the bags (empty slot): Swap is the button that glows
        hub:Fire("PLAYER_REGEN_ENABLED")
        assert.is_false(ns.state.combat)
        assert.is_false(P.swapBorder.shown)
        hub:Fire("PLAYER_REGEN_DISABLED")
        assert.is_true(ns.state.combat)
        assert.is_true(P.swapBorder.shown)
    end)
    it("with both options off it glows out of combat and outside boss fights", function()
        ns.db.combatOnly, ns.db.bossOnly = false, false
        ns.state.combat, ns.state.onSwapIn, ns.state.charges = false, true, 3
        ns.Frame.Refresh()
        assert.is_true(P.useBorder.shown)
    end)
end)

describe("alert icons", function()
    before_each(setup)
    it("swap-back alert shows and glows once the haste ends, in or out of combat; off hides it", function()
        local A = _G.MCPPalAlert
        ns.state.combat, ns.state.boss = false, false
        ns.state.onSwapIn, ns.state.charges, ns.state.usedSinceEquip, ns.state.usedAt = true, 2, true, 95
        ns.Frame.Refresh()
        assert.is_false(A.shown) -- 25 s of haste left
        ns.state.usedAt = 60
        ns.Frame.Refresh()
        assert.is_true(A.shown)
        assert.is_true(A.glow.shown)
        ns.db.warn = false
        ns.Frame.Refresh()
        assert.is_false(A.shown)
    end)
    it("out-of-charges alert shows at 0 charges; glows only with a battery to use, greys out without", function()
        local B = _G.MCPPalBatteryAlert
        ns.state.charges = 0
        StubGame.counts[274048] = 2
        ns.Frame.Refresh()
        assert.is_true(B.shown)
        assert.is_true(B.glow.shown)
        assert.is_false(B.icon.desat)
        StubGame.counts[274048] = 0
        ns.Frame.Refresh()
        assert.is_true(B.shown)
        assert.is_false(B.glow.shown)
        assert.is_true(B.icon.desat)
        ns.state.charges = 1
        ns.Frame.Refresh()
        assert.is_false(B.shown)
    end)
end)

describe("alert icon art", function()
    before_each(setup)
    it("follows the icon style like the main frame; Game uses the items' own icons", function()
        ns.state.back.main = 1234 -- a staff (classID 2, subClassID 10)
        ns.Frame.TestAlert()
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\engraved\\staff", _G.MCPPalAlert.icon.texture)
        assert.equal("Interface\\AddOns\\MCPPal\\Media\\engraved\\battery", _G.MCPPalBatteryAlert.icon.texture)
        ns.db.style = "game"
        ns.Frame.Refresh()
        assert.equal(5, _G.MCPPalAlert.icon.texture)
        assert.equal(777, _G.MCPPalBatteryAlert.icon.texture)
    end)
end)

describe("alert test", function()
    before_each(setup)
    it("shows both alert icons, glowing, for 5 s, then a timer refresh hides them", function()
        StubGame.counts[274048] = 0 -- even with no battery the test glows
        ns.Frame.TestAlert()
        assert.is_true(_G.MCPPalAlert.shown and _G.MCPPalBatteryAlert.shown)
        assert.is_true(_G.MCPPalBatteryAlert.glow.shown)
        local after = StubGame.afters[#StubGame.afters]
        assert.is_true(after.delay > 5)
        StubGame.now = 100 + after.delay
        after.fn()
        assert.is_false(_G.MCPPalAlert.shown or _G.MCPPalBatteryAlert.shown)
    end)
end)

describe("layout", function()
    before_each(setup)
    it("with all three buttons hidden the frame stays hidden even with a Pummeler", function()
        StubGame.counts[PUMMELER] = 1
        ns.db.showSwap, ns.db.showUse, ns.db.showBattery = false, false, false
        ns.Frame.ApplyLayout()
        hub:Fire("BAG_UPDATE_DELAYED")
        assert.is_false(P.frame.shown)
        ns.db.showUse = true
        ns.Frame.ApplyLayout()
        assert.is_true(P.frame.shown)
        assert.is_false(P.swap.shown)
    end)
    it("hides when the Pummeler is neither equipped nor in the bags; shows when it is", function()
        hub:Fire("BAG_UPDATE_DELAYED")
        assert.is_false(P.frame.shown)
        StubGame.counts[PUMMELER] = 1
        hub:Fire("BAG_UPDATE_DELAYED")
        assert.is_true(P.frame.shown)
        StubGame.counts[PUMMELER] = 0
        StubGame.inv[16] = PUMMELER
        hub:Fire("PLAYER_EQUIPMENT_CHANGED")
        assert.is_true(P.frame.shown)
    end)
    it("unlocked stays shown without the Pummeler, so it can be placed", function()
        ns.db.locked = false
        hub:Fire("BAG_UPDATE_DELAYED")
        assert.is_true(P.frame.shown)
    end)
    it("in combat the frame keeps its state until combat ends", function()
        StubGame.counts[PUMMELER] = 1
        hub:Fire("BAG_UPDATE_DELAYED")
        StubGame.inCombat, StubGame.counts[PUMMELER] = true, 0
        hub:Fire("BAG_UPDATE_DELAYED")
        assert.is_true(P.frame.shown)
        StubGame.inCombat = false
        hub:Fire("PLAYER_REGEN_ENABLED")
        assert.is_false(P.frame.shown)
        assert.same({}, StubGame.errors)
    end)
    it("side icons sit on the Use icon's middle by default, or its top or bottom edge", function()
        assert.same({ "CENTER", P.use, "CENTER", -52, 0 }, P.swap.point)
        assert.same({ "CENTER", P.use, "CENTER", 52, 0 }, P.battery.point)
        ns.db.sideAlign = "top"
        ns.Frame.ApplyLayout()
        assert.same({ "TOP", P.use, "TOP", -52, 0 }, P.swap.point)
        ns.db.sideAlign = "bottom"
        ns.Frame.ApplyLayout()
        assert.same({ "BOTTOM", P.use, "BOTTOM", 52, 0 }, P.battery.point)
    end)
    it("in combat changes nothing until combat ends", function()
        StubGame.inCombat = true
        ns.db.scale = 1.5
        ns.db.point = { "TOP", "TOP", 5, 6 }
        ns.Frame.ApplyLayout()
        assert.not_equal(1.5, P.frame.scale)
        StubGame.inCombat = false
        hub:Fire("PLAYER_REGEN_ENABLED")
        assert.equal(1.5, P.frame.scale)
        assert.same({ "TOP", UIParent, "TOP", 5, 6 }, P.frame.point)
        assert.same({}, StubGame.errors)
    end)
    it("unlocked shows the tab and enables drag; locked hides it", function()
        ns.db.locked = false
        ns.Frame.ApplyLayout()
        assert.is_true(P.tab.shown)
        assert.equal("LeftButton", P.frame.drag)
        ns.db.locked = true
        ns.Frame.ApplyLayout()
        assert.is_false(P.tab.shown)
        assert.is_false(P.outline.shown)
        assert.is_false(P.frame.mouse)
        assert.same({}, StubGame.errors)
    end)
    it("the tab forwards drags to the frame, and only while unlocked", function()
        ns.db.locked = false
        ns.Frame.ApplyLayout()
        assert.is_true(P.tab.mouse)
        assert.equal("LeftButton", P.tab.drag)
        P.tab.scripts.OnDragStart(P.tab)
        assert.is_true(P.frame.moving)
        P.frame.point = { "TOP", UIParent, "TOP", 1, 2 }
        P.tab.scripts.OnDragStop(P.tab)
        assert.is_false(P.frame.moving)
        assert.same({ "TOP", "TOP", 1, 2 }, ns.db.point)
        ns.db.locked = true
        ns.Frame.ApplyLayout()
        assert.is_false(P.tab.mouse)
    end)
    it("dragging saves the point and ResetPosition restores the default", function()
        ns.db.locked = false
        ns.Frame.ApplyLayout()
        P.frame.point = { "TOPLEFT", UIParent, "TOPLEFT", 10, 20 }
        P.frame.scripts.OnDragStop(P.frame)
        assert.same({ "TOPLEFT", "TOPLEFT", 10, 20 }, ns.db.point)
        ns.Frame.ResetPosition()
        assert.same({ "CENTER", "CENTER", 0, -180 }, ns.db.point)
        assert.same({ "CENTER", UIParent, "CENTER", 0, -180 }, P.frame.point)
    end)
end)

describe("secret main-hand reads", function()
    before_each(setup)
    it("keep the last centre texture instead of the fallback", function()
        StubGame.inv[16] = 1234
        ns.Frame.Refresh()
        local before = P.use.icon.texture
        StubGame.inv[16] = SECRET
        P.use.icon.texture = nil
        ns.Frame.Refresh()
        assert.equal(before, P.use.icon.texture)
    end)
    it("an empty main hand still falls back", function()
        StubGame.inv[16] = 1234
        ns.Frame.Refresh()
        StubGame.inv[16] = nil
        ns.Frame.Refresh()
        assert.equal(134400, P.use.icon.texture)
    end)
end)

describe("tooltips", function()
    before_each(setup)
    it("Swap lists the click targets and the macro", function()
        ns.state.back = { main = 1234 }
        P.swap.scripts.OnEnter(P.swap)
        assert.same({ "Swap weapon", "Click: equip Manual Crowd Pummeler", "Next click: back to Old Staff",
            "Macro: /click MCPPalSwap LeftButton 0" }, GameTooltip.lines)
        assert.is_true(GameTooltip.shown)
    end)
    it("Swap on the Pummeler says click goes back", function()
        ns.state.back = { main = 1234 }
        P.swap:SetAttribute("mcp-on", true)
        P.swap.scripts.OnEnter(P.swap)
        P.swap:SetAttribute("mcp-on", nil)
        assert.same({ "Swap weapon", "Click: back to Old Staff", "Next click: equip Manual Crowd Pummeler",
            "Macro: /click MCPPalSwap LeftButton 0" }, GameTooltip.lines)
    end)
    it("Use and Battery show the item tooltip plus the macro", function()
        P.use.scripts.OnEnter(P.use)
        assert.same({ "inv:16", "Click: use it and start the 30 s countdown (in combat too)",
            "Macro: /click MCPPalUse LeftButton 0", "A /use macro instead? End it with /mcppal start" },
            GameTooltip.lines)
        P.battery.scripts.OnEnter(P.battery)
        assert.same({ "item:274048", "Macro: /click MCPPalBattery LeftButton 0" }, GameTooltip.lines)
    end)
end)

describe("event wiring", function()
    before_each(setup)
    it("an equipment change refreshes the state and the frame", function()
        StubGame.inv[16] = PUMMELER
        StubGame.invTooltip[16] = { "2 Charges" }
        hub:Fire("PLAYER_EQUIPMENT_CHANGED")
        assert.is_true(ns.state.onSwapIn)
        assert.equal(2, pipsFilled())
    end)
end)

describe("use cooldown swipe", function()
    before_each(setup)
    it("shows the equip lockout after equipping, clears when ready", function()
        ns.state.onSwapIn = true
        StubGame.invCd = { [16] = { 95, 30, 1 } }
        ns.Frame.Refresh()
        assert.same({ 95, 30 }, P.cd.cd)
        StubGame.invCd = { [16] = { 0, 0, 1 } }
        ns.Frame.Refresh()
        assert.is_nil(P.cd.cd)
    end)
    it("a player inventory change re-reads the charges (a use spends one)", function()
        StubGame.inv[16], StubGame.invTooltip[16] = PUMMELER, { "3 |4Charge:Charges;" }
        hub:Fire("UNIT_INVENTORY_CHANGED", "player")
        assert.equal(3, ns.state.charges)
        StubGame.invTooltip[16] = { "2 |4Charge:Charges;" }
        hub:Fire("UNIT_INVENTORY_CHANGED", "target")
        assert.equal(3, ns.state.charges)
        hub:Fire("UNIT_INVENTORY_CHANGED", "player")
        assert.equal(2, ns.state.charges)
        assert.equal(2, pipsFilled())
    end)
    it("an item-cooldown event refreshes the swipe", function()
        ns.state.onSwapIn = true
        StubGame.invCd = { [16] = { 99, 180, 1 } }
        hub:Fire("BAG_UPDATE_COOLDOWN")
        assert.same({ 99, 180 }, P.cd.cd)
    end)
    it("the haste countdown text sits above the swipe", function()
        assert.is_true(P.countdown.parent ~= P.use)
    end)
    it("shows the cooldown left while the swipe runs, and keeps ticking until it ends", function()
        ns.state.onSwapIn = true
        StubGame.invCd = { [16] = { 50, 180, 1 } } -- 130 s left at now = 100
        ns.Frame.Refresh()
        assert.equal("3m", P.countdown.text)
        local t = StubGame.tickers[#StubGame.tickers] -- the one live ticker (earlier specs' stay in the list)
        assert.is_falsy(t.cancelled)
        StubGame.now = 200 -- 30 s left
        t.fn()
        assert.equal("30", P.countdown.text)
        StubGame.now = 231
        t.fn()
        assert.equal("", P.countdown.text)
        assert.is_true(t.cancelled)
    end)
    it("the haste countdown wins over the cooldown numbers", function()
        ns.state.onSwapIn, ns.state.usedAt = true, 95
        StubGame.invCd = { [16] = { 95, 180, 1 } }
        ns.Frame.Refresh()
        assert.equal("25", P.countdown.text)
    end)
    it("cooldown numbers off shows no number for the swipe", function()
        ns.db.cdNumbers = false
        ns.state.onSwapIn = true
        StubGame.invCd = { [16] = { 50, 180, 1 } }
        ns.Frame.Refresh()
        assert.equal("", P.countdown.text)
        assert.same({ 50, 180 }, P.cd.cd)
    end)
end)

describe("button layout options", function()
    before_each(setup)
    it("the defaults give today's frame: 160x96, 56/32 buttons, side icons 52 px out", function()
        assert.equal(160, P.frame.w)
        assert.equal(96, P.frame.h)
        assert.equal(56, P.use.w)
        assert.equal(32, P.swap.w)
        assert.same({ "CENTER", P.frame, "CENTER", 0, 0 }, P.use.point)
        assert.equal(22, P.countdown.fontSize)
        assert.equal(12, P.count.fontSize)
        assert.equal(13, P.dots[1].w)
    end)
    it("Swap in the middle: Swap is big and centred, Use small on the left with its charges and countdown", function()
        ns.db.middle, ns.db.bigSize, ns.db.smallSize, ns.db.spacing = "swap", 64, 40, 4
        ns.Frame.ApplyLayout()
        assert.same({ "CENTER", P.frame, "CENTER", 0, 0 }, P.swap.point)
        assert.same({ "CENTER", P.swap, "CENTER", -56, 0 }, P.use.point)
        assert.same({ "CENTER", P.swap, "CENTER", 56, 0 }, P.battery.point)
        assert.equal(64, P.swap.w)
        assert.equal(40, P.use.w)
        assert.equal(64 * 1.4, P.swapBorder.w)
        assert.equal(40 * 1.4, P.useBorder.w)
        assert.equal(40, P.chargeTab.w)
        assert.same({ "TOP", P.use, "BOTTOM", 0, 1 }, P.chargeTab.point)
        assert.equal(16, P.countdown.fontSize)
        assert.equal(64 + 2 * (4 + 40) + 24, P.frame.w)
        assert.equal(64 + 40, P.frame.h)
        ns.db.middle, ns.db.bigSize, ns.db.smallSize, ns.db.spacing = "use", 32, 64, 0
        ns.Frame.ApplyLayout()
        assert.equal(64 + 40, P.frame.h) -- side buttons bigger than the middle one still fit
        assert.equal(32 + 2 * 64 + 24, P.frame.w)
    end)
    it("Icon zoom crops the Game icons on the frame and the alerts; drawn styles stay whole", function()
        ns.db.style, ns.db.zoom = "game", 10
        ns.Frame.Refresh()
        assert.same({ 0.1, 0.9, 0.1, 0.9 }, P.use.icon.coord)
        assert.same({ 0.1, 0.9, 0.1, 0.9 }, P.battery.icon.coord)
        ns.Frame.TestAlert()
        assert.same({ 0.1, 0.9, 0.1, 0.9 }, _G.MCPPalAlert.icon.coord)
        ns.db.style = "engraved"
        ns.Frame.Refresh()
        assert.same({ 0, 1, 0, 1 }, P.swap.icon.coord)
        assert.same({ 0, 1, 0, 1 }, _G.MCPPalBatteryAlert.icon.coord)
    end)
end)

describe("Show in", function()
    before_each(setup)
    it("Raid only hides the frame outside a raid and shows it in one; battlegrounds stay hidden", function()
        StubGame.counts[PUMMELER] = 1
        ns.db.showIn = "raid"
        hub:Fire("BAG_UPDATE_DELAYED")
        assert.is_false(P.frame.shown)
        StubGame.raid, StubGame.instance = true, "raid"
        hub:Fire("GROUP_ROSTER_UPDATE")
        assert.is_true(P.frame.shown)
        StubGame.instance = "pvp"
        hub:Fire("ZONE_CHANGED_NEW_AREA")
        assert.is_false(P.frame.shown)
    end)
    it("unlocked shows anywhere, so it can be placed", function()
        ns.db.showIn, ns.db.locked = "group", false
        hub:Fire("BAG_UPDATE_DELAYED")
        assert.is_true(P.frame.shown)
    end)
    it("hides the alert icons too; the alert test still shows them", function()
        ns.db.showIn = "group"
        ns.state.onSwapIn, ns.state.charges, ns.state.usedSinceEquip = true, 0, true
        hub:Fire("GROUP_ROSTER_UPDATE")
        assert.is_false(ns.state.here)
        assert.is_false(_G.MCPPalAlert.shown)
        assert.is_false(_G.MCPPalBatteryAlert.shown)
        ns.Frame.TestAlert()
        assert.is_true(_G.MCPPalAlert.shown)
    end)
    it("a group change in combat leaves the frame alone until combat ends", function()
        StubGame.counts[PUMMELER] = 1
        ns.db.showIn = "group"
        hub:Fire("BAG_UPDATE_DELAYED")
        assert.is_false(P.frame.shown)
        StubGame.inCombat, StubGame.group = true, true
        hub:Fire("GROUP_ROSTER_UPDATE")
        assert.is_false(P.frame.shown)
        StubGame.inCombat = false
        hub:Fire("PLAYER_REGEN_ENABLED")
        assert.is_true(P.frame.shown)
        assert.same({}, StubGame.errors)
    end)
    it("a secret read keeps the last answer; Anywhere needs no read", function()
        ns.db.showIn = "group"
        StubGame.group = SECRET
        hub:Fire("GROUP_ROSTER_UPDATE")
        assert.is_true(ns.state.here)
        ns.state.here = false
        ns.db.showIn = "anywhere"
        hub:Fire("GROUP_ROSTER_UPDATE")
        assert.is_true(ns.state.here)
    end)
end)

