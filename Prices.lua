-- Price collection without any auction addon:
--   * full auction house scans (C_AuctionHouse.ReplicateItems)
--   * every commodity/item search you do in the normal AH window
--   * merchant buy prices whenever you open a vendor
--   * vendor sell prices from item data
--   * your own manual prices (/al price)
local _, ns = ...
local Prices = ns.Module("Prices")

local SCAN_COOLDOWN = 15 * 60  -- ReplicateItems is throttled account-wide
local CHUNK = 500              -- auctions processed per frame during a scan
local MARKET_FRACTION = 0.20   -- "market" = price at the cheapest 20% of listed quantity

local ahOpen = false
local scanning = false

------------------------------------------------------------------------
-- Lookups
------------------------------------------------------------------------
local function isStale(entry)
    if not entry or not entry.t then return true end
    return (time() - entry.t) > ns.db.settings.maxPriceAgeDays * 86400
end

-- StealthCombatUI's auction data (account-wide), when that addon is installed
local function scui()
    local db = rawget(_G, "StealthCombatUIDB")
    return type(db) == "table" and type(db.auction) == "table" and db.auction or nil
end
Prices.SCUI = scui

-- Its lowest price for an item in this market, and when (seconds since epoch, day accuracy)
local function scuiPrice(itemID)
    local a = scui()
    if not (a and type(a.prices) == "table") then return nil end
    local key = (GetRealmName and GetRealmName() or "") .. "-" .. (UnitFactionGroup("player") or "Neutral")
    local rec = a.prices[key] and a.prices[key][itemID]
    if type(rec) == "table" and type(rec.m) == "number" and rec.m > 0 then return rec.m, (rec.d or 0) * 86400 end
end

-- Umbral Market's price (WebData.lua, written by PriceSync outside the game): market value, time
local function webData()
    local w = rawget(_G, "ArtisanLedgerWeb")
    return type(w) == "table" and type(w.mkt) == "table" and w or nil
end
Prices.WebData = webData
function Prices:Web(itemID)
    local w = webData()
    local v = w and w.mkt[itemID]
    if type(v) == "number" and v > 0 then return v, w.ts or w.fetched or 0 end
end

-- The auction price: your own scan, unless Umbral Market's is more than an hour newer; then
-- StealthCombatUI's; then Umbral Market's. Fourth value: "web" when it's Umbral Market's.
function Prices:AH(itemID)
    local e = ns.db.prices.ah[itemID]
    local wv, wt = self:Web(itemID)
    if e and not (wv and wt > e.t + 3600) then return e.unit, isStale(e), e.t end
    if wv and (not e or wt > e.t + 3600) then
        return wv, (time() - wt) > ns.db.settings.maxPriceAgeDays * 86400, wt, "web"
    end
    -- nothing of our own: use StealthCombatUI's price if it has one
    local m, t = scuiPrice(itemID)
    if m and not (ns.Recipes.IsPoisonItem and ns.Recipes.IsPoisonItem(itemID)) then
        local stale = (time() - t) > ns.db.settings.maxPriceAgeDays * 86400
        return m, stale, t
    end
end

-- At login: put the newest Umbral Market snapshot into your price history (once per snapshot),
-- so the Trends graphs keep moving between your own scans
function Prices:ImportWeb()
    local w = webData()
    if not (w and w.ts) or (ns.db.webImported or 0) >= w.ts then return 0 end
    local n = 0
    for id, v in pairs(w.mkt) do
        if type(v) == "number" and v > 0 and self:IsTracked(id) then
            local h = ns.db.prices.history[id]
            if not h then h = {} ns.db.prices.history[id] = h end
            local d = math.floor(w.ts / 86400)
            if not h[d] or v < h[d] then h[d] = math.floor(v) end
            self:RecordPoint(id, v, nil, w.ts)
            n = n + 1
        end
    end
    ns.db.webImported = w.ts
    if ns.PricesChanged then ns.PricesChanged() end
    return n
