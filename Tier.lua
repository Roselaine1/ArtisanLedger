-- Artisan's Tier planner: the Guardians of Hyjal crafted pieces (Leatherworking, Tailoring,
-- Blacksmithing). For each piece: your standing, what the pattern costs in Malleable Essence of
-- Nature, the craft's materials against what you have, and what's still to farm or buy.
local _, ns = ...
local Tier = ns.Module("Tier")

Tier.ESSENCE = 274030 -- Malleable Essence of Nature (soulbound: farmed, never bought)
Tier.PROFS = { [165] = "LW", [197] = "TL", [164] = "BS" }
Tier.LIMIT = "Unique-Equipped: Artisan's Tier (1). You can wear one piece; a second with the Rousing Seed Pod (Guardians of Hyjal, Revered)."
Tier.ESSENCE_HOW = "Disenchant loot from Hyjal Summit and the Barrow Deeps"
local REVERED = 7

-- Is this recipe one of the Artisan's Tier pieces? Returns its reputation entry.
function Tier:Entry(rec)
    local e = rec and rec.n and ns.Rep and ns.Rep:Lookup(rec.n)
    return e and e.fac == "guardians" and e or nil
end

-- Pattern price in essence, from the reputation data ("8 Malleable Essence of Nature")
function Tier:PatternEssence(e)
    return e and e.costText and tonumber(e.costText:match("^(%d+)")) or 0
end

local function essenceIn(rec)
    for _, r in ipairs(rec.r or {}) do if r.id == Tier.ESSENCE then return r.q or 0 end end
    return 0
end

function Tier:Standing()
    if not ns.Rep then return nil end
    local s, v = ns.Rep:FactionStanding("guardians")
    return s, v
end

