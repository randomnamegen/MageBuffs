-- ============================================================================
-- MageBuffsCompat.lua  -  the bridge to the engine in Libs/MageBuffsEngine
--
--     MageBuffs.GB     our instance of it: Engine, UI, Settings, Visibility, STATES
--     MageBuffs.API    its wrappers for game functions this client moved or removed
--
-- If the engine didn't load, this says so in chat and nothing else starts.
-- ============================================================================

MageBuffs = MageBuffs or {}

-- The engine version these files were written against.
local NEEDS_MINOR = 49

-- Events this client rejected: /dump MageBuffs.eventFailures
MageBuffs.eventFailures = MageBuffs.eventFailures or {}

-- [kind] = function(text) that rewords a report, or returns nil to drop it.
MageBuffs.reportFilters = MageBuffs.reportFilters or {}

local GB

-- What the engine has to say goes to chat through here.
local function Report(text, kind)
    if kind == "events" then
        text = tostring(text)
        local mine = GB and GB.EventFailures() or {}
        for ev, why in pairs(mine) do MageBuffs.eventFailures[ev] = why or true end
        -- "label: names", with the label in red.
        local label, names = text:match("^([^:]*:)(.*)$")
        text = label and ("|cffff6666" .. label .. "|r" .. names) or ("|cffff6666" .. text .. "|r")
    end
    if not DEFAULT_CHAT_FRAME then return end
    local filter = MageBuffs.reportFilters[kind]
    if filter then text = filter(text, kind) end
    if text then DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[MageBuffs]|r " .. text) end
end

local lib = LibStub and LibStub("MageBuffsEngine-1.0", true)
local problem
if not lib or type(lib.New) ~= "function" then
    problem = "Libs/MageBuffsEngine is missing or didn't load"
else
    -- New refuses with an error when the engine is half loaded.
    local ok, made = pcall(lib.New, lib, { owner = "MageBuffs", report = Report, needs = NEEDS_MINOR })
    if ok then GB = made else problem = tostring(made) end
end

if problem then
    -- In chat as well as thrown: this client hides Lua errors by default.
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[MageBuffs]|r |cffff6666MageBuffs cannot start:|r "
            .. "part of it didn't load. Reinstalling it should fix this.")
    end
    error("MageBuffs: " .. problem)
end

MageBuffs.GB = GB
MageBuffs.API = GB.API

-- Use this to register events, so one the client rejects gets reported.
function MageBuffs.RegisterEvents(frame, ...)
    return GB.RegisterEvents(frame, ...)
end