end

function Prices:VendorBuy(itemID)
    local e = ns.db.prices.vendor[itemID]
    if e then return e.unit end
end

function Prices:Manual(itemID)
    return ns.db.prices.manual[itemID]
end

-- Reagents that vendors sell. These are always costed at the vendor price, never the AH.
-- (Any other item you see on a merchant is added automatically when you open that vendor.)
local VENDOR_REAGENTS = {
    -- thread
    [2320] = true, [2321] = true, [4291] = true, [8343] = true, [14341] = true,
    -- dyes
    [2604] = true, [2605] = true, [6260] = true, [6261] = true, [4340] = true, [4341] = true, [4342] = true, [10290] = true,
    [2325] = true, [2324] = true, -- Black Dye, Bleach
    -- vials
    [3371] = true, [3372] = true, [8925] = true, [18256] = true,
    -- flux, coal, salt
    [2880] = true, [3466] = true, [18567] = true, [3857] = true, [4289] = true,
    -- cooking
    [2678] = true, [2692] = true, [3713] = true, [159] = true, [17194] = true,
    -- enchanting, engineering
    [4470] = true, [6217] = true, [4399] = true, [4400] = true, [10647] = true, [10648] = true,
}
Prices.VENDOR_REAGENTS = VENDOR_REAGENTS

function Prices:IsVendorItem(itemID)
    return VENDOR_REAGENTS[itemID] or ns.db.prices.vendor[itemID] ~= nil
end

-- What one unit of a reagent costs you. Returns copper, source, stale
--   your price > vendor price (recorded at the merchant) > vendor estimate > auction house
function Prices:ReagentCost(itemID)
    local manual = self:Manual(itemID)
    if manual then return manual, "manual", false end
    local vendor = self:VendorBuy(itemID)
    if vendor then return vendor, "vendor", false end
    if VENDOR_REAGENTS[itemID] then
        -- Not visited a vendor for it yet: Classic-style vendors sell for about 4x what they pay you.
        local sell = select(5, ns.ItemInfo(itemID))
        if sell and sell > 0 then return sell * 4, "vendor (est.)", false end
    end
    local ah, stale = self:AH(itemID)
    if ah then return ah, "ah", stale end
    return nil, "none", false
end

-- What `qty` of a crafted item is worth to you. Returns copper, source, stale
-- Picks the better of selling on the AH (after the cut) or to a vendor.
function Prices:ProductValue(itemID, qty)
    qty = qty or 1
    local manual = self:Manual(itemID)
    if manual then return manual * qty, "manual", false end

    local _, _, _, _, sellPrice, bindType = ns.ItemInfo(itemID)
    local vendorValue = (sellPrice and sellPrice > 0) and sellPrice * qty or nil
    local ah, stale = self:AH(itemID)
    local soulbound = (bindType == 1) -- bind on pickup can't be auctioned

    local ahValue = (ah and not soulbound) and math.floor(ah * qty * (1 - ns.db.settings.ahCut)) or nil
    if ahValue and vendorValue then
        if ahValue >= vendorValue then return ahValue, "ah", stale end
        return vendorValue, "vendor", false
    end
    if ahValue then return ahValue, "ah", stale end
    if vendorValue then return vendorValue, soulbound and "vendor (BoP)" or "vendor", false end
    if sellPrice == 0 then return 0, "no value", false end
    return nil, "none", false
end

------------------------------------------------------------------------
-- Recording
------------------------------------------------------------------------
------------------------------------------------------------------------
-- Price history: one point per day (the lowest market price seen that day)
-- for items that matter to you: reagents and products of your recipes,
-- reputation recipe products you've seen, and items you've priced yourself.
------------------------------------------------------------------------
local HISTORY_DAYS = 120
local tracked, trackedDirty = nil, true

local function today() return math.floor(time() / 86400) end
Prices.Today = today

