-- Vendor vs auction house vs disenchant: what is each item in your bags worth?
-- Disenchant tables for WoW Forever (keyed by the item's required level), from
-- forevermastery.com and wow-professions.com, checked 2026-11-22.
local _, ns = ...
local DE = ns.Module("Disenchant")

-- material item IDs
local STRANGE, SOUL, VISION, DREAM, ILLUSION = 10940, 11083, 11137, 11176, 16204
local LMAGIC, GMAGIC, LASTRAL, GASTRAL = 10938, 10939, 10998, 11082
local LMYSTIC, GMYSTIC, LNETHER, GNETHER, LETERNAL, GETERNAL = 11134, 11135, 11174, 11175, 16202, 16203
local SGLIM, LGLIM, SGLOW, LGLOW, SRAD, LRAD, SBRIL, LBRIL, NEXUS = 10978, 11084, 11138, 11139, 11177, 11178, 14343, 14344, 20725
DE.MATERIALS = { STRANGE, SOUL, VISION, DREAM, ILLUSION, LMAGIC, GMAGIC, LASTRAL, GASTRAL, LMYSTIC, GMYSTIC,
    LNETHER, GNETHER, LETERNAL, GETERNAL, SGLIM, LGLIM, SGLOW, LGLOW, SRAD, LRAD, SBRIL, LBRIL, NEXUS }

-- { max required level, dust, dustMin, dustMax, essence, essMin, essMax, shard }
local ROWS = {
    { 10, STRANGE, 1, 2, LMAGIC, 1, 2, nil },
    { 15, STRANGE, 2, 3, GMAGIC, 1, 2, SGLIM },
    { 20, STRANGE, 4, 6, LASTRAL, 1, 2, SGLIM },
    { 25, SOUL, 1, 2, GASTRAL, 1, 2, LGLIM },
    { 30, SOUL, 2, 5, LMYSTIC, 1, 2, SGLOW },
    { 35, VISION, 1, 2, GMYSTIC, 1, 2, LGLOW },
    { 40, VISION, 2, 5, LNETHER, 1, 2, SRAD },
    { 45, DREAM, 1, 2, GNETHER, 1, 2, LRAD },
    { 50, DREAM, 2, 5, LETERNAL, 1, 2, SBRIL },
    { 55, ILLUSION, 1, 2, GETERNAL, 1, 2, LBRIL },
    { 999, ILLUSION, 2, 5, GETERNAL, 1, 3, LBRIL },
}

local function rowFor(reqLevel)
    for _, r in ipairs(ROWS) do if reqLevel <= r[1] then return r end end
end

-- Expected outcomes: list of { itemID, chance, avgQty, minQty, maxQty }; nil if it can't be disenchanted
function DE:Outcomes(itemID)
    local _, _, quality, ilvl, reqLevel, _, _, _, equipLoc, _, _, classID = (C_Item and C_Item.GetItemInfo or GetItemInfo)(itemID)
    if not quality then return nil, "loading" end
    if quality < 2 or quality > 4 then return nil end
    if classID ~= 2 and classID ~= 4 then return nil end -- weapons and armor only
    if equipLoc == "INVTYPE_BAG" or equipLoc == "" or equipLoc == nil then return nil end
    if classID == 4 and equipLoc == "INVTYPE_NON_EQUIP_IGNORE" then return nil end
    -- the tables use the tooltip's required level; items without one use item level - 5
    local level = (reqLevel and reqLevel > 0) and reqLevel or math.max(1, (ilvl or 1) - 5)
    local r = rowFor(level)
    if not r then return nil end

    if quality == 2 then
        local weapon = classID == 2
        local shardChance = r[8] and 0.04 or 0
        local main, minor = 1 - 0.20 - shardChance, 0.20
        local dustChance = weapon and minor or main
        local essChance = weapon and main or minor
        local out = {
            { r[2], dustChance, (r[3] + r[4]) / 2, r[3], r[4] },
            { r[5], essChance, (r[6] + r[7]) / 2, r[6], r[7] },
        }
        if r[8] then out[#out + 1] = { r[8], shardChance, 1, 1, 1 } end
        return out
    elseif quality == 3 then
        if not r[8] then return nil, "no data" end -- level 1-10 blues: not documented
        if level > 50 then return { { LBRIL, 0.995, 1, 1, 1 }, { NEXUS, 0.005, 1, 1, 1 } } end
        return { { r[8], 1, 1, 1, 1 } }
    else
        if level > 50 then return { { NEXUS, 1, 1, 1, 1 } } end
        if not r[8] then return nil, "no data" end
        return { { r[8], 1, 3, 2, 4 }, estimate = true } -- epic shard counts aren't documented for Forever; Classic gave 2-4
    end
end

-- Expected value (after AH cut) of disenchanting one item. Returns value, missingPrices, outcomes
function DE:Value(itemID)
    local outs, why = self:Outcomes(itemID)
    if not outs then return nil, why end
    local learned = self:Learned(itemID)
    if learned and learned.n > 0 then
        local _, avg = self:Odds(itemID, 0)
        if avg then return avg, false, outs end
    end
    local total, missing = 0, false
    for _, o in ipairs(outs) do
        local p = ns.Prices:AH(o[1])
        if p then total = total + p * o[2] * o[3]
        else missing = true end
    end
    total = total * (1 - ns.db.settings.ahCut)
    return math.floor(total), missing, outs
end

-- Which group of the tables an item falls in: quality, level row, weapon or armor. Your own
-- disenchant results are kept per group, so one Soul Dust from a level-28 green teaches the
-- ledger about every level 26-30 green armor piece.
function DE:Group(itemID)
    local _, _, quality, ilvl, reqLevel, _, _, _, _, _, _, classID = (C_Item and C_Item.GetItemInfo or GetItemInfo)(itemID)
    if not quality or not self:Outcomes(itemID) then return nil end
    local level = (reqLevel and reqLevel > 0) and reqLevel or math.max(1, (ilvl or 1) - 5)
    local r = rowFor(level)
    return r and (quality .. ":" .. r[1] .. ":" .. (classID == 2 and "w" or "a")) or nil
end

-- Your recorded disenchants for an item's group: { n = casts, out = { ["id:qty,id:qty"] = count } }
function DE:Learned(itemID)
    local g = self:Group(itemID)
    return g and ns.db.deStats and ns.db.deStats[g] or nil
end

DE.TRUST = 10 -- after this many of your own disenchants, they count as much as the tables

-- Every result one disenchant can give, as { value (after the AH cut), chance }. Ranges like
-- "2-5 dust" are spread evenly over 2, 3, 4 and 5. Your own recorded disenchants are mixed in,
-- weighing more the more you've done. Returns nil if a material has no price.
-- Second return: how many of your own disenchants it's based on.
function DE:Distribution(itemID)
    local outs = self:Outcomes(itemID)
    if not outs then return nil end
    local cut = 1 - ns.db.settings.ahCut
    local learned = self:Learned(itemID)
    local n = learned and learned.n or 0
    local wTable = n > 0 and self.TRUST / (n + self.TRUST) or 1
    local dist = {}
    for _, o in ipairs(outs) do
        local p = ns.Prices:AH(o[1])
        if not p then return nil end
        local lo, hi = o[4] or o[3], o[5] or o[3]
        local k = hi - lo + 1
        for q = lo, hi do dist[#dist + 1] = { p * q * cut, o[2] / k * wTable } end
    end
    if n > 0 then
        for combo, count in pairs(learned.out) do
            local v = 0
            for id, q in combo:gmatch("(%d+):(%d+)") do
                local p = ns.Prices:AH(tonumber(id))
                if not p then return nil end
                v = v + p * tonumber(q) * cut
            end
            dist[#dist + 1] = { v, count / n * (1 - wTable) }
        end
    end
    return dist, n
end

-- The odds that disenchanting beats `cost`, and the average value. For a craft making several
-- items, pass the cost of one.
function DE:Odds(itemID, cost)
    local dist, n = self:Distribution(itemID)
    if not dist then return nil end
    local win, avg = 0, 0
    for _, d in ipairs(dist) do
        avg = avg + d[1] * d[2]
        if d[1] >= cost then win = win + d[2] end
    end
    return math.min(1, win), math.floor(avg), n
end

-- The most you can pay and still have even (50%) odds of profit
function DE:EvenOddsPrice(itemID)
    local dist = self:Distribution(itemID)
    if not dist then return nil end
    table.sort(dist, function(a, b) return a[1] > b[1] end)
    local acc = 0
    for _, d in ipairs(dist) do
        acc = acc + d[2]
        if acc >= 0.5 then return math.floor(d[1]) end
    end
end

-- Your best enchanter (any character): skill, name
function DE:BestEnchanter()
    local best, who = nil, nil
    for _, c in pairs(ns.db.characters or {}) do
        if type(c) == "table" then
            for _, p in pairs(c.professions or {}) do
                if p.name == "Enchanting" and (p.skill or 0) > (best or -1) then best, who = p.skill or 0, c end
            end
        end
    end
    return best, who
end

-- Can one of your characters disenchant it? On Forever any enchanter can disenchant anything,
-- whatever their skill or level.
function DE:CanDisenchant(itemID)
    local skill, who = self:BestEnchanter()
    return skill ~= nil, who
end

function DE:IsEnchanter()
    for _, p in pairs(ns.char and ns.char.professions or {}) do
        if p.name == "Enchanting" then return true end
    end
    return false
end

------------------------------------------------------------------------
-- Compare the three options for an item (whole stack)
------------------------------------------------------------------------
-- returns { vendor, ah, de, deMissing, best = "vendor"|"ah"|"de", bound }
function DE:Compare(itemID, count, bound)
    count = count or 1
    local _, _, _, _, sellPrice = ns.ItemInfo(itemID)
    local r = { count = count, bound = bound }
    r.vendor = (sellPrice and sellPrice > 0) and sellPrice * count or nil
    if not bound then
        local ah, stale = ns.Prices:AH(itemID)
        if ah then r.ah = math.floor(ah * count * (1 - ns.db.settings.ahCut)) r.ahStale = stale end
    end
    local de, missing, outs = self:Value(itemID)
    if de and (de > 0 or not missing) then r.de = de * count r.deMissing = missing r.deOutcomes = outs end
    local bestV = -1
    for _, k in ipairs({ "vendor", "ah", "de" }) do
        if r[k] and r[k] > bestV then bestV, r.best = r[k], k end
    end
    return r
end

------------------------------------------------------------------------
-- Bag scan
------------------------------------------------------------------------
local function containerInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then return C_Container.GetContainerItemInfo(bag, slot) end
end

function DE:ScanBags()
    local list = {}
    local nBags = (NUM_BAG_SLOTS or 4) + 1 -- backpack + bags (+ reagent bag if present)
    for bag = 0, nBags do
        local slots = C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, slots do
            local info = containerInfo(bag, slot)
            if info and info.itemID and not info.hasNoValue then
                local cmp = self:Compare(info.itemID, info.stackCount or 1, info.isBound)
                if cmp.best then
                    cmp.itemID, cmp.bag, cmp.slot, cmp.link, cmp.quality = info.itemID, bag, slot, info.hyperlink, info.quality
                    list[#list + 1] = cmp
                end
            end
        end
    end
    return list
end

ns.On("BAG_UPDATE_DELAYED", function() if ns.UI and ns.UI.OnBagsChanged then ns.UI:OnBagsChanged() end end)

------------------------------------------------------------------------
-- Tooltip: one line comparing the options on any item
------------------------------------------------------------------------
local LABEL = { vendor = "Vendor", ah = "Auction", de = "Disenchant" }
DE.LABEL = LABEL

-- The item tooltip comparison is drawn by Prices:AddTooltip, so all of the ledger's lines sit in one block
function DE:OnLogin() end

------------------------------------------------------------------------
-- Loot alerts: when you loot a green or better item, show what it's worth
------------------------------------------------------------------------
local busy = {}         -- windows where "you receive item" means a purchase, not loot
local toasts = {}

local function toastFrame(i)
    local t = toasts[i]
    if t then return t end
    t = CreateFrame("Button", nil, UIParent)
    t:SetSize(340, 52)
    t:SetFrameStrata("HIGH")
    ns.Skin:Decorate(t, { noArt = true, noCorners = true })
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetSize(34, 34)
    t.icon:SetPoint("LEFT", 9, 0)
    t.title = ns.UI.Text(t, 12)
    t.title:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 8, -1)
    t.title:SetWidth(280)
    t.line = ns.UI.Text(t, 11)
    t.line:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 8, 1)
    t.line:SetWidth(280)
    local ag = t:CreateAnimationGroup()
    local a1 = ag:CreateAnimation("Alpha") a1:SetFromAlpha(0) a1:SetToAlpha(1) a1:SetDuration(0.25) a1:SetOrder(1)
    local hold = ag:CreateAnimation("Alpha") hold:SetFromAlpha(1) hold:SetToAlpha(1) hold:SetDuration(6) hold:SetOrder(2)
    local a2 = ag:CreateAnimation("Alpha") a2:SetFromAlpha(1) a2:SetToAlpha(0) a2:SetDuration(0.8) a2:SetOrder(3)
    ag:SetScript("OnFinished", function() t:Hide() end)
    t.ag = ag
    t:SetScript("OnEnter", function(self)
        if self.itemID then
            GameTooltip:SetOwner(self, "ANCHOR_TOP") GameTooltip:SetItemByID(self.itemID)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Click to dismiss.  Shift-drag to move these alerts.", 0.5, 0.8, 1)
            GameTooltip:Show()
        end
        self.ag:Pause()
    end)
    -- shift-drag moves where alerts appear
    t:SetMovable(true)
    t:RegisterForDrag("LeftButton")
    t:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then self.ag:Pause() self.dragging = true self:StartMoving() end
    end)
    t:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        local cx, top = self:GetCenter(), self:GetTop()
        local ux, utop = UIParent:GetCenter(), UIParent:GetTop()
        if cx and top and ux and utop then
            ns.db.settings.toastPos = { x = cx - ux, y = (top - utop) + (self.slot - 1) * 58 }
        end
        self.ag:Play()
    end)
    t:SetScript("OnLeave", function(self) GameTooltip:Hide() self.ag:Play() end)
    t:SetScript("OnClick", function(self)
        if self.dragging then return end
        -- shift-click (without dragging): search the AH for it, or link it; the alert stays
        if IsModifiedClick("CHATLINK") and self.itemID then ns.UI:ItemShiftClick(self.itemID) return end
        self.ag:Stop() self:Hide()
    end)
    toasts[i] = t
    return t
end

function DE:Toast(itemID, count)
    local cmp = self:Compare(itemID, count, nil)
    if not cmp.best then return end
    local name, _, quality, icon = ns.ItemInfo(itemID)
    -- reuse the oldest slot
    local slot = 1
    for i = 1, 3 do
        local t = toasts[i]
        if not t or not t:IsShown() then slot = i break end
    end
    local t = toastFrame(slot)
    local theme = ns.UI.theme or ns.Themes.list.Default
    ns.Skin:Apply(t, theme, ns.UI.themeKey)
    t:ClearAllPoints()
    t.slot = slot
    local pos = ns.db.settings.toastPos
    t:SetPoint("TOP", UIParent, "TOP", pos and pos.x or 0, (pos and pos.y or -150) - (slot - 1) * 58)
    t.itemID = itemID
    t.icon:SetTexture(icon or 134400)
    local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 2]
    t.title:SetText((qc and qc.hex or "") .. (name or "?") .. "|r" .. ((count or 1) > 1 and (" x" .. count) or ""))
    local parts = {}
    for _, k in ipairs({ "de", "ah", "vendor" }) do
        if cmp[k] and k ~= cmp.best then parts[#parts + 1] = LABEL[k] .. " " .. ns.Money(cmp[k], true) end
    end
    local best = ns.Good(LABEL[cmp.best] .. " " .. ((cmp.best == "de" and cmp.deMissing) and "~" or "") .. ns.Money(cmp[cmp.best], true))
    t.line:SetText(best .. ((#parts > 0) and ("  |cffaaaaaa(" .. table.concat(parts, ", ") .. ")|r") or ""))
    t:SetAlpha(0)
    t:Show()
    t.ag:Stop()
    t.ag:Play()
end

-- Alerts come from the game's own loot messages ("You receive loot: [item]"), never from bag
-- changes, so gear swaps, the bank, mail and moving items around don't set them off.
local function toPattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return "^" .. p .. "$"
end
local LOOT_PATTERNS -- { pattern, isPushed }
local function patterns()
    if LOOT_PATTERNS then return LOOT_PATTERNS end
    LOOT_PATTERNS = {}
    for _, e in ipairs({
        { LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.", false },
        { LOOT_ITEM_SELF or "You receive loot: %s.", false },
        { LOOT_ITEM_PUSHED_SELF_MULTIPLE or "You receive item: %sx%d.", true },
        { LOOT_ITEM_PUSHED_SELF or "You receive item: %s.", true },
    }) do
        local pat = toPattern(e[1])
        if pat then LOOT_PATTERNS[#LOOT_PATTERNS + 1] = { pat, e[2] } end
    end
    return LOOT_PATTERNS
end

-- Your own loot from one chat line: itemID, count (nil if the line isn't your loot)
function DE.ParseLoot(text)
    if not (ns.Readable(text) and type(text) == "string") then return nil end
    for _, e in ipairs(patterns()) do
        local link, n = text:match(e[1])
        if link then
            -- items "pushed" to you while trading or shopping are purchases, not loot
            if e[2] and next(busy) then return nil end
            local id = tonumber(link:match("item:(%d+)"))
            if id then return id, tonumber(n) or 1 end
        end
    end
end

local function alert(id, n, retry)
    if ns.db.settings.lootAlerts == false then return end
    local _, _, quality = ns.ItemInfo(id)
    if not quality then
        -- not in the item cache yet: look once more in a moment
        if not retry then C_Timer.After(0.5, function() alert(id, n, true) end) end
        return
    end
    if quality >= (ns.db.settings.lootAlertQuality or 2) then DE:Toast(id, n) end
end

ns.On("CHAT_MSG_LOOT", function(text)
    local id, n = DE.ParseLoot(text)
    if id then alert(id, n) end
end)
for _, pair in ipairs({ { "MERCHANT_SHOW", "MERCHANT_CLOSED", "merchant" }, { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "ah" },
    { "MAIL_SHOW", "MAIL_CLOSED", "mail" }, { "TRADE_SHOW", "TRADE_CLOSED", "trade" } }) do
    ns.On(pair[1], function() busy[pair[3]] = true end)
    ns.On(pair[2], function() C_Timer.After(1, function() busy[pair[3]] = nil end) end)
end

------------------------------------------------------------------------
-- Learning from your own disenchants
------------------------------------------------------------------------
local DISENCHANT = 13262
local pending -- { group, t } between the cast and its loot

-- The item being disenchanted is the one the game locks in your bags while you cast
local function lockedItem()
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return nil end
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            local info = C.GetContainerItemInfo(bag, slot)
            if info and info.isLocked and info.itemID then return info.itemID end
        end
    end
end

function DE:CastStarted()
    local id = lockedItem()
    local g = id and self:Group(id)
    pending = g and { group = g, item = id, t = time() } or nil
end

-- The loot window after a disenchant: record exactly what came out
function DE:RecordLoot()
    if not (pending and time() - pending.t <= 10) then return end
    local n = GetNumLootItems and GetNumLootItems() or 0
    local parts = {}
    for i = 1, n do
        local link = GetLootSlotLink and GetLootSlotLink(i)
        local id = ns.ItemIDFromLink(link)
        local _, _, qty = GetLootSlotInfo(i)
        if id and (qty or 0) > 0 then parts[#parts + 1] = { id, qty } end
    end
    if #parts == 0 then return end
    table.sort(parts, function(a, b) return a[1] < b[1] end)
    local key = {}
    for i, p in ipairs(parts) do key[i] = p[1] .. ":" .. p[2] end
    key = table.concat(key, ",")
    ns.db.deStats = ns.db.deStats or {}
    local st = ns.db.deStats[pending.group]
    if not st then st = { n = 0, out = {} } ns.db.deStats[pending.group] = st end
    st.n = st.n + 1
    st.out[key] = (st.out[key] or 0) + 1
    pending = nil
    if ns.PricesChanged then ns.PricesChanged() end
end

ns.On("UNIT_SPELLCAST_START", function(unit, _, spellID)
    if unit == "player" and ns.Readable(spellID) and spellID == DISENCHANT then DE:CastStarted() end
end)
ns.On("UNIT_SPELLCAST_INTERRUPTED", function(unit, _, spellID)
    if unit == "player" and ns.Readable(spellID) and spellID == DISENCHANT then pending = nil end
end)
ns.On("LOOT_READY", function() DE:RecordLoot() end)
ns.On("LOOT_OPENED", function() DE:RecordLoot() end)

