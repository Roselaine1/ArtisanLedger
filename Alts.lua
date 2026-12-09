-- Alt tracking. Every character you log in is kept in one account-wide table (by realm and name)
-- with a snapshot of its level, gold, zone, bags and bank, refreshed while you play it. From any
-- character you can then see what all of them have and know:
--   * item tooltips: how many of an item each character holds (bags and bank)
--   * the shopping list: what your alts already have
--   * recipes: which of your characters know them
--   * a Characters window: everyone's level, gold, professions and when you last played them
local _, ns = ...
local A = ns.Module("Alts")

------------------------------------------------------------------------
-- Snapshots of the character you're playing
------------------------------------------------------------------------
local function snapshot()
    local c = ns.char
    if not c then return end
    local lvl = UnitLevel and UnitLevel("player")
    if ns.Readable(lvl) and lvl and lvl > 0 then c.level = lvl end
    if GetMoney then c.money = GetMoney() end
    local fac = UnitFactionGroup and UnitFactionGroup("player")
    if ns.Readable(fac) and fac then c.faction = fac end
    local zone = GetRealZoneText and GetRealZoneText()
    if ns.Readable(zone) and zone and zone ~= "" then c.zone = zone end
    c.lastSeen = time()
end
A.Snapshot = snapshot

-- Your bags (0-4 and the reagent bag)
function A:ScanBags()
    local c = ns.char
    if not (c and C_Container) then return end
    local items = {}
    for bag = 0, 5 do
        local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
        if ok and n and n > 0 then
            for slot = 1, n do
                local ok2, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
                if ok2 and info and info.itemID then items[info.itemID] = (items[info.itemID] or 0) + (info.stackCount or 1) end
            end
        end
    end
    c.bags = { items = items, t = time() }
end