function Prices:MarkTrackedDirty() trackedDirty = true end

function Prices:TrackedSet()
    self:IsTracked(0)
    return tracked
end

function Prices:IsTracked(itemID)
    if trackedDirty or not tracked then
        tracked = {}
        for _, rec in pairs(ns.db.recipes) do
            if rec.out then tracked[rec.out] = true end
            for _, r in ipairs(rec.r or {}) do tracked[r.id] = true end
        end
        for id in pairs(ns.db.prices.manual) do if id > 0 then tracked[id] = true end end
        for id in pairs(ns.db.prices.history) do tracked[id] = true end
        for _, id in ipairs(ns.Disenchant and ns.Disenchant.MATERIALS or {}) do tracked[id] = true end
        trackedDirty = false
    end
    return tracked[itemID]
end

local function recordHistory(itemID, unit)
    if not Prices:IsTracked(itemID) then return end
    local h = ns.db.prices.history[itemID]
    if not h then h = {} ns.db.prices.history[itemID] = h end
    local d = today()
    if not h[d] or unit < h[d] then h[d] = math.floor(unit) end
end

-- Sorted list of { day, price } for the last `days` days
function Prices:History(itemID, days)
    local h = ns.db.prices.history[itemID]
    if not h then return {} end
    local from = today() - (days or HISTORY_DAYS) + 1
    local out = {}
    for d, p in pairs(h) do if d >= from then out[#out + 1] = { d, p } end end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end

-- now, 7-day average (excluding today), change ratio, number of days recorded
function Prices:Trend(itemID)
    local list = self:History(itemID, 8)
    if #list == 0 then return nil end
    local now = list[#list][2]
    local sum, n = 0, 0
    for i = 1, #list - 1 do sum = sum + list[i][2] n = n + 1 end
    local avg = n > 0 and sum / n or nil
    local change = (avg and avg > 0) and (now - avg) / avg or nil
    local total = 0
    for _ in pairs(ns.db.prices.history[itemID] or {}) do total = total + 1 end
    return now, avg, change, total
end

function Prices:PruneHistory()
    local cutoff = today() - HISTORY_DAYS
    for id, h in pairs(ns.db.prices.history) do
        for d in pairs(h) do if d < cutoff then h[d] = nil end end
        if next(h) == nil then ns.db.prices.history[id] = nil end
    end
    for id, h in pairs(ns.db.prices.qty or {}) do
        for d in pairs(h) do if d < cutoff then h[d] = nil end end
        if next(h) == nil then ns.db.prices.qty[id] = nil end
    end
    local hcut = math.floor(time() / 3600) - self.HOURLY_HOURS
    for id, h in pairs(ns.db.prices.hourly or {}) do
        for hr in pairs(h) do if hr < hcut then h[hr] = nil end end
        if next(h) == nil then ns.db.prices.hourly[id] = nil end
    end
end

-- Per scan, for the items you track: the price each hour (last 3 days) and how many were listed
-- each day, for the Trends graphs
Prices.HOURLY_HOURS = 72
function Prices:RecordPoint(itemID, unit, qty, at)
    if not (unit and unit > 0 and self:IsTracked(itemID)) then return end
    local P = ns.db.prices
    P.hourly = P.hourly or {}
    P.qty = P.qty or {}
    local hr = math.floor((at or time()) / 3600)
    if hr <= math.floor(time() / 3600) - self.HOURLY_HOURS then return end
    local h = P.hourly[itemID]
    if not h then h = {} P.hourly[itemID] = h end
    if not at or not h[hr] then h[hr] = math.floor(unit) end
    h[hr - self.HOURLY_HOURS] = nil
    if qty then
        local q = P.qty[itemID]
        if not q then q = {} P.qty[itemID] = q end
        local d = today()
        if not q[d] or qty > q[d] then q[d] = qty end
    end
end

-- Sorted { hour, price } for the last `hours` hours
function Prices:Hourly(itemID, hours)
    local h = ns.db.prices.hourly and ns.db.prices.hourly[itemID]
    if not h then return {} end
    local from = math.floor(time() / 3600) - (hours or self.HOURLY_HOURS) + 1
    local out = {}
    for hr, p in pairs(h) do if hr >= from then out[#out + 1] = { hr, p } end end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end

-- Listed quantity by day: [day] = most seen that day
function Prices:QtyHistory(itemID)
    return ns.db.prices.qty and ns.db.prices.qty[itemID] or {}
end

-- Poisons are never priced. Full scans use the fast list of known poison items; single
-- searches and tooltips also check the name (and remember what they find).
local function isPoison(itemID, full)
    local set = ns.db.poisonItems
    if set and set[itemID] then return true end
    if full and ns.Recipes.IsPoisonItem(itemID) then
        ns.db.poisonItems = ns.db.poisonItems or {}
        ns.db.poisonItems[itemID] = true
        return true
    end
    return false
end
Prices.IsPoison = isPoison

local function recordAH(itemID, unit, n)
    if not itemID or not unit or unit <= 0 then return end
    if isPoison(itemID) then return end
    ns.db.prices.ah[itemID] = { unit = math.floor(unit), t = time(), n = n or 1 }
    if ns.PricesChanged then ns.PricesChanged() end
    recordHistory(itemID, unit)
    if ArtisanLedgerAPI then ArtisanLedgerAPI.PricesChanged() end
end
Prices.RecordAH = function(_, itemID, unit, n) return recordAH(itemID, unit, n) end

-- Searches done in the normal AH window: commodities.
-- Same "market" rule as the full scan: the price at the cheapest 20% of the listed quantity,
-- so one cheap single doesn't make a whole stack look cheap.
local function marketPrice(list)
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local qty = 0
    for _, e in ipairs(list) do qty = qty + e[2] end
    if qty == 0 then return nil end
    local target, acc, price = math.max(1, qty * MARKET_FRACTION), 0, list[1][1]
    for _, e in ipairs(list) do
        acc = acc + e[2]
        price = e[1]
        if acc >= target then break end
    end
    return price
end
Prices.MarketPrice = marketPrice

ns.On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID)
    if not C_AuctionHouse.GetNumCommoditySearchResults then return end
    if isPoison(itemID, true) then return end
    local num = C_AuctionHouse.GetNumCommoditySearchResults(itemID)
    if not num or num == 0 then return end
    local list = {}
    for i = 1, math.min(num, 100) do
        local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
        if r and r.unitPrice and r.unitPrice > 0 then list[#list + 1] = { r.unitPrice, math.max(r.quantity or 1, 1) } end
    end
    local price = marketPrice(list)
    if price then recordAH(itemID, price, num) end
    ns.UI:Refresh()
end)

-- Searches done in the normal AH window: non-commodity items
ns.On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey)
    if not itemKey or not itemKey.itemID or not C_AuctionHouse.GetNumItemSearchResults then return end
    local num = C_AuctionHouse.GetNumItemSearchResults(itemKey)
    local best
    for i = 1, math.min(num or 0, 50) do
        local r = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
        if r and r.buyoutAmount and r.buyoutAmount > 0 then
            local unit = r.buyoutAmount / math.max(r.quantity or 1, 1)
            if not best or unit < best then best = unit end
        end
    end
    if best then recordAH(itemKey.itemID, best, num) end
    ns.UI:Refresh()
end)

