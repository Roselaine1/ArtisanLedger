-- Widget-level smoke test: builds the window, runs every tab, every theme's animations, and rep evaluation.
-- the addon folder: the one this dev folder sits in, so it runs from any clone
local dir = (arg and arg[0] or ""):match("^(.-)dev[/\\][^/\\]*$") or ""
if dir == "" then dir = "./" end
local now = 1000000
local eventScripts
time = function() return now end
date = os.date
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
geterrorhandler = function() return function(e) error(e, 0) end end
hooksecurefunc = function() end
SlashCmdList, UISpecialFrames = {}, {}
C_Timer = { After = function(_, fn) fn() end }
math.atan2 = math.atan2 or math.atan
print = function() end
local printed = {}
local realPrint = io.write

-- Universal widget mock --------------------------------------------------
local DEFAULTS = {
    GetFrameLevel = 1, GetWidth = 650, GetHeight = 470, GetText = "", HasFocus = false,
    GetEffectiveScale = 1, IsShown = true, IsVisible = true, GetFont = "Fonts\\FRIZQT__.TTF", GetFrameStrata = "HIGH",
}
local Widget = {}
local function newWidget(kind)
    local w = { _kind = kind, _scripts = {}, _children = {}, _shown = (kind ~= "Frame-hidden") }
    return setmetatable(w, Widget)
end
Widget.__index = function(self, k)
    if type(k) ~= "string" or not k:match("^%u") then return nil end -- plain fields: nil, like real frames
    if k == "SetScript" then return function(s, name, fn) s._scripts[name] = fn end end
    if k == "HookScript" then return function(s, name, fn)
        local prev = s._scripts[name]
        s._scripts[name] = prev and function(...) prev(...) fn(...) end or fn
    end end
    if k == "GetScript" then return function(s, name) return s._scripts[name] end end
    if k == "GetChildren" then return function(s) return (table.unpack or unpack)(s._children) end end
    if k == "Show" then return function(s) s._shown = true if s._scripts.OnShow then s._scripts.OnShow(s) end end end
    if k == "Hide" then return function(s) s._shown = false if s._scripts.OnHide then s._scripts.OnHide(s) end end end
    if k == "IsShown" or k == "IsVisible" then return function(s) return s._shown end end
    if k == "SetShown" then return function(s, v) s._shown = v and true or false end end
    if k == "SetText" then return function(s, v) s._text = v end end
    if k == "GetText" then return function(s) return s._text or "" end end
    if k == "SetValue" then return function(s, v) s._value = v if s._scripts.OnValueChanged then s._scripts.OnValueChanged(s, v) end end end
    if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
    local child = function(kind) return function(s, ...) local c = newWidget(kind) return c end end
    if k == "CreateTexture" or k == "CreateFontString" or k == "CreateLine" then return child(k) end
    if k == "GetStringWidth" then return function() return 60 end end
    if k == "GetLeft" then return function() return 0 end end
    if k == "IsMouseOver" then return function() return true end end
    if k == "CreateAnimationGroup" or k == "CreateAnimation" then return child(k) end
    if DEFAULTS[k] ~= nil then local v = DEFAULTS[k] return function() return v end end
    return function(s) return nil end
end

CreateFrame = function(kind, name, parent)
    local w = newWidget(kind)
    if kind == "Frame" and name == nil and parent == nil then
        -- core event frame
        w.RegisterEvent = function(_, e) if e == "FAKE_EVENT" then error("unknown event") end end
        w.SetScript = function(s, n, fn) if n == "OnEvent" then eventScripts = fn end s._scripts[n] = fn end
    end
    if parent and parent._children then table.insert(parent._children, w) end
    if name == "ArtisanLedgerFrame" then w._shown = false end
    if name then _G[name] = w end
    return w
end
UIParent = newWidget("Frame")
GameTooltip = newWidget("GameTooltip")
CreateColor = function(...) return { ... } end
IsModifiedClick = function() return false end
GetMoney = function() return 25000 end -- 2g 50s
SecondsToTime = function(s) return s .. "s" end
SOUNDKIT = { LOOT_WINDOW_COIN_SOUND = 1 }
PlaySound = function() end

local itemDB = { [2589] = { "Linen Cloth", 13 }, [2570] = { "Linen Shirt", 30 }, [2320] = { "Coarse Thread", 2 } }
C_Item = {
    GetItemInfo = function(id)
        local d = itemDB[id] if not d then return nil end
        if d.info then return (table.unpack or unpack)(d.info) end
        return d[1], "|Hitem:" .. id .. "|h[" .. d[1] .. "]|h", 1, 1, 1, "", "", 20, "", 134400, d[2], 0, 0, 0
    end,
    GetItemCount = function() return 0 end,
}
UnitName = function() return "Tester" end
GetNormalizedRealmName = function() return "Realm" end
local race = { "Tauren", "Tauren", 6 }
UnitRace = function() return race[1], race[2], race[3] end
UnitClass = function() return "Druid", "DRUID" end
UnitFactionGroup = function() return "Horde" end

-- Reputation / currency mocks
local factions = {
    { name = "Durotar Supply and Logistics", factionID = 2001, reaction = 5, currentStanding = 4500 },
    { name = "Timbermaw Hold", factionID = 576, reaction = 3, currentStanding = -1500 },
    { name = "Cenarion Circle", factionID = 609, reaction = 6, currentStanding = 12000 },
}
C_Reputation = {
    GetNumFactions = function() return #factions end,
    GetFactionDataByIndex = function(i) return factions[i] end,
    GetFactionDataByID = function(id) for _, f in ipairs(factions) do if f.factionID == id then return f end end end,
    ExpandAllFactionHeaders = function() end,
}
C_CurrencyInfo = {
    GetCurrencyListSize = function() return 2 end,
    GetCurrencyListInfo = function(i)
        if i == 1 then return { name = "Profession", isHeader = true, isHeaderExpanded = true } end
        return { name = "Merchant's Favor", quantity = 75 }
    end,
    GetCurrencyListLink = function() return "|Hcurrency:3001|h" end,
    GetCurrencyInfo = function(id) if id == 3001 then return { quantity = 75 } end end,
}

