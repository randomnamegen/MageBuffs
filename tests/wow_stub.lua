-- A small stand-in for the WoW Forever client: enough to load MageBuffs whole and press its
-- buttons. Like the client, it refuses to show, hide or rewire a secure frame, or a frame that
-- holds one, during combat.
WoW = { units = {}, auras = {}, range = {}, known = {}, spells = {}, combat = false, timers = {},
        frames = {}, chat = {}, now = 1000, class = "MAGE", items = {}, secret = false }

local function noop() end
local PROTECTED = { Show = true, Hide = true, SetAttribute = true, SetPoint = true,
                    ClearAllPoints = true, SetSize = true, SetShown = true }
local NUMBERS = { GetWidth = 200, GetHeight = 20, GetStringWidth = 50, GetStringHeight = 12,
                  GetLeft = 400, GetRight = 600, GetTop = 500, GetBottom = 300, GetScale = 1,
                  GetEffectiveScale = 1, GetAlpha = 1, GetFrameLevel = 1, GetVerticalScroll = 0 }
local M = {}
local meta = {}
local function widget(kind, name, parent, template)
    local f = setmetatable({ _kind = kind, _name = name, _parent = parent, _shown = true,
        _scripts = {}, _events = {}, _attrs = {}, _points = {} }, meta)
    if template and template:find("Secure", 1, true) then
        local p = f
        while p and p ~= UIParent do p._protected = true; p = p._parent end
    end
    return f
end
meta.__index = function(self, key)
    local fn = M[key]
    if not fn then
        if type(key) ~= "string" or not key:match("^[A-Z]") or key == "ScrollBar" then return nil end
        if NUMBERS[key] then fn = function() return NUMBERS[key] end
        elseif key:match("^Create") then fn = function(s) return widget(key:sub(7), nil, s) end
        else fn = noop end
    end
    if PROTECTED[key] then
        return function(s, ...)
            if s._protected and WoW.combat then
                error("ADDON_ACTION_BLOCKED: " .. key .. " on a secure frame in combat", 2)
            end
            return fn(s, ...)
        end
    end
    return fn
end
function M:Show()
    local was = self._shown; self._shown = true
    if not was and self._scripts.OnShow then self._scripts.OnShow(self) end
end
function M:Hide() self._shown = false end
function M:SetShown(on) if on then self:Show() else self:Hide() end end
function M:IsShown() return self._shown end
function M:IsVisible() return self._shown end
function M:IsMouseOver() return self._mouse == true end
function M:SetAttribute(k, v) self._attrs[k] = v end
function M:GetAttribute(k) return self._attrs[k] end
function M:SetScript(k, fn) self._scripts[k] = fn end
function M:GetScript(k) return self._scripts[k] end
function M:HookScript(k, fn)
    local old = self._scripts[k]
    self._scripts[k] = function(...) if old then old(...) end fn(...) end
end
function M:RegisterEvent(ev) self._events[ev] = true return true end
function M:SetTextColor(r, g, b) self._color = { r, g, b } end
function M:SetColorTexture(r, g, b, a) self._color = { r, g, b, a } end
function M:SetShadowColor(_, _, _, a) self._shadow = a end
function M:SetText(t) self._text = t end
function M:GetText() return self._text end
function M:SetChecked(v) self._checked = v end
function M:GetChecked() return self._checked end
function M:GetParent() return self._parent end
function M:GetObjectType() return self._kind end
function M:GetName() return self._name end
function M:GetRegions() end
function M:GetFontString() return nil end
function M:SetPoint(...) self._points[1] = { ... } end
function M:ClearAllPoints() self._points = {} end
function M:GetPoint() if self._points[1] then return unpack(self._points[1]) end end
function M:GetCenter() return 500, 400 end
function M:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end

