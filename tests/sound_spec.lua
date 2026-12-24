dofile("tests/wow_stub.lua")
local ns = {}
loadfile("src/MCPPal/Core.lua")("MCPPal", ns)
local hub = StubGame.frames[#StubGame.frames]
for _, f in ipairs({ "Logic", "Items", "Icons", "Buttons", "Frame", "Sound" }) do
    loadfile("src/MCPPal/" .. f .. ".lua")("MCPPal", ns)
end
local PUMMELER, STAFF = 9449, 1234
local KLAXON = "Interface\\AddOns\\MCPPal\\Media\\sounds\\klaxon.ogg"

local function setup()
    StubGame.inCombat, StubGame.now, StubGame.errors, StubGame.sounds = false, 100, {}, {}
    StubGame.inv, StubGame.invTexture, StubGame.invTooltip, StubGame.counts, StubGame.invCd = {}, {}, {}, {}, nil
    StubGame.itemInfo = { [274048] = { icon = 777 }, [STAFF] = { icon = 5, classID = 2, subClassID = 10 } }
    StubGame.encounter, StubGame.raid, StubGame.group, StubGame.instance = false, false, false, "none"
    local st = ns.state
    st.onSwapIn, st.usedAt, st.lastUseAt, st.equipAt, st.usedSinceEquip = false, nil, nil, nil, false
    st.charges, st.back, st.boss, st.combat, st.here, st.alertTestUntil = nil, {}, nil, true, true, nil
    st.warnedAt, st.swapBackWas, st.assumeOn = nil, false, false
    ns.db = ns.LoadDB(nil)
    ns.Frame.Create()
    ns.Frame.ApplyLayout()
end

-- the Pummeler in the main hand with 3 charges, as the equip event leaves it
local function equip()
    StubGame.inv[16], StubGame.invTooltip[16] = PUMMELER, { "3 Charges" }
    ns.Items.Refresh()
end

local function used(at)
    StubGame.now = at
    ns.Items.MarkUsed()
    ns.Frame.Refresh()
end

local function at(t)
    StubGame.now = t
    ns.Frame.Refresh()
end

local function count(kind, what)
    local n = 0
    for _, s in ipairs(StubGame.sounds) do if s[1] == kind and s[2] == what then n = n + 1 end end
    return n
end

describe("sounds", function()
    before_each(setup)
    it("the chime plays once, 3 s before the haste ends, on the Master channel", function()
        equip()
        used(100)
        at(120)
        assert.equal(0, count("kit", SOUNDKIT.READY_CHECK))
        at(127.2)
        at(128)
        assert.equal(1, count("kit", SOUNDKIT.READY_CHECK))
        assert.equal("Master", StubGame.sounds[1][3])
    end)
    it("the swap sound plays once when the haste ends with the Pummeler still in hand", function()
        equip()
        used(100)
        at(131)
        at(132)
        assert.equal(1, count("file", KLAXON))
    end)
    it("no chime and no swap sound when you swapped back before the end", function()
        equip()
        used(100)
        StubGame.inv[16] = STAFF
        ns.Items.Refresh()
        at(128)
        at(131)
        assert.equal(0, #StubGame.sounds)
    end)
    it("an empty Pummeler equipped without a use shows the alert quietly", function()
        StubGame.inv[16], StubGame.invTooltip[16] = PUMMELER, { "No charges" }
        ns.Items.Refresh()
        at(100)
        assert.is_true(_G.MCPPalAlert.shown)
        assert.equal(0, #StubGame.sounds)
    end)
    it("Sounds off plays nothing; Chime off keeps the swap sound", function()
        ns.db.sound = false
        equip()
        used(100)
        at(128)
        at(131)
        assert.equal(0, #StubGame.sounds)
        setup()
        ns.db.warnSound = false
        equip()
        used(100)
        at(128)
        at(131)
        assert.equal(0, count("kit", SOUNDKIT.READY_CHECK))
        assert.equal(1, count("file", KLAXON))
    end)
    it("Raid horn uses the game's raid warning; Show in keeps it quiet where the frame is hidden", function()
        ns.db.soundChoice = "raid"
        equip()
        used(100)
        at(131)
        assert.equal(1, count("kit", SOUNDKIT.RAID_WARNING))
        setup()
        ns.state.here = false
        equip()
        used(100)
        at(128)
        at(131)
        assert.equal(0, #StubGame.sounds)
    end)
    it("Test alerts plays the swap sound", function()
        ns.Frame.TestAlert()
        assert.equal(1, count("file", KLAXON))
    end)
end)

describe("alert text", function()
    before_each(setup)
    it("counts the haste down, then says SWAP WEAPON until you swap", function()
        local T = _G.MCPPalAlertText
        equip()
        used(100)
        at(103.5)
        assert.is_true(T.shown)
        assert.equal("MCP  27", T.text.text)
        at(131)
        assert.equal("SWAP WEAPON", T.text.text)
        StubGame.inv[16] = STAFF
        ns.Items.Refresh()
        at(132)
        assert.is_false(T.shown)
    end)
    it("Alert text off hides it; Countdown off keeps only SWAP WEAPON", function()
        local T = _G.MCPPalAlertText
        ns.db.swapText = false
        equip()
        used(100)
        at(110)
        assert.is_false(T.shown)
        at(131)
        assert.is_false(T.shown)
        setup()
        ns.db.textCountdown = false
        equip()
        used(100)
        at(110)
        assert.is_false(T.shown)
        at(131)
        assert.equal("SWAP WEAPON", T.text.text)
    end)
    it("unlocked shows a faded preview to drag, and the drag saves its place", function()
        local T = _G.MCPPalAlertText
        ns.db.locked = false
        ns.Frame.ApplyLayout()
        assert.is_true(T.shown and T.mouse)
        assert.equal(0.5, T.alpha)
        T.point = { "TOP", nil, "TOP", 5, -40 }
        T.scripts.OnDragStop(T)
        assert.same({ "TOP", "TOP", 5, -40 }, ns.db.textPoint)
    end)
    it("the test shows it anywhere", function()
        ns.state.here = false
        ns.Frame.TestAlert()
        assert.equal("SWAP WEAPON", _G.MCPPalAlertText.text.text)
    end)
end)

describe("/mcppal start", function()
    before_each(setup)
    it("counts a use while the Pummeler is in the main hand", function()
        equip()
        StubGame.invCd = { [16] = { 100, 180 } } -- the cooldown this /use just started
        StubGame.now = 100.2
        assert.is_true(ns.Sound.Start())
        assert.equal(100.2, ns.state.usedAt)
        assert.is_true(ns.state.usedSinceEquip)
    end)
    it("does nothing on the press that equips it, or when its cooldown was already running", function()
        StubGame.inv[16] = STAFF
        assert.is_false(ns.Sound.Start())
        assert.is_nil(ns.state.usedAt)
        equip()
        StubGame.invCd = { [16] = { 80, 30 } } -- the equip lockout from 20 s ago
        assert.is_false(ns.Sound.Start())
        assert.is_nil(ns.state.usedAt)
    end)
    it("trusts the macro while the main hand read is secret, until the countdown ends and you swap", function()
        StubGame.inCombat = true
        StubGame.inv[16] = SECRET
        assert.is_true(ns.Sound.Start())
        assert.is_true(ns.state.onSwapIn and ns.state.assumeOn)
        ns.Items.Refresh() -- the charge event: still secret, the Swap button never toggled
        assert.is_true(ns.state.onSwapIn)
        at(131)
        assert.is_true(_G.MCPPalAlert.shown)
        assert.equal(1, count("file", KLAXON))
        hub:Fire("PLAYER_EQUIPMENT_CHANGED", SECRET, true) -- swapped back
        assert.is_false(ns.state.onSwapIn or ns.state.assumeOn)
        assert.is_false(_G.MCPPalAlert.shown)
        assert.same({}, StubGame.errors)
    end)
    it("swapping back during the countdown drops the assumed swap-in: no chime, no alert", function()
        StubGame.inCombat = true
        StubGame.inv[16] = SECRET
        ns.Sound.Start()
        StubGame.now = 110
        hub:Fire("PLAYER_EQUIPMENT_CHANGED", SECRET, true)
        assert.is_false(ns.state.assumeOn or ns.state.onSwapIn)
        at(128)
        at(131)
        assert.equal(0, #StubGame.sounds)
        assert.is_false(_G.MCPPalAlert.shown)
    end)
    it("a plain read drops the assumption", function()
        StubGame.inv[16] = SECRET
        ns.Sound.Start()
        StubGame.inv[16] = STAFF
        ns.Items.Refresh()
        assert.is_false(ns.state.onSwapIn or ns.state.assumeOn)
    end)
end)
