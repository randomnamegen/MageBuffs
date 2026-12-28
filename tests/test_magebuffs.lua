-- MageBuffs' changes from Magely, driven through the real addon files.
--   cd tests && luajit test_magebuffs.lua
dofile("wow_stub.lua")
local ROOT, pass, fail = "../", 0, 0
local function eq(got, want, what)
    if got == want then pass = pass + 1
    else fail = fail + 1; io.write("FAIL ", what, "\n  want ", tostring(want), "\n  got  ", tostring(got), "\n") end
end
local function has(text, want, what) eq((text or ""):find(want, 1, true) ~= nil, true, what .. " [" .. tostring(text) .. "]") end

WoW.spells = { [1459] = "Arcane Intellect", [23028] = "Arcane Brilliance", [1008] = "Amplify Magic", [604] = "Dampen Magic" }
WoW.known[1459] = true
WoW.units.player = { name = "Me", class = "MAGE" }

-- Load every file the TOC lists, in its order, as the client does.
local ns = {}
local function load(path)
    if path:match("%.xml$") then
        for file in io.open(ROOT .. path):read("*a"):gmatch('<Script file="([^"]+)"') do
            load(path:match("^(.*/)") .. file:gsub("\\", "/"))
        end
    else assert(loadfile(ROOT .. path))("MageBuffs", ns) end
end
for line in io.lines(ROOT .. "MageBuffs.toc") do
    line = line:gsub("[\r\n]", "")
    if line ~= "" and not line:match("^#") then load((line:gsub("\\", "/"))) end
end
eq(next(MageBuffs.eventFailures), nil, "no event was refused")
WoW.fire("PLAYER_LOGIN"); WoW.fire("PLAYER_ENTERING_WORLD", true, false)
local ui, engine = MageBuffs._test.ui, MageBuffs.engine

local FULL = { name = "Arcane Intellect", left = 3000 }
local function party(auras, members)
    WoW.combat, WoW.secret, WoW.range = false, false, {}
    WoW.units = { player = { name = "Me", class = "MAGE" } }
    for i, m in ipairs(members or { { "Pria", "PRIEST" }, { "Wara", "WARRIOR" }, { "Drud", "DRUID" } }) do
        WoW.units["party" .. i] = { name = m[1], class = m[2] }
    end
    WoW.auras = auras
    ui:Update(); WoW.flush()
    return ui.rows[1]
end
local function click(row, button)
    row._scripts.PreClick(row, button or "LeftButton")
    local n = button == "RightButton" and 2 or 1
    local spell = row:GetAttribute("spell" .. n)
    return spell and row:GetAttribute("unit" .. n) or nil, spell
end

---- 1. A single buff doesn't land on somebody who already has it --------------------------
local r = party({ player = FULL, party1 = FULL })                 -- the druid (party3) needs it
WoW.range.party3 = false
for _, b in ipairs({ "LeftButton", "RightButton" }) do
    local unit, spell = click(r, b)
    eq(unit, "party3", b .. ": aims at the unbuffed druid out of range, not at a buffed member")
    eq(spell, "Arcane Intellect", b .. ": with the single buff")
end
ui:RowEnter(r)
has(WoW.tip(), "Drud |cffffd91a(out of range)|r", "the hint says they're out of range")
WoW.auras.party1 = nil
eq(click(r), "party1", "somebody unbuffed in range still goes first")
WoW.auras.party1 = FULL; WoW.range.party3 = nil
eq(click(r), "party3", "and the druid once they walk into range")
WoW.auras.party3 = { name = "Arcane Intellect", left = 60 }
eq(click(r), "party3", "everyone has it: the click renews the one running out")

-- The group buff keeps its aim: it covers whoever is around the caster.
WoW.known[23028] = true; WoW.fire("SPELLS_CHANGED")
r = party({ player = FULL, party1 = FULL }); WoW.range.party3 = false
local unit, spell = click(r)
eq(spell, "Arcane Brilliance", "with Brilliance learned, left click is the group buff")
eq(unit ~= "party3", true, "aimed at somebody near")
unit, spell = click(r, "RightButton")
eq(unit .. "/" .. spell, "party3/Arcane Intellect", "and right click waits for the druid")
WoW.known[23028] = nil; WoW.fire("SPELLS_CHANGED")

---- 2. The member list closes when combat starts ------------------------------------------
r = party({})
r._mouse = true; r._scripts.OnEnter(r)
eq(ui.pop:IsShown(), true, "hovering a row opens the member list")
WoW.fire("PLAYER_REGEN_DISABLED")
r._scripts.OnEnter(r)                                     -- a hover in the same frame
eq(ui.pop:IsShown(), false, "it closes as combat starts, and a hover can't reopen it")
WoW.combat = true
r._scripts.OnEnter(r); ui:MainTick(1); ui:PopoverTick(1)
eq(ui.pop:IsShown(), false, "it stays closed during the fight")
has(WoW.tip(), "Needs it", "the row's tooltip still lists who needs the buff")
WoW.combat = false; WoW.fire("PLAYER_REGEN_ENABLED"); WoW.flush()
r._scripts.OnEnter(r)
eq(ui.pop:IsShown(), true, "after the fight it opens again")
WoW.combat = true; WoW.fire("PLAYER_REGEN_DISABLED")      -- the lock already on: no blocked call
WoW.combat = false; WoW.fire("PLAYER_REGEN_ENABLED"); WoW.flush()
eq(ui.pop:IsShown(), false, "if the lock came first, it closes at the end of the fight")
r._mouse = nil

