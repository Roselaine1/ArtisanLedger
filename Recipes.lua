-- Reads the open profession window: learned and unlearned recipes, reagents, output
local _, ns = ...
local Recipes = ns.Module("Recipes")

local pending = false

local function safe(fn, ...)
    if not fn then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

local function isOwnWindow()
    local T = C_TradeSkillUI
    if safe(T.IsTradeSkillLinked) then return false end
    if safe(T.IsTradeSkillGuild) then return false end
    if safe(T.IsNPCCrafting) then return false end
    if safe(T.IsRuneforging) then return false end
    return true
end

-- One fixed ID per profession (the game can report a profession under its general skill line or
-- a more specific one depending on timing, which used to save the same profession twice)
local CANON = {
    alchemy = 171, blacksmithing = 164, enchanting = 333, engineering = 202, herbalism = 182,
    leatherworking = 165, mining = 186, skinning = 393, tailoring = 197, cooking = 185,
    ["first aid"] = 129, fishing = 356, poisons = 40, jewelcrafting = 755, inscription = 773,
}
function Recipes.CanonicalID(name, fallback)
    local n = (name or ""):lower()
    for key, id in pairs(CANON) do
        if n:find(key, 1, true) then return id end
    end
    return fallback
end

local function currentProfession()
    local info = safe(C_TradeSkillUI.GetChildProfessionInfo)
    if not info or not info.professionID or info.professionID == 0 then
        info = safe(C_TradeSkillUI.GetBaseProfessionInfo)
    end
    if info and info.professionID and info.professionID ~= 0 then return info end
end

