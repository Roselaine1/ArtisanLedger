-- Deals: after each auction house scan, the listings worth grabbing.
--   vendor  - listed for less than a vendor pays for it: buy it, sell it to a vendor, keep the difference
--   under   - a material vendors sell, listed for less than the vendor charges
--   cheap   - a material your recipes use, well under its usual price
-- Buying always takes your click or key press: the game doesn't let an addon spend gold on its
-- own. One key (Key Bindings > Artisan Ledger) searches, buys and confirms, deal after deal, and
-- the live price is checked against the deal's limit before every purchase.
local _, ns = ...
local Deals = ns.Module("Deals")

Deals.MIN_SAVING = 2000  -- and saves at least 20 silver on what's listed that cheap
Deals.MIN_FLIP = 100     -- a vendor flip must clear at least 1 silver
Deals.MAX_QTY = 200      -- never more than this many of one item per deal

Deals.list = {}  -- current deals, best first
local byID = {}  -- [itemID] = deal
local alerted = {} -- [itemID] = limit we last told you about (no repeats each scan)

function Deals:OnInit()
    local S = ns.db.settings
    S.deals = S.deals ~= false
    S.dealVendorPct = S.dealVendorPct or 95 -- pay at most this % of what a vendor pays
    S.dealCheapPct = S.dealCheapPct or 70   -- materials: at most this % of the usual price
end

local function isCommodity(itemID)
    if C_AuctionHouse and C_AuctionHouse.GetItemCommodityStatus and Enum and Enum.ItemCommodityStatus then
        local ok, st = pcall(C_AuctionHouse.GetItemCommodityStatus, itemID)
        if ok and st == Enum.ItemCommodityStatus.Item then return false end
    end
    return true
end

local function sellPrice(itemID)
    local _, _, _, _, sell = ns.ItemInfo(itemID)
    return sell
end

-- Units listed at or under `limit`, what buying all of them costs, the lowest price, and listings
local function under(list, limit)
    local qty, cost, low, n = 0, 0, nil, 0
    for _, b in ipairs(list) do
        if b[1] <= limit then
            local c = b[2] or 1
            qty, cost, n = qty + c, cost + b[1] * c, n + 1
        end
        if not low or b[1] < low then low = b[1] end
    end
    return qty, cost, low, n
end

-- The usual price, from before this scan: the 7-day average, else the last scan's price
local function usual(itemID, prev)
    local _, avg = ns.Prices:Trend(itemID)
    if avg and avg > 0 then return avg end
    local p = prev and prev[itemID]
    return p and p.unit
end

