-- Slim panel beside your profession window. It only sits next to Blizzard's window (anchored to
-- it) and reads which recipe you clicked; it never changes or closes that window.
--   This recipe  : cost, sells for, profit, which materials you have, Craft and Add to list
--   Best to craft: your money-makers (click one to show it at the top)
--   Worth learning, and your shopping list
local _, ns = ...
local S = ns.Module("Side")

local WID = 300
local p
local shown = { recipe = nil }

local function text(parent, size, justify) return ns.UI.Text(parent, size, justify) end
local function button(parent, label, w, h) return ns.UI.Button(parent, label, w, h) end

local function header(label)
    local h = CreateFrame("Frame", nil, p)
    h:SetSize(WID - 12, 24)
    h.bg = h:CreateTexture(nil, "BACKGROUND") h.bg:SetAllPoints()
    h.line = h:CreateTexture(nil, "ARTWORK") h.line:SetPoint("BOTTOMLEFT") h.line:SetPoint("BOTTOMRIGHT") h.line:SetHeight(1)
    h.label = text(h, 13) h.label:SetPoint("LEFT", 8, 0) h.label:SetText(label)
    h.right = text(h, 10, "RIGHT") h.right:SetPoint("RIGHT", -8, 0)
    p.headers[#p.headers + 1] = h
    return h
end

local function line(h, twoLine)
    local r = CreateFrame("Button", nil, p)
    r:SetSize(WID - 12, h or 20)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT") r.hl:SetAllPoints() r.hl:SetColorTexture(1, 1, 1, 0.07)
    r.l = text(r, 12) r.l:SetPoint("LEFT", 8, twoLine and 6 or 0) r.l:SetPoint("RIGHT", -96, twoLine and 6 or 0)
    r.r = text(r, 12, "RIGHT") r.r:SetPoint("RIGHT", -44, twoLine and 6 or 0) r.r:SetWidth(80)
    r.x = text(r, 11, "RIGHT") r.x:SetPoint("RIGHT", -8, twoLine and 6 or 0) r.x:SetWidth(34)
    if twoLine then r.sub = text(r, 10) r.sub:SetPoint("LEFT", 8, -8) r.sub:SetPoint("RIGHT", -8, -8) end
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- shift-click: search the AH for the row's item (or link it); a plain click does the row's own thing
    r:SetScript("OnClick", function(self, mouse)
        if IsModifiedClick("CHATLINK") and self.item then ns.UI:ItemShiftClick(self.item) return end
        if self.onClick then self:onClick(mouse) end
    end)
    return r
end

function S:Build()
    if p then return end
    p = CreateFrame("Frame", "ArtisanLedgerSide", UIParent)
    p:SetSize(WID, 560)
    p:SetFrameStrata("MEDIUM")
    p:SetClampedToScreen(true)
    p.headers = {}
    ns.Skin:Decorate(p, { noArt = true, noCorners = true })
    p.title = text(p, 15) p.title:SetPoint("TOPLEFT", 12, -10) p.title:SetText("Ledger")
    p.open = button(p, "Open ledger", 92, 20) p.open:SetPoint("TOPRIGHT", -8, -7) p.open.kind = "ghost"
    p.open:SetScript("OnClick", function() ns.Ledger:Show() end)
    p.session = text(p, 10) p.session:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -3)

    local y = -44
    local function place(fr, h) fr:SetPoint("TOPLEFT", 6, y) y = y - h end

    p.hRecipe = header("This recipe") place(p.hRecipe, 26)
    p.rName = text(p, 13) p.rName:SetPoint("TOPLEFT", 14, y - 2) p.rName:SetPoint("RIGHT", -10, 0) y = y - 20
    p.sum = {}
    for i = 1, 3 do local r = line(18) place(r, 18) p.sum[i] = r end
    p.mats = {}
    for i = 1, 4 do
        local r = line(18) place(r, 18)
        r:SetScript("OnEnter", function(self)
            if not self.id then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetItemByID(self.id)
            local info = ns.Materials:Info(self.id)
            if info.where then GameTooltip:AddLine(" ") GameTooltip:AddLine(info.label .. ": " .. info.where, 0.9, 0.9, 0.9, true) end
            GameTooltip:Show()
        end)
        p.mats[i] = r
    end
    y = y - 4
    p.craft1 = button(p, "Craft 1", 80, 22) p.craft1:SetPoint("TOPLEFT", 12, y)
    p.craft1:SetScript("OnClick", function() S:Craft(1) end)
    p.craftAll = button(p, "Craft all", 96, 22) p.craftAll:SetPoint("LEFT", p.craft1, "RIGHT", 6, 0)
    p.craftAll:SetScript("OnClick", function() S:Craft(true) end)
    p.add = button(p, "+ List", 70, 22) p.add:SetPoint("LEFT", p.craftAll, "RIGHT", 6, 0) p.add.kind = "ghost"
    p.add:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Add one craft's materials to your shopping list", 1, 1, 1, true)
        GameTooltip:AddLine("Click again for more. Shift-click adds five.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    p.add:HookScript("OnLeave", function() GameTooltip:Hide() end)
    p.add:SetScript("OnClick", function() if shown.recipe then ns.Shopping:AddRecipe(shown.recipe, IsShiftKeyDown() and 5 or 1) end end)
    y = y - 32

    p.hBest = header("Best to craft now") place(p.hBest, 26)
    p.best = {}
    for i = 1, 5 do
        local r = line(20) place(r, 20)
        r.onClick = function(self) if self.id then S:SetRecipe(self.id, true) end end
        r:SetScript("OnEnter", function(self)
            if not self.id then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("Click to see it at the top of this panel", 0.5, 0.8, 1)
            GameTooltip:Show()
        end)
        p.best[i] = r
    end
    y = y - 4
    p.hLearn = header("Worth learning") place(p.hLearn, 26)
    p.learn = {}
    for i = 1, 3 do local r = line(32, true) place(r, 32) p.learn[i] = r end
    y = y - 4
    p.hShop = header("Shopping list") place(p.hShop, 26)
    p.shop = {}
    for i = 1, 4 do local r = line(18) place(r, 18) p.shop[i] = r end
    p.shopEmpty = text(p, 10) p.shopEmpty:SetPoint("TOPLEFT", 14, y + 4 * 18 - 2) p.shopEmpty:SetPoint("RIGHT", -10, 0)
    p.shopEmpty:SetWordWrap(true)
    p:SetHeight(-y + 10)
    p:Hide()
    self:ApplyTheme()
end

function S:ApplyTheme()
    if not p then return end
    local t = ns.UI.theme or ns.Themes.list.Default
    ns.Skin:Apply(p, t, ns.UI.themeKey)
    p.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    for _, h in ipairs(p.headers) do
        h.bg:SetColorTexture(t.accent[1] * 0.35, t.accent[2] * 0.35, t.accent[3] * 0.35, 0.8)
        h.line:SetColorTexture(t.border[1], t.border[2], t.border[3], 0.6)
        h.label:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    end
end

local function host()
    return (ProfessionsFrame and ProfessionsFrame:IsShown() and ProfessionsFrame)
        or (TradeSkillFrame and TradeSkillFrame:IsShown() and TradeSkillFrame)
end

-- Open beside the profession window (anchored to it, so it follows when you move it)
function S:Open(h)
    self:Build()
    h = h or host()
    p:ClearAllPoints()
    if h then
        -- clear of the profession tabs that hang off Blizzard's window
        p:SetPoint("TOPLEFT", h, "TOPRIGHT", (ProfessionsFrame and h == ProfessionsFrame) and 44 or 8, 0)
    else
        p:SetPoint("RIGHT", UIParent, "RIGHT", -60, 0)
    end
    p:Show()
    self:Refresh()
end

function S:Close() if p then p:Hide() end end
function S:IsShown() return p and p:IsShown() end

-- The recipe you clicked in Blizzard's list (or in "Best to craft")
function S:SetRecipe(recipeID, fromPanel)
    if not recipeID then return end
    if not ns.db.recipes[recipeID] and ns.Recipes.ReadRecipe then
        pcall(ns.Recipes.ReadRecipe, ns.Recipes, recipeID, ns.Recipes.currentProfession)
    end
    shown.recipe = recipeID
    shown.fromPanel = fromPanel
    self:Refresh()
end

function S:Craft(count)
    local id = shown.recipe
    if id then ns.UI:Craft({ id = id, rec = ns.db.recipes[id] }, count) end
end

local function money(v) return ns.Money(v, false, true) end

function S:Refresh()
    if not (p and p:IsShown() and ns.char) then return end
    local s = ns.session
    p.session:SetText("Session " .. ns.Profit(s.value - s.cost, true) .. " |cff888888(" .. s.crafts .. ")|r")

    -- this recipe
    local id = shown.recipe
    local rec = id and ns.db.recipes[id]
    if rec then
        local est = ns.Recipes:Estimate(id) or {}
        local _, _, q = ns.ItemInfo(rec.out or 0)
        local qc = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        p.rName:SetText((qc and qc.hex or "|cffffffff") .. (rec.n or "?") .. "|r")
        local rows = {
            { "Costs you", est.cost and money(est.cost) or "|cffff9933?|r" },
            { "Sells for" .. (est.valueSource == "ah" and " |cff777777(AH, after cut)|r" or est.valueSource and (" |cff777777(" .. est.valueSource .. ")|r") or ""), est.value and money(est.value) or "|cffff9933?|r" },
            { "Profit", ns.Profit(est.profit, true) },
        }
        for i, r in ipairs(p.sum) do
            r.l:SetText("|cffc8c8c8" .. rows[i][1] .. "|r") r.r:SetText(rows[i][2]) r.x:SetText("") r:Show()
        end
        for i, r in ipairs(p.mats) do
            local part = rec.r and rec.r[i]
            if part then
                local have = ns.Bank:Have(part.id)
                r.id = part.id r.item = part.id
                r.l:SetText((ns.ItemInfo(part.id) or ("Item " .. part.id)) .. " |cffaaaaaax" .. part.q .. "|r")
                r.r:SetText((have >= part.q and ns.GoodHex() or "|cffff9933") .. "have " .. have .. "|r")
                local info = ns.Materials:Info(part.id)
                r.x:SetText(have >= part.q and "" or ("|cff9a9a9a" .. (info.label == "Unknown" and "" or info.label:sub(1, 6)) .. "|r"))
                r:Show()
            else r.id = nil r.item = nil r:Hide() end
        end
        local open = ns.Recipes.currentProfession == rec.prof
        local n = open and ns.UI.Craftable(id) or 0
        p.craft1.disabled = not (n > 0) or nil
        p.craft1.label:SetText(rec.out and "Craft 1" or "Enchant")
        p.craftAll.disabled = not (rec.out and n > 1) or nil
        p.craftAll.label:SetText(n > 1 and ("Craft all " .. n) or "Craft all")
        for _, b in ipairs({ p.craft1, p.craftAll, p.add }) do ns.UI:StyleButton(b) b:Show() end
        if not rec.out then p.craftAll:Hide() end
        local onList = ns.Shopping:RecipeCrafts(id)
        p.hRecipe.right:SetText(onList and ("|cffffd100on list x" .. onList .. "|r") or "")
    else
        p.rName:SetText("|cff9a9a9aClick a recipe in the profession window|r")
        for _, r in ipairs(p.sum) do r:Hide() end
        for _, r in ipairs(p.mats) do r:Hide() end
        for _, b in ipairs({ p.craft1, p.craftAll, p.add }) do b:Hide() end
        p.hRecipe.right:SetText("")
    end

    -- best to craft (for the open profession)
    local L = ns.Ledger
    local saved = L.state.prof
    L.state.prof = ns.Recipes.currentProfession or saved
    local best = L:BestNow(#p.best)
    local learn = L:WorthLearning(#p.learn)
    L.state.prof = saved
    for i, r in ipairs(p.best) do
        local e = best[i]
        r.id = e and e.id
        r.item = e and e.rec.out
        if e then
            r.l:SetText(e.rec.n) r.r:SetText(ns.Profit(e.est.profit, true))
            r.x:SetText(e.can > 0 and ns.Good("x" .. e.can) or "|cff6f6f6f-|r")
            r:Show()
        else r:Hide() end
    end
    p.hBest.right:SetText(#best == 0 and "|cff9a9a9ascan the AH first|r" or "profit   make")
    for i, r in ipairs(p.learn) do
        local e = learn[i]
        r.item = e and e.rec.out
        if e then
            r.l:SetText(e.rec.n) r.r:SetText(ns.Profit(e.est.profit, true)) r.x:SetText("")
            local short, where = L.SourceShort(e.rec)
            r.sub:SetText("|cffff9933" .. short .. (where and (": " .. where) or "") .. "|r")
            r:Show()
        else r:Hide() end
    end

    -- shopping list
    local list, total, toBuy = ns.Shopping:Needs()
    p.hShop.right:SetText(#list == 0 and "" or (toBuy > 0 and (toBuy .. " to buy, " .. money(total)) or ns.Good("all here")))
    for i, r in ipairs(p.shop) do
        local e = list[i]
        r.item = e and e.id
        if e then
            r.l:SetText(e.name)
            r.r:SetText((e.buy == 0 and ns.GoodHex() or "|cffff9933") .. e.have .. "/" .. e.need .. "|r")
            r.x:SetText("")
            r:Show()
        else r:Hide() end
    end
    p.shopEmpty:SetText(#list == 0 and "|cff9a9a9aEmpty: use + List above to add a recipe's materials.|r" or "")
end

local pending
function S:Dirty()
    if pending or not (p and p:IsShown()) then return end
    pending = true
    C_Timer.After(0.2, function() pending = false S:Refresh() end)
end
