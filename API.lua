-- Artisan Ledger: API for other addons
-- Other addons (StealthCombatUI) read prices from here instead of scanning the auction house
-- themselves: the game allows one full scan per 15 minutes per account, so two scanners would
-- fight over it. Everything here is safe to call any time after login; before that, lookups
-- return nil.
--
--   local AL = ArtisanLedgerAPI
--   if AL and AL.version >= 1 then ... end
--
-- Prices
--   AL.GetAuctionPrice(itemID)   -> unit copper, isStale, seenAt (time())     market price at the AH
--   AL.GetVendorPrice(itemID)    -> unit copper                                what vendors sell it for
--   AL.IsVendorItem(itemID)      -> bool                                       a vendor sells it
--   AL.GetCost(itemID)           -> unit copper, source                        cheapest way to get one
--   AL.GetValue(itemID, qty, bound) -> copper, way ("ah" | "vendor" | "de")    best way to cash it in:
--                                   auction (after the cut), vendor or disenchant
--   AL.OnPricesChanged(fn)       -- fn() after a scan, an AH search or a vendor visit (batched)
-- Scanning
--   AL.IsScanning(), AL.LastFullScan() -> time(), AL.CanFullScan() -> ok, why, AL.StartFullScan()
-- Shopping list (lines another addon wants kept in stock; shown with its name, never mixed
-- with the items you added yourself)
--   AL.SetShoppingItem(source, itemID, qty)   -- qty = how many to have; 0 or nil removes it
--   AL.ClearShopping(source)
-- Gold
--   AL.SetMoneySource(category, seconds)      -- money in the next `seconds` counts as this
--                                                category ("pickpocket", "lockbox")
-- Farming
--   AL.StartFarm(itemID)                      -- starts a farm run (route, spots, items per hour)
--   AL.KnowsSpots(itemID) -> bool             -- has gathered/looted this somewhere before

local _, ns = ...
local API = { version = 1 }
ArtisanLedgerAPI = API

local function ready() return ns.db ~= nil and ns.Prices ~= nil end

-- === prices ===================================================================

function API.GetAuctionPrice(itemID)
    if not ready() or type(itemID) ~= "number" then return nil end
    return ns.Prices:AH(itemID)
end

function API.GetVendorPrice(itemID)
    if not ready() or type(itemID) ~= "number" then return nil end
    return ns.Prices:VendorBuy(itemID)
end

function API.IsVendorItem(itemID)
    if not ready() or type(itemID) ~= "number" then return false end
    return ns.Prices:IsVendorItem(itemID) and true or false
end

function API.GetCost(itemID)
    if not ready() or type(itemID) ~= "number" then return nil end
    local unit, src = ns.Prices:ReagentCost(itemID)
    return unit, src
end

function API.GetValue(itemID, qty, bound)
    if not ready() or type(itemID) ~= "number" then return nil end
    qty = qty or 1
    if ns.Disenchant and ns.Disenchant.Compare then
        local ok, cmp = pcall(ns.Disenchant.Compare, ns.Disenchant, itemID, qty, bound)
        if ok and cmp and cmp.best then return cmp[cmp.best], cmp.best end
    end
    local value, src = ns.Prices:ProductValue(itemID, qty)
    if value then return value, (src == "ah" and "ah") or "vendor" end
end

local priceListeners = {}
function API.OnPricesChanged(fn) if type(fn) == "function" then priceListeners[#priceListeners + 1] = fn end end

-- Batched: a scan or a burst of searches announces once.
local announcing = false
function API.PricesChanged()
    if announcing then return end
    announcing = true
    C_Timer.After(0.5, function()
        announcing = false
        for _, fn in ipairs(priceListeners) do
            local ok, err = pcall(fn)
            if not ok then geterrorhandler()(err) end
        end
    end)
end

-- === scanning =================================================================

function API.IsScanning() return ready() and ns.Prices:IsScanning() or false end
function API.LastFullScan() return ready() and (ns.db.lastFullScan or 0) or 0 end
function API.CanFullScan()
    if not ready() then return false, "Artisan Ledger isn't ready yet." end
    return ns.Prices:CanFullScan()
end
function API.StartFullScan() if ready() then ns.Prices:StartFullScan() end end

-- === shopping list ============================================================

function API.SetShoppingItem(source, itemID, qty)
    if not (ns.char and ns.Shopping and type(source) == "string" and type(itemID) == "number") then return false end
    local d = ns.Shopping.Data()
    d.external = d.external or {}
    local list = d.external[source] or {}
    d.external[source] = list
    qty = tonumber(qty)
    local new = (qty and qty > 0) and math.floor(qty) or nil
    if list[itemID] == new then return true end
    list[itemID] = new
    if next(list) == nil then d.external[source] = nil end
    ns.Shopping:Changed()
    if ns.UI and ns.UI.Refresh then ns.UI:Refresh() end
    return true
end

function API.ClearShopping(source)
    if not (ns.char and ns.Shopping) then return end
    local d = ns.Shopping.Data()
    if d.external and d.external[source] then
        d.external[source] = nil
        ns.Shopping:Changed()
    end
end

-- === gold =====================================================================

function API.SetMoneySource(category, seconds)
    if ns.Gold and ns.Gold.SetSource then ns.Gold:SetSource(category, seconds or 2) end
end

-- === farming ==================================================================

function API.StartFarm(itemID)
    if ns.Farm and type(itemID) == "number" then ns.Farm:Start(itemID) return true end
    return false
end

function API.KnowsSpots(itemID)
    return ready() and ns.db.spots ~= nil and ns.db.spots[itemID] ~= nil
end
