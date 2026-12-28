-- ============================================================================
-- MageBuffsConfig.lua  –  the settings: defaults, skins, saved data and every write
-- to it. The options pages are MageBuffsOptions.lua.
-- ============================================================================

local _, ns = ...
local API = MageBuffs.API

-- If either is missing, MageBuffsCompat.lua or MageBuffsFamily.lua has said so in chat.
if not API or not ns.mage then return end

local MAGE = ns.mage

-- ─── Default configuration ──────────────────────────────────────────────────

local DEFAULTS = {
    trackIntellect  = true,
    magic           = "off",      -- "off" | "amplify" | "dampen": they overwrite each other
    armor           = "off",      -- "off" | "ice" | "mage": likewise, on yourself
    showSolo        = false,
    skin            = "frost",    -- one of ns.SKINS, below
    frameAlpha      = 0.96,
    popoverSide     = "auto",     -- "auto" | "left" | "right"
    lockFrame       = false,
    showClickHints  = true,
    groupMode       = "always",   -- "always" | "never": Arcane Brilliance on a left click
    buyPowder       = true,       -- buy 20 Arcane Powder at a vendor when out of it
    hideInCombat    = false,
}

-- Minutes left on each buff at which a row click renews it; 0 = only once it's gone.
-- The most each can be set to stays under the buff's own length (60, 10 and 30 minutes).
-- The two armors share one.
ns.REBUFF_MAX = { intellect = 59, amplify = 9, dampen = 9, armor = 29 }
DEFAULTS.rebuff_intellect, DEFAULTS.rebuff_amplify, DEFAULTS.rebuff_dampen = 10, 2, 2
DEFAULTS.rebuff_armor = 5
local REBUFF_KEY = { ice = "rebuff_armor", mage = "rebuff_armor" }

-- ─── Skins ──────────────────────────────────────────────────────────────────
-- In menu order. `style` is how a row shows its state: a "stripe" down the left, the
-- whole row ("fill"), or only its "text". `state` colours the stripe or the row, `ink`
-- the text on it. A button is `button` with a `buttonEdge` outline; one that's on is
-- filled with `accent`, with `accentText` on it. No `row` or `header`: nothing drawn behind
-- them. tests/ checks that every ink reads on every ground it can land on.
local function C(hex)
    return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255 }