local bagPending
ns.On("BAG_UPDATE_DELAYED", function()
    if bagPending then return end
    bagPending = true
    C_Timer.After(1, function() bagPending = false A:ScanBags() end)
end)
for _, ev in ipairs({ "PLAYER_MONEY", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA", "PLAYER_LOGOUT" }) do
    ns.On(ev, function() snapshot() end)
end

function A:OnLogin()
    snapshot()
    C_Timer.After(2, function() A:ScanBags() end)
end

------------------------------------------------------------------------
-- Questions about all your characters
------------------------------------------------------------------------
function A:Characters()
    local list = {}
    for key, c in pairs(ns.db.characters) do
        if type(c) == "table" and c.name then list[#list + 1] = c end
    end
    table.sort(list, function(a, b)
        if a == ns.char then return true end
        if b == ns.char then return false end
        if (a.realm or "") ~= (b.realm or "") then return (a.realm or "") < (b.realm or "") end
        return (a.name or "") < (b.name or "")
    end)
    return list
end

-- How many of an item each character holds. The character you're on is counted live.
-- Returns { {c, bags, bank, total}, ... }, grand total, total on other characters
function A:Counts(itemID)
    local out, all, others = {}, 0, 0
    for _, c in ipairs(self:Characters()) do
        local bags, bank
        if c == ns.char then
            bags, bank = ns.Bank:Bags(itemID), ns.Bank:Count(itemID, c)
        else
            bags = c.bags and c.bags.items and c.bags.items[itemID] or 0
            bank = c.bank and c.bank.items and c.bank.items[itemID] or 0
        end
        local total = bags + bank
        if total > 0 then
            out[#out + 1] = { c = c, bags = bags, bank = bank, total = total }
            all = all + total
            if c ~= ns.char then others = others + total end
        end
    end
    return out, all, others
end

-- Which of your characters know a recipe (matched by recipe ID, or by name across professions)
function A:KnownBy(recipeID, exceptYou)
    local rec = ns.db.recipes[recipeID]
    local norm = rec and rec.n and rec.n:lower():gsub("[^%w]", "")
    local who = {}
    for _, c in ipairs(self:Characters()) do
        if not (exceptYou and c == ns.char) then
            local knows = false
            for _, p in pairs(c.professions or {}) do
                if p.known and p.known[recipeID] then knows = true break end
                if norm and p.known then
                    for id in pairs(p.known) do
                        local r = ns.db.recipes[id]
                        if r and r.n and r.n:lower():gsub("[^%w]", "") == norm then knows = true break end
                    end
                end
                if knows then break end
            end
            if knows then who[#who + 1] = c end
        end
    end
    return who
end

function A:ColoredName(c)
    local col = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    local hex = col and col.colorStr and ("|c" .. col.colorStr) or "|cffffffff"
    return hex .. (c.fullName or c.name or "?") .. "|r"
end

function A:Names(list, max)
    local parts = {}
    for i = 1, math.min(max or 3, #list) do parts[i] = self:ColoredName(list[i]) end
    if #list > (max or 3) then parts[#parts + 1] = "+" .. (#list - (max or 3)) end
    return table.concat(parts, ", ")
end

local function ago(t)
    if not t then return "never" end
    local d = time() - t
    if d < 3600 then return "just now" end
    if d < 86400 then return math.floor(d / 3600) .. "h ago" end
    return math.floor(d / 86400) .. "d ago"
end
A.Ago = ago

-- Item tooltip: who holds how many
function A:AddTooltip(tooltip, itemID)
    if ns.db.settings.altTooltip == false then return end
    local list, all = self:Counts(itemID)
    if all == 0 or (#list == 1 and list[1].c == ns.char) then return end
    tooltip:AddLine(" ")
    tooltip:AddDoubleLine("|cffd9a441Your characters|r", "|cffffffff" .. all .. " total|r")
    for _, e in ipairs(list) do
        local where = {}
        if e.bags > 0 then where[#where + 1] = "bags " .. e.bags end
        if e.bank > 0 then where[#where + 1] = "bank " .. e.bank end
        tooltip:AddDoubleLine("  " .. self:ColoredName(e.c), e.total .. " |cff9a9a9a(" .. table.concat(where, ", ") .. ")|r", 1, 1, 1, 1, 1, 1)
    end
end

function A:Forget(c)
    for k, v in pairs(ns.db.characters) do
        if v == c then ns.db.characters[k] = nil end
    end
    if ns.viewChar == c then ns.viewChar = nil end
end

------------------------------------------------------------------------
-- Characters window
------------------------------------------------------------------------
local win
local ROWS = 10

function A:Build()
    if win then return end
    local UI = ns.UI
    win = CreateFrame("Frame", "ArtisanLedgerAlts", UIParent)
    win:SetSize(720, 92 + ROWS * 34 + 40)
    win:SetPoint("CENTER")
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    tinsert(UISpecialFrames, "ArtisanLedgerAlts")
    ns.Skin:Decorate(win, { noArt = true, noCorners = true })
    win.title = UI.Text(win, 17) win.title:SetPoint("TOPLEFT", 16, -14) win.title:SetText("Your characters")
    win.total = UI.Text(win, 12, "RIGHT") win.total:SetPoint("TOPRIGHT", -44, -18)
    win.close = UI.Button(win, "X", 22, 22) win.close:SetPoint("TOPRIGHT", -10, -10)
    win.close:SetScript("OnClick", function() win:Hide() end)
    local heads = { { "Character", 16 }, { "Level", 200 }, { "Gold", 250 }, { "Professions", 370 }, { "Last played", 640 } }
    for _, h in ipairs(heads) do
        local t = UI.Text(win, 11) t:SetPoint("TOPLEFT", h[2], -52) t:SetText(h[1])
        win[h[1]] = t
    end
    win.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, win)
        r:SetSize(696, 32)
        r:SetPoint("TOPLEFT", 12, -70 - (i - 1) * 34)
        r.bg = r:CreateTexture(nil, "BACKGROUND") r.bg:SetAllPoints()
        r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT") r.hl:SetAllPoints() r.hl:SetColorTexture(1, 1, 1, 0.08)
        r.name = UI.Text(r, 13) r.name:SetPoint("TOPLEFT", 4, -3)
        r.realm = UI.Text(r, 10) r.realm:SetPoint("TOPLEFT", 4, -18)
        r.level = UI.Text(r, 13) r.level:SetPoint("LEFT", 188, 0)
        r.gold = UI.Text(r, 12) r.gold:SetPoint("LEFT", 238, 0)
        r.profs = UI.Text(r, 11) r.profs:SetPoint("LEFT", 358, 0) r.profs:SetWidth(260)
        r.seen = UI.Text(r, 11) r.seen:SetPoint("LEFT", 628, 0)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", function(self, mouse)
            local c = self.c
            if not c then return end
            if mouse == "RightButton" and c ~= ns.char then
                ns.Options:Confirm(("Forget %s?\n\nTheir saved professions, bags, bank and crafts are removed. Logging in on them again starts fresh."):format(c.name or "this character"), function()
                    A:Forget(c) A:Refresh()
                end)
                return
            end
            -- open the classic ledger on this character
            ns.viewChar = (c ~= ns.char) and c or nil
            if not (ArtisanLedgerFrame and ArtisanLedgerFrame:IsShown()) then ns.UI:Toggle() end
            ns.UI:Refresh()
        end)
        r:SetScript("OnEnter", function(self)
            local c = self.c
            if not c then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(A:ColoredName(c) .. " |cff9a9a9a" .. (c.realm or "") .. "|r")
            if c.zone then GameTooltip:AddLine("Last seen in " .. c.zone, 0.8, 0.8, 0.8) end
            GameTooltip:AddDoubleLine("Bags recorded", ago(c.bags and c.bags.t), 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("Bank recorded", c.bank and ago(c.bank.t) or "visit the bank on them once", 0.8, 0.8, 0.8, 1, 1, 1)
            local t = c.totals
            if t and t.crafts > 0 then GameTooltip:AddDoubleLine("Crafting profit, all time", ns.Profit(t.value - t.cost), 0.8, 0.8, 0.8, 1, 1, 1) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Click: open their ledger", 0.5, 0.8, 1)
            if c ~= ns.char then GameTooltip:AddLine("Right-click: forget this character", 0.5, 0.8, 1) end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        win.rows[i] = r
    end
    win.note = UI.Text(win, 10) win.note:SetPoint("BOTTOMLEFT", 16, 14)
    win.note:SetText("|cff9a9a9aEach character's data is saved for the whole account and refreshed whenever you play them.|r")
    win:Hide()
end

function A:Refresh()
    if not (win and win:IsShown()) then return end
    local t = ns.UI.theme or ns.Themes.list.Default
    ns.Skin:Apply(win, t, ns.UI.themeKey)
    win.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    for _, h in ipairs({ "Character", "Level", "Gold", "Professions", "Last played" }) do win[h]:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3]) end
    local list = self:Characters()
    local gold = 0
    for _, c in ipairs(list) do gold = gold + (c.money or 0) end
    win.total:SetText(#list .. " characters   " .. ns.Money(gold, false, true) .. " in total")
    for i, r in ipairs(win.rows) do
        local c = list[i]
        r.c = c
        if c then
            r.name:SetText(self:ColoredName(c) .. (c == ns.char and " |cff9a9a9a(you)|r" or ""))
            r.realm:SetText("|cff9a9a9a" .. (c.realm or "") .. (c.faction and ("  " .. c.faction) or "") .. "|r")
            r.level:SetText(c.level and tostring(c.level) or "|cff6f6f6f?|r")
            r.gold:SetText(c.money and ns.Money(c.money, false, true) or "|cff6f6f6f?|r")
            local profs = {}
            for _, p in pairs(c.professions or {}) do profs[#profs + 1] = (p.name or "?") .. " |cffffd100" .. (p.skill or "?") .. "|r" end
            table.sort(profs)
            r.profs:SetText(#profs > 0 and table.concat(profs, "   ") or "|cff6f6f6fnone seen yet|r")
            r.seen:SetText(c == ns.char and ns.Good("now") or ("|cff9a9a9a" .. ago(c.lastSeen) .. "|r"))
            r:Show()
        else r:Hide() end
    end
end

function A:Toggle()
    self:Build()
    if win:IsShown() then win:Hide() else win:Show() self:Refresh() end
end