UIParent = widget("Frame", "UIParent")
function CreateFrame(kind, name, parent, template)
    local f = widget(kind, name, parent, template)
    WoW.frames[#WoW.frames + 1] = f
    if name then _G[name] = f end
    return f
end
GameTooltip = widget("GameTooltip", "GameTooltip")
function GameTooltip:SetOwner(o) self._owner, self._lines = o, {} end
function GameTooltip:GetOwner() return self._owner end
function GameTooltip:SetText(t) self._lines = { t } end
function GameTooltip:AddLine(t) self._lines[#self._lines + 1] = t end
function GameTooltip:AddDoubleLine(a, b) self._lines[#self._lines + 1] = a .. " | " .. b end
function WoW.tip() return table.concat(GameTooltip._lines or {}, "\n") end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, t) WoW.chat[#WoW.chat + 1] = t end }

SlashCmdList, Enum = {}, { SpellBookSpellBank = { Player = 0 } }
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
date, time, strmatch = os.date, os.time, string.match
GetTime = function() return WoW.now end
GetServerTime = GetTime
GetLocale = function() return "enUS" end
GetBuildInfo = function() return "1.60.1", "71619", "Dec 2026", 16001 end
InCombatLockdown = function() return WoW.combat end
IsInRaid = function() return false end
IsInGroup = function() return GetNumGroupMembers() > 0 end
GetNumGroupMembers = function()
    local n = 0
    for _ in pairs(WoW.units) do n = n + 1 end
    return n > 1 and n or 0
end
GetInstanceInfo = function() return "Kalimdor", "none", 0, "", 0, 0, false, 1 end
GetScreenWidth, GetScreenHeight = function() return 1920 end, function() return 1080 end
UnitExists = function(u) return WoW.units[u] ~= nil end
UnitIsConnected = function(u) return WoW.units[u] ~= nil and WoW.units[u].offline ~= true end
UnitIsDeadOrGhost = function(u) return WoW.units[u] ~= nil and WoW.units[u].dead == true end
UnitClass = function(u)
    local c = u == "player" and WoW.class or (WoW.units[u] and WoW.units[u].class)
    if c then return c:sub(1, 1) .. c:sub(2):lower(), c end
end
UnitLevel = function(u) return WoW.units[u] and WoW.units[u].level or 60 end
UnitName = function(u) return WoW.units[u] and WoW.units[u].name end
UnitGUID = function(u) return WoW.units[u] and "guid-" .. WoW.units[u].name end
UnitIsUnit = function(a, b) return a == b end
RAID_CLASS_COLORS = { WARRIOR = { r = 198/255, g = 155/255, b = 109/255 },
    PALADIN = { r = 244/255, g = 140/255, b = 186/255 },
    HUNTER = { r = 170/255, g = 211/255, b = 114/255 },
    ROGUE = { r = 255/255, g = 244/255, b = 104/255 },
    PRIEST = { r = 255/255, g = 255/255, b = 255/255 },
    SHAMAN = { r = 0/255, g = 112/255, b = 221/255 },
    MAGE = { r = 63/255, g = 199/255, b = 235/255 },
    WARLOCK = { r = 135/255, g = 136/255, b = 238/255 },
    DRUID = { r = 255/255, g = 124/255, b = 10/255 } }
CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
C_Timer = { After = function(d, fn) WoW.timers[#WoW.timers + 1] = fn end }
C_AddOns = { GetAddOnMetadata = function() return "1.0.0" end, IsAddOnLoaded = function() return false end }
C_Item = { GetItemCount = function(id) return WoW.items[id] or 0 end }
C_Container = {}     -- filled in by the tests that visit a vendor
C_Secrets = { ShouldAurasBeSecret = function() return WoW.secret end }
C_Spell = {
    GetSpellInfo = function(s)
        for id, name in pairs(WoW.spells) do if s == id or s == name then return { name = name, iconID = id } end end
    end,
    IsSpellInRange = function(spell, unit)
        if spell == "Arcane Brilliance" then return nil end      -- as the live client answers
        return WoW.range[unit] ~= false
    end,
}
C_SpellBook = { IsSpellKnown = function(id) return WoW.known[id] == true end }
C_UnitAuras = { GetAuraDataByIndex = function(unit, i)
    if WoW.secret then error("secret value") end
    local a = WoW.auras[unit]
    if i == 1 and a then return { name = a.name, spellId = a.id, duration = 3600, expirationTime = WoW.now + a.left } end
end }

function WoW.flush() -- run what C_Timer holds, a few generations deep
    for _ = 1, 5 do
        local due = WoW.timers; WoW.timers = {}
        for _, fn in ipairs(due) do fn() end
    end
end
function WoW.fire(ev, ...)
    for _, f in ipairs(WoW.frames) do
        if f._events[ev] and f._scripts.OnEvent then f._scripts.OnEvent(f, ev, ...) end
    end
end
