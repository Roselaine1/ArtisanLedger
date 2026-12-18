-- Minimal WoW stubs to load the addon and exercise the pure logic
-- the addon folder: the one this dev folder sits in, so it runs from any clone
local dir = (arg and arg[0] or ""):match("^(.-)dev[/\\][^/\\]*$") or ""
if dir == "" then dir = "./" end
local events, scripts = {}, {}
local now = 1000000
time = function() return now end
date = os.date
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
geterrorhandler = function() return function(e) error(e) end end
hooksecurefunc = function() end
SlashCmdList = {}
UISpecialFrames = {}
C_Timer = { After = function(_, fn) fn() end }
local itemDB = {
    [2589] = { "Linen Cloth", 13, 0 },
    [2996] = { "Bolt of Linen Cloth", 25, 0 },
    [2570] = { "Linen Shirt", 30, 0 },
    [2320] = { "Coarse Thread", 2, 0 },
    [9999] = { "Soulbound Thing", 50, 1 },
}
C_Item = {
    GetItemInfo = function(id)
        local d = itemDB[id]
        if not d then return nil end
        return d[1], "|cffffffff|Hitem:" .. id .. "|h[" .. d[1] .. "]|h|r", 1, 1, 1, "", "", 20, "", 134400, d[2], 0, 0, d[3]
    end,
    GetItemCount = function() return 0 end,
}
UnitName = function() return "Tester" end
GetNormalizedRealmName = function() return "Realm" end
UnitRace = function() return "Skyborne", "Skyborne", 96 end
UnitClass = function() return "Druid", "DRUID" end
UnitFactionGroup = function() return "Horde" end
print = function(...) io.write(table.concat({ ... }, " "), "\n") end

CreateFrame = function()
    return {
        RegisterEvent = function(self, e) if e == "FAKE_EVENT" then error("unknown") end events[e] = true end,
        SetScript = function(self, k, fn) scripts[k] = fn end,
    }
end

local ns = {}
for _, f in ipairs({ "Hidden.lua", "Core.lua", "Themes.lua", "Prices.lua", "Recipes.lua", "Tracker.lua", "Bank.lua", "Leveling.lua", "Sources.lua", "UI.lua" }) do
    local chunk = assert(loadfile(dir .. f))
    chunk("ArtisanLedger", ns)
end
local fire = function(e, ...) scripts.OnEvent(nil, e, ...) end
fire("ADDON_LOADED", "ArtisanLedger")
fire("PLAYER_LOGIN")

local function eq(a, b, msg) if a ~= b then error(msg .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

-- Money parsing / formatting
eq(ns.ParseMoney("1g20s5c"), 12005, "parse 1g20s5c")
eq(ns.ParseMoney("35s"), 3500, "parse 35s")
eq(ns.ParseMoney("1.5g"), 15000, "parse 1.5g")
eq(ns.ParseMoney("120"), 120, "parse plain")
eq(ns.ParseMoney("abc"), nil, "parse bad")
ns.db.settings.coinIcons = false
eq(ns.Money(12005, true), "1g 20s 5c", "fmt")
eq(ns.Money(1234567, true, true), "123g", "short: big sums drop silver and copper")
eq(ns.Money(12005, true, true), "1g 20s", "short: drop copper when there's gold")
eq(ns.Money(305, true, true), "3s 5c", "short: small sums stay exact")
ns.db.settings.coinIcons = true
assert(ns.Money(12005):find("UI%-GoldIcon"), "coin icons by default")
ns.db.settings.colorblind = true
assert(ns.Profit(100):find("4db8ff"), "colourblind gain is blue")
assert(ns.Profit(-100):find("ff9a1a"), "colourblind loss is orange")
ns.db.settings.colorblind = false
assert(ns.Profit(100):find("40ff40"), "standard gain is green")
ns.db.settings.coinIcons = false
eq(ns.Money(-305, true), "-3s 5c", "fmt neg")
eq(ns.Money(7, true), "7c", "fmt copper")

-- Theme resolution: Skyborne Horde (race 96) -> Windshaper
local _, key = ns.Themes:Resolve()
eq(key, "SkyborneWindshaper", "skyborne theme")
eq(ns.Themes:FindByName("undead"), "Scourge", "find undead")
eq(ns.Themes:FindByName("night elf"), "NightElf", "find night elf")

-- Prices
ns.db.prices.ah[2589] = { unit = 50, t = now }
ns.db.prices.vendor[2320] = { unit = 10, t = now }
ns.db.prices.ah[2320] = { unit = 30, t = now }
ns.db.prices.ah[2570] = { unit = 400, t = now - 10 * 86400 } -- stale
local c, src = ns.Prices:ReagentCost(2320)
eq(c, 10, "cheapest reagent") eq(src, "vendor", "reagent src")
local v, vs, stale = ns.Prices:ProductValue(2570, 1)
eq(v, 380, "ah after 5% cut") eq(vs, "ah", "value src") eq(stale, true, "stale flag")
v, vs = ns.Prices:ProductValue(9999, 2)
eq(v, 100, "BoP vendor only") eq(vs, "vendor (BoP)", "bop src")

-- Recipe estimate: Linen Shirt = 2 bolts? use cloth + thread
ns.db.recipes[2393] = { n = "Linen Shirt", out = 2570, qmin = 1, qmax = 1, prof = 197,
    r = { { id = 2589, q = 2 }, { id = 2320, q = 1 } } }
local est = ns.Recipes:Estimate(2393)
eq(est.cost, 110, "est cost") eq(est.value, 380, "est value") eq(est.profit, 270, "est profit")

-- Missing price
ns.db.recipes[1] = { n = "Mystery", out = 2996, qmin = 1, r = { { id = 424242, q = 1 } } }
est = ns.Recipes:Estimate(1)
eq(est.cost, nil, "missing cost") eq(#est.missing, 1, "missing list")

-- A craft gets booked (no bag change -> timeout path books expected yield)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 2393)
eq(#ns.char.log, 1, "logged")
eq(ns.char.log[1].profit, 270, "logged profit")
eq(ns.session.crafts, 1, "session crafts")

-- Unknown events must not error
eq(ns.On("FAKE_EVENT", function() end), false, "unknown event tolerated")

-- Slash: manual price
SlashCmdList.ARTISANLEDGER("price |cffffffff|Hitem:2570::|h[Linen Shirt]|h|r 1g")
eq(ns.db.prices.manual[2570], 10000, "manual via link")
SlashCmdList.ARTISANLEDGER("price 2589 2s")
eq(ns.db.prices.manual[2589], 200, "manual via id")
SlashCmdList.ARTISANLEDGER("price 2589 clear")
eq(ns.db.prices.manual[2589], nil, "manual clear")

print("ALL TESTS PASSED")
