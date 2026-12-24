-- ns table, saved-variable defaults, the one event hub, combat-safe queue, chat output.
local addonName, ns = ...

ns.DEFAULTS = {
    version = 1, locked = true, scale = 1, alpha = 1, style = "engraved", animate = true,
    bossOnly = true, combatOnly = true, sideAlign = "middle", cdNumbers = true,
    -- swap-back alert icon: on/off, size, saved position
    warn = true, alertScale = 1, alertPoint = { "CENTER", "CENTER", 0, 120 },
    -- out-of-charges (battery) alert icon: on/off, size, saved position (starts just right of the other)
    batteryAlert = true, batteryAlertScale = 1, batteryAlertPoint = { "CENTER", "CENTER", 80, 120 },
    -- show/hide each of the three main-frame icons
    showSwap = true, showUse = true, showBattery = true,
    -- minimap button: on/off, and its angle around the minimap (degrees; 225 = lower left)
    minimap = true, minimapAngle = 225,
    -- the middle button (use or swap), button sizes and spacing in px, Game icon zoom in %, where to show
    middle = "use", bigSize = 56, smallSize = 32, spacing = 8, zoom = 0, showIn = "anywhere",
    -- sounds: on/off, the heads-up chime before the haste ends, the swap sound (Sound.LIST)
    sound = true, warnSound = true, soundChoice = "klaxon",
    -- alert text: on/off, the haste countdown in it, size, saved position (starts above the alert icons)
    swapText = true, textCountdown = true, textScale = 1, textPoint = { "CENTER", "CENTER", 0, 190 },
    swapItem = 9449, defaultItem = nil, chargeStyle = "bar", point = { "CENTER", "CENTER", 0, -180 },
}

ns.state = { onSwapIn = false, usedAt = nil, usedSinceEquip = false, charges = nil, back = {}, boss = nil,
    combat = false, alertTestUntil = nil, here = true,
    -- sounds: the use (usedAt) the chime last played for, and whether swap back was on at the last Refresh;
    -- assumeOn: a use was counted while the main hand read was secret, so take the swap-in as equipped
    warnedAt = nil, swapBackWas = false, assumeOn = false }

local STYLES = { game = true, plain = true, gilded = true, engraved = true, badge = true }
-- the swap sounds (their files are in Sound.LIST)
local SOUNDS = { klaxon = true, airhorn = true, beeps = true, siren = true, sonar = true, raid = true }

-- whole-number options and their ranges: button sizes and spacing (px), icon zoom (%)
local RANGES = { bigSize = { 32, 96 }, smallSize = { 20, 64 }, spacing = { 0, 24 }, zoom = { 0, 30 } }

local function positiveInt(v) return type(v) == "number" and v > 0 and v == math.floor(v) end

function ns.LoadDB(saved)
    local db = saved or {}
    for k, v in pairs(ns.DEFAULTS) do
        if db[k] == nil then
            if type(v) == "table" then db[k] = { unpack(v) } else db[k] = v end
        end
    end
    if not STYLES[db.style] then db.style = "engraved" end
    if db.chargeStyle ~= "pips" then db.chargeStyle = "bar" end
    if db.sideAlign ~= "top" and db.sideAlign ~= "bottom" then db.sideAlign = "middle" end
    if db.middle ~= "swap" then db.middle = "use" end
    if db.showIn ~= "group" and db.showIn ~= "raid" then db.showIn = "anywhere" end
    for k, r in pairs(RANGES) do
        if type(db[k]) ~= "number" then db[k] = ns.DEFAULTS[k] end
        db[k] = math.min(r[2], math.max(r[1], math.floor(db[k] + 0.5)))
    end
    if type(db.scale) ~= "number" then db.scale = 1 end
    db.scale = math.min(2, math.max(0.5, db.scale))
    if type(db.minimapAngle) ~= "number" then db.minimapAngle = ns.DEFAULTS.minimapAngle end
    if not SOUNDS[db.soundChoice] then db.soundChoice = ns.DEFAULTS.soundChoice end
    -- the alert icons' and the alert text's sizes (50%..300%) and saved positions
    for _, k in ipairs({ "alertScale", "batteryAlertScale", "textScale" }) do
        if type(db[k]) ~= "number" then db[k] = 1 end
        db[k] = math.min(3, math.max(0.5, db[k]))
    end
    for _, k in ipairs({ "alertPoint", "batteryAlertPoint", "textPoint" }) do
        if type(db[k]) ~= "table" or #db[k] ~= 4 then db[k] = { unpack(ns.DEFAULTS[k]) } end
    end
    if type(db.alpha) ~= "number" then db.alpha = 1 end
    db.alpha = math.min(1, math.max(0, db.alpha))
    if not positiveInt(db.swapItem) then db.swapItem = ns.DEFAULTS.swapItem end
    if not positiveInt(db.defaultItem) then db.defaultItem = nil end
    return db
