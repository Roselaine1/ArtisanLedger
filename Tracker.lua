-- Watches every craft and books its profit or loss
local _, ns = ...
local Tracker = ns.Module("Tracker")

local LOG_CAP = 1000
local open = {}            -- crafts waiting for their output to land in bags
local snapshot = {}        -- [itemID] = bag count before the next craft
ns.session = { crafts = 0, cost = 0, value = 0 }

local function remember(itemID)
    if itemID then snapshot[itemID] = ns.ItemCount(itemID) end
end

-- Start-of-craft snapshots (cast-time crafts and instant ones)
local function onCraftStart(recipeID)
    local rec = ns.db.recipes[recipeID]
    if not (rec and rec.out) then return end
    if ns.Recipes.IsPoison(rec) then return end -- poisons are not tracked
    for _, e in ipairs(open) do
        if e.out == rec.out then return end -- previous craft of this item still landing
    end
    remember(rec.out)
end

function Tracker:OnLogin()
    if C_TradeSkillUI then
        if C_TradeSkillUI.CraftRecipe then
            hooksecurefunc(C_TradeSkillUI, "CraftRecipe", function(recipeID) onCraftStart(recipeID) end)
        end
        if C_TradeSkillUI.CraftEnchant then
            hooksecurefunc(C_TradeSkillUI, "CraftEnchant", function(recipeID) onCraftStart(recipeID) end)
        end
    end
end

ns.On("UNIT_SPELLCAST_START", function(unit, _, spellID)
    if unit ~= "player" or not ns.Readable(spellID) then return end
    if ns.db.recipes[spellID] then onCraftStart(spellID) end
end)

------------------------------------------------------------------------
-- Booking
------------------------------------------------------------------------
local function report(e)
    if not ns.db.settings.chatReport then return end
    local name = e.link or e.n
    local qty = (e.qty and e.qty ~= 1) and (" x" .. e.qty) or ""
    local parts = {
        name .. qty .. ":",
        "cost " .. (e.cost and ns.Money(e.cost) or "|cff888888?|r"),
        "value " .. (e.value and ns.Money(e.value) or "|cff888888?|r") .. (e.src and (" (" .. e.src .. ")") or ""),
        "=> " .. ns.Profit(e.profit),
    }
    if e.missing then parts[#parts + 1] = "|cffff9933[some prices unknown]|r" end
    ns.Print(table.concat(parts, "  "))
end

local function finalize(e)
    if e.done then return end
    e.done = true
    -- Recompute the value with the real yield (procs, multi-output recipes)
    if e.out then
        local value, src = ns.Prices:ProductValue(e.out, e.qty)
        e.value, e.src = value, src
        local _, link = ns.ItemInfo(e.out)
        e.link = link
    end
    if e.cost and e.value then e.profit = e.value - e.cost end

    local log = ns.char.log
    log[#log + 1] = {
        t = e.t, id = e.id, n = e.n, out = e.out, qty = e.qty,
        cost = e.cost, value = e.value, profit = e.profit, src = e.src, missing = e.missing,
    }
    while #log > LOG_CAP do table.remove(log, 1) end

    if e.cost and e.value then
        for _, tot in ipairs({ ns.char.totals, ns.session }) do
            tot.crafts = tot.crafts + 1
            tot.cost = tot.cost + e.cost
            tot.value = tot.value + e.value
        end
    end
    Tracker.lastServiceRecipe = (not e.out) and e.id or Tracker.lastServiceRecipe
    report(e)
    ns.UI:Refresh()
    if ns.Anim then ns.Anim:Flourish(e.profit) end
    if ns.Minimap and e.profit and e.profit >= 0 then ns.Minimap:Pulse() end
end

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not ns.Readable(spellID) then return end
    local rec = ns.db.recipes[spellID]
    if not rec then return end
    if ns.Recipes.IsPoison(rec) then return end -- poisons are not tracked

    -- Cost is locked in now, at the prices you know at the moment of crafting
    local est = ns.Recipes:Estimate(spellID, rec.qmin or 1)
    local e = {
        t = time(), id = spellID, n = rec.n, out = rec.out,
        qty = rec.qmin or 1, cost = est and est.cost,
        missing = est and #est.missing > 0 or nil,
        before = rec.out and snapshot[rec.out],
    }
    if not rec.out then
        e.value = est and est.value
        e.src = est and est.valueSource
        finalize(e)
        return
    end
    open[#open + 1] = e
    -- If bags never report a change (output mailed, bags full...), book the expected yield
    C_Timer.After(3, function()
        if not e.done then
            for i, o in ipairs(open) do if o == e then table.remove(open, i) break end end
            finalize(e)
            remember(e.out)
        end
    end)
end)

-- The authoritative result, when the client sends it
ns.On("TRADE_SKILL_ITEM_CRAFTED_RESULT", function(result)
    if type(result) ~= "table" or not result.itemID then return end
    for i, e in ipairs(open) do
        if e.out == result.itemID and not e.done then
            e.qty = result.quantity or e.qty
            table.remove(open, i)
            finalize(e)
            remember(e.out)
            return
        end
    end
end)

-- Fallback: measure the real yield from the bags
ns.On("BAG_UPDATE_DELAYED", function()
    local i = 1
    while i <= #open do
        local e = open[i]
        local now = ns.ItemCount(e.out)
        if e.before and now > e.before then
            e.qty = now - e.before
            table.remove(open, i)
            finalize(e)
            snapshot[e.out] = now
        else
            i = i + 1
        end
    end
end)

------------------------------------------------------------------------
-- Summaries for the UI
------------------------------------------------------------------------
-- Per-recipe totals from the log: { [recipeID] = { crafts, cost, value, profit, n } }
function Tracker:ByRecipe()
    local out = {}
    for _, e in ipairs(ns.View().log or {}) do
        local r = out[e.id]
        if not r then r = { crafts = 0, cost = 0, value = 0, n = e.n, out = e.out, priced = 0 } out[e.id] = r end
        r.crafts = r.crafts + 1
        if e.cost and e.value then
            r.cost = r.cost + e.cost
            r.value = r.value + e.value
            r.priced = r.priced + 1
        end
    end
    for _, r in pairs(out) do r.profit = r.value - r.cost end
    return out
end
