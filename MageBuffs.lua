-- ============================================================================
-- MageBuffs  -  one-click Mage buffs for your group
-- World of Warcraft: Forever 1.60.1  ·  /mb, /mb help
--
-- Forked from Magely Forever. The engine and window are in Libs/MageBuffsEngine, what a
-- Mage casts is in Family/ and MageBuffsFamily.lua, and settings are in MageBuffsConfig.lua.
-- This file puts them together: the events and the slash commands.
--
-- A row per group, per buff. Left click: Arcane Brilliance once you know it, else the
-- single buff. Right click: the single buff. Hover: who has it, by name.
-- ============================================================================

local _, ns = ...
local addonName = "MageBuffs"

-- ─── Compat layer (MageBuffsCompat.lua, loaded first) ───────────────────────────
local API = MageBuffs.API

-- If either is missing, MageBuffsCompat.lua or MageBuffsFamily.lua has said so in chat.
if not API or not ns.mage then return end

-- The buffs, who each row covers and the Arcane Powder count (MageBuffsFamily.lua).
local MAGE = ns.mage

local VERSION = API.AddonVersion(addonName)

-- The spells. The engine fills in their names and which ones you know; `duration` is a
-- starting guess, replaced by what live buffs report.
local DEFS = MAGE.defs

-- ─── The buff engine ─────────────────────────────────────────────────────────
-- Reads buffs, remembers them through combat, and picks who a click goes to.
local engine = MageBuffs.GB.Engine({
    defs       = DEFS,
    showSolo      = function() return MageBuffs_ShowSolo() end,
    isBuffEnabled = function(defId) return MageBuffs_IsBuffEnabled(defId) end,
    rebuffAt        = function(def) return MageBuffs_RebuffAt(def.id) end,
    skips           = function(def, class) return MageBuffs_SkipsClass(def.id, class) end,
    membersFor      = MAGE.membersFor,    -- your armor's row lists only you
    learnDuration   = function(spell, secs) MageBuffs_LearnDuration(spell, secs) end,
    learnedDuration = function(spell) return MageBuffs_GetLearnedDuration(spell) end,
})

MageBuffs.engine = engine

-- What you know changes as you level, so this runs again on every spell or talent change.
local function RefreshSpellData()
    ns.pickIceArmor()
    engine:RefreshSpells()
    MAGE.refresh()
end

-- ─── State ───────────────────────────────────────────────────────────────────
local g_IsMage = false
-- Settings writes go through MageBuffsConfig's single write path. Guarded: if
-- MageBuffsConfig failed to load, a bare call would throw from a drag or a
-- refresh instead of quietly doing nothing.
local function SetConfig(key, value)
    if MageBuffs_SetConfig then MageBuffs_SetConfig(key, value) end
end

-- ─── The window ──────────────────────────────────────────────────────────────
local ui = MageBuffs.GB.UI({
    engine  = engine,                   -- owner is the instance's: GB.UI fills it in
    title   = "MageBuffs",              -- the skin colours it
    skin    = function() return MageBuffs_Skin() end,
    version = VERSION,
    appearance = MAGE.appearance,
    unknownClassIcon = MAGE.icon,
    footerItems = MAGE.footerItems,
    alpha       = function() return MageBuffs_GetFrameAlpha and MageBuffs_GetFrameAlpha() or 0.96 end,
    -- Guarded: if MageBuffsConfig.lua failed to load, the window can still be dragged.
    locked      = function() return MageBuffs_FrameLocked and MageBuffs_FrameLocked() or false end,
    popoverSide = function() return MageBuffs_PopoverSide and MageBuffs_PopoverSide() or "auto" end,
    showClickHints = function() return not MageBuffs_ShowClickHints or MageBuffs_ShowClickHints() end,
    toggles     = function() return ns.magicToggles() end,
    hideInCombat = function() return MageBuffs_HidesInCombat and MageBuffs_HidesInCombat() end,
    groupMin    = function() if MageBuffs_GroupMin then return MageBuffs_GroupMin() end end,
    getPos = function()
        if not MageBuffsDB then return nil, "MageBuffsDB was nil" end
        if not MageBuffsDB.pos then return nil, "MageBuffsDB.pos was nil" end
        return MageBuffsDB.pos
    end,
    setPos     = function(pos) SetConfig("pos", pos) end,
    setVisible = function(visible) SetConfig("visible", visible) end,
    -- The game won't hide the window in combat, so say when it will go. `manual`: you
    -- asked, rather than the group emptying.
    onCloseDeferred = function(_, manual)
        if manual then
            DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[MageBuffs]|r The window closes when you leave combat.")
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[MageBuffs]|r Nothing to show here now:"
                .. " the window closes itself when you leave combat.")
        end
    end,
})