end

local hub = CreateFrame("Frame")
local handlers = {}
hub:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    local protect = geterrorhandler()
    for i = 1, #list do
        local h = list[i]
        h.set(...)
        xpcall(h.run, protect) -- one failing handler never drops the others
    end
end)

-- One protected wrapper per handler, built here so dispatch allocates nothing.
-- Handlers get at most 3 event args (every event we register carries 2 or fewer).
function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        hub:RegisterEvent(event)
    end
    local a, b, c
    local list = handlers[event]
    list[#list + 1] = {
        set = function(x, y, z) a, b, c = x, y, z end,
        run = function() fn(a, b, c) end,
    }
end

local queued = {}
function ns.RunOutOfCombat(key, fn)
    if not InCombatLockdown() then
        fn()
    else
        queued[key] = fn
    end
end

ns.On("PLAYER_REGEN_ENABLED", function()
    local run = queued
    queued = {}
    for _, fn in pairs(run) do xpcall(fn, geterrorhandler()) end
end)

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffe0b44cMCP Pal:|r " .. msg)
end

ns.On("ADDON_LOADED", function(name)
    if name ~= addonName then return end
    MCPPalDB = ns.LoadDB(MCPPalDB)
    ns.db = MCPPalDB
end)

-- Whether Show in lets the frame and the alerts show where you are now (ns.state.here).
function ns.UpdateHere()
    if not ns.db then return end
    if ns.db.showIn == "anywhere" then ns.state.here = true; return end -- needs no reads, so no secret can block it
    local _, kind = IsInInstance()
    local raid, group = IsInRaid(), IsInGroup()
    if issecretvalue(kind) or issecretvalue(raid) or issecretvalue(group) then return end -- keep the last answer
    ns.state.here = ns.Logic.showHere(ns.db.showIn, raid, group, kind)
end

-- The frame's life: built at login, refreshed on anything that can change the weapon, charges or boss state.
local function refreshAll()
    if not ns.Frame then return end
    ns.UpdateHere()
    ns.Items.Refresh()
    ns.Buttons.Sync()
    ns.Frame.Refresh()
    ns.Frame.ApplyShown()
end

ns.On("PLAYER_LOGIN", function()
    if not ns.Frame then return end
    -- secure frames cannot be built in combat (a /reload mid-fight): wait for it to end
    ns.RunOutOfCombat("create", function()
        ns.Frame.Create()
        refreshAll()
        ns.Frame.ApplyLayout()
    end)
end)
-- charges live on the equipped item: a use changes them without a bag event
ns.On("UNIT_INVENTORY_CHANGED", function(unit)
    if not issecretvalue(unit) and unit == "player" then refreshAll() end
end)
ns.On("BAG_UPDATE_COOLDOWN", function() if ns.Frame then ns.Frame.Refresh() end end)
-- combat edges from the events, not InCombatLockdown(): lockdown is not yet set inside REGEN_DISABLED
ns.On("PLAYER_REGEN_DISABLED", function()
    ns.state.combat = true
    if ns.Frame then ns.Frame.Refresh() end
end)
ns.On("PLAYER_REGEN_ENABLED", function() ns.state.combat = false end) -- before the refreshAll below
for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "ENCOUNTER_START", "ENCOUNTER_END",
    "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do
    ns.On(e, refreshAll)
end
-- group and zone changes only move Show in: no tooltip or button sync, as refreshAll does (the roster event fires
-- often in a raid); Frame.Refresh re-applies the alerts
local function hereChanged()
    if not ns.Frame then return end
    ns.UpdateHere()
    ns.Frame.Refresh()
    ns.Frame.ApplyShown()
end
ns.On("GROUP_ROSTER_UPDATE", hereChanged)
ns.On("ZONE_CHANGED_NEW_AREA", hereChanged)
