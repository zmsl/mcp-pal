-- Fake game API for the specs. Each spec dofile()s this, then loadfile()s the addon files.
SECRET = {}
StubGame = { inCombat = false, frames = {}, chat = {} }

function issecretvalue(v) return v == SECRET end
function InCombatLockdown() return StubGame.inCombat end

local Frame = {}
Frame.__index = Frame
function Frame:RegisterEvent(e) self.events[e] = true end
function Frame:SetScript(name, fn) self.scripts[name] = fn end
-- Test helper: deliver an event to the frame's OnEvent script if it registered for it.
function Frame:Fire(event, ...)
    if self.events[event] and self.scripts.OnEvent then self.scripts.OnEvent(self, event, ...) end
end

function CreateFrame(kind, name)
    local f = setmetatable({ kind = kind, name = name, events = {}, scripts = {} }, Frame)
    StubGame.frames[#StubGame.frames + 1] = f
    return f
end

DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) StubGame.chat[#StubGame.chat + 1] = msg end }
