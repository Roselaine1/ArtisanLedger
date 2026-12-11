-- The main window (2.0): your recipes on the left; on the right an overview (best to craft,
-- worth learning, shopping list) or, when you pick a recipe, everything about it. One click for
-- any answer. Rarely used views (crafts log, gold, bags, price history, reputation, leveling,
-- farming) live behind the More menu.
local _, ns = ...
local L = ns.Module("Ledger")

local W, H = 1100, 680
local MIN_W, MIN_H = 980, 600
local PAD = 16
local LIST_W = 440
local ROW = 30
local f

local state = { filter = "profit", prof = nil, search = "", selected = nil, offset = 0, qty = 1, sort = nil }
L.state = state

local FILTERS = {
    { key = "profit", label = "Profitable", tip = "Recipes you know that make money, most profit first" },
    { key = "known", label = "All known", tip = "Every recipe you know" },
    { key = "learn", label = "To learn", tip = "Recipes you don't know yet, with where to get them" },
    { key = "short", label = "Missing mats", w = 100, tip = "Recipes you know but can't make right now" },
    { key = "level", label = "Level up", w = 80, tip = "The cheapest route to a skill level: what to craft, how many, where to learn it, and what it costs" },
    { key = "tier", label = "Tier", w = 50, tip = "Artisan's Tier planner: your Guardians of Hyjal standing, the essence each piece costs, and what's still to farm or buy",
        show = function() return ns.Tier:Relevant() end },
    { key = "de", label = "DE", w = 44, tip = "Crafts to disenchant: the odds that disenchanting beats what the materials cost, and the average profit. Shows when one of your characters is an enchanter.",
        show = function() return ns.Disenchant:BestEnchanter() ~= nil end },
}
local FILTER_W = { profit = 84, known = 80, learn = 76 }

------------------------------------------------------------------------
-- Little builders (themed via the old UI's helpers)
------------------------------------------------------------------------
local function T() return ns.UI.theme or ns.Themes.list.Default end
local function text(parent, size, justify) return ns.UI.Text(parent, size, justify) end
local function button(parent, label, w, h) return ns.UI.Button(parent, label, w, h) end
local K = function(s) return "|cffffd100" .. s .. "|r" end

local function section(parent, label)
    local s = CreateFrame("Frame", nil, parent)
    s:SetHeight(28)
    s.bg = s:CreateTexture(nil, "BACKGROUND") s.bg:SetAllPoints()
    s.line = s:CreateTexture(nil, "ARTWORK") s.line:SetPoint("BOTTOMLEFT") s.line:SetPoint("BOTTOMRIGHT") s.line:SetHeight(1)
    s.label = text(s, 14) s.label:SetPoint("LEFT", 10, 0) s.label:SetText(label)
    s.right = text(s, 11, "RIGHT") s.right:SetPoint("RIGHT", -10, 0)
    L.sections = L.sections or {}
    L.sections[#L.sections + 1] = s
    return s
end

-- A row: icon, name (with optional second line) and up to four right-aligned columns
local function makeRow(parent, widths, h, twoLine)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(h or ROW)
    r.bg = r:CreateTexture(nil, "BACKGROUND") r.bg:SetAllPoints()
    r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 1) r.sel:SetAllPoints() r.sel:Hide()
    r.edge = r:CreateTexture(nil, "ARTWORK") r.edge:SetPoint("TOPLEFT") r.edge:SetPoint("BOTTOMLEFT") r.edge:SetWidth(3) r.edge:Hide()
    r.hl = r:CreateTexture(nil, "HIGHLIGHT") r.hl:SetAllPoints()
    local isz = (h or ROW) - 6
    r.icon = r:CreateTexture(nil, "ARTWORK") r.icon:SetSize(isz, isz) r.icon:SetPoint("LEFT", 5, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.border = r:CreateTexture(nil, "ARTWORK", nil, -1) r.border:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.border:SetPoint("TOPLEFT", r.icon, -1, 1) r.border:SetPoint("BOTTOMRIGHT", r.icon, 1, -1)
    r.cols = {}
    local right = -8
    for i = #widths, 1, -1 do
        local c = text(r, 13, "RIGHT")
        c:SetPoint("RIGHT", r, "RIGHT", right, twoLine and 0 or 0)
        c:SetWidth(widths[i])
        r.cols[i] = c
        right = right - widths[i] - 8
    end
    r.name = text(r, 13)
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, twoLine and 7 or 0)
    r.name:SetPoint("RIGHT", r, "RIGHT", right, twoLine and 7 or 0)
    if twoLine then
        r.sub = text(r, 10)
        r.sub:SetPoint("LEFT", r.icon, "RIGHT", 8, -8)
        r.sub:SetPoint("RIGHT", r, "RIGHT", right, -8)
    end
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    L.rows = L.rows or {}
    L.rows[#L.rows + 1] = r
    return r
end

-- A material row, laid out left to right with even gaps:
-- icon | name | have / need | price | [Farm] | where to get it (the rest, left-aligned)
local GAP = 14
local function matRow(parent, h)
    local r = makeRow(parent, { 64, 104, 52, 100 }, h)
    local c = r.cols
    r.name:ClearAllPoints() r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0) r.name:SetWidth(150) r.name:SetWordWrap(false)
    c[1]:ClearAllPoints() c[1]:SetPoint("LEFT", r.name, "RIGHT", GAP, 0)
    c[2]:ClearAllPoints() c[2]:SetPoint("LEFT", c[1], "RIGHT", GAP, 0)
    c[3]:ClearAllPoints() c[3]:SetPoint("LEFT", c[2], "RIGHT", GAP, 0)
    c[4]:ClearAllPoints() c[4]:SetPoint("LEFT", c[3], "RIGHT", GAP, 0) c[4]:SetPoint("RIGHT", r, "RIGHT", -8, 0)
    c[4]:SetJustifyH("LEFT") c[4]:SetWordWrap(false)
    r.farm = button(r, "Farm", 52, 20) r.farm:SetPoint("CENTER", c[3], "CENTER") r.farm.kind = "ghost"
    r.farm:SetScript("OnClick", function(self) local e = self:GetParent().e if e then ns.Farm:Start(e.id) end end)
    r.farm:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP") GameTooltip:AddLine("Start a farm run: route, spots and items per hour", 1, 1, 1, true) GameTooltip:Show()
    end)
    r.farm:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end
-- the name column grows with the window, so wide windows don't leave a gap in the middle
local function sizeMatRow(r, width)
    r.name:SetWidth(math.max(140, math.min(280, math.floor(width * 0.25))))
end

local function setIcon(r, itemID, fallback)
    local _, _, q, icon = nil, nil, nil, nil
    if itemID then _, _, q, icon = ns.ItemInfo(itemID) end
    -- the icon is known even before the item's details have loaded
    if not icon and itemID and C_Item and C_Item.GetItemIconByID then icon = C_Item.GetItemIconByID(itemID) end
    r.icon:SetTexture(icon or fallback or 134400)
    local qc = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if qc and q >= 2 then r.border:SetVertexColor(qc.r, qc.g, qc.b, 1) r.border:Show() else r.border:Hide() end
    return qc
end

local function qualityName(itemID, name)
    local _, _, q = ns.ItemInfo(itemID or 0)
    local qc = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    return (qc and qc.hex or "|cffffffff") .. (name or "?") .. "|r"
end

------------------------------------------------------------------------
-- Data
------------------------------------------------------------------------
local function own(fn, ...)
    local saved = ns.viewChar
    ns.viewChar = nil
    local a, b = fn(...)
    ns.viewChar = saved
    return a, b
end

local function canMake(rec) return ns.UI.CraftableWithBank(rec) or 0 end

local function matchesRecipe(rec)
    if state.search == "" then return true end
    if rec.n and rec.n:lower():find(state.search, 1, true) then return true end
    for _, r in ipairs(rec.r or {}) do
        local n = ns.ItemInfo(r.id)
        if n and n:lower():find(state.search, 1, true) then return true end
    end
    return false
end

-- Where a recipe is learned: a short word for lists, and the details for the detail pane
local function sourceShort(rec)
    local label, kind, detail = ns.Sources:For(rec)
    if kind == "rep" then return "Reputation", nil end
    if kind == "trainer" then
        return "Trainer", (detail.npc or "a trainer") .. (detail.zone and (", " .. detail.zone) or "")
            .. (detail.skill and ("  (skill " .. detail.skill .. ")") or "")
    end
    if kind == "game" then return label or "Other", (tostring(detail):gsub("|n", "  ")) end
    if kind == "data" then return label or "Other", detail[3] end
    return "Unknown", nil
end
L.SourceShort = sourceShort

-- The profession the level guide is for: the chosen one, else the first with a route
local function levelProf()
    if state.prof then return state.prof end
    for id in pairs(ns.char.professions) do
        if ns.Leveling:HasRoute(id) then return id end
    end
end
L.LevelProf = levelProf

local function levelTarget(profID)
    local t = ns.cdb.levelTarget and ns.cdb.levelTarget[profID]
    local p = ns.char.professions[profID]
    local skill = p and p.skill or 1
    if not t or t <= skill then
        -- default: the next trainer cap above your skill
        for _, v in ipairs(ns.Leveling.TARGETS) do if v > skill then t = v break end end
    end
    return t or 300
end
L.LevelTarget = levelTarget

function L:Guide()
    local prof = levelProf()
    if not prof then return nil end
    return ns.Leveling:Guide(prof, levelTarget(prof)), prof
end

