-- Artisan Ledger: core, saved variables, events, helpers
local ADDON, ns = ...
ns.name = ADDON
ArtisanLedger = ns -- global handle for /dump debugging

------------------------------------------------------------------------
-- Defaults
------------------------------------------------------------------------
local DB_DEFAULTS = {
    version = 1,
    prices = {
        ah = {},       -- [itemID] = { unit = copper, t = time, n = auctionsSeen }
        vendor = {},   -- [itemID] = { unit = copper, t = time }  (merchant BUY price)
        manual = {},   -- [itemID] = copper
        history = {},  -- [itemID] = { [day] = lowest market price seen that day }
    },
    lastFullScan = 0,
    recipes = {},                -- [recipeID] = shared recipe data (name, output, reagents, source)
    settings = {
        ahCut = 0.05,            -- auction house cut taken on sale
        maxPriceAgeDays = 7,     -- older AH prices are shown as stale
        chatReport = true,       -- print profit/loss after every craft
        themeOverride = nil,     -- raceFile to force a theme, or nil = own race
        anim = "full",           -- race animations: full, low, off
        minimap = { angle = 200, hide = false, lock = false },
        uiScale = 1,
        autoScan = true,         -- full auction scan when the AH opens (shared with StealthCombatUI)
        craftMode = "dock",      -- "dock": the ledger panel beside Blizzard's crafting window; "separate": don't
        textSize = 1,            -- 0.9 small, 1 normal, 1.15 large, 1.3 larger
        colorblind = false,      -- blue/orange instead of green/red for gains and losses
        coinIcons = true,        -- gold/silver/copper coin icons instead of g/s/c letters
        confirmCraft = 50000,    -- ask before a craft batch whose reagents cost more than this (0 = never)
    },
    characters = {},             -- ["Name-Realm"] = { race=, class=, professions = { [profID] = {...} } }
}

local CHAR_DEFAULTS = {
    log = {},                    -- craft history, newest last
    totals = { crafts = 0, cost = 0, value = 0 },
    window = {},
}

local function deepDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            deepDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

------------------------------------------------------------------------
-- Secret-value safety (Forever uses the Midnight API, where some unit
-- info can be "secret" and unreadable by addons)
------------------------------------------------------------------------
function ns.Readable(v)
    if v == nil then return false end
    if canaccessvalue then
        local ok, res = pcall(canaccessvalue, v)
        if ok then return res end
    end
    if issecretvalue then
        local ok, res = pcall(issecretvalue, v)
        if ok then return not res end
    end
    return true
end