-- When the window opens by itself, and when it must not (you closed it).
local vis = MageBuffs.GB.Visibility({
    ui            = ui,
    isMyClass     = function() return g_IsMage end,
    showSolo      = function() return MageBuffs_ShowSolo() end,
    getPreference = function()
        if not MageBuffsDB then return nil end
        return MageBuffsDB.visible
    end,
    setPreference = function(v) SetConfig("visible", v) end,
})

-- When the game refuses a buff ("A more powerful spell is already active"), clicks skip
-- that person for a while. The engine wants these events whole, so they get a frame.
local refusalFrame = CreateFrame("Frame")
refusalFrame:SetScript("OnEvent", function(_, event, ...) ui:RefusalEvent(event, ...) end)

-- ─── Global hooks for MageBuffsConfig.lua ──────────────────────────────────────

function MageBuffs_ScheduleRefresh()
    ui:ScheduleRefresh()
end

-- A setting or spell may have added or removed rows. Rebuilds an open window, and brings
-- back one that closed for want of rows, but never one the player closed. In combat it
-- waits for the fight to end.
function MageBuffs_ForceRebuild()
    vis:ContentChanged()
end

-- In combat this waits for the fight to end.
function MageBuffs_OnSoloToggle(enabled)
    vis:SoloToggled(enabled)
end

function MageBuffs_ApplyAlpha()
    ui:ApplyAppearance()
end

local function Say(text) DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[MageBuffs]|r " .. text) end

-- The player asked for the window. If it can't show, say why.
local function ShowWindow()
    SetConfig("visible", true)
    ui:Update()
    if ui.combatHidden then
        Say("The window is hidden in combat. It comes back after the fight.")
        return
    end
    if ui:IsVisible() then return end
    if InCombatLockdown() then
        Say("The window opens when you leave combat.")
    elseif GetNumGroupMembers() == 0 and not MageBuffs_ShowSolo() then
        Say("The window opens when you join a group. For solo, tick Show while solo in /mb config.")
    else
        Say("Nothing to show: no buffs are turned on, or you haven't learned them yet.")
    end
end

-- ─── The on/off buttons ─────────────────────────────────────────────────────
-- Under the rows: Amplify or Dampen Magic on everyone, Ice or Mage Armor on yourself
-- (and /mb amplify, dampen, ice, mage). On means that buff's row shows. The two in a
-- pair replace each other, so they share a setting: turning one on turns the other off.
local MAGIC = { { id = "amplify", text = "Amp" }, { id = "dampen", text = "Damp" },
                { id = "ice", text = "Ice" }, { id = "mage", text = "Mage" } }
local function DefOf(id) for _, def in ipairs(DEFS) do if def.id == id then return def end end end

-- Returns whether it is now on.
function ns.toggleMagic(id)
    local def, on = DefOf(id), not MageBuffs_IsBuffEnabled(id)
    if on and not def.hasSingle then
        Say("You haven't learned " .. def.sngl .. " yet.")
        return false
    end
    SetConfig(def.armor and "armor" or "magic", on and id or "off")
    if ns.refreshOptions then ns.refreshOptions() end
    Say(def.sngl .. (not on and " off." or def.armor and " on: click its row to cast it on yourself."
            or " on: click its row to buff the group, one person per click.")
        .. (InCombatLockdown() and ui:IsVisible() and " The window changes when you leave combat." or ""))
    vis:ContentChanged()
    return on
end

function ns.magicToggles()
    local out = {}
    for _, m in ipairs(MAGIC) do
        local def, on = DefOf(m.id), MageBuffs_IsBuffEnabled(m.id)
        if def.hasSingle then
            out[#out + 1] = { icon = API.SpellIcon(def.snglID, def.fallbackIcon), text = m.text, on = on,
                title = def.sngl .. (on and " (on)" or " (off)"),
                tip = on and "Click to stop."
                    or def.armor and "Click to keep it up on yourself. Its row appears above; click that to cast it."
                    or "Click to start buffing everyone with it. Its row appears above; each click there buffs one person.",
                click = function() ns.toggleMagic(m.id) end }
        end
    end
    return out
end

