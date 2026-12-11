-- Trends: price graphs for everything you craft or craft with.
-- Left: your items, biggest moves first. Right: a graph of the price (3 days hourly, or 30 / 120
-- days daily) with the listed quantity as bars underneath, the numbers that matter, and a plain
-- buy / sell signal. Hover the graph for the value at any point.
local _, ns = ...
local Trends = ns.Module("Trends")

local W, H = 760, 500
local LIST_W = 270
local ROWS = 15
local ROW_H = 22
local GW, GH = 430, 210 -- graph size
local DAY = 86400

local f
local state = { filter = "crafts", period = 30, offset = 0, search = "", selected = nil }

local function M(c) return ns.Money(c, true, true) end

------------------------------------------------------------------------
-- Data
------------------------------------------------------------------------
-- Every point to draw for the period: { t (seconds), price }, and quantity bars { t, qty }
function Trends:Series(itemID, period)
    local pts, bars = {}, {}
    if period == 3 then
        for _, h in ipairs(ns.Prices:Hourly(itemID, 72)) do pts[#pts + 1] = { h[1] * 3600, h[2] } end
    else
        for _, d in ipairs(ns.Prices:History(itemID, period)) do pts[#pts + 1] = { d[1] * DAY, d[2] } end
    end
    local from = time() - period * DAY
    for d, q in pairs(ns.Prices:QtyHistory(itemID)) do
        if d * DAY >= from - DAY then bars[#bars + 1] = { d * DAY, q } end
    end
    table.sort(bars, function(a, b) return a[1] < b[1] end)
    return pts, bars
end

-- The numbers under the graph
function Trends:Stats(itemID)
    local s = {}
    local month = ns.Prices:History(itemID, 30)
    s.days = #month
    if #month == 0 then return s end
    s.now = (ns.db.prices.ah[itemID] or {}).unit or month[#month][2]
    local sum, lo, hi = 0, nil, nil
    for _, d in ipairs(month) do
        sum = sum + d[2]
        lo = (not lo or d[2] < lo) and d[2] or lo
        hi = (not hi or d[2] > hi) and d[2] or hi
    end
    s.avg30, s.low30, s.high30 = sum / #month, lo, hi
    local _, avg7, change7 = ns.Prices:Trend(itemID)
    s.avg7, s.change7 = avg7, change7
    -- 24 hours: the hourly series, else yesterday's low
    local hourly = ns.Prices:Hourly(itemID, 30)
    local dayAgo
    for _, h in ipairs(hourly) do if h[1] * 3600 <= time() - DAY + 3600 then dayAgo = h[2] end end
    if not dayAgo and #month >= 2 then dayAgo = month[#month - 1][2] end
    if dayAgo and dayAgo > 0 then s.change24 = (s.now - dayAgo) / dayAgo end
    local q = ns.Prices:QtyHistory(itemID)
    s.listed = q[ns.Prices.Today()]
    local sup = ns.Market and ns.Market:Supply(itemID)
    s.perDay = sup and sup.perDay
    -- signal: where today sits against the 30-day average
    if s.days >= 5 and s.avg30 > 0 then
        local r = (s.now - s.avg30) / s.avg30
        if r <= -0.2 then s.signal, s.ratio = "buy", r
        elseif r >= 0.2 then s.signal, s.ratio = "sell", r end
    end
    return s
end

-- The items on the left, biggest moves first
-- What your characters can make: [itemID] = character name (this character first)
function Trends:MyCrafts()
    local mine = {}
    local function add(c)
        for _, p in pairs(c.professions or {}) do
            for rid in pairs(p.known or {}) do
                local r = ns.db.recipes[rid]
                if r and r.out and not mine[r.out] then mine[r.out] = c.fullName or c.name or "?" end
            end
        end
    end
    if ns.char then add(ns.char) end
    for _, c in pairs(ns.db.characters or {}) do if type(c) == "table" and c ~= ns.char then add(c) end end
    return mine
end

function Trends:Items()
    local out, outputs = {}, {}
    for _, r in pairs(ns.db.recipes) do if r.out then outputs[r.out] = true end end
    local mine = self:MyCrafts()
    local q = (state.search or ""):lower()
    for id, h in pairs(ns.db.prices.history) do
        local n = 0 for _ in pairs(h) do n = n + 1 if n >= 2 then break end end
        if n >= 2 then
            local name = ns.ItemInfo(id) or ("item " .. id)
            local okFilter = state.filter == "moves" or (state.filter == "crafts" and mine[id]) or (state.filter == "mats" and not outputs[id])
                or (state.filter == "signals")
            if okFilter and (q == "" or name:lower():find(q, 1, true)) then
                local _, _, change = ns.Prices:Trend(id)
                local e = { id = id, name = name, change = change or 0, mine = mine[id] }
                if state.filter == "signals" then
                    local st = self:Stats(id)
                    if st.signal then e.signal, e.change = st.signal, st.ratio out[#out + 1] = e end
                else
                    out[#out + 1] = e
                end
            end
        end
    end
    -- what you can make first, then the biggest moves
    table.sort(out, function(a, b)
        if (a.mine ~= nil) ~= (b.mine ~= nil) then return a.mine ~= nil end
        local x, y = math.abs(a.change), math.abs(b.change)
        if x ~= y then return x > y end
        return a.name < b.name
    end)
    return out
end

------------------------------------------------------------------------
-- Graph drawing
------------------------------------------------------------------------
local function line(g, i)
    g.lines = g.lines or {}
    local l = g.lines[i]
    if not l then
        if g.canvas.CreateLine then
            l = g.canvas:CreateLine(nil, "ARTWORK")
            l:SetThickness(2)
        else
            l = g.canvas:CreateTexture(nil, "ARTWORK") -- no lines in this client: dots
            l:SetSize(3, 3)
        end
        g.lines[i] = l
    end
    return l
end

local function tex(g, list, i, layer)
    g[list] = g[list] or {}
    local t = g[list][i]
    if not t then t = g.canvas:CreateTexture(nil, layer or "BACKGROUND") g[list][i] = t end
    return t
end

local function placeLine(g, l, x1, y1, x2, y2)
    if l.SetStartPoint then
        l:SetStartPoint("BOTTOMLEFT", g.canvas, x1, y1)
        l:SetEndPoint("BOTTOMLEFT", g.canvas, x2, y2)
    else
        l:ClearAllPoints() l:SetPoint("CENTER", g.canvas, "BOTTOMLEFT", x2, y2)
    end
    l:Show()
end

function Trends:Draw(itemID)
    local g = f.graph
    for _, k in ipairs({ "lines", "bars", "grid", "avgs" }) do for _, x in ipairs(g[k] or {}) do x:Hide() end end
    for _, fs in ipairs(g.labels or {}) do fs:SetText("") end
    g.pts = nil
    local pts, bars = self:Series(itemID, state.period)
    if #pts == 0 then
        g.empty:SetText("No prices yet for this period.\nEach auction house scan adds a point.")
        g.empty:Show()
        return
    end
    g.empty:Hide()
    local t0 = time() - state.period * DAY
    if state.period == 3 then t0 = math.min(t0, pts[1][1]) end
    t0 = math.min(t0, pts[1][1])
    local t1 = math.max(time(), pts[#pts][1])
    local lo, hi = pts[1][2], pts[1][2]
    for _, p in ipairs(pts) do lo, hi = math.min(lo, p[2]), math.max(hi, p[2]) end
    local pad = (hi - lo) * 0.12
    if pad == 0 then pad = math.max(1, hi * 0.1) end
    lo, hi = math.max(0, lo - pad), hi + pad
    local function X(t) return (t - t0) / math.max(1, t1 - t0) * GW end
    local function Y(v) return 34 + (v - lo) / math.max(1, hi - lo) * (GH - 40) end
    local tTheme = ns.UI.theme or ns.Themes.list.Default
    local acc = tTheme.border or { 0.9, 0.75, 0.3 }

    -- grid: 4 lines with prices
    for i = 0, 3 do
        local v = lo + (hi - lo) * i / 3
        local gl = tex(g, "grid", i + 1)
        gl:SetColorTexture(1, 1, 1, 0.06)
        gl:ClearAllPoints() gl:SetPoint("BOTTOMLEFT", g.canvas, "BOTTOMLEFT", 0, Y(v)) gl:SetSize(GW, 1) gl:Show()
        g.labels[i + 1]:ClearAllPoints()
        g.labels[i + 1]:SetPoint("RIGHT", g.canvas, "BOTTOMLEFT", -6, Y(v))
        g.labels[i + 1]:SetText(M(v))
    end
    -- quantity bars along the bottom
    local qmax = 0
    for _, b in ipairs(bars) do qmax = math.max(qmax, b[2]) end
    local bw = math.max(3, GW / math.max(1, state.period) - 2)
    for i, b in ipairs(bars) do
        if b[1] >= t0 - DAY then
            local bt = tex(g, "bars", i)
            bt:SetColorTexture(0.45, 0.7, 1, 0.22)
            bt:ClearAllPoints()
            bt:SetPoint("BOTTOMLEFT", g.canvas, "BOTTOMLEFT", math.max(0, X(b[1]) - bw / 2), 2)
            bt:SetSize(bw, math.max(1, b[2] / math.max(1, qmax) * 28))
            bt:Show()
        end
    end
    g.qtyLabel:SetText(qmax > 0 and ("listed, up to " .. qmax) or "")
    -- 30-day average as a faint line
    local st = self:Stats(itemID)
    if st.avg30 then
        local al = tex(g, "avgs", 1, "BORDER")
        al:SetColorTexture(1, 1, 1, 0.22)
        al:ClearAllPoints() al:SetPoint("BOTTOMLEFT", g.canvas, "BOTTOMLEFT", 0, Y(st.avg30)) al:SetSize(GW, 1) al:Show()
    end
    -- the price line
    local prev
    local n = 0
    for _, p in ipairs(pts) do
        local x, y = X(p[1]), Y(p[2])
        if prev then
            n = n + 1
            local l = line(g, n)
            l:SetColorTexture(acc[1], acc[2], acc[3], 1)
            placeLine(g, l, prev[1], prev[2], x, y)
        elseif #pts == 1 then
            n = n + 1
            local l = line(g, n)
            l:SetColorTexture(acc[1], acc[2], acc[3], 1)
            placeLine(g, l, x - 2, y, x + 2, y)
        end
        prev = { x, y }
    end
    -- dates along the bottom
    local fmt = state.period == 3 and "%a %H:%M" or "%b %d"
    g.labels[5]:SetText(date(fmt, t0)) g.labels[5]:ClearAllPoints() g.labels[5]:SetPoint("TOPLEFT", g.canvas, "BOTTOMLEFT", 0, -4)
    g.labels[6]:SetText(date(fmt, t1)) g.labels[6]:ClearAllPoints() g.labels[6]:SetPoint("TOPRIGHT", g.canvas, "BOTTOMRIGHT", 0, -4)
    g.pts, g.X, g.Y = pts, X, Y
end

-- Hover: the value nearest the mouse
local function hover(g)
    if not g.pts then g.dot:Hide() g.tip:SetText("") return end
    local x = select(1, GetCursorPosition()) / g.canvas:GetEffectiveScale() - g.canvas:GetLeft()
    local best, bd
    for _, p in ipairs(g.pts) do
        local d = math.abs(g.X(p[1]) - x)
        if not bd or d < bd then best, bd = p, d end
    end
    if not best then return end
    g.dot:ClearAllPoints()
    g.dot:SetPoint("CENTER", g.canvas, "BOTTOMLEFT", g.X(best[1]), g.Y(best[2]))
    g.dot:Show()
    g.tip:SetText(date(state.period == 3 and "%a %H:%M" or "%a %b %d", best[1]) .. "   " .. ns.Money(best[2]))
end

------------------------------------------------------------------------
-- Window
------------------------------------------------------------------------
local function pct(r)
    if not r then return "|cff9a9a9a-|r" end
    local p = math.floor(r * 100 + (r >= 0 and 0.5 or -0.5))
    if p == 0 then return "|cff9a9a9a0%|r" end
    return (p > 0 and "|cff60d080+" or "|cffff7060") .. p .. "%|r"
end
Trends.Pct = pct

function Trends:Build()
    if f then return end
    f = CreateFrame("Frame", "ArtisanLedgerTrends", UIParent)
    f:SetSize(W, H)
    f:SetPoint("CENTER", 0, 30)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ns.Skin:Decorate(f, { shadeTop = -46, shadeBottom = 14, shadeInset = 14, corner = 52 })
    f.title = f:CreateFontString(nil, "OVERLAY")
    f.title:SetPoint("TOPLEFT", 40, -15)
    f.close = ns.UI.Button(f, "X", 24, 24)
    f.close:SetPoint("TOPRIGHT", -38, -11)
    f.close:SetScript("OnClick", function() f:Hide() end)
    f:Hide()
    tinsert(UISpecialFrames, "ArtisanLedgerTrends")

    -- left: filters, search, list
    f.filters = {}
    local fx = 24
    for _, fl in ipairs({ { "crafts", "You make", 70 }, { "moves", "All", 44 }, { "signals", "Buy/sell", 70 }, { "mats", "Materials", 72 } }) do
        local b = ns.UI.Button(f, fl[2], fl[3], 22)
        b.kind = "tab"
        b:SetPoint("TOPLEFT", fx, -50)
        b:SetScript("OnClick", function() state.filter, state.offset = fl[1], 0 Trends:Refresh() end)
        b.key = fl[1]
        f.filters[#f.filters + 1] = b
        fx = fx + fl[3] + 2
    end
    f.search = ns.UI.EditBox(f, LIST_W, 22, "Search")
    f.search:SetPoint("TOPLEFT", 24, -78)
    f.search:SetScript("OnTextChanged", function(self) state.search, state.offset = self:GetText(), 0 Trends:Refresh() end)
    f.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, f)
        r:SetSize(LIST_W, ROW_H)
        r:SetPoint("TOPLEFT", 24, -106 - (i - 1) * ROW_H)
        r.bg = r:CreateTexture(nil, "BACKGROUND") r.bg:SetAllPoints() r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.03 or 0)
        r.sel = r:CreateTexture(nil, "BORDER") r.sel:SetAllPoints() r.sel:SetColorTexture(1, 0.85, 0.4, 0.12) r.sel:Hide()
        r.icon = r:CreateTexture(nil, "ARTWORK") r.icon:SetSize(18, 18) r.icon:SetPoint("LEFT", 2, 0)
        r.name = ns.UI.Text(r, 12) r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0) r.name:SetPoint("RIGHT", -56, 0)
        r.val = ns.UI.Text(r, 12, "RIGHT") r.val:SetPoint("RIGHT", -4, 0) r.val:SetWidth(52)
        r:SetScript("OnClick", function(self, button)
            if IsShiftKeyDown() and self.id then ns.UI:ItemShiftClick(self.id) return end
            state.selected = self.id Trends:Refresh()
        end)
        r:SetScript("OnEnter", function(self) r.bg:SetColorTexture(1, 1, 1, 0.07) end)
        r:SetScript("OnLeave", function(self) r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.03 or 0) end)
        f.rows[i] = r
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, d)
        state.offset = math.max(0, state.offset - d * 3)
        Trends:Refresh()
    end)
    f.count = ns.UI.Text(f, 11) f.count:SetPoint("TOPLEFT", 24, -106 - ROWS * ROW_H - 6)

    -- right: item, periods, graph, stats
    local rx = 24 + LIST_W + 70
    f.icon = f:CreateTexture(nil, "ARTWORK") f.icon:SetSize(28, 28) f.icon:SetPoint("TOPLEFT", rx - 50, -48)
    f.name = ns.UI.Text(f, 15) f.name:SetPoint("LEFT", f.icon, "RIGHT", 8, 0) f.name:SetWidth(GW - 150)
    f.periods = {}
    local px = 0
    for i, pd in ipairs({ { 3, "3 days" }, { 30, "30 days" }, { 120, "120 days" } }) do
        local b = ns.UI.Button(f, pd[2], 66, 22)
        b.kind = "tab"
        b:SetPoint("TOPRIGHT", -24 - (3 - i) * 68, -50)
        b:SetScript("OnClick", function() state.period = pd[1] Trends:Refresh() end)
        b.period = pd[1]
        f.periods[i] = b
    end
    local g = CreateFrame("Frame", nil, f)
    g:SetSize(GW, GH)
    g:SetPoint("TOPLEFT", rx, -90)
    g.canvas = g
    g.bg = g:CreateTexture(nil, "BACKGROUND") g.bg:SetAllPoints() g.bg:SetColorTexture(0, 0, 0, 0.25)
    g.labels = {}
    for i = 1, 6 do g.labels[i] = ns.UI.Text(g, 10, i <= 4 and "RIGHT" or "LEFT") g.labels[i]:SetTextColor(0.65, 0.65, 0.65) end
    g.qtyLabel = ns.UI.Text(g, 10) g.qtyLabel:SetPoint("BOTTOMRIGHT", -4, 4) g.qtyLabel:SetTextColor(0.45, 0.7, 1, 0.8)
    g.empty = ns.UI.Text(g, 12, "CENTER") g.empty:SetPoint("CENTER") g.empty:SetWordWrap(true) g.empty:SetWidth(GW - 40)
    g.dot = g:CreateTexture(nil, "OVERLAY") g.dot:SetSize(7, 7) g.dot:SetColorTexture(1, 1, 1, 1) g.dot:Hide()
    g.tip = ns.UI.Text(g, 11) g.tip:SetPoint("TOPLEFT", 6, -4)
    g:EnableMouse(true)
    g:SetScript("OnEnter", function(self) self:SetScript("OnUpdate", hover) end)
    g:SetScript("OnLeave", function(self) self:SetScript("OnUpdate", nil) self.dot:Hide() self.tip:SetText("") end)
    f.graph = g

    f.stats = {}
    for i = 1, 8 do
        local k = ns.UI.Text(f, 11) k:SetTextColor(0.65, 0.65, 0.65)
        local v = ns.UI.Text(f, 12)
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        k:SetPoint("TOPLEFT", g, "BOTTOMLEFT", col * (GW / 2), -26 - row * 20)
        v:SetPoint("LEFT", k, "LEFT", 92, 0)
        f.stats[i] = { k = k, v = v }
    end
    f.signal = ns.UI.Text(f, 12) f.signal:SetPoint("TOPLEFT", g, "BOTTOMLEFT", 0, -112) f.signal:SetWidth(GW) f.signal:SetWordWrap(true)
    f.searchAH = ns.UI.Button(f, "Search the AH", 120, 24) f.searchAH.kind = "ghost"
    f.searchAH:SetPoint("BOTTOMRIGHT", -24, 18)
    f.searchAH:SetScript("OnClick", function() if state.selected then ns.UI:ItemShiftClick(state.selected) end end)
    f.shop = ns.UI.Button(f, "+ Shopping list", 120, 24) f.shop.kind = "ghost"
    f.shop:SetPoint("RIGHT", f.searchAH, "LEFT", -8, 0)
    f.shop:SetScript("OnClick", function() if state.selected then ns.Shopping:AddItem(state.selected, 1) ns.Print((ns.ItemInfo(state.selected) or "Item") .. " added to your shopping list.") end end)
    f.credit = ns.UI.Text(f, 10) f.credit:SetPoint("BOTTOMLEFT", 24, 22) f.credit:SetTextColor(0.55, 0.55, 0.55)
    f.credit:SetText("From your auction house scans. Hover the graph for any point.")
    f:SetScript("OnShow", function() Trends:Refresh() end)
    local w = ns.Prices.WebData()
    if w then
        f.credit:SetText("From your scans and Umbral Market (" .. (w.house or "") .. ", " .. date("%b %d %H:%M", w.ts or 0)
            .. "). Data by Umbral Market: umbralmarket.com/forever")
    end
end

function Trends:ApplyTheme()
    if not f then return end
    local t, key = ns.Themes:Resolve()
    ns.Skin:Apply(f, t, key)
    ns.UI.SetFont(f.title, t.font, math.min(t.titleSize, 18), "OUTLINE")
    f.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    f.title:SetText("Price trends")
end

function Trends:Refresh()
    if not (f and f:IsShown()) then return end
    for _, b in ipairs(f.filters) do b.selected = b.key == state.filter ns.UI:StyleButton(b) end
    for _, b in ipairs(f.periods) do b.selected = b.period == state.period ns.UI:StyleButton(b) end
    local items = self:Items()
    if not state.selected and items[1] then state.selected = items[1].id end
    state.offset = math.min(state.offset, math.max(0, #items - ROWS))
    for i = 1, ROWS do
        local r, e = f.rows[i], items[i + state.offset]
        if e then
            r.id = e.id
            local _, _, _, icon = ns.ItemInfo(e.id)
            r.icon:SetTexture(icon or (GetItemIconByID and GetItemIconByID(e.id)) or 134400)
            r.name:SetText((e.mine and "|cffffd100*|r " or "") .. e.name)
            if e.signal then
                r.val:SetText(e.signal == "buy" and ("|cff60d080buy " .. math.floor(e.change * 100 - 0.5) .. "%|r")
                    or ("|cffffb050sell +" .. math.floor(e.change * 100 + 0.5) .. "%|r"))
            else
                r.val:SetText(pct(e.change))
            end
            r.sel:SetShown(e.id == state.selected)
            r:Show()
        else
            r.id = nil r:Hide()
        end
    end
    f.count:SetText(#items == 0 and "No price history yet: scan the auction house a few days running."
        or (#items .. " items" .. (state.filter == "signals" and ", against the 30-day average" or ", 7-day change")
            .. (state.filter ~= "crafts" and ", |cffffd100*|r = you can make it" or "")))
    -- right side
    local id = state.selected
    if not id then
        f.name:SetText("") f.icon:SetTexture(nil)
        self:DrawEmpty() return
    end
    local _, _, _, icon = ns.ItemInfo(id)
    f.icon:SetTexture(icon or (GetItemIconByID and GetItemIconByID(id)) or 134400)
    local maker = self:MyCrafts()[id]
    f.name:SetText((ns.ItemInfo(id) or ("item " .. id)) .. (maker and ("  |cff9a9a9a" .. maker .. " makes it|r") or ""))
    self:Draw(id)
    local s = self:Stats(id)
    local rows = {
        { "Now", s.now and ns.Money(s.now) },
        { "24 hours", pct(s.change24) },
        { "7-day avg", s.avg7 and ns.Money(s.avg7) },
        { "7 days", pct(s.change7) },
        { "30-day avg", s.avg30 and ns.Money(s.avg30) },
        { "30-day range", s.low30 and (M(s.low30) .. " - " .. M(s.high30)) },
        { "Listed", s.listed and tostring(s.listed) },
        { "Sells", s.perDay and ("~" .. (s.perDay >= 10 and math.floor(s.perDay + 0.5) or ("%.1f"):format(s.perDay)) .. " a day") },
    }
    for i, st in ipairs(f.stats) do
        st.k:SetText(rows[i][1])
        st.v:SetText(rows[i][2] or "|cff9a9a9a-|r")
    end
    if s.signal == "buy" then
        f.signal:SetText("|cff60d080Cheap:|r " .. math.floor(-s.ratio * 100 + 0.5) .. "% under its 30-day average. A good time to buy or stock up.")
    elseif s.signal == "sell" then
        f.signal:SetText("|cffffb050Expensive:|r " .. math.floor(s.ratio * 100 + 0.5) .. "% over its 30-day average. A good time to sell; a poor time to buy.")
    elseif (s.days or 0) < 5 then
        f.signal:SetText("|cff9a9a9aA few more days of scans and this will say whether it's cheap or expensive right now.|r")
    else
        f.signal:SetText("|cff9a9a9aNormal: within 20% of its 30-day average.|r")
    end
end

function Trends:DrawEmpty()
    local g = f.graph
    for _, k in ipairs({ "lines", "bars", "grid", "avgs" }) do for _, x in ipairs(g[k] or {}) do x:Hide() end end
    g.empty:SetText("Pick an item on the left.") g.empty:Show()
end

function Trends:Open(itemID)
    self:Build()
    self:ApplyTheme()
    if itemID then state.selected = itemID end
    f:Show()
    self:Refresh()
end

function Trends:Toggle()
    if f and f:IsShown() then f:Hide() else self:Open() end
end