---- 3. Skipped classes --------------------------------------------------------------------
eq(MageBuffsDB.skipWARRIOR and MageBuffsDB.skipROGUE, true, "warriors and rogues start skipped")
eq(MageBuffsDB.skipDRUID or MageBuffsDB.skipPRIEST or MageBuffsDB.skipHUNTER, false, "nobody else does")
r = party({ player = FULL, party1 = FULL, party3 = FULL })
eq(click(r) ~= "party2", true, "a click never picks the unbuffed warrior")
local st = engine:GroupStat(r._members, r._def)
eq(st.nMiss .. "/" .. st.nTotal .. "/" .. tostring(st.allHave), "0/3/true", "who doesn't count as missing it")
r._scripts.OnEnter(r)
local wara
for _, pr in ipairs(ui.popRows) do if pr._active and pr._unit == "party2" then wara = pr end end
eq(wara and wara.timeTxt:GetText(), "skip", "the list still shows them, marked skip")
wara._scripts.PreClick(wara, "LeftButton")
eq(wara:GetAttribute("spell1") .. ">" .. wara:GetAttribute("unit1"), "Arcane Intellect>party2",
    "and a click on their name buffs them")
wara._scripts.OnEnter(wara); has(WoW.tip(), "skip this class", "their tooltip says why")
MageBuffs_SetConfig("skipWARRIOR", false)
eq(click(r), "party2", "unticked, a click buffs the warrior")
MageBuffs_SetConfig("skipWARRIOR", true); MageBuffs_SetConfig("skipDRUID", true)
WoW.auras.party3 = nil; WoW.range.party3 = false
eq(click(r) ~= "party3", true, "a skipped class out of range doesn't hold the click either")
MageBuffs_SetConfig("skipDRUID", false)
WoW.combat = true; ui:RowEnter(r)
eq(WoW.tip():find("Wara", 1, true), nil, "nor is the warrior in the combat list")
WoW.combat = false
st = engine:GroupStat({ { unit = "party2", class = "WARRIOR", name = "Wara" } }, r._def)
ui:ApplyRowVisuals(r, st)
eq(r.missAll:GetText(), "skip", "a group of only skipped classes says skip")
eq(engine:Skips({ id = "amplify" }, "WARRIOR"), false, "Amplify Magic skips nobody")

---- 4. Rebuff at a set time left -----------------------------------------------------------
local function has_for(min) return { name = "Arcane Intellect", left = min * 60 } end
eq(MageBuffsDB.rebuff_intellect, 10, "Intellect renews under 10 minutes to start")
r = party({ player = has_for(50), party1 = has_for(11), party3 = has_for(30) })
eq(click(r), nil, "nobody missing it or under 10 minutes: the click casts nothing")
eq(click(r, "RightButton"), nil, "nor does the right click")
eq(engine:GroupStat(r._members, r._def).nDue, 0, "and nobody is due")
WoW.auras.party1 = has_for(9)
eq(click(r), "party1", "under 10 minutes, it renews them")
eq(engine:GroupStat(r._members, r._def).nDue, 1, "and the row counts them as due")
MageBuffs_SetConfig("rebuff_intellect", 5)
eq(click(r), nil, "set to 5, nine minutes is enough")
MageBuffs_SetConfig("rebuff_intellect", 45)
eq(click(r), "party1", "set to 45, the least time left goes first")
WoW.auras.party3 = nil
eq(click(r), "party3", "but somebody missing it goes before anyone running low")
WoW.range.party3 = false; WoW.auras.party1 = has_for(50)
eq(click(r) , "party3", "missing and out of range: nobody with plenty left is buffed instead")
MageBuffs_SetConfig("rebuff_intellect", 0)
WoW.auras.party3 = has_for(1); WoW.range.party3 = nil
eq(click(r), nil, "at 0, only once it's gone")
MageBuffs_SetConfig("rebuff_intellect", 10)
-- The same rule for Arcane Brilliance.
WoW.known[23028] = true; WoW.fire("SPELLS_CHANGED")
r = party({ player = has_for(50), party1 = has_for(50), party3 = has_for(50) })
eq(click(r), nil, "Brilliance: no powder spent when nobody needs it")
WoW.auras.party1 = has_for(9)
unit, spell = click(r)
eq(tostring(unit) .. "/" .. tostring(spell), "party1/Arcane Brilliance", "Brilliance once somebody runs low")
MageBuffs_SetConfig("rebuff_intellect", 5)
eq(click(r), nil, "and it follows the setting")
MageBuffs_SetConfig("rebuff_intellect", 10)
WoW.known[23028] = nil; WoW.fire("SPELLS_CHANGED")