end
ns.SKINS = {}
ns.SKIN_ORDER = {}
local function Skin(id, name, s)
    for key, v in pairs(s) do
        if type(v) == "string" and key ~= "style" then s[key] = C(v) end
        if type(v) == "table" then for k, hex in pairs(v) do v[k] = C(hex) end end
    end
    -- A miss that is remembered, not read just now: halfway to grey.
    s.ink.old = {}
    for i = 1, 3 do s.ink.old[i] = (s.ink.bad[i] + s.ink.none[i]) / 2 end
    s.id, s.name, s.edgeSize = id, name, s.edgeSize or 1
    ns.SKINS[id] = s
    ns.SKIN_ORDER[#ns.SKIN_ORDER + 1] = id
end

Skin("frost", "Frost", { style = "stripe",
    bg = "0c1a2b", edge = "5fb4e6", line = "2c5a7d", header = "12283f", row = "17304a",
    headerText = "a9dcfa", text = "e4f3fd", muted = "9dbdd3", accent = "8fd0f5",
    button = "1f4263", buttonEdge = "6f9dbd", accentText = "0c1a2b",
    state = { good = "58cf84", some = "f2b84b", bad = "ff6b5e", none = "6f8496", cover = "5c9cff" },
    ink = { good = "84e0a5", warn = "ffd27a", bad = "ff9c92", none = "a9b8c4", cover = "9cc4ff" } })
Skin("arcane", "Arcane", { style = "fill", edgeSize = 2,
    bg = "1b1230", edge = "c9a24a", line = "7a6236", header = "2b1c4b", row = "33235a",
    headerText = "f0cf7c", text = "f0e8ff", muted = "bdaad9", accent = "f0cf7c",
    button = "3b2a66", buttonEdge = "9079c4", accentText = "241640",
    state = { good = "1f5a4a", some = "6b4a14", bad = "7a2740", none = "3f3a4d", cover = "2a4480" },
    ink = { good = "c5f3de", warn = "ffe2a0", bad = "ffd3d8", none = "d2cbe0", cover = "cfe0ff" } })
Skin("minimal", "Minimal", { style = "text", edgeSize = 0,
    bg = "191919", line = "3a3a3a",
    headerText = "bdbdbd", text = "eeeeee", muted = "a8a8a8", accent = "d0d0d0",
    button = "2a2a2a", buttonEdge = "777777", accentText = "191919",
    ink = { good = "7bd89b", warn = "f0c266", bad = "ff8a7e", none = "a0a0a0", cover = "8dbbff" } })
Skin("slate", "Slate", { style = "stripe",
    bg = "4a5a68", edge = "a3b7c7", line = "a3b7c7", header = "2b3843", row = "2b3843",
    headerText = "9fd8ff", text = "ffffff", muted = "dde5eb", accent = "9fd8ff",
    button = "5f7282", buttonEdge = "a3b7c7", accentText = "10202c",
    state = { good = "58cf84", some = "f2b84b", bad = "ff6b5e", none = "8a959d", cover = "6ea8ff" },
    ink = { good = "a4ebbd", warn = "ffdc94", bad = "ffb9b2", none = "c3ccd2", cover = "b9d4ff" } })
Skin("heather", "Heather", { style = "fill",
    bg = "5a5272", edge = "b5abd4", line = "b5abd4", header = "352f48", row = "352f48",
    headerText = "e2c7ff", text = "ffffff", muted = "e4def0", accent = "e2c7ff",
    button = "6f668c", buttonEdge = "b5abd4", accentText = "2a1f3f",
    state = { good = "2f6b4c", some = "765510", bad = "8c3040", none = "55525c", cover = "2f4f8c" },
    ink = { good = "d3f7df", warn = "ffe9bd", bad = "ffdcd8", none = "e2e0e6", cover = "d8e6ff" } })
Skin("sage", "Sage", { style = "stripe",
    bg = "4f6156", edge = "a9c0b1", line = "a9c0b1", header = "2d3a32", row = "2d3a32",
    headerText = "dcec9c", text = "ffffff", muted = "dfe9e2", accent = "dcec9c",
    button = "62776a", buttonEdge = "a9c0b1", accentText = "1f2a1a",
    state = { good = "58cf84", some = "f2b84b", bad = "ff6b5e", none = "8a959d", cover = "6ea8ff" },
    ink = { good = "a4ebbd", warn = "ffdc94", bad = "ffb9b2", none = "c3ccd2", cover = "b9d4ff" } })
Skin("copper", "Copper", { style = "fill",
    bg = "6b5248", edge = "cba996", line = "cba996", header = "3f2e28", row = "3f2e28",
    headerText = "ffc58f", text = "ffffff", muted = "f0e3dc", accent = "ffc58f",
    button = "80645a", buttonEdge = "cba996", accentText = "33200f",
    state = { good = "2f6b4c", some = "765510", bad = "8c3040", none = "55525c", cover = "2f4f8c" },
    ink = { good = "d3f7df", warn = "ffe9bd", bad = "ffdcd8", none = "e2e0e6", cover = "d8e6ff" } })

function MageBuffs_Skin()
    return ns.SKINS[MageBuffsDB and MageBuffsDB.skin] or ns.SKINS.frost
end

-- Classes a row click leaves out of Arcane Intellect, one saved key each
-- (skipWARRIOR = true). The two with no mana start skipped. No Mage: that's you.
ns.SKIPPABLE = { "WARRIOR", "ROGUE", "HUNTER", "PALADIN", "SHAMAN", "DRUID", "PRIEST", "WARLOCK" }
for _, class in ipairs(ns.SKIPPABLE) do
    DEFAULTS["skip" .. class] = class == "WARRIOR" or class == "ROGUE"
end

-- Deliberately NOT in DEFAULTS:
--   learnedDurations  -- [spellName] = seconds, scoped to the client's Interface
--   visible, pos      -- the window's own state, written by MageBuffs.lua
--
-- And one that must NEVER be in DEFAULTS, or it stops working:
--   svLoadCheck       -- the library's proof that the client read the file

-- ─── Saved data ─────────────────────────────────────────────────────────────
-- Every settings change goes through MageBuffs_SetConfig. Only this file writes the saved
-- tables directly.

-- The two saved tables, created on first use. MageBuffsDB holds the settings
-- (per character); MageBuffsSVCheck is a small account-wide table declared only
-- so the library can check that it loads too.
local function CharacterStore()
    if not MageBuffsDB then MageBuffsDB = {} end
    return MageBuffsDB
end

local function AccountCheckStore()
    if not MageBuffsSVCheck then MageBuffsSVCheck = {} end
    return MageBuffsSVCheck
end

-- Early builds of this client lost addon settings on a restart. The library says so once
-- if settings that had been lost start coming back; green, since it's good news.
MageBuffs.reportFilters.settingsLoaded = function(text)
    return "|cff55ff55" .. text .. "|r"
end

local settings = MageBuffs.GB.Settings({
    scopes = {
        { label = "per-character", get = CharacterStore },
        { label = "account-wide",  get = AccountCheckStore },
    },
})

function MageBuffs_SetConfig(key, value)
    settings:Set(key, value)
end

-- Whether a setting is ours: the shared options sheet leaves out controls for others.
local STORED = {}
for key in pairs(DEFAULTS) do STORED[key] = true end
function ns.storesSetting(key) return STORED[key] == true end

-- ─── Ensure defaults ────────────────────────────────────────────────────────

-- The client's Interface number (16001 on 1.60.1), or "?". Read once a session.
local g_Interface

local function ClientInterface()
    local ok, _, _, _, interface = pcall(GetBuildInfo)
    return ok and tonumber(interface) or "?"
end

function MageBuffs_EnsureDefaults()
    local db = CharacterStore()
    g_Interface = nil
    -- Up to 1.0 Amplify and Dampen each had a box, a mode and an instance list, and pets
    -- had a box. One that was always on carries over; the rest is dropped.
    if db.magic == nil then
        for _, id in ipairs({ "amplify", "dampen" }) do
            if db[MAGE.enabledKeys[id]] == true and db[id .. "Mode"] == "always" then
                db.magic = id
                break
            end
        end
    end
    for _, key in ipairs({ "trackAmplify", "trackDampen", "amplifyMode", "dampenMode",
        "amplifyInstances", "dampenInstances", "trackPets", "buffDuration", "autoBuyPowder", "powderTarget",
        "groupMinCount" }) do
        db[key] = nil
    end
    for k, v in pairs(DEFAULTS) do
        if db[k] == nil then db[k] = v end
    end
    -- Anything no page could have written goes back to its default.
    local function Repair(key, good)
        if good then return end
        db[key] = DEFAULTS[key]
    end
    Repair("skin", ns.SKINS[db.skin] ~= nil)
    Repair("armor", db.armor == "off" or db.armor == "ice" or db.armor == "mage")
    Repair("magic", db.magic == "off" or db.magic == "amplify" or db.magic == "dampen")
    for id, max in pairs(ns.REBUFF_MAX) do
        local v = db["rebuff_" .. id]
        Repair("rebuff_" .. id, type(v) == "number" and v >= 0 and v <= max and v == math.floor(v))
    end
    Repair("groupMode", db.groupMode == "always" or db.groupMode == "never")
    for _, class in ipairs(ns.SKIPPABLE) do
        Repair("skip" .. class, type(db["skip" .. class]) == "boolean")
    end
end

-- ─── Learned buff durations ─────────────────────────────────────────────────
--
-- The durations in the spell list are starting guesses: whatever a live buff reports wins.
-- Kept by spell name, and dropped when the client's Interface number changes.

-- Reading never writes: the engine asks on every aura change.
local function DurationStore()
    if not MageBuffsDB then return nil end
    if not g_Interface then g_Interface = ClientInterface() end
    local store = MageBuffsDB.learnedDurations
    if type(store) == "table" and store.interface == g_Interface then return store end
    return nil
end

function MageBuffs_LearnDuration(spellName, seconds)
    if not spellName or not seconds or seconds <= 0 then return end
    local db = CharacterStore()
    local store = DurationStore()
    -- Almost every call re-learns the value we already have; only write when it
    -- actually changed.
    if store and store[spellName] == seconds then return end
    if not store then
        store = { interface = g_Interface }
        db.learnedDurations = store
    end
    store[spellName] = seconds
end

function MageBuffs_GetLearnedDuration(spellName)
    if not spellName then return nil end
    local store = DurationStore()
    return store and store[spellName] or nil
end

-- ─── Accessors ──────────────────────────────────────────────────────────────

function MageBuffs_IsBuffEnabled(defId)
    if defId == "amplify" or defId == "dampen" then
        return MageBuffsDB ~= nil and MageBuffsDB.magic == defId
    end
    if defId == "ice" or defId == "mage" then
        return MageBuffsDB ~= nil and MageBuffsDB.armor == defId
    end
    if not MageBuffsDB then return true end
    local key = MAGE.enabledKeys[defId]
    return not key or MageBuffsDB[key] ~= false
end

-- Only Arcane Intellect is about mana: Amplify and Dampen Magic skip nobody.
function MageBuffs_SkipsClass(defId, class)
    return defId == "intellect" and MageBuffsDB ~= nil and MageBuffsDB["skip" .. class] == true
end

function MageBuffs_GetFrameAlpha()
    return MageBuffsDB and MageBuffsDB.frameAlpha or 0.96
end

-- True when the window must not be dragged. Checked in the drag handler
-- rather than by unregistering the drag, which keeps this clear of the secure
-- frame rules and safe to toggle in combat.
function MageBuffs_FrameLocked()
    return MageBuffsDB and MageBuffsDB.lockFrame == true
end

-- Whether a row explains what its clicks will cast, on hover. Only an
-- explicit false turns them off.
function MageBuffs_ShowClickHints()
    return not (MageBuffsDB and MageBuffsDB.showClickHints == false)
end

-- "auto" | "left" | "right". Auto means "wherever there is room", decided
-- fresh each time the popover opens.
function MageBuffs_PopoverSide()
    return (MageBuffsDB and MageBuffsDB.popoverSide) or "auto"
end

function MageBuffs_ShowSolo()
    return MageBuffsDB and MageBuffsDB.showSolo == true
end

function MageBuffs_BuysPowder()
    return not (MageBuffsDB and MageBuffsDB.buyPowder == false)
end

function MageBuffs_HidesInCombat()
    return MageBuffsDB ~= nil and MageBuffsDB.hideInCombat == true
end

-- Seconds left at which a row click renews a buff.
function MageBuffs_RebuffAt(defId)
    local key = REBUFF_KEY[defId] or "rebuff_" .. defId
    return (MageBuffsDB and MageBuffsDB[key] or DEFAULTS[key] or 0) * 60
end

-- The engine's groupMin: nil lets a left click cast Arcane Brilliance, 0 never does.
function MageBuffs_GroupMin()
    if MageBuffsDB and MageBuffsDB.groupMode == "never" then return 0 end
    return nil
end

-- ─── Events ─────────────────────────────────────────────────────────────────

-- On any other class: no options page, no saved table, nothing in chat. Asked at the
-- event, since the class may not be known when this file loads.
local function IsMage()
    local _, class = UnitClass("player")
    return class == "MAGE"
end

local cfgFrame = CreateFrame("Frame", "MageBuffsConfigEvents")
MageBuffs.RegisterEvents(cfgFrame, "PLAYER_LOGIN")
cfgFrame:SetScript("OnEvent", function(self, event, isInitialLogin, isReloadingUi)
    if not IsMage() then return end
    if event == "PLAYER_LOGIN" then
        MageBuffs.RegisterEvents(cfgFrame, "PLAYER_ENTERING_WORLD")
        MageBuffs_EnsureDefaults()
        if ns.RegisterOptions then ns.RegisterOptions() end   -- MageBuffsOptions.lua
        return
    end
    settings:HandleEnteringWorld(isInitialLogin, isReloadingUi)
    if MageBuffs_ForceRebuild then MageBuffs_ForceRebuild() end
end)