------------------------------------------------------------------------
-- Full scan
------------------------------------------------------------------------
-- The game gives one full snapshot per 15 minutes for the whole account, and every addon
-- listening sees it. So Artisan Ledger and StealthCombatUI share: whoever asks, both read it.
local lastRead = 0       -- when we last started reading a snapshot

-- The latest full scan request by either addon
local function lastRequest()
    local a = scui()
    return math.max(ns.db.lastFullScan or 0, (a and tonumber(a.lastScan)) or 0)
end

-- Blizzard's Sell tab errors if a full scan runs while it's open, so never scan then
local function selling()
    local f = AuctionHouseFrame
    if not f then return false end
    for _, name in ipairs({ "ItemSellFrame", "CommoditiesSellFrame" }) do
        local fr = f[name]
        if type(fr) == "table" and fr.IsShown and fr:IsShown() then return true end
    end
    return false
end
Prices.Selling = selling

function Prices:CanFullScan()
    if not ahOpen then return false, "Open the auction house first." end
    if scanning then return false, "A scan is already running." end
    if selling() then return false, "Switch to the Browse tab first." end
    local left = lastRequest() + SCAN_COOLDOWN - time()
    if left > 0 then
        return false, ("Full scan available in %d:%02d."):format(math.floor(left / 60), left % 60)
    end
    return true