---- 5. Amplify and Dampen buttons ----------------------------------------------------------
eq(MageBuffsDB.magic, "off", "neither to start")
r = party({ player = FULL, party1 = FULL, party3 = FULL })
eq(#ns.magicToggles(), 0, "no buttons before the spells are learned")
SlashCmdList.MAGEBUFFS("amplify")
eq(MageBuffsDB.magic, "off", "and /mb amplify can't turn on a spell you don't have")
WoW.known[1008], WoW.known[604] = true, true; WoW.fire("SPELLS_CHANGED"); WoW.flush()
eq(#ui.toggleBtns, 2, "two buttons once they are")
local function row(id) for _, x in ipairs(ui.rows) do if x._active and x._def.id == id then return x end end end
local function press(i) ui.toggleBtns[i]._scripts.OnClick(ui.toggleBtns[i]); WoW.flush() end
eq(row("amplify") or row("dampen"), nil, "both off: no row for either")
press(1)
eq(row("amplify") ~= nil and row("dampen") == nil, true, "Amp shows Amplify Magic's row")
-- One click each round the group, the warrior included, then nothing.
WoW.auras = {}
local order = {}
for _ = 1, 5 do
    local u, s = click(row("amplify"))
    order[#order + 1] = tostring(u)
    if u then WoW.auras[u] = { name = s, left = 600 } end
end
WoW.units.partypet1 = { name = "Imp", class = "WARLOCK" }
local _, groups = engine:GatherGroups()
eq(#groups, 1, "a pet gets no row")
WoW.units.partypet1 = nil
eq(table.concat(order, " "), "player party1 party2 party3 nil", "its clicks go round everyone once, then stop")
WoW.auras.party2.left = 100
eq(click(row("amplify")), "party2", "and renew under 2 minutes")
MageBuffs_SetConfig("rebuff_amplify", 1)
eq(click(row("amplify")), nil, "by its own setting")
press(2)
eq(row("dampen") ~= nil and row("amplify") == nil, true, "Damp swaps to Dampen Magic")
eq(select(2, click(row("dampen"))), "Dampen Magic", "which its row casts")
ui.toggleBtns[2]._scripts.OnEnter(ui.toggleBtns[2]); has(WoW.tip(), "Dampen Magic (on)", "the button's tooltip")
WoW.combat = true; press(2)
eq(row("dampen") ~= nil, true, "pressed in combat, nothing breaks and the row waits")
WoW.combat = false; WoW.fire("PLAYER_REGEN_ENABLED"); WoW.flush()
eq(row("dampen"), nil, "then goes after the fight")
eq(ui.main.closeBtn or ui.main.minimizeBtn, nil, "no close or minimize button")
eq(ui.toggleBtns[1]:IsShown(), true, "and come back")

---- 5b. Your own armor ----------------------------------------------------------------------
WoW.spells[168], WoW.spells[7302], WoW.spells[6117] = "Frost Armor", "Ice Armor", "Mage Armor"
WoW.known[168] = true; WoW.fire("SPELLS_CHANGED"); WoW.flush()
r = party({})
eq(row("ice") or row("mage"), nil, "neither armor to start")
SlashCmdList.MAGEBUFFS("mage")
eq(MageBuffsDB.armor, "off", "Mage Armor can't be turned on before it's learned")
SlashCmdList.MAGEBUFFS("ice"); WoW.flush()
eq(select(2, click(row("ice"))), "Frost Armor", "before Ice Armor, its row casts Frost Armor")
WoW.known[7302], WoW.known[6117] = true, true; WoW.fire("SPELLS_CHANGED"); WoW.flush()
eq(#ui.toggleBtns, 4, "Amp, Damp, Ice and Mage buttons")
unit, spell = click(row("ice"))
eq(unit .. "/" .. spell, "player/Ice Armor", "then Ice Armor, on yourself")
eq(#row("ice")._members, 1, "nobody else is in its row")
WoW.auras.player = { name = "Ice Armor", left = 1200 }
eq(click(row("ice")), nil, "20 minutes left: nothing to do")
WoW.auras.player.left = 200
eq(click(row("ice")), "player", "under 5 minutes: renews it")
MageBuffs_SetConfig("rebuff_armor", 3)
eq(click(row("ice")), nil, "by its own setting")
press(4)
eq(row("mage") ~= nil and row("ice") == nil, true, "the Mage button swaps to Mage Armor")
eq(select(2, click(row("mage"))), "Mage Armor", "which counts as missing while Ice Armor is up")
press(1)
eq(row("mage") ~= nil and row("amplify") ~= nil, true, "Amplify and an armor can both be on")
-- In a raid you are raidN, not "player".
local inRaid, isUnit, roster = IsInRaid, UnitIsUnit, GetRaidRosterInfo
WoW.units = { raid1 = { name = "Pria", class = "PRIEST" }, raid2 = { name = "Me", class = "MAGE" } }; WoW.auras = {}
IsInRaid = function() return true end
UnitIsUnit = function(a, b) return a == b or (a == "raid2" and b == "player") end
GetRaidRosterInfo = function(i) return WoW.units["raid" .. i].name, 0, i end
ui:Update(); WoW.flush()
local n = 0
for _, x in ipairs(ui.rows) do if x._active and x._def.id == "mage" then n = n + 1 end end
eq(n .. "/" .. tostring((click(row("mage")))), "1/raid2", "in a raid, one armor row, aimed at you")
IsInRaid, UnitIsUnit, GetRaidRosterInfo = inRaid, isUnit, roster
press(1); press(4); party({})

---- 6. Out of Arcane Powder at a reagent vendor -------------------------------------------
local POWDER, bought, money, slots = 17020, {}, 100000, 5
GetMoney = function() return money end
GetMerchantNumItems = function() return 2 end
GetMerchantItemID = function(i) return i == 2 and POWDER or 999 end
GetMerchantItemMaxStack = function() return 20 end
BuyMerchantItem = function(i, n) bought[#bought + 1] = i .. "x" .. n end
C_MerchantFrame = { GetItemInfo = function() return { stackCount = 1, price = 1000, numAvailable = -1,
    isPurchasable = true, hasExtendedCost = false } end }
for k, f in pairs({ GetContainerNumFreeSlots = function(bag) return bag == 0 and slots or 0, 0 end,
    GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() end }) do C_Container[k] = f end
C_Item.GetItemMaxStackSizeByID = function() return 20 end
local function visit(have)
    bought, WoW.items[POWDER], WoW.chat = {}, have, {}
    WoW.fire("MERCHANT_SHOW")
    return table.concat(bought, " ")
end
eq(visit(0), "", "no Arcane Brilliance yet: buys nothing")
WoW.known[23028] = true; WoW.fire("SPELLS_CHANGED")
eq(visit(1), "", "one powder left: buys nothing")
MageBuffs_SetConfig("buyPowder", false)
eq(visit(0), "", "turned off: buys nothing")
eq(#WoW.chat, 0, "and says nothing")
MageBuffs_SetConfig("buyPowder", true)
eq(visit(0), "2x20", "none left: buys 20")
WoW.fire("MERCHANT_SHOW")
eq(#bought, 1, "and not again while they're on the way")
WoW.items[POWDER] = 20; WoW.fire("BAG_UPDATE_DELAYED")
has(table.concat(WoW.chat, " "), "I bought 20", "says so")
money = 0
eq(visit(0), "", "no gold: buys nothing")
has(table.concat(WoW.chat, " "), "couldn't buy any", "and says why")
money, slots = 100000, 0
eq(visit(0), "", "no bag room: buys nothing")
slots = 5; WoW.known[23028] = nil; WoW.fire("SPELLS_CHANGED")
WoW.items[POWDER] = nil

---- 7. Skins --------------------------------------------------------------------------------
local function rgb(c) return c and string.format("%.2f %.2f %.2f", c[1], c[2], c[3]) end
eq(MageBuffsDB.skin, "frost", "Frost is the base skin")
r = party({ player = FULL })
eq(rgb(ui.main.body._color), rgb(MageBuffs_Skin().bg), "the window wears it")
eq(r.stripe:IsShown() and rgb(r.stripe._color), rgb(MageBuffs_Skin().state.some), "Frost: a stripe when some need it")
MageBuffs_SetConfig("magic", "dampen"); ui:Update(); WoW.flush()
local seen, UI = {}, LibStub("MageBuffsEngine-1.0").UI
for _ = 1, 7 do
    SlashCmdList.MAGEBUFFS("skin"); WoW.flush()
    local skin = MageBuffs_Skin()
    seen[#seen + 1] = skin.id
    r = row("intellect")
    eq(rgb(ui.main.body._color) .. "/" .. rgb(ui.pop.body._color), rgb(skin.bg) .. "/" .. rgb(skin.bg),
        skin.id .. ": both windows")
    eq(r.stripe:IsShown(), skin.style == "stripe", skin.id .. ": stripe only where it belongs")
    eq(r.ground:IsShown(), skin.style ~= "text", skin.id .. ": row background only where it belongs")
    if skin.style == "fill" then eq(rgb(r.ground._color), rgb(skin.state.some), skin.id .. ": row filled") end
    -- The buttons stand out from the window, and an on one from an off one.
    local off, on = ui.toggleBtns[1], ui.toggleBtns[2]
    eq(rgb(off.bg._color) .. "/" .. rgb(on.bg._color), rgb(skin.button) .. "/" .. rgb(skin.accent), skin.id .. ": on is filled")
    eq(off.edges[1]:IsShown(), true, skin.id .. ": off is outlined")
    eq(on.label._shadow, 0, skin.id .. ": no smudge under dark text")
    eq(UI.Contrast(skin.buttonEdge, skin.bg) >= 3, true, skin.id .. ": the outline shows")
    eq(UI.Contrast(skin.accent, skin.button) >= 3, true, skin.id .. ": on differs from off")
    -- Everything readable: 4.5 is the usual floor for small text.
    local low = {}
    local function check(what, a, b) local c = UI.Contrast(a, b); if c < 4.5 then low[#low + 1] = what .. string.format(" %.1f", c) end end
    for _, ground in ipairs(UI.SkinGrounds(skin)) do
        for k, ink in pairs(skin.ink) do check(k, ink, ground) end
        for class, c in pairs(RAID_CLASS_COLORS) do check(class, { UI.Readable(skin, c.r, c.g, c.b) }, ground) end
    end
    for _, k in ipairs({ "text" }) do check(k, skin[k], skin.row or skin.bg); check(k .. " on bg", skin[k], skin.bg) end
    check("muted", skin.muted, skin.bg)
    check("button", skin.text, skin.button); check("on button", skin.accentText, skin.accent)
    check("title", skin.headerText, skin.header or skin.bg); check("list title", skin.headerText, skin.bg)
    eq(table.concat(low, ", "), "", skin.id .. ": every text colour is readable")
end
eq(table.concat(seen, " "), "arcane minimal slate heather sage copper frost", "/mb skin goes round them all")
WoW.combat = true
SlashCmdList.MAGEBUFFS("skin")
eq(rgb(ui.main.body._color), rgb({ 12/255, 26/255, 43/255 }), "in combat the window keeps its skin")
WoW.combat = false; WoW.fire("PLAYER_REGEN_ENABLED"); WoW.flush()
eq(rgb(ui.main.body._color), rgb(MageBuffs_Skin().bg), "and changes afterwards")
MageBuffs_SetConfig("magic", "off"); MageBuffs_SetConfig("skin", "frost"); ui:Update(); WoW.flush()

---- Clicks cast by plain name, so the game uses the highest rank ---------------------------
do
    local keepKnown, plain, seen = {}, { }, 0
    for id in pairs(WoW.known) do keepKnown[id] = WoW.known[id] end
    for id, name in pairs(WoW.spells) do WoW.known[id] = true; plain[name] = true end
    plain["Ice Armor"], plain["Mage Armor"], plain["Frost Armor"] = true, true, true
    WoW.known[7302], WoW.known[6117] = true, true
    WoW.fire("SPELLS_CHANGED")
    for _, magic in ipairs({ "amplify", "dampen" }) do
        for _, armor in ipairs({ "ice", "mage" }) do
            MageBuffs_SetConfig("magic", magic); MageBuffs_SetConfig("armor", armor)
            local r = party({})
            for _, row in ipairs(ui.rows) do
                if row._active then
                    ui:RowEnter(row)
                    for _, b in ipairs({ row, ui.popRows[1] }) do
                        for _, k in ipairs({ "spell1", "spell2" }) do
                            local spell = b:GetAttribute(k)
                            seen = seen + 1
                            eq(plain[spell], true, k .. " is a bare spell name, got " .. tostring(spell))
                        end
                    end
                end
            end
        end
    end
    eq(seen, 48, "every row and name was checked")
    MageBuffs_SetConfig("magic", "off"); MageBuffs_SetConfig("armor", "off")
    for id in pairs(WoW.known) do WoW.known[id] = keepKnown[id] end
    ui.pop:Hide(); WoW.fire("SPELLS_CHANGED"); party({})
end

---- A lower rank than yours counts as missing ----------------------------------------------
do
    local keepKnown = {}
    for id, v in pairs(WoW.known) do keepKnown[id] = v end
    local function know(...) for _, id in ipairs({ ... }) do WoW.known[id] = true end; WoW.fire("SPELLS_CHANGED") end
    local function forget() for id in pairs(WoW.known) do WoW.known[id] = keepKnown[id] end; WoW.fire("SPELLS_CHANGED") end
    local function ai(id) return { name = "Arcane Intellect", id = id, left = 3000 } end
    local BRILL = { name = "Arcane Brilliance", id = 23028, left = 3000 }
    know(1460, 1461, 10156)                                                -- rank 4
    local r = party({ player = ai(10156), party1 = ai(1460), party2 = ai(10156), party3 = ai(10157) })
    eq(click(r), "party1", "rank 2 is buffed over by rank 4")
    eq(engine:GroupStat(r._members, r._def).nMiss, 1, "and only that one counts: equal and higher ranks are fine")
    ui:RowEnter(r)
    eq(ui.popRows[2].timeTxt:GetText(), "LOW", "the member list says LOW")
    ui:PopRowEnter(ui.popRows[2]); has(WoW.tip(), "lower rank than yours", "and why")
    WoW.combat, WoW.secret = true, true
    has((ui:ShowClickHint(r) or WoW.tip()), "low rank", "in combat the hint says low rank")
    WoW.combat, WoW.secret = false, false
    WoW.auras.party1 = ai(10156)
    eq(select(2, click(r)), nil, "once upgraded, the click does nothing")
    WoW.auras.party1 = BRILL
    eq(select(2, click(r)), nil, "Brilliance is as good as any rank")
    WoW.auras.party1 = ai(99999)
    eq(select(2, click(r)), nil, "an unknown ID is left alone")
    WoW.auras.party1 = ai(1460); WoW.units.party1.level = 17
    eq(select(2, click(r)), nil, "level 17 can't take rank 3, so rank 2 is fine")
    WoW.units.party1.level = 18
    eq(click(r), "party1", "level 18 can")
    know(1460, 1461, 10156, 10157, 23028)                                  -- rank 5 and Brilliance
    r = party({ player = BRILL, party1 = ai(10156), party2 = BRILL, party3 = ai(10157) })
    eq(select(2, click(r)), "Arcane Brilliance", "with Brilliance known, rank 4 calls for it")
    r = party({ player = BRILL, party1 = ai(10156), party2 = BRILL, party3 = ai(10157) })
    WoW.units.party1.level = 40
    eq(select(2, click(r)), nil, "but not for somebody too low to get it")
    forget()

    ---- A spell you haven't learned
    WoW.known[6117] = nil; WoW.fire("SPELLS_CHANGED")
    MageBuffs_SetConfig("armor", "mage"); party({ player = FULL })
    for _, row in ipairs(ui.rows) do eq(row._active and row._def.id == "mage", false, "no Mage Armor row before it's learned") end
    for _, t in ipairs(ns.magicToggles()) do eq(t.text ~= "Mage", true, "and no button") end
    know(22782); party({ player = FULL }); local shown = false
    for _, row in ipairs(ui.rows) do shown = shown or (row._active and row._def.id == "mage") end
    eq(shown, true, "it appears once learned, whichever rank the client reports")
    WoW.known[6117] = keepKnown[6117]
    MageBuffs_SetConfig("armor", "off"); forget(); ui.pop:Hide(); party({})
end

---- /mb always answers, and combat never mixes skins --------------------------------------
do
    local solo, grouped = { player = { name = "Me", class = "MAGE" } }, WoW.units
    local slash = SlashCmdList.MAGEBUFFS
    local function said() local t = table.concat(WoW.chat, "\n"); WoW.chat = {}; return t end
    local keep = {}
    for _, k in ipairs({ "magic", "armor", "skin", "showSolo", "trackIntellect" }) do keep[k] = MageBuffsDB[k] end
    local function reset() for k, v in pairs(keep) do MageBuffs_SetConfig(k, v) end end
    WoW.combat, WoW.secret, WoW.units = false, false, solo
    MageBuffs_SetConfig("showSolo", false); ui:Close(true); WoW.flush(); said()
    slash(""); WoW.flush()
    has(said(), "when you join a group", "/mb alone with solo off says why nothing opens")
    MageBuffs_SetConfig("showSolo", true); MageBuffs_SetConfig("trackIntellect", false)
    MageBuffs_SetConfig("magic", "off"); MageBuffs_SetConfig("armor", "off")
    slash("show"); WoW.flush()
    has(said(), "Nothing to show", "/mb with every buff off says so")
    reset(); MageBuffs_SetConfig("trackIntellect", true); MageBuffs_SetConfig("showSolo", true)
    slash("show"); WoW.flush()
    eq(ui:IsVisible(), true, "with a buff on, it opens")
    eq(said(), "", "and says nothing")
    ui:Close(true); WoW.flush(); WoW.combat = true
    slash("show")
    has(said(), "opens when you leave combat", "/mb in combat says when it will open")
    WoW.combat = false; WoW.fire("PLAYER_REGEN_ENABLED"); WoW.flush()
    eq(ui:IsVisible(), true, "and it does")

    MageBuffs_SetConfig("skin", "frost"); ui:Update(); WoW.flush()
    local painted, body = nil, ui.main.body
    local old = body.SetColorTexture
    body.SetColorTexture = function(_, r) painted = r end
    WoW.combat = true
    MageBuffs_SetConfig("skin", "slate"); WoW.fire("SPELLS_CHANGED")
    eq(painted, ns.SKINS.frost.bg[1], "a skin picked in combat doesn't half-apply")
    WoW.combat = false; WoW.fire("PLAYER_REGEN_ENABLED"); WoW.flush()
    eq(painted, ns.SKINS.slate.bg[1], "and arrives when the fight ends")
    body.SetColorTexture = old
    reset(); WoW.units = grouped; ui:Update(); WoW.flush(); said()
end

---- Low-level members get a rank they can take ---------------------------------------------
do
    local had = {}
    for _, id in ipairs({ 1460, 1461, 10156, 10157, 23028, 1008, 8455 }) do had[id] = WoW.known[id] or false end
    local function know(ids) for id in pairs(had) do WoW.known[id] = false end
        for _, id in ipairs(ids) do WoW.known[id] = true end; WoW.fire("SPELLS_CHANGED") end
    local function at(level, aura) local x = party({ player = FULL, party1 = aura, party2 = FULL, party3 = FULL })
        WoW.units.party1.level = level; ui:Update(); WoW.flush(); return x end
    know({ 1460, 1461, 10156, 10157 })
    for level, want in pairs({ [60] = "Arcane Intellect", [46] = "Arcane Intellect", [45] = 10156, [39] = 10156,
        [32] = 10156, [31] = 1461, [18] = 1461, [17] = 1460, [4] = 1460, [3] = 1459, [1] = 1459 }) do
        r = at(level)
        for _, b in ipairs({ "LeftButton", "RightButton" }) do
            local unit, spell = click(r, b)
            eq(unit, "party1", "level " .. level .. ": " .. b .. " aims at them")
            eq(spell, want, "level " .. level .. ": with the best rank they can take")
        end
        eq(r:GetAttribute("spell1"), want, "and the click left for combat carries it too")
    end
    r = at(0); eq(select(2, click(r)), "Arcane Intellect", "an unreadable level casts your highest")
    r = at(39); ui:RowEnter(r)
    has(WoW.tip(), "Arcane Intellect", "the hint names the spell, not a number")
    eq(WoW.tip():find("10156", 1, true), nil, "no number in it")
    local pr = ui.popRows[2]
    eq(pr:GetAttribute("spell1"), 10156, "their name carries the rank")
    pr._scripts.PreClick(pr); eq(pr:GetAttribute("spell1"), 10156, "at the click")
    pr._scripts.PostClick(pr); eq(pr:GetAttribute("spell2"), 10156, "and after it")
    eq(ui.popRows[1]:GetAttribute("spell1"), "Arcane Intellect", "yours keeps the highest")
    WoW.combat = true; ui:ShowClickHint(r)
    eq(WoW.tip():find("10156", 1, true), nil, "nor in combat")
    WoW.combat = false; ui.pop:Hide()
    r = at(39, { name = "Arcane Intellect", id = 10156, left = 3000 })
    eq(select(2, click(r)), nil, "once they have it, the click does nothing")
    know({ 10157 }); r = at(39)
    eq(select(2, click(r)), 1459, "with ranks 2 to 4 never trained, they get rank 1")
    WoW.known[1459] = false; WoW.fire("SPELLS_CHANGED"); r = at(39)
    eq(select(2, click(r)), 10156, "but if the client only reports the top rank, the right one")
    WoW.known[1459] = true

    ---- With Brilliance
    know({ 1460, 1461, 10156, 10157, 23028 }); r = at(39)
    local unit, spell = click(r)
    eq(unit, "party1", "Brilliance known, only they need it: left click aims at them")
    eq(spell, 10156, "with the single buff")
    WoW.auras.party3 = nil; ui:Update(); WoW.flush()
    unit, spell = click(r)
    eq(unit, "party3", "somebody high enough needs it: Brilliance aims at them")
    eq(spell, "Arcane Brilliance", "and is what's cast")
    ui:RowEnter(r)
    eq(ui.popRows[2]:GetAttribute("spell1"), 10156, "a left click on the low one's name is the single buff")
    ui.pop:Hide()

    ---- Too low for any rank
    know({ 1008, 8455 }); MageBuffs_SetConfig("magic", "amplify"); r = at(5)
    local amp
    for _, x in ipairs(ui.rows) do if x._active and x._def.id == "amplify" then amp = x end end
    WoW.auras = {}
    for _, u in ipairs({ "player", "party2", "party3" }) do WoW.auras[u] = { name = "Amplify Magic", id = 8455, left = 600 } end
    eq(click(amp), nil, "level 5 can't take Amplify Magic: nobody to buff")
    eq(engine:GroupStat(amp._members, amp._def).nMiss, 0, "and they don't count as missing it")
    ui:RowEnter(amp); ui:PopRowEnter(ui.popRows[2])
    has(WoW.tip(), "Too low level", "their name says why")
    ui.pop:Hide(); MageBuffs_SetConfig("magic", "off")
    for id, v in pairs(had) do WoW.known[id] = v or nil end
    WoW.fire("SPELLS_CHANGED"); party({})
end

---- Row order ------------------------------------------------------------------------------
do
    local had, magic, armor = {}, MageBuffsDB.magic, MageBuffsDB.armor
    for _, id in ipairs({ 1008, 604, 7302, 6117 }) do had[id] = WoW.known[id]; WoW.known[id] = true end
    WoW.fire("SPELLS_CHANGED")
    for _, a in ipairs({ "ice", "mage" }) do for _, m in ipairs({ "amplify", "dampen" }) do
        MageBuffs_SetConfig("armor", a); MageBuffs_SetConfig("magic", m); party({})
        local seen = {}
        for _, x in ipairs(ui.rows) do if x._active then seen[#seen + 1] = x._def.id end end
        eq(table.concat(seen, " "), "intellect " .. a .. " " .. m, "Intellect, then armor, then Amplify or Dampen")
    end end
    for _, id in ipairs({ 1008, 604, 7302, 6117 }) do WoW.known[id] = had[id] end
    MageBuffs_SetConfig("magic", magic); MageBuffs_SetConfig("armor", armor)
    WoW.fire("SPELLS_CHANGED"); party({})
end

---- Hide in combat -------------------------------------------------------------------------
do
    local slash = SlashCmdList.MAGEBUFFS
    local function start() WoW.fire("PLAYER_REGEN_DISABLED")
        if ui:IsVisible() then ui:Update() end            -- a refresh before the lock lands
        WoW.combat = true; WoW.flush()
    end
    local function stop() WoW.combat = false; WoW.fire("PLAYER_REGEN_ENABLED"); WoW.flush() end
    local function shown() return ui.main:IsShown() end
    party({}); start()
    eq(shown(), true, "off to start: the window stays up in combat")
    stop()
    MageBuffs_SetConfig("hideInCombat", true)
    GameTooltip:SetOwner(UIParent); GameTooltip:Show(); start()
    eq(GameTooltip:IsShown(), true, "somebody else's tooltip is left alone")
    stop(); GameTooltip:SetOwner(ui.rows[1]); start()
    eq(GameTooltip:IsShown(), false, "a row's goes with the window")
    eq(shown(), false, "on: it hides as combat starts, and a refresh doesn't bring it back")
    WoW.fire("GROUP_ROSTER_UPDATE"); WoW.fire("UNIT_AURA", "party1"); WoW.fire("READY_CHECK"); WoW.flush()
    eq(shown(), false, "nor does anything during the fight")
    WoW.chat = {}; slash("")
    has(table.concat(WoW.chat), "comes back after the fight", "/mb then says why it isn't there")
    stop()
    eq(shown() and ui:IsVisible(), true, "it comes back after the fight")
    start(); slash("hide"); stop()
    eq(shown(), false, "closed by hand during the fight, it stays closed")
    start(); stop()
    eq(shown(), false, "and a fight doesn't open a closed window")
    start(); slash("show"); stop()
    eq(shown(), true, "/mb show in a fight opens it afterwards")
    start(); MageBuffs_SetConfig("hideInCombat", false); stop()
    eq(shown(), true, "turned off mid-fight, it still comes back")
    WoW.combat = true; MageBuffs_SetConfig("hideInCombat", true); WoW.fire("PLAYER_REGEN_DISABLED")
    eq(shown(), true, "with the lock already on, no blocked call")
    stop(); MageBuffs_SetConfig("hideInCombat", false); WoW.chat = {}
end

---- The options page and the commands -----------------------------------------------------
local O = MageBuffs._testOptions.O
MinimalSliderWithSteppersMixin = { Event = { OnValueChanged = "OnValueChanged" } }
local registered = {}
Settings = {
    RegisterCanvasLayoutCategory = function(p, n) registered[n] = p return { GetID = function() return n end } end,
    RegisterCanvasLayoutSubcategory = function(_, p, n) registered[n] = p return {} end,
    RegisterAddOnCategory = function() end, OpenToCategory = function() end,
}
ns.RegisterOptions()
registered.MageBuffs:Show(); WoW.flush(); registered.Window:Show(); WoW.flush()
eq(O.controls.trackPets or O.controls.amplifyMode or O.controls.trackAmplify, nil, "no pet or per-buff boxes")
eq(O.controls.trackIntellect ~= nil and O.controls.magic ~= nil, true, "Intellect's box and the one choice")
eq(O.controls.autoBuyPowder or O.controls.powderTarget, nil, "no restocking settings")
for key, want in pairs({ buyPowder = true, hideInCombat = false }) do
    local c = O.controls[key]
    eq(c:GetChecked(), want, key .. " starts as it should")
    c:SetChecked(not want); c._scripts.OnClick(c); eq(MageBuffsDB[key], not want, key .. " saves")
    c:SetChecked(want); c._scripts.OnClick(c); WoW.flush()
end
local ab = O.controls.groupMode
eq(ab:GetChecked(), true, "Use Arcane Brilliance starts ticked")
eq(O.controls.groupMinCount, nil, "with no member count")
WoW.known[23028] = true; WoW.fire("SPELLS_CHANGED")
r = party({ player = FULL })
eq(select(2, click(r)), "Arcane Brilliance", "ticked: a left click buffs the group")
ab:SetChecked(false); ab._scripts.OnClick(ab); WoW.flush()
eq(select(2, click(r)), "Arcane Intellect", "unticked: one person at a time")
ab:SetChecked(true); ab._scripts.OnClick(ab); WoW.flush()
eq(MageBuffsDB.groupMode, "always", "and back")
WoW.known[23028] = nil; WoW.fire("SPELLS_CHANGED")
eq(O.controls.armor ~= nil and O.controls.rebuff_armor ~= nil, true, "the armor choice and its slider")
local box = O.controls.skipHUNTER
box:SetChecked(true); box._scripts.OnClick(box)
eq(MageBuffsDB.skipHUNTER, true, "ticking Hunter on the options page saves it")
eq(O.controls.skipWARRIOR:GetChecked(), true, "and Warrior shows as ticked")
eq(O.controls.rebuff_intellect and O.controls.rebuff_amplify and O.controls.rebuff_dampen and true, true, "a time slider per buff")
WoW.chat = {}; SlashCmdList.MAGEBUFFS("help")
eq(#WoW.chat, 5, "help is five lines")
WoW.chat = {}; SlashCmdList.MAGEBUFFS("debug")
has(table.concat(WoW.chat, " "), "Spell names", "the diagnostics are under /mb debug")
eq(SLASH_MAGEBUFFS1 .. SLASH_MAGEBUFFS2, "/mb/magebuffs", "the commands")
for _, c in ipairs({ "help", "config", "pos", "reset", "hide", "show" }) do SlashCmdList.MAGEBUFFS(c) end
WoW.flush()
eq(ui:IsVisible(), true, "/mb show leaves the window open")
for _, line in ipairs(WoW.chat) do
    if line:find("Magely") then eq(line, nil, "a chat line still says Magely") end
end

-- Settings saved by the first version.
local function upgrade(old) MageBuffsDB = old; MageBuffs_EnsureDefaults(); return MageBuffsDB end
eq(upgrade({ trackDampen = true, dampenMode = "always" }).magic, "dampen", "Dampen left on stays on")
local up = upgrade({ trackAmplify = true, amplifyMode = "detect", trackPets = true, amplifyInstances = {}, pos = { x = 1 } })
eq(up.magic, "off", "the old when-detected mode is off")
eq(up.trackPets == nil and up.amplifyInstances == nil and up.pos.x == 1, true, "old keys go, the rest stays")

eq(upgrade({ groupMode = "min", groupMinCount = 3 }).groupMode, "always", "the old minimum becomes on")
eq(upgrade({ autoBuyPowder = false }).buyPowder, true, "Magely's old off switch doesn't carry over")
eq(upgrade({ buyPowder = false }).buyPowder, false, "but yours is kept")
eq(upgrade({ skin = "snow" }).skin, "frost", "an unknown skin becomes Frost")
eq(upgrade({ groupMode = "never" }).groupMode, "never", "never stays off")

---- The instance advice is kept, and stays out of the game --------------------------------
eq(#ns.mage.instances, 31, "every dungeon and raid has its Amplify or Dampen advice")
eq(next(ns.mage.modeKeys), nil, "no buff can be set by instance")
eq(MageBuffsDB.amplifyInstances == nil and MageBuffsDB.dampenInstances == nil, true, "no instance choices are saved")

io.write(("test_magebuffs: %d passed, %d failed\n"):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
