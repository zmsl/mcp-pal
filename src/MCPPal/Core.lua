-- ns table, saved-variable defaults, the one event hub, combat-safe queue, chat output.
local addonName, ns = ...

ns.DEFAULTS = {
    version = 1, locked = true, scale = 1, style = "engraved", animate = true, bossOnly = true,
    swapItem = 9449, defaultItem = nil, point = { "CENTER", "CENTER", 0, -180 },
}

ns.state = { onSwapIn = false, usedAt = nil, usedSinceEquip = false, charges = nil, back = {}, boss = nil }

local STYLES = { game = true, plain = true, gilded = true, engraved = true, badge = true }

local function positiveInt(v) return type(v) == "number" and v > 0 and v == math.floor(v) end

function ns.LoadDB(saved)
    local db = saved or {}
    for k, v in pairs(ns.DEFAULTS) do
        if db[k] == nil then
            if type(v) == "table" then db[k] = { unpack(v) } else db[k] = v end
        end
    end
    if not STYLES[db.style] then db.style = "engraved" end
    if type(db.scale) ~= "number" then db.scale = 1 end
    db.scale = math.min(2, math.max(0.5, db.scale))
    if not positiveInt(db.swapItem) then db.swapItem = ns.DEFAULTS.swapItem end
    if not positiveInt(db.defaultItem) then db.defaultItem = nil end
    return db
end

local hub = CreateFrame("Frame")
local handlers = {}
hub:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local fn = list[i]
        local a, b, c = ...
        xpcall(function() fn(a, b, c) end, geterrorhandler()) -- one failing handler never drops the others
    end
end)

function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        hub:RegisterEvent(event)
    end
    local list = handlers[event]
    list[#list + 1] = fn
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

-- The frame's life: built at login, refreshed on anything that can change the weapon, charges or boss state.
local function refreshAll()
    if not ns.Frame then return end
    ns.Items.Refresh()
    ns.Buttons.Sync()
    ns.Frame.Refresh()
end

ns.On("PLAYER_LOGIN", function()
    if not ns.Frame then return end
    ns.Frame.Create()
    refreshAll()
    ns.Frame.ApplyLayout()
end)
for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "ENCOUNTER_START", "ENCOUNTER_END",
    "PLAYER_REGEN_ENABLED" }) do
    ns.On(e, refreshAll)
end