-- ─── A vendor visit ─────────────────────────────────────────────────────────
-- Out of Arcane Powder and at a vendor who sells it: buy 20. Not before Arcane
-- Brilliance is learned, which is all it's for. F.PlanRestock keeps the purchase within
-- your gold, your bag room and the vendor's stock. The options page can turn it off.
local POWDER_BUY = 20

-- [itemID] = { before, requested }. The record is also the guard against buying
-- twice, so it lives until everything arrived or its own timeout.
local pendingRestock = {}
local RESTOCK_TIMEOUT = 10

-- A record settles once everything requested has arrived, or at its timeout with whatever
-- did. Until then a bag update leaves it be.
local function SettleRestock(itemID, record, timedOut)
    local gained = API.CountItem(itemID) - record.before
    if gained < record.requested and not timedOut then return end
    pendingRestock[itemID] = nil
    if gained > 0 then
        Say("You were out of " .. MAGE.restock.names[itemID] .. ", so I bought " .. gained .. ".")
    end
end

local function ReportRestock()
    for itemID, record in pairs(pendingRestock) do SettleRestock(itemID, record, false) end
end

local function RestockReagents()
    if not MageBuffs_BuysPowder() then return end
    local restock = MAGE.restock
    local wanted = {}
    for _, itemID in ipairs(restock.items()) do wanted[itemID] = true end
    local offers = {}
    for index = 1, API.MerchantItemCount() do
        local itemID, info = API.MerchantItem(index)
        if itemID and wanted[itemID] and not pendingRestock[itemID] and API.CountItem(itemID) == 0 then
            local partial, empty, stackSize = API.BagRoom(itemID)
            offers[#offers + 1] = { index = index, itemID = itemID, info = info,
                count = API.CountItem(itemID), partial = partial, empty = empty, stackSize = stackSize,
                maxPerCall = API.MerchantItemMaxStack(index) }
        end
    end
    if #offers == 0 then return end
    local plan = ns.family.PlanRestock({ target = POWDER_BUY, money = API.Money(), offers = offers })
    if #plan == 0 then
        Say("You're out of Arcane Powder, but I couldn't buy any here. Check your gold and bag space.")
    end
    for _, item in ipairs(plan) do
        local itemID, before, bought = item.itemID, API.CountItem(item.itemID), 0
        -- A call that raises a Lua error ends this item's purchase. A refusal the
        -- client reports afterwards ("Internal Bag Error") doesn't stop the later
        -- calls: the record then settles on what arrives.
        for _, n in ipairs(item.calls) do
            if not API.BuyMerchantItem(item.index, n) then break end
            bought = bought + n
        end
        if bought > 0 then
            local record = { before = before, requested = bought }
            pendingRestock[itemID] = record
            -- This purchase's own timeout: a timer whose record was settled, or
            -- replaced by a newer purchase, does nothing.
            C_Timer.After(RESTOCK_TIMEOUT, function()
                if pendingRestock[itemID] == record then SettleRestock(itemID, record, true) end
            end)
        end
    end
end

-- ─── Events ──────────────────────────────────────────────────────────────────

-- Through the bridge: this client throws on an unknown event, and the bridge says which.
local evtFrame = CreateFrame("Frame", "MageBuffsEvents")
MageBuffs.RegisterEvents(evtFrame, "PLAYER_LOGIN")

-- On another class none of this is registered.
local function RegisterGameplayEvents()
    MageBuffs.RegisterEvents(evtFrame,
        "READY_CHECK",
        "UNIT_AURA",
        "RAID_ROSTER_UPDATE",
        "GROUP_ROSTER_UPDATE",
        "GROUP_JOINED",
        "PLAYER_TALENT_UPDATE",
        "ACTIVE_TALENT_GROUP_CHANGED",
        "PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED",
        "BAG_UPDATE",
        "SPELLS_CHANGED",
        "MERCHANT_SHOW",
        "BAG_UPDATE_DELAYED")
    MageBuffs.RegisterEvents(refusalFrame, unpack(ui:RefusalEvents()))
end

