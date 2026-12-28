-- ============================================================================
-- MageBuffsFamily.lua  -  what a Mage casts
--
-- Starts from the shared Mage rules in Family/ (upstream's files, minus the pet code):
-- Arcane Intellect, Amplify and Dampen Magic, the Arcane Powder count. Adds the armor
-- spells, and hands the result to the other files as ns.mage.
-- ============================================================================

local _, ns = ...

-- MageBuffsCompat.lua has already said in chat what's missing.
if not MageBuffs.API then return end

local function Tell(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[MageBuffs]|r " .. text) end
end

-- Anything missing is a broken install: said once, rather than running half an addon.
local FAMILY_API = 1
local F = ns.family
local function Missing()
    if type(F) ~= "table" then return "Family/Family.lua" end
    if F.API ~= FAMILY_API then
        return "recipe interface " .. FAMILY_API .. ", found " .. tostring(F.API)
    end
    if type(F.PlanRestock) ~= "function" then return "Family/Family.lua's PlanRestock" end
    if type(F.recipes) ~= "table" or type(F.recipes.MAGE) ~= "function" then return "Family/Mage.lua" end
    -- The settings pages' files (MageBuffsOptions.lua).
    for _, part in ipairs({ "Settings", "ClassSheet" }) do
        if type(F[part]) ~= "function" then return "Family/" .. part .. ".lua" end
    end
end
local missing = Missing()
if missing then
    Tell("|cffff6666MageBuffs cannot start:|r its Mage rules are missing or from another version ("
        .. missing .. "). Reinstalling MageBuffs should fix it.")
    return
end

-- What the shared rules read. Looked up when they ask: the config loads after this file.
local host = {
    -- nil before the defaults exist.
    Get = function(key)
        local db = MageBuffsDB
        if type(db) ~= "table" then return nil end
        return db[key]
    end,
    -- Guarded: if MageBuffsConfig.lua failed to load, every buff counts as on.
    IsBuffEnabled = function(id) return not MageBuffs_IsBuffEnabled or MageBuffs_IsBuffEnabled(id) end,
    API = MageBuffs.API,
    title = "MageBuffs",
}

local MAGE = F.recipes.MAGE(host)
-- MageBuffs has no "when detected" or "by instance": Amplify and Dampen Magic are on or off.
-- MAGE.instances (which of the two suits each dungeon and raid) is kept for later; nothing
-- shows or reads it yet.
MAGE.modeKeys = {}

-- MageBuffs: your own armor spells (wowhead.com/forever/spell=7302, 168 and 6117: 30
-- minutes, self only). `armor` keeps a row to yourself alone.
local ICE_ARMOR, FROST_ARMOR = 7302, 168
local ICE = { id = "ice", armor = true, snglID = ICE_ARMOR, sngl = "Ice Armor", duration = 1800,
    fallbackIcon = "Interface\\Icons\\Spell_Frost_FrostArmor02" }
-- The rows show in this order: Arcane Intellect, your armor, then Amplify or Dampen.
table.insert(MAGE.defs, 2, ICE)
table.insert(MAGE.defs, 3, { id = "mage", armor = true, snglID = 6117, sngl = "Mage Armor", duration = 1800,
    fallbackIcon = "Interface\\Icons\\Spell_MageArmor" })

-- Every rank as [spell ID] = the level it's learned at (wowhead.com/forever/spells/
-- abilities/mage, 2026-12-26). Somebody with a lower rank than yours counts as missing it.
local ICE_RANKS = { [7302] = 30, [7320] = 40, [10219] = 50, [10220] = 60 }
local FROST_RANKS = { [168] = 1, [7300] = 10, [7301] = 20 }
local RANKS = {
    intellect = { [1459] = 1, [1460] = 14, [1461] = 28, [10156] = 42, [10157] = 56 },
    amplify = { [1008] = 18, [8455] = 30, [10169] = 42, [10170] = 54 },
    dampen = { [604] = 12, [8450] = 24, [8451] = 36, [10173] = 48, [10174] = 60 },
    ice = ICE_RANKS,
    mage = { [6117] = 34, [22782] = 46, [22783] = 58 },
}
for _, def in ipairs(MAGE.defs) do
    def.ranks = RANKS[def.id]
    -- Arcane Brilliance gives the same 31 Intellect as rank 5.
    if def.id == "intellect" then def.groupRanks = { [23028] = 56 } end
end

-- Before Ice Armor is learned its row is Frost Armor's. Called before spells refresh.
function ns.pickIceArmor()
    local function knowsAny(ranks)
        for id in pairs(ranks) do if MageBuffs.API.KnowsSpell(id) then return true end end
    end
    local frost = not knowsAny(ICE_RANKS) and knowsAny(FROST_RANKS)
    ICE.snglID, ICE.ranks = frost and FROST_ARMOR or ICE_ARMOR, frost and FROST_RANKS or ICE_RANKS
end

-- Your armor's row lists only you.
function MAGE.membersFor(def, members)
    if not def.armor then return members end
    for _, m in ipairs(members) do
        if UnitIsUnit(m.unit, "player") then return { m } end
    end
    return {}
end
ns.mage = MAGE
-- MageBuffsOptions.lua adds what only the settings pages use.
ns.host = host