end

function Prices:StartFullScan(auto)
    local ok, why = self:CanFullScan()
    if not ok then if not auto then ns.Print(why) end return end
    scanning = true
    self.scanStatus = "Waiting for the auction house..."
    ns.UI:Refresh()
    ns.db.lastFullScan = time()
    -- tell StealthCombatUI the 15 minutes are used, so it doesn't ask into the cooldown
    local a = scui()
    if a then a.lastScan = time() end
    if not pcall(C_AuctionHouse.ReplicateItems) then
        scanning = false
        ns.db.lastFullScan = 0
        self.scanStatus = "The auction house refused the scan."
        ns.UI:Refresh()
        return
    end
    -- Safety timeout if the server never answers
    C_Timer.After(60, function()
        if scanning and self.scanStatus == "Waiting for the auction house..." then
            scanning = false
            self.scanStatus = "No answer from the auction house. Try again later."
            ns.UI:Refresh()
        end
    end)
end

local function processScan()
    lastRead = time()
    local total = C_AuctionHouse.GetNumReplicateItems() or 0
    local buckets = {}      -- [itemID] = { {unit, count}, ... }
    local names = {}        -- [itemID] = name, straight from the listing (no item cache needed)
    local i = 0

    local function finish()
        local items = 0
        local prev = {}
        for itemID in pairs(buckets) do
            local e = ns.db.prices.ah[itemID]
            if e then prev[itemID] = { unit = e.unit, t = e.t } end
        end
        for itemID, list in pairs(buckets) do
            if not isPoison(itemID) then
                local unit = marketPrice(list)
                recordAH(itemID, unit, #list)
                local q = 0 for _, b in ipairs(list) do q = q + (b[2] or 1) end
                Prices:RecordPoint(itemID, unit, q)
                items = items + 1
            end
        end
        if ns.Market then
            local ok, err = pcall(ns.Market.OnScan, ns.Market, buckets, names, prev)
            if not ok then geterrorhandler()(err) end
        end
        if ns.Deals then
            local ok, err = pcall(ns.Deals.OnScan, ns.Deals, buckets, names, prev)
            if not ok then geterrorhandler()(err) end
        end
        scanning = false
        Prices.lastScanDone = time()
        Prices.scanStatus = ("Scanned %d auctions, %d items priced."):format(total, items)
        ns.Print(Prices.scanStatus)
        ns.UI:Refresh()
        if ArtisanLedgerAPI then ArtisanLedgerAPI.PricesChanged() end
    end

    local function step()
        if not ahOpen then
            -- closing the auction house drops the snapshot
            scanning = false
            Prices.scanStatus = "Scan stopped: the auction house was closed."
            ns.UI:Refresh()
            return
        end
        local stop = math.min(i + CHUNK, total)
        while i < stop do
            local name, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = C_AuctionHouse.GetReplicateItemInfo(i)
            if itemID and name and not names[itemID] then names[itemID] = name end
            if itemID and buyout and buyout > 0 and count and count > 0 then
                local b = buckets[itemID]
                if not b then b = {} buckets[itemID] = b end
                b[#b + 1] = { buyout / count, count }
            end
            i = i + 1
        end
        Prices.scanStatus = ("Reading auctions... %d / %d"):format(i, total)
        ns.UI:Refresh()
        if i < total then C_Timer.After(0, step) else finish() end
    end
    step()
end

-- The snapshot is ready. It fires again as item details load, so read each snapshot once.
ns.On("REPLICATE_ITEM_LIST_UPDATE", function()
    if scanning and Prices.scanStatus == "Waiting for the auction house..." then
        Prices.scanStatus = "Reading auctions..."
        processScan()
    elseif not scanning and ahOpen and time() - lastRead > 120 then
        -- StealthCombatUI (or another addon) asked for it: read it too
        scanning = true
        ns.db.lastFullScan = math.max(ns.db.lastFullScan or 0, time())
        Prices.scanStatus = "Reading auctions..."
        processScan()
    end
end)

-- Scan by itself when you open the auction house
local autoTicker
local function stopAuto() if autoTicker then autoTicker:Cancel() autoTicker = nil end end
-- Artisan Ledger is the scanner (StealthCombatUI reads its prices through ArtisanLedgerAPI).
-- If an older StealthCombatUI asks first, its snapshot is read instead and the cooldown is shared.
function Prices:WillScanAutomatically()
    return ns.db.settings.autoScan ~= false
end
local function tryAuto()
    if not ahOpen or scanning then stopAuto() return end
    if lastRequest() + SCAN_COOLDOWN > time() then stopAuto() return end
    if selling() then return end -- wait until you're back on Browse
    stopAuto()
    Prices:StartFullScan(true)
end

ns.On("AUCTION_HOUSE_SHOW", function()
    ahOpen = true
    ns.UI:ShowScanButton(true)
    stopAuto()
    if Prices:WillScanAutomatically() and C_AuctionHouse and C_AuctionHouse.ReplicateItems then
        -- a moment after opening, so an older StealthCombatUI's own request (at 1s) is seen first
        C_Timer.After(1.5, tryAuto)
        if C_Timer.NewTicker then autoTicker = C_Timer.NewTicker(2, tryAuto) end
    end
end)

ns.On("AUCTION_HOUSE_CLOSED", function()
    ahOpen = false
    stopAuto()
    ns.UI:ShowScanButton(false)
end)

function Prices:IsAHOpen() return ahOpen end
function Prices:IsScanning() return scanning end

------------------------------------------------------------------------
-- Merchants
------------------------------------------------------------------------
local function readMerchantItem(i)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(i)
        if info then return info.price, info.stackCount, info.hasExtendedCost end
    end
    if GetMerchantItemInfo then
        local _, _, price, quantity, _, _, _, extendedCost = GetMerchantItemInfo(i)
        return price, quantity, extendedCost
    end
end

local function scanMerchant()
    local n = GetMerchantNumItems and GetMerchantNumItems() or 0
    local now = time()
    for i = 1, n do
        local itemID = GetMerchantItemID and GetMerchantItemID(i)
        local price, stack, extended = readMerchantItem(i)
        if itemID and price and price > 0 and not extended and not isPoison(itemID, true) then
            ns.db.prices.vendor[itemID] = { unit = price / math.max(stack or 1, 1), t = now }
            if ns.PricesChanged then ns.PricesChanged() end
        end
    end
    if n > 0 and ArtisanLedgerAPI then ArtisanLedgerAPI.PricesChanged() end
end

ns.On("MERCHANT_SHOW", function() C_Timer.After(0.2, scanMerchant) end)
ns.On("MERCHANT_UPDATE", scanMerchant)

------------------------------------------------------------------------
-- Tooltip: one tidy block. Best choice first, one option per line, values on the right.
------------------------------------------------------------------------
local function shortAgo(t)
    local d = time() - (t or 0)
    if d < 3600 then return math.max(1, math.floor(d / 60)) .. "m ago" end
    if d < 86400 then return math.floor(d / 3600) .. "h ago" end
    return math.floor(d / 86400) .. "d ago"
end

local DIM = { 0.72, 0.72, 0.72 }
local GOOD = { 0.25, 1, 0.25 }
local GOOD_CB = { 0.3, 0.72, 1 }
local OPTION = { ah = "Sell on the auction house", vendor = "Sell to a vendor", de = "Disenchant" }
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t "

function Prices:AddTooltip(tooltip, itemID)
    local manual = self:Manual(itemID)
    local ah, stale, t, src = self:AH(itemID)
    local vendor = self:VendorBuy(itemID)
    local cmp = ns.Disenchant and ns.Disenchant:Compare(itemID, 1, false)
    local options = 0
    if cmp then options = (cmp.vendor and 1 or 0) + (cmp.ah and 1 or 0) + (cmp.de and 1 or 0) end
    if not (manual or ah or vendor or options >= 2) then return end

    tooltip:AddLine(" ")
    local good = ns.db.settings.colorblind and GOOD_CB or GOOD
    if options >= 2 then
        tooltip:AddDoubleLine("|cffd9a441Artisan Ledger|r", "best choice", 1, 1, 1, DIM[1], DIM[2], DIM[3])
        -- best option first, then the rest from most to least valuable
        local order = {}
        for _, k in ipairs({ "ah", "de", "vendor" }) do if cmp[k] then order[#order + 1] = k end end
        table.sort(order, function(x, y)
            if x == cmp.best then return true end
            if y == cmp.best then return false end
            return cmp[x] > cmp[y]
        end)
        for _, k in ipairs(order) do
            local label = OPTION[k]
            if k == "ah" then label = label .. " (after cut)" end
            local value = ((k == "de" and cmp.deMissing) and "~" or "") .. ns.Money(cmp[k], true)
            if k == cmp.best then
                tooltip:AddDoubleLine(CHECK .. label, value, good[1], good[2], good[3], good[1], good[2], good[3])
            else
                tooltip:AddDoubleLine("     " .. label, value, DIM[1], DIM[2], DIM[3], DIM[1], DIM[2], DIM[3])
            end
        end
    else
        tooltip:AddLine("|cffd9a441Artisan Ledger|r")
    end
    -- the prices behind it, in a quieter colour
    if manual then tooltip:AddDoubleLine("Your price", ns.Money(manual, true), 1, 0.82, 0, 1, 1, 1) end
    if ah then
        tooltip:AddDoubleLine((src == "web" and "Market value (Umbral Market), " or "Lowest auction, ") .. shortAgo(t) .. (stale and " (old)" or ""), ns.Money(ah, true),
            DIM[1], DIM[2], DIM[3], 1, 1, 1)
        if src == "web" then tooltip:AddLine("Data by Umbral Market: umbralmarket.com/forever", DIM[1], DIM[2], DIM[3]) end
    end
    if vendor then tooltip:AddDoubleLine("Vendors sell it for", ns.Money(vendor, true), DIM[1], DIM[2], DIM[3], 1, 1, 1) end
    local _, avg, change = self:Trend(itemID)
    if avg then
        tooltip:AddDoubleLine("7-day average  " .. ns.Change(change), ns.Money(avg, true), DIM[1], DIM[2], DIM[3], 1, 1, 1)
    end
end
function Prices:OnLogin()
    self:PruneHistory()
    self:ImportWeb()
    if not (TooltipDataProcessor and Enum and Enum.TooltipDataType) then return end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        local itemID = data and data.id
        if not itemID or not ns.Readable(itemID) then return end
        if isPoison(itemID, true) then return end -- nothing about poisons
        Prices:AddTooltip(tooltip, itemID)
        if ns.Alts then ns.Alts:AddTooltip(tooltip, itemID) end
    end)
end
