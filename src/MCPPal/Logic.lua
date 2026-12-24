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

-- A /click line for one of the buttons. "LeftButton 0" makes it a release: without it, a keybound macro clicks on
-- key down when you cast on key down, and the buttons act on the release only, so nothing would happen.
function Logic.clickMacro(name) return "/click " .. name .. " LeftButton 0" end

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

-- The heads-up chime: once per use, when the haste has warnAt seconds or less left. warnedAt is the use (its
-- usedAt) the chime last played for.
function Logic.warnDue(left, warnAt, usedAt, warnedAt)
    return usedAt ~= nil and usedAt ~= warnedAt and left > 0 and left <= warnAt
end

-- The swap sound: when swap back turns on at the end of a used Pummeler's haste. Not for an empty Pummeler that
-- was never used since equipping (login, picking one up): that is a quiet alert, not a "swap now".
function Logic.swapSoundDue(wasOn, isOn, usedSinceEquip)
    return isOn and not wasOn and usedSinceEquip and true or false
end

-- The alert text: "SWAP WEAPON" on swap back, else the haste countdown while a use is running; nil shows nothing.
function Logic.alertText(swapBack, countdown, s)
    if swapBack then return "SWAP WEAPON" end
    if countdown and s.onSwapIn and s.usedSinceEquip and s.left > 0 then
        return ("MCP  %d"):format(math.ceil(s.left))
    end
    return nil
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

-- Button slots: each button's size and its centre's x offset from the middle button. The middle button is Use
-- or Swap; the other of the two sits left, Battery right.
function Logic.slots(middle, big, small, gap)
    local side = big / 2 + gap + small / 2
    local left = middle == "swap" and "use" or "swap"
    return { [middle] = { size = big, x = 0 }, [left] = { size = small, x = -side },
        battery = { size = small, x = side } }
end

-- Icon zoom: crop zoom% off each edge of the Game style's icons (the item icons' own grey edge). The drawn
-- styles have their frame in the art, so they keep it whole.
function Logic.texCoord(style, zoom)
    local z = style == "game" and zoom / 100 or 0
    return z, 1 - z
end

-- Show in: anywhere; "group", a party or raid; "raid", a raid group. A battleground or arena never counts.
function Logic.showHere(showIn, inRaid, inGroup, instanceType)
    if showIn == "anywhere" then return true end
    if instanceType == "pvp" or instanceType == "arena" then return false end
    if showIn == "raid" then return inRaid == true end
    return inGroup == true
end
