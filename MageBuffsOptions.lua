-- ============================================================================
-- MageBuffsOptions.lua  -  the pages in Esc > Options > AddOns
--
-- Two pages, "MageBuffs" and "Window", built from the shared widgets in Family/. Every
-- change is saved through MageBuffs_SetConfig, then the window is told.
-- ============================================================================

local _, ns = ...

-- Said in chat already, by MageBuffsCompat.lua or MageBuffsFamily.lua.
if not MageBuffs.API or not ns.mage then return end

local F, MAGE, host = ns.family, ns.mage, ns.host

-- ─── What a page reads and writes through ───────────────────────────────────

-- In combat the rows can't change, so a change made then shows when the fight ends.
local function Rebuild()
    if MageBuffs_ForceRebuild then MageBuffs_ForceRebuild() end
end

-- What a change needs besides the rebuild. Each hook is MageBuffs.lua's, looked up
-- guarded: the pages must save a setting even if the window failed to load.
local function ApplyAlpha()
    if MageBuffs_ApplyAlpha then MageBuffs_ApplyAlpha() end
end
-- The left click's spell is chosen at every pick; what a refresh renews is the
-- target already wired to the button for combat.
local function RefreshClicks()
    if MageBuffs_ScheduleRefresh then MageBuffs_ScheduleRefresh() end
end
local EFFECTS = {
    frameAlpha    = ApplyAlpha,
    groupMode     = RefreshClicks,
    showSolo      = function(value)
        if MageBuffs_OnSoloToggle then MageBuffs_OnSoloToggle(value) end
        Rebuild()
    end,
}

-- Complete writes: the value, then what the window does about it.
function host.SetConfig(key, value)
    MageBuffs_SetConfig(key, value)
    local effect = EFFECTS[key] or Rebuild
    effect(value)
end
host.Stores = ns.storesSetting
host.scope = "Settings are saved for this character."
host.icon = MAGE.icon

local O = F.Settings(host)
-- The window's buttons and /mb skin change settings this page may be showing.
function ns.refreshOptions()
    for _, key in ipairs({ "magic", "armor", "skin" }) do
        if O.controls[key] then O.controls[key].Refresh() end
    end
end
local categories = {}       -- the Settings categories: main, window

-- ─── The "MageBuffs" page ─────────────────────────────────────────────────────

local GROUP_TIP = "On: once you know Arcane Brilliance, left-clicking the Intellect row in a group casts it on "
    .. "everyone at once, for one Arcane Powder. Off: every click buffs one person with Arcane Intellect. "
    .. "Right click and playing solo always use Arcane Intellect."

-- Brilliance comes from a book, so it can be known without Arcane Intellect. Then it's the
-- only spell either click can cast, and the page says so.
local function OnlyBrilliance()
    for _, def in ipairs(MAGE.defs) do
        if def.id == "intellect" then return def.hasGroup and not def.hasSingle end
    end
end
local ONLY_BRILLIANCE = "You know Arcane Brilliance but not Arcane Intellect, so Arcane Brilliance is the only spell a "
    .. "click on the Intellect row can cast, for an Arcane Powder, whatever you choose here."

-- Our sections, under the shared sheet's.
local function CastingRows(page)
    return function(col, list)
        O.Section(col, "Amplify or Dampen Magic")
        local magic = O.Group(col)
        list[#list + 1] = O.Dropdown(magic, "magic", "Buff everyone with", {
            { "off", "Neither" }, { "amplify", "Amplify Magic" }, { "dampen", "Dampen Magic" },
        }, { width = 180, tooltip = "Shows that buff's row on the window. The Amp and Damp buttons there "
            .. "change this too. Only one at a time: each replaces the other." })

        O.Section(col, "Your armor")
        local armor = O.Group(col)
        list[#list + 1] = O.Dropdown(armor, "armor", "Keep up on yourself", {
            { "off", "Neither" }, { "ice", "Ice Armor" }, { "mage", "Mage Armor" },
        }, { width = 180, tooltip = "Shows that armor's row on the window; click it to cast it on yourself. The "
            .. "Ice and Mage buttons there change this too. Uses Frost Armor until you learn Ice Armor." })

        O.Section(col, "When to rebuff")
        local when = O.Group(col)
        O.Desc(when, "Clicking a row buffs anyone missing the buff, then anyone with less than this many "
            .. "minutes left. If nobody needs it, the click does nothing. At 0, it waits until the buff is gone. "
            .. "Clicking a name in the list always buffs that person.", { separator = false })
        for _, s in ipairs({ { "intellect", "Arcane Intellect", 10 }, { "amplify", "Amplify Magic", 2 },
            { "dampen", "Dampen Magic", 2 }, { "armor", "Your armor", 5 } }) do
            local max = ns.REBUFF_MAX[s[1]]
            list[#list + 1] = O.Slider(when, "rebuff_" .. s[1], s[2], {
                min = 0, max = max, steps = max, default = s[3],
                format = function(v) return math.floor(v + 0.5) .. " min" end,
            })
        end

        O.Section(col, "Classes to skip")
        local skip = O.Group(col)
        O.Desc(skip, "Clicking a row never buffs a ticked class with Arcane Intellect, and they don't count "
            .. "as missing it. You can still buff one yourself: hover the row and click their name. Arcane "
            .. "Brilliance still reaches them.", { separator = false })
        local names = rawget(_G, "LOCALIZED_CLASS_NAMES_MALE") or {}
        for _, class in ipairs(ns.SKIPPABLE) do
            list[#list + 1] = O.Check(skip, "skip" .. class,
                names[class] or (class:sub(1, 1) .. class:sub(2):lower()))
        end

        O.Section(col, "Left click in a group")
        local box = O.Group(col)
        page.groupMode = O.Check(box, "groupMode", "Use Arcane Brilliance", { tooltip = GROUP_TIP,
            get = function() return host.Get("groupMode") ~= "never" end,
            set = function(on) host.SetConfig("groupMode", on and "always" or "never") end })
        page.onlyBrilliance = O.Desc(box, ONLY_BRILLIANCE, { separator = false, gap = 0, shown = OnlyBrilliance })
        O.Desc(box, "In combat, a change here reaches the buttons after the fight.")
        list[#list + 1] = page.groupMode

        O.Section(col, "Arcane Powder")
        list[#list + 1] = O.Check(O.Group(col), "buyPowder", "Buy it automatically", { tooltip = "When you open "
            .. "a vendor who sells it and you have none, buys 20. Only once you know Arcane Brilliance." })
    end
