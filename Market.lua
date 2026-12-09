-- Market: what the full scans and your mailbox say beyond a single price
--   * Supply: how many are listed and roughly how many sell a day (drops between scans)
--   * Patterns: recipe items on the AH for recipes you don't know, and how fast they pay back
--   * Sales: what your AH sales really brought in (seller invoices in the mailbox)
--   * Price moves: big changes on things you craft with or craft, since the last scan
--   * Cooldowns: profession cooldowns on every character
local _, ns = ...
local M = ns.Module("Market")

local DAY = 86400

function M:OnInit()
    local db = ns.db
    db.supply = db.supply or {}       -- [itemID] = { q, a, t, rate, rn, usual }
    db.patterns = db.patterns or {}   -- [normalized recipe name] = { item, price, n, t, name }
    db.sales = db.sales or {}         -- [itemID] = { n = units, net = copper, t = last sale }
    db.salesSeen = db.salesSeen or {} -- [invoice key] = time
    db.priceMoves = db.priceMoves or { t = 0, list = {} }
    -- 2.7.1: sales speeds from before the fix were inflated; start them over
    if not db.supplyV2 then
        for _, sp in pairs(db.supply) do sp.rate, sp.rn = nil, nil end
        db.supplyV2 = true
    end
end

local function norm(s) return (s or ""):lower():gsub("[^%w]", "") end

------------------------------------------------------------------------
-- Supply and sales speed
------------------------------------------------------------------------
local function recordSupply(itemID, qty, auctions, now)
    local s = ns.db.supply[itemID]
    if not s then
        ns.db.supply[itemID] = { q = qty, a = auctions, t = now, usual = qty }
        return
    end
    local dt = now - (s.t or now)
    -- listings that disappeared between two scans were mostly bought (some expire)
    if dt >= 3600 and dt <= 4 * DAY then
        -- never scale a short gap up to a whole day: an hour's drop would look like a day's x24
        local sample = math.max(0, (s.q or 0) - qty) / math.max(1, dt / DAY)
        s.rate = s.rate and (s.rate * 0.7 + sample * 0.3) or sample
        s.rn = (s.rn or 0) + 1
    end
    s.usual = s.usual and (s.usual * 0.8 + qty * 0.2) or qty
    s.q, s.a, s.t = qty, auctions, now
end

-- { listed, auctions, perDay (nil until two scans), days (of stock), level, t }
--   level: "none" (nobody sells it), "selling", "slow", "flooded", "unknown"
function M:Supply(itemID)
    local s = itemID and ns.db.supply[itemID]
    if not s then return nil end
    local out = { listed = s.q or 0, auctions = s.a or 0, t = s.t }
    if (s.rn or 0) >= 1 and s.rate then out.perDay = s.rate end
    if out.listed == 0 then out.level = "none"
    elseif out.perDay and out.perDay > 0 then
        out.days = out.listed / out.perDay
        out.level = (out.days > 14 and "flooded") or (out.days > 5 and "slow") or "selling"
    elseif out.perDay == 0 then
        out.level = out.listed >= 10 and "flooded" or "slow"
    else
        out.level = (out.listed >= 60 and "flooded") or "unknown"
    end
    return out
end

-- How much to trust a profit: 1 sells fine, lower when the market is slow or flooded
function M:SellFactor(itemID)
    local s = self:Supply(itemID)
    if not s then return 1 end
    return (s.level == "flooded" and 0.25) or (s.level == "slow" and 0.6) or 1
end

-- How many you can expect to sell a day. Only a share of the market is yours (other sellers),
-- so a quarter of what sells, at least one every four days and at most five a day. Without sales
-- data, one a day, less when the market is slow or flooded.
function M:DailyUnits(itemID)
    local s = self:Supply(itemID)
    if s and s.perDay then return math.max(0.25, math.min(5, s.perDay * 0.25)), true end
    return self:SellFactor(itemID), false
end

-- Expected gold a day from crafting and selling this: profit x what you can sell
function M:GoldPerDay(itemID, profit)
    if not (profit and profit > 0) then return nil end
    if not itemID then return profit, false end -- enchants: one customer a day, roughly
    local units, known = self:DailyUnits(itemID)
    return profit * units, known
end

-- One short line for tooltips and the recipe page
function M:SupplyText(itemID)
    local s = self:Supply(itemID)
    if not s then return nil end
    if s.level == "none" then return ns.Good("None listed") .. " |cff9a9a9ayou'd be the only seller|r" end
    local t = s.listed .. " listed"
    if s.perDay then
        local per = s.perDay >= 10 and math.floor(s.perDay + 0.5) or (math.floor(s.perDay * 10 + 0.5) / 10)
        t = t .. ", ~" .. per .. " sell a day"
    end
    local tag = (s.level == "flooded" and "|cffff6666flooded|r") or (s.level == "slow" and "|cffff9933slow|r")
        or (s.level == "selling" and ns.Good("selling")) or nil
    return (tag and (tag .. "  ") or "") .. "|cffc8c8c8" .. t .. "|r"