-- Everything the planner shows for one piece
function Tier:Plan(id)
    local rec = ns.db.recipes[id]
    local e = self:Entry(rec)
    if not e then return nil end
    local p = ns.char and ns.char.professions[rec.prof]
    local known = p and p.known and p.known[id] and true or false
    local plan = { id = id, rec = rec, entry = e, known = known }
    plan.patternEss = known and 0 or self:PatternEssence(e)
    plan.craftEss = essenceIn(rec)
    plan.essNeed = plan.patternEss + plan.craftEss
    plan.essHave = ns.Bank:Have(self.ESSENCE)
    plan.essShort = math.max(0, plan.essNeed - plan.essHave)
    local s = self:Standing()
    plan.standing = s
    plan.repOK = known or (s ~= nil and s >= e.st)
    plan.secondSlot = s ~= nil and s >= REVERED
    -- the other materials: have, need, and what buying the rest costs
    plan.mats, plan.buyCost, plan.unpriced = {}, 0, 0
    for _, r in ipairs(rec.r or {}) do
        if r.id ~= self.ESSENCE then
            local have = ns.Bank:Have(r.id)
            local short = math.max(0, (r.q or 0) - have)
            local unit = ns.Prices:ReagentCost(r.id)
            local m = { id = r.id, need = r.q or 0, have = have, short = short, unit = unit }
            if short > 0 then
                if unit then plan.buyCost = plan.buyCost + unit * short else plan.unpriced = plan.unpriced + 1 end
            end
            plan.mats[#plan.mats + 1] = m
        end
    end
    plan.noMats = #(rec.r or {}) == 0
    local matsReady = true
    for _, m in ipairs(plan.mats) do if m.short > 0 then matsReady = false end end
    plan.ready = plan.repOK and plan.essShort == 0 and matsReady and not plan.noMats
    return plan
end

-- Short word for list rows
function Tier:StatusText(plan)
    if not plan then return "" end
    if plan.ready then return ns.Good(plan.known and "Craft" or "Buy + craft") end
    if not plan.repOK then
        return "|cffff9933" .. (ns.Rep.STANDING and ns.Rep.STANDING[plan.entry.st] or "Rep") .. "|r"
    end
    if plan.essShort > 0 then return "|cffff9933" .. plan.essShort .. " essence|r" end
    if plan.noMats then return "|cff9a9a9aopen profession|r" end
    return "|cffff9933materials|r"
end

-- The planner's lines for the detail page
function Tier:Lines(plan)
    local L = {}
    local e = plan.entry
    local s = plan.standing
    L[#L + 1] = "|cff80c8ffArtisan's Tier|r  |cff9a9a9a(Guardians of Hyjal)|r"
    -- 1. standing
    if plan.known then
        L[#L + 1] = ns.Good("You know this pattern.")
    else
        L[#L + 1] = "Standing: " .. (s and ns.Rep:StandingText(s) or "|cffff9933not met yet|r")
            .. "  |cff9a9a9aneeds|r " .. ns.Rep:StandingText(e.st)
            .. (plan.repOK and ("  " .. ns.Good("ok")) or "")
        if e.note then L[#L + 1] = "|cff9a9a9a" .. e.note .. "|r" end
    end
    -- 2. essence
    local parts = {}
    if plan.patternEss > 0 then parts[#parts + 1] = plan.patternEss .. " pattern" end
    if plan.craftEss > 0 then parts[#parts + 1] = plan.craftEss .. " craft" end
    L[#L + 1] = "Malleable Essence of Nature: " .. ((plan.essShort == 0 and ns.GoodHex() or "|cffff9933") .. plan.essHave .. "|r")
        .. " / " .. plan.essNeed .. (#parts > 0 and ("  |cff9a9a9a(" .. table.concat(parts, " + ") .. ")|r") or "")
    -- 3. still to get
    local get = {}
    if plan.essShort > 0 then get[#get + 1] = plan.essShort .. " essence |cff9a9a9a(" .. self.ESSENCE_HOW .. ")|r" end
    for _, m in ipairs(plan.mats) do
        if m.short > 0 then
            local name = ns.ItemInfo(m.id) or ("item " .. m.id)
            local info = ns.Materials:Info(m.id, name)
            local how = m.unit and ("buy ~" .. ns.Money(m.unit * m.short, true)) or (info.where and ("farm: " .. info.where)) or "no price yet"
            get[#get + 1] = m.short .. " " .. name .. " |cff9a9a9a(" .. how .. ")|r"
        end
    end
    if plan.noMats then
        L[#L + 1] = "|cffff9933Open your profession once so the ledger can read this pattern's materials.|r"
    elseif #get == 0 then
        L[#L + 1] = ns.Good(plan.repOK and "You have everything for it." or "Materials ready; only the standing is missing.")
    else
        L[#L + 1] = "Still to get: " .. table.concat(get, ", ")
        if plan.buyCost > 0 then L[#L + 1] = "|cff9a9a9aBuying the rest:|r " .. ns.Money(plan.buyCost) .. (plan.unpriced > 0 and " |cff9a9a9a+ items with no price|r" or "") end
    end
    -- 4. the wear limit
    L[#L + 1] = "|cff9a9a9a" .. self.LIMIT .. "|r" .. (plan.secondSlot and ("  " .. ns.Good("You're Revered.")) or "")
    return L
end

-- Every piece your professions can make, best first: ready, then closest
function Tier:List(profFilter)
    local out = {}
    if not (ns.char and ns.Rep and ns.Rep.byName) then return out end
    for id, rec in pairs(ns.db.recipes) do
        local p = ns.char.professions[rec.prof]
        if p and Tier.PROFS[rec.prof] and (not profFilter or profFilter == rec.prof) and self:Entry(rec) then
            out[#out + 1] = self:Plan(id)
        end
    end
    local function score(pl)
        if pl.ready then return 0 end
        if not pl.repOK then return 3 end
        return pl.essShort > 0 and 2 or 1
    end
    table.sort(out, function(a, b)
        local sa, sb = score(a), score(b)
        if sa ~= sb then return sa < sb end
        if a.known ~= b.known then return a.known end
        if a.essNeed ~= b.essNeed then return a.essNeed < b.essNeed end
        return (a.rec.n or "") < (b.rec.n or "")
    end)
    return out
end

-- Does this character have anything to plan?
function Tier:Relevant()
    if not ns.char then return false end
    for pid in pairs(ns.char.professions or {}) do if Tier.PROFS[pid] then return true end end
    return false
end
