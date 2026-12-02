-- Price history chart: a themed window with a line chart of daily auction prices
local _, ns = ...
local H = ns.Module("History")

local CW, CH = 500, 190         -- chart area
local fr, chart, lines, dots, itemID
local range = 30
local points = {}

local function dateText(day)
    return date("%b %d", day * 86400 + 43200)
end

local function build()
    if fr then return end
    fr = CreateFrame("Frame", "ArtisanLedgerHistory", UIParent)
    fr:SetSize(CW + 130, CH + 196)
    fr:SetPoint("CENTER", 0, 60)
    fr:SetFrameStrata("DIALOG")
    fr:SetToplevel(true)
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:EnableMouse(true)
    fr:RegisterForDrag("LeftButton")
    fr:SetScript("OnDragStart", fr.StartMoving)
    fr:SetScript("OnDragStop", fr.StopMovingOrSizing)
    fr:Hide()
    tinsert(UISpecialFrames, "ArtisanLedgerHistory")
    ns.Skin:Decorate(fr, { shadeTop = -46, shadeBottom = 14, shadeInset = 14, corner = 52 })

    fr.icon = fr:CreateTexture(nil, "OVERLAY")
    fr.icon:SetSize(24, 24)
    fr.icon:SetPoint("TOPLEFT", 40, -13)
    fr.title = fr:CreateFontString(nil, "OVERLAY")
    fr.title:SetPoint("LEFT", fr.icon, "RIGHT", 8, 0)
    local close = ns.UI.Button(fr, "X", 24, 24)
    close:SetPoint("TOPRIGHT", -38, -11)
    close:SetScript("OnClick", function() fr:Hide() end)

    -- range buttons
    fr.ranges = {}
    local prev
    for _, d in ipairs({ 7, 30, 90 }) do
        local b = ns.UI.Button(fr, d .. " days", 70, 22)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", 40, -56) end
        b:SetScript("OnClick", function() range = d H:Draw() end)
        b.days = d
        fr.ranges[#fr.ranges + 1] = b
        prev = b
    end
    fr.stats = ns.UI.Text(fr, 12)
    fr.stats:SetPoint("TOPLEFT", 40, -88)

    chart = CreateFrame("Frame", nil, fr)
    chart:SetSize(CW, CH)
    chart:SetPoint("TOPLEFT", 96, -116)
    chart.bg = chart:CreateTexture(nil, "BACKGROUND")
    chart.bg:SetAllPoints()
    chart.bg:SetColorTexture(0, 0, 0, 0.35)
    chart.grid = {}
    for i = 0, 4 do
        local g = chart:CreateTexture(nil, "BORDER")
        g:SetHeight(1)
        g:SetPoint("LEFT", chart, "BOTTOMLEFT", 0, CH * i / 4)
        g:SetPoint("RIGHT", chart, "BOTTOMRIGHT", 0, CH * i / 4)
        g:SetColorTexture(1, 1, 1, i == 0 and 0.25 or 0.08)
        local l = ns.UI.Text(fr, 10, "RIGHT")
        l:SetPoint("RIGHT", chart, "BOTTOMLEFT", -8, CH * i / 4)
        l:SetWidth(76)
        chart.grid[i] = l
    end
    chart.from = ns.UI.Text(fr, 10)
    chart.from:SetPoint("TOPLEFT", chart, "BOTTOMLEFT", 0, -6)
    chart.to = ns.UI.Text(fr, 10, "RIGHT")
    chart.to:SetPoint("TOPRIGHT", chart, "BOTTOMRIGHT", 0, -6)
    chart.avgLine = chart:CreateTexture(nil, "ARTWORK")
    chart.avgLine:SetHeight(1)
    chart.empty = ns.UI.Text(chart, 12, "CENTER")
    chart.empty:SetPoint("CENTER")
    chart.empty:SetWidth(CW - 40)
    chart.empty:SetWordWrap(true)

    -- hover marker
    chart.marker = chart:CreateTexture(nil, "OVERLAY")
    chart.marker:SetWidth(1)
    chart.marker:SetPoint("TOP") chart.marker:SetPoint("BOTTOM")
    chart.marker:SetColorTexture(1, 1, 1, 0.35)
    chart.marker:Hide()
    chart:EnableMouse(true)
    chart:SetScript("OnLeave", function() chart.marker:Hide() GameTooltip:Hide() end)
    chart:SetScript("OnUpdate", function(self)
        if not self:IsMouseOver() or #points == 0 then return end
        local x = GetCursorPosition() / self:GetEffectiveScale() - self:GetLeft()
        local best, bd
        for _, p in ipairs(points) do
            local d = math.abs(p.x - x)
            if not bd or d < bd then best, bd = p, d end
        end
        if best then
            self.marker:ClearAllPoints()
            self.marker:SetPoint("TOP", self, "TOPLEFT", best.x, 0)
            self.marker:SetPoint("BOTTOM", self, "BOTTOMLEFT", best.x, 0)
            self.marker:Show()
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:AddLine(dateText(best.day), 1, 1, 1)
            GameTooltip:AddLine(ns.Money(best.price), 1, 1, 1)
            GameTooltip:Show()
        end
    end)

    fr.note = ns.UI.Text(fr, 10)
    fr.note:SetPoint("BOTTOMLEFT", 40, 22)
    fr.note:SetText("|cff8a8a8aOne point per day: the lowest market price the ledger saw that day (full scans and your AH searches).|r")

    lines, dots = {}, {}
end

local function theme()
    local t = ns.UI.theme or ns.Themes.list.Default
    ns.Skin:Apply(fr, t, ns.UI.themeKey)
    ns.UI.SetFont(fr.title, t.font, math.min(t.titleSize, 18), "OUTLINE")
    fr.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    for _, b in ipairs(fr.ranges) do b.selected = (b.days == range) ns.UI:StyleButton(b) end
    return t
end

local function line(i)
    local l = lines[i]
    if not l then
        l = chart:CreateLine(nil, "ARTWORK")
        l:SetThickness(2)
        lines[i] = l
    end
    return l
end

local function dot(i)
    local d = dots[i]
    if not d then
        d = chart:CreateTexture(nil, "OVERLAY")
        d:SetTexture("Interface\\AddOns\\ArtisanLedger\\Media\\FX\\glow")
        d:SetBlendMode("ADD")
        d:SetSize(12, 12)
        dots[i] = d
    end
    return d
end

function H:Draw()
    if not fr or not itemID then return end
    local t = theme()
    local name, _, quality, icon = ns.ItemInfo(itemID)
    fr.icon:SetTexture(icon or 134400)
    fr.title:SetText(name or ("Item " .. itemID))

    for _, l in ipairs(lines) do l:Hide() end
    for _, d in ipairs(dots) do d:Hide() end
    wipe(points)

    local list = ns.Prices:History(itemID, range)
    local now, avg, change, total = ns.Prices:Trend(itemID)
    fr.stats:SetText(("Now %s   7-day avg %s %s   Days recorded %d"):format(
        ns.Money(now), ns.Money(avg), ns.Change(change), total or 0))

    if #list < 2 then
        chart.empty:SetText("Not enough history yet.\nThe ledger saves one price per day whenever you scan the auction house or search for this item.")
        chart.empty:Show()
        for i = 0, 4 do chart.grid[i]:SetText("") end
        chart.from:SetText("") chart.to:SetText("")
        chart.avgLine:Hide()
        return
    end
    chart.empty:Hide()

    local lo, hi, sum = math.huge, 0, 0
    for _, p in ipairs(list) do lo = math.min(lo, p[2]) hi = math.max(hi, p[2]) sum = sum + p[2] end
    local pad = math.max((hi - lo) * 0.12, hi * 0.02, 1)
    lo, hi = math.max(0, lo - pad), hi + pad
    local d0 = ns.Prices.Today() - range + 1
    local d1 = ns.Prices.Today()
    local function X(day) return (day - d0) / math.max(1, d1 - d0) * CW end
    local function Y(price) return (price - lo) / (hi - lo) * CH end

    for i = 0, 4 do chart.grid[i]:SetText(ns.Money(lo + (hi - lo) * i / 4, true)) chart.grid[i]:SetTextColor(0.7, 0.7, 0.7) end
    chart.from:SetText("|cffaaaaaa" .. dateText(d0) .. "|r")
    chart.to:SetText("|cffaaaaaa" .. dateText(d1) .. "|r")

    local c = t.titleColor
    local avgAll = sum / #list
    chart.avgLine:ClearAllPoints()
    chart.avgLine:SetPoint("LEFT", chart, "BOTTOMLEFT", 0, Y(avgAll))
    chart.avgLine:SetPoint("RIGHT", chart, "BOTTOMRIGHT", 0, Y(avgAll))
    chart.avgLine:SetColorTexture(c[1], c[2], c[3], 0.3)
    chart.avgLine:Show()

    for i, p in ipairs(list) do
        local x, y = X(p[1]), Y(p[2])
        points[#points + 1] = { x = x, day = p[1], price = p[2] }
        local d = dot(i)
        d:ClearAllPoints()
        d:SetPoint("CENTER", chart, "BOTTOMLEFT", x, y)
        d:SetVertexColor(c[1], c[2], c[3])
        d:Show()
        if i > 1 then
            local px, py = X(list[i - 1][1]), Y(list[i - 1][2])
            local l = line(i - 1)
            l:SetStartPoint("BOTTOMLEFT", chart, px, py)
            l:SetEndPoint("BOTTOMLEFT", chart, x, y)
            l:SetColorTexture(c[1], c[2], c[3], 0.9)
            l:Show()
        end
    end
end

function H:Show(id)
    if not id then return end
    build()
    itemID = id
    fr:Show()
    self:Draw()
end

function H:ApplyTheme()
    if fr and fr:IsShown() then self:Draw() end
end