-- buckets[itemID] = { {unit, count}, ... } from the scan; prev[itemID] = { unit, t } before it
function Deals:Find(buckets, prev)
    local found = {}
    for itemID, list in pairs(buckets) do
        local deal
        -- 1. less than a vendor pays you
        local sell = sellPrice(itemID)
        if sell and sell > 0 then
            local limit = math.min(sell - 1, math.floor(sell * (ns.db.settings.dealVendorPct or 95) / 100))
            local qty, cost = under(list, limit)
            if qty > 0 then
                qty = math.min(qty, self.MAX_QTY)
                local gain = sell * qty - cost
                if gain >= self.MIN_FLIP then
                    deal = { kind = "vendor", limit = limit, qty = qty, gain = gain, ref = sell }
                end
            end
        end
        -- 2./3. materials your recipes use
        if not deal and ns.Materials.IsReagent(itemID) then
            local vend = ns.Prices:VendorBuy(itemID)
            if vend and vend > 0 then
                local limit = math.floor(vend * 0.9)
                local qty, cost = under(list, limit)
                qty = math.min(qty, self.MAX_QTY)
                if qty > 0 and vend * qty - cost >= self.MIN_FLIP then
                    deal = { kind = "under", limit = limit, qty = qty, gain = vend * qty - cost, ref = vend }
                end
            else
                local u = usual(itemID, prev)
                if u and u > 0 then
                    local limit = math.floor(u * (ns.db.settings.dealCheapPct or 70) / 100)
                    local qty, cost = under(list, limit)
                    qty = math.min(qty, self.MAX_QTY)
                    if qty > 0 and u * qty - cost >= self.MIN_SAVING then
                        deal = { kind = "cheap", limit = limit, qty = qty, gain = u * qty - cost, ref = u }
                    end
                end
            end
        end
        if deal then
            deal.id = itemID
            local _, _, low, listings = under(list, deal.limit)
            deal.low = low
            -- presses it takes: one for a material (bought in one go), one per listing otherwise
            deal.presses = isCommodity(itemID) and 1 or math.max(1, listings)
            -- search, then confirm: a material costs two presses less the one the shopper saves you
            deal.rate = deal.gain / deal.presses
            found[#found + 1] = deal
        end
    end
    -- the best route: most gold per key press first
    table.sort(found, function(a, b)
        if a.rate ~= b.rate then return a.rate > b.rate end
        return a.gain > b.gain
    end)
    return found
end

function Deals:OnScan(buckets, names, prev)
    if not ns.db.settings.deals then self:Set({}) return end
    local found = self:Find(buckets, prev)
    self:Set(found)
    -- tell you about the new ones (or ones that got cheaper)
    local new = {}
    for _, d in ipairs(found) do
        if not alerted[d.id] or d.limit < alerted[d.id] then new[#new + 1] = d end
        alerted[d.id] = d.limit
    end
    if #new == 0 then return end
    local parts = {}
    for i = 1, math.min(3, #new) do parts[i] = self:Short(new[i], names and names[new[i].id]) end
    ns.Print(("%d deal%s: %s%s. They're in the shopper; Buy (or your Buy-next key) grabs them.")
        :format(#new, #new == 1 and "" or "s", table.concat(parts, "; "), #new > 3 and (" and " .. (#new - 3) .. " more") or ""))
    if PlaySound and SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN then pcall(PlaySound, SOUNDKIT.AUCTION_WINDOW_OPEN) end
    if ns.Shopping.ShowPanel and ns.Shopping:IsAHOpen() then ns.Shopping:ShowPanel() ns.Shopping:UpdatePanel() end
end

function Deals:Set(list)
    self.list = list
    byID = {}
    for _, d in ipairs(list) do byID[d.id] = d end
end

function Deals:Get(itemID) return byID[itemID] end

-- Everything on the route: total gain and presses
function Deals:Totals()
    local gain, presses = 0, 0
    for _, d in ipairs(self.list) do gain, presses = gain + d.gain, presses + d.presses end
    return gain, presses
end

-- Bought some: the deal shrinks, and goes when it's used up
function Deals:Bought(itemID, qty)
    local d = byID[itemID]
    if not d then return end
    d.qty = d.qty - (qty or d.qty)
    if d.qty <= 0 then
        byID[itemID] = nil
        for i, x in ipairs(self.list) do if x.id == itemID then table.remove(self.list, i) break end end
    end
end

-- Gone from the auction house (someone else bought it)
function Deals:Drop(itemID) self:Bought(itemID, nil) end

local WHY = { vendor = "vendors pay", under = "vendor price", cheap = "usually" }
function Deals:Why(d)
    return WHY[d.kind] .. " " .. ns.Money(d.ref, true, true)
end

function Deals:Short(d, name)
    name = name or ns.ItemInfo(d.id) or ("item " .. d.id)
    return ("%s x%d at %s (%s), +%s"):format(name, d.qty, ns.Money(d.low or d.limit, true, true), self:Why(d), ns.Money(d.gain, true, true))
end

-- The shopper's view of a deal: what to buy and the most to pay each
function Deals:Entry(itemID)
    local d = byID[itemID]
    if not d then return nil end
    return { id = d.id, need = d.qty, have = 0, buy = d.qty, unit = d.low, src = "deal", cost = (d.low or d.limit) * d.qty,
        name = ns.ItemInfo(d.id) or ("Item " .. d.id), deal = d, maxUnit = d.limit, from = { "deal: " .. self:Why(d) } }
end
