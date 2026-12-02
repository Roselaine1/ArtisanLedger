-- Gold earned and spent, per character, by where it happened
local _, ns = ...
local G = ns.Module("Gold")

local KEEP_DAYS = 400
G.CATEGORIES = {
    { key = "vendor", label = "Vendors (buying, selling, repairs)" },
    { key = "ah", label = "Auction House (buyouts, bids, deposits)" },
    { key = "ahsale", label = "Auction sales (collected from mail)" },
    { key = "mail", label = "Mail (other)" },
    { key = "trainer", label = "Trainers" },
    { key = "loot", label = "Loot" },
    { key = "pickpocket", label = "Pickpocketing" },
    { key = "lockbox", label = "Lockboxes" },
    { key = "quest", label = "Quests" },
    { key = "travel", label = "Flight paths" },
    { key = "trade", label = "Trades with players" },
    { key = "other", label = "Other" },
}
G.PERIODS = {
    { key = "session", label = "This session" },
    { key = "today", label = "Today" },
    { key = "week", label = "Last 7 days" },
    { key = "all", label = "All time" },
}

local last
local open = {}            -- which money-related windows are open
local questUntil = 0
local pendingMail          -- "ahsale" or "mail" for the next money taken from mail
G.session = {}

local function today() return math.floor(time() / 86400) end

-- Another addon (StealthCombatUI) can say what the next money is: pickpocketing, a lockbox.
local override, overrideUntil = nil, 0
function G:SetSource(cat, seconds)
    override, overrideUntil = cat, GetTime() + (seconds or 2)
    local known = false
    for _, c in ipairs(G.CATEGORIES) do if c.key == cat then known = true end end
    if not known then table.insert(G.CATEGORIES, { key = cat, label = cat }) end
end

local function category()
    if override and GetTime() <= overrideUntil then return override end
    if open.mail then return pendingMail or "mail" end
    if open.ah then return "ah" end
    if open.merchant then return "vendor" end
    if open.trainer then return "trainer" end
    if open.taxi then return "travel" end
    if open.trade then return "trade" end
    if open.loot then return "loot" end
    if GetTime() < questUntil then return "quest" end
    return "other"
end

local function add(bucket, cat, delta)
    local b = bucket[cat]
    if not b then b = { e = 0, s = 0 } bucket[cat] = b end
    if delta > 0 then b.e = b.e + delta else b.s = b.s - delta end
end

local function record(delta)
    if delta == 0 or not ns.char then return end
    local cat = category()
    ns.char.gold = ns.char.gold or { days = {} }
    local days = ns.char.gold.days
    local d = today()
    days[d] = days[d] or {}
    add(days[d], cat, delta)
    add(G.session, cat, delta)
    if cat == "ahsale" or cat == "mail" then pendingMail = nil end
    if ns.UI then ns.UI:Refresh() end
end

function G:OnLogin()
    last = GetMoney()
    ns.char.gold = ns.char.gold or { days = {} }
    local cutoff = today() - KEEP_DAYS
    for d in pairs(ns.char.gold.days) do if d < cutoff then ns.char.gold.days[d] = nil end end
    -- tell AH sale money apart from other mail money
    if TakeInboxMoney then
        hooksecurefunc("TakeInboxMoney", function(i)
            local kind = GetInboxInvoiceInfo and GetInboxInvoiceInfo(i)
            pendingMail = (kind == "seller") and "ahsale" or "mail"
        end)
    end
    if AutoLootMailItem then
        hooksecurefunc("AutoLootMailItem", function(i)
            local kind = GetInboxInvoiceInfo and GetInboxInvoiceInfo(i)
            pendingMail = (kind == "seller") and "ahsale" or "mail"
        end)
    end
end

ns.On("PLAYER_MONEY", function()
    local now = GetMoney()
    if last then record(now - last) end
    last = now
end)

local function flag(name, value) return function() open[name] = value end end
ns.On("MERCHANT_SHOW", flag("merchant", true))       ns.On("MERCHANT_CLOSED", flag("merchant", false))
ns.On("AUCTION_HOUSE_SHOW", flag("ah", true))        ns.On("AUCTION_HOUSE_CLOSED", flag("ah", false))
ns.On("MAIL_SHOW", flag("mail", true))               ns.On("MAIL_CLOSED", flag("mail", false))
ns.On("TRAINER_SHOW", flag("trainer", true))         ns.On("TRAINER_CLOSED", flag("trainer", false))
ns.On("TAXIMAP_OPENED", flag("taxi", true))          ns.On("TAXIMAP_CLOSED", function() C_Timer.After(1, function() open.taxi = false end) end)
ns.On("TRADE_SHOW", flag("trade", true))             ns.On("TRADE_CLOSED", function() C_Timer.After(1, function() open.trade = false end) end)
ns.On("LOOT_OPENED", flag("loot", true))             ns.On("LOOT_CLOSED", function() C_Timer.After(0.5, function() open.loot = false end) end)
ns.On("QUEST_TURNED_IN", function() questUntil = GetTime() + 3 end)
ns.On("QUEST_COMPLETE", function() questUntil = GetTime() + 30 end)

-- Totals for a character and period: { [cat] = { e, s } }, plus .earned/.spent
function G:Totals(who, period)
    local out = {}
    local function merge(bucket)
        for cat, v in pairs(bucket) do add(out, cat, v.e) add(out, cat, -v.s) end
    end
    if period == "session" then
        if who == ns.char then merge(G.session) end
    else
        local days = who and who.gold and who.gold.days or {}
        local from = (period == "today" and today()) or (period == "week" and today() - 6) or -math.huge
        for d, bucket in pairs(days) do if d >= from then merge(bucket) end end
    end
    local e, s = 0, 0
    for _, v in pairs(out) do e = e + v.e s = s + v.s end
    out.earned, out.spent = e, s
    return out
end