-- Basic (required) reagents from a recipe schematic
local function readReagents(schematic)
    local out = {}
    local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        local isBasic = (basic and slot.reagentType == basic) or (basic == nil and slot.required)
        if isBasic and slot.reagents and slot.reagents[1] and slot.reagents[1].itemID then
            out[#out + 1] = { id = slot.reagents[1].itemID, q = slot.quantityRequired or 1 }
        end
    end
    return out
end

function Recipes:ReadRecipe(recipeID, profID)
    local info = safe(C_TradeSkillUI.GetRecipeInfo, recipeID)
    if not info or not info.name then return end
    if info.isGatheringRecipe or info.isSalvageRecipe or info.isDummyRecipe then return end

    local rec = ns.db.recipes[recipeID] or {}
    rec.n = info.name
    rec.icon = info.icon
    rec.prof = profID
    rec.learned = info.learned -- last seen state (per-character state is stored separately)

    local schematic = safe(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
    if schematic then
        rec.out = schematic.outputItemID
        rec.qmin = schematic.quantityMin or 1
        rec.qmax = schematic.quantityMax or rec.qmin
        rec.r = readReagents(schematic)
    end
    -- Forever has hidden "rank" entries and leftover copies of reworked recipes:
    -- no product and no reagents means there's nothing real to show.
    rec.dummy = (not rec.out) and (#(rec.r or {}) == 0) or nil
    if not rec.src and C_TradeSkillUI.GetRecipeSourceText then
        local src = safe(C_TradeSkillUI.GetRecipeSourceText, recipeID)
        if src and src ~= "" then rec.src = src end
    end
    ns.db.recipes[recipeID] = rec
    ns.PricesChanged()
    return rec, info.learned
end

function Recipes:Scan()
    pending = false
    if not C_TradeSkillUI or not safe(C_TradeSkillUI.IsTradeSkillReady) then return end
    if not isOwnWindow() then return end
    local prof = currentProfession()
    if not prof then return end

    local ids = safe(C_TradeSkillUI.GetAllRecipeIDs)
    if not ids or #ids == 0 then return end

    local base = safe(C_TradeSkillUI.GetBaseProfessionInfo)
    local name = (base and base.professionName ~= "" and base.professionName) or prof.parentProfessionName or prof.professionName
    local profID = Recipes.CanonicalID(name, prof.professionID)
    if Recipes.IsPoisonProfession(profID, { name = name }) then return end -- poisons are not tracked
    prof = { professionID = profID, skillLevel = prof.skillLevel, maxSkillLevel = prof.maxSkillLevel }
    local p = ns.char.professions[profID] or {}
    p.name = name or p.name
    p.skill = prof.skillLevel
    p.max = prof.maxSkillLevel
    p.t = time()
    p.build = Recipes.GameBuild() -- recipes are re-read after a game update (see StaleProfessions)
    p.known = {}
    self:ResetMakers()
    p.unknown = {}
    p.diff = {}   -- recipe colour at this skill (0 orange, 1 yellow, 2 green, 3 gray)

    for _, id in ipairs(ids) do
        local rec, learned = self:ReadRecipe(id, prof.professionID)
        if rec then
            if learned then p.known[id] = true else p.unknown[id] = true end
            if learned then
                local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, id)
                if ok and info and info.relativeDifficulty then p.diff[id] = info.relativeDifficulty end
            end
        end
    end
    ns.char.professions[prof.professionID] = p
    self.currentProfession = prof.professionID
    ns.Prices:MarkTrackedDirty()
    if ns.Market then ns.Market:ScanCooldowns(p.known) end
    ns.UI:Refresh()
end

local function queueScan()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function() Recipes:Scan() end)
end

ns.On("TRADE_SKILL_SHOW", queueScan)
ns.On("TRADE_SKILL_LIST_UPDATE", queueScan)
ns.On("TRADE_SKILL_DATA_SOURCE_CHANGED", queueScan)
ns.On("NEW_RECIPE_LEARNED", queueScan)
ns.On("TRADE_SKILL_CLOSE", function() Recipes.currentProfession = nil end)

------------------------------------------------------------------------
-- Profit estimate for one craft of a recipe
------------------------------------------------------------------------
-- returns { cost, value, profit, qty, missing = {itemIDs}, stale, valueSource }
-- Recipes you know that make an item (for pricing materials you craft yourself)
local makerCache, makerStamp
local function makersOf(itemID)
    local who = ns.char
    local stamp = who and who.professions
    if makerStamp ~= stamp or not makerCache then
        makerCache, makerStamp = {}, stamp
        for _, p in pairs(who and who.professions or {}) do
            for id in pairs(p.known or {}) do
                local rec = ns.db.recipes[id]
                if rec and rec.out and not rec.dummy then
                    makerCache[rec.out] = makerCache[rec.out] or {}
                    table.insert(makerCache[rec.out], id)
                end
            end
        end
    end
    return makerCache[itemID]
end
function Recipes:ResetMakers() makerCache = nil end

-- What one unit of a material costs you: bought (your price, vendor or AH), or crafted by you if
-- that's cheaper or there's no price to buy it. Returns copper, source, stale.
-- Soulbound materials can't be bought or sold: you farm them, so they cost you nothing in gold
local FARMED = { [274030] = true } -- Malleable Essence of Nature
function Recipes.IsSoulbound(itemID)
    if FARMED[itemID] then return true end
    local _, _, _, _, _, bind = ns.ItemInfo(itemID)
    return bind == 1
end

function Recipes:MaterialCost(itemID, depth, seen)
    local unit, src, stale = ns.Prices:ReagentCost(itemID)
    if src == "manual" or src == "vendor" then return unit, src, stale end
    depth = depth or 0
    local makers = depth < 3 and makersOf(itemID)
    if makers then
        seen = seen or {}
        for _, id in ipairs(makers) do
            if not seen[id] then
                seen[id] = true
                local sub = self:Estimate(id, nil, depth + 1, seen)
                seen[id] = nil
                if sub and sub.cost then
                    local each = sub.cost / math.max(1, sub.qty or 1)
                    if not unit or each < unit then unit, src, stale = each, "crafted", sub.stale end
                end
            end
        end
    end
    if not unit and Recipes.IsSoulbound(itemID) then return 0, "farmed", false end
    return unit, src, stale
end

-- Estimates are cached: the list, overview and side panel ask for every recipe on each refresh.
-- Anything that changes a price or a recipe calls ns.PricesChanged(); a minute's age refreshes them
-- too (auction prices go stale with time).
local cache, cacheT = {}, 0
ns.dataVersion = 0
function ns.PricesChanged() cache = {} ns.dataVersion = ns.dataVersion + 1 end
Recipes.ClearEstimates = ns.PricesChanged

-- Cost, value and profit of one craft at today's prices
function Recipes:Estimate(recipeID, qtyOverride, depth, seen)
    if qtyOverride or depth or self.noCache then return self:EstimateNow(recipeID, qtyOverride, depth, seen) end
    local now = time()
    if now - cacheT > 60 then cache, cacheT = {}, now end
    local est = cache[recipeID]
    if est == nil then
        est = self:EstimateNow(recipeID) or false
        cache[recipeID] = est
    end
    return est or nil
end

function Recipes:EstimateNow(recipeID, qtyOverride, depth, seen)
    local rec = ns.db.recipes[recipeID]
    if not rec then return end
    local est = { missing = {}, stale = false, cost = 0, parts = {} }
    for _, r in ipairs(rec.r or {}) do
        local unit, src, stale = self:MaterialCost(r.id, depth, seen)
        est.parts[#est.parts + 1] = { id = r.id, q = r.q, unit = unit, src = src, stale = stale }
        if unit then
            est.cost = est.cost + unit * r.q
            if stale then est.stale = true end
        else
            est.missing[#est.missing + 1] = r.id
        end
    end
    if #est.missing > 0 then est.cost = nil end

    est.qty = qtyOverride or (((rec.qmin or 1) + (rec.qmax or rec.qmin or 1)) / 2)
    if rec.out then
        local value, source, stale = ns.Prices:ProductValue(rec.out, est.qty)
        est.value, est.valueSource = value, source
        if stale then est.stale = true end
    else
        -- Enchants and other crafts with no item: worth whatever price you set on the recipe
        local manual = ns.db.prices.manual[-recipeID]
        est.value, est.valueSource = manual, manual and "manual" or "service"
    end
    if est.cost and est.value then est.profit = est.value - est.cost end
    return est
end

-- Same-named recipes inside one profession collapse into one row; the copy with
-- real data (a product, reagents) wins.
local function score(id, rec)
    return (rec.out and 4 or 0) + ((rec.r and #rec.r > 0) and 2 or 0) - id / 1e9
end

local function dedupe(list)
    local best = {}
    for _, u in ipairs(list) do
        local key = (u.rec.prof or 0) .. ":" .. ns.Sources.Norm(u.rec.n)
        local cur = best[key]
        if not cur or score(u.id, u.rec) > score(cur.id, cur.rec) then best[key] = u end
    end
    local out = {}
    for _, u in pairs(best) do out[#out + 1] = u end
    return out
end
Recipes.Dedupe = dedupe

-- All known recipes for this character (deduplicated)
-- Rogue poisons are not part of the ledger at all: never scanned, saved, priced or shown.
local POISON_PROF = 40
-- poisons themselves, and the reagents only poisons use
local POISON_NAMES = {
    "^instant poison", "^deadly poison", "^crippling poison", "^mind%-numbing poison", "^wound poison",
    "^blinding powder", "^dust of decay", "^dust of deterioration", "^essence of pain", "^essence of agony",
    "^deathweed", "^lethargy root",
}
function Recipes.IsPoisonProfession(pid, p)
    return pid == POISON_PROF or (p and p.name and p.name:lower():find("poison") ~= nil) or false
end

function Recipes.IsPoisonItem(itemID)
    if not itemID then return false end
    if ns.db.poisonItems and ns.db.poisonItems[itemID] then return true end
    local name = ns.ItemInfo(itemID)
    if not name and C_Item and C_Item.GetItemNameByID then
        local ok, n = pcall(C_Item.GetItemNameByID, itemID)
        if ok then name = n end
    end
    if not (ns.Readable(name) and name) then return false end
    name = name:lower()
    for _, pat in ipairs(POISON_NAMES) do if name:find(pat) then return true end end
    return false
end

function Recipes.IsPoison(rec)
    if not rec then return false end
    if rec.prof == POISON_PROF then return true end
    for _, c in pairs(ns.db.characters or {}) do
        local p = type(c) == "table" and c.professions and c.professions[rec.prof]
        if p and Recipes.IsPoisonProfession(rec.prof, p) then return true end
    end
    return rec.out and Recipes.IsPoisonItem(rec.out) or false
end

local function skipPoisons(_, pid, p) return Recipes.IsPoisonProfession(pid, p) end

-- Remove everything poison-related that older versions saved
function Recipes:PurgePoisons()
    ns.db.poisonItems = ns.db.poisonItems or {}
    local items, recipes = ns.db.poisonItems, {}
    for id, rec in pairs(ns.db.recipes) do
        if Recipes.IsPoison(rec) then
            recipes[id] = true
            if rec.out then items[rec.out] = true end
            for _, r in ipairs(rec.r or {}) do if Recipes.IsPoisonItem(r.id) then items[r.id] = true end end
        end
    end
    for _, c in pairs(ns.db.characters) do
        if type(c) == "table" then
            for pid, p in pairs(c.professions or {}) do
                if Recipes.IsPoisonProfession(pid, p) then
                    for rid in pairs(p.known or {}) do recipes[rid] = true end
                    for rid in pairs(p.unknown or {}) do recipes[rid] = true end
                    c.professions[pid] = nil
                end
            end
            if c.log then
                local keep = {}
                for _, e in ipairs(c.log) do
                    if recipes[e.id] or items[e.out or 0] then
                        local t = c.totals
                        if t then
                            t.crafts = math.max(0, t.crafts - 1)
                            t.cost = t.cost - (e.cost or 0)
                            t.value = t.value - (e.value or 0)
                        end
                    else keep[#keep + 1] = e end
                end
                c.log = keep
            end
            local sh = c.shopping
            if sh then
                for rid in pairs(sh.recipes or {}) do if recipes[rid] then sh.recipes[rid] = nil end end
                for iid in pairs(sh.items or {}) do if items[iid] then sh.items[iid] = nil end end
            end
        end
    end
    for rid in pairs(recipes) do ns.db.recipes[rid] = nil end
    ns.PricesChanged()
    local P = ns.db.prices
    for iid in pairs(items) do
        P.ah[iid], P.vendor[iid], P.manual[iid], P.history[iid] = nil, nil, nil, nil
    end
    ns.db.settings.includePoisons = nil
    self:ResetMakers()
end

function Recipes:Known(profID)
    local list = {}
    local who = ns.View()
    for pid, p in pairs(who and who.professions or {}) do
        if (not profID or profID == pid) and not skipPoisons(profID, pid, p) then
            for id in pairs(p.known or {}) do
                local rec = ns.db.recipes[id]
                if rec and not rec.dummy then list[#list + 1] = { id = id, rec = rec, profName = p.name } end
            end
        end
    end
    return dedupe(list)
end

-- All unlearned recipes for this character, or for one profession (deduplicated,
-- and hiding anything you already know under the same name)
function Recipes:Unlearned(profID)
    local list = {}
    local who = ns.View()
    for pid, p in pairs(who and who.professions or {}) do
        if (not profID or profID == pid) and not skipPoisons(profID, pid, p) then
            local knownNames = {}
            for id in pairs(p.known or {}) do
                local r = ns.db.recipes[id]
                if r then knownNames[ns.Sources.Norm(r.n)] = true end
            end
            for id in pairs(p.unknown or {}) do
                local rec = ns.db.recipes[id]
                if rec and not rec.dummy and not knownNames[ns.Sources.Norm(rec.n)] then
                    list[#list + 1] = { id = id, rec = rec, profName = p.name }
                end
            end
        end
    end
    return dedupe(list)
end

------------------------------------------------------------------------
-- Keeping each character's professions honest
------------------------------------------------------------------------
-- The professions the game says this character has (nil when the game can't tell us)
function Recipes:ActualProfessions()
    if not (GetProfessions and GetProfessionInfo) then return nil end
    local ok, a, b, c, d, e, f = pcall(GetProfessions)
    if not ok then return nil end
    local names = {}
    for _, idx in pairs({ a, b, c, d, e, f }) do
        local ok2, name = pcall(GetProfessionInfo, idx)
        if ok2 and ns.Readable(name) and name then names[#names + 1] = name end
    end
    if #names == 0 then return nil end
    return names
end

-- Merge the same profession saved under two IDs, and (for the character you're on) drop
-- professions the game says you don't have, e.g. another character's data that got mixed in.
-- What a recipe needs besides materials: something to stand near (an anvil, a forge), a tool to
-- carry, or a place to be. { {name, met, kind = "near" | "tool" | "area"} }, or nil if it needs
-- nothing. "met" is only known while the profession is open; otherwise the names come from the
-- last time it was read, with met = nil.
local REQ_KIND = { [0] = "near", [1] = "tool", [2] = "area" }
function Recipes:Requirements(recipeID)
    local rec = ns.db.recipes[recipeID]
    local T = C_TradeSkillUI
    if T and T.GetRecipeRequirements and rec and self.currentProfession == rec.prof then
        local ok, list = pcall(T.GetRecipeRequirements, recipeID)
        if ok and type(list) == "table" then
            local out, names = {}, {}
            for _, r in ipairs(list) do
                if ns.Readable(r.name) and r.name then
                    out[#out + 1] = { name = r.name, met = r.met and true or false, kind = REQ_KIND[r.type] or "near" }
                    names[#names + 1] = { name = r.name, kind = out[#out].kind }
                end
            end
            rec.needs = #names > 0 and names or false -- remember for when the profession is closed
            return #out > 0 and out or nil
        end
    end
    if rec and rec.needs then
        local out = {}
        for _, n in ipairs(rec.needs) do out[#out + 1] = { name = n.name, kind = n.kind } end
        return out
    end
end

-- "Needs nearby: Anvil" in green (met), red (not met) or grey (unknown: profession closed)
function Recipes:RequirementsText(recipeID)
    local list = self:Requirements(recipeID)
    if not list then return nil, true end
    local parts, allMet = {}, true
    for _, r in ipairs(list) do
        local col = (r.met == true and "|cff66ff66") or (r.met == false and "|cffff6666") or "|cffc8c8c8"
        if r.met ~= true then allMet = false end
        local label = (r.kind == "tool" and "carry ") or (r.kind == "area" and "be in ") or "near "
        parts[#parts + 1] = "|cff9a9a9a" .. label .. "|r" .. col .. r.name .. (r.met == false and " (not here)" or "") .. "|r"
    end
    return "Needs: " .. table.concat(parts, ", "), allMet
end

-- The game's build number ("71346"); recipe costs and sources can change with each update
function Recipes.GameBuild()
    if not GetBuildInfo then return nil end
    local _, build = GetBuildInfo()
    return build
end

-- This character's crafting professions last read on an older game build: their materials,
-- costs and sources may be out of date until the profession is opened again
local GATHERING = { [182] = true, [186] = true, [393] = true, [356] = true }
function Recipes:StaleProfessions()
    local now, out = self.GameBuild(), {}
    if not now then return out end
    for id, p in pairs(ns.char and ns.char.professions or {}) do
        if not GATHERING[id] and p.name and next(p.known or {}) and p.build ~= now then out[#out + 1] = p.name end
    end
    table.sort(out)
    return out
end

function Recipes:FixProfessions(c, actual)
    if not (c and c.professions) then return 0 end
    local changed = 0
    local merged = {}
    for id, p in pairs(c.professions) do
        local canon = Recipes.CanonicalID(p.name, id)
        local keep = merged[canon]
        if not keep then
            merged[canon] = p
        else
            changed = changed + 1
            -- keep the most recent scan's numbers, and every recipe either copy knew
            local newer = (p.t or 0) > (keep.t or 0) and p or keep
            local older = newer == p and keep or p
            for _, field in ipairs({ "known", "unknown", "diff" }) do
                newer[field] = newer[field] or {}
                for rid, v in pairs(older[field] or {}) do
                    if newer[field][rid] == nil then newer[field][rid] = v end
                end
            end
            for rid in pairs(newer.known) do newer.unknown[rid] = nil end
            merged[canon] = newer
        end
        if canon ~= id then changed = changed + 1 end
    end
    -- the game's list of your professions wins
    if actual then
        local have = {}
        for _, name in ipairs(actual) do
            local id = Recipes.CanonicalID(name)
            if id then have[id] = true end
        end
        -- secondary skills are never removed, in case the game's list leaves them out
        local SECONDARY = { [185] = true, [129] = true, [356] = true }
        for id, p in pairs(merged) do
            if not have[id] and not SECONDARY[id] then
                merged[id] = nil
                changed = changed + 1
                ns.Print(("Removed %s from %s's ledger: the game says this character doesn't have it."):format(p.name or "a profession", c.name or "this character"))
            end
        end
    end
    if changed > 0 then
        wipe(c.professions)
        for id, p in pairs(merged) do
            c.professions[id] = p
            -- recipes follow their profession's fixed ID
            for rid in pairs(p.known or {}) do local r = ns.db.recipes[rid] if r then r.prof = id end end
            for rid in pairs(p.unknown or {}) do local r = ns.db.recipes[rid] if r then r.prof = id end end
        end
        self:ResetMakers()
    end
    return changed
end

function Recipes:CheckCharacters()
    for _, c in pairs(ns.db.characters) do
        self:FixProfessions(c, c == ns.char and self:ActualProfessions() or nil)
    end
end

ns.On("SKILL_LINES_CHANGED", function()
    if ns.char then Recipes:FixProfessions(ns.char, Recipes:ActualProfessions()) end
end)

function Recipes:OnLogin()
    self:PurgePoisons()
    -- once the game has loaded your professions
    C_Timer.After(3, function() Recipes:CheckCharacters() if ns.UI then ns.UI:Refresh() end end)
end