end

------------------------------------------------------------------------
-- Patterns on the auction house
------------------------------------------------------------------------
local PREFIXES = { "pattern", "plans", "formula", "recipe", "schematic", "manual", "design" }
local function patternName(itemName)
    if type(itemName) ~= "string" then return nil end
    local head, rest = itemName:match("^(%a+):%s*(.+)$")
    if not head then return nil end
    head = head:lower()
    for _, p in ipairs(PREFIXES) do if head == p then return rest end end
end
M.PatternName = patternName

-- The cheapest listing of the pattern for a recipe, if the last scan saw one
function M:PatternFor(rec)
    local p = rec and rec.n and ns.db.patterns[norm(rec.n)]
    if p and p.price and (time() - (p.t or 0)) < 3 * DAY then return p end
end

-- "On the AH for 12g, pays for itself after 6 crafts"
function M:PatternText(rec, profitEach)
    local p = self:PatternFor(rec)
    if not p then return nil end
    local t = "On the AH for " .. ns.Money(p.price, true, true)
    if profitEach and profitEach > 0 then
        t = t .. ", pays back after " .. math.max(1, math.ceil(p.price / profitEach)) .. " crafts"
    end
    return t
end

------------------------------------------------------------------------
-- Called by Prices when a full scan has been read
--   buckets[itemID] = { {unit, count}, ... }; names[itemID] = name; prev[itemID] = old unit price
------------------------------------------------------------------------
function M:OnScan(buckets, names, prev)
    local now = time()
    -- supply for everything the ledger tracks, including things nobody listed
    for itemID, list in pairs(buckets) do
        if ns.Prices:IsTracked(itemID) then
            local q = 0
            for _, b in ipairs(list) do q = q + (b[2] or 1) end
            recordSupply(itemID, q, #list, now)
        end
    end
    for itemID in pairs(ns.Prices:TrackedSet()) do
        if not buckets[itemID] and ns.db.supply[itemID] then recordSupply(itemID, 0, 0, now) end
    end

    -- patterns
    for _, p in pairs(ns.db.patterns) do p.price = nil end
    for itemID, list in pairs(buckets) do
        local rest = patternName(names[itemID] or ns.ItemInfo(itemID))
        if rest then
            local low, n = nil, 0
            for _, b in ipairs(list) do
                n = n + (b[2] or 1)
                if not low or b[1] < low then low = b[1] end
            end
            ns.db.patterns[norm(rest)] = { item = itemID, price = math.floor(low), n = n, t = now, name = rest }
        end
    end
    for k, p in pairs(ns.db.patterns) do if not p.price and now - (p.t or 0) > 7 * DAY then ns.db.patterns[k] = nil end end

    -- price moves on what you craft and craft with
    local relevant = {}
    for _, rec in pairs(ns.db.recipes) do
        if rec.out then relevant[rec.out] = true end
        for _, r in ipairs(rec.r or {}) do relevant[r.id] = true end
    end
    local moves = {}
    for itemID, old in pairs(prev) do
        local e = ns.db.prices.ah[itemID]
        if relevant[itemID] and e and e.t >= now - 60 and old.unit and old.unit > 0 and now - (old.t or 0) < 7 * DAY then
            local diff = e.unit - old.unit
            if math.abs(diff) >= 2000 and math.abs(diff) / old.unit >= 0.3 then
                moves[#moves + 1] = { id = itemID, old = old.unit, new = e.unit }
            end
        end
    end
    table.sort(moves, function(a, b) return math.abs(a.new - a.old) > math.abs(b.new - b.old) end)
    ns.db.priceMoves = { t = now, list = moves }
    if #moves > 0 then
        local parts = {}
        for i = 1, math.min(3, #moves) do parts[#parts + 1] = self:MoveText(moves[i]) end
        ns.Print("Prices moved since the last scan: " .. table.concat(parts, ", ") .. (#moves > 3 and (" and " .. (#moves - 3) .. " more (bottom of the ledger)") or "") .. ".")
    end
end

function M:MoveText(m)
    local pct = math.floor((m.new / m.old - 1) * 100 + 0.5)
    local col = pct > 0 and "|cffff9933+" or (ns.GoodHex() .. "")
    return (ns.ItemInfo(m.id) or ("item " .. m.id)) .. " " .. col .. pct .. "%|r"
end

function M:Moves()
    local pm = ns.db.priceMoves
    if not pm or time() - (pm.t or 0) > DAY then return {} end
    return pm.list or {}
end

------------------------------------------------------------------------
-- Real sales, from the AH's "Auction successful" mail
------------------------------------------------------------------------
local nameIndex, nameStamp
local function itemForName(name)
    if not nameIndex or (nameStamp or 0) < GetTime() - 30 then
        nameIndex, nameStamp = {}, GetTime()
        for _, rec in pairs(ns.db.recipes) do
            if rec.out then
                local n = ns.ItemInfo(rec.out)
                if n then nameIndex[n] = rec.out end
                -- the recipe is usually named after what it makes (works before the item cache loads)
                if rec.n and not nameIndex[rec.n] then nameIndex[rec.n] = rec.out end
            end
        end
    end
    return nameIndex[name]
end

function M:ReadMail()
    if not (GetInboxNumItems and GetInboxInvoiceInfo) then return end
    local now = time()
    for i = 1, GetInboxNumItems() do
        local kind, itemName, _, bid, _, _, consignment, _, _, _, count = GetInboxInvoiceInfo(i)
        if kind == "seller" and itemName and bid and bid > 0 then
            local daysLeft = select(7, GetInboxHeaderInfo(i)) or 30
            -- AH mail lasts 30 days: when it arrived, in 6-hour blocks, keeps the key steady
            local block = math.floor((now - (30 - daysLeft) * DAY) / 21600)
            local base = itemName .. "|" .. bid .. "|" .. (count or 1) .. "|"
            local seen = ns.db.salesSeen
            if not (seen[base .. block] or seen[base .. (block - 1)] or seen[base .. (block + 1)]) then
                seen[base .. block] = now
                local id = itemForName(itemName)
                if id then
                    local s = ns.db.sales[id] or { n = 0, net = 0 }
                    s.n = s.n + (count or 1)
                    s.net = s.net + (bid - (consignment or 0))
                    s.t = now
                    ns.db.sales[id] = s
                end
            end
        end
    end
    for k, t in pairs(ns.db.salesSeen) do if now - t > 40 * DAY then ns.db.salesSeen[k] = nil end end
end
ns.On("MAIL_INBOX_UPDATE", function() M:ReadMail() end)

-- What one sold for on average (after the AH cut), and what crafting one cost you on average
-- returns { sold, each, costEach, profitEach } or nil
function M:RealProfit(itemID)
    local s = itemID and ns.db.sales[itemID]
    if not (s and s.n > 0) then return nil end
    local out = { sold = s.n, each = s.net / s.n }
    -- booked crafts first (what you really paid), today's prices otherwise
    local cost, units = 0, 0
    for _, e in ipairs(ns.char.log or {}) do
        if e.out == itemID and e.cost and (e.qty or 0) > 0 then cost = cost + e.cost units = units + e.qty end
    end
    if units > 0 then out.costEach, out.booked = cost / units, true
    else
        for id, rec in pairs(ns.db.recipes) do
            if rec.out == itemID then
                local est = ns.Recipes:Estimate(id)
                if est and est.cost then
                    local each = ((rec.qmin or 1) + (rec.qmax or rec.qmin or 1)) / 2
                    out.costEach = est.cost / math.max(1, each)
                end
                break
            end
        end
    end
    if out.costEach then out.profitEach = out.each - out.costEach end
    return out
end

------------------------------------------------------------------------
-- Profession cooldowns, on every character
------------------------------------------------------------------------
function M:ScanCooldowns(knownIDs)
    local T = C_TradeSkillUI
    if not (T and T.GetRecipeCooldown) then return end
    ns.char.cooldowns = ns.char.cooldowns or {}
    local now = time()
    for id in pairs(knownIDs or {}) do
        local ok, cd = pcall(T.GetRecipeCooldown, id)
        if ok and type(cd) == "number" then
            local rec = ns.db.recipes[id]
            if cd > 0 then
                ns.char.cooldowns[id] = { ready = now + cd, n = rec and rec.n }
            elseif ns.char.cooldowns[id] then
                ns.char.cooldowns[id].ready = math.min(ns.char.cooldowns[id].ready or now, now)
            end
        end
    end
end

-- Every character's cooldowns: { who, name, ready (time), isReady }, ready ones first
function M:Cooldowns()
    local out, now = {}, time()
    for key, c in pairs(ns.db.characters or {}) do
        for id, cd in pairs(c.cooldowns or {}) do
            local rec = ns.db.recipes[id]
            out[#out + 1] = { key = key, who = c.name or key, name = (rec and rec.n) or cd.n or ("recipe " .. id),
                ready = cd.ready or now, isReady = (cd.ready or now) <= now }
        end
    end
    table.sort(out, function(a, b)
        if a.isReady ~= b.isReady then return a.isReady end
        return a.ready < b.ready
    end)
    return out
end

function M:ReadyCount()
    local n = 0
    for _, c in ipairs(self:Cooldowns()) do if c.isReady then n = n + 1 end end
    return n
end
