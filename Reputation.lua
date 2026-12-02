-- Reputation recipes: what you can buy now, and what stands between you and the rest
local _, ns = ...
local Rep = ns.Module("Rep")

local STANDING = { [1] = "Hated", [2] = "Hostile", [3] = "Unfriendly", [4] = "Neutral",
    [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }
local STANDING_COLOR = { [4] = "ffd9d9d9", [5] = "ff40d040", [6] = "ff40c0ff", [7] = "ffb070ff", [8] = "ffffa030" }
-- Reputation needed (counted from the start of Neutral) to reach each standing
local THRESHOLD = { [1] = -42000, [2] = -6000, [3] = -3000, [4] = 0, [5] = 3000, [6] = 9000, [7] = 21000, [8] = 42000 }
-- Faction IDs that are the same as in Classic
local KNOWN_IDS = { ["Timbermaw Hold"] = 576, ["Argent Dawn"] = 529, ["Thorium Brotherhood"] = 59,
    ["Cenarion Circle"] = 609, ["Gelkis Clan Centaur"] = 92, ["Magram Clan Centaur"] = 93 }

Rep.STANDING, Rep.STANDING_COLOR = STANDING, STANDING_COLOR

local PREFIXES = { "Plans", "Pattern", "Formula", "Recipe", "Schematic", "Manual" }

local function stripPrefix(s)
    for _, p in ipairs(PREFIXES) do
        if s:sub(1, #p + 1) == p .. ":" then return (s:sub(#p + 2):gsub("^%s+", "")) end
    end
    return s
end

local function norm(s)
    if not s then return "" end
    return (stripPrefix(s):lower():gsub("[^%w]", ""))
end
Rep.StripPrefix = stripPrefix
Rep.Norm = norm

------------------------------------------------------------------------
-- Build entries
------------------------------------------------------------------------
function Rep:OnInit()
    ns.db.factionIDs = ns.db.factionIDs or {}
    for name, id in pairs(KNOWN_IDS) do
        if not ns.db.factionIDs[name] then ns.db.factionIDs[name] = id end
    end
    self.entries, self.byName = {}, {}
    for _, r in ipairs(ns.RepData.recipes) do
        local e = {
            fac = r[1], prof = r[2], item = r[3], skill = r[4], st = r[5],
            favor = r[6], gold = r[7], costText = r[8], note = r[9],
        }
        e.makes = stripPrefix(r[3])
        e.key = norm(r[3])
        e.isCert = r[3]:find("Certification") ~= nil
        self.entries[#self.entries + 1] = e
        self.byName[e.key] = self.byName[e.key] or e
    end
end

-- Reputation data for a recipe name (used by tooltips elsewhere)
function Rep:Lookup(name)
    return self.byName and self.byName[norm(name)]
end

------------------------------------------------------------------------
-- Faction standing
------------------------------------------------------------------------
local expandedOnce = false

local function scanFactionIDs()
    local found = 0
    if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
        for i = 1, C_Reputation.GetNumFactions() do
            local d = C_Reputation.GetFactionDataByIndex(i)
            if d and d.name and d.factionID and d.factionID > 0 then
                ns.db.factionIDs[d.name] = d.factionID
                found = found + 1
            end
        end
    elseif GetNumFactions then
        for i = 1, GetNumFactions() do
            local name, _, _, _, _, _, _, _, _, _, _, _, _, factionID = GetFactionInfo(i)
            if name and factionID then ns.db.factionIDs[name] = factionID found = found + 1 end
        end
    end
    return found
end

local function factionByID(id)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local d = C_Reputation.GetFactionDataByID(id)
        if d and d.name then return d.reaction, d.currentStanding end
    end
    if GetFactionInfoByID then
        local name, _, standingID, _, _, barValue = GetFactionInfoByID(id)
        if name then return standingID, barValue end
    end
end

-- returns standingID, reputation value (from start of Neutral), or nil if never met
function Rep:Standing(factionName)
    local id = ns.db.factionIDs[factionName]
    if not id then
        scanFactionIDs()
        id = ns.db.factionIDs[factionName]
        if not id and not expandedOnce then
            expandedOnce = true
            local expand = (C_Reputation and C_Reputation.ExpandAllFactionHeaders) or ExpandAllFactionHeaders
            if expand then pcall(expand) scanFactionIDs() id = ns.db.factionIDs[factionName] end
        end
    end
    if not id then return nil end
    local standing, value = factionByID(id)
    if standing and not value then value = THRESHOLD[standing] end
    return standing, value
end

function Rep:FactionName(facKey)
    local f = ns.RepData.factions[facKey]
    if not f then return facKey end
    local side = UnitFactionGroup("player")
    return f.names[side] or f.names.Both or facKey
end

function Rep:FactionStanding(facKey)
    if facKey == "centaur" then
        local s1, v1 = self:Standing("Gelkis Clan Centaur")
        local s2, v2 = self:Standing("Magram Clan Centaur")
        if (v1 or -99999) >= (v2 or -99999) then return s1, v1, "Gelkis Clan Centaur" end
        return s2, v2, "Magram Clan Centaur"
    end
    local name = self:FactionName(facKey)
    local s, v = self:Standing(name)
    return s, v, name
end

------------------------------------------------------------------------
-- Merchant's Favor balance
------------------------------------------------------------------------
local function currencyQuantity(name)
    local CI = C_CurrencyInfo
    if not CI then return nil end
    local id = ns.db.currencyIDs and ns.db.currencyIDs[name]
    if id and CI.GetCurrencyInfo then
        local info = CI.GetCurrencyInfo(id)
        if info then return info.quantity end
    end
    if not (CI.GetCurrencyListSize and CI.GetCurrencyListInfo) then return nil end
    local i = 1
    while i <= CI.GetCurrencyListSize() do
        local info = CI.GetCurrencyListInfo(i)
        if info then
            if info.isHeader and not info.isHeaderExpanded and CI.ExpandCurrencyList then
                CI.ExpandCurrencyList(i, true)
            elseif info.name == name then
                local link = CI.GetCurrencyListLink and CI.GetCurrencyListLink(i)
                local cid = link and tonumber(link:match("currency:(%d+)"))
                if cid then
                    ns.db.currencyIDs = ns.db.currencyIDs or {}
                    ns.db.currencyIDs[name] = cid
                end
                return info.quantity
            end
        end
        i = i + 1
    end
end

function Rep:Favor()
    return currencyQuantity("Merchant's Favor")
end

------------------------------------------------------------------------
-- Status of one recipe for this character
------------------------------------------------------------------------
local function myProfessions()
    local byName = {}
    local who = ns.View()
    for _, p in pairs(who and who.professions or {}) do
        if p.name then byName[p.name] = p end
    end
    return byName
end

local function scannedNames(p)
    local known, unknown = {}, {}
    for id in pairs(p.known or {}) do
        local r = ns.db.recipes[id]
        if r then known[norm(r.n)] = id end
    end
    for id in pairs(p.unknown or {}) do
        local r = ns.db.recipes[id]
        if r then unknown[norm(r.n)] = id end
    end
    return known, unknown
end

-- Computes status for all entries. Cheap enough to run on refresh.
function Rep:Evaluate()
    local side = UnitFactionGroup("player")
    local profs = myProfessions()
    local scanned = {}
    for name, p in pairs(profs) do
        local k, u = scannedNames(p)
        scanned[name] = { k = k, u = u, p = p }
    end
    local favor = self:Favor()
    local money = GetMoney and GetMoney() or 0
    local standingCache = {}

    for _, e in ipairs(self.entries) do
        local f = ns.RepData.factions[e.fac]
        local profName = ns.RepData.professions[e.prof]
        local sc = scanned[profName]
        e.needs = {}
        e.recipeID = nil

        if f.side ~= "Both" and f.side ~= side then
            e.status = "side"
        elseif not sc then
            e.status = "notmine"
        else
            e.recipeID = sc.k[e.key] or sc.u[e.key]
            if sc.k[e.key] then
                e.status = "known"
            else
                if not standingCache[e.fac] then
                    local s, v, fname = self:FactionStanding(e.fac)
                    standingCache[e.fac] = { s = s, v = v, name = fname }
                end
                local cur = standingCache[e.fac]
                e.curStanding, e.curValue = cur.s, cur.v
                if e.st > 4 then
                    if not cur.s then
                        e.needs.rep = "Not met yet"
                    elseif cur.s < e.st then
                        e.needs.rep = (THRESHOLD[e.st] - (cur.v or THRESHOLD[cur.s]))
                    end
                elseif cur.s and cur.s < 4 then
                    e.needs.rep = (0 - (cur.v or THRESHOLD[cur.s]))
                end
                if e.favor then
                    if favor == nil then e.needs.favor = "?"
                    elseif favor < e.favor then e.needs.favor = e.favor - favor end
                end
                if e.gold and money < e.gold then e.needs.gold = e.gold - money end
                if e.skill and sc.p.skill and sc.p.skill < e.skill then e.needs.skill = e.skill end
                if e.needs.rep or e.needs.favor or e.needs.gold then
                    e.status = "need"
                else
                    e.status = "buy"
                end
            end
        end
    end
    self.favor = favor
    return self.entries
end

------------------------------------------------------------------------
-- Text helpers for the UI
------------------------------------------------------------------------
function Rep:StandingText(st)
    return "|c" .. (STANDING_COLOR[st] or "ffffffff") .. (STANDING[st] or "?") .. "|r"
end

function Rep:CostText(e)
    if e.favor then return e.favor .. " Favor" end
    if e.gold then return ns.Money(e.gold) end
    if e.costText then return e.costText end
    return "|cff888888see vendor|r"
end

local function fmtNum(n)
    local s = tostring(math.floor(n))
    while true do
        local k
        s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
        if k == 0 then break end
    end
    return s
end
Rep.FmtNum = fmtNum

function Rep:StatusText(e)
    if e.status == "known" then return "|cff888888Known|r" end
    if e.status == "notmine" then return "|cff666666Other profession|r" end
    if e.status == "side" then return "|cff666666Other faction|r" end
    if e.status == "buy" then
        if e.needs.skill then return ns.Good("Buy") .. " |cffffd100(skill " .. e.needs.skill .. ")|r" end
        return ns.Good("Buy now")
    end
    local n = e.needs
    if n.rep then
        if type(n.rep) == "string" then return "|cffff9933" .. n.rep .. "|r" end
        return "|cffff9933" .. fmtNum(n.rep) .. " rep|r"
    end
    if n.favor then return "|cffff9933" .. (type(n.favor) == "number" and (n.favor .. " Favor") or "Favor ?") .. "|r" end
    if n.gold then return "|cffff9933" .. ns.Money(n.gold, true) .. "|r" end
    return "?"
end

function Rep:Vendor(e)
    local f = ns.RepData.factions[e.fac]
    local side = UnitFactionGroup("player")
    local v = f.vendors
    local vendor = v[e.prof] or (type(v[side]) == "table" and v[side][e.prof]) or v[side] or v.Both
    if type(vendor) == "table" then vendor = vendor[e.prof] end
    local where = f.where[side] or f.where.Both
    return vendor, where
end

-- Extra tooltip lines for a recipe that is sold for reputation
function Rep:AddTooltip(tt, e)
    local f = ns.RepData.factions[e.fac]
    local vendor, where = self:Vendor(e)
    tt:AddLine(" ")
    tt:AddLine("|cffd9a441Reputation recipe|r")
    tt:AddDoubleLine("Faction", self:FactionName(e.fac), 0.8, 0.8, 0.8, 1, 1, 1)
    tt:AddDoubleLine("Needs", self:StandingText(e.st), 0.8, 0.8, 0.8)
    if e.curStanding then
        local extra = e.curValue and ("  (" .. fmtNum(e.curValue) .. ")") or ""
        tt:AddDoubleLine("You are", self:StandingText(e.curStanding) .. extra, 0.8, 0.8, 0.8)
    end
    tt:AddDoubleLine("Cost", self:CostText(e), 0.8, 0.8, 0.8, 1, 1, 1)
    if e.favor and self.favor then tt:AddDoubleLine("Your Merchant's Favor", tostring(self.favor), 0.8, 0.8, 0.8, 1, 1, 1) end
    tt:AddDoubleLine(ns.RepData.professions[e.prof] .. " skill", e.skill and tostring(e.skill) or "?", 0.8, 0.8, 0.8, 1, 1, 1)
    if vendor then tt:AddDoubleLine("Vendor", vendor, 0.8, 0.8, 0.8, 1, 1, 1) end
    if where then tt:AddLine(where, 0.7, 0.7, 0.7, true) end
    if f.how then
        tt:AddLine(" ")
        tt:AddLine("How to earn it: " .. f.how, 0.6, 0.8, 0.6, true)
    end
    if e.note then tt:AddLine(e.note, 0.9, 0.75, 0.4, true) end
end

ns.On("UPDATE_FACTION", function() if ns.UI then ns.UI:Refresh() end end)
ns.On("CURRENCY_DISPLAY_UPDATE", function() if ns.UI then ns.UI:Refresh() end end)