evtFrame:SetScript("OnEvent", function(self, event, arg1, arg2)
    if event == "PLAYER_LOGIN" then
        local _, cls = UnitClass("player")
        g_IsMage = (cls == "MAGE")
        -- Class-specific: on anyone else it builds nothing and says nothing.
        if not g_IsMage then return end
        RegisterGameplayEvents()

        MageBuffs_EnsureDefaults()
        if MageBuffsDB.visible == nil then SetConfig("visible", true) end

        -- Resolve localized spell names and what this mage knows before
        -- anything reads DEFS. Init applies the colours and opacity.
        RefreshSpellData()
        ui:Init()

        -- Opens it in a group, or solo if that's on, unless the player had closed it.
        vis:Login()

        Say("Loaded. /mb shows or hides the window, /mb help lists the rest.")
        return
    end

    if not g_IsMage then return end

    if event == "READY_CHECK" then
        vis:ReadyCheck()

    elseif event == "UNIT_AURA" then
        -- Asked even while the window is hidden: it also clears remembered refusals.
        if engine:AuraEventIsRelevant(arg1, arg2) and ui:IsVisible() then ui:ScheduleRefresh() end

    elseif event == "GROUP_JOINED" then
        vis:GroupJoined()

    elseif event == "RAID_ROSTER_UPDATE" or event == "GROUP_ROSTER_UPDATE" then
        engine:PruneCache()     -- first: party1 may be somebody else now
        vis:RosterChanged()

    elseif event == "PLAYER_TALENT_UPDATE" or event == "SPELLS_CHANGED"
        or event == "ACTIVE_TALENT_GROUP_CHANGED"
    then
        -- The spellbook can arrive after login, so this may be what gives the window rows.
        RefreshSpellData()
        ui:ApplyAppearance()
        -- In combat only the powder count can change; the rows follow the fight.
        if ui:IsVisible() and InCombatLockdown() then
            ui:RefreshFooter()
        else
            vis:ContentChanged()
        end

    elseif event == "PLAYER_REGEN_DISABLED" then
        ui:OnCombatStart()      -- closes an open member list before the lock

    elseif event == "PLAYER_REGEN_ENABLED" then
        -- What combat deferred - a close, a drag, a rebuild, a show.
        ui:OnCombatEnd()

    elseif event == "BAG_UPDATE" then
        if ui:IsVisible() then ui:RefreshFooter() end

    elseif event == "MERCHANT_SHOW" then
        RestockReagents()

    elseif event == "BAG_UPDATE_DELAYED" then
        ReportRestock()
    end
end)

-- ─── Spell report ────────────────────────────────────────────────────────────
-- For /mb debug: the spell names this client gave us. One still in English on another
-- language's client reads as missing on everyone.
local FROM_NOTE = {
    resolved   = "",
    remembered = " (remembered)",
    fallback   = " |cffff6666(UNRESOLVED - English name)|r",
}

local function LiveLibraryMinor()
    local lib, live = LibStub("MageBuffsEngine-1.0", true)
    if not live then return "?" end
    if lib.ready ~= live then
        return tostring(live) .. " (incomplete; r" .. tostring(lib.ready) .. " complete)"
    end
    return live
end

local function PrintSpellReport()
    if not DEFAULT_CHAT_FRAME then return end
    local report = engine:SpellReport()
    Say("Spell names, as this client gave them:")
    DEFAULT_CHAT_FRAME:AddMessage(string.format("  locale %s, game build %s, MageBuffs %s, library r%s",
        tostring(report.locale), tostring(API.ClientBuild and API.ClientBuild() or "?"),
        tostring(VERSION), tostring(LiveLibraryMinor())))
    for _, entry in ipairs(report) do
        for _, form in ipairs(entry.forms) do
            DEFAULT_CHAT_FRAME:AddMessage(string.format("  %-9s %-6s %s%s%s",
                entry.id, form.role, tostring(form.name),
                FROM_NOTE[form.from] or "", form.known and "" or " - not learned"))
        end
    end
    for _, r in ipairs(report.ranks or {}) do
        DEFAULT_CHAT_FRAME:AddMessage(string.format(
            "  |cffff6666rank unreadable|r  %s  - the client says \"%s\"",
            tostring(r.name), tostring(r.subtext)))
    end
    if (report.unresolved or 0) > 0 then
        DEFAULT_CHAT_FRAME:AddMessage("  |cffff6666" .. report.unresolved
            .. " name(s) could not be read from the client.|r Buffs MageBuffs cannot name are "
            .. "read as missing on everyone. Please report this with the lines above.")
    end
end

-- ─── Slash commands ──────────────────────────────────────────────────────────