-- Each character is keyed by its permanent GUID, so characters can never share a slot
-- (older versions used the name, which can be unreadable in Forever's API and merged everyone).
-- Characters are stored like an alt tracker: one account-wide table keyed "Realm|Name"
-- (the character's GUID is kept as a field, so a rename can still be matched)
-- Characters are saved under "Realm|Name" where there are realms. Forever has none (the realm
-- name is empty) and its characters have two-part names ("Rose Laine", "Rose Elaine") whose first
-- part isn't unique, so there they're saved under the character's GUID, which always is.
function ns.CharKey(name, realm, guid)
    if name and realm and realm ~= "" then return realm .. "|" .. name end
    return guid
end

-- The key a saved character record belongs under
function ns.RecordKey(c)
    return c and ns.CharKey(c.name, c.realm, c.guid)
end

-- "Rose Laine": the first name plus the second part the game reports, when it does
function ns.PlayerFullName()
    local name, second = UnitName("player")
    if not (ns.Readable(name) and name) then return nil end
    if UnitFullName then
        local n, r = UnitFullName("player")
        if ns.Readable(r) and type(r) == "string" and r ~= "" then second = second or r end
    end
    local realm = GetRealmName and GetRealmName() or ""
    if ns.Readable(second) and type(second) == "string" and second ~= "" and second ~= realm then
        return name .. " " .. second
    end
    return name
end

function ns.PlayerKey()
    local name = UnitName("player")
    local realm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName()
    local guid = UnitGUID and UnitGUID("player")
    if not ns.Readable(guid) then guid = nil end
    if ns.Readable(name) and name and ns.Readable(realm) and realm and realm ~= "" then return ns.CharKey(name, realm) end
    return guid
end

-- Fold one saved copy of a character into another (older versions could leave several)
function ns.MergeChar(into, from)
    if into == from or not from then return into end
    into.professions = into.professions or {}
    for id, p in pairs(from.professions or {}) do
        local mine = into.professions[id]
        if not mine or (p.t or 0) > (mine.t or 0) then into.professions[id] = p end
    end
    if from.log and #from.log > 0 then
        into.log = into.log or {}
        local seen = {}
        for _, e in ipairs(into.log) do seen[(e.t or 0) .. ":" .. (e.id or 0)] = true end
        for _, e in ipairs(from.log) do
            if not seen[(e.t or 0) .. ":" .. (e.id or 0)] then into.log[#into.log + 1] = e end
        end
        table.sort(into.log, function(a, b) return (a.t or 0) < (b.t or 0) end)
        local t = into.totals or { crafts = 0, cost = 0, value = 0 }
        local f = from.totals or {}
        t.crafts, t.cost, t.value = t.crafts + (f.crafts or 0), t.cost + (f.cost or 0), t.value + (f.value or 0)
        into.totals = t
    end
    for _, k in ipairs({ "bank", "bags" }) do
        if from[k] and (not into[k] or (from[k].t or 0) > (into[k].t or 0)) then into[k] = from[k] end
    end
    if from.gold and from.gold.days then
        into.gold = into.gold or { days = {} }
        into.gold.days = into.gold.days or {}
        for day, cats in pairs(from.gold.days) do
            if not into.gold.days[day] then into.gold.days[day] = cats end
        end
    end
    for _, k in ipairs({ "shopping", "ui", "guid", "class", "race", "faction", "level", "money" }) do
        if into[k] == nil then into[k] = from[k] end
    end
    return into
end

-- The character whose data the window shows (you, unless you picked another in the switcher)
function ns.View()
    return ns.viewChar or ns.char
end

function ns.PlayerRace()
    local ok, _, raceFile = pcall(UnitRace, "player")
    if ok and ns.Readable(raceFile) and raceFile then return raceFile end
    return nil
end

------------------------------------------------------------------------
-- Item helpers (C_Item first, global fallback)
------------------------------------------------------------------------
local GetItemInfoFn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemCountFn = (C_Item and C_Item.GetItemCount) or GetItemCount

function ns.ItemInfo(itemID)
    if not itemID then return end
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, link, quality, _, _, _, _, _, _, icon, sellPrice, _, _, bindType = fn(itemID)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(itemID)
    end
    return name, link, quality, icon, sellPrice, bindType
end

function ns.ItemCount(itemID)
    return GetItemCountFn(itemID, false) or 0
end

function ns.ItemIDFromLink(link)
    if type(link) ~= "string" then return nil end
    local id = link:match("item:(%d+)")
    return id and tonumber(id)
end

------------------------------------------------------------------------
-- Money
------------------------------------------------------------------------
local GOLD, SILVER, COPPER = "|cffffd100", "|cffc7c7cf", "|cffeda55f"

local ICON = {
    g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:1:0|t",
    s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:1:0|t",
    c = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:1:0|t",
}
local DASH = "|cff6f6f6f\226\128\148|r" -- em dash: no price known yet

-- Gains and losses: green/red, or blue/orange for colour-blind players
function ns.GoodHex() return (ns.db and ns.db.settings.colorblind) and "|cff4db8ff" or "|cff40ff40" end
function ns.BadHex() return (ns.db and ns.db.settings.colorblind) and "|cffff9a1a" or "|cffff4d4d" end
function ns.Good(s) return ns.GoodHex() .. s .. "|r" end
function ns.Bad(s) return ns.BadHex() .. s .. "|r" end

-- copper -> "1g 20s 5c" (coin icons by default). plain: no colours. short: drop the small coins on big sums
function ns.Money(copper, plain, short)
    if copper == nil then return DASH end
    local neg = copper < 0
    copper = math.floor(math.abs(copper) + 0.5)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local icons = not ns.db or ns.db.settings.coinIcons ~= false
    local function part(n, unit, col)
        if icons then return n .. ICON[unit] end
        if plain then return n .. unit end
        return col .. n .. unit .. "|r"
    end
    local parts = {}
    if g > 0 then parts[#parts + 1] = part(g, "g", GOLD) end
    if (s > 0 or g > 0) and not (short and g >= 100) then parts[#parts + 1] = part(s, "s", SILVER) end
    if not (short and g > 0) then parts[#parts + 1] = part(c, "c", COPPER) end
    return (neg and "-" or "") .. table.concat(parts, " ")
end

function ns.Profit(copper, short)
    if copper == nil then return DASH end
    if copper >= 0 then return ns.Good("+" .. ns.Money(copper, true, short)) end
    return ns.Bad(ns.Money(copper, true, short))
end

-- +12% / -8% coloured; nil -> dash
function ns.Change(ratio)
    if ratio == nil then return DASH end
    local pct = math.floor(ratio * 100 + (ratio >= 0 and 0.5 or -0.5))
    if pct > 0 then return ns.Good("+" .. pct .. "%") end
    if pct < 0 then return ns.Bad(pct .. "%") end
    return "|cffaaaaaa0%|r"
end

-- "1g20s5c", "1.5g", "35s", "120" (copper) -> copper
function ns.ParseMoney(str)
    if not str then return nil end
    str = str:lower():gsub("%s", "")
    if str:match("^%d+$") then return tonumber(str) end
    local total, found = 0, false
    for num, unit in str:gmatch("([%d%.]+)([gsc])") do
        local n = tonumber(num)
        if n then
            found = true
            if unit == "g" then total = total + n * 10000
            elseif unit == "s" then total = total + n * 100
            else total = total + n end
        end
    end
    return found and math.floor(total + 0.5) or nil
end

function ns.Print(...)
    print("|cffd9a441Artisan Ledger:|r", ...)
end

------------------------------------------------------------------------
-- Event dispatcher
------------------------------------------------------------------------
local frame = CreateFrame("Frame")
ns.frame = frame
local handlers = {}

function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        -- Some events may not exist in this client; never error on them.
        local ok = pcall(frame.RegisterEvent, frame, event)
        if not ok then handlers[event] = nil return false end
    end
    table.insert(handlers[event], fn)
    return true
end

frame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then geterrorhandler()(err) end
    end
end)

ns.modules = {}
function ns.Module(name)
    local m = {}
    ns.modules[#ns.modules + 1] = m
    ns[name] = m
    return m
end

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    ArtisanLedgerDB = ArtisanLedgerDB or {}
    ArtisanLedgerCharDB = ArtisanLedgerCharDB or {}
    deepDefaults(ArtisanLedgerDB, DB_DEFAULTS)
    deepDefaults(ArtisanLedgerCharDB, CHAR_DEFAULTS)
    ns.db = ArtisanLedgerDB
    ns.cdb = ArtisanLedgerCharDB
    for _, m in ipairs(ns.modules) do
        if m.OnInit then m:OnInit() end
    end
end)

ns.On("PLAYER_LOGIN", function()
    local name = UnitName("player")
    if not ns.Readable(name) then name = nil end
    local realm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName()
    local key = ns.PlayerKey()
    local guid = UnitGUID and UnitGUID("player")
    if not ns.Readable(guid) then guid = nil end
    local chars = ns.db.characters
    -- clean up the old shared "Player-..." slots, which mixed several characters together
    -- (real character GUIDs also start with "Player-", but they look like Player-1234-0ABCDEF0)
    for k in pairs(chars) do
        if type(k) == "string" and k:match("^Player%-") and not k:match("^Player%-%d+%-%x+$") then chars[k] = nil end
    end
    -- this character's record, gathered from every older way it may have been saved. A record
    -- that knows its GUID only belongs to the character with that GUID (on Forever two characters
    -- named "Rose ..." used to share the key "|Rose")
    local c = key and chars[key]
    if c and guid and c.guid and c.guid ~= guid then c = nil end
    for k, other in pairs(chars) do
        if k ~= key and type(other) == "table" then
            local same = (guid and (k == guid or other.guid == guid))
                or (name and not other.guid and (k == (name .. "-" .. (realm or "Realm")) or (k == "|" .. name and guid == nil)))
            if same then
                c = c and ns.MergeChar(c, other) or other
                chars[k] = nil
            end
        end
    end
    c = c or { professions = {} }
    if key then
        -- someone else's record sitting under this key moves to its own key first
        local there = chars[key]
        if there and there ~= c and there.guid and there.guid ~= guid then
            chars[key] = nil
            chars[there.guid] = chars[there.guid] and ns.MergeChar(chars[there.guid], there) or there
        end
        chars[key] = c
    end
    -- every other character moves to "Realm|Name" too (merging any copies)
    local moves = {}
    for k, other in pairs(chars) do
        if type(other) == "table" and other ~= c then
            local want = ns.RecordKey(other)
            if want and k ~= want then moves[#moves + 1] = { k, want } end
        end
    end
    for _, m in ipairs(moves) do
        local other = chars[m[1]]
        chars[m[1]] = nil
        chars[m[2]] = chars[m[2]] and ns.MergeChar(chars[m[2]], other) or other
    end
    c.professions = c.professions or {}
    c.name = name or c.name
    c.fullName = ns.PlayerFullName() or c.fullName
    c.realm = realm or c.realm
    c.guid = guid or c.guid
    c.race = ns.PlayerRace() or c.race
    local _, classFile = UnitClass("player")
    if ns.Readable(classFile) then c.class = classFile end
    -- craft history now lives with the character (so you can browse other characters)
    c.log = c.log or {}
    c.totals = c.totals or { crafts = 0, cost = 0, value = 0 }
    if #c.log == 0 and ns.cdb.log and #ns.cdb.log > 0 then
        c.log, c.totals = ns.cdb.log, ns.cdb.totals
        ns.cdb.log, ns.cdb.totals = {}, { crafts = 0, cost = 0, value = 0 }
    end
    ns.char = c
    for _, m in ipairs(ns.modules) do
        if m.OnLogin then m:OnLogin() end
    end
end)

------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------
SLASH_ARTISANLEDGER1 = "/al"
SLASH_ARTISANLEDGER2 = "/ledger"
SlashCmdList.ARTISANLEDGER = function(msg)
    msg = msg or ""
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "" or cmd == "show" then
        ns.Ledger:Toggle()
    elseif cmd == "price" then
        -- /al price [item link or id] 1g20s   |  /al price [link] clear
        local itemID = ns.ItemIDFromLink(rest) or tonumber(rest:match("^(%d+)"))
        local amount = rest:gsub("|c.-|r", ""):gsub("^%d+", ""):match("(%S+)%s*$")
        if not itemID then
            ns.Print("Usage: /al price <shift-click item> <amount, e.g. 1g20s>  or  ... clear")
            return
        end
        if amount == "clear" then
            ns.db.prices.manual[itemID] = nil
            ns.PricesChanged()
            ns.Print("Manual price cleared for", select(2, ns.ItemInfo(itemID)) or itemID)
        else
            local copper = ns.ParseMoney(amount)
            if not copper then ns.Print("Couldn't read that amount. Try 1g20s or 35s.") return end
            ns.db.prices.manual[itemID] = copper
            ns.PricesChanged()
            ns.Print("Manual price for", select(2, ns.ItemInfo(itemID)) or itemID, "=", ns.Money(copper))
        end
        ns.UI:Refresh()
    elseif cmd == "service" then
        -- Value for crafts that make no item (enchants etc.): applies to the last one you did
        local id = ns.Tracker.lastServiceRecipe
        local copper = ns.ParseMoney(rest)
        if not id then ns.Print("Do the enchant (or other no-item craft) once first, then set its value.") return end
        if not copper then ns.Print("Usage: /al service 50s   (what you charge for it)") return end
        ns.db.prices.manual[-id] = copper
        ns.PricesChanged()
        ns.Print("Value of", ns.db.recipes[id] and ns.db.recipes[id].n or id, "set to", ns.Money(copper))
        ns.UI:Refresh()
    elseif cmd == "cut" then
        local pct = tonumber(rest)
        if pct and pct >= 0 and pct < 100 then
            ns.db.settings.ahCut = pct / 100
            ns.PricesChanged()
            ns.Print("Auction house cut set to " .. pct .. "%")
        else
            ns.Print("Usage: /al cut 5   (percent)")
        end
    elseif cmd == "chat" then
        ns.db.settings.chatReport = not ns.db.settings.chatReport
        ns.Print("Chat report after each craft:", ns.db.settings.chatReport and "on" or "off")
    elseif cmd == "theme" then
        rest = rest:lower()
        if rest == "" or rest == "auto" then
            ns.db.settings.themeOverride = nil
        else
            local found = ns.Themes:FindByName(rest)
            if not found then
                ns.Print("Themes: " .. ns.Themes:ListNames() .. ", or auto")
                return
            end
            ns.db.settings.themeOverride = found
        end
        ns.UI:ApplyTheme()
    elseif cmd == "anim" then
        rest = rest:lower()
        if rest ~= "full" and rest ~= "low" and rest ~= "off" then
            ns.Print("Usage: /al anim full | low | off   (now: " .. (ns.db.settings.anim or "full") .. ")")
            return
        end
        ns.db.settings.anim = rest
        ns.Print("Animations:", rest)
        ns.UI:ApplyTheme()
    elseif cmd == "scan" then
        ns.Prices:StartFullScan()
    elseif cmd == "reset" and rest == "log" then
        wipe(ns.char.log)
        ns.char.totals = { crafts = 0, cost = 0, value = 0 }
        ns.Print("Craft history cleared.")
        ns.UI:Refresh()
    else
        ns.Print("Commands:")
        print("  /al - open the ledger")
        print("  /al scan - full auction house scan (AH must be open, 15 min cooldown)")
        print("  /al price <item> <amount|clear> - set your own price for an item")
        print("  /al service <amount> - value of your last enchant / no-item craft")
        print("  /al cut <percent> - auction house cut (default 5)")
        print("  /al theme <race|auto> - try another race's style")
        print("  /al chat - toggle the per-craft chat report")
        print("  /al anim full|low|off - race animations")
        print("  /al reset log - clear this character's craft history")
    end
end