function L:ListData()
    local out = {}
    if state.filter == "de" then
        local seen = {}
        for _, u in ipairs(own(ns.Recipes.Known, ns.Recipes, state.prof)) do
            local rec = u.rec
            if rec.out and not seen[rec.out] and matchesRecipe(rec) then
                seen[rec.out] = true
                local est = ns.Recipes:Estimate(u.id)
                if est and est.cost and ns.Disenchant:Outcomes(rec.out) then
                    local each = est.cost / math.max(1, est.qty or 1)
                    local odds, avg, mine = ns.Disenchant:Odds(rec.out, each)
                    if odds then
                        local can = ns.Disenchant:CanDisenchant(rec.out)
                        out[#out + 1] = { de = true, id = u.id, rec = rec, est = est, odds = odds, deAvg = avg, mine = mine,
                            deProfit = math.floor((avg - each) * math.max(1, est.qty or 1)), canDE = can, can = canMake(rec), profName = u.profName }
                    end
                end
            end
        end
        table.sort(out, function(a, b)
            if a.odds ~= b.odds then return a.odds > b.odds end
            return a.deProfit > b.deProfit
        end)
        return out
    elseif state.filter == "tier" then
        for _, plan in ipairs(ns.Tier:List(state.prof)) do
            if matchesRecipe(plan.rec) then
                out[#out + 1] = { tier = true, plan = plan, id = plan.id, rec = plan.rec, learn = not plan.known }
            end
        end
        return out
    elseif state.filter == "level" then
        local g = self:Guide()
        for _, st in ipairs(g and g.steps or {}) do
            if st.train then
                out[#out + 1] = { train = true, st = st, rec = { n = "Train " .. st.rank } }
            else
                out[#out + 1] = { step = true, st = st, id = st.id, rec = st.rec or { n = st.name }, learn = not st.known }
            end
        end
        return out
    elseif state.filter == "learn" then
        for _, u in ipairs(own(ns.Recipes.Unlearned, ns.Recipes, state.prof)) do
            if matchesRecipe(u.rec) then
                out[#out + 1] = { id = u.id, rec = u.rec, est = ns.Recipes:Estimate(u.id), learn = true, profName = u.profName }
            end
        end
    else
        local seen = {}
        for _, u in ipairs(own(ns.Recipes.Known, ns.Recipes, state.prof)) do
            local rec = u.rec
            if matchesRecipe(rec) and not (rec.out and seen[rec.out]) then
                if rec.out then seen[rec.out] = true end
                local est = ns.Recipes:Estimate(u.id) or {}
                local can = canMake(rec)
                local keep = state.filter == "known"
                    or (state.filter == "profit" and est.profit and est.profit > 0)
                    or (state.filter == "short" and rec.r and #rec.r > 0 and can == 0)
                if keep then out[#out + 1] = { id = u.id, rec = rec, est = est, can = can, profName = u.profName } end
            end
        end
    end
    local sort = state.sort
    table.sort(out, function(a, b)
        if sort == "make" then
            if (a.can or 0) ~= (b.can or 0) then return (a.can or 0) > (b.can or 0) end
        elseif sort == "name" then
            return (a.rec.n or "") < (b.rec.n or "")
        end
        local pa, pb = a.est and a.est.profit, b.est and b.est.profit
        if pa and pb and pa ~= pb then return pa > pb end
        if pa and not pb then return true end
        if pb and not pa then return false end
        return (a.rec.n or "") < (b.rec.n or "")
    end)
    return out
end

function L:BestNow(n)
    local list, seen = {}, {}
    for _, u in ipairs(own(ns.Recipes.Known, ns.Recipes, state.prof)) do
        local rec = u.rec
        local est = rec.out and ns.Recipes:Estimate(u.id)
        if est and est.profit and est.profit > 0 and not seen[rec.out] then
            seen[rec.out] = true
            local perDay, known = ns.Market:GoldPerDay(rec.out, est.profit)
            list[#list + 1] = { id = u.id, rec = rec, est = est, can = canMake(rec), score = perDay or 0, perDay = known and perDay or nil }
        end
    end
    -- what you can make right now first, then by the gold a day it can bring (what sells, not just margin)
    table.sort(list, function(a, b)
        local ra, rb = a.can > 0, b.can > 0
        if ra ~= rb then return ra end
        return a.score > b.score
    end)
    while #list > n do table.remove(list) end
    return list
end

function L:WorthLearning(n)
    local list = {}
    for _, u in ipairs(own(ns.Recipes.Unlearned, ns.Recipes, state.prof)) do
        local est = u.rec.out and ns.Recipes:Estimate(u.id)
        if est and est.profit and est.profit > 0 then
            local perDay, known = ns.Market:GoldPerDay(u.rec.out, est.profit)
            list[#list + 1] = { id = u.id, rec = u.rec, est = est, learn = true, score = perDay or 0, perDay = known and perDay or nil }
        end
    end
    table.sort(list, function(a, b) return a.score > b.score end)
    while #list > n do table.remove(list) end
    return list
end

------------------------------------------------------------------------
-- Window
------------------------------------------------------------------------
function L:Build()
    if f then return end
    f = CreateFrame("Frame", "ArtisanLedgerMain", UIParent)
    local pos = ns.cdb.main or {}
    f:SetSize(math.max(MIN_W, pos.w or W), math.max(MIN_H, pos.h or H))
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(MIN_W, MIN_H, 1600, 1100) end
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        local m = ns.cdb.main or {}
        m.p, m.rp, m.x, m.y = p, rp, x, y
        ns.cdb.main = m
    end)
    if pos.p then f:SetPoint(pos.p, UIParent, pos.rp, pos.x, pos.y) else f:SetPoint("CENTER") end
    tinsert(UISpecialFrames, "ArtisanLedgerMain")
    f:Hide()
    ns.Skin:Decorate(f, { shadeTop = -84, shadeBottom = 50, shadeInset = PAD - 6, corner = 48 })

    -- title band
    f.band = f:CreateTexture(nil, "BORDER") f.band:SetPoint("TOPLEFT", 4, -4) f.band:SetPoint("TOPRIGHT", -4, -4) f.band:SetHeight(42)
    f.band:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.title = f:CreateFontString(nil, "OVERLAY") f.title:SetPoint("LEFT", f, "TOPLEFT", 36, -25)
    f.skillBar = CreateFrame("StatusBar", nil, f)
    f.skillBar:SetSize(240, 16) f.skillBar:SetPoint("LEFT", f, "TOPLEFT", 300, -25)
    f.skillBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    f.skillBar:SetStatusBarColor(0.16, 0.47, 0.8)
    f.skillBar:SetMinMaxValues(0, 300)
    f.skillBar.bg = f.skillBar:CreateTexture(nil, "BACKGROUND") f.skillBar.bg:SetAllPoints() f.skillBar.bg:SetColorTexture(0, 0, 0, 0.7)
    f.skillBar.text = text(f.skillBar, 11, "CENTER") f.skillBar.text:SetPoint("CENTER")
    f.close = button(f, "X", 24, 24) f.close:SetPoint("TOPRIGHT", -32, -13) f.close.kind = "ghost"
    f.close:SetScript("OnClick", function() f:Hide() end)
    f.opts = button(f, "Options", 76, 24) f.opts:SetPoint("RIGHT", f.close, "LEFT", -6, 0) f.opts.kind = "ghost"
    f.opts:SetScript("OnClick", function() ns.Options:Toggle() end)
    f.more = button(f, "More...", 76, 24) f.more:SetPoint("RIGHT", f.opts, "LEFT", -6, 0) f.more.kind = "ghost"
    -- while the ledger is your crafting window: get Blizzard's window back for this visit
    f.trends = button(f, "Trends", 70, 24) f.trends:SetPoint("RIGHT", f.more, "LEFT", -6, 0) f.trends.kind = "ghost"
    f.trends:SetScript("OnClick", function()
        if ns.Trends then ns.Trends:Toggle()
        else ns.Print("Price trends is a new file in this update: restart WoW (exit and start it again) to load it. /reload only reloads files the game already knew about.") end
    end)
    f.blizz = button(f, "Blizzard window", 120, 24) f.blizz:SetPoint("RIGHT", f.trends, "LEFT", -6, 0) f.blizz.kind = "ghost"
    f.blizz:SetScript("OnClick", function() ns.Craft:UseBlizzard() end)
    f.blizz:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Use Blizzard's crafting window", 1, 1, 1)
        GameTooltip:AddLine("Just for this visit. To always use it, pick \"Open beside it\" in Options > Crafting.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.blizz:HookScript("OnLeave", function() GameTooltip:Hide() end)
    f.blizz:Hide()
    f:HookScript("OnHide", function()
        if L.crafting then
            L.crafting = false
            ns.Craft:OnLedgerHidden()
        end
    end)
    f.more:SetScript("OnClick", function(self) ns.UI:OpenMenu(self, L:MoreMenu()) end)
    f.more:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("More", 1, 1, 1)
        GameTooltip:AddLine("Crafts log, gold, bag values, price history, reputation recipes, leveling, farming.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.more:HookScript("OnLeave", function() GameTooltip:Hide() end)

    -- professions + search
    f.chips = {}
    f.search = ns.UI.EditBox(f, 260, 24, "Search recipes or materials...")
    f.search:SetPoint("TOPRIGHT", -PAD, -54)
    f.search:HookScript("OnTextChanged", function(self)
        state.search = (self:GetText() or ""):lower()
        state.offset = 0
        L:Refresh()
    end)

    -- left: filter chips, header, list
    f.filters = {}
    local fx = PAD
    for _, fl in ipairs(FILTERS) do
        local b = button(f, fl.label, 90, 26)
        b.kind = "tab"
        local w = math.max(60, math.floor((b.label:GetStringWidth() or 60) + 22))
        if w > 200 then w = fl.w or FILTER_W[fl.key] or 90 end -- (no real font metrics)
        b:SetWidth(w)
        b.naturalW = w
        b:SetPoint("TOPLEFT", fx, -90)
        fx = fx + w + 2
        b:SetScript("OnClick", function() state.filter = fl.key state.offset = 0 L:Refresh() end)
        b:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") GameTooltip:AddLine(fl.tip, 1, 1, 1, true) GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
        b.key = fl.key
        f.filters[#f.filters + 1] = b
    end
    f.listBox = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.listBox:SetPoint("TOPLEFT", PAD, -122)
    f.listBox:SetPoint("BOTTOMLEFT", PAD, 54)
    f.listBox:SetWidth(LIST_W)
    f.listBox:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f.lh = {}
    local function hdr(label, anchorRight, w, key)
        local b = CreateFrame("Button", nil, f.listBox)
        b:SetSize(w, 20)
        b.t = text(b, 11, anchorRight and "RIGHT" or "LEFT") b.t:SetAllPoints() b.t:SetText(label)
        b:SetScript("OnClick", function() state.sort = (state.sort == key) and nil or key L:Refresh() end)
        b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP") GameTooltip:AddLine("Click to sort by this", 1, 1, 1) GameTooltip:Show() end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.lh[#f.lh + 1] = b
        return b
    end
    f.hName = hdr("Recipe", false, 200, "name") f.hName:SetPoint("TOPLEFT", 10, -6)
    f.hMake = hdr("Make", true, 56, "make") f.hMake:SetPoint("TOPRIGHT", -16, -6)
    f.hProfit = hdr("Profit", true, 96, nil) f.hProfit:SetPoint("RIGHT", f.hMake, "LEFT", -8, 0)
    f.list = {}
    f.listBox:EnableMouseWheel(true)
    f.listBox:SetScript("OnMouseWheel", function(_, d)
        state.offset = math.max(0, math.min(state.offset - d * 3, math.max(0, (L.listCount or 0) - L.listRows)))
        L:Refresh(true)
    end)
    f.listEmpty = text(f.listBox, 12, "CENTER") f.listEmpty:SetPoint("CENTER") f.listEmpty:SetWidth(LIST_W - 40) f.listEmpty:SetWordWrap(true)
    f.scroll = f.listBox:CreateTexture(nil, "OVERLAY") f.scroll:SetWidth(4)

    -- right pane
    f.pane = CreateFrame("Frame", nil, f)
    f.pane:SetPoint("TOPLEFT", PAD + LIST_W + 16, -92)
    f.pane:SetPoint("BOTTOMRIGHT", -PAD, 54)
    self:WatchRequirements()
    self:BuildOverview()
    self:BuildLevel()
    self:BuildDetail()

    -- footer
    f.foot = text(f, 13) f.foot:SetPoint("BOTTOMLEFT", 36, 20)
    f.health = text(f, 12) f.health:SetPoint("LEFT", f.foot, "RIGHT", 30, 0)
    -- price moves and cooldowns: one quiet line, details on hover
    f.news = CreateFrame("Button", nil, f)
    f.news:SetSize(560, 20) f.news:SetPoint("LEFT", f.health, "RIGHT", 30, 0)
    f.news.t = text(f.news, 12) f.news.t:SetPoint("LEFT") f.news.t:SetPoint("RIGHT") f.news.t:SetWordWrap(false)
    f.news:SetScript("OnEnter", function(self) L:NewsTooltip(self) end)
    f.news:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.hint = text(f, 11, "RIGHT") f.hint:SetPoint("BOTTOMRIGHT", -40, 20)
    f.hint:SetText("") -- the click hints are in each row's tooltip

    -- resize grip
    f.grip = CreateFrame("Button", nil, f)
    f.grip:SetSize(16, 16) f.grip:SetPoint("BOTTOMRIGHT", -5, 5)
    f.grip:SetFrameLevel(f:GetFrameLevel() + 20)
    f.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    f.grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    f.grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    f.grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        local m = ns.cdb.main or {}
        m.w, m.h = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
        local p, _, rp, x, y = f:GetPoint()
        m.p, m.rp, m.x, m.y = p, rp, x, y
        ns.cdb.main = m
    end)
    f:HookScript("OnSizeChanged", function() L:Layout() L:Refresh() end)
    f:HookScript("OnShow", function() L:Refresh() end)
    self:Layout()
    self:ApplyTheme()
end

-- rows for the left list, as many as fit
function L:Layout()
    if not f then return end
    local h = f:GetHeight() - 122 - 54 - 30
    local n = math.max(6, math.floor(h / ROW))
    for i = 1, n do
        local r = f.list[i]
        if not r then
            r = makeRow(f.listBox, { 96, 56 })
            r.sub = text(r, 10) r.sub:SetWordWrap(false) r.sub:Hide()
            r:SetScript("OnClick", function(self, mouse) L:Click(self.e, mouse) end)
            r:SetScript("OnEnter", function(self) L:Tooltip(self, self.e) end)
            f.list[i] = r
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", f.listBox, "TOPLEFT", 1, -28 - (i - 1) * ROW)
        r:SetPoint("RIGHT", f.listBox, "RIGHT", -10, 0)
    end
    for i = n + 1, #f.list do f.list[i]:Hide() end
    self.listRows = n
    self:LayoutOverview()
    self:LayoutLevel()
end

------------------------------------------------------------------------
-- Overview: best to craft | worth learning, shopping list underneath
------------------------------------------------------------------------
function L:BuildOverview()
    local o = CreateFrame("Frame", nil, f.pane)
    o:SetAllPoints()
    f.over = o
    o.best = section(o, "Best to craft now")
    o.best.right:SetText("profit        you can make")
    o.learn = section(o, "Worth learning")
    o.learn.right:SetText("profit if learned")
    o.shop = section(o, "Shopping list")
    o.shopClear = button(o.shop, "Clear", 56, 20) o.shopClear:SetPoint("RIGHT", -8, 0) o.shopClear.kind = "ghost"
    o.shopClear:SetScript("OnClick", function() ns.Options:Confirm("Clear the shopping list?", function() ns.Shopping:Clear() end) end)
    o.craftNext = button(o.shop, "Craft next", 170, 20) o.craftNext:SetPoint("RIGHT", o.shopClear, "LEFT", -8, 0)
    o.craftNext:SetScript("OnClick", function() L:CraftNext() end)
    o.craftNext:HookScript("OnEnter", function(self)
        local rid, n, rec = ns.Shopping:NextCraft()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Your queue", 1, 0.82, 0)
        GameTooltip:AddLine("Recipes on the shopping list are your queue: each click selects the next one you can make in Blizzard's window, ready for Create.", 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        if rid then GameTooltip:AddLine("Next: " .. n .. "x " .. (rec.n or "?"), 0.4, 1, 0.4)
        else GameTooltip:AddLine(select(2, ns.Shopping:NextCraft()), 1, 0.6, 0.2, true) end
        GameTooltip:Show()
    end)
    o.craftNext:HookScript("OnLeave", function() GameTooltip:Hide() end)
    o.shop.right:ClearAllPoints() o.shop.right:SetPoint("RIGHT", o.craftNext, "LEFT", -10, 0)
    o.bestRows, o.learnRows, o.shopRows = {}, {}, {}
    for i = 1, 6 do
        local r = makeRow(o, { 86, 44 })
        r:SetScript("OnClick", function(self, m) L:Click(self.e, m) end)
        r:SetScript("OnEnter", function(self) L:Tooltip(self, self.e) end)
        o.bestRows[i] = r
        local l = makeRow(o, { 86 }, 36, true)
        l:SetScript("OnClick", function(self, m) L:Click(self.e, m) end)
        l:SetScript("OnEnter", function(self) L:Tooltip(self, self.e) end)
        o.learnRows[i] = l
    end
    for i = 1, 7 do
        local r = matRow(o)
        r:SetScript("OnEnter", function(self) L:ShopTooltip(self, self.e) end)
        r:SetScript("OnClick", function(self, m)
            local e = self.e
            if not e then return end
            if m == "RightButton" then ns.Options:EditPriceFor({ out = e.id }) return end
            if IsModifiedClick("CHATLINK") then ns.UI:ItemShiftClick(e.id) return end
        end)
        o.shopRows[i] = r
    end
    o.shopEmpty = text(o, 12) o.shopEmpty:SetWordWrap(true)
end

function L:LayoutOverview()
    local o = f.over
    local pw = f.pane:GetWidth()
    if not pw or pw <= 0 then pw = f:GetWidth() - PAD * 2 - LIST_W - 16 end
    local colW = (pw - 12) / 2
    o.best:ClearAllPoints() o.best:SetPoint("TOPLEFT", 0, 0) o.best:SetWidth(colW)
    o.learn:ClearAllPoints() o.learn:SetPoint("TOPLEFT", colW + 12, 0) o.learn:SetWidth(colW)
    for i, r in ipairs(o.bestRows) do
        r:ClearAllPoints() r:SetPoint("TOPLEFT", o.best, "BOTTOMLEFT", 0, -2 - (i - 1) * ROW) r:SetWidth(colW)
    end
    for i, r in ipairs(o.learnRows) do
        r:ClearAllPoints() r:SetPoint("TOPLEFT", o.learn, "BOTTOMLEFT", 0, -2 - (i - 1) * 36) r:SetWidth(colW)
    end
    local shopTop = -(28 + 2 + 6 * 36 + 14)
    o.shop:ClearAllPoints() o.shop:SetPoint("TOPLEFT", 0, shopTop) o.shop:SetWidth(pw)
    for i, r in ipairs(o.shopRows) do
        r:ClearAllPoints() r:SetPoint("TOPLEFT", o.shop, "BOTTOMLEFT", 0, -2 - (i - 1) * ROW) r:SetWidth(pw)
        sizeMatRow(r, pw)
    end
    o.shopEmpty:ClearAllPoints() o.shopEmpty:SetPoint("TOPLEFT", o.shop, "BOTTOMLEFT", 10, -12) o.shopEmpty:SetWidth(pw - 20)
end

local function money(v) return ns.Money(v, false, true) end

function L:FillOverview()
    local o = f.over
    local best = self:BestNow(#o.bestRows)
    for i, r in ipairs(o.bestRows) do
        local e = best[i]
        r.e = e
        if e then
            setIcon(r, e.rec.out, e.rec.icon)
            r.name:SetText(qualityName(e.rec.out, e.rec.n) .. (e.perDay and (" |cff9a9a9a~" .. ns.Money(e.perDay, true, true) .. "/day|r") or ""))
            r.cols[1]:SetText(ns.Profit(e.est.profit, true))
            r.cols[2]:SetText(e.can > 0 and ns.Good("x" .. e.can) or "|cff6f6f6f-|r")
            r:Show()
        else r:Hide() end
    end
    o.best.right:SetText(#best == 0 and "|cff9a9a9ascan the AH to see what pays|r" or "profit        you can make")
    local learn = self:WorthLearning(#o.learnRows)
    for i, r in ipairs(o.learnRows) do
        local e = learn[i]
        r.e = e
        if e then
            setIcon(r, e.rec.out, e.rec.icon)
            r.name:SetText(e.rec.n)
            local short, where = sourceShort(e.rec)
            local col = short == "Reputation" and "|cff80c8ff" or short == "Trainer" and "|cffe8e0c0" or short == "Vendor" and "|cff80c8ff" or "|cffff9933"
            local alts = ns.Alts:KnownBy(e.id, true)
            local pat = ns.Market:PatternText(e.rec, e.est.profit)
            if #alts > 0 then r.sub:SetText(ns.Alts:Names(alts, 2) .. " |cff9a9a9aknows it already|r")
            elseif pat then r.sub:SetText(ns.Good(pat))
            else r.sub:SetText(col .. short .. (where and (": " .. where) or "") .. "|r") end
            r.cols[1]:SetText(ns.Profit(e.est.profit, true))
            r:Show()
        else r:Hide() end
    end
    o.learn.right:SetText(#learn == 0 and "|cff9a9a9anothing profitable left to learn|r" or "profit if learned")

    -- shopping list (and the craft queue on it)
    local queued = ns.Shopping:QueuedCrafts()
    o.craftNext:SetShown(queued > 0)
    if queued > 0 then
        local rid, n, rec = ns.Shopping:NextCraft()
        o.craftNext.label:SetText(rid and ("Next: " .. n .. "x " .. (rec.n or "?")) or "Craft next")
        o.craftNext.disabled = not rid or nil
        ns.UI:StyleButton(o.craftNext)
    end
    local list, total, toBuy = ns.Shopping:Needs()
    o.shop.right:SetText(#list == 0 and "" or (toBuy > 0 and (toBuy .. " to buy, about " .. ns.Money(total, false, true)) or ns.Good("you have everything")))
    for i, r in ipairs(o.shopRows) do
        local e = list[i]
        r.e = e
        if e then
            setIcon(r, e.id)
            r.name:SetText(e.name)
            local enough = e.buy == 0
            r.cols[1]:SetText((enough and ns.GoodHex() or "|cffff9933") .. e.have .. "|r |cff9a9a9a/ " .. e.need .. "|r")
            if not enough and (e.alts or 0) > 0 then r.name:SetText(e.name .. "  |cff80c8ff(alts have " .. e.alts .. ")|r") end
            r.cols[2]:SetText(enough and ns.Good("done") or money(e.cost))
            local info = ns.Materials:Info(e.id, e.name)
            local where = info.where and ((ns.UI.HOW_COLOR and ns.UI.HOW_COLOR[info.how] or "") .. info.label .. "|r |cff9a9a9a" .. info.where .. "|r") or "|cff6f6f6f-|r"
            r.cols[4]:SetText(where)
            r.farm:SetShown(not enough and ns.Materials:IsFarmable(e.id, info))
            r:Show()
        else r:Hide() end
    end
    if #list == 0 then
        o.shopEmpty:SetText("|cff9a9a9aEmpty. Open a recipe and press " .. K("Add to shopping list") ..
            ". I'll count what you already have (bags and bank), and at the auction house a shopper opens beside it that searches each item and buys exactly what you're missing.|r")
        o.shopEmpty:Show()
    else
        o.shopEmpty:SetText(#list > #o.shopRows and ("|cff9a9a9a+" .. (#list - #o.shopRows) .. " more on the list|r") or "")
        o.shopEmpty:ClearAllPoints()
        o.shopEmpty:SetPoint("TOPLEFT", o.shopRows[#o.shopRows], "BOTTOMLEFT", 10, -4)
        o.shopEmpty:Show()
    end
end

------------------------------------------------------------------------
-- Level panel: target, totals, materials (buy or farm)
------------------------------------------------------------------------
function L:BuildLevel()
    local v = CreateFrame("Frame", nil, f.pane)
    v:SetAllPoints()
    v:Hide()
    f.lvl = v
    v.head = section(v, "Level up")
    v.targets = {}
    for i, t in ipairs(ns.Leveling.TARGETS) do
        local b = button(v.head, "to " .. t, 62, 20)
        b.kind = "ghost"
        b:SetPoint("RIGHT", v.head, "RIGHT", -8 - (#ns.Leveling.TARGETS - i) * 66, 0)
        b:SetScript("OnClick", function()
            local prof = levelProf()
            if not prof then return end
            ns.cdb.levelTarget = ns.cdb.levelTarget or {}
            ns.cdb.levelTarget[prof] = t
            L:Refresh()
        end)
        b.t = t
        v.targets[i] = b
    end
    -- three numbers: crafts, buy it all, farm what you can
    v.boxes = {}
    for i, label in ipairs({ "Crafts", "Buy it all", "Farm what you can" }) do
        local b = CreateFrame("Frame", nil, v, "BackdropTemplate")
        b:SetHeight(58)
        b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        b.k = text(b, 11) b.k:SetPoint("TOPLEFT", 10, -8) b.k:SetText(label)
        b.v = text(b, 18) b.v:SetPoint("TOPLEFT", 10, -24)
        b.s = text(b, 10) b.s:SetPoint("BOTTOMLEFT", 10, 6) b.s:SetPoint("RIGHT", -6, 0) b.s:SetWordWrap(false)
        v.boxes[i] = b
    end
    -- the next step, one click
    v.next = CreateFrame("Frame", nil, v)
    v.next:SetHeight(34)
    v.next.t = text(v.next, 13) v.next.t:SetPoint("LEFT", 10, 0) v.next.t:SetPoint("RIGHT", -170, 0) v.next.t:SetWordWrap(false)
    v.next.go = button(v.next, "Craft", 160, 28) v.next.go:SetPoint("RIGHT", 0, 0)
    v.next.open = ns.UI.OpenProfessionButton(v.next, 160, 28) v.next.open:SetPoint("RIGHT", 0, 0)
    v.next.go:SetScript("OnClick", function(self)
        local st = self.step
        if not (st and st.id) or self.disabled then return end
        ns.UI:Craft({ id = st.id, rec = st.rec or ns.db.recipes[st.id] }, self.count)
    end)
    v.mats = section(v, "Materials")
    v.add = button(v.mats, "Add to shopping list", 150, 20) v.add:SetPoint("RIGHT", -8, 0) v.add.kind = "ghost"
    v.add:SetScript("OnClick", function()
        local g = L:Guide()
        if not g then return end
        local n = 0
        for _, m in ipairs(g.mats) do
            if m.buy > 0 and not m.farm then ns.Shopping:AddItem(m.id, m.buy) n = n + 1 end
        end
        ns.Print(n > 0 and ("Added " .. n .. " materials to buy for " .. g.name .. " to your shopping list. Farmable ones are left for you to farm.")
            or "Nothing to buy: you have it, or it's all farmable.")
        L:Refresh()
    end)
    v.add:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Adds what you need to buy (vendor and AH items).", 1, 1, 1, true)
        GameTooltip:AddLine("Farmable materials are left off: farm them, or add one by clicking it.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    v.add:HookScript("OnLeave", function() GameTooltip:Hide() end)
    v.mats.right:ClearAllPoints() v.mats.right:SetPoint("RIGHT", v.add, "LEFT", -10, 0)
    v.rows = {}
    for i = 1, 10 do
        local r = matRow(v)
        r:SetScript("OnEnter", function(self) L:LevelMatTooltip(self, self.e) end)
        r:SetScript("OnClick", function(self, m)
            local e = self.e
            if not e then return end
            if m == "RightButton" then ns.Options:EditPriceFor({ out = e.id }) return end
            if IsModifiedClick("CHATLINK") then ns.UI:ItemShiftClick(e.id) return end
            if e.buy > 0 then ns.Shopping:AddItem(e.id, e.buy) ns.Print("Added " .. e.buy .. " " .. (ns.ItemInfo(e.id) or "") .. " to your shopping list.") L:Refresh() end
        end)
        v.rows[i] = r
    end
    v.more = text(v, 11)
end

function L:LayoutLevel()
    local v = f.lvl
    local pw = f.pane:GetWidth()
    if not pw or pw <= 0 then pw = f:GetWidth() - PAD * 2 - LIST_W - 16 end
    v.head:ClearAllPoints() v.head:SetPoint("TOPLEFT", 0, 0) v.head:SetWidth(pw)
    local bw = (pw - 16) / 3
    for i, b in ipairs(v.boxes) do
        b:ClearAllPoints() b:SetPoint("TOPLEFT", v.head, "BOTTOMLEFT", (i - 1) * (bw + 8), -10) b:SetWidth(bw)
    end
    v.next:ClearAllPoints() v.next:SetPoint("TOPLEFT", v.head, "BOTTOMLEFT", 0, -76) v.next:SetWidth(pw)
    v.mats:ClearAllPoints() v.mats:SetPoint("TOPLEFT", v.head, "BOTTOMLEFT", 0, -116) v.mats:SetWidth(pw)
    local avail = (f.pane:GetHeight() or 0) - 28 - 116 - 28 - 20
    local fit = avail > 0 and math.floor(avail / ROW) or #v.rows
    for i, r in ipairs(v.rows) do
        r:ClearAllPoints() r:SetPoint("TOPLEFT", v.mats, "BOTTOMLEFT", 0, -2 - (i - 1) * ROW) r:SetWidth(pw)
        sizeMatRow(r, pw)
        r.fits = i <= fit
    end
end

function L:FillLevel()
    local v = f.lvl
    local g, prof = self:Guide()
    local p = prof and ns.char.professions[prof]
    for _, b in ipairs(v.targets) do
        b.selected = g and g.target == b.t
        b:SetShown(g ~= nil and b.t > g.skill)
        ns.UI:StyleButton(b)
    end
    if not g then
        v.head.label:SetText(p and ("Level up " .. (p.name or "")) or "Level up")
        v.next:Hide()
        for _, b in ipairs(v.boxes) do b:Hide() end
        v.mats:Hide()
        for _, r in ipairs(v.rows) do r:Hide() end
        v.more:ClearAllPoints() v.more:SetPoint("TOPLEFT", v.head, "BOTTOMLEFT", 10, -14) v.more:SetWidth(f.pane:GetWidth() - 20)
        v.more:SetWordWrap(true)
        v.more:SetText("|cff9a9a9a" .. (p and ((p.name or "This profession") .. " has no crafting route: gathering professions level by gathering.") or "Pick a profession above to see its route.") .. "|r")
        v.more:Show()
        return
    end
    v.head.label:SetText(("Level %s  %s|cff9a9a9a ->|r %s"):format(g.name, ns.Good(g.skill), K(g.target)))
    for _, b in ipairs(v.boxes) do b:Show() end
    local q = g.complete and "" or "|cffff9933~|r"
    v.boxes[1].v:SetText(tostring(g.crafts))
    local trains = 0
    for _, st in ipairs(g.steps) do if st.train then trains = trains + 1 end end
    local nrec = #g.steps - trains
    v.boxes[1].s:SetText("|cff9a9a9a" .. nrec .. (nrec == 1 and " recipe" or " recipes") .. (trains > 0 and (", train " .. trains .. "x") or "") .. "|r")
    v.boxes[2].v:SetText(q .. ns.Money(g.buy, false, true))
    v.boxes[2].s:SetText("|cff9a9a9avendor " .. ns.Money(g.vendor, true, true) .. "  -  AH " .. ns.Money(g.ah, true, true) .. "|r")
    v.boxes[3].v:SetText(q .. ns.Money(g.farm, false, true))
    v.boxes[3].s:SetText(g.farmItems > 0 and ("|cff9a9a9afarm " .. g.farmItems .. (g.farmItems == 1 and " material" or " materials") .. ", save " .. ns.Money(g.farmSave, true, true) .. "|r") or "|cff9a9a9anothing to farm|r")
    self:FillNextStep(g)
    v.mats:Show()
    local buyN = 0
    for _, m in ipairs(g.mats) do if m.buy > 0 then buyN = buyN + 1 end end
    v.mats.right:SetText(buyN == 0 and ns.Good("you have everything") or ("|cff9a9a9a" .. buyN .. " still to get|r"))
    v.add:SetShown(buyN > 0)
    local shown = 0
    for i, r in ipairs(v.rows) do
        local m = g.mats[i]
        r.e = m
        if m and r.fits then
            shown = shown + 1
            setIcon(r, m.id)
            r.name:SetText(qualityName(m.id, ns.ItemInfo(m.id) or ("item " .. m.id)))
            local enough = m.buy == 0
            r.cols[1]:SetText((enough and ns.GoodHex() or "|cffff9933") .. m.have .. "|r |cff9a9a9a/ " .. m.need .. "|r")
            if enough then r.cols[2]:SetText(ns.Good("done"))
            elseif m.cost then
                local srcTag = (m.src == "vendor" or m.src == "vendor (est.)") and " |cff9a9a9aV|r" or " |cff9a9a9aAH|r"
                r.cols[2]:SetText(ns.Money(m.cost, false, true) .. srcTag)
            else r.cols[2]:SetText("|cffff9933no price|r") end
            local info = m.info or {}
            r.cols[4]:SetText(info.where and ((ns.UI.HOW_COLOR and ns.UI.HOW_COLOR[info.how] or "") .. info.label .. "|r |cff9a9a9a" .. info.where .. "|r")
                or (info.label and ("|cff9a9a9a" .. info.label .. "|r")) or "|cff6f6f6f-|r")
            r.farm:SetShown(not enough and m.farm and true or false)
            r:Show()
        else r:Hide() end
    end
    v.more:ClearAllPoints()
    if shown > 0 then v.more:SetPoint("TOPLEFT", v.rows[shown], "BOTTOMLEFT", 10, -4) else v.more:SetPoint("TOPLEFT", v.mats, "BOTTOMLEFT", 10, -10) end
    v.more:SetWordWrap(false)
    local extra = #g.mats - shown
    local note = extra > 0 and ("+" .. extra .. " more materials") or ""
    if not g.complete then note = note .. (note ~= "" and "   " or "") .. "|cffff9933~|r some prices or recipes are missing: scan the AH and open the profession once" end
    v.more:SetText("|cff9a9a9a" .. note .. "|r")
    v.more:Show()
end

-- "Next: 11x Bolt of Linen Cloth (30-39)" with a Craft button for what you can make of it now
function L:FillNextStep(g)
    local nx = f.lvl.next
    local st
    for _, s in ipairs(g.steps) do if not s.train then st = s break end end
    local firstTrain = g.steps[1] and g.steps[1].train and g.steps[1]
    nx:Show()
    local go = nx.go
    go.step, go.count = st, nil
    nx.open:SetVisible(false)
    if firstTrain then
        nx.t:SetText(K("Next:") .. " train " .. firstTrain.rank .. " |cff9a9a9aat your trainer (level " .. (firstTrain.level or "?") .. "+)|r")
        go:Hide()
        return
    end
    if not st then nx:Hide() return end
    nx.t:SetText(K("Next:") .. " " .. st.crafts .. "x " .. qualityName(st.rec and st.rec.out, st.name) .. " |cff9a9a9a(" .. st.from .. "-" .. st.to .. ")|r")
    go:Show()
    if not st.known then
        go.label:SetText("Learn it first") go.disabled = true
    else
        local open = st.rec and ns.Recipes.currentProfession == st.rec.prof
        local can = (open and st.id and ns.UI.Craftable(st.id)) or 0
        go.count = math.min(st.crafts, can)
        if not open then
            go.label:SetText("Open the profession") go.disabled = true
            local p = st.rec and ns.char.professions[st.rec.prof]
            if p and p.name and not ns.viewChar then
                nx.open:SetProfession(p.name)
                nx.open.recipeID = st.id
                if nx.open:SetVisible(true) then go:Hide() end
            end
        elseif can == 0 then go.label:SetText("Need materials") go.disabled = true
        else go.label:SetText("Craft " .. go.count .. " there") go.disabled = nil end
    end
    ns.UI:StyleButton(go)
end

function L:LevelMatTooltip(row, m)
    if not m then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(m.id)
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Needed for the route", m.need, 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("You have (bags + bank)", m.have, 0.8, 0.8, 0.8, 1, 1, 1)
    if m.buy > 0 then
        GameTooltip:AddDoubleLine("To get", m.buy, 0.8, 0.8, 0.8, 1, 1, 1)
        if m.unit then GameTooltip:AddDoubleLine("Price each", ns.Money(m.unit) .. "  |cff9a9a9a" .. (m.src or "") .. "|r", 0.8, 0.8, 0.8, 1, 1, 1) end
    end
    local info = m.info or {}
    if info.where then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine((info.label or "") .. ": " .. info.where, 0.5, 0.8, 1, true)
        if info.detail then GameTooltip:AddLine(info.detail, 0.8, 0.8, 0.8, true) end
    end
    GameTooltip:AddLine(" ")
    if m.buy > 0 then GameTooltip:AddLine("Click to add " .. m.buy .. " to your shopping list", 0.5, 0.8, 1) end
    GameTooltip:Show()
end

------------------------------------------------------------------------
-- Detail: everything about one recipe
------------------------------------------------------------------------
function L:BuildDetail()
    local d = CreateFrame("Frame", nil, f.pane)
    d:SetAllPoints()
    d:Hide()
    f.detail = d
    d.back = button(d, "< Overview", 100, 22) d.back:SetPoint("TOPRIGHT", 0, 0) d.back.kind = "ghost"
    d.back:SetScript("OnClick", function() state.selected = nil L:Refresh() end)
    d.icon = d:CreateTexture(nil, "ARTWORK") d.icon:SetSize(52, 52) d.icon:SetPoint("TOPLEFT", 0, 0)
    d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    d.name = text(d, 22) d.name:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 12, -2) d.name:SetPoint("RIGHT", d.back, "LEFT", -10, 0)
    d.sub = text(d, 12) d.sub:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -6) d.sub:SetPoint("RIGHT", -10, 0)
    -- four big numbers
    d.boxes = {}
    for i, lbl in ipairs({ "Costs you", "Sells for", "Profit", "You can make" }) do
        local b = CreateFrame("Frame", nil, d, "BackdropTemplate")
        b:SetHeight(62)
        b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        b.l = text(b, 11) b.l:SetPoint("TOPLEFT", 10, -8) b.l:SetText(lbl)
        b.v = text(b, 22) b.v:SetPoint("BOTTOMLEFT", 10, 9) b.v:SetPoint("RIGHT", -6, 0)
        d.boxes[i] = b
    end
    d.matSec = section(d, "Materials")
    d.matSec.right:SetText("")
    d.mats = {}
    for i = 1, 6 do
        local r = matRow(d, 30)
        r:SetScript("OnEnter", function(self) if self.e then L:ShopTooltip(self, self.e) end end)
        r:SetScript("OnClick", function(self, m)
            local e = self.e
            if not e then return end
            if m == "RightButton" then ns.Options:EditPriceFor({ out = e.id }) return end
            if IsModifiedClick("CHATLINK") then ns.UI:ItemShiftClick(e.id) end
        end)
        d.mats[i] = r
    end
    d.sumSec = section(d, "The sum")
    d.sum = {}
    for i = 1, 5 do
        local l = text(d, 13) local v = text(d, 13, "RIGHT")
        d.sum[i] = { l = l, v = v }
    end
    d.learnSec = section(d, "Where to learn it")
    d.learnText = text(d, 13) d.learnText:SetWordWrap(true)
    -- actions
    d.craft1 = button(d, "Craft", 246, 30)
    d.craft1:SetScript("OnClick", function() L:Craft(1) end)
    d.craftAll = button(d, "Craft all", 130, 30)
    d.craftAll:SetScript("OnClick", function() L:Craft(true) end)
    -- while the profession is closed, this takes the craft buttons' place
    d.openProf = ns.UI.OpenProfessionButton(d, 246, 30)
    d.openProf:SetPoint("TOPLEFT", d.craft1, "TOPLEFT", 0, 0)
    d.addList = button(d, "Add to shopping list", 170, 30) d.addList.kind = "ghost"
    d.addList:SetScript("OnClick", function() L:AddSelected() end)
    d.minus = button(d, "-", 26, 30) d.plus = button(d, "+", 26, 30) d.minus.kind = "ghost" d.plus.kind = "ghost"
    d.qtyText = text(d, 14, "CENTER") d.qtyText:SetWidth(40)
    d.minus:SetScript("OnClick", function() state.qty = math.max(1, state.qty - (IsShiftKeyDown() and 5 or 1)) L:Refresh(true) end)
    d.plus:SetScript("OnClick", function() state.qty = state.qty + (IsShiftKeyDown() and 5 or 1) L:Refresh(true) end)
    d.onList = text(d, 11)
    d.status = text(d, 11)
end

function L:LayoutDetail(learn)
    local d = f.detail
    local pw = f.pane:GetWidth()
    if not pw or pw <= 0 then pw = f:GetWidth() - PAD * 2 - LIST_W - 16 end
    local bw = (pw - 30) / 4
    for i, b in ipairs(d.boxes) do
        b:ClearAllPoints() b:SetPoint("TOPLEFT", (i - 1) * (bw + 10), -68) b:SetWidth(bw)
    end
    d.matSec:ClearAllPoints() d.matSec:SetPoint("TOPLEFT", 0, -142) d.matSec:SetWidth(pw)
    for i, r in ipairs(d.mats) do
        r:ClearAllPoints() r:SetPoint("TOPLEFT", d.matSec, "BOTTOMLEFT", 0, -2 - (i - 1) * 30) r:SetWidth(pw)
        sizeMatRow(r, pw)
    end
    local nMats = self.nMats or 3
    local below = -142 - 30 - nMats * 30 - 12
    local sec = learn and d.learnSec or d.sumSec
    d.sumSec:SetShown(not learn) d.learnSec:SetShown(learn and true or false)
    sec:ClearAllPoints() sec:SetPoint("TOPLEFT", 0, below) sec:SetWidth(pw)
    for i, s in ipairs(d.sum) do
        s.l:ClearAllPoints() s.l:SetPoint("TOPLEFT", sec, "BOTTOMLEFT", 10, -8 - (i - 1) * 24)
        s.v:ClearAllPoints() s.v:SetPoint("TOPRIGHT", sec, "BOTTOMRIGHT", -10, -8 - (i - 1) * 24) s.v:SetWidth(math.max(200, pw - 220))
        s.l:SetShown(not learn) s.v:SetShown(not learn)
    end
    d.learnText:ClearAllPoints() d.learnText:SetPoint("TOPLEFT", d.learnSec, "BOTTOMLEFT", 10, -10) d.learnText:SetWidth(pw - 20)
    d.learnText:SetShown(learn and true or false)
    -- action row at the bottom of the pane
    d.craft1:ClearAllPoints() d.craft1:SetPoint("BOTTOMLEFT", 0, 8)
    d.craftAll:ClearAllPoints() d.craftAll:SetPoint("LEFT", d.craft1, "RIGHT", 8, 0)
    self:PlaceQuantity(learn, pw)
    d.qtyText:ClearAllPoints() d.qtyText:SetPoint("LEFT", d.minus, "RIGHT", 0, 0)
    d.plus:ClearAllPoints() d.plus:SetPoint("LEFT", d.qtyText, "RIGHT", 0, 0)
    d.addList:ClearAllPoints() d.addList:SetPoint("LEFT", d.plus, "RIGHT", 6, 0)
    d.onList:ClearAllPoints() d.onList:SetPoint("BOTTOMLEFT", d.craft1, "TOPLEFT", 0, 8)
    d.status:ClearAllPoints() d.status:SetPoint("LEFT", d.addList, "RIGHT", 12, 0) d.status:SetPoint("RIGHT", 0, 0)
end

-- The quantity and "Add to shopping list" go right after the craft button, or at the left edge
-- when there's no craft button (recipes to learn); the add button takes what width is left
function L:PlaceQuantity(learn, pw)
    local d = f.detail
    pw = pw or f.pane:GetWidth() or 0
    d.minus:ClearAllPoints()
    local used
    if learn then
        d.minus:SetPoint("BOTTOMLEFT", 0, 8)
        used = 0
    else
        d.minus:SetPoint("LEFT", d.craft1, "RIGHT", 16, 0)
        used = (d.craft1:GetWidth() or 246) + 16
    end
    local qtyW = (d.minus:GetWidth() or 26) * 2 + (d.qtyText:GetWidth() or 36) + 6
    local room = pw - used - qtyW
    d.addList:SetWidth(math.max(120, math.min(190, room)))
end

local DIFF_TEXT = {
    [0] = "|cffff8040orange: always a skill point|r", [1] = "|cffffff00yellow: usually a skill point|r",
    [2] = "|cff40c040green: sometimes a skill point|r", [3] = "|cff808080gray: no more skill points|r",
}

function L:FillDetail()
    local d = f.detail
    local sel = state.selected
    local rec = sel and ns.db.recipes[sel.id]
    if not rec then state.selected = nil return false end
    local est = ns.Recipes:Estimate(sel.id) or {}
    local learn = sel.learn
    local _, _, _, icon = ns.ItemInfo(rec.out or 0)
    d.icon:SetTexture(icon or rec.icon or 134400)
    d.name:SetText(qualityName(rec.out, rec.n))
    local p = ns.char.professions[rec.prof]
    local diff = p and p.diff and p.diff[sel.id]
    local others = ns.Alts:KnownBy(sel.id, true)
    local alsoText = #others > 0 and ("   |cff9a9a9aalso known by|r " .. ns.Alts:Names(others)) or ""
    d.sub:SetText((learn and "|cffff9933You don't know this recipe yet|r"
        or ((p and p.name or "") .. (diff and ("   " .. (DIFF_TEXT[diff] or "")) or ""))) .. alsoText)
    local can = canMake(rec)
    d.boxes[1].v:SetText(est.cost and ns.Money(est.cost, false, true) or "|cffff9933?|r")
    d.boxes[2].v:SetText(est.value and ns.Money(est.value, false, true) or "|cffff9933?|r")
    d.boxes[3].v:SetText(ns.Profit(est.profit, true))
    d.boxes[4].v:SetText(learn and "|cff9a9a9a-|r" or ((can > 0 and ns.GoodHex() or "|cffff9933") .. can .. "|r"))
    -- materials
    local n = 0
    for i, r in ipairs(d.mats) do
        local part = est.parts and est.parts[i]
        if part then
            n = i
            local name = ns.ItemInfo(part.id) or ("Item " .. part.id)
            local have = ns.Bank:Have(part.id)
            local info = ns.Materials:Info(part.id, name)
            r.e = { id = part.id, name = name, need = part.q, have = have, buy = math.max(0, part.q - have), unit = part.unit, src = part.src }
            setIcon(r, part.id)
            r.name:SetText(name .. " |cffaaaaaax" .. part.q .. "|r")
            r.cols[1]:SetText((have >= part.q and ns.GoodHex() or "|cffff9933") .. have .. "|r |cff9a9a9a/ " .. part.q .. "|r")
            local srcText = part.src == "farmed" and "soulbound: farm it" or part.src == "crafted" and "if you craft it" or part.src == "ah" and "auction" or part.src == "manual" and "your price" or part.src or ""
            r.cols[2]:SetText(part.src == "farmed" and ("|cff9a9a9a" .. srcText .. "|r") or part.unit and (ns.Money(part.unit, false, true) .. " |cff777777" .. srcText .. "|r") or "|cffff9933no price|r")
            r.cols[4]:SetText(info.where and ((ns.UI.HOW_COLOR and ns.UI.HOW_COLOR[info.how] or "") .. info.label .. "|r |cff9a9a9a" .. info.where .. "|r") or "|cff6f6f6f-|r")
            r.farm:SetShown(have < part.q and ns.Materials:IsFarmable(part.id, info))
            r:Show()
        else r:Hide() r.e = nil end
    end
    self.nMats = math.max(1, n)
    self:LayoutDetail(learn)
    local tierPlan = ns.Tier:Plan(sel.id)
    d.learnSec.label:SetText(tierPlan and "Artisan's Tier plan" or "Where to learn it")
    if learn and tierPlan then
        d.learnText:SetText(table.concat(ns.Tier:Lines(tierPlan), "\n"))
    elseif learn then
        local lines = {}
        local repEntry = ns.Rep:Lookup(rec.n)
        if repEntry then
            lines[#lines + 1] = "|cff80c8ffReputation:|r " .. (ns.Rep:FactionName(repEntry.fac) or "?") .. " - " .. (ns.Rep:StandingText(repEntry.st) or "")
            lines[#lines + 1] = "Price: " .. (ns.Rep:CostText(repEntry) or "?")
        end
        if not repEntry then
            local short, where = sourceShort(rec)
            lines[#lines + 1] = "|cffffd100" .. short .. "|r" .. (where and ("  " .. where) or "")
            if short == "Unknown" then lines[#lines + 1] = "|cff9a9a9aNo public source documents it yet, and the game lists none.|r" end
        end
        local pat = ns.Market:PatternText(rec, est.profit)
        if pat then lines[#lines + 1] = ns.Good(pat) .. "  |cff9a9a9a(shift-click the recipe to find it)|r" end
        lines[#lines + 1] = " "
        lines[#lines + 1] = "|cff9a9a9aIf you learned it: costs " .. (est.cost and ns.Money(est.cost) or "?") .. ", sells for " .. (est.value and ns.Money(est.value) or "?") .. ".|r"
        d.learnText:SetText(table.concat(lines, "\n"))
    else
        local cut = math.floor((ns.db.settings.ahCut or 0) * 1000 + 0.5) / 10
        local how = est.valueSource == "ah" and ("auction, after the " .. cut .. "% cut") or est.valueSource or ""
        local rows = {
            { "Materials", est.cost and ns.Money(est.cost) or "|cffff9933some prices missing|r" },
            { "Sells for |cff9a9a9a(" .. how .. ")|r", est.value and ns.Money(est.value) or "|cffff9933no price yet|r" },
            { "Profit per craft", ns.Profit(est.profit) .. ((can > 1 and est.profit) and ("   |cff9a9a9aall " .. can .. ":|r " .. ns.Profit(est.profit * can)) or "") },
        }
        local supply = rec.out and ns.Market:SupplyText(rec.out)
        if tierPlan then
            -- an Artisan's Tier piece: essence and the wear limit matter more than the market
            rows[2] = { "Malleable Essence", ((tierPlan.essShort == 0) and ns.GoodHex() or "|cffff9933") .. tierPlan.essHave .. "|r / " .. tierPlan.essNeed
                .. (tierPlan.essShort > 0 and ("  |cff9a9a9a" .. ns.Tier.ESSENCE_HOW .. "|r") or "") }
            rows[3] = { "Wear limit", "1 piece; 2 with the Rousing Seed Pod (Revered)" .. (tierPlan.secondSlot and ("  " .. ns.Good("you're Revered")) or "") }
            supply = nil
        end
        -- disenchanting it, if one of your characters can
        if rec.out and est.cost and #rows < 4 and ns.Disenchant:BestEnchanter() and ns.Disenchant:Outcomes(rec.out) then
            local each = est.cost / math.max(1, est.qty or 1)
            local odds, avg, mine = ns.Disenchant:Odds(rec.out, each)
            if odds then
                rows[#rows + 1] = { "Disenchant it", "~" .. ns.Money(avg, false, true) .. " each   "
                    .. ((odds >= 0.5) and ns.GoodHex() or "|cffff9933") .. math.floor(odds * 100 + 0.5) .. "% odds|r |cff9a9a9aof beating the cost"
                    .. ((mine or 0) > 0 and (", " .. mine .. " of your disenchants") or "") .. "|r" }
            end
        end
        if supply then
            local perDay, known = ns.Market:GoldPerDay(rec.out, est.profit)
            if known and perDay then supply = supply .. "   |cff9a9a9ayours:|r " .. ns.Good("~" .. ns.Money(perDay, true, true) .. " a day") end
            rows[#rows + 1] = { "Market", supply }
        end
        local real = rec.out and ns.Market:RealProfit(rec.out)
        if real then
            rows[#rows + 1] = { "Your sales |cff9a9a9a(" .. real.sold .. " sold)|r",
                ns.Money(real.each, false, true) .. " each" .. (real.profitEach and ("   |cff9a9a9areal profit|r " .. ns.Profit(real.profitEach, true)) or "") }
        end
        for i, s in ipairs(d.sum) do
            local r = rows[i]
            s.l:SetText(r and ("|cffc8c8c8" .. r[1] .. "|r") or "") s.v:SetText(r and r[2] or "")
        end
    end
    -- actions
    local open = ns.Recipes.currentProfession == rec.prof
    local nNow = open and ns.UI.Craftable(sel.id) or 0
    local enchant = not rec.out
    -- profession closed: one click opens it (then these become the craft buttons)
    local showOpen = not learn and not open and not ns.viewChar and p and p.name and true or false
    if showOpen then d.openProf:SetProfession(p.name) d.openProf.recipeID = sel.id end
    if d.openProf:SetVisible(showOpen) then
        d.craft1:SetShown(not learn and not showOpen)
    end
    d.craftAll:Hide() -- Blizzard's window has Create All
    d.craft1.label:SetText((enchant and "Enchant in " or "Craft in ") .. ((p and p.name) or "profession"))
    d.craft1.disabled = not (open and nNow > 0) or nil
    ns.UI:StyleButton(d.craft1) ns.UI:StyleButton(d.craftAll)
    d.qtyText:SetText(tostring(state.qty))
    d.addList.label:SetText(learn and "Add materials to list" or "Add to shopping list")
    local onList = ns.Shopping:RecipeCrafts(sel.id)
    d.onList:SetText(onList and ("|cffffd100On your shopping list: x" .. onList .. "|r") or "")
    self:FillStatus()
    return true
end

-- The line beside the craft button: what the recipe needs nearby (live) and missing materials
function L:FillStatus()
    local d = f and f.detail
    local sel = state.selected
    if not (d and sel and not sel.learn) then if d then d.status:SetText("") end return end
    local rec = ns.db.recipes[sel.id]
    if not rec then d.status:SetText("") return end
    local open = ns.Recipes.currentProfession == rec.prof
    local bits = {}
    local needs = ns.Recipes:RequirementsText(sel.id)
    if needs then bits[#bits + 1] = needs end
    if open and (ns.UI.Craftable(sel.id) or 0) == 0 then bits[#bits + 1] = "|cffff9933missing materials|r" end
    d.status:SetText(table.concat(bits, "   "))
end

-- while a recipe that needs something nearby is open, keep its line current as you move
local reqTicker
function L:WatchRequirements()
    if reqTicker or not C_Timer.NewTicker then return end
    reqTicker = C_Timer.NewTicker(1, function()
        if not (f and f:IsShown() and f.detail:IsShown() and state.selected) then return end
        local rec = ns.db.recipes[state.selected.id]
        if rec and rec.needs and ns.Recipes.currentProfession == rec.prof then L:FillStatus() end
    end)
end

function L:CraftNext()
    local rid, n, rec = ns.Shopping:NextCraft()
    if not rid then ns.Print(n) return end
    ns.UI:Craft({ id = rid, rec = rec }, n)
end

function L:Craft(count)
    local sel = state.selected
    if not sel then return end
    ns.UI:Craft({ id = sel.id, rec = ns.db.recipes[sel.id] }, count)
end

function L:AddSelected()
    local sel = state.selected
    if not sel then return end
    ns.Shopping:AddRecipe(sel.id, state.qty)
    ns.Print(("Added %d x %s to your shopping list."):format(state.qty, ns.db.recipes[sel.id].n or "?"))
end

------------------------------------------------------------------------
-- Clicks and tooltips
------------------------------------------------------------------------
function L:Click(e, mouse)
    if not e or e.train then return end
    if e.step and IsModifiedClick("CHATLINK") then ns.UI:ItemShiftClick(e.rec and e.rec.out) return end
    if e.step and not e.id then return end
    if mouse == "RightButton" then ns.Options:EditPriceFor({ out = e.rec.out, id = e.id, rec = e.rec, kind = "recipe" }) return end
    if IsModifiedClick("DRESSUP") then ns.UI:Preview({ out = e.rec.out }) return end
    if IsModifiedClick("CHATLINK") then ns.UI:ItemShiftClick(e.rec and e.rec.out) return end
    state.selected = { id = e.id, learn = e.learn }
    state.qty = 1
    self:Refresh()
end

function L:StepTooltip(row, e)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    local st = e.st
    if e.train then
        GameTooltip:AddLine("Train " .. st.rank, 1, 0.82, 0)
        GameTooltip:AddLine("Your skill stops at " .. st.before .. " until you learn " .. st.rank .. " from a " .. (ns.Leveling.RANK_LEVEL[st.rank] and ("trainer (character level " .. st.level .. " or higher).") or "trainer."), 1, 1, 1, true)
        GameTooltip:Show()
        return
    end
    GameTooltip:AddLine(st.name, 1, 1, 1)
    GameTooltip:AddDoubleLine("Craft", st.crafts .. " times", 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("Skill", st.from .. " to " .. st.to, 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("Materials", st.cost and ns.Money(st.cost) or "?", 0.8, 0.8, 0.8, 1, 1, 1)
    if st.known then
        GameTooltip:AddLine("You know this recipe", 0.4, 1, 0.4)
    else
        local short, where = sourceShort(e.rec)
        GameTooltip:AddLine("Learn from: " .. (short or "?") .. (where and (", " .. where) or ""), 1, 0.6, 0.2, true)
    end
    local rec = st.rec
    if rec and rec.r then
        GameTooltip:AddLine(" ")
        for _, r in ipairs(rec.r) do
            GameTooltip:AddDoubleLine((ns.ItemInfo(r.id) or ("item " .. r.id)), (r.q * st.crafts) .. "  |cff9a9a9a(" .. r.q .. " each)|r", 0.9, 0.9, 0.9, 1, 1, 1)
        end
    elseif not e.id then
        GameTooltip:AddLine("Open the profession window once (or visit the trainer) so I can read its materials.", 1, 0.6, 0.2, true)
    end
    if e.id then GameTooltip:AddLine(" ") GameTooltip:AddLine("Click for everything about it", 0.5, 0.8, 1) end
    GameTooltip:Show()
end

function L:Tooltip(row, e)
    if not e then return end
    if e.step or e.train then return self:StepTooltip(row, e) end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if e.rec.out then GameTooltip:SetItemByID(e.rec.out) else GameTooltip:AddLine(e.rec.n, 1, 1, 1) end
    local est = e.est or {}
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Costs you", est.cost and ns.Money(est.cost) or "?", 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("Sells for", est.value and ns.Money(est.value) or "?", 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("Profit", ns.Profit(est.profit), 0.8, 0.8, 0.8, 1, 1, 1)
    local supply = e.rec.out and ns.Market:SupplyText(e.rec.out)
    if supply then GameTooltip:AddDoubleLine("Market", supply, 0.8, 0.8, 0.8, 1, 1, 1) end
    local real = e.rec.out and ns.Market:RealProfit(e.rec.out)
    if real then GameTooltip:AddDoubleLine("Your sales (" .. real.sold .. ")", ns.Money(real.each) .. " each", 0.8, 0.8, 0.8, 1, 1, 1) end
    local pat = e.learn and ns.Market:PatternText(e.rec, est.profit)
    if pat then GameTooltip:AddLine(pat, 0.4, 1, 0.4, true) end
    if e.learn then
        local short, where = sourceShort(e.rec)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Learn from: " .. short .. (where and (", " .. where) or ""), 1, 0.6, 0.2, true)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click for everything about it", 0.5, 0.8, 1)
    GameTooltip:Show()
end

function L:NewsTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    local moves = ns.Market:Moves()
    if #moves > 0 then
        GameTooltip:AddLine("Price moves since the scan before", 1, 0.82, 0)
        for i = 1, math.min(10, #moves) do
            local m = moves[i]
            GameTooltip:AddDoubleLine(ns.Market:MoveText(m), ns.Money(m.old, true, true) .. " -> " .. ns.Money(m.new, true, true), 1, 1, 1, 0.8, 0.8, 0.8)
        end
    end
    local stale = ns.Recipes:StaleProfessions()
    if #stale > 0 then
        if #moves > 0 then GameTooltip:AddLine(" ") end
        GameTooltip:AddLine("The game was updated", 0.5, 0.8, 1)
        GameTooltip:AddLine("Recipe materials, costs and sources can change with an update. Open each of these once and the ledger re-reads them: " .. table.concat(stale, ", ") .. ".", 1, 1, 1, true)
    end
    local cds = ns.Market:Cooldowns()
    if #cds > 0 then
        if #moves > 0 then GameTooltip:AddLine(" ") end
        GameTooltip:AddLine("Cooldowns", 1, 0.82, 0)
        for i = 1, math.min(10, #cds) do
            local c = cds[i]
            local left = c.ready - time()
            local when = c.isReady and ns.Good("ready") or (left >= 3600 and (math.floor(left / 3600) .. "h " .. math.floor(left % 3600 / 60) .. "m") or (math.ceil(left / 60) .. "m"))
            GameTooltip:AddDoubleLine(c.name .. " |cff9a9a9a" .. c.who .. "|r", when, 1, 1, 1, 1, 1, 1)
        end
    end
    GameTooltip:Show()
end

function L:ShopTooltip(row, e)
    if not e then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(e.id)
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Need", e.need, 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("In your bags", ns.Bank:Bags(e.id), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("In your bank", ns.Bank:Known() and ns.Bank:Count(e.id) or "not seen yet", 0.8, 0.8, 0.8, 1, 1, 1)
    if (e.buy or 0) > 0 then GameTooltip:AddDoubleLine("Still to buy", e.buy, 1, 0.82, 0, 1, 1, 1) end
    local info = ns.Materials:Info(e.id, e.name)
    if info.where then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(info.label .. ": " .. info.where, 0.9, 0.9, 0.9, true)
        if info.detail and info.detail ~= "" then GameTooltip:AddLine(info.detail, 0.65, 0.65, 0.65, true) end
        if info.yours and info.yours[1] then GameTooltip:AddLine("You've looted it most in " .. info.yours[1][1], 0.3, 1, 0.3) end
    end
    for _, why in ipairs(e.from or {}) do GameTooltip:AddLine("for " .. why, 0.6, 0.6, 0.6) end
    ns.Alts:AddTooltip(GameTooltip, e.id)
    GameTooltip:Show()
end

------------------------------------------------------------------------
-- More menu: everything else, in the full classic view
------------------------------------------------------------------------
function L:OpenClassic(view)
    if not (ArtisanLedgerFrame and ArtisanLedgerFrame:IsShown()) then ns.UI:Toggle() end
    ns.UI:SetView(view)
end

function L:MoreMenu()
    local items = { { label = "More views", isTitle = true },
        { label = "Your characters: levels, gold, professions", func = function() ns.Alts:Toggle() end },
        { label = "Price trends: graphs of everything you craft or craft with", func = function() if ns.Trends then ns.Trends:Open() else ns.Print("Restart WoW to load Price trends (new file).") end end } }
    for _, v in ipairs({
        { "log", "Crafts log: every craft's profit or loss" },
        { "gold", "Gold earned and spent" },
        { "bags", "Bag values: vendor, auction or disenchant" },
        { "rep", "Reputation recipes" },
        { "level", "Level up: cheapest route to 300" },
        { "mats", "Materials and farming routes" },
    }) do
        items[#items + 1] = { label = v[2], func = function() L:OpenClassic(v[1]) end }
    end
    items[#items + 1] = { label = "Shopping list at the auction house", func = function() ns.Shopping:ShowPanel() end }
    return items
end

------------------------------------------------------------------------
-- Refresh
------------------------------------------------------------------------
function L:ApplyTheme()
    if not f then return end
    local t, key = ns.Themes:Resolve()
    ns.Skin:Apply(f, t, key)
    if f.art then local k = (t.artTint or 1) * 0.6 f.art:SetVertexColor(k, k, k) end -- calmer art behind the text
    local a, br = t.accent, t.border
    f.band:SetGradient("VERTICAL", CreateColor(a[1] * 0.3, a[2] * 0.3, a[3] * 0.3, 0.7), CreateColor(a[1] * 0.6, a[2] * 0.6, a[3] * 0.6, 0.8))
    ns.UI.SetFont(f.title, t.font, 20, "OUTLINE")
    f.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    f.title:SetText("Artisan Ledger")
    f.listBox:SetBackdropColor(0, 0, 0, 0.55)
    f.listBox:SetBackdropBorderColor(br[1], br[2], br[3], 0.5)
    f.scroll:SetColorTexture(br[1], br[2], br[3], 0.8)
    for _, h in ipairs(f.lh) do h.t:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3]) end
    for _, s in ipairs(self.sections or {}) do
        -- a soft wash that fades out to the right, and a hairline that does the same
        s.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        s.bg:SetGradient("HORIZONTAL", CreateColor(a[1] * 0.45, a[2] * 0.45, a[3] * 0.45, 0.55), CreateColor(a[1] * 0.2, a[2] * 0.2, a[3] * 0.2, 0))
        s.line:SetTexture("Interface\\Buttons\\WHITE8X8")
        s.line:SetGradient("HORIZONTAL", CreateColor(br[1], br[2], br[3], 0.85), CreateColor(br[1], br[2], br[3], 0.05))
        s.label:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    end
    for i, r in ipairs(self.rows or {}) do
        r.hl:SetColorTexture(t.highlight[1], t.highlight[2], t.highlight[3], t.highlight[4])
        r.sel:SetColorTexture(a[1], a[2], a[3], 0.45)
        r.edge:SetColorTexture(br[1], br[2], br[3], 1)
        r.name:SetTextColor(t.text[1], t.text[2], t.text[3])
    end
    for _, b in ipairs(f.detail.boxes) do
        b:SetBackdropColor(0, 0, 0, 0.42) b:SetBackdropBorderColor(br[1], br[2], br[3], 0.22)
        b.l:SetTextColor(0.7, 0.7, 0.7)
    end
    for _, b in ipairs(f.lvl.boxes) do
        b:SetBackdropColor(0, 0, 0, 0.42) b:SetBackdropBorderColor(br[1], br[2], br[3], 0.22)
        b.k:SetTextColor(0.7, 0.7, 0.7)
    end
    for _, b in ipairs(ns.UI.buttons or {}) do ns.UI:StyleButton(b) end
    for _, e in ipairs(ns.UI.edits or {}) do ns.UI:StyleEdit(e) end
    self:Refresh()
end

local function stripe(r, i)
    local t = T()
    if i % 2 == 0 then r.bg:SetColorTexture(1, 1, 1, 0.025) else r.bg:SetColorTexture(0, 0, 0, 0) end
end

function L:Refresh(keep)
    if not (f and f:IsShown() and ns.char) then return end
    -- professions
    local ids = {}
    for id in pairs(ns.char.professions) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b) return (ns.char.professions[a].name or "") < (ns.char.professions[b].name or "") end)
    if state.prof and not ns.char.professions[state.prof] then state.prof = nil end
    if not state.prof and not state.profChosen then
        state.prof = ns.Recipes.currentProfession and ns.char.professions[ns.Recipes.currentProfession] and ns.Recipes.currentProfession or nil
    end
    local x = PAD
    local chips = { { id = nil, label = "All" } }
    for _, id in ipairs(ids) do chips[#chips + 1] = { id = id, label = ns.char.professions[id].name or "?" } end
    for i, c in ipairs(chips) do
        local b = f.chips[i]
        if not b then
            b = button(f, "", 100, 26)
            b.kind = "tab"
            f.chips[i] = b
        end
        b.label:SetText(c.label)
        local w = math.max(56, (b.label:GetStringWidth() or 60) + 24)
        b:SetWidth(w)
        b:ClearAllPoints() b:SetPoint("TOPLEFT", x, -54)
        x = x + w + 4
        b.selected = state.prof == c.id
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(_, mouse)
            if mouse == "RightButton" and c.id then
                local pname = ns.char.professions[c.id] and ns.char.professions[c.id].name or "this profession"
                ns.Options:Confirm(("Remove %s from %s's ledger?\n\nUse this if it belongs to another character. If %s does have it, it comes back the next time you open it."):format(
                    pname, ns.char.name or "this character", ns.char.name or "this character"), function()
                    ns.char.professions[c.id] = nil
                    if state.prof == c.id then state.prof = nil end
                    L:Refresh()
                end)
                return
            end
            state.prof = c.id state.profChosen = true state.offset = 0 L:Refresh()
        end)
        if not b.tipHooked then
            b.tipHooked = true
            b:HookScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:AddLine(self.label:GetText() or "", 1, 1, 1)
                GameTooltip:AddLine("Right-click to remove it if it doesn't belong to this character", 0.7, 0.7, 0.7, true)
                GameTooltip:Show()
            end)
            b:HookScript("OnLeave", function() GameTooltip:Hide() end)
        end
        ns.UI:StyleButton(b)
        b:Show()
    end
    for i = #chips + 1, #f.chips do f.chips[i]:Hide() end
    local p = state.prof and ns.char.professions[state.prof]
    f.skillBar:SetShown(p ~= nil)
    if p then
        f.skillBar:SetMinMaxValues(0, p.max or 300)
        f.skillBar:SetValue(p.skill or 0)
        f.skillBar.text:SetText((p.name or "") .. "  " .. (p.skill or "?") .. " / " .. (p.max or "?"))
    end
    -- filter tabs: the Tier tab only for professions that have Artisan's Tier pieces
    local shown, total = {}, 0
    for i, b in ipairs(f.filters) do
        local fl = FILTERS[i]
        local vis = not fl.show or fl.show()
        if not vis and state.filter == b.key then state.filter = "profit" end
        b:SetShown(vis)
        if vis then shown[#shown + 1] = b total = total + (b.naturalW or b:GetWidth() or 80) end
    end
    local scale = math.min(1, (LIST_W - 2 * (#shown - 1)) / math.max(1, total))
    local fx = PAD
    for _, b in ipairs(shown) do
        local w = math.floor((b.naturalW or b:GetWidth() or 80) * scale)
        b:SetWidth(w) b:ClearAllPoints() b:SetPoint("TOPLEFT", fx, -90)
        fx = fx + w + 2
    end
    for _, b in ipairs(f.filters) do b.selected = state.filter == b.key ns.UI:StyleButton(b) end

    -- left list
    local data = self:ListData()
    self.listCount = #data
    local maxOff = math.max(0, #data - self.listRows)
    state.offset = math.min(state.offset, maxOff)
    local lvl = state.filter == "level"
    local tier = state.filter == "tier"
    local de = state.filter == "de"
    f.hName.t:SetText(lvl and "Route" or tier and "Artisan's Tier piece" or de and "Craft, then disenchant" or "Recipe")
    f.hMake.t:SetText(lvl and "Skill" or tier and "Status" or de and "Odds" or state.filter == "learn" and "From" or "Make")
    f.hProfit.t:SetText(lvl and "Cost" or tier and "Essence" or de and "Avg profit" or state.filter == "learn" and "If learned" or "Profit")
    -- Level up needs a wider skill column ("285-300"); others keep the profit column wide
    local w1, w2 = (lvl and 84 or tier and 64 or 96), (lvl and 68 or tier and 80 or 56)
    local nameRight = -(8 + w2 + 8 + w1 + 8)
    for i = 1, self.listRows do
        local r = f.list[i]
        local e = data[state.offset + i]
        r.e = e
        r.cols[1]:SetWidth(w1) r.cols[2]:SetWidth(w2)
        r.cols[1]:ClearAllPoints() r.cols[1]:SetPoint("RIGHT", r, "RIGHT", -(8 + w2 + 8), 0)
        local twoLine = e and e.step and not e.st.known
        local y = twoLine and 6 or 0
        r.name:ClearAllPoints()
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, y) r.name:SetPoint("RIGHT", r, "RIGHT", nameRight, y)
        r.sub:ClearAllPoints()
        r.sub:SetPoint("LEFT", r.icon, "RIGHT", 8, -8) r.sub:SetPoint("RIGHT", r, "RIGHT", nameRight, -8)
        r.sub:SetShown(twoLine and true or false)
        if e and (e.step or e.train) then
            stripe(r, i)
            local st = e.st
            if e.train then
                setIcon(r, nil, 134939)
                r.name:SetText(K("Train " .. st.rank) .. " |cff9a9a9aat your trainer" .. (st.level and (", level " .. st.level .. "+") or "") .. "|r")
                r.cols[1]:SetText("")
                r.cols[2]:SetText("|cff9a9a9aby " .. st.before .. "|r")
            else
                setIcon(r, e.rec.out, e.rec.icon)
                r.name:SetText("|cffd8d8d8" .. st.crafts .. "x|r " .. qualityName(e.rec.out, st.name))
                if not st.known then
                    local short, where = sourceShort(e.rec)
                    r.sub:SetText("|cffff9933Learn: " .. (short or "?") .. (where and ("|r |cff9a9a9a" .. where) or "") .. "|r")
                end
                r.cols[1]:SetText(st.cost and ns.Money(st.cost, false, true) or "|cffff9933?|r")
                r.cols[2]:SetText((st.current and ns.GoodHex() or "|cffc8c8c8") .. st.from .. "-" .. st.to .. "|r")
            end
            local isSel = e.id and state.selected and state.selected.id == e.id
            r.sel:SetShown(isSel and true or false) r.edge:SetShown(isSel and true or false)
            r:Show()
        elseif e and e.de then
            stripe(r, i)
            setIcon(r, e.rec.out, e.rec.icon)
            r.name:SetText(qualityName(e.rec.out, e.rec.n) .. ((e.mine or 0) > 0 and (" |cff9a9a9a(" .. e.mine .. " yours)|r") or ""))
            r.cols[1]:SetText(ns.Profit(e.deProfit, true))
            local pct = math.floor(e.odds * 100 + 0.5)
            r.cols[2]:SetText((pct >= 75 and ns.GoodHex() or pct >= 50 and "|cffffd100" or "|cffff9933") .. pct .. "%|r")
            local isSel = state.selected and state.selected.id == e.id
            r.sel:SetShown(isSel and true or false) r.edge:SetShown(isSel and true or false)
            r:Show()
        elseif e and e.tier then
            stripe(r, i)
            setIcon(r, e.rec.out, e.rec.icon)
            local pl = e.plan
            r.name:SetText(qualityName(e.rec.out, e.rec.n) .. (not state.prof and e.rec.prof and ns.Tier.PROFS[e.rec.prof] and (" |cff777777" .. ns.Tier.PROFS[e.rec.prof] .. "|r") or ""))
            r.cols[1]:SetText((pl.essShort == 0 and ns.GoodHex() or "|cffff9933") .. pl.essHave .. "|r|cff9a9a9a/" .. pl.essNeed .. "|r")
            r.cols[2]:SetText(ns.Tier:StatusText(pl))
            local isSel = state.selected and state.selected.id == e.id
            r.sel:SetShown(isSel and true or false) r.edge:SetShown(isSel and true or false)
            r:Show()
        elseif e then
            stripe(r, i)
            setIcon(r, e.rec.out, e.rec.icon)
            local name = qualityName(e.rec.out, e.rec.n)
            if not state.prof and e.profName then name = name .. " |cff777777" .. e.profName:sub(1, 3) .. "|r" end
            local sup = not e.learn and e.rec.out and ns.Market:Supply(e.rec.out)
            if sup and sup.level == "flooded" then name = name .. "  |cffff6666flooded|r" end
            r.name:SetText(name)
            r.cols[1]:SetText(ns.Profit(e.est and e.est.profit, true))
            if e.learn then
                local pat = ns.Market:PatternFor(e.rec)
                local short = sourceShort(e.rec)
                r.cols[2]:SetText(pat and ns.Good("AH " .. ns.Money(pat.price, true, true)) or ("|cff9a9a9a" .. short .. "|r"))
            else
                r.cols[2]:SetText(e.can > 0 and ns.Good("x" .. e.can) or "|cff6f6f6f-|r")
            end
            local isSel = state.selected and state.selected.id == e.id
            r.sel:SetShown(isSel and true or false) r.edge:SetShown(isSel and true or false)
            r:Show()
        else r:Hide() end
    end
    -- scroll position marker
    if maxOff > 0 then
        local h = f.listBox:GetHeight() - 34
        local th = math.max(20, h * self.listRows / #data)
        f.scroll:SetHeight(th)
        f.scroll:ClearAllPoints()
        f.scroll:SetPoint("TOPRIGHT", f.listBox, "TOPRIGHT", -3, -28 - (h - th) * state.offset / maxOff)
        f.scroll:Show()
    else f.scroll:Hide() end
    if #data == 0 then
        local msg
        if next(ns.char.professions) == nil then msg = "Open each of your profession windows once so I can read your recipes."
        elseif state.search ~= "" then msg = "Nothing matches \"" .. state.search .. "\"."
        elseif state.filter == "profit" then msg = next(ns.db.prices.ah) and "Nothing you know makes a profit at today's prices." or "Scan the auction house once and the money-makers show up here."
        elseif state.filter == "short" then msg = "You have the materials for everything you know."
        elseif state.filter == "learn" then msg = "Nothing left to learn here."
        elseif lvl then
            local prof = levelProf()
            local p = prof and ns.char.professions[prof]
            if not p then msg = "Pick a profession above."
            elseif not ns.Leveling:HasRoute(prof) then msg = (p.name or "This profession") .. " levels by gathering, not crafting, so there's no crafting route."
            else msg = (p.name or "") .. " is already at " .. (p.skill or "?") .. ". Nothing left on this route." end
        else msg = "No recipes yet." end
        f.listEmpty:SetText("|cff9a9a9a" .. msg .. "|r")
        f.listEmpty:Show()
    else f.listEmpty:Hide() end

    -- right pane
    local showDetail = state.selected and self:FillDetail()
    f.detail:SetShown(showDetail and true or false)
    f.over:SetShown(not showDetail and not lvl)
    f.lvl:SetShown(not showDetail and lvl)
    if not showDetail then
        if lvl then self:FillLevel() else self:FillOverview() end
    end

    -- footer
    local s = ns.session
    f.foot:SetText(("Session %s |cff888888(%d crafts)|r"):format(ns.Profit(s.value - s.cost, true), s.crafts))
    f.health:SetText(ns.UI:PriceHealth())
    local moves, ready = #ns.Market:Moves(), ns.Market:ReadyCount()
    local bits = {}
    if moves > 0 then bits[#bits + 1] = "|cffff9933" .. moves .. (moves == 1 and " price move" or " price moves") .. "|r" end
    if ready > 0 then bits[#bits + 1] = ns.Good(ready .. (ready == 1 and " cooldown ready" or " cooldowns ready")) end
    local stale = ns.Recipes:StaleProfessions()
    if #stale > 0 then bits[#bits + 1] = "|cff80c8ffGame updated: open " .. table.concat(stale, ", ") .. " to refresh|r" end
    f.news.t:SetText(table.concat(bits, "   "))
    f.news:SetShown(#bits > 0)
end

-- refreshes are batched: prices and bags can change many times a second
local pending
function L:Dirty()
    if pending or not (f and f:IsShown()) then return end
    pending = true
    C_Timer.After(0.2, function() pending = false L:Refresh() end)
end

function L:Show()
    self:Build()
    f:Show()
    self:Refresh()
end

-- The ledger as your crafting window: this profession, every recipe you know
function L:OpenCrafting(profID)
    self:Build()
    self.crafting = true
    local wasOpen = f:IsShown()
    -- keep the recipe you were looking at if it belongs to this profession
    local selRec = state.selected and (state.selected.rec or ns.db.recipes[state.selected.id])
    if profID and ns.char.professions[profID] then
        if state.prof ~= profID and not (selRec and selRec.prof == profID) then state.selected = nil end
        state.prof = profID
        state.profChosen = true
    end
    -- opened from the ledger: stay on your filter; opened from the spellbook: every recipe
    if not wasOpen then
        state.filter = "known"
        state.offset = 0
    end
    f.blizz:Show()
    f:Show()
    self:Refresh()
end

-- The profession closed: close the crafting window without closing the profession again
function L:CloseCrafting()
    if not f then return end
    f.blizz:Hide()
    if self.crafting then
        self.crafting = false
        f:Hide()
    end
end

function L:Toggle()
    self:Build()
    if f:IsShown() then f:Hide() else self:Show() end
end

function L:OnLogin()
    ns.Shopping:OnChange(function() L:Dirty() if ns.Side then ns.Side:Dirty() end end)
    hooksecurefunc(ns.UI, "Refresh", function() L:Dirty() if ns.Side then ns.Side:Dirty() end end)
    hooksecurefunc(ns.UI, "ApplyTheme", function() L:ApplyTheme() if ns.Side then ns.Side:ApplyTheme() end ns.Shopping:StylePanel() end)
    ns.On("TRADE_SKILL_SHOW", function() C_Timer.After(0.8, function() L:Dirty() end) end)
    ns.On("TRADE_SKILL_CLOSE", function() L:Dirty() end)
    -- item names and farm spots fill in as the game loads item details (batched)
    ns.On("GET_ITEM_INFO_RECEIVED", function() L:Dirty() if ns.Side then ns.Side:Dirty() end end)
end