SLASH_MAGEBUFFS1 = "/mb"
SLASH_MAGEBUFFS2 = "/magebuffs"
SlashCmdList["MAGEBUFFS"] = function(msg)
    local cmd = strtrim(msg or ""):lower()

    -- Class-specific: on anyone else there is no window to show and nothing
    -- to save, so say that once rather than building frames for nothing.
    if not g_IsMage then
        Say("MageBuffs manages Mage buffs; it does nothing on this character.")
        return
    end

    if cmd == "help" then
        for _, line in ipairs({
            { "/mb", "show or hide the window" },
            { "/mb amplify, dampen, ice, mage", "turn that buff on or off" },
            { "/mb skin", "next skin" },
            { "/mb config", "options" },
            { "/mb reset", "move the window back to the middle" },
        }) do
            DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb" .. line[1] .. "|r - " .. line[2])
        end

    elseif cmd == "config" or cmd == "options" or cmd == "settings" or cmd == "opt" then
        if MageBuffs_OpenConfig then MageBuffs_OpenConfig() end

    elseif cmd == "amplify" or cmd == "dampen" or cmd == "ice" or cmd == "mage" then
        if ns.toggleMagic(cmd) and not ui:IsVisible() then ShowWindow() end

    elseif cmd == "skin" then
        local order, at = ns.SKIN_ORDER, 0
        for i, id in ipairs(order) do if MageBuffs_Skin().id == id then at = i end end
        local id = order[at % #order + 1]
        SetConfig("skin", id)
        if ns.refreshOptions then ns.refreshOptions() end
        if MageBuffs_ForceRebuild then MageBuffs_ForceRebuild() end
        Say("Skin: " .. ns.SKINS[id].name .. "." .. (InCombatLockdown() and " It changes when you leave combat." or ""))

    elseif cmd == "reset" then
        if ui:ResetPosition() then
            Say("Window position reset.")
        else
            -- Re-anchoring the window is blocked in combat: it parents secure
            -- buttons, so the move waits.
            Say("Window position reset - it moves when combat ends.")
        end
        -- Reset deliberately ignores the lock, so a locked window dragged
        -- somewhere unreachable can always be recovered. The trap is what
        -- comes next: centred AND still locked reads exactly like "the
        -- position is not saved".
        if MageBuffs_FrameLocked and MageBuffs_FrameLocked() then
            Say("|cffffcc00The window is locked|r - untick " ..
                "|cffffffffLock window position|r in |cffffffff/mb config|r to move it.")
        end

    elseif cmd == "debug" then
        -- Not in the help: for when something is wrong. First, why the window is where it is.
        local p = MageBuffsDB and MageBuffsDB.pos
        Say("position diagnostic:")
        DEFAULT_CHAT_FRAME:AddMessage("  saved: " .. (p and string.format(
            "%s/%s  %.1f, %.1f", tostring(p.point), tostring(p.relPoint),
            tonumber(p.x) or 0/0, tonumber(p.y) or 0/0) or "|cffff6666nothing saved|r"))
        local restore = ui:RestoreInfo()
        DEFAULT_CHAT_FRAME:AddMessage("  last restore: " .. tostring(restore.log))
        if restore.skips > 0 then
            DEFAULT_CHAT_FRAME:AddMessage(string.format(
                "    (%d refresh%s since, which leave the position alone)",
                restore.skips, restore.skips == 1 and "" or "es"))
        end
        local main = ui:MainFrame()
        if main then
            local pt, rel, relPt, x, y = main:GetPoint()
            DEFAULT_CHAT_FRAME:AddMessage(string.format(
                "  frame now: %s/%s  %.1f, %.1f  (relativeTo %s)",
                tostring(pt), tostring(relPt), tonumber(x) or 0/0, tonumber(y) or 0/0,
                rel and (rel.GetName and rel:GetName() or "unnamed") or "nil"))
        else
            DEFAULT_CHAT_FRAME:AddMessage("  frame now: |cffff6666not built|r")
        end
        DEFAULT_CHAT_FRAME:AddMessage("  locked: " ..
            tostring(MageBuffs_FrameLocked and MageBuffs_FrameLocked() or false))
        PrintSpellReport()

    elseif cmd == "hide" or cmd == "close" then
        ui:Close(true)      -- onCloseDeferred says so if combat refuses it

    elseif cmd == "show" then
        ShowWindow()

    else
        -- Hidden for the fight, it's open as far as the player's choice goes: say so
        -- rather than closing it.
        if ui:IsVisible() and not ui.combatHidden then
            ui:Close(true)
        else
            ShowWindow()
        end
    end
end

-- For tests/.
MageBuffs._test = { ui = ui }
