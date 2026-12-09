-- Shopping list + auction house shopper.
--   * Add recipes ("make 10 Thick Armor Kits") or single materials. The list works out what each
--     recipe needs, counts what you already have (bags and bank) and keeps "still to buy" up to date
--     as your bags change. Crafting a listed recipe counts it down.
--   * At the auction house a panel opens beside it: it searches each item you still need, shows the
--     price for exactly the quantity you're missing, buys on your click (with a price check first),
--     and moves on to the next item by itself once you have enough.
-- It never changes Blizzard's auction house window: it only sits next to it and uses the AH API.
local _, ns = ...
local Shop = ns.Module("Shopping")

------------------------------------------------------------------------
-- The list (per character)
------------------------------------------------------------------------
local function data()
    local c = ns.char
    if not c then return { recipes = {}, items = {} } end
    c.shopping = c.shopping or {}
    c.shopping.recipes = c.shopping.recipes or {}
    c.shopping.items = c.shopping.items or {}
    return c.shopping
end
Shop.Data = data

local listeners = {}
function Shop:OnChange(fn) listeners[#listeners + 1] = fn end
function Shop:Changed()
    for _, fn in ipairs(listeners) do pcall(fn) end
end

function Shop:AddRecipe(recipeID, crafts)
    local d = data()
    d.recipes[recipeID] = (d.recipes[recipeID] or 0) + math.max(1, crafts or 1)
    self:Changed()
end

function Shop:SetRecipe(recipeID, crafts)
    data().recipes[recipeID] = (crafts and crafts > 0) and crafts or nil
    self:Changed()
end

function Shop:AddItem(itemID, qty)
    local d = data()
    d.items[itemID] = (d.items[itemID] or 0) + math.max(1, qty or 1)
    self:Changed()
end

function Shop:SetItem(itemID, qty)
    data().items[itemID] = (qty and qty > 0) and qty or nil
    self:Changed()
end

function Shop:Clear()
    local d = data()
    wipe(d.recipes) wipe(d.items)
    self:Changed()
end

function Shop:IsEmpty()
    local d = data()
    if next(d.recipes) ~= nil or next(d.items) ~= nil then return false end
    for _, items in pairs(d.external or {}) do if next(items) ~= nil then return false end end
    return true
end

function Shop:RecipeCrafts(recipeID) return data().recipes[recipeID] end

-- The recipes on the list are your craft queue. The next batch you can make right now:
-- returns recipeID, count, rec  or  nil, reason
function Shop:NextCraft()
    local d = data()
    local ids = {}
    for rid in pairs(d.recipes) do ids[#ids + 1] = rid end
    if #ids == 0 then return nil, "Nothing queued: add a recipe to the shopping list." end
    table.sort(ids, function(a, b)
        local ra, rb = ns.db.recipes[a], ns.db.recipes[b]
        return ((ra and ra.n) or "") < ((rb and rb.n) or "")
    end)
    local cur = ns.Recipes.currentProfession
    local wrongProf
    for _, rid in ipairs(ids) do
        local rec = ns.db.recipes[rid]
        if rec then
            if rec.prof ~= cur then wrongProf = wrongProf or rec
            else
                local n = ns.UI.Craftable(rid) or 0
                if n > 0 then return rid, math.min(d.recipes[rid], n), rec end
            end
        end
    end
    if wrongProf and not cur then
        local p = ns.char.professions[wrongProf.prof]
        return nil, "Open " .. ((p and p.name) or "the profession") .. " to craft what's queued."
    end
    return nil, "You're short on materials for everything queued."
end

-- How many crafts are queued
function Shop:QueuedCrafts()
    local n = 0
    for _, c in pairs(data().recipes) do n = n + c end
    return n
end

-- What another character's list still needs, from what that character has (bags and bank)
-- returns { { id, need, have, missing } } with missing > 0
function Shop:NeedsOf(c)
    local s = c and c.shopping
    if not s then return {} end
    local need = {}
    for rid, crafts in pairs(s.recipes or {}) do
        local rec = ns.db.recipes[rid]
        for _, r in ipairs(rec and rec.r or {}) do need[r.id] = (need[r.id] or 0) + r.q * crafts end
    end
    for id, qty in pairs(s.items or {}) do need[id] = (need[id] or 0) + qty end
    for _, items in pairs(s.external or {}) do for id, qty in pairs(items) do need[id] = (need[id] or 0) + qty end end
    local out = {}
    for id, n in pairs(need) do
        local have = ((c.bags and c.bags.items and c.bags.items[id]) or 0) + ((c.bank and c.bank.items and c.bank.items[id]) or 0)
        if n > have then out[#out + 1] = { id = id, need = n, have = have, missing = n - have } end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

-- Everything on the list: { id, need, have, buy, unit, src, cost, from = {"Thick Armor Kit x10", ...} }
-- sorted: still to buy first (most expensive first), then the ones you have.
function Shop:Needs()
    local d = data()
    local need, from, order = {}, {}, {}
    local function add(id, n, why)
        if not need[id] then need[id], from[id] = 0, {} order[#order + 1] = id end
        need[id] = need[id] + n
        if why then from[id][#from[id] + 1] = why end
    end
    for rid, crafts in pairs(d.recipes) do
        local rec = ns.db.recipes[rid]
        for _, r in ipairs(rec and rec.r or {}) do add(r.id, r.q * crafts, (rec.n or "?") .. " x" .. crafts) end
    end
    for id, qty in pairs(d.items) do add(id, qty, "added by you") end
    -- lines other addons keep in stock (StealthCombatUI restock), labelled with their name
    for source, items in pairs(d.external or {}) do
        for id, qty in pairs(items) do add(id, qty, source) end
    end
    local list, total, toBuy = {}, 0, 0
    for _, id in ipairs(order) do
        local have = ns.Bank:Have(id)
        local buy = math.max(0, need[id] - have)
        local unit, src = ns.Prices:ReagentCost(id)
        local _, _, onAlts = ns.Alts:Counts(id)
        local e = { id = id, need = need[id], have = have, buy = buy, unit = unit, src = src, alts = onAlts,
            cost = unit and unit * buy, from = from[id], name = ns.ItemInfo(id) or ("Item " .. id) }
        list[#list + 1] = e
        if buy > 0 then
            toBuy = toBuy + 1
            if e.cost then total = total + e.cost end
        end
    end
    table.sort(list, function(a, b)
        if (a.buy > 0) ~= (b.buy > 0) then return a.buy > 0 end
        if (a.cost or 0) ~= (b.cost or 0) then return (a.cost or 0) > (b.cost or 0) end
        return a.name < b.name
    end)
    return list, total, toBuy
end

-- Bag changes (buying, looting, mailing) and crafts keep the list honest
ns.On("BAG_UPDATE_DELAYED", function() Shop:Changed() end)
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not ns.Readable(spellID) then return end
    local d = ns.char and data()
    local crafts = d and d.recipes[spellID]
    if crafts then
        d.recipes[spellID] = crafts > 1 and (crafts - 1) or nil
        Shop:Changed()
    end
end)

------------------------------------------------------------------------
-- Auction house shopper
------------------------------------------------------------------------
local panel
local cur = { id = nil, state = "idle" }  -- the item being shopped right now
Shop.cur = cur
local ahOpen = false
local skipped = {}

local function isCommodity(itemID)
    if C_AuctionHouse and C_AuctionHouse.GetItemCommodityStatus and Enum and Enum.ItemCommodityStatus then
        local ok, st = pcall(C_AuctionHouse.GetItemCommodityStatus, itemID)
        if ok and st == Enum.ItemCommodityStatus.Item then return false end
    end
    return true -- crafting materials are commodities in the modern auction house
end

local function priceSorts()
    local order = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
    return { { sortOrder = order, reverseSort = false } }
end

-- The next item still to buy (after `after`, wrapping round; skipped items are passed over)
function Shop:NextToBuy(after)
    local todo = {}
    for _, e in ipairs((self:Needs())) do
        if e.buy > 0 and not skipped[e.id] and e.id ~= after then todo[#todo + 1] = e end
    end
    if todo[1] then return todo[1] end
    -- then the deals from the last scan
    for _, d in ipairs(ns.Deals and ns.Deals.list or {}) do
        if not skipped[d.id] and d.id ~= after then return ns.Deals:Entry(d.id) end
    end
end

function Shop:Entry(itemID)
    for _, e in ipairs((self:Needs())) do if e.id == itemID and e.buy > 0 then return e end end
    local deal = ns.Deals and ns.Deals:Entry(itemID)
    if deal then return deal end
    for _, e in ipairs((self:Needs())) do if e.id == itemID then return e end end
end

-- A deal only buys what's listed at or under its limit
local function dealRows(rows, maxUnit)
    if not maxUnit then return rows end
    local out = {}
    for _, r in ipairs(rows) do if r.unit <= maxUnit then out[#out + 1] = r end end
    return out
end
local function available(rows) local n = 0 for _, r in ipairs(rows) do n = n + r.qty end return n end

-- Search the AH for an item (waits politely if the AH is throttling)
function Shop:Search(itemID)
    if not (ahOpen and C_AuctionHouse and itemID) then return end
    -- remember the usual price before this search updates it, to warn about expensive listings
    if cur.id ~= itemID or not cur.usual then
        local e = self:Entry(itemID)
        cur.usual = e and e.unit
    end
    cur.id, cur.state, cur.result, cur.quote = itemID, "searching", nil, nil
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
        cur.waiting = true
    else
        cur.waiting = nil
        local ok = pcall(C_AuctionHouse.SendSearchQuery, C_AuctionHouse.MakeItemKey(itemID), priceSorts(), true)
        if not ok then cur.state = "error" end
    end
    self:UpdatePanel()
end

function Shop:Select(itemID)
    skipped[itemID] = nil
    cur.usual = nil
    self:Search(itemID)
end

function Shop:Skip()
    if not cur.id then return end
    skipped[cur.id] = true
    local nxt = self:NextToBuy(cur.id)
    if nxt then self:Search(nxt.id) else cur.id, cur.state = nil, "done" self:UpdatePanel() end
end

-- Walk the cheapest listings until we have `qty`: returns total, units available, highest unit price
local function priceFor(rows, qty)
    local total, got, top = 0, 0, 0
    for _, r in ipairs(rows) do
        if got >= qty then break end
        local take = math.min(r.qty, qty - got)
        total, got, top = total + take * r.unit, got + take, r.unit
    end
    return total, got, top
end
Shop.PriceFor = priceFor

local function onCommodityResults(itemID)
    if itemID ~= cur.id or not C_AuctionHouse.GetNumCommoditySearchResults then return end
    local n = C_AuctionHouse.GetNumCommoditySearchResults(itemID) or 0
    local rows, avail = {}, 0
    for i = 1, math.min(n, 200) do
        local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
        if r and r.unitPrice and r.quantity and not r.containsOwnerItem then
            rows[#rows + 1] = { unit = r.unitPrice, qty = r.quantity }
            avail = avail + r.quantity
        end
    end
    cur.result = { kind = "commodity", rows = rows, available = avail }
    cur.state = #rows > 0 and "ready" or "none"
    Shop:UpdatePanel()
    -- get the exact price straight away, so your one press confirms
    if cur.state == "ready" then Shop:PreQuote() end
end

-- Asking for the price needs no key press; only confirming does. So the shopper asks as soon as the
-- results are in, and your next press is the purchase. If the game wants a press for the asking
-- too, nothing comes back: then the button simply asks first.
function Shop:PreQuote()
    if not (ahOpen and cur.result and cur.result.kind == "commodity") then return end
    local e = cur.id and self:Entry(cur.id)
    if not (e and e.buy > 0) then return end
    local id = cur.id
    self:Buy()
    if cur.state == "quoting" then
        C_Timer.After(3, function()
            if cur.id == id and cur.state == "quoting" then cur.state = "ready" Shop:UpdatePanel() end
        end)
    end
end

local function onItemResults(itemKey)
    if not (itemKey and itemKey.itemID == cur.id) or not C_AuctionHouse.GetNumItemSearchResults then return end
    local n = C_AuctionHouse.GetNumItemSearchResults(itemKey) or 0
    local list = {}
    for i = 1, math.min(n, 100) do
        local r = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
        if r and r.buyoutAmount and r.buyoutAmount > 0 and not r.containsOwnerItem then
            local unit = r.buyoutAmount / math.max(1, r.quantity or 1)
            list[#list + 1] = { unit = unit, qty = r.quantity or 1, auctionID = r.auctionID, buyout = r.buyoutAmount }
        end
    end
    table.sort(list, function(a, b) return a.unit < b.unit end)
    -- a deal keeps every listing under its limit: one press each, no new search in between
    local e = Shop:Entry(itemKey.itemID)
    local queue = {}
    for _, b in ipairs(list) do if not (e and e.maxUnit) or b.unit <= e.maxUnit then queue[#queue + 1] = b end end
    local best = list[1]
    cur.result = { kind = "item", best = best, queue = queue, available = best and best.qty or 0 }
    cur.state = best and "ready" or "none"
    Shop:UpdatePanel()
end

-- Step 1 of buying: ask the AH for the real price of exactly what we need
function Shop:Buy()
    local e = cur.id and self:Entry(cur.id)
    if not (e and e.buy > 0 and cur.result) then return end
    if cur.result.kind == "item" then
        local b = cur.result.best
        if not b then return end
        if e.maxUnit then
            b = cur.result.queue and cur.result.queue[1]
            if not b then
                ns.Print("That deal is gone: nothing is left under " .. ns.Money(e.maxUnit, true) .. ".")
                ns.Deals:Drop(cur.id) return Shop:Skip()
            end
        end
        cur.lastQty, cur.lastBid = b.qty, b
        if GetMoney and GetMoney() < b.buyout then ns.Print("Not enough gold for that auction.") return end
        cur.state = "buying"
        local ok = pcall(C_AuctionHouse.PlaceBid, b.auctionID, b.buyout)
        if not ok then cur.state = "error" end
        self:UpdatePanel()
        return
    end
    local qty = math.min(e.buy, available(dealRows(cur.result.rows, e.maxUnit)))
    if qty < 1 then
        if e.maxUnit then ns.Print("That deal is gone: someone bought them first.") ns.Deals:Drop(cur.id) return Shop:Skip() end
        return
    end
    cur.state, cur.buyQty, cur.lastQty = "quoting", qty, qty
    local ok = pcall(C_AuctionHouse.StartCommoditiesPurchase, cur.id, qty)
    if not ok then cur.state = "error" end
    self:UpdatePanel()
end

-- Step 2: you saw the real total and pressed Confirm
function Shop:Confirm()
    if cur.state ~= "quoted" or not cur.quote then return end
    if GetMoney and GetMoney() < cur.quote.total then ns.Print("Not enough gold for that.") return end
    cur.state = "buying"
    local ok = pcall(C_AuctionHouse.ConfirmCommoditiesPurchase, cur.id, cur.buyQty)
    if not ok then cur.state = "error" end
    self:UpdatePanel()
end

function Shop:CancelQuote()
    if cur.state == "quoted" and C_AuctionHouse.CancelCommoditiesPurchase then pcall(C_AuctionHouse.CancelCommoditiesPurchase) end
    cur.state = cur.result and "ready" or "idle"
    cur.quote = nil
    self:UpdatePanel()
end

-- After buying, wait for the bags, then search again (still short) or move on (done)
local function afterPurchase(ok)
    if ok and cur.id and ns.Deals and ns.Deals:Get(cur.id) then ns.Deals:Bought(cur.id, cur.lastQty) end
    -- separate listings of a deal: straight on to the next one under the limit
    local q = cur.result and cur.result.queue
    if cur.lastBid and q then
        for i, b in ipairs(q) do if b == cur.lastBid then table.remove(q, i) break end end
        cur.lastBid = nil
        local e = cur.id and Shop:Entry(cur.id)
        if e and e.maxUnit and e.buy > 0 and q[1] then
            cur.result.best, cur.result.available = q[1], q[1].qty
            cur.state = "ready"
            Shop:UpdatePanel()
            return
        end
    end
    cur.state = ok and "bought" or "ready"
    Shop:UpdatePanel()
    C_Timer.After(1, function()
        if not ahOpen then return end
        local e = cur.id and Shop:Entry(cur.id)
        if e and e.buy > 0 then Shop:Search(cur.id)
        else
            local nxt = Shop:NextToBuy(cur.id)
            if nxt then cur.usual = nil Shop:Search(nxt.id) else cur.id, cur.state = nil, "done" Shop:UpdatePanel() end
        end
    end)
end

ns.On("COMMODITY_SEARCH_RESULTS_UPDATED", onCommodityResults)
ns.On("ITEM_SEARCH_RESULTS_UPDATED", onItemResults)
ns.On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function()
    if cur.waiting and cur.id then Shop:Search(cur.id) end
end)
ns.On("COMMODITY_PRICE_UPDATED", function(unitPrice, totalPrice)
    if cur.state ~= "quoting" then return end
    cur.quote = { unit = unitPrice, total = totalPrice }
    cur.state = "quoted"
    -- a deal never pays more than its limit
    local e = cur.id and Shop:Entry(cur.id)
    if e and e.maxUnit and unitPrice and unitPrice > e.maxUnit then
        Shop:CancelQuote()
        ns.Print("Skipped: the price went up to " .. ns.Money(unitPrice, true) .. " each, over this deal's " .. ns.Money(e.maxUnit, true) .. ".")
        ns.Deals:Drop(cur.id)
        Shop:Skip()
        return
    end
    Shop:UpdatePanel()
end)
ns.On("COMMODITY_PRICE_UNAVAILABLE", function()
    if cur.state == "quoting" then cur.state = "ready" ns.Print("Those auctions just sold. Searching again.") Shop:Search(cur.id) end
end)
ns.On("COMMODITY_PURCHASE_SUCCEEDED", function() afterPurchase(true) end)
ns.On("COMMODITY_PURCHASE_FAILED", function() afterPurchase(false) end)
ns.On("AUCTION_HOUSE_PURCHASE_COMPLETED", function() afterPurchase(true) end)

ns.On("AUCTION_HOUSE_SHOW", function()
    ahOpen = true
    wipe(skipped)
    local nxt = Shop:NextToBuy()
    if nxt then
        Shop:ShowPanel()
        C_Timer.After(0.5, function() if ahOpen and not cur.id then Shop:Search(nxt.id) end end)
    end
end)
ns.On("AUCTION_HOUSE_CLOSED", function()
    ahOpen = false
    cur.id, cur.state, cur.result, cur.quote = nil, "idle", nil, nil
    if panel then panel:Hide() end
end)
function Shop:IsAHOpen() return ahOpen end

-- One key for everything (Key Bindings > AddOns > Artisan Ledger): search the next item or deal,
-- buy it, confirm the price. Each press is yours; the game requires a press for every purchase.
BINDING_HEADER_ARTISANLEDGER = "Artisan Ledger"
BINDING_NAME_ARTISANLEDGER_BUYNEXT = "Buy next (shopping list and deals)"
function ArtisanLedger_BuyNext()
    if not ahOpen then return end
    Shop:ShowPanel()
    local st = cur.state
    if st == "quoted" then Shop:Confirm()
    elseif st == "ready" and cur.id and Shop:Entry(cur.id) then Shop:Buy()
    elseif st == "searching" or st == "quoting" or st == "buying" then return
    else
        local nxt = Shop:NextToBuy(st == "none" and cur.id or nil)
        if nxt then cur.usual = nil Shop:Search(nxt.id) end
    end
    Shop:UpdatePanel()
end

-- When the bags change at the AH, move on if this item is done
Shop:OnChange(function()
    if not (ahOpen and panel and panel:IsShown()) then return end
    if cur.id and (cur.state == "ready" or cur.state == "none" or cur.state == "bought") then
        local e = Shop:Entry(cur.id)
        if not e or e.buy == 0 then
            local nxt = Shop:NextToBuy(cur.id)
            if nxt then Shop:Search(nxt.id) else cur.id, cur.state = nil, "done" end
        end
    end
    Shop:UpdatePanel()
end)

------------------------------------------------------------------------
-- The panel beside the auction house
------------------------------------------------------------------------
local ROWS = 9

function Shop:BuildPanel()
    if panel then return panel end
    local UI = ns.UI
    local p = CreateFrame("Frame", "ArtisanLedgerShopper", UIParent)
    p:SetSize(380, 470)
    p:SetFrameStrata("HIGH")
    p:SetClampedToScreen(true)
    p:SetMovable(true)
    p:EnableMouse(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", p.StartMoving)
    p:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() self.moved = true end)
    ns.Skin:Decorate(p, { noArt = true, noCorners = true })
    p.title = UI.Text(p, 15) p.title:SetPoint("TOPLEFT", 14, -12) p.title:SetText("Shopping list")
    p.sum = UI.Text(p, 11, "RIGHT") p.sum:SetPoint("TOPRIGHT", -40, -14)
    p.close = UI.Button(p, "X", 22, 22) p.close:SetPoint("TOPRIGHT", -8, -8) p.close.kind = "ghost"
    p.close:SetScript("OnClick", function() p:Hide() end)

    -- the item being shopped
    p.icon = p:CreateTexture(nil, "ARTWORK") p.icon:SetSize(36, 36) p.icon:SetPoint("TOPLEFT", 14, -42)
    p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    p.name = UI.Text(p, 14) p.name:SetPoint("TOPLEFT", p.icon, "TOPRIGHT", 10, 0) p.name:SetPoint("RIGHT", -14, 0)
    p.counts = UI.Text(p, 11) p.counts:SetPoint("TOPLEFT", p.name, "BOTTOMLEFT", 0, -4) p.counts:SetPoint("RIGHT", -14, 0)
    p.result = UI.Text(p, 12) p.result:SetPoint("TOPLEFT", 14, -88) p.result:SetPoint("RIGHT", -14, 0)
    p.note = UI.Text(p, 10) p.note:SetPoint("TOPLEFT", p.result, "BOTTOMLEFT", 0, -4) p.note:SetPoint("RIGHT", -14, 0)
    p.note:SetWordWrap(true)
    p.buy = UI.Button(p, "Buy", 150, 26) p.buy:SetPoint("TOPLEFT", 14, -132)
    p.buy:SetScript("OnClick", function()
        if cur.state == "quoted" then Shop:Confirm() else Shop:Buy() end
    end)
    p.skip = UI.Button(p, "Skip", 70, 26) p.skip:SetPoint("LEFT", p.buy, "RIGHT", 6, 0) p.skip.kind = "ghost"
    p.skip:SetScript("OnClick", function() if cur.state == "quoted" then Shop:CancelQuote() else Shop:Skip() end end)
    p.again = UI.Button(p, "Search again", 110, 26) p.again:SetPoint("LEFT", p.skip, "RIGHT", 6, 0) p.again.kind = "ghost"
    p.again:SetScript("OnClick", function() if cur.id then Shop:Search(cur.id) end end)

    -- everything on the list
    p.listTitle = UI.Text(p, 12) p.listTitle:SetPoint("TOPLEFT", 14, -172) p.listTitle:SetText("On your list")
    p.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, p)
        r:SetSize(352, 24)
        r:SetPoint("TOPLEFT", 14, -192 - (i - 1) * 26)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT") r.hl:SetAllPoints() r.hl:SetColorTexture(1, 1, 1, 0.08)
        r.sel = r:CreateTexture(nil, "BACKGROUND") r.sel:SetAllPoints() r.sel:SetColorTexture(1, 0.82, 0, 0.15)
        r.icon = r:CreateTexture(nil, "ARTWORK") r.icon:SetSize(20, 20) r.icon:SetPoint("LEFT", 2, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.name = UI.Text(r, 12) r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0) r.name:SetPoint("RIGHT", -150, 0)
        r.count = UI.Text(r, 11, "RIGHT") r.count:SetPoint("RIGHT", -78, 0) r.count:SetWidth(70)
        r.cost = UI.Text(r, 11, "RIGHT") r.cost:SetPoint("RIGHT", -4, 0) r.cost:SetWidth(74)
        r:SetScript("OnClick", function(self)
            if not self.id then return end
            if IsModifiedClick("CHATLINK") then ns.UI:ItemShiftClick(self.id) return end
            Shop:Select(self.id)
        end)
        r:SetScript("OnEnter", function(self)
            if not self.e then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.e.id)
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine("Need", self.e.need, 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("Have (bags and bank)", self.e.have, 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("Still to buy", self.e.buy, 0.8, 0.8, 0.8, 1, 1, 1)
            for _, why in ipairs(self.e.from or {}) do GameTooltip:AddLine("for " .. why, 0.6, 0.6, 0.6) end
            ns.Alts:AddTooltip(GameTooltip, self.e.id)
            GameTooltip:AddLine("Click to shop for it now", 0.5, 0.8, 1)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        p.rows[i] = r
    end
    p.more = UI.Text(p, 10) p.more:SetPoint("TOPLEFT", 14, -192 - ROWS * 26 - 2)
    p.clear = UI.Button(p, "Clear list", 90, 22) p.clear:SetPoint("BOTTOMLEFT", 14, 12) p.clear.kind = "ghost"
    p.clear:SetScript("OnClick", function()
        if ns.Options and ns.Options.Confirm then ns.Options:Confirm("Clear the whole shopping list?", function() Shop:Clear() end)
        else Shop:Clear() end
    end)
    p.open = UI.Button(p, "Open ledger", 110, 22) p.open:SetPoint("BOTTOMRIGHT", -14, 12) p.open.kind = "ghost"
    p.open:SetScript("OnClick", function() if ns.Ledger then ns.Ledger:Show() end end)
    p:Hide()
    panel = p
    Shop.panel = p
    self:StylePanel()
    return p
end

function Shop:StylePanel()
    if not panel then return end
    local t = ns.UI.theme or ns.Themes.list.Default
    ns.Skin:Apply(panel, t, ns.UI.themeKey)
    panel.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    panel.listTitle:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
end

function Shop:ShowPanel()
    local p = self:BuildPanel()
    if not p.moved then
        p:ClearAllPoints()
        local ah = AuctionHouseFrame
        if ah and ah:IsShown() then p:SetPoint("TOPLEFT", ah, "TOPRIGHT", 12, 0) else p:SetPoint("RIGHT", UIParent, "RIGHT", -80, 0) end
    end
    p:Show()
    self:UpdatePanel()
end

local function M(v) return ns.Money(v) end

function Shop:UpdatePanel()
    local p = panel
    if not (p and p:IsShown()) then return end
    local list, total, toBuy = self:Needs()
    local nDeals = ns.Deals and #ns.Deals.list or 0
    p.sum:SetText((toBuy > 0 and (toBuy .. " to buy, about " .. M(total)) or ns.Good("All bought!"))
        .. (nDeals > 0 and ("   " .. ns.Good(nDeals .. " deal" .. (nDeals == 1 and "" or "s") .. ": +" .. ns.Money((ns.Deals:Totals()), true, true)
            .. " in " .. select(2, ns.Deals:Totals()) .. " presses")) or ""))

    -- current item
    local e = cur.id and self:Entry(cur.id)
    local function buttons(buyLabel, buyOn, skipLabel)
        p.buy.label:SetText(buyLabel)
        p.buy.disabled = not buyOn or nil
        p.skip.label:SetText(skipLabel or "Skip")
        ns.UI:StyleButton(p.buy) ns.UI:StyleButton(p.skip)
    end
    p.note:SetText("")
    if not e then
        p.icon:SetTexture(cur.state == "done" and "Interface\\RaidFrame\\ReadyCheck-Ready" or 134400)
        p.name:SetText(cur.state == "done" and ns.Good("Everything on your list is bought") or "Pick an item below to shop for it")
        p.counts:SetText("") p.result:SetText("")
        buttons("Buy", false)
    else
        local _, _, _, icon = ns.ItemInfo(e.id)
        p.icon:SetTexture(icon or 134400)
        p.name:SetText(e.name)
        if e.deal then
            p.counts:SetText(ns.Good("Deal") .. "  |cffc8c8c8" .. ns.Deals:Why(e.deal) .. ": up to " .. e.buy .. " at " .. ns.Money(e.maxUnit, true) .. " or less|r")
        else
            p.counts:SetText(("Need %d   have %d   |cffffd100still to buy %d|r"):format(e.need, e.have, e.buy)
                .. ((e.alts or 0) > 0 and ("   |cff80c8ffyour alts have " .. e.alts .. "|r") or ""))
        end
        local res = cur.result
        if cur.state == "searching" then
            p.result:SetText(cur.waiting and "|cff9a9a9aWaiting for the auction house...|r" or "|cff9a9a9aSearching...|r")
            buttons("Buy", false)
        elseif cur.state == "none" then
            p.result:SetText("|cffff9933None for sale right now.|r")
            p.note:SetText("Skip it for now, or farm it: Materials in the ledger shows where.")
            buttons("Buy", false)
        elseif cur.state == "error" then
            p.result:SetText("|cffff9933The auction house didn't answer.|r")
            buttons("Buy", false)
        elseif cur.state == "quoting" then
            p.result:SetText("|cff9a9a9aChecking the exact price...|r")
            buttons("Buy", false)
        elseif cur.state == "quoted" then
            local q = cur.quote
            p.result:SetText(("%d for %s  |cff9a9a9a(%s each)|r"):format(cur.buyQty, M(q.total), M(q.unit)))
            local expected = cur.usual and cur.usual * cur.buyQty
            if expected and q.total > expected * 1.25 then
                p.note:SetText("|cffff9933That's more than you usually pay (about " .. M(expected) .. "). Cancel and try later if you like.|r")
            else
                p.note:SetText("Press Confirm to buy.")
            end
            buttons("Confirm " .. ns.Money(q.total, true, true), true, "Cancel")
        elseif cur.state == "buying" then
            p.result:SetText("|cff9a9a9aBuying...|r")
            buttons("Buy", false)
        elseif cur.state == "bought" then
            p.result:SetText(ns.Good("Bought!") .. " |cff9a9a9aChecking your bags...|r")
            buttons("Buy", false)
        elseif res and res.kind == "commodity" then
            local rows = dealRows(res.rows, e.maxUnit)
            local qty = math.min(e.buy, available(rows))
            local tot, got, top = priceFor(rows, qty)
            p.result:SetText(("%d for %s  |cff9a9a9a(up to %s each)|r"):format(got, M(tot), M(top)))
            if e.deal then
                p.note:SetText(got > 0 and ("Worth " .. M(e.deal.ref * got) .. " at the " .. (e.deal.kind == "cheap" and "usual price" or "vendor") .. ".") or "|cffff9933Gone: someone bought them first.|r")
            elseif res.available < e.buy then
                p.note:SetText("|cffff9933Only " .. res.available .. " for sale: buy them, then farm or check back for the rest.|r")
            elseif cur.usual and tot > cur.usual * qty * 1.25 then
                p.note:SetText("|cffff9933Pricier than usual right now (usually about " .. M(cur.usual * qty) .. ").|r")
            end
            buttons("Buy " .. got, got > 0 and (not GetMoney or GetMoney() >= tot))
            if GetMoney and GetMoney() < tot then p.note:SetText("|cffff9933Not enough gold for all of them.|r") end
        elseif res and res.kind == "item" and res.best then
            local b = res.best
            if e.maxUnit then
                local q = res.queue or {}
                b = q[1]
                if b then
                    p.result:SetText(("%d for %s  |cff9a9a9a(%d listing%s under the limit)|r"):format(b.qty, M(b.buyout), #q, #q == 1 and "" or "s"))
                    p.note:SetText("One press per listing (the game's rule): I go straight to the next.")
                    buttons("Buy " .. b.qty, true)
                else
                    p.result:SetText("|cffff9933Nothing left under the limit.|r")
                    buttons("Buy", false)
                end
            else
                p.result:SetText(("%d for %s  |cff9a9a9a(cheapest listing)|r"):format(b.qty, M(b.buyout)))
                p.note:SetText("Sold as separate listings: I buy them one at a time and search again.")
                buttons("Buy " .. b.qty, true)
            end
        else
            p.result:SetText("")
            buttons("Buy", false)
        end
    end

    -- the list
    local shown = 0
    for _, it in ipairs(list) do
        if shown < ROWS then
            shown = shown + 1
            local r = p.rows[shown]
            r.id, r.e = it.id, it
            local _, _, _, icon = ns.ItemInfo(it.id)
            r.icon:SetTexture(icon or 134400)
            local done = it.buy == 0
            r.name:SetText(done and ("|cff9a9a9a" .. it.name .. "|r") or it.name)
            r.count:SetText(done and ns.Good("have " .. it.have) or ("|cffffd100buy " .. it.buy .. "|r"))
            r.cost:SetText(done and "" or ns.Money(it.cost, false, true))
            r.sel:SetShown(it.id == cur.id)
            r:Show()
        end
    end
    for _, d in ipairs(ns.Deals and ns.Deals.list or {}) do
        if shown < ROWS then
            shown = shown + 1
            local r = p.rows[shown]
            local it = ns.Deals:Entry(d.id)
            r.id, r.e = d.id, it
            local _, _, _, icon = ns.ItemInfo(d.id)
            r.icon:SetTexture(icon or 134400)
            r.name:SetText(it.name)
            r.count:SetText(ns.Good("deal x" .. d.qty))
            r.cost:SetText(ns.Good("+" .. ns.Money(d.gain, true, true)))
            r.sel:SetShown(d.id == cur.id)
            r:Show()
        end
    end
    for i = shown + 1, ROWS do p.rows[i]:Hide() p.rows[i].id, p.rows[i].e = nil, nil end
    p.more:SetText(#list > ROWS and ("|cff9a9a9a+" .. (#list - ROWS) .. " more|r") or "")
end
