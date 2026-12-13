-- Pure rules: no game calls, nothing secret reaches here (callers check issecretvalue first).
local _, ns = ...

local Logic = {}
ns.Logic = Logic

local PUMMELER = 9449
local COUNTDOWN = 30
local SHAPES = { [0] = "axe", [1] = "axe", [4] = "mace", [5] = "mace", [6] = "polearm", [7] = "sword", [8] = "sword",
    [10] = "staff", [13] = "fist", [15] = "dagger" }

function Logic.parseCharges(lines)
    for _, line in ipairs(lines) do
        -- the client may wrap a line in colour codes or pad it; read the bare text
        -- the live tooltip sends "3 |4Charge:Charges;" (the client's plural code): keep the plural word
        line = line:gsub("|4[^:;]*:([^;]*);", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            :match("^%s*(.-)%s*$")
        -- any non-letter gap: the client may join "3" and "Charges" with a non-breaking space
        local n = line:match("^(%d+)[^%w]+Charges?$")
        if n then return tonumber(n) end
        if line:match("^No[^%w]+charges$") then return 0 end
    end
    return nil
end

function Logic.weaponShape(itemID, classID, subclassID)
    if itemID == PUMMELER then return "mcp" end
    if classID == 2 then return SHAPES[subclassID] end
    return nil
end

function Logic.equipMacro(itemID) return "/equip item:" .. itemID end

function Logic.backMacro(mainID, offID)
    if not mainID then return nil end
    local m = Logic.equipMacro(mainID)
    if offID then m = m .. "\n/equipslot 17 item:" .. offID end
    return m
end

function Logic.countdownLeft(usedAt, now)
    if not usedAt then return 0 end
    return math.max(0, usedAt + COUNTDOWN - now)
end

local EQUIP_LOCK, USE_CD = 30, 180

-- The Pummeler's own cooldown as start, duration: the equip lockout or the use cooldown,
-- whichever ends later; nil when ready.
function Logic.useCooldown(onSwapIn, equipAt, lastUseAt, now)
    local s, d
    if onSwapIn and equipAt and equipAt + EQUIP_LOCK > now then s, d = equipAt, EQUIP_LOCK end
    local useEnd = lastUseAt and lastUseAt + USE_CD
    if useEnd and useEnd > now and (not s or useEnd > s + d) then s, d = lastUseAt, USE_CD end
    if s then return s, d end
end

function Logic.startsCountdown(onSwapIn, charges)
    return onSwapIn and (charges == nil or charges > 0)
end

-- Cooldown numbers as the game's action buttons show them: whole minutes rounded up from a minute, then seconds.
function Logic.cooldownText(left)
    if left > 60 then return math.ceil(left / 60) .. "m" end
    return tostring(math.ceil(left))
end

-- Swap back: the equipped Pummeler does nothing for you now. Its haste is over and it was used since you
-- equipped it, or it is empty. The swap-back alert icon shows on this, whatever the glow options say.
function Logic.swapBack(s)
    return s.onSwapIn and s.left <= 0 and (s.usedSinceEquip or s.charges == 0) and true or false
end

-- Battery: an empty Pummeler (equipped or in the bags) and a battery to put in it. Not gated by combat or boss.
function Logic.batteryGlow(charges, batteries)
    return charges == 0 and batteries > 0
end

function Logic.borders(s)
    local allowed = (not s.bossOnly or s.boss == true) and (not s.combatOnly or s.combat == true)
    local has = s.charges == nil or s.charges > 0
    local useGlow = allowed and s.onSwapIn and not s.usedSinceEquip and has
    local swapGlow = allowed and ((not s.onSwapIn and has) or (s.onSwapIn and s.usedSinceEquip and s.left <= 0))
    return useGlow and true or false, swapGlow and true or false
end