-- Load addon -------------------------------------------------------------
local ns = {}
Minimap = newWidget("Frame")
Minimap.GetCenter = function() return 100, 100 end
Minimap.GetEffectiveScale = function() return 1 end
GetCursorPosition = function() return 150, 100 end
local cursor = { "item", 2589 }
GetCursorInfo = function() return cursor[1], cursor[2] end
ClearCursor = function() end
local popups = {}
StaticPopup_Show = function(name) popups[#popups + 1] = name StaticPopupDialogs[name].OnAccept() end
local dressed
DressUpItemLink = function(l) dressed = l end
C_Item.IsDressableItemByID = function(id) return id == 2570 end
C_Item.GetItemInfoInstant = function(id) return id, "", "", id == 2570 and "INVTYPE_CHEST" or "" end
IsModifiedClick = function(kind) return kind == _G.__mod end
UnitName = function(u) return u == "npc" and "Tailor Trainer" or "Tester" end
GetZoneText = function() return "Orgrimmar" end
IsTradeskillTrainer = function() return true end
GetNumTrainerServices = function() return 2 end
GetTrainerServiceInfo = function(i) if i == 1 then return "Tailoring", "header" end return "Big Voodoo Mask", "unavailable" end
GetTrainerServiceCost = function() return 1500 end
GetTrainerServiceSkillReq = function() return "Tailoring", 220, false end
UnitGUID = function() return "Player-4372-0ABC1234" end
ITEM_QUALITY_COLORS = { [1] = { hex = "|cffffffff" }, [2] = { hex = "|cff1eff00" }, [3] = { hex = "|cff0070dd" }, [4] = { hex = "|cffa335ee" } }
GetTime = function() return now end
local money = 25000
GetMoney = function() return money end
ArtisanLedgerDB = { characters = { ["Player-Realm"] = { professions = { [1] = { name = "Junk" } } },
                                   ["Player-1111-00FF00AA"] = { name = "Alt", professions = { [333] = { name = "Enchanting", known = {}, unknown = {} } }, log = {}, totals = { crafts = 2, cost = 100, value = 300 } } } }
local registered
Settings = { RegisterCanvasLayoutCategory = function(c, n) registered = n return {} end, RegisterAddOnCategory = function() end }
for _, f in ipairs({ "Hidden.lua", "Core.lua", "Themes.lua", "Prices.lua", "Recipes.lua", "Tracker.lua", "Market.lua", "RepData.lua", "Reputation.lua", "Tier.lua", "SourceData.lua", "ForeverDBData.lua", "Sources.lua", "Disenchant.lua", "Gold.lua", "Bank.lua", "Alts.lua", "Materials.lua", "Farm.lua", "Leveling.lua", "Skin.lua", "History.lua", "UI.lua", "Craft.lua", "Shopping.lua", "Deals.lua", "Trends.lua", "Mail.lua", "Ledger.lua", "Side.lua", "Anim.lua", "Options.lua", "Minimap.lua", "API.lua" }) do
    assert(loadfile(dir .. f))("ArtisanLedger", ns)
end
local fire = function(e, ...) eventScripts(nil, e, ...) end
fire("ADDON_LOADED", "ArtisanLedger")
fire("PLAYER_LOGIN")

local function eq(a, b, msg) if a ~= b then error(msg .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

-- Fake scanned professions: Leatherworking 200 (knows one rep recipe), Tailoring 290
ns.db.recipes[9001] = { n = "Brawler's Leather Belt", prof = 165 }
ns.db.recipes[9002] = { n = "Prowler's Leather Gloves", prof = 165, out = 2570, qmin = 1, r = { { id = 2589, q = 2 } } }
ns.db.recipes[9003] = { n = "Wisdom of the Timbermaw", prof = 197 }
-- these tests write prices and recipes straight into the saved tables, past the paths that clear
-- the estimate cache, so the cache is off here (it has its own test at the end)
ns.Recipes.noCache = true
ns.char.professions[165] = { name = "Leatherworking", skill = 200, max = 225, known = { [9001] = true }, unknown = { [9002] = true } }
ns.char.professions[197] = { name = "Tailoring", skill = 290, max = 300, known = {}, unknown = { [9003] = true } }

-- Rep data sanity
eq(#ns.Rep.entries > 450, true, "entries loaded")
local byItem = {}
for _, e in ipairs(ns.Rep:Evaluate()) do byItem[e.item] = e end
eq(ns.Rep.favor, 75, "favor read")
eq(byItem["Pattern: Brawler's Leather Belt"].status, "known", "known by name")
local g = byItem["Pattern: Prowler's Leather Gloves"]   -- Friendly, 60 favor, we are Friendly w/ 75 favor
eq(g.status, "buy", "buyable") eq(g.recipeID, 9002, "matched unlearned recipe id")
local h = byItem["Pattern: Prowler's Leather Bracers"]  -- Honored, 90 favor
eq(h.status, "need", "need honored") eq(h.needs.rep, 4500, "rep to honored") eq(h.needs.favor, 15, "favor short")
local tm = byItem["Pattern: Wisdom of the Timbermaw"]   -- Honored; we're Unfriendly -1500
eq(tm.needs.rep, 10500, "timbermaw rep needed")
eq(tm.needs.gold, nil, "can afford 2g20s with 2g50s")
eq(byItem["Pattern: Azure Stormsewn Cowl"].status, "side", "kirin tor alliance only")
eq(byItem["Plans: Cloudy Skyforged Helm"].status, "notmine", "no blacksmithing")
eq(byItem["Pattern: Sylvan Crown"].status, "buy", "cenarion honored ok")
eq(ns.Rep:Lookup("Transmute: Earth to Water").item, "Recipe: Transmute Earth to Water", "transmute name match")
eq(ns.Rep:Lookup("Scroll: Wrath of the Swarm") ~= nil, true, "scroll name match")

-- The minimap / slash command now opens the new main window; the classic window is behind More
SlashCmdList.ARTISANLEDGER("")
eq(_G.ArtisanLedgerMain._shown, true, "new main window opens")
_G.ArtisanLedgerMain:Hide()
ns.UI:Toggle()
local frame = _G.ArtisanLedgerFrame
eq(frame._shown, true, "window shown")
local function pickMenu(btn, label)
    btn._scripts.OnClick(btn)
    local m = ns.UI.GetMenu()
    assert(m and m._shown, "menu opens")
    for _, it in ipairs(m.items) do
        if it._shown and it.label._text and it.label._text:find(label, 1, true) then it._scripts.OnClick() return true end
    end
    error("menu item not found: " .. label)
end
for _, m in ipairs(frame.mainTabs) do m._scripts.OnClick() end
for _, grp in pairs(frame.segGroups) do for _, b in ipairs(grp) do b._scripts.OnClick() end end
for _, b in ipairs(frame.tabs) do b._scripts.OnClick() end
ns.UI:SetView("recipes")
pickMenu(frame.filterBtn, "Leatherworking")
eq(ns.UI.state.prof, 165, "profession picked from menu")
pickMenu(frame.filterBtn, "All professions")
eq(ns.UI.state.prof, nil, "all professions")
for _, r in ipairs(frame.rows) do if r.entry and r._scripts.OnEnter then r._scripts.OnEnter(r) end end

-- Every theme: set, run the particle driver for a while, craft flourish
local fxFrame
for _, c in ipairs(frame._children) do if c._scripts.OnUpdate then fxFrame = c end end
assert(fxFrame, "fx frame attached")
for _, key in ipairs({ "Human", "Dwarf", "NightElf", "Gnome", "Orc", "Scourge", "Tauren", "Troll", "SkyborneHighOrder", "SkyborneWindshaper", "Default" }) do
    ns.db.settings.themeOverride = key
    ns.UI:ApplyTheme()
    frame:Hide() frame:Show() -- entrance
    for _ = 1, 40 do fxFrame._scripts.OnUpdate(fxFrame, 0.5) end
    ns.Anim:Flourish(1234) ns.Anim:Flourish(-50)
end
for _, lvl in ipairs({ "low", "off", "full" }) do SlashCmdList.ARTISANLEDGER("anim " .. lvl) end

-- A craft while the window is open triggers the flourish path
ns.db.prices.ah[2570] = { unit = 400, t = now }
ns.db.prices.ah[2589] = { unit = 50, t = now }
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 9002)
eq(ns.char.log[#ns.char.log].profit, 280, "craft booked with profit")


-- Minimap button, options, price editor
eq(registered, "Artisan Ledger", "settings category registered")
local mm = _G.ArtisanLedgerMinimapButton
assert(mm, "minimap button exists")
mm._scripts.OnEnter(mm)
mm._scripts.OnDragStart(mm) mm._scripts.OnUpdate() mm._scripts.OnDragStop(mm)
eq(math.floor(ns.db.settings.minimap.angle), 0, "drag sets angle")
mm._scripts.OnClick(mm, "RightButton")
local opt = _G.ArtisanLedgerOptions
eq(opt._shown, true, "options open from minimap")
-- click every button and checkbox in options, move every slider
local function walk(w)
    for _, c in ipairs(w._children) do
        if c._kind == "Slider" then c:SetValue(1) c._scripts.OnMouseWheel(c, 1)
        elseif c._scripts.OnClick and c ~= opt then
            local before = ns.db.settings.minimap.hide
            c._scripts.OnClick(c, "LeftButton")
        end
        walk(c)
    end
end
walk(opt)
local cf = _G.ArtisanLedgerConfirm; assert(cf and cf._shown, "own confirm dialog shown"); cf.yes._scripts.OnClick()
eq(next(ns.db.prices.ah), nil, "prices forgotten via own dialog")
ns.db.settings.minimap.hide = false ns.Minimap:Update()
-- price editor: drop an item, type 1g 2s 3c, save
ns.Options:OpenEditor()
local ed = _G.ArtisanLedgerPrices
local slot = ed.slot
slot._scripts.OnReceiveDrag()
ed.g:SetText("1") ed.s:SetText("2") ed.c:SetText("3")
ns.Options:SavePrice()
eq(ns.db.prices.manual[2589], 10203, "editor saves price")
ed.rows[1]._scripts.OnClick()
ed.rows[1].del._scripts.OnClick()
eq(ns.db.prices.manual[2589], nil, "editor removes price")
-- right-click a log row -> service editor for an item-less craft
ns.db.recipes[7777] = { n = "Enchant Bracer - Stamina", icon = 1 }
ns.Options:EditPriceFor({ kind = "log", e = { id = 7777 } })
ed.g:SetText("0") ed.s:SetText("50") ed.c:SetText("")
ns.Options:SavePrice()
eq(ns.db.prices.manual[-7777], 5000, "service value saved")
ArtisanLedger_OnAddonCompartmentClick(nil, "LeftButton")
ArtisanLedger_OnAddonCompartmentClick(nil, "RightButton")

-- ===== v1.4: dedupe, sources, vendor reagents, sorting, market, chart, preview
-- duplicates: two "Big Voodoo Mask" entries, one a hidden rank entry
ns.db.recipes[8001] = { n = "Big Voodoo Mask", prof = 197, out = 8214, r = { { id = 2320, q = 1 } } }
ns.db.recipes[8002] = { n = "Big Voodoo Mask", prof = 197, dummy = true }
ns.db.recipes[8003] = { n = "Big Voodoo Mask", prof = 197, r = { { id = 2320, q = 1 } } }
ns.db.recipes[8004] = { n = "Mystery Rug", prof = 197, out = 2570, r = { { id = 2589, q = 1 } } }
ns.char.professions[197].unknown = { [8001] = true, [8002] = true, [8003] = true, [8004] = true, [9003] = true }
local un = ns.Recipes:Unlearned(197)
local masks = 0
for _, u in ipairs(un) do if u.rec.n == "Big Voodoo Mask" then masks = masks + 1 eq(u.id, 8001, "best copy kept") end end
eq(masks, 1, "duplicates merged")
-- source labels
local lbl, kind = ns.Sources:For(ns.db.recipes[8004])
eq(kind, "unknown", "no source anywhere -> unknown") eq(lbl, "Unknown", "unknown label")
fire("TRAINER_SHOW")
lbl, kind = ns.Sources:For(ns.db.recipes[8001])
eq(kind, "trainer", "trainer captured") eq(ns.db.trainers[ns.Sources.Norm("Big Voodoo Mask")].npc, "Tailor Trainer", "trainer npc")
lbl, kind = ns.Sources:For(ns.db.recipes[9003])
eq(kind, "rep", "rep source wins")
ns.db.recipes[8005] = { n = "Dusky Belt", prof = 165, src = "|cFFFFD200Vendor: |rGiller|n|cFFFFD200Zone: |rDesolace" }
eq((ns.Sources:For(ns.db.recipes[8005])), "Vendor", "game source classified")
-- vendor reagents: thread always vendor, never AH
ns.db.prices.vendor[2320] = nil
ns.db.prices.ah[2320] = { unit = 1, t = now }
local c, src = ns.Prices:ReagentCost(2320)
eq(src, "vendor (est.)", "vendor estimate beats cheaper AH") eq(c, 8, "estimate = 4x sell price")
ns.db.prices.vendor[2320] = { unit = 10, t = now }
c, src = ns.Prices:ReagentCost(2320)
eq(c, 10, "recorded vendor price") eq(src, "vendor", "recorded vendor source")
-- price history from AH searches/scans
C_AuctionHouse = {
    GetNumCommoditySearchResults = function() return 1 end,
    GetCommoditySearchResultInfo = function(id) return { unitPrice = id == 2570 and 500 or 80 } end,
}
for d = 1, 5 do now = now + 86400 fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2570) end
now = now + 86400
C_AuctionHouse.GetCommoditySearchResultInfo = function() return { unitPrice = 600 } end
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2570)
local nowP, avg, change, days = ns.Prices:Trend(2570)
eq(nowP, 600, "trend now") eq(avg, 500, "7-day avg") eq(math.floor(change * 100 + 0.5), 20, "change +20%") eq(days >= 6, true, "days recorded")
-- market tab + sorting + chart + preview through the real UI
for _, b in ipairs(frame.tabs) do if b.key == "market" then b._scripts.OnClick() end end
local row1 = frame.rows[1]
eq(row1.entry and row1.entry.kind, "market", "market row shown")
row1._scripts.OnClick(row1, "LeftButton")
eq(_G.ArtisanLedgerHistory._shown, true, "chart opens")
local chartFrame
for _, c in ipairs(_G.ArtisanLedgerHistory._children) do if c._scripts.OnUpdate then chartFrame = c end end
chartFrame._scripts.OnUpdate(chartFrame)
for _, b in ipairs(_G.ArtisanLedgerHistory.ranges) do b._scripts.OnClick() end
-- sort every column on every tab through all three states
for _, tb in ipairs(frame.tabs) do
    tb._scripts.OnClick()
    for _, hb in ipairs(frame.hbtn) do for _ = 1, 3 do hb._scripts.OnClick() end end
end
-- sort correctness on unlearned: profit column ascending
for _, tb in ipairs(frame.tabs) do if tb.key == "recipes" then tb._scripts.OnClick() end end
frame.hbtn[1]._scripts.OnClick() frame.hbtn[1]._scripts.OnClick() -- name ascending
local prev
for _, r in ipairs(frame.rows) do
    if r.entry and r.entry.rec then
        local n = r.entry.rec.n:lower()
        if prev then assert(prev <= n, "name ascending order") end
        prev = n
    end
end
-- ctrl-click preview
_G.__mod = "DRESSUP"
ns.UI:Preview({ out = 2570 })
assert(dressed and dressed:find("2570"), "dressing room opened")
dressed = nil
ns.UI:Preview({ out = 2589 })
eq(dressed, nil, "non-wearable not previewed")
_G.__mod = nil

-- ===== v1.5: researched sources, click to craft, footer
ns.db.recipes[8101] = { n = "Tough Scorpid Helm", prof = 165, out = 8214, r = { { id = 2320, q = 1 } } }
lbl, kind = ns.Sources:For(ns.db.recipes[8101])
eq(kind, "data", "researched source used") eq(lbl, "Drop", "drop label")
assert(ns.SourceData[ns.Sources.Norm("Tough Scorpid Helm")][3]:find("Wastewander Assassin"), "drop detail")
ns.db.recipes[8102] = { n = "Black Whelp Slippers", prof = 165, out = 2570, r = { { id = 2320, q = 1 } } }
assert(select(3, ns.Sources:For(ns.db.recipes[8102]))[3]:find("Granny Finespindle"), "vendor detail")
-- click to craft
local crafted
IsShiftKeyDown = function() return false end
IsControlKeyDown = function() return false end
local alt = false
IsAltKeyDown = function() return alt end
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.IsTradeSkillReady = function() return true end
-- like the real 10.0+ API: recipe info has no numAvailable; the count comes from GetCraftableCount
C_TradeSkillUI.GetRecipeInfo = function(id) return { learned = true } end
C_TradeSkillUI.GetCraftableCount = function(id) return 4 end
C_TradeSkillUI.CraftRecipe = function(id, n) crafted = { id, n } end
-- Forever blocks addon crafting: the ledger selects in Blizzard's window with OpenRecipe instead
local picked
C_TradeSkillUI.OpenRecipe = function(id) picked = id end
local opened
C_TradeSkillUI.OpenTradeSkill = function(p) opened = p end
ns.char.professions[165].known[9002] = true
ns.Recipes.currentProfession = nil
ns.UI:Craft({ kind = "recipe", id = 9002, rec = ns.db.recipes[9002] }, false)
eq(opened, nil, "never calls the blocked open function") eq(crafted, nil, "no craft while closed")
-- with the profession closed, the craft bar just says to open it: nothing is laid over any window
ns.UI:SetView("recipes")
ns.UI.state.selected = { id = 9002, rec = ns.db.recipes[9002] }
ns.UI:Refresh(true)
eq(frame.craftBar.go.label._text, "Open Leatherworking", "bar says which profession to open")
eq(frame.craftBar.go.disabled, true, "but it can't open it itself")
eq(_G.ArtisanLedgerOpenProfession, nil, "no invisible button anywhere")
ns.UI.state.selected = nil
ns.UI:Refresh(true)
ns.Recipes.currentProfession = 165
picked = nil
ns.UI:Craft({ kind = "recipe", id = 9002, rec = ns.db.recipes[9002] }, false)
eq(picked, 9002, "craft selects it in Blizzard's window") eq(crafted, nil, "the ledger never crafts itself")
-- through the real row click
for _, tb in ipairs(frame.tabs) do if tb.key == "recipes" then tb._scripts.OnClick() end end
crafted = nil
for _, r in ipairs(frame.rows) do
    if r.entry and r.entry.id == 9002 then r._scripts.OnClick(r, "LeftButton") end
end
eq(crafted, nil, "a click selects, it doesn't craft")
eq(ns.UI.state.selected and ns.UI.state.selected.id, 9002, "row selected")
eq(frame.craftBar._shown, true, "craft bar shows")
assert(frame.craftBar.go.label._text:find("Craft"), "craft button ready")
frame.craftBar.plus._scripts.OnClick() frame.craftBar.plus._scripts.OnClick()
eq(ns.UI.state.qty, 3, "quantity up")
picked = nil
frame.craftBar.go._scripts.OnClick()
eq(picked, 9002, "craft button selects it in Blizzard's window") eq(crafted, nil, "and doesn't craft itself")
frame.craftBar.max._scripts.OnClick()
eq(ns.UI.state.qty, 4, "max = all you can make")
frame.craftBar.close._scripts.OnClick()
eq(ns.UI.state.selected, nil, "craft bar closed") eq(frame.craftBar._shown, false, "bar hidden")
assert(frame.footer:GetText():find("Session"), "footer text")

-- ===== v1.6: characters, disenchant, bags, loot alerts, gold, crafting window
eq(ns.db.characters["Player-Realm"], nil, "old shared slot removed")
assert(ns.db.characters["Player-1111-00FF00AA"], "real GUID slot kept")
eq(ns.db.characters["Realm|Tester"], ns.char, "current character keyed Realm|Name")
eq(ns.char.guid, "Player-4372-0ABC1234", "GUID kept as a field")
-- character switcher
eq(ns.View(), ns.char, "view defaults to you")
pickMenu(frame.charBtn, "Alt")
eq(ns.View().name, "Alt", "switched to alt")
for _, tb in ipairs(frame.tabs) do tb._scripts.OnClick() end
pickMenu(frame.charBtn, "(you)")
eq(ns.View(), ns.char, "switched back")

-- disenchant maths: green armor, required level 30 (row 26-30: 2-5 Soul Dust / 1-2 Lesser Mystic / Small Glowing)
local items = {
    [5001] = { "Green Helm", 2, 35, 30, "INVTYPE_HEAD", 4, 500 },
    [5002] = { "Green Sword", 2, 35, 30, "INVTYPE_WEAPON", 2, 800 },
    [5003] = { "Blue Ring", 3, 60, 55, "INVTYPE_FINGER", 4, 2000 },
    [5004] = { "Grey Junk", 0, 10, 5, "INVTYPE_HEAD", 4, 30 },
}
local baseInfo = C_Item.GetItemInfo
C_Item.GetItemInfo = function(id)
    local d = items[id]
    if not d then return baseInfo(id) end
    return d[1], "|Hitem:" .. id .. "|h[" .. d[1] .. "]|h", d[2], d[3], d[4], "", "", 1, d[5], 134400, d[7], d[6], 0, 0
end
ns.db.settings.ahCut = 0
ns.db.prices.ah[11083] = { unit = 1000, t = now }  -- Soul Dust 10s
ns.db.prices.ah[11134] = { unit = 2000, t = now }  -- Lesser Mystic 20s
ns.db.prices.ah[11138] = { unit = 5000, t = now }  -- Small Glowing 50s
local v = ns.Disenchant:Value(5001)
-- armor: 0.76*3.5*1000 + 0.20*1.5*2000 + 0.04*5000 = 2660 + 600 + 200
eq(v, 3460, "green armor DE value")
v = ns.Disenchant:Value(5002)
-- weapon: 0.20*3.5*1000 + 0.76*1.5*2000 + 0.04*5000 = 700 + 2280 + 200
eq(v, 3180, "green weapon DE value")
local outs = ns.Disenchant:Outcomes(5003)
eq(outs[1][1], 14344, "blue lvl55 -> Large Brilliant") eq(outs[2][1], 20725, "nexus chance")
eq(ns.Disenchant:Outcomes(5004), nil, "grey can't be disenchanted")
local cmp = ns.Disenchant:Compare(5001, 1, false)
eq(cmp.best, "de", "disenchant beats vendor 5s") eq(cmp.vendor, 500, "vendor value")
ns.db.prices.ah[5001] = { unit = 9000, t = now }
cmp = ns.Disenchant:Compare(5001, 1, false)
eq(cmp.best, "ah", "AH wins when higher")
cmp = ns.Disenchant:Compare(5001, 1, true)
eq(cmp.ah, nil, "soulbound can't be auctioned") eq(cmp.best, "de", "soulbound -> de")

-- bags tab and loot alerts
local bagItems = { [0] = { { itemID = 5001, stackCount = 1, isBound = false, quality = 2 }, { itemID = 5004, stackCount = 1, quality = 0 } } }
C_Container = {
    GetContainerNumSlots = function(b) return bagItems[b] and #bagItems[b] or 0 end,
    GetContainerItemInfo = function(b, sl) return bagItems[b] and bagItems[b][sl] end,
}
for _, tb in ipairs(frame.tabs) do if tb.key == "bags" then tb._scripts.OnClick() end end
local found
for _, r in ipairs(frame.rows) do if r.entry and r.entry.itemID == 5001 then found = r end end
assert(found, "bag item listed")
found._scripts.OnEnter(found)
for _, hb in ipairs(frame.hbtn) do hb._scripts.OnClick() end
ns.db.settings.lootAlerts = true
local function toastFor(id)
    for _, c in ipairs(UIParent._children) do if c._kind == "Button" and c._shown and rawget(c, "itemID") == id then return c end end
end
-- a gear swap puts gloves (a green) in your bags: no alert
bagItems[0][3] = { itemID = 5002, stackCount = 1, quality = 2 }
fire("BAG_UPDATE_DELAYED")
eq(toastFor(5002), nil, "items arriving in your bags (gear swaps, bank, mail) don't alert")
-- real loot does
fire("CHAT_MSG_LOOT", "You receive loot: |cff1eff00|Hitem:5002::::::::60:::::|h[Green Sword]|h|r.", "Tester")
assert(toastFor(5002), "loot alert shown for a looted green")
toastFor(5002):Hide()
eq(select(2, ns.Disenchant.ParseLoot("You receive loot: |Hitem:5001:|h[Green Helm]|hx3.")), 3, "stack count read")
eq(ns.Disenchant.ParseLoot("Rose Elaine receives loot: |Hitem:5001:|h[Green Helm]|h."), nil, "someone else's loot ignored")
eq(ns.Disenchant.ParseLoot("You create: |Hitem:5001:|h[Green Helm]|h."), nil, "crafting isn't loot")
-- quest rewards and opened containers ("You receive item") alert, but not purchases at a vendor
eq(ns.Disenchant.ParseLoot("You receive item: |Hitem:5001:|h[Green Helm]|h."), 5001, "quest reward counts")
fire("MERCHANT_SHOW")
eq(ns.Disenchant.ParseLoot("You receive item: |Hitem:5001:|h[Green Helm]|h."), nil, "a purchase doesn't")
eq(ns.Disenchant.ParseLoot("You receive loot: |Hitem:5001:|h[Green Helm]|h."), 5001, "but real loot still does")
fire("MERCHANT_CLOSED")
-- grays don't alert
fire("CHAT_MSG_LOOT", "You receive loot: |Hitem:5004:|h[Grey Junk]|h.", "Tester")
eq(toastFor(5004), nil, "grey items don't alert")

-- gold tracking
fire("TRAINER_CLOSED")
fire("MERCHANT_SHOW")
money = money - 1200 fire("PLAYER_MONEY")      -- bought something
money = money + 300 fire("PLAYER_MONEY")       -- sold something
fire("MERCHANT_CLOSED")
money = money + 5000 fire("PLAYER_MONEY")      -- other
local t = ns.Gold:Totals(ns.char, "session")
eq(t.vendor.s, 1200, "vendor spent") eq(t.vendor.e, 300, "vendor earned") eq(t.other.e, 5000, "other earned")
eq(t.earned, 5300, "total earned") eq(t.spent, 1200, "total spent")
eq(ns.Gold:Totals(ns.char, "today").earned, 5300, "today matches")
for _, tb in ipairs(frame.tabs) do if tb.key == "gold" then tb._scripts.OnClick() end end
eq(frame.rows[1].entry.total, true, "gold total row first")
for _, lbl in ipairs({ "Today", "Last 7 days", "All time", "This session" }) do pickMenu(frame.filterBtn, lbl) end

-- crafting window: dock and replace
ProfessionsFrame = newWidget("Frame")
ProfessionsFrame._shown = true
ProfessionsFrame.CraftingPage = false
local scale = 1
ProfessionsFrame.SetScale = function(_, v) scale = v end
ProfessionsFrame.GetScale = function() return scale end
ProfessionsFrame.GetAlpha = function() return 1 end
C_TradeSkillUI.IsTradeSkillLinked = function() return false end
frame:Hide()
ns.db.settings.craftMode = "dock"
fire("TRADE_SKILL_SHOW")
eq(_G.ArtisanLedgerSide._shown, true, "side panel opens beside the profession")
eq(frame._shown, false, "the big window stays closed")
fire("TRADE_SKILL_CLOSE")
eq(_G.ArtisanLedgerSide._shown, false, "side panel closes with profession")
-- "replace" (hide Blizzard's window) is gone: an old setting becomes "beside"
ns.db.settings.craftMode = "replace"
eq(ns.Craft.Mode(), "dock", "replace mode retired")
ProfessionsFrame.IsShown = function(self) return self._shown end
ProfessionsFrame._shown = true
fire("TRADE_SKILL_SHOW")
eq(ProfessionsFrame._shown, true, "Blizzard's window is never hidden")
eq(_G.ArtisanLedgerSide._shown, true, "the panel docks beside it")
fire("TRADE_SKILL_CLOSE")
ns.db.settings.craftMode = "dock"
ProfessionsFrame._shown = true

-- leveling planner
ns.db.recipes[9101] = { n = "Nightscape Headband", prof = 165, out = 8176, r = { { id = 4304, q = 5 } } }
ns.db.recipes[9102] = { n = "Thick Armor Kit", prof = 165, out = 8173, r = { { id = 4304, q = 5 } } }
ns.db.recipes[9103] = { n = "Nightscape Pants", prof = 165, out = 8193, r = { { id = 4304, q = 14 } } }
ns.db.prices.manual[4304] = 100
ns.db.prices.manual[8176] = 0 ns.db.prices.manual[8173] = 0 ns.db.prices.manual[8193] = 0
local lp = { name = "Leatherworking", skill = 205, max = 225, known = { [9101] = true, [9102] = true }, unknown = {}, diff = { [9101] = 0, [9102] = 2 } }
ns.db.settings.levelCountResale = false
local best = ns.Leveling:BestNow(165, lp)
eq(best[1].id, 9101, "orange recipe is the cheapest per point")
eq(best[1].perPoint, 500, "orange: cost per point = cost") eq(best[2].perPoint, 2000, "green: cost / 0.25")
local steps, total = ns.Leveling:Route(165, "Leatherworking", 205, { ["nightscape headband"] = true })
eq(steps[1].name, "Nightscape Headband", "route starts at the current step") eq(steps[1].current, true, "marked current")
eq(steps[1].crafts, 20, "remaining crafts scaled (24 * 10/12)")
eq(steps[1].cost, 10000, "step priced")
eq(steps[2].name, "Nightscape Pants", "next step") eq(steps[2].known, false, "unknown recipe flagged")
eq(steps[3].train, true, "Artisan training before 225") eq(steps[3].rank, "Artisan", "rank")
eq(#ns.Leveling:Route(165, "Leatherworking", 300), 0, "at 300 route is empty")
ns.char.professions[165] = lp
ns.viewChar = nil ns.UI.state.prof = 165 frame:Show()
for _, tb in ipairs(frame.tabs) do if tb.key == "level" then tb._scripts.OnClick() end end
local kinds = {}
for _, r in ipairs(frame.rows) do if r.entry then kinds[r.entry.kind] = true end end
eq(kinds.levelhead and kinds.levelbest and kinds.levelstep and true, true, "level tab shows plan rows")
for _, r in ipairs(frame.rows) do if r.entry and r.entry.kind == "levelbest" then r._scripts.OnEnter(r) break end end
ns.db.settings.levelCountResale = true

-- ===== v1.8: usability
local UIs = ns.UI.state
-- grouped craft log: 3 quick crafts of one recipe, one other craft, then the first again much later
ns.char.log = {
    { t = now - 5000, id = 9002, n = "Prowler's Leather Gloves", out = 2570, qty = 1, cost = 100, value = 150, profit = 50 },
    { t = now - 900, id = 9002, n = "Prowler's Leather Gloves", out = 2570, qty = 1, cost = 100, value = 150, profit = 50 },
    { t = now - 700, id = 9002, n = "Prowler's Leather Gloves", out = 2570, qty = 1, cost = 100, value = 90, profit = -10 },
    { t = now - 500, id = 9002, n = "Prowler's Leather Gloves", out = 2570, qty = 1, cost = 100, value = 150, profit = 50 },
    { t = now - 100, id = 9001, n = "Brawler's Leather Belt", qty = 1, cost = 10, value = 30, profit = 20 },
}
ns.viewChar = nil
UIs.prof = nil
UIs.sort.log = nil
ns.UI:SetView("log")
local r1, r2 = frame.rows[1].entry, frame.rows[2].entry
eq(r1.kind, "log", "newest single craft first") eq(r1.e.n, "Brawler's Leather Belt", "belt")
eq(r2.kind, "loggroup", "three quick crafts grouped") eq(#r2.children, 3, "group size") eq(r2.e.profit, 90, "group profit summed")
eq(frame.rows[3].entry.kind, "log", "the much older craft stays separate")
frame.rows[2]._scripts.OnEnter(frame.rows[2])
frame.rows[2]._scripts.OnClick(frame.rows[2], "LeftButton")
eq(frame.rows[3].entry.child, true, "group opens to show each craft") eq(frame.rows[5].entry.child, true, "all three")
frame.rows[2]._scripts.OnClick(frame.rows[2], "LeftButton")
eq(frame.rows[3].entry.child, nil, "and folds again")

-- crafting: select in Blizzard's window (no confirm dialog: Blizzard's Create is the confirmation)
ns.db.prices.manual[2589] = 100
crafted, picked = nil, nil
ns.Recipes.currentProfession = 165
ns.UI:Craft({ id = 9002, rec = ns.db.recipes[9002] }, 4)
eq(picked, 9002, "selected straight away") eq(crafted, nil, "never crafted by the ledger")
-- profession closed: ask the game to open it on the recipe, and select it once it's open
ns.Recipes.currentProfession = nil
picked = nil
ns.UI:Craft({ id = 9002, rec = ns.db.recipes[9002] }, 1)
eq(ns.UI.pendingRecipe, 9002, "waiting to select it") eq(picked, 9002, "asked the game to open it there")
picked = nil
ns.Recipes.currentProfession = 165
fire("TRADE_SKILL_SHOW")
eq(picked, 9002, "selected once the profession is open") eq(ns.UI.pendingRecipe, nil, "nothing left waiting")
fire("TRADE_SKILL_CLOSE")
ns.Recipes.currentProfession = 165
eq(ns.UI.Craftable(9002), 4, "craftable count read from GetCraftableCount")
local gcc = C_TradeSkillUI.GetCraftableCount
C_TradeSkillUI.GetCraftableCount = nil
eq(type(ns.UI.Craftable(9002)), "number", "without it, counted from bags")
C_TradeSkillUI.GetCraftableCount = gcc
-- enchants: selected too
ns.db.recipes[9050] = { n = "Enchant Bracer - Minor Health", prof = 165, r = { { id = 2589, q = 1 } } }
picked = nil
ns.UI:Craft({ id = 9050, rec = ns.db.recipes[9050] }, 1)
eq(picked, 9050, "enchant selected in Blizzard's window")

-- bank and shopping list
C_Container = C_Container or {}
local savedSlots, savedInfo = C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo
C_Container.GetContainerNumSlots = function(bag) return bag == -1 and 1 or 0 end
C_Container.GetContainerItemInfo = function(bag, slot) if bag == -1 then return { itemID = 4304, stackCount = 30 } end end
fire("BANKFRAME_OPENED") fire("BANKFRAME_CLOSED")
C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo = savedSlots, savedInfo
eq(ns.Bank:Count(4304), 30, "bank remembered")
eq(ns.Bank:Have(4304), 30, "bags + bank")
local lsteps = ns.Leveling:Route(165, "Leatherworking", 205, { ["nightscape headband"] = true })
local shop, shopTotal, _, unknownSteps = ns.Leveling:Shopping(lsteps)
local thick
for _, it in ipairs(shop) do if it.id == 4304 then thick = it end end
eq(thick.need, 240, "20 headbands x5 + 10 pants x14") eq(thick.have, 30, "have counts the bank") eq(thick.buy, 210, "to buy")
eq(thick.cost, 21000, "priced") eq(unknownSteps > 0, true, "steps with unseen recipes are reported")
ns.char.professions[165] = lp
UIs.prof = 165
ns.UI:SetView("level")
local sawShop = false
for _, e in ipairs(UIs.data) do if e.kind == "shop" then sawShop = true end end
UIs.offset = #UIs.data ns.UI:Refresh(true)
for _, r in ipairs(frame.rows) do
    if r.entry and r.entry.kind == "shop" then r._scripts.OnEnter(r) r._scripts.OnClick(r, "LeftButton") end
end
eq(sawShop, true, "shopping list rows in Level up")
assert(frame.scanStatus._text:find("Shopping"), "footer shows shopping total")
-- fold a section
UIs.offset = 0 ns.UI:Refresh(true)
local before = #UIs.data
frame.rows[1]._scripts.OnClick(frame.rows[1], "LeftButton")
eq(#UIs.data < before, true, "heading folds its section")
frame.rows[1]._scripts.OnClick(frame.rows[1], "LeftButton")
eq(#UIs.data, before, "and unfolds")

-- getting started
ns.db.guideHidden = nil
ns.db.lastFullScan = 0
ns.UI:Refresh()
eq(frame.guide._shown, true, "guide shows while setup is unfinished")
frame.help._scripts.OnClick()
eq(frame.guide._shown, false, "help toggles it off") eq(ns.db.guideHidden, true, "and remembers")
frame.help._scripts.OnClick()
eq(frame.guide._shown, true, "help brings it back")
frame.guide.hide._scripts.OnClick()
eq(frame.guide._shown, false, "Got it hides it")

-- empty search offers the other views
ns.UI:SetView("recipes")
UIs.prof = nil
frame.search._text = "timbermaw"
frame.search._scripts.OnTextChanged(frame.search)
eq(#UIs.data, 0, "no known recipe matches")
assert(frame.empty._text:find("Nothing called"), "says why it's empty")
local jump
for _, b in ipairs(frame.emptyBtns) do if b._shown and b.label._text:find("To learn") then jump = b end end
assert(jump, "offers the view where it was found")
jump._scripts.OnClick()
eq(UIs.tab, "unlearned", "jumped to To learn") eq(#UIs.data > 0, true, "found there")
frame.search._text = "" frame.search._scripts.OnTextChanged(frame.search)

-- remember where you were
ns.UI:SetView("market")
frame:Hide()
eq(ns.char.ui.tab, "market", "view saved on close")
UIs.placeChar = nil
ns.UI:Toggle()
eq(UIs.tab, "market", "view restored")

-- resize and text size
frame.grip._scripts.OnMouseDown() frame.grip._scripts.OnMouseUp()
eq(ns.cdb.window.w, 650, "size saved")
ns.db.settings.textSize = 1 ns.UI:ApplyTheme()
local rowsNormal = ns.UI.ROWS
ns.db.settings.textSize = 1.3
ns.UI:ApplyTheme()
eq(ns.UI.ROWS < rowsNormal, true, "larger text, fewer taller rows")
ns.db.settings.textSize = 1
ns.UI:ApplyTheme()
eq(ns.UI.ROWS, rowsNormal, "back to normal")

-- mini bar
frame.miniBtn._scripts.OnClick()
eq(frame._shown, false, "ledger hides") eq(_G.ArtisanLedgerMini._shown, true, "mini bar shows")
assert(_G.ArtisanLedgerMini.line1._text:find("Session"), "mini shows the session")
eq(ns.cdb.miniShown, true, "mini remembered")
_G.ArtisanLedgerMini.open._scripts.OnClick()
eq(frame._shown, true, "Open brings the ledger back") eq(_G.ArtisanLedgerMini._shown, false, "mini hidden")

-- price health
ns.db.lastFullScan = now - 3600
assert(ns.UI:PriceHealth():find("fresh"), "fresh prices")
ns.db.lastFullScan = now - 30 * 86400
assert(ns.UI:PriceHealth():find("rescan"), "old prices ask for a rescan")

-- options sections
ns.Options:Toggle()
for _, k in ipairs({ "look", "craft", "data" }) do ns.Options:ShowPage(k) end
ns.Options:Toggle()

-- loot alert drag
for _, c in ipairs(UIParent._children) do
    if c._scripts.OnDragStart and c._scripts.OnDragStop and c.ag then
        IsShiftKeyDown = function() return true end
        c._scripts.OnDragStart(c) c._scripts.OnDragStop(c) c._scripts.OnClick(c)
        IsShiftKeyDown = function() return false end
    end
end

-- tooltip block: one option per line, best first
do
    local lines = {}
    local tt = { AddLine = function(_, a) lines[#lines + 1] = a end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. "  ||  " .. b end }
    ns.db.settings.coinIcons = false
    ns.db.prices.ah[5001] = { unit = 108099, t = now - 9 * 3600, n = 1 }
    ns.Prices:AddTooltip(tt, 5001)
    for _, l in ipairs(lines) do realPrint("   ", (l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "[v]")), "\n") end
    assert(lines[3]:find("ReadyCheck"), "best option first, marked")
    for _, l in ipairs(lines) do assert(not l:find("Best:"), "no crammed one-line comparison") end
    ns.db.settings.coinIcons = true
end

-- ===== v1.9: materials, loot learning, poisons, new sources
itemDB[4304] = { "Thick Leather", 1 }
itemDB[8343] = { "Heavy Silken Thread", 1 }
local mi = ns.Materials:Info(4304)
eq(mi.how, "SKIN", "thick leather is skinned") eq(mi.group, "Leather and hides", "grouped")
assert(mi.where:find("Feralas"), "farm spots listed")
eq(ns.Materials:Info(2320).label, "Vendor", "thread from vendors")
-- loot learning
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return "|Hitem:4304|h[Thick Leather]|h" end
GetLootSlotInfo = function() return nil, "Thick Leather", 3 end
GetRealZoneText = function() return "Feralas" end
fire("LOOT_READY") fire("LOOT_READY")
eq(ns.db.lootZones[4304]["Feralas"], 6, "your loot zones remembered")
GetLootSlotLink = function() return "|Hitem:99999|h[Junk]|h" end
fire("LOOT_READY")
eq(ns.db.lootZones[99999], nil, "only crafting materials are tracked")
-- materials views
ns.viewChar = nil
UIs.prof = 165
ns.char.professions[165].known[9101] = true
frame.search._text = "" frame.search._scripts.OnTextChanged(frame.search)
ns.UI:SetView("mats")
local gotGroup, matIndex
for i, e in ipairs(UIs.data) do
    if e.kind == "matgroup" and e.key == "Leather and hides" then gotGroup = true end
    if e.kind == "mat" and e.id == 4304 then matIndex = i end
end
eq(gotGroup, true, "materials grouped by type") assert(matIndex, "thick leather listed")
ns.UI:RowTooltip(frame.rows[1], UIs.data[matIndex])
ns.UI:RowClick(UIs.data[matIndex], "LeftButton")
UIs.offset = #UIs.data ns.UI:Refresh(true)
local detail = ""
for _, e in ipairs(UIs.data) do if e.kind == "matinfo" then detail = detail .. e.text .. "\n" end end
assert(detail:find("Feralas"), "opened material shows where to farm")
assert(detail:find("looted it in"), "and where you've looted it")
assert(detail:find("Used in"), "and what uses it")
-- zone search
frame.search._text = "hinterlands" frame.search._scripts.OnTextChanged(frame.search)
local found = false
for _, e in ipairs(UIs.data) do if e.kind == "mat" and e.id == 4304 then found = true end end
eq(found, true, "searching a zone finds what you can farm there")
frame.search._text = "" frame.search._scripts.OnTextChanged(frame.search)
-- by recipe
ns.UI:SetView("matrecipes")
local recRow
for i, e in ipairs(UIs.data) do if e.kind == "matrec" and e.id == 9101 then recRow = i end end
assert(recRow, "recipe listed")
ns.UI:RowClick(UIs.data[recRow], "LeftButton")
eq(UIs.data[recRow + 1].kind, "matneed", "recipe opens to its materials")
UIs.offset = #UIs.data ns.UI:Refresh(true)
ns.UI:RowTooltip(frame.rows[1], UIs.data[recRow + 1])
ns.UI:RowClick(UIs.data[recRow + 1], "LeftButton")
eq(UIs.tab, "mats", "material click jumps to By material") eq(UIs.matOpen[4304], true, "and opens it")
for _, hb in ipairs(frame.hbtn) do for _ = 1, 3 do hb._scripts.OnClick() end end
-- poisons are removed from the addon entirely
ns.db.recipes[9500] = { n = "Instant Poison", prof = 40, out = 6947, r = { { id = 2930, q = 1 } } }
itemDB[6947] = { "Instant Poison", 1 } itemDB[2930] = { "Dust of Decay", 1 }
ns.char.professions[40] = { name = "Poisons", skill = 100, max = 300, known = { [9500] = true }, unknown = {} }
ns.char.log[#ns.char.log + 1] = { t = now, id = 9500, n = "Instant Poison", out = 6947, cost = 10, value = 5, profit = -5 }
ns.char.totals.crafts = ns.char.totals.crafts + 1
ns.db.prices.ah[6947] = { unit = 99, t = now } ns.db.prices.ah[2930] = { unit = 5, t = now }
ns.Shopping:AddRecipe(9500, 2)
local crafts0 = ns.char.totals.crafts
ns.Recipes:PurgePoisons()
eq(ns.char.professions[40], nil, "Poisons profession removed")
eq(ns.db.recipes[9500], nil, "poison recipes removed")
for _, e in ipairs(ns.char.log) do assert(e.id ~= 9500, "poison crafts removed from the log") end
eq(ns.char.totals.crafts, crafts0 - 1, "and from the totals")
eq(ns.db.prices.ah[6947], nil, "poison prices forgotten") eq(ns.db.prices.ah[2930], nil, "poison reagent prices forgotten")
eq(ns.Shopping:RecipeCrafts(9500), nil, "off the shopping list")
-- and never come back: no booking, no pricing, no tooltip
ns.db.recipes[9500] = { n = "Instant Poison", prof = 40, out = 6947, r = { { id = 2930, q = 1 } } }
local logN = #ns.char.log
fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 9500)
eq(#ns.char.log, logN, "poison crafts aren't booked")
ns.db.recipes[9500] = nil
C_AuctionHouse.GetNumCommoditySearchResults = function() return 1 end
C_AuctionHouse.GetCommoditySearchResultInfo = function() return { unitPrice = 77, quantity = 5 } end
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 6947)
eq(ns.db.prices.ah[6947], nil, "poison searches aren't recorded")
eq(ns.Prices.IsPoison(18000, true), false, "other items are fine")
-- new Forever sources
local lbl2, kind2, det2 = ns.Sources:For({ n = "Mooncloth", prof = 197 })
assert(det2 and det2[3]:find("Qia"), "Mooncloth from Qia (Wowhead Forever guide)")

-- ===== v1.10: farm runs, spots, routes, arrow
-- the loop planner: a scrambled unit square should come back as its perimeter, not a bow-tie
local sq = { { x = 0, y = 0 }, { x = 1, y = 1 }, { x = 1, y = 0 }, { x = 0, y = 1 } }
local tour = ns.Farm.PlanLoop(sq, 0, 0)
eq(#tour, 4, "every spot visited") eq(math.floor(ns.Farm.LoopLength(tour) * 1000 + 0.5), 4000, "shortest loop, no crossings")
local cloud = {}
for i = 1, 40 do cloud[i] = { x = ((i * 37) % 100) / 100, y = ((i * 61) % 100) / 100 } end
local planned = ns.Farm.PlanLoop(cloud, 0.5, 0.5)
local naive = 0
for i = 1, #cloud do local a, b = cloud[i], cloud[(i % #cloud) + 1] naive = naive + math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
eq(ns.Farm.LoopLength(planned) < naive * 0.6, true, "planned loop is much shorter than visiting in loot order")
-- map + position mocks: world X points north, world Y points west
local px, py = 0.20, 0.50
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return 1444 end
C_Map.GetPlayerMapPosition = function() return { GetXY = function() return px, py end } end
C_Map.GetMapInfo = function(id) return { name = "Feralas" } end
CreateVector2D = function(x, y) return { x = x, y = y } end
C_Map.GetWorldPosFromMapPos = function(_, v) return 1, { GetXY = function() return -v.y * 3000, -v.x * 3000 end } end
GetPlayerFacing = function() return 0 end
GetLootSourceInfo = function() return "GameObject-0-1-2-3-4-5" end
GetLootSlotLink = function() return "|Hitem:4304|h[Thick Leather]|h" end
GetLootSlotInfo = function() return nil, "Thick Leather", 2 end
ns.Farm:Start(4304)
eq(ns.Farm:Active().id, 4304, "farm run started")
eq(_G.ArtisanLedgerFarm._shown, true, "farm bar shows")
fire("LOOT_READY")
px, py = 0.60, 0.50 fire("LOOT_READY")
px, py = 0.60, 0.80 fire("LOOT_READY")
eq(ns.Farm:Active().count, 6, "run counts loot")
eq(#ns.db.spots[4304][1444], 3, "three spots remembered")
assert(ns.Farm.route and #ns.Farm.route.points == 3, "loop planned from the spots")
-- stand west of a spot that lies due east: the arrow should point right (clockwise, negative rotation)
ns.Farm.route = { mapID = 1444, points = { { x = 0.60, y = 0.50 } } } ns.Farm.target = 1
px, py = 0.20, 0.50
local yards, turn = ns.Farm:Guide()
eq(math.floor(yards + 0.5), 1200, "distance in yards") eq(math.floor(turn * 100 + 0.5), math.floor(-math.pi / 2 * 100 + 0.5), "arrow points east")
ns.Farm:Replan()
ns.UI:UpdateFarmBar()
assert(_G.ArtisanLedgerFarm.rate._text:find("looted"), "rate shown")
-- world map overlay
WorldMapFrame = newWidget("Frame")
WorldMapFrame.ScrollContainer = { Child = newWidget("Frame") }
WorldMapFrame.GetMapID = function() return 1444 end
ns.Farm:DrawMap()
-- GatherMate2 nodes join the route
itemDB[10620] = { "Thorium Ore", 1 }
eq(ns.Farm.NodeMatches("Rich Thorium Vein", "Thorium Ore"), true, "node name matches ore")
eq(ns.Farm.NodeMatches("Peacebloom", "Peacebloom"), true, "herb node matches herb")
eq(ns.Farm.NodeMatches("Mithril Deposit", "Thorium Ore"), false, "other ore doesn't")
GatherMate2 = { nodeIDs = { ["Mining"] = { ["Rich Thorium Vein"] = 7 }, ["Herb Gathering"] = {} } }
GatherMate2MineDB = { [1444] = { [5000250000] = 7, [3000750000] = 7 } }
local gm = ns.Farm:Spots(10620, 1444)
eq(#gm, 2, "GatherMate2 nodes read") eq(gm[1].x == 0.5 or gm[2].x == 0.5, true, "coordinates decoded")
GatherMate2, GatherMate2MineDB = nil, nil
-- the material shows its farm button, best zones and routes
now = now + 900
ns.Farm:Stop()
eq(ns.Farm:Active(), nil, "run stopped") eq(_G.ArtisanLedgerFarm._shown, false, "farm bar hidden")
local bz = ns.Farm:BestZones(4304)
eq(#bz, 1, "zone rate saved") eq(math.floor(bz[1].perHour + 0.5), 24, "6 in 15 minutes = 24 an hour")
UIs.matOpen[4304] = true
ns.UI:SetView("mats")
local action, lines = nil, ""
for _, e in ipairs(UIs.data) do
    if e.kind == "mataction" and e.id == 4304 then action = e end
    if e.kind == "matinfo" then lines = lines .. e.text end
end
assert(action, "start farming line") assert(lines:find("best farms"), "best farms listed") assert(lines:find("Routes ready"), "routes listed")
ns.UI:RowTooltip(frame.rows[1], action)
ns.UI:RowClick(action, "LeftButton")
eq(ns.Farm:Active() and ns.Farm:Active().id, 4304, "start from the list")
for _, e in ipairs(UIs.data) do if e.kind == "mataction" and e.id == 4304 then action = e end end
ns.UI:RowClick(action, "LeftButton")
eq(ns.Farm:Active(), nil, "and stop")

-- ===== v1.10.1: pricing accuracy
-- one cheap single among a big stack mustn't set the price
eq(ns.Prices.MarketPrice({ { 100, 1 }, { 500, 99 } }), 500, "market price weighs quantity")
eq(ns.Prices.MarketPrice({ { 100, 30 }, { 500, 70 } }), 100, "cheap price holds when there's plenty")
-- materials you craft yourself are priced at what they cost you to make
ns.db.recipes[9601] = { n = "Bolt of Test Silk", prof = 197, out = 9900, qmin = 1, qmax = 1, r = { { id = 9901, q = 4 } } }
ns.db.recipes[9602] = { n = "Test Silk Robe", prof = 197, out = 9902, qmin = 1, qmax = 1, r = { { id = 9900, q = 2 }, { id = 9903, q = 1 } } }
itemDB[9900] = { "Bolt of Test Silk", 1 } itemDB[9901] = { "Test Silk", 1 } itemDB[9902] = { "Test Silk Robe", 2 } itemDB[9903] = { "Test Thread", 1 }
ns.char.professions[197] = { name = "Tailoring", skill = 200, max = 225, known = { [9601] = true, [9602] = true }, unknown = {} }
ns.Recipes:ResetMakers()
ns.db.prices.manual[9901] = nil ns.db.prices.manual[9900] = nil
ns.db.prices.ah[9901] = { unit = 50, t = now, n = 5 }
ns.db.prices.vendor[9903] = { unit = 10, t = now }
ns.db.prices.ah[9900] = nil
local e1 = ns.Recipes:Estimate(9602)
eq(e1.cost, 2 * 200 + 10, "bolts with no AH price are costed as crafted (4 silk x 50 each)")
eq(e1.parts[1].src, "crafted", "and labelled as crafted")
ns.db.prices.ah[9900] = { unit = 600, t = now, n = 3 }
eq(ns.Recipes:Estimate(9602).cost, 410, "crafting stays the cost when the AH is dearer")
ns.db.prices.ah[9900] = { unit = 150, t = now, n = 3 }
local e2 = ns.Recipes:Estimate(9602)
eq(e2.cost, 2 * 150 + 10, "AH is used when it's cheaper than crafting") eq(e2.parts[1].src, "ah", "labelled auction")
-- a recipe can't price itself through a loop
ns.db.recipes[9603] = { n = "Loop", prof = 197, out = 9901, qmin = 1, r = { { id = 9900, q = 1 } } }
ns.char.professions[197].known[9603] = true
ns.Recipes:ResetMakers()
ns.db.prices.ah[9901] = nil ns.db.prices.ah[9900] = nil
local e3 = ns.Recipes:Estimate(9602)
eq(e3.cost, nil, "circular recipes don't invent a price")
ns.char.professions[197] = nil ns.Recipes:ResetMakers()
-- the tooltip shows the whole sum
ns.db.prices.ah[9901] = { unit = 50, t = now, n = 5 }
ns.char.professions[197] = { name = "Tailoring", skill = 200, max = 225, known = { [9601] = true, [9602] = true }, unknown = {} }
ns.Recipes:ResetMakers()
local lines = {}
local saveAdd, saveDbl = GameTooltip.AddLine, GameTooltip.AddDoubleLine
GameTooltip.AddLine = function(_, a) lines[#lines + 1] = a end
GameTooltip.AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. " = " .. b end
ns.UI:RowTooltip(frame.rows[1], { kind = "recipe", id = 9602, rec = ns.db.recipes[9602], out = 9902, est = ns.Recipes:Estimate(9602) })
GameTooltip.AddLine, GameTooltip.AddDoubleLine = saveAdd, saveDbl
local all = table.concat(lines, "\n")
assert(all:find("if you craft it"), "crafted material explained")
assert(all:find("Materials cost"), "total cost line") assert(all:find("Profit per craft"), "profit line")
ns.char.professions[197] = nil ns.Recipes:ResetMakers()

-- ===== v1.11: Best to make
ns.db.recipes[9701] = { n = "Big Earner", prof = 165, out = 9711, qmin = 1, r = { { id = 9721, q = 1 } } }
ns.db.recipes[9702] = { n = "Small Earner", prof = 165, out = 9712, qmin = 1, r = { { id = 9722, q = 1 } } }
ns.db.recipes[9703] = { n = "Money Loser", prof = 165, out = 9713, qmin = 1, r = { { id = 9723, q = 1 } } }
for id, nm in pairs({ [9711] = "Big", [9712] = "Small", [9713] = "Loser", [9721] = "MatA", [9722] = "MatB", [9723] = "MatC" }) do itemDB[id] = { nm, 2 } end
ns.db.settings.ahCut = 0
ns.db.prices.ah[9721] = { unit = 1000, t = now } ns.db.prices.ah[9711] = { unit = 5000, t = now, n = 1 }
ns.db.prices.ah[9722] = { unit = 100, t = now } ns.db.prices.ah[9712] = { unit = 400, t = now, n = 9 }
ns.db.prices.ah[9723] = { unit = 900, t = now } ns.db.prices.ah[9713] = { unit = 100, t = now, n = 4 }
for _, id in ipairs({ 9701, 9702, 9703 }) do ns.char.professions[165].known[id] = true end
ns.char.bank = { items = { [9722] = 7 }, t = now }
-- looking at an alt must not change what "Best to make" shows
pickMenu(frame.charBtn, "Alt")
ns.UI:SetView("best")
eq(frame.charBtn._shown, false, "no character menu: it's always you")
local names = {}
for _, e in ipairs(UIs.data) do names[#names + 1] = e.rec.n end
local list = table.concat(names, ",")
assert(list:find("Big Earner") and list:find("Small Earner"), "your profitable recipes, even while viewing an alt")
assert(not list:find("Money Loser"), "losers are left out")
eq(UIs.data[1].rec.n, "Big Earner", "most profit first")
-- ready now: only what you have materials for
UIs.bestFilter = 2 ns.UI:Refresh()
eq(#UIs.data, 1, "only one is ready") eq(UIs.data[1].rec.n, "Small Earner", "the one with materials in the bank")
eq(UIs.data[1].can, 7, "counts bank materials")
assert(frame.scanStatus._text:find("Make all you can"), "footer totals making everything")
-- best margin
UIs.bestFilter = 3 ns.UI:Refresh()
eq(UIs.data[1].rec.n, "Big Earner", "best margin first (400% beats 300%)")
eq(math.floor(UIs.data[1].margin * 100 + 0.5), 400, "margin worked out")
-- clicking one gets it ready to craft, and the tooltip shows the full sum
ns.UI:RowTooltip(frame.rows[1], UIs.data[2])
ns.UI:RowClick(UIs.data[2], "LeftButton")
eq(UIs.selected and UIs.selected.id, 9702, "selected for the craft bar")
UIs.selected = nil
pickMenu(frame.filterBtn, "Leatherworking")
eq(UIs.bestProf, 165, "profession filter uses your own professions")
pickMenu(frame.filterBtn, "All my professions")
ns.viewChar = nil
UIs.bestFilter = 1
ns.db.settings.ahCut = 0.05

-- ===== v1.11.2: the ledger and Blizzard's window are independent
ns.db.settings.craftMode = "dock"
ProfessionsFrame = ProfessionsFrame or newWidget("Frame")
ProfessionsFrame:Show()
if frame._shown then frame:Hide() end
ns.Recipes.currentProfession = 165
fire("TRADE_SKILL_SHOW")
eq(_G.ArtisanLedgerSide._shown, true, "side panel opens beside the profession window")
eq(ProfessionsFrame._shown, true, "and the profession window stays open")
crafted = nil
fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 9002)
eq(ProfessionsFrame._shown, true, "crafting doesn't touch the window")
ns.Side:Close()
eq(ProfessionsFrame._shown, true, "closing the panel doesn't close the profession")
ProfessionsFrame:Hide()
fire("TRADE_SKILL_CLOSE")
ns.db.settings.craftMode = "separate"
ProfessionsFrame:Show()
ns.Side:Close()
fire("TRADE_SKILL_SHOW")
eq(_G.ArtisanLedgerSide._shown, false, "Don't open it: the panel stays closed")
ProfessionsFrame:Hide() fire("TRADE_SKILL_CLOSE")
ns.db.settings.craftMode = "dock"

-- ===== 2.0: shopping list, auction house shopper, main window, side panel
local Shop = ns.Shopping
Shop:Clear()
-- a recipe x3 needs 15 thick leather; you have 4 in bags and 6 in the bank
ns.db.recipes[9801] = { n = "Shop Kit", prof = 165, out = 9811, qmin = 1, r = { { id = 9821, q = 5 }, { id = 9822, q = 1 } } }
itemDB[9811] = { "Shop Kit", 2 } itemDB[9821] = { "Shop Leather", 1 } itemDB[9822] = { "Shop Thread", 1 }
ns.char.professions[165].known[9801] = true
local bagCount = { [9821] = 4, [9822] = 0 }
local savedCount = C_Item.GetItemCount
C_Item.GetItemCount = function(id) return bagCount[id] or 0 end
ns.char.bank = { items = { [9821] = 6 }, t = now }
Shop:AddRecipe(9801, 3)
local function entry(id) for _, e in ipairs((Shop:Needs())) do if e.id == id then return e end end end
eq(entry(9821).need, 15, "3 crafts x 5") eq(entry(9821).have, 10, "bags + bank") eq(entry(9821).buy, 5, "still to buy")
eq(entry(9822).buy, 3, "thread to buy")
-- buying more updates by itself
bagCount[9821] = 9
fire("BAG_UPDATE_DELAYED")
eq(entry(9821).buy, 0, "have enough after buying")
-- crafting a listed recipe counts it down
fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 9801)
eq(Shop:RecipeCrafts(9801), 2, "one craft done, two to go")
eq(entry(9821).need, 10, "need recalculated")
-- the auction house shopper
bagCount[9821] = 0
local searched, started, confirmed
C_AuctionHouse.MakeItemKey = function(id) return { itemID = id } end
C_AuctionHouse.SendSearchQuery = function(key) searched = key.itemID end
C_AuctionHouse.IsThrottledMessageSystemReady = function() return true end
C_AuctionHouse.GetItemCommodityStatus = function() return 2 end
local listings = { [9821] = { { unitPrice = 100, quantity = 3 }, { unitPrice = 150, quantity = 50 } } }
C_AuctionHouse.GetNumCommoditySearchResults = function(id) return #(listings[id] or {}) end
C_AuctionHouse.GetCommoditySearchResultInfo = function(id, i) return listings[id][i] end
C_AuctionHouse.StartCommoditiesPurchase = function(id, q) started = { id, q } end
C_AuctionHouse.ConfirmCommoditiesPurchase = function(id, q) confirmed = { id, q } end
GetMoney = function() return 1000000 end
AuctionHouseFrame = newWidget("Frame") AuctionHouseFrame:Show()
fire("AUCTION_HOUSE_SHOW")
eq(_G.ArtisanLedgerShopper._shown, true, "shopper opens beside the AH")
eq(searched, 9821, "searches the first thing you still need")
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9821)
local panel = _G.ArtisanLedgerShopper
assert(panel.result._text:find("^4 for"), "price for exactly what's missing (need 10, have 6 in the bank)")
eq(Shop.PriceFor({ { unit = 100, qty = 3 }, { unit = 150, qty = 50 } }, 10), 3 * 100 + 7 * 150, "walks the cheapest listings")
panel.buy._scripts.OnClick()
eq(started and started[2], 4, "asks the AH for the exact price of 4")
fire("COMMODITY_PRICE_UPDATED", 100, 400)
assert(panel.buy.label._text:find("Confirm"), "shows Confirm with the real total")
panel.buy._scripts.OnClick()
eq(confirmed and confirmed[2], 4, "buys on confirm")
bagCount[9821] = 4
fire("COMMODITY_PURCHASE_SUCCEEDED")
fire("BAG_UPDATE_DELAYED")
eq(searched, 9822, "moves on to the next item once you have enough")
-- nothing for sale: skip moves on, and it says so
listings[9822] = {}
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9822)
assert(panel.result._text:find("None for sale"), "says when nothing is for sale")
panel.skip._scripts.OnClick()
-- pricier than usual gets a warning
ns.db.prices.ah[9821] = { unit = 50, t = now, n = 10 }
bagCount[9821] = 0
Shop:Select(9821)
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9821)
assert(panel.note._text:find("Pricier"), "warns when it costs more than usual")
fire("AUCTION_HOUSE_CLOSED")
eq(panel._shown, false, "closes with the AH")
-- main window
ns.Ledger:Show()
local main = _G.ArtisanLedgerMain
eq(main._shown, true, "main window open")
for _, b in ipairs(main.filters) do b._scripts.OnClick() end
for _, b in ipairs(main.chips) do if b._shown then b._scripts.OnClick() end end
main.filters[1]._scripts.OnClick()
local L = ns.Ledger
eq(main.over._shown, true, "overview shows until you pick a recipe")
L:Click({ id = 9801, rec = ns.db.recipes[9801] }, "LeftButton")
eq(main.detail._shown, true, "recipe detail shows")
main.detail.plus._scripts.OnClick() main.detail.plus._scripts.OnClick()
main.detail.addList._scripts.OnClick()
eq(Shop:RecipeCrafts(9801), 5, "add to shopping list with a quantity (2 + 3)")
main.detail.back._scripts.OnClick()
eq(main.over._shown, true, "back to the overview")
L:Click({ id = 9101, rec = ns.db.recipes[9101], learn = true }, "LeftButton")
main.search._text = "shop leather" main.search._scripts.OnTextChanged(main.search)
main.search._text = "" main.search._scripts.OnTextChanged(main.search)
for _, h in ipairs(main.lh) do h._scripts.OnClick() end
main.more._scripts.OnClick(main.more)
local m = ns.UI.GetMenu()
for _, it in ipairs(m.items) do if it._shown and it.label._text:find("Gold") then it._scripts.OnClick() end end
eq(_G.ArtisanLedgerFrame._shown, true, "More opens the classic views") eq(ns.UI.state.tab, "gold", "on the right view")
-- side panel follows the recipe you click in Blizzard's window
ns.Side:Open()
ns.UI:UpdatePreview(9801)
local side = _G.ArtisanLedgerSide
assert(side.rName._text:find("Shop Kit"), "side panel shows the clicked recipe")
side.add._scripts.OnClick()
eq(Shop:RecipeCrafts(9801), 6, "+ List adds one craft")
ns.Side:Close()
C_Item.GetItemCount = savedCount
Shop:Clear()

-- ===== 2.0.1: Rose's professions (duplicates and another character's Tailoring)
do
    local rose = { name = "Rose Laine", class = "ROGUE", professions = {
        [165] = { name = "Leatherworking", skill = 255, max = 300, t = now - 100, known = { [9101] = true }, unknown = {} },
        [2830] = { name = "Leatherworking", skill = 250, max = 300, t = now - 9000, known = { [9102] = true }, unknown = { [9103] = true } },
        [393] = { name = "Skinning", skill = 260, max = 300, t = now, known = {}, unknown = {} },
        [2900] = { name = "Classic Skinning", skill = 200, max = 225, t = now - 50000, known = {}, unknown = {} },
        [40] = { name = "Poisons", skill = 180, max = 300, known = {}, unknown = {} },
        [197] = { name = "Tailoring", skill = 150, max = 225, known = {}, unknown = {} },
    } }
    local saveP, saveI = GetProfessions, GetProfessionInfo
    GetProfessions = function() return 1, 2 end
    GetProfessionInfo = function(i) return i == 1 and "Leatherworking" or "Skinning" end
    ns.Recipes:FixProfessions(rose, ns.Recipes:ActualProfessions())
    local names = {}
    for id, p in pairs(rose.professions) do names[#names + 1] = id .. "=" .. p.name end
    table.sort(names)
    eq(table.concat(names, ","), "165=Leatherworking,393=Skinning", "one of each, Tailoring and Poisons gone")
    eq(rose.professions[165].skill, 255, "newest skill kept")
    eq(rose.professions[165].known[9102], true, "recipes from the duplicate kept")
    eq(rose.professions[165].unknown[9103], true, "unlearned ones too")
    eq(ns.db.recipes[9102].prof, 165, "recipes moved to the fixed ID")
    -- without the game's list nothing is removed, only merged
    local other = { name = "Rose Elaine", professions = { [197] = { name = "Tailoring", known = {}, unknown = {} } } }
    ns.Recipes:FixProfessions(other, nil)
    eq(other.professions[197] ~= nil, true, "an alt's Tailoring is left alone")
    GetProfessions, GetProfessionInfo = saveP, saveI
end

-- right-click a profession button to remove it
ns.char.professions[197] = { name = "Tailoring", known = {}, unknown = {} }
ns.Ledger:Show()
local mainW = _G.ArtisanLedgerMain
local tb
for _, b in ipairs(mainW.chips) do if b._shown and b.label._text == "Tailoring" then tb = b end end
assert(tb, "tailoring button shown")
tb._scripts.OnClick(tb, "RightButton")
_G.ArtisanLedgerConfirm.yes._scripts.OnClick()
eq(ns.char.professions[197], nil, "removed by right-click")

-- ===== 2.1: alt-tracker storage
do
    -- two old copies of one character (by GUID and by name) become one "Realm|Name" record
    local a = { name = "Rose Laine", realm = "Realm", guid = "Player-1-AAA", professions = { [165] = { name = "Leatherworking", t = 5, known = { [9101] = true } } },
        log = { { t = 1, id = 9101 } }, totals = { crafts = 1, cost = 10, value = 20 } }
    local b = { name = "Rose Laine", realm = "Realm", professions = { [393] = { name = "Skinning", t = 9, known = {} } },
        log = { { t = 2, id = 9102 } }, totals = { crafts = 1, cost = 5, value = 9 }, bank = { items = { [4304] = 3 }, t = 7 } }
    local m = ns.MergeChar(a, b)
    eq(m.professions[165] ~= nil and m.professions[393] ~= nil, true, "professions from both copies")
    eq(#m.log, 2, "both crafts kept") eq(m.totals.crafts, 2, "totals added") eq(m.bank.items[4304], 3, "bank kept")
    -- the character you're on is saved under Realm|Name, alts likewise once they have a realm
    eq(ns.db.characters["Realm|Tester"], ns.char, "you: Realm|Tester")
    -- alts: counts and who knows what
    local alt = { name = "Rose Elaine", realm = "Realm", class = "MAGE", level = 60, money = 123456, lastSeen = now - 7200,
        bags = { items = { [4304] = 20 }, t = now }, bank = { items = { [4304] = 5 }, t = now },
        professions = { [197] = { name = "Tailoring", skill = 225, known = { [9601] = true }, unknown = {} } } }
    ns.db.characters["Realm|Rose Elaine"] = alt
    local list, all, others = ns.Alts:Counts(4304)
    eq(others, 25, "your alt holds 25 (bags 20, bank 5)")
    local lines = {}
    local tt = { AddLine = function(_, x) lines[#lines + 1] = x end, AddDoubleLine = function(_, x, y) lines[#lines + 1] = x .. " | " .. y end }
    ns.db.settings.altTooltip = nil -- the options walk earlier switched it off
    ns.Alts:AddTooltip(tt, 4304)
    local txt = table.concat(lines, "\n")
    assert(txt:find("Your characters") and txt:find("Rose Elaine") and txt:find("bank 5"), "tooltip lists who holds it")
    eq(#ns.Alts:KnownBy(9601, true), 1, "your alt knows the robe recipe")
    -- the shopping list mentions what alts have
    ns.Shopping:Clear()
    ns.Shopping:AddItem(4304, 100)
    local e
    for _, x in ipairs((ns.Shopping:Needs())) do if x.id == 4304 then e = x end end
    eq(e.alts, 25, "shopping list knows your alts have 25")
    ns.Shopping:Clear()
    -- characters window
    ns.Alts:Toggle()
    local win = _G.ArtisanLedgerAlts
    eq(win._shown, true, "characters window opens")
    local found
    for _, r in ipairs(win.rows) do if r._shown and r.c == alt then found = r end end
    assert(found and found.profs._text:find("Tailoring"), "alt listed with professions")
    found._scripts.OnEnter(found)
    found._scripts.OnClick(found, "RightButton")
    _G.ArtisanLedgerConfirm.yes._scripts.OnClick()
    eq(ns.db.characters["Realm|Rose Elaine"], nil, "right-click forgets a character")
    ns.Alts:Toggle()
    -- snapshots
    UnitLevel = function() return 42 end GetMoney = function() return 98765 end
    fire("PLAYER_MONEY")
    eq(ns.char.money, 98765, "gold saved") eq(ns.char.level, 42, "level saved")
end

-- ===== 2.4: leveling guide
do
    local saved = ns.char.professions[197]
    ns.db.recipes[8101] = { n = "Bolt of Linen Cloth", prof = 197, out = 2996, r = { { id = 2589, q = 2 } } }
    ns.db.recipes[8102] = { n = "Simple Linen Pants", prof = 197, out = 4254, r = { { id = 2996, q = 1 }, { id = 2320, q = 1 } } }
    ns.db.recipes[8103] = { n = "Brown Linen Vest", prof = 197, out = 2568, r = { { id = 2996, q = 1 }, { id = 2320, q = 1 } } }
    ns.db.prices.ah[2589] = { unit = 10, t = now, n = 5 }
    ns.db.prices.vendor[2320] = { unit = 10, t = now }
    ns.char.professions[197] = { name = "Tailoring", skill = 30, max = 75, known = { [8101] = true }, unknown = { [8102] = true, [8103] = true } }

    local g = ns.Leveling:Guide(197, 52)
    eq(#g.steps, 3, "three steps to 52") eq(g.crafts, 27, "crafts to the target")
    eq(g.steps[1].crafts, 11, "part-way step scaled from current skill") eq(g.steps[1].from, 30, "starts at your skill")
    eq(g.steps[1].known, true, "known recipe marked") eq(g.steps[2].known, false, "unlearned recipe marked")
    local linen, thread, bolt
    for _, m in ipairs(g.mats) do
        if m.id == 2589 then linen = m elseif m.id == 2320 then thread = m elseif m.id == 2996 then bolt = m end
    end
    eq(linen.need, 22, "linen for 11 bolts") eq(thread.need, 16, "thread for pants and vests")
    eq(bolt.need, 5, "bolts the first step makes are subtracted")
    eq(linen.farm, true, "cloth is farmable") eq(thread.farm, false, "vendor thread isn't")
    eq(g.buy, g.vendor + g.ah, "buy = vendor + AH")
    eq(g.farm, g.buy - g.farmSave, "farm total leaves out farmable materials")
    assert(g.vendor >= thread.cost, "thread counted as vendor")

    -- the target cuts the route; trainer ranks appear when the target passes them
    local g75 = ns.Leveling:Guide(197, 75)
    eq(g75.steps[#g75.steps].to, 75, "last step stops at the target")
    eq(g75.complete, false, "a recipe never scanned makes the total approximate")
    local g150 = ns.Leveling:Guide(197, 150)
    local trained
    for _, st in ipairs(g150.steps) do if st.train and st.rank == "Journeyman" then trained = st end end
    assert(trained and trained.level == 10, "Journeyman training listed with its level")
    eq(ns.Leveling:Guide(165, 300) ~= nil, true, "leatherworking has a route")
    ns.char.professions[186] = { name = "Mining", skill = 50, known = {} }
    eq(ns.Leveling:Guide(186, 300), nil, "gathering professions have no route")
    ns.char.professions[186] = nil

    -- the window: Level up shows the route and the totals
    ns.cdb.levelTarget = { [197] = 52 }
    local L = ns.Ledger
    L:Show()
    L.state.filter = "level" L.state.prof = 197 L.state.profChosen = true L.state.selected = nil L.state.offset = 0
    L:Refresh()
    local main = _G.ArtisanLedgerMain
    local row1 = L.rows and nil
    local first
    for _, r in ipairs(main.list) do if r.e then first = r break end end
    assert(first and first.e.step, "first row is a route step")
    assert(first.name:GetText():find("11x"), "row shows how many crafts")
    eq(main.lvl._shown, true, "level panel shown") eq(main.over._shown, false, "overview hidden")
    eq(main.lvl.boxes[1].v:GetText(), "27", "crafts total shown")
    -- Farm only for things you can farm: cloth yes, vendor thread no
    local farmFor = {}
    for _, r in ipairs(main.lvl.rows) do if r.e then farmFor[r.e.id] = r.farm._shown end end
    eq(farmFor[2589], true, "Farm button for cloth") eq(farmFor[2320], false, "no Farm button for vendor thread")
    eq(farmFor[2996], false, "no Farm button for a crafted material")
    eq(ns.Materials:IsFarmable(2589), true, "cloth is farmable") eq(ns.Materials:IsFarmable(2320), false, "thread isn't")
    -- an unlearned step shows where to learn it, and clicking opens its detail
    local second
    for _, r in ipairs(main.list) do if r.e and r.e.id == 8102 then second = r end end
    assert(second and second.sub:GetText():find("Learn:") and second.sub._shown, "unlearned step shows where to learn it on a second line")
    eq(first.sub._shown, false, "known steps stay on one line")
    second:GetScript("OnClick")(second, "LeftButton")
    eq(L.state.selected and L.state.selected.id, 8102, "click opens the recipe")
    eq(main.detail._shown, true, "detail shown")
    -- target buttons
    L.state.selected = nil
    main.lvl.targets[2]:GetScript("OnClick")()
    eq(ns.cdb.levelTarget[197], 150, "target saved per profession")
    -- add to shopping list adds only what you must buy (not farmable cloth)
    ns.char.shopping = { recipes = {}, items = {} }
    main.lvl.add:GetScript("OnClick")()
    eq(ns.char.shopping.items[2589], nil, "farmable cloth left for you to farm")
    assert((ns.char.shopping.items[2320] or 0) > 0, "vendor thread added")
    -- gathering profession message
    ns.char.professions[186] = { name = "Mining", skill = 50, known = {} }
    L.state.prof = 186 L:Refresh()
    assert(main.listEmpty:GetText():find("gathering"), "explains gathering professions")
    ns.char.professions[186] = nil
    -- nothing starts out white: buttons and text boxes are styled when they're made, boxes by the theme
    local origB, origE = ns.UI.StyleButton, ns.UI.StyleEdit
    local styledB, styledE
    ns.UI.StyleButton = function(self, b) styledB = b return origB(self, b) end
    ns.UI.StyleEdit = function(self, e) styledE = e return origE(self, e) end
    local nb = ns.UI.Button(UIParent, "x", 40, 20)
    eq(styledB, nb, "a new button is styled straight away, not on first hover")
    local ne = ns.UI.EditBox(UIParent, 100, 20, "hint")
    eq(styledE, ne, "a new text box is styled straight away")
    ns.UI.StyleButton, ns.UI.StyleEdit = origB, origE
    -- a look set after creation shows up as soon as the button is shown
    local gb = ns.UI.Button(UIParent, "ghost", 40, 20)
    local alpha
    gb.SetBackdropColor = function(_, r, g2, bl, a) alpha = a end
    gb.kind = "ghost"
    gb:Hide() gb:Show()
    assert(alpha and alpha < 0.3, "ghost look applied when shown")
    local tb = ns.UI:SetKind(ns.UI.Button(UIParent, "tab", 40, 20), "tab")
    tb.selected = true ns.UI:StyleButton(tb)
    eq(tb.underline._shown, true, "selected tab is underlined")
    tb.selected = false ns.UI:StyleButton(tb)
    eq(tb.underline._shown, false, "unselected tab isn't")
    local colored = {}
    for _, b in ipairs(main.lvl.boxes) do
        local orig = b.SetBackdropColor
        b.SetBackdropColor = function(self, r, g2, bl, a) colored[self] = { r, g2, bl } end
    end
    L:ApplyTheme()
    for i, b in ipairs(main.lvl.boxes) do
        assert(colored[b] and colored[b][1] < 0.5, "level box " .. i .. " themed dark")
    end
    -- the list's skill column fits "285-300" in Level up
    local setW
    first.cols[2].SetWidth = function(self, w) setW = w end
    L.state.prof = 197 L:Refresh()
    eq(setW, 68, "wider skill column in Level up")
    L.state.filter = "profit" L:Refresh()
    eq(setW, 56, "normal width elsewhere")
    L.state.filter = "profit" L.state.prof = nil
    ns.char.professions[197] = saved
    ns.cdb.levelTarget = nil
end

-- ===== 2.4.2: shift-click any item -> AH search (or chat link)
do
    local searched, started, linked, typing
    AuctionHouseFrame = newWidget("Frame")
    AuctionHouseFrame.SearchBar = { SearchBox = { SetText = function(_, t) searched = t end }, StartSearch = function() started = true end }
    ChatEdit_InsertLink = function(l) linked = l return true end
    ChatEdit_GetActiveWindow = function() return typing end
    local function reset() searched, started, linked = nil, nil, nil end
    local id = 2589
    local name = ns.ItemInfo(id)
    assert(name, "test item has a name")

    -- AH closed: link it in chat
    fire("AUCTION_HOUSE_CLOSED")
    reset() ns.UI:ItemShiftClick(id)
    assert(linked and linked:find("item:" .. id), "AH closed: links the item") eq(searched, nil, "no search")
    -- AH open: fills the search bar and searches
    fire("AUCTION_HOUSE_SHOW")
    reset() ns.UI:ItemShiftClick(id)
    eq(searched, name, "AH open: item name in the search bar") eq(started, true, "and it searches") eq(linked, nil, "not linked")
    -- typing in chat wins, like everywhere else in the game
    typing = {}
    reset() ns.UI:ItemShiftClick(id)
    assert(linked, "typing: link goes into the message") eq(searched, nil, "typing: no search")
    typing = nil

    -- every kind of item row routes through it
    _G.__mod = "CHATLINK"
    local L = ns.Ledger
    local main = _G.ArtisanLedgerMain
    -- recipe rows: the crafted item
    local rid = 8101
    ns.db.recipes[rid] = ns.db.recipes[rid] or { n = "Bolt of Linen Cloth", prof = 197, out = 2996, r = { { id = 2589, q = 2 } } }
    reset() L:Click({ id = rid, rec = ns.db.recipes[rid] }, "LeftButton")
    eq(searched, ns.ItemInfo(2996), "recipe row searches its crafted item")
    -- level-route step
    reset() L:Click({ step = true, st = {}, id = rid, rec = ns.db.recipes[rid] }, "LeftButton")
    eq(searched, ns.ItemInfo(2996), "route step searches its crafted item")
    -- shopping and level material rows
    local shopRow = main.over.shopRows[1]
    shopRow.e = { id = id, buy = 1 }
    reset() shopRow:GetScript("OnClick")(shopRow, "LeftButton")
    eq(searched, name, "shopping row searches")
    local lvRow = main.lvl.rows[1]
    lvRow.e = { id = id, buy = 3 }
    local before = ns.char.shopping and ns.char.shopping.items and ns.char.shopping.items[id]
    reset() lvRow:GetScript("OnClick")(lvRow, "LeftButton")
    eq(searched, name, "level material row searches")
    eq(ns.char.shopping.items[id], before, "shift-click doesn't also add it to the list")
    -- detail material row
    local dRow = main.detail.mats[1]
    dRow.e = { id = id }
    reset() dRow:GetScript("OnClick")(dRow, "LeftButton")
    eq(searched, name, "recipe material row searches")
    -- side panel rows
    ns.Side:Build()
    local side = _G.ArtisanLedgerSide
    local sideClicked
    local sr = side.best and side.best[1]
    if not sr then
        for _, k in ipairs({ "mats", "shop" }) do if side[k] then sr = side[k][1] break end end
    end
    sr.item = id
    reset() sr:GetScript("OnClick")(sr, "LeftButton")
    eq(searched, name, "side panel row searches")
    -- classic window row
    reset() ns.UI:RowClick({ kind = "mat", id = id, out = id }, "LeftButton")
    eq(searched, name, "classic window row searches")
    -- loot alert: searches and stays up
    ns.db.settings.lootAlerts = true
    ns.Disenchant:Toast(id, 1)
    local toast
    for _, c in ipairs(UIParent._children) do if c._kind == "Button" and c._shown and rawget(c, "itemID") == id then toast = c end end
    assert(toast, "loot alert shown") do
        reset() toast:GetScript("OnClick")(toast)
        eq(searched, name, "loot alert searches") eq(toast._shown, true, "and stays up")
        toast:Hide()
    end
    _G.__mod = nil
    fire("AUCTION_HOUSE_CLOSED")
    AuctionHouseFrame = nil
end

-- ===== 2.5: market (supply, patterns, sales, price moves, cooldowns)
do
    local M = ns.Market
    ns.db.recipes[8201] = { n = "Rugged Armor Kit", prof = 165, out = 15564, r = { { id = 8170, q = 4 } } }
    ns.db.recipes[8202] = { n = "Runic Leather Gauntlets", prof = 165, out = 15091, r = { { id = 8170, q = 8 } } }
    ns.Prices:MarkTrackedDirty()
    ns.db.supply = {}
    -- first scan: 40 kits listed
    M:OnScan({ [15564] = { { 500, 20 }, { 520, 20 } } }, {}, {})
    eq(M:Supply(15564).listed, 40, "listed quantity recorded")
    eq(M:Supply(15564).perDay, nil, "no sales speed after one scan")
    -- a day later: 30 listed -> about 10 sold a day
    now = now + 86400
    M:OnScan({ [15564] = { { 500, 30 } } }, {}, {})
    local s = M:Supply(15564)
    assert(s.perDay and s.perDay > 2 and s.perDay < 11, "sales per day from the drop")
    eq(s.level, "selling", "a few days of stock is selling")
    -- two scans an hour apart: what disappeared, not that times 24
    ns.db.recipes[8204] = { n = "Test Kit", prof = 165, out = 15565, r = { { id = 8170, q = 1 } } } ns.Prices:MarkTrackedDirty()
    ns.db.supply[15565] = { q = 300, a = 30, t = now - 3600, usual = 300 }
    M:OnScan({ [15565] = { { 500, 200 } } }, {}, {})
    eq(math.floor(M:Supply(15565).perDay + 0.5), 100, "an hour's drop isn't scaled up to a day")
    -- a flooded market sinks in Best to craft
    ns.db.supply[15091] = { q = 200, a = 50, t = now, rate = 2, rn = 3, usual = 50 }
    eq(M:Supply(15091).level, "flooded", "100 days of stock is flooded")
    eq(M:SellFactor(15091), 0.25, "flooded profit counts for less") eq(M:SellFactor(15564), 1, "selling counts in full")
    assert(M:SupplyText(15091):find("flooded"), "text says flooded")
    -- sold out: tracked item missing from the scan = none listed
    now = now + 86400
    M:OnScan({}, {}, {})
    eq(M:Supply(15564).listed, 0, "missing from the scan = none listed") eq(M:Supply(15564).level, "none", "nobody sells it")

    -- patterns: a recipe you don't know, on the AH
    ns.db.recipes[8203] = { n = "Wicked Leather Headband", prof = 165, out = 15095, r = { { id = 8170, q = 12 } } }
    M:OnScan({ [15758] = { { 90000, 1 }, { 120000, 1 } } }, { [15758] = "Pattern: Wicked Leather Headband" }, {})
    local pat = M:PatternFor(ns.db.recipes[8203])
    assert(pat and pat.price == 90000, "cheapest pattern listing found")
    assert(M:PatternText(ns.db.recipes[8203], 15000):find("pays back after 6 crafts"), "payback in crafts")
    eq(M.PatternName("Plans: Arcanite Reaper"), "Arcanite Reaper", "plans recognised")
    eq(M.PatternName("Linen Cloth"), nil, "ordinary items aren't patterns")

    -- price moves on things you craft with
    ns.db.prices.ah[8170] = { unit = 15000, t = now }
    M:OnScan({ [8170] = { { 15000, 10 } } }, {}, { [8170] = { unit = 9000, t = now - 3600 } })
    local moves = M:Moves()
    eq(#moves, 1, "one big move") eq(moves[1].id, 8170, "on the reagent")
    ns.db.prices.ah[8170] = { unit = 15100, t = now }
    M:OnScan({ [8170] = { { 15100, 10 } } }, {}, { [8170] = { unit = 15000, t = now - 3600 } })
    eq(#M:Moves(), 0, "small changes aren't moves")

    -- sales from mail: counted once, however often the mailbox refreshes
    ns.db.sales, ns.db.salesSeen = {}, {}
    local inbox = { { "seller", ns.ItemInfo(15564) or "Rugged Armor Kit", "Buyer", 5000, 0, 0, 250, 0, 0, 0, 5 } }
    GetInboxNumItems = function() return #inbox end
    GetInboxInvoiceInfo = function(i) return unpack(inbox[i]) end
    GetInboxHeaderInfo = function() return nil, nil, nil, nil, 0, 0, 29.5 end
    M:ReadMail() M:ReadMail()
    now = now + 600
    M:ReadMail()
    eq(ns.db.sales[15564] and ns.db.sales[15564].n, 5, "five sold, counted once")
    local real = M:RealProfit(15564)
    eq(real.each, 950, "net per unit after the AH cut")
    assert(real.costEach, "cost per unit known") eq(real.profitEach, real.each - real.costEach, "real profit")
    -- a second, different sale adds up
    inbox[2] = { "seller", inbox[1][2], "Other", 3000, 0, 0, 150, 0, 0, 0, 3 }
    M:ReadMail()
    eq(ns.db.sales[15564].n, 8, "second sale added")

    -- cooldowns
    C_TradeSkillUI.GetRecipeCooldown = function(id) if id == 8201 then return 7200 end return 0 end
    M:ScanCooldowns({ [8201] = true, [8202] = true })
    local cds = M:Cooldowns()
    assert(#cds >= 1 and cds[1].name == "Rugged Armor Kit", "cooldown recorded")
    eq(M:ReadyCount(), 0, "not ready yet")
    now = now + 7300
    eq(M:ReadyCount(), 1, "ready after the cooldown")
    C_TradeSkillUI.GetRecipeCooldown = nil
    ns.char.cooldowns = nil
end

-- ===== 2.6: craft next step, craft queue, mail to alts
do
    local craftedNow
    local oldCraft, oldOpen = C_TradeSkillUI.CraftRecipe, C_TradeSkillUI.OpenRecipe
    C_TradeSkillUI.CraftRecipe = function() error("the ledger must never craft itself") end
    C_TradeSkillUI.OpenRecipe = function(id) craftedNow = { id } end
    C_TradeSkillUI.IsTradeSkillReady = function() return true end
    ns.db.settings.confirmCraft = 0
    -- queue: recipes on the shopping list, next batch you can make in the open profession
    ns.db.recipes[8301] = { n = "Bolt of Linen Cloth", prof = 197, out = 2996, r = { { id = 2589, q = 2 } } }
    ns.db.recipes[8302] = { n = "Rugged Armor Kit", prof = 165, out = 15564, r = { { id = 8170, q = 4 } } }
    ns.char.shopping = { recipes = { [8301] = 10, [8302] = 3 }, items = {} }
    ns.Recipes.currentProfession = 197
    local rid, n = ns.Shopping:NextCraft()
    eq(rid, 8301, "next queued craft is in the open profession") eq(n, 4, "as many as you can make, up to the queue")
    eq(ns.Shopping:QueuedCrafts(), 13, "crafts queued")
    ns.Ledger:CraftNext()
    eq(craftedNow and craftedNow[1], 8301, "Craft next selects it in Blizzard's window")
    ns.Recipes.currentProfession = nil
    local none, why = ns.Shopping:NextCraft()
    eq(none, nil, "nothing to craft with no profession open") assert(why:find("Open"), "says to open the profession")
    -- the overview button appears with a queue
    local L, main = ns.Ledger, _G.ArtisanLedgerMain
    ns.Recipes.currentProfession = 197
    L.state.filter = "profit" L.state.selected = nil L:Refresh()
    eq(main.over.craftNext._shown, true, "Craft next button shown")
    assert(main.over.craftNext.label:GetText():find("Bolt of Linen"), "button names the next craft")
    ns.char.shopping = { recipes = {}, items = {} }
    L:Refresh()
    eq(main.over.craftNext._shown, false, "hidden with nothing queued")

    -- Level up: next step with a Craft button
    local saved = ns.char.professions[197]
    ns.db.recipes[8101] = { n = "Bolt of Linen Cloth", prof = 197, out = 2996, r = { { id = 2589, q = 2 } } }
    ns.char.professions[197] = { name = "Tailoring", skill = 30, max = 75, known = { [8101] = true }, unknown = {} }
    ns.cdb.levelTarget = { [197] = 52 }
    L.state.filter = "level" L.state.prof = 197 L:Refresh()
    local go = main.lvl.next.go
    eq(go.label:GetText(), "Craft 4 there", "next step: as many as you can make now")
    craftedNow = nil
    go:GetScript("OnClick")(go)
    eq(craftedNow and craftedNow[1], 8101, "selects the step's recipe in Blizzard's window")
    ns.Recipes.currentProfession = 165
    L:Refresh()
    eq(go.label:GetText(), "Open the profession", "says to open the profession") eq(go.disabled, true, "and is off")
    ns.char.professions[197] = saved
    ns.cdb.levelTarget = nil
    L.state.filter = "profit" L.state.prof = nil
    ns.Recipes.currentProfession = nil
    C_TradeSkillUI.CraftRecipe, C_TradeSkillUI.OpenRecipe = oldCraft, oldOpen

    -- mail: an alt needs Linen Cloth that you carry
    local alt = { name = "Rose Elaine", faction = ns.char.faction, shopping = { recipes = {}, items = { [2589] = 15 } }, bags = { items = {} }, bank = { items = {} } }
    ns.db.characters["Forever|Rose Elaine"] = alt
    local oldCount = C_Item.GetItemCount
    C_Item.GetItemCount = function(id) return id == 2589 and 30 or 0 end
    local wants = ns.MailHelp:Wants()
    eq(#wants, 1, "one thing to send") eq(wants[1].who, "Rose Elaine", "to the alt") eq(wants[1].missing, 15, "what they still need")
    -- fill the mail: picks the 20 stack (closest to 15), not 10 + 20
    local bagSlots = { [0] = { [1] = { itemID = 2589, stackCount = 10 }, [2] = { itemID = 2589, stackCount = 20 } } }
    local picked, attached = {}, {}
    C_Container.GetContainerNumSlots = function(b) return b == 0 and 2 or 0 end
    C_Container.GetContainerItemInfo = function(b, sl) return bagSlots[b] and bagSlots[b][sl] end
    C_Container.PickupContainerItem = function(b, sl) picked[#picked + 1] = bagSlots[b][sl].stackCount end
    ClickSendMailItemButton = function(i) attached[i] = true end
    GetSendMailItem = function(i) return attached[i] and "x" or nil end
    CursorHasItem = function() return false end
    local to
    SendMailFrame = newWidget("Frame") SendMailFrame:Show()
    SendMailNameEditBox = { GetText = function() return to or "" end, SetText = function(_, t) to = t end }
    SendMailSubjectEditBox = { GetText = function() return "" end, SetText = function() end }
    local sent = ns.MailHelp:Fill(wants[1])
    eq(to, "Rose Elaine", "recipient filled") eq(sent, 20, "sent the one stack that covers it")
    eq(#picked, 1, "one stack picked")
    -- the panel shows at the mailbox
    MailFrame = newWidget("Frame") MailFrame:Show() MailFrame.IsShown = function() return true end
    attached, to = {}, nil
    fire("MAIL_SHOW")
    eq(_G.ArtisanLedgerMailHelp._shown, true, "panel beside the mailbox")
    fire("MAIL_CLOSED")
    eq(_G.ArtisanLedgerMailHelp._shown, false, "hides with the mailbox")
    ns.db.characters["Forever|Rose Elaine"] = nil
    C_Item.GetItemCount = oldCount
    MailFrame, SendMailFrame = nil, nil
end

-- ===== 2.7.1: open the profession from the ledger (secure button), keep your place
do
    local L, main = ns.Ledger, _G.ArtisanLedgerMain
    local d = main.detail
    local attrs = {}
    d.openProf.SetAttribute = function(_, k, v) attrs[k] = v end
    d.openProf.prof = nil
    ns.db.recipes[8401] = { n = "Cured Rugged Hide", prof = 165, out = 15407, r = { { id = 8171, q = 1 } } }
    local savedLW = ns.char.professions[165]
    ns.char.professions[165] = { name = "Leatherworking", skill = 300, max = 300, known = { [8401] = true }, unknown = {} }
    ns.Recipes.currentProfession = nil
    L.state.filter = "profit" L.state.prof = nil
    L:Click({ id = 8401, rec = ns.db.recipes[8401], est = ns.Recipes:Estimate(8401) }, "LeftButton")
    L:Refresh()
    eq(d.openProf._shown, true, "profession closed: Open button shown")
    eq(attrs.spell, "Leatherworking", "it casts the profession") eq(d.openProf.label:GetText(), "Open Leatherworking", "and says so")
    eq(d.craft1._shown, false, "craft buttons step aside")
    -- in combat the secure button is left alone
    InCombatLockdown = function() return true end
    ns.Recipes.currentProfession = 165 L:Refresh()
    eq(d.openProf._shown, true, "no secure changes in combat")
    InCombatLockdown = function() return false end
    -- profession open: craft buttons back, same recipe still selected
    L:Refresh()
    eq(d.openProf._shown, false, "profession open: Open button gone") eq(d.craft1._shown, true, "Craft 1 back")
    ns.Recipes.currentProfession = nil
    -- the profession opening (replace mode) keeps your recipe and filter when the ledger was open
    L.state.filter = "profit"
    L:OpenCrafting(165)
    eq(L.state.selected and L.state.selected.id, 8401, "selected recipe kept")
    eq(L.state.filter, "profit", "filter kept when the ledger was already open")
    L:CloseCrafting()
    ns.char.professions[165] = savedLW
    L.state.selected = nil L.state.prof = nil L.state.filter = "profit"
end

-- ===== 2.7.3: Forever blocks addon crafting: select in Blizzard's window, you press Create
do
    local picked
    local oldCraft, oldOpen = C_TradeSkillUI.CraftRecipe, C_TradeSkillUI.OpenRecipe
    C_TradeSkillUI.CraftRecipe = function() error("the ledger must never craft itself") end
    C_TradeSkillUI.OpenRecipe = function(id) picked = id end
    local L, main = ns.Ledger, _G.ArtisanLedgerMain
    L:Show()
    local d = main.detail
    ns.db.recipes[8501] = { n = "Cured Rugged Hide", prof = 165, out = 15407, r = { { id = 8171, q = 1 } } }
    local savedLW = ns.char.professions[165]
    ns.char.professions[165] = { name = "Leatherworking", skill = 300, max = 300, known = { [8501] = true }, unknown = {} }
    ns.Recipes.currentProfession = 165
    L.state.filter = "profit" L.state.prof = nil
    L:Click({ id = 8501, rec = ns.db.recipes[8501], est = ns.Recipes:Estimate(8501) }, "LeftButton")
    L:Refresh()
    eq(d.craft1.label:GetText(), "Craft in Leatherworking", "one button, says where you'll craft")
    eq(d.craftAll._shown, false, "Create All lives in Blizzard's window")
    picked = nil
    d.craft1:GetScript("OnClick")(d.craft1)
    eq(picked, 8501, "it selects the recipe there")
    -- profession closed: the Open button remembers the recipe and it's selected once open
    ns.Recipes.currentProfession = nil
    L:Refresh()
    eq(d.openProf.recipeID, 8501, "Open button knows the recipe")
    d.openProf:GetScript("OnClick")(d.openProf, "LeftButton")
    eq(ns.UI.pendingRecipe, 8501, "clicking it queues the selection")
    picked = nil
    ns.Recipes.currentProfession = 165
    fire("TRADE_SKILL_SHOW")
    eq(picked, 8501, "selected once the profession opens")
    fire("TRADE_SKILL_CLOSE")
    -- the side panel has no craft buttons of its own (Blizzard's Create is right beside it)
    ns.Side:Build()
    ns.Side:SetRecipe(8501)
    eq(_G.ArtisanLedgerSide.craft1._shown, false, "no craft buttons in the side panel")
    C_TradeSkillUI.CraftRecipe, C_TradeSkillUI.OpenRecipe = oldCraft, oldOpen
    ns.char.professions[165] = savedLW
    ns.Recipes.currentProfession = nil
    L.state.selected = nil
end

-- ===== 2.8.1: what a recipe needs nearby
do
    local L, main = ns.Ledger, _G.ArtisanLedgerMain
    L:Show()
    local d = main.detail
    ns.db.recipes[8601] = { n = "Cured Rugged Hide", prof = 165, out = 15407, r = { { id = 8171, q = 1 } } }
    ns.db.recipes[8602] = { n = "Rugged Armor Kit", prof = 165, out = 15564, r = { { id = 8170, q = 4 } } }
    local savedLW = ns.char.professions[165]
    ns.char.professions[165] = { name = "Leatherworking", skill = 300, max = 300, known = { [8601] = true, [8602] = true }, unknown = {} }
    local near = false
    C_TradeSkillUI.GetRecipeRequirements = function(id)
        if id == 8601 then return { { name = "Tanning Rack", met = near, type = 0 } } end
        return {}
    end
    ns.Recipes.currentProfession = 165
    local txt, ok = ns.Recipes:RequirementsText(8601)
    assert(txt:find("Tanning Rack") and txt:find("not here"), "not near: red, says so") eq(ok, false, "not met")
    near = true
    txt, ok = ns.Recipes:RequirementsText(8601)
    assert(txt:find("66ff66Tanning Rack"), "near: green") eq(ok, true, "met")
    eq(ns.Recipes:RequirementsText(8602), nil, "nothing needed, nothing shown")
    -- on the recipe page, beside the craft button
    L:Click({ id = 8601, rec = ns.db.recipes[8601], est = ns.Recipes:Estimate(8601) }, "LeftButton")
    L:Refresh()
    assert(d.status:GetText():find("Tanning Rack"), "shown beside the craft button")
    -- profession closed: the name is remembered, shown without a verdict
    ns.Recipes.currentProfession = nil
    txt = ns.Recipes:RequirementsText(8601)
    assert(txt and txt:find("c8c8c8Tanning Rack") and not txt:find("not here"), "closed: remembered, grey")
    C_TradeSkillUI.GetRecipeRequirements = nil
    ns.char.professions[165] = savedLW
    L.state.selected = nil
end

-- ===== 2.9: Forever data refresh (Guardians of Hyjal, Barkskin Burrow, new materials)
do
    local R = ns.Rep
    local e = R:Lookup("Pattern: Grimstitch Pants")
    assert(e, "Grimstitch Pants pattern known")
    eq(e.fac, "guardians", "sold for Guardians of Hyjal") eq(e.st, 5, "legs at Friendly") eq(e.prof, "LW", "leatherworking")
    assert(e.costText:find("8 Malleable Essence"), "costs 8 essence")
    local g = R:Lookup("Pattern: Grimstitch Gloves")
    eq(g.st, 6, "other slots need more reputation") assert(g.costText:find("6 Malleable"), "and cost 6")
    eq(R:Lookup("Plans: Justice Legplates").prof, "BS", "plate is blacksmithing")
    local lotus = R:Lookup("Formula: Enchant Gloves - Lotus Claw")
    eq(lotus.fac, "barkskin", "Lotus Claw from Barkskin Burrow") eq(lotus.st, 6, "at Honored")
    eq(R:Lookup("Recipe: Alchemist's Stone").st, 8, "Alchemist's Stone at Exalted")
    local n = 0
    for _, en in ipairs(R.entries) do if en.fac == "guardians" then n = n + 1 end end
    eq(n, 72, "all 72 Artisan's Tier patterns")
    assert(ns.RepData.factions.guardians and ns.RepData.factions.barkskin, "both factions described")
    -- materials
    local function how(name) return ns.Materials:Info(nil, name).how end
    eq(how("Fel Leather"), "SKIN", "Fel Leather: skinning") eq(how("Marefoil"), "HERB", "Marefoil: herbalism")
    eq(how("Torbernite"), "MINE", "Torbernite: mining") eq(how("Malleable Essence of Nature"), "DE", "essence: disenchanting")
    eq(how("Black Dye"), "VENDOR", "Black Dye: vendor") eq(ns.Prices:IsVendorItem(2325) and true, true, "Black Dye is a vendor reagent")
end

-- ===== 2.9.1: game updates flag professions to re-read
do
    local build = "71346"
    GetBuildInfo = function() return "1.60.1", build, "Dec 9 2026", 16001 end
    local saved = ns.char.professions[165]
    ns.char.professions[165] = { name = "Leatherworking", skill = 300, known = { [8401] = true }, build = "71139" }
    local st = ns.Recipes:StaleProfessions()
    eq(st[1], "Leatherworking", "read on an older build: needs a refresh")
    ns.char.professions[165].build = build
    eq(#ns.Recipes:StaleProfessions(), 0, "current build: nothing to refresh")
    ns.char.professions[165].build = "71139"
    ns.Ledger:Show() ns.Ledger:Refresh()
    assert(_G.ArtisanLedgerMain.news.t:GetText():find("open Leatherworking"), "footer says what to open")
    ns.char.professions[165] = saved
    assert(ns.RepData.factions.trade.how:find("You're Hired"), "Trade Authority tip has the new quests")
end

-- ===== 2.2: auction scans shared with StealthCombatUI
do
    fire("AUCTION_HOUSE_CLOSED")
    GetRealmName = function() return "Forever" end
    local requests = 0
    local snapshot = { { 2589, 20, 400 }, { 2589, 5, 250 }, { 4306, 10, 3000 } } -- itemID, count, buyout
    C_AuctionHouse.ReplicateItems = function() requests = requests + 1 end
    C_AuctionHouse.GetNumReplicateItems = function() return #snapshot end
    C_AuctionHouse.GetReplicateItemInfo = function(i)
        local e = snapshot[i + 1]
        return "x", 1, e[2], 1, true, 1, "", 0, 0, e[3], 0, false, nil, nil, nil, 0, e[1]
    end
    AuctionHouseFrame = newWidget("Frame") AuctionHouseFrame:Show()
    AuctionHouseFrame.CommoditiesSellFrame = newWidget("Frame")
    AuctionHouseFrame.CommoditiesSellFrame.IsShown = function(self) return self._shown end
    AuctionHouseFrame.CommoditiesSellFrame._shown = false
    ns.db.lastFullScan = 0
    ns.db.prices.ah[4306] = nil
    ns.db.settings.autoScan = true -- the options walk-through above toggled it

    -- on its own: scans when the auction house opens and reads the snapshot
    StealthCombatUIDB = nil
    fire("AUCTION_HOUSE_SHOW")
    eq(requests, 1, "scans by itself when the AH opens")
    fire("REPLICATE_ITEM_LIST_UPDATE")
    eq(ns.db.prices.ah[4306] and ns.db.prices.ah[4306].unit, 300, "snapshot read")
    assert(ns.db.supply[2589] and ns.db.supply[2589].q == 25, "a full scan records how many are listed")
    fire("REPLICATE_ITEM_LIST_UPDATE")
    eq(ns.Prices:IsScanning(), false, "the repeat event doesn't read it twice")
    fire("AUCTION_HOUSE_CLOSED")

    -- never while the Sell tab is open
    now = now + 3600
    AuctionHouseFrame.CommoditiesSellFrame._shown = true
    fire("AUCTION_HOUSE_SHOW")
    eq(requests, 1, "no scan while selling")
    eq(select(2, ns.Prices:CanFullScan()), "Switch to the Browse tab first.", "says why")
    AuctionHouseFrame.CommoditiesSellFrame._shown = false
    fire("AUCTION_HOUSE_CLOSED")

    -- an older StealthCombatUI asked first: Artisan Ledger doesn't ask again, but reads that snapshot
    now = now + 3600
    StealthCombatUIDB = { auction = { autoScan = true, lastScan = now, prices = {} } }
    local before = requests
    fire("AUCTION_HOUSE_SHOW")
    eq(requests, before, "no second request inside the shared 15 minutes")
    snapshot[3][3] = 2000
    fire("REPLICATE_ITEM_LIST_UPDATE")
    eq(ns.db.prices.ah[4306].unit, 200, "reads the snapshot StealthCombatUI asked for")
    eq(ns.Prices:CanFullScan(), false, "its 15 minutes count for us too")
    fire("AUCTION_HOUSE_CLOSED")

    -- StealthCombatUI leaves scanning to Artisan Ledger: we scan and mark its cooldown
    now = now + 3600
    before = requests
    fire("AUCTION_HOUSE_SHOW")
    eq(requests, before + 1, "Artisan Ledger scans")
    eq(StealthCombatUIDB.auction.lastScan, now, "StealthCombatUI told the 15 minutes are used")
    fire("REPLICATE_ITEM_LIST_UPDATE")
    fire("AUCTION_HOUSE_CLOSED")
    eq(ArtisanLedgerAPI.LastFullScan(), now, "the API reports the scan")

    -- its prices fill gaps in ours
    StealthCombatUIDB.auction.prices["Forever-Horde"] = { [7777] = { m = 1234, d = math.floor(now / 86400), h = {} } }
    eq(ns.Prices:AH(7777), 1234, "uses StealthCombatUI's price when we have none")

    -- option off: no automatic scan
    now = now + 3600
    StealthCombatUIDB = nil
    ns.db.settings.autoScan = false
    before = requests
    fire("AUCTION_HOUSE_SHOW")
    eq(requests, before, "auto scan can be turned off")
    fire("AUCTION_HOUSE_CLOSED")
    ns.db.settings.autoScan = true
end

-- ===== 2.10.0: Artisan's Tier planner
do
    local L, main = ns.Ledger, _G.ArtisanLedgerMain
    table.insert(factions, { name = "Guardians of Hyjal", factionID = 2600, reaction = 6, currentStanding = 9500 })
    ns.db.factionIDs["Guardians of Hyjal"] = nil
    local bags = { [274030] = 4, [15407] = 2, [248825] = 30, [14341] = 8 }
    local oldCount = C_Item.GetItemCount
    C_Item.GetItemCount = function(id) return bags[id] or 0 end
    -- a legs pattern (8 essence, Friendly) and a gloves pattern (6 essence, Honored)
    ns.db.recipes[1292920] = { n = "Grovekeeper Trousers", prof = 165, out = 273884,
        r = { { id = 274030, q = 5 }, { id = 15407, q = 4 }, { id = 248825, q = 24 }, { id = 14341, q = 8 } } }
    ns.db.recipes[1292921] = { n = "Grovekeeper Grips", prof = 165, out = 273885,
        r = { { id = 274030, q = 3 }, { id = 15407, q = 2 }, { id = 248825, q = 18 }, { id = 14341, q = 8 } } }
    local savedLW = ns.char.professions[165]
    ns.char.professions[165] = { name = "Leatherworking", skill = 300, max = 300, known = { [1292921] = true }, unknown = { [1292920] = true } }
    local T = ns.Tier
    eq(T:Relevant(), true, "leatherworkers get the planner")
    local trousers = T:Plan(1292920)
    eq(trousers.patternEss, 8, "legs pattern costs 8 essence")
    eq(trousers.craftEss, 5, "and the craft takes 5")
    eq(trousers.essNeed, 13, "13 in all") eq(trousers.essHave, 4, "you have 4") eq(trousers.essShort, 9, "9 short")
    eq(trousers.repOK, true, "Honored covers Friendly")
    eq(trousers.ready, false, "not ready")
    local hides
    for _, m in ipairs(trousers.mats) do if m.id == 15407 then hides = m end end
    eq(hides.short, 2, "2 Cured Rugged Hide short")
    local grips = T:Plan(1292921)
    eq(grips.patternEss, 0, "a known pattern costs nothing more")
    eq(grips.essNeed, 3, "craft essence only") eq(grips.essShort, 0, "enough essence")
    eq(grips.ready, true, "grips ready to craft")
    eq(T:StatusText(grips):find("Craft", 1, true) ~= nil, true, "status says craft")
    local lines = table.concat(T:Lines(trousers), "\n")
    eq(lines:find("9 essence", 1, true) ~= nil, true, "says how much essence is missing")
    eq(lines:find("Rousing Seed Pod", 1, true) ~= nil, true, "explains the wear limit")
    local list = T:List(165)
    eq(list[1].id, 1292921, "ready piece first")
    L:Show()
    local tab
    for _, b in ipairs(main.filters) do if b.key == "tier" then tab = b end end
    eq(tab._shown ~= false, true, "Tier tab shows for a leatherworker")
    L.state.filter = "tier" L.state.prof = nil L.state.offset = 0
    L:Refresh()
    eq(main.hProfit.t:GetText(), "Essence", "essence column")
    L:Click({ id = 1292920, rec = ns.db.recipes[1292920], learn = true }, "LeftButton")
    L:Refresh()
    eq(main.detail.learnSec.label:GetText(), "Artisan's Tier plan", "plan heading")
    eq(main.detail.learnText:GetText():find("Malleable Essence of Nature: ", 1, true) ~= nil, true, "plan on the detail page")
    local saved = {}
    for _, pid in ipairs({ 164, 165, 197 }) do saved[pid] = ns.char.professions[pid] ns.char.professions[pid] = nil end
    L:Refresh()
    eq(tab._shown, false, "no Tier tab without LW/TL/BS")
    eq(L.state.filter, "profit", "falls back to Profitable")
    for pid, p in pairs(saved) do ns.char.professions[pid] = p end
    ns.char.professions[165] = savedLW
    C_Item.GetItemCount = oldCount
    L.state.selected = nil
end

-- ===== 2.11.0: estimate cache, farmed materials, gold a day
do
    local R = ns.Recipes
    R.noCache = nil
    ns.PricesChanged()
    ns.db.recipes[9951] = { n = "Cache Test", prof = 197, out = 9952, qmin = 1, r = { { id = 9953, q = 2 } } }
    ns.db.prices.vendor[9953] = { unit = 100, t = now }
    local a = R:Estimate(9951)
    eq(R:Estimate(9951), a, "second call is served from the cache")
    eq(a.cost, 200, "cost")
    -- a price recorded through the addon clears the cache
    ns.Prices:RecordAH(9952, 1000, 1)
    local b = R:Estimate(9951)
    eq(b ~= a, true, "price change clears the cache")
    -- a soulbound material with no price counts as farmed, so the profit still shows
    ns.db.recipes[9954] = { n = "Tier Thing", prof = 165, out = 9952, qmin = 1, r = { { id = 274030, q = 3 }, { id = 9953, q = 1 } } }
    ns.PricesChanged()
    local c = R:Estimate(9954)
    eq(c.cost, 100, "essence costs no gold")
    eq(c.parts[1].src, "farmed", "labelled farmed")
    eq(c.profit ~= nil, true, "profit shows")
    -- gold a day: profit x a quarter of daily sales (1 to 5 a day caps)
    ns.db.supply[9952] = { q = 40, a = 10, t = now, rate = 8, rn = 2 }
    local g, known = ns.Market:GoldPerDay(9952, 1000)
    eq(known, true, "known from sales") eq(g, 2000, "8 sell a day, a quarter is yours: 2 x 1000")
    ns.db.supply[9952] = nil
    g, known = ns.Market:GoldPerDay(9952, 1000)
    eq(known, false, "no sales data") eq(g, 1000, "one a day")
    eq(ns.Market:GoldPerDay(nil, 500), 500, "enchants count one a day")
    R.noCache = true
end

-- ===== 2.12.0: deals (under vendor price, cheap materials) and the Buy-next key
do
    local Shop, D = ns.Shopping, ns.Deals
    Shop:Clear()
    itemDB[9961] = { "Vendor Trash Gem", 500 }   -- vendors pay 5s
    itemDB[9962] = { "Deal Leather", 10 }
    itemDB[9963] = { "Plain Item", 10 }
    ns.db.recipes[9960] = { n = "Deal Kit", prof = 165, out = 9963, qmin = 1, r = { { id = 9962, q = 2 } } }
    ns.PricesChanged()
    ns.db.prices.history[9962] = { [math.floor(now / 86400) - 2] = 1000, [math.floor(now / 86400) - 1] = 1000 }
    ns.db.prices.history[9962][math.floor(now / 86400)] = 400
    local buckets = {
        [9961] = { { 300, 4 }, { 450, 2 }, { 900, 10 } },  -- 6 under 5s: +5s*6 - (12+9)s = 9s
        [9962] = { { 400, 20 }, { 1000, 50 } },            -- usual 10s, 20 at 4s: saves 120s
        [9963] = { { 900, 5 } },                           -- nothing special
    }
    ns.db.settings.dealVendorPct = 99 ns.db.settings.dealCheapPct = 70
    local found = D:Find(buckets, {})
    local by = {} for _, d in ipairs(found) do by[d.id] = d end
    eq(by[9962], nil, "cheap but not needed: not a deal")
    Shop:AddItem(9962, 20)
    found = D:Find(buckets, {})
    by = {} for _, d in ipairs(found) do by[d.id] = d end
    eq(by[9961].profit, true, "vendor flip is profit")
    eq(by[9962].profit, false, "cheap material is a saving")
    eq(by[9961] and by[9961].kind, "vendor", "under vendor price found")
    eq(by[9961].qty, 6, "only the ones under what vendors pay")
    eq(by[9961].gain, 500 * 6 - (300 * 4 + 450 * 2), "profit from vendoring them")
    eq(by[9962] and by[9962].kind, "cheap", "cheap material found")
    eq(by[9962].qty, 20, "the cheap ones only")
    eq(by[9962].limit, 700, "pays at most 70% of usual")
    eq(by[9963], nil, "normal prices aren't deals")
    eq(found[1].id, 9962, "most per press first")
    -- the scan announces them and they go in the shopper
    local printed = {}
    local oldPrint = ns.Print ns.Print = function(m) printed[#printed + 1] = m end
    fire("AUCTION_HOUSE_SHOW")
    ns.db.settings.deals = true ns.db.settings.dealVendorPct = 99 ns.db.settings.dealCheapPct = 70 -- (earlier tests click every option)
    D:OnScan(buckets, { [9961] = "Vendor Trash Gem", [9962] = "Deal Leather" }, {})
    eq(#printed, 1, "one chat line") eq(printed[1]:find("2 deals", 1, true) ~= nil, true, "says how many")
    D:OnScan(buckets, {}, {})
    eq(#printed, 1, "no repeat for the same deals")
    ns.Print = oldPrint
    local panel = _G.ArtisanLedgerShopper
    eq(panel._shown, true, "shopper shows the deals")
    -- Buy next: searches the first deal, buys only what's under the limit
    local searched, started, confirmed, cancelled
    C_AuctionHouse.SendSearchQuery = function(key) searched = key.itemID end
    C_AuctionHouse.StartCommoditiesPurchase = function(id, q) started = { id, q } end
    C_AuctionHouse.ConfirmCommoditiesPurchase = function(id, q) confirmed = { id, q } end
    C_AuctionHouse.CancelCommoditiesPurchase = function() cancelled = true end
    local live = { [9962] = { { unitPrice = 400, quantity = 12 }, { unitPrice = 900, quantity = 50 } } }
    C_AuctionHouse.GetNumCommoditySearchResults = function(id) return #(live[id] or {}) end
    C_AuctionHouse.GetCommoditySearchResultInfo = function(id, i) return live[id][i] end
    Shop.cur.id, Shop.cur.state = nil, "idle"
    ArtisanLedger_BuyNext()
    eq(searched, 9962, "key press searches the best deal")
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9962)
    assert(panel.counts._text:find("Deal"), "panel says it's a deal")
    ArtisanLedger_BuyNext()
    eq(started and started[2], 12, "only the 12 still under the limit (the 900s aren't a deal)")
    fire("COMMODITY_PRICE_UPDATED", 400, 4800)
    ArtisanLedger_BuyNext()
    eq(confirmed and confirmed[2], 12, "next press confirms")
    fire("COMMODITY_PURCHASE_SUCCEEDED")
    eq(D:Get(9962).qty, 8, "deal shrinks by what was bought")
    -- price jumped between search and quote: cancelled, never bought
    confirmed = nil
    Shop:Select(9962)
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9962)
    ArtisanLedger_BuyNext()
    fire("COMMODITY_PRICE_UPDATED", 950, 950 * 8)
    eq(cancelled, true, "over the limit: cancelled")
    eq(confirmed, nil, "and not bought")
    eq(D:Get(9962), nil, "that deal is dropped")
    fire("AUCTION_HOUSE_CLOSED")
    D:Set({})
end

-- ===== 2.12.1: one press per purchase, best gold-per-press first
do
    local Shop, D = ns.Shopping, ns.Deals
    Shop:Clear()
    ns.db.settings.deals = true ns.db.settings.dealVendorPct = 95
    Enum = Enum or {}
    Enum.ItemCommodityStatus = { Unknown = 0, Item = 1, Commodity = 2 }
    itemDB[9971] = { "Vendor Ring", 2000 }   -- vendors pay 20s; sold as separate listings
    itemDB[9972] = { "Vendor Ore", 100 }     -- vendors pay 1s; a material (one purchase)
    C_AuctionHouse.GetItemCommodityStatus = function(id) return id == 9971 and 1 or 2 end
    local buckets = {
        [9971] = { { 1000, 1 }, { 1200, 1 }, { 1500, 1 }, { 5000, 1 } }, -- 3 under 19s: +27s in 3 presses
        [9972] = { { 50, 200 } },                                         -- +100s in 1 press
    }
    local found = D:Find(buckets, {})
    eq(found[1].id, 9972, "most gold per press first")
    local ring
    for _, d in ipairs(found) do if d.id == 9971 then ring = d end end
    eq(ring.presses, 3, "one press per separate listing")
    eq(ring.limit, 1900, "the limit you set: 95% of what vendors pay")
    D:Set(found)
    -- the ring: every listing under the limit, one press each, no new search between them
    local bids, searched = {}, 0
    C_AuctionHouse.SendSearchQuery = function() searched = searched + 1 end
    C_AuctionHouse.PlaceBid = function(id, amount) bids[#bids + 1] = id end
    local results = {
        { auctionID = 1, buyoutAmount = 1000, quantity = 1 }, { auctionID = 2, buyoutAmount = 1200, quantity = 1 },
        { auctionID = 3, buyoutAmount = 1500, quantity = 1 }, { auctionID = 4, buyoutAmount = 5000, quantity = 1 },
    }
    C_AuctionHouse.GetNumItemSearchResults = function() return #results end
    C_AuctionHouse.GetItemSearchResultInfo = function(_, i) return results[i] end
    fire("AUCTION_HOUSE_SHOW")
    Shop:Select(9971)
    fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 9971 })
    local before = searched
    for i = 1, 3 do
        ArtisanLedger_BuyNext()
        fire("AUCTION_HOUSE_PURCHASE_COMPLETED")
        if i < 3 then eq(searched, before, "no new search between listings") end
    end
    eq(#bids, 3, "three presses, three listings")
    eq(bids[1] .. bids[2] .. bids[3], "123", "cheapest first, never the one over the limit")
    eq(searched, before + 1, "then straight on to the next deal")
    -- the ore: the price is asked as soon as results are in, so the one press buys
    local started, confirmed
    C_AuctionHouse.StartCommoditiesPurchase = function(id, q) started = { id, q } end
    C_AuctionHouse.ConfirmCommoditiesPurchase = function(id, q) confirmed = { id, q } end
    local live = { [9972] = { { unitPrice = 50, quantity = 200 } } }
    C_AuctionHouse.GetNumCommoditySearchResults = function(id) return #(live[id] or {}) end
    C_AuctionHouse.GetCommoditySearchResultInfo = function(id, i) return live[id][i] end
    local oldAfter = C_Timer.After
    C_Timer.After = function() end -- time stands still: the quote stays pending
    Shop:Select(9972)
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9972)
    eq(started and started[2], 200, "price asked without a press")
    fire("COMMODITY_PRICE_UPDATED", 50, 10000)
    ArtisanLedger_BuyNext()
    eq(confirmed and confirmed[2], 200, "one press buys them")
    C_Timer.After = oldAfter
    fire("AUCTION_HOUSE_CLOSED")
    D:Set({})
end

-- ===== 2.14.0: disenchanting crafts and gear on the AH
do
    local DE, D, L, main = ns.Disenchant, ns.Deals, ns.Ledger, _G.ArtisanLedgerMain
    -- a green level-30 cloak: 80% Soul Dust (2-5), 16% Lesser Mystic Essence (1-2), 4% Small Glowing Shard
    local function gear(id, name, q, ilvl, req, sell)
        itemDB[id] = { name, sell, info = { name, "|Hitem:" .. id .. "|h[" .. name .. "]|h", q, ilvl, req, "Armor", "Cloth", 1, "INVTYPE_CLOAK", 134400, sell, 4, 1, 0 } }
    end
    gear(9981, "Test Cloak", 2, 35, 30, 100)
    ns.db.prices.ah[11083] = { unit = 100, t = now, n = 9 }   -- Soul Dust 1s
    ns.db.prices.ah[11134] = { unit = 1000, t = now, n = 9 }  -- Lesser Mystic Essence 10s
    ns.db.prices.ah[10998] = { unit = 1, t = now }
    ns.db.prices.ah[11138] = { unit = 2000, t = now, n = 9 }  -- Small Glowing Shard 20s
    ns.db.settings.ahCut = 0
    local dist = DE:Distribution(9981)
    local total = 0 for _, d in ipairs(dist) do total = total + d[2] end
    eq(math.floor(total * 1000 + 0.5), 1000, "chances add up to 100%")
    -- armor: 76% dust (avg 3.5 x 1s = 266), 20% essence (1.5 x 10s = 300), 4% shard (20s = 80) => 6s 46c
    local odds, avg = DE:Odds(9981, 300)
    eq(avg, 646, "average disenchant value")
    -- beats 3s: dust 3, 4 or 5 (3/4 of 76%) + any essence (20%) + the shard (4%) = 81%
    eq(math.floor(odds * 100 + 0.5), 81, "odds of beating the cost")
    -- an enchanter on the account
    local ench = { name = "Enchanting", skill = 1, known = {}, unknown = {} }
    ns.char.professions[333] = ench
    eq(DE:BestEnchanter(), 1, "your enchanter")
    eq(DE:CanDisenchant(9981), true, "skill 1 disenchants anything on Forever")
    -- the DE tab: a craft that makes the cloak
    ns.db.recipes[9980] = { n = "Test Cloak", prof = 197, out = 9981, qmin = 1, r = { { id = 9953, q = 3 } } }
    ns.db.prices.vendor[9953] = { unit = 100, t = now }
    local savedTL = ns.char.professions[197]
    ns.char.professions[197] = { name = "Tailoring", skill = 200, max = 225, known = { [9980] = true }, unknown = {} }
    ns.PricesChanged()
    L:Show()
    L.state.filter = "de" L.state.prof = nil L.state.offset = 0 L.state.search = ""
    local data = L:ListData()
    local row for _, e in ipairs(data) do if e.id == 9980 then row = e end end
    eq(row and math.floor(row.odds * 100 + 0.5), 81, "DE tab: odds the craft disenchants for more than 3s")
    eq(row.deProfit, 346, "average profit 6s 46c - 3s")
    L:Refresh()
    eq(main.hMake.t:GetText(), "Odds", "odds column")
    -- gear on the AH that disenchants for more than it costs
    D:Set({})
    ns.db.settings.deals = true ns.db.settings.dealDEPct = 80
    local found = D:Find({ [9981] = { { 300, 1 }, { 450, 1 }, { 900, 1 } } }, {})
    local d = found[1]
    eq(d and d.kind, "de", "a disenchant deal")
    eq(d.qty, 1, "only the one with even odds or better (at 4s 50c the odds are 24%)")
    eq(d.profit, true, "real profit")
    eq(d.gain, 646 - 300, "average gain")
    eq(d.limit, 400, "limit: where the odds drop under 50%")
    eq(d.odds >= 0.5, true, "and better than even odds")
    local removed = {}
    for _, c in pairs(ns.db.characters) do
        for pid, pr in pairs(c.professions or {}) do if pr.name == "Enchanting" then removed[#removed + 1] = { c, pid, pr } c.professions[pid] = nil end end
    end
    found = D:Find({ [9981] = { { 300, 1 } } }, {})
    eq(#found, 0, "no enchanter, no disenchant deals")
    for _, r in ipairs(removed) do if r[1] ~= ns.char then r[1].professions[r[2]] = r[3] end end
    ns.char.professions[197] = savedTL
    ns.db.settings.ahCut = 0.05
    L.state.filter = "profit"
end

-- ===== 2.15.0: learning from your own disenchants
do
    local DE = ns.Disenchant
    ns.db.settings.ahCut = 0
    ns.db.deStats = nil
    ns.PricesChanged()
    local _, before = DE:Odds(9981, 0)
    eq(before, 646, "from the tables alone")
    -- you disenchant the cloak (it's locked in your bags while you cast) and get 1 Small Glowing Shard
    C_Container = C_Container or {}
    C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end
    C_Container.GetContainerItemInfo = function(bag, slot) return { itemID = 9981, isLocked = true } end
    GetNumLootItems = function() return 1 end
    GetLootSlotLink = function() return "|Hitem:11138::|h[Small Glowing Shard]|h" end
    GetLootSlotInfo = function() return 134400, "Small Glowing Shard", 1 end
    for _ = 1, 10 do
        fire("UNIT_SPELLCAST_START", "player", "cast", 13262)
        fire("LOOT_READY")
    end
    local st = DE:Learned(9981)
    eq(st and st.n, 10, "ten disenchants recorded for the group")
    eq(st.out["11138:1"], 10, "each gave one shard")
    -- loot from something else isn't counted
    fire("LOOT_READY")
    eq(DE:Learned(9981).n, 10, "only loot right after a disenchant counts")
    -- half tables (6s 46c), half yours (20s): 13s 23c
    local odds, avg, mine = DE:Odds(9981, 0)
    eq(mine, 10, "based on ten of yours")
    eq(avg, math.floor(646 / 2 + 2000 / 2), "your results pull the average")
    eq(DE:Value(9981), avg, "bag tooltips use it too")
    -- an interrupted cast forgets the item
    fire("UNIT_SPELLCAST_START", "player", "cast", 13262)
    fire("UNIT_SPELLCAST_INTERRUPTED", "player", "cast", 13262)
    fire("LOOT_READY")
    eq(DE:Learned(9981).n, 10, "interrupted: nothing recorded")
    ns.db.settings.ahCut = 0.05
end

-- ===== 2.16.0: price trends with graphs
do
    local T, P = ns.Trends, ns.Prices
    local day = P.Today()
    itemDB[9991] = { "Trend Silk", 10 }
    ns.db.recipes[9990] = { n = "Trend Robe", prof = 197, out = 9992, qmin = 1, r = { { id = 9991, q = 2 } } }
    ns.PricesChanged() P:MarkTrackedDirty()
    -- a month of history: 10s, then down to 7s today
    ns.db.prices.history[9991] = {}
    for d = 1, 29 do ns.db.prices.history[9991][day - d] = 1000 end
    ns.db.prices.history[9991][day] = 700
    ns.db.prices.ah[9991] = { unit = 700, t = now, n = 5 }
    -- scans record an hourly point and the listed quantity
    P:RecordPoint(9991, 700, 120)
    eq(#P:Hourly(9991), 1, "hourly point")
    eq(P:QtyHistory(9991)[day], 120, "listed quantity")
    P:RecordPoint(9991, 690, 80)
    eq(P:QtyHistory(9991)[day], 120, "most listed that day is kept")
    local s = T:Stats(9991)
    eq(s.now, 700, "now")
    eq(math.floor(s.avg30 + 0.5), 990, "30-day average")
    eq(s.signal, "buy", "30% under: a buy signal")
    eq(s.listed, 120, "listed today")
    -- window: list, graph, stats
    T:Open()
    local w = _G.ArtisanLedgerTrends
    eq(w._shown, true, "trends window opens")
    w.filters[2]._scripts.OnClick(w.filters[2]) -- All
    local found
    for _, r in ipairs(w.rows) do if r.id == 9991 then found = r end end
    eq(found ~= nil, true, "item listed")
    w.filters[2]._scripts.OnClick(w.filters[2]) -- All
    T:Open(9991)
    eq(w.name._text, "Trend Silk", "selected item shown")
    -- what you can make comes first
    ns.db.prices.history[9992] = { [day - 1] = 5000, [day] = 5000 }
    local knownBefore = ns.char.professions[197]
    ns.char.professions[197] = { name = "Tailoring", skill = 200, known = { [9990] = true }, unknown = {} }
    local items = T:Items()
    eq(items[1].id, 9992, "All: what you can make comes first")
    eq(items[1].mine ~= nil, true, "marked as yours")
    w.filters[1]._scripts.OnClick(w.filters[1]) -- You make
    items = T:Items()
    eq(#items, 1, "You make: only what you can make")
    w.filters[2]._scripts.OnClick(w.filters[2])
    ns.char.professions[197] = knownBefore
    local shownLines = 0
    for _, l in ipairs(w.graph.lines or {}) do if l._shown then shownLines = shownLines + 1 end end
    eq(shownLines, 29, "30 days of points: 29 line segments")
    eq(w.signal._text:find("under its 30-day average", 1, true) ~= nil, true, "buy signal text")
    -- 3-day view: the hourly points
    w.periods[1]._scripts.OnClick(w.periods[1])
    shownLines = 0
    for _, l in ipairs(w.graph.lines or {}) do if l._shown then shownLines = shownLines + 1 end end
    eq(shownLines, 1, "one hourly point: a single mark")
    -- buy/sell filter lists it
    w.filters[3]._scripts.OnClick(w.filters[3])
    found = nil
    for _, r in ipairs(w.rows) do if r.id == 9991 and r._shown then found = r end end
    eq(found and found.val._text:find("buy", 1, true) ~= nil, true, "buy/sell filter")
    -- hovering the graph shows a value
    w.graph._scripts.OnEnter(w.graph)
    w.graph._scripts.OnUpdate(w.graph)
    eq(w.graph.tip._text ~= "", true, "hover value")
    w:Hide()
end

-- ===== 2.17.0: Umbral Market prices from PriceSync
do
    local P = ns.Prices
    ns.db.prices.ah[9991] = { unit = 700, t = now - 7200, n = 5 }
    ArtisanLedgerWeb = { source = "Umbral Market", house = "US pvp alliance", ts = now - 600, fetched = now, mkt = { [9991] = 820, [9993] = 55 } }
    local v, stale, t, src = P:AH(9991)
    eq(v, 820, "Umbral's price is an hour+ newer than your scan: used")
    eq(src, "web", "marked as web")
    ns.db.prices.ah[9991] = { unit = 700, t = now - 60, n = 5 }
    v, _, _, src = P:AH(9991)
    eq(v, 700, "your fresh scan wins") eq(src, nil, "your own")
    v, _, _, src = P:AH(9993)
    eq(v, 55, "no scan of your own: Umbral's") eq(src, "web", "web")
    -- tooltip credits it
    local lines = {}
    local tt = { AddLine = function(_, t) lines[#lines + 1] = t end, AddDoubleLine = function(_, a) lines[#lines + 1] = a end }
    P:AddTooltip(tt, 9993)
    local all = table.concat(lines, "\n")
    eq(all:find("Umbral Market", 1, true) ~= nil, true, "credit in the tooltip")
    -- login import: once per snapshot, into the history the graphs use
    ns.db.webImported = nil
    P:MarkTrackedDirty()
    local n = P:ImportWeb()
    eq(n >= 1, true, "imported into history")
    eq(ns.db.prices.history[9991][math.floor((now - 600) / 86400)] <= 820, true, "day's low kept")
    eq(P:ImportWeb(), 0, "same snapshot isn't imported twice")
    ArtisanLedgerWeb = nil
end
realPrint("ALL WIDGET TESTS PASSED\n")
