-- Forever character keys (no realm, shared first names) and ForeverDB recipe sources
-- the addon folder: the one this dev folder sits in, so it runs from any clone
local dir = (arg and arg[0] or ""):match("^(.-)dev[/\\][^/\\]*$") or ""
if dir == "" then dir = "./" end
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
C_Item = { GetItemInfo = function() return nil end, GetItemCount = function() return 0 end }
GetNormalizedRealmName = function() return "" end
GetRealmName = function() return "" end
UnitRace = function() return "Skyborne", "Skyborne", 96 end
UnitFactionGroup = function() return "Alliance" end
print = function(...) io.write(table.concat({ ... }, " "), "\n") end
local function eq(a, b, msg) if a ~= b then error(msg .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

local function login(name, second, guid, class)
    UnitName = function() return name, second end
    UnitGUID = function() return guid end
    UnitClass = function() return class, class end
    local scripts = {}
    CreateFrame = function() return { RegisterEvent = function() end, SetScript = function(_, k, fn) scripts[k] = fn end } end
    local ns = {}
    for _, f in ipairs({ "Hidden.lua", "Core.lua", "Themes.lua", "Prices.lua", "Recipes.lua", "Tracker.lua", "Bank.lua", "Leveling.lua",
        "SourceData.lua", "ForeverDBData.lua", "RepData.lua", "Reputation.lua", "Sources.lua", "Materials.lua", "UI.lua", "Alts.lua" }) do
        assert(loadfile(dir .. f))("ArtisanLedger", ns)
    end
    scripts.OnEvent(nil, "ADDON_LOADED", "ArtisanLedger")
    scripts.OnEvent(nil, "PLAYER_LOGIN")
    return ns
end

-- The saved data as it was on Rose's PC: two characters named "Rose" shared the key "|Rose"
ArtisanLedgerDB = { version = 1, recipes = {}, characters = {
    ["|Rose"] = { name = "Rose", realm = "", guid = "Player-6930-006EBF73", class = "MAGE", level = 17,
        professions = { [185] = { name = "Cooking", skill = 300, known = {}, unknown = {} } } },
    ["|Warp"] = { name = "Warp", realm = "", guid = "Player-6930-05B13B1C", class = "WARLOCK", professions = {} },
} }

-- The rogue logs in: she must not take over the mage's record
local ns = login("Rose", nil, "Player-6930-AAAAAAAA", "ROGUE")
local chars = ArtisanLedgerDB.characters
eq(ns.char.guid, "Player-6930-AAAAAAAA", "rogue gets her own record")
eq(ns.char.class, "ROGUE", "rogue class")
eq(chars["Player-6930-AAAAAAAA"], ns.char, "rogue saved under her GUID")
eq(chars["Player-6930-006EBF73"] and chars["Player-6930-006EBF73"].class, "MAGE", "mage moved to her GUID")
eq(chars["Player-6930-006EBF73"].professions[185].skill, 300, "mage keeps her data")
eq(chars["|Rose"], nil, "shared key gone")
eq(chars["Player-6930-05B13B1C"] and chars["Player-6930-05B13B1C"].name, "Warp", "others move to their GUID")
ns.char.professions[165] = { name = "Leatherworking", skill = 285, known = {}, unknown = {} }

-- The mage logs in next: she finds her own record, the rogue's is untouched
ns = login("Rose", nil, "Player-6930-006EBF73", "MAGE")
eq(ns.char.class, "MAGE", "mage record")
eq(ns.char.professions[185].skill, 300, "mage cooking")
eq(ns.char.professions[165], nil, "mage has no leatherworking")
eq(chars["Player-6930-AAAAAAAA"].professions[165].skill, 285, "rogue keeps leatherworking")
local n = 0 for _ in pairs(chars) do n = n + 1 end
eq(n, 3, "three characters")

-- Two-part names show in full when the game reports the second part
ns = login("Rose", "Laine", "Player-6930-AAAAAAAA", "ROGUE")
eq(ns.char.fullName, "Rose Laine", "full name")
eq(ns.Alts:ColoredName(ns.char):find("Rose Laine", 1, true) ~= nil, true, "list shows the full name")

-- Recipe sources: ForeverDB fills recipes the researched list doesn't cover
ns.db.recipes[1224630] = { n = "Scarlet Huntsman's Boots", prof = 165 }
local label, kind, detail = ns.Sources:For(ns.db.recipes[1224630])
eq(label, "Drop", "ForeverDB drop")
eq(kind, "data", "ForeverDB kind")
eq(detail[3]:find("Scarlet Praetorian", 1, true) ~= nil, true, "drop npc")
ns.db.recipes[1213513] = { n = "Glowing Chitin Armor Kit", prof = 165 }
eq((ns.Sources:For(ns.db.recipes[1213513])), "Not in game", "unobtainable recipe")
-- the researched list still wins where it has an answer
ns.db.recipes[999001] = { n = "Admiral's Hat", prof = 197 }
label, kind, detail = ns.Sources:For(ns.db.recipes[999001])
eq(detail[3], "Cowardly Crosby, Stranglethorn Vale", "SourceData wins")
-- tooltip lists ForeverDB's other ways
local lines = {}
local tt = { AddLine = function(_, t) lines[#lines + 1] = t end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. "|" .. tostring(b) end }
ns.db.recipes[1225759] = { n = "Filet o' Flank", prof = 185 }
ns.Sources:AddTooltip(tt, ns.db.recipes[1224630])
eq(table.concat(lines, "\n"):find("From ForeverDB", 1, true) ~= nil, true, "ForeverDB credit in tooltip")

-- Materials: ForeverDB says where to find what the hand-written list lacks
ns.Prices = ns.Prices or {}
local info = ns.Materials:Info(5637, "Large Fang")
eq(info.how, "DROP", "large fang is a drop")
eq(info.where:find("Mobs in", 1, true) ~= nil, true, "large fang zones")
info = ns.Materials:Info(13758, "Raw Redgill")
eq(info.how, "FISH", "redgill is fishing")

print("ALL FOREVER TESTS PASSED")