end

local function BuildMainPage()
    return O.NewPage("MageBuffs", function(page, content)
        local build = F.ClassSheet(O, host, MAGE, { extra = CastingRows(page) })
        return build(page, content)
    end, { title = "MageBuffs " .. MageBuffs.API.AddonVersion("MageBuffs"), noClass = true })
end

-- ─── The "Window" page ──────────────────────────────────────────────────────

local function BuildWindowPage()
    return O.NewPage("Window", function(page, content)
        local list = {}
        local col = O.Column(content)
        col.frame:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)

        O.Section(col, "Visibility and controls")
        local controls = O.Group(col)
        for _, c in ipairs({
            { "showSolo", "Show while solo", "Keep the window open outside a party or raid. "
                .. "/mb hide still closes it." },
            { "hideInCombat", "Hide in combat", "Hide the window when a fight starts and bring it back when "
                .. "it ends. Changed during a fight, it starts with the next one." },
            { "lockFrame", "Lock window position", "Stop the window from being dragged by its header. "
                .. "/mb reset still recentres it, so a locked window can always be recovered." },
            { "showClickHints", "Show click hints", "Hovering a row says what each mouse button "
                .. "will cast, and on whom." },
        }) do
            list[#list + 1] = O.Check(controls, c[1], c[2], { tooltip = c[3] })
        end

        O.Section(col, "Layout")
        local layout = O.Group(col)
        local skins = {}
        for i, id in ipairs(ns.SKIN_ORDER) do skins[i] = { id, ns.SKINS[id].name } end
        list[#list + 1] = O.Dropdown(layout, "skin", "Skin", skins, { width = 180,
            tooltip = "The window's colors. /mb skin goes to the next one. In combat it changes when the fight ends." })
        list[#list + 1] = O.Dropdown(layout, "popoverSide", "Member list", {
            { "auto", "Automatic" }, { "left", "Left" }, { "right", "Right" },
        }, { tooltip = "The side of the window a group's member list opens on. Automatic picks the "
            .. "side with room." })
        list[#list + 1] = O.Slider(layout, "frameAlpha", "Opacity", {
            min = 0.20, max = 1, steps = 16, default = 0.96,
            format = function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end,
        })

        function page.Refresh() O.RefreshControls(list) end
        return function(width) return col:Layout(width) end
    end, { noClass = true })
end

-- ─── Registration and the way in ────────────────────────────────────────────

-- Called at login, on a Mage only (MageBuffsConfig.lua's events). The pages build
-- themselves on their first show. Retail's Settings framework only:
-- InterfaceOptions_AddCategory belongs to the UI this client replaced.
function ns.RegisterOptions()
    if categories.main or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local main = Settings.RegisterCanvasLayoutCategory(BuildMainPage(), "MageBuffs")
    Settings.RegisterAddOnCategory(main)
    categories.main = main
    if Settings.RegisterCanvasLayoutSubcategory then
        categories.window = Settings.RegisterCanvasLayoutSubcategory(main, BuildWindowPage(), "Window")
    end
end

-- With the Settings window already open, the page is selected in place:
-- OpenToCategory reopens the window, which drops a change still waiting for
-- Apply (a graphics setting, say). SelectCategory is Blizzard's own path for
-- that (Blizzard_SettingsPanel.lua:841).
function MageBuffs_OpenConfig()
    local panel = rawget(_G, "SettingsPanel")
    if categories.main and panel and panel:IsShown() and type(panel.SelectCategory) == "function" then
        panel:SelectCategory(categories.main)
    elseif categories.main and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(categories.main:GetID())
    elseif DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(
            "|cff3fc7eb[MageBuffs]|r Options are in Game Menu > Options > AddOns > MageBuffs.")
    end
end

-- For tests/.
MageBuffs._testOptions = { O = O }
