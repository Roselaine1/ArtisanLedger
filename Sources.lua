-- Where an unlearned recipe comes from: reputation data, trainers you've visited,
-- or the game's own source text.
local _, ns = ...
local Src = ns.Module("Sources")

local function norm(s)
    if not s then return "" end
    s = s:gsub("^%a+:%s*", "") -- tolerate a "Pattern:" style prefix
    return (s:lower():gsub("[^%w]", ""))
end
Src.Norm = norm

function Src:OnInit()
    ns.db.trainers = ns.db.trainers or {} -- [normalised recipe name] = { npc, zone, cost, skill, t }
end

------------------------------------------------------------------------
-- Trainer capture: whenever you open a profession trainer, remember what it teaches
------------------------------------------------------------------------
local function safe(fn, ...)
    if not fn then return end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end

local function readTrainer()
    if safe(IsTradeskillTrainer) == false then return end
    local n = safe(GetNumTrainerServices) or 0
    if n == 0 then return end
    local npc = UnitName("npc")
    if not ns.Readable(npc) then npc = nil end
    local zone = GetZoneText and GetZoneText() or nil
    local count = 0
    for i = 1, n do
        local name, kind = safe(GetTrainerServiceInfo, i)
        if name and kind ~= "header" then
            local cost = safe(GetTrainerServiceCost, i)
            local _, skill = safe(GetTrainerServiceSkillReq, i)
            ns.db.trainers[norm(name)] = { npc = npc, zone = zone, cost = cost, skill = skill, t = time() }
            count = count + 1
        end
    end
    if count > 0 and ns.UI then ns.UI:Refresh() end
end

ns.On("TRAINER_SHOW", function() C_Timer.After(0.3, readTrainer) end)
ns.On("TRAINER_UPDATE", readTrainer)

------------------------------------------------------------------------
-- Classify the game's source text into a short label
------------------------------------------------------------------------
local KINDS = {
    { "trainer", "Trainer" }, { "vendor", "Vendor" }, { "quest", "Quest" }, { "world drop", "World drop" },
    { "drop", "Drop" }, { "discovery", "Discovery" }, { "fishing", "Fishing" }, { "achievement", "Achievement" },
    { "reputation", "Reputation" },
}

local function classify(text)
    if not text then return nil end
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", " "):lower()
    for _, k in ipairs(KINDS) do
        if plain:find(k[1], 1, true) then return k[2] end
    end
    return "Other"
end

-- Returns: shortLabel, kind ("rep"|"trainer"|"game"|"guess"|nil), detail table
function Src:For(rec)
    if not rec then return nil end
    local repEntry = ns.Rep and ns.Rep:Lookup(rec.n)
    if repEntry then
        local f = ns.RepData.factions[repEntry.fac]
        return "Rep " .. (ns.Rep.STANDING[repEntry.st] or ""), "rep", repEntry
    end
    local tr = ns.db.trainers[norm(rec.n)]
    if tr then
        return "Trainer" .. (tr.cost and tr.cost > 0 and (" " .. ns.Money(tr.cost, true)) or ""), "trainer", tr
    end
    -- the game's own text beats anything researched on the web
    if rec.src then
        return classify(rec.src), "game", rec.src
    end
    local db = ns.SourceData and ns.SourceData[norm(rec.n)]
    if db then
        return Src.LABEL[db[2]] or "Other", "data", db
    end
    -- ForeverDB (the shared Forever database), looked up by the recipe's spell ID
    local list = Src:ForeverDB(rec)
    if list and list[1] then
        local first = list[1]
        return Src.LABEL[first[1]] or "Other", "data", { nil, first[1], first[2], fdb = list }
    end
    return "Unknown", "unknown", nil
end

Src.LABEL = { T = "Trainer", A = "Starting recipe", V = "Vendor", D = "Drop", Q = "Quest", C = "Container",
    N = "Not in game" }

-- The recipe's spell ID: saved recipes are keyed by it
local idOf = setmetatable({}, { __mode = "k" })
function Src:RecipeID(rec)
    if not rec then return nil end
    if rec.id then return rec.id end
    local id = idOf[rec]
    if id then return id end
    for k, r in pairs(ns.db.recipes or {}) do idOf[r] = k end
    return idOf[rec]
end

-- Every way ForeverDB knows to get the recipe: { { kind, text, patternItemID }, ... }
function Src:ForeverDB(rec)
    local data = ns.ForeverDB and ns.ForeverDB.sources
    local id = data and self:RecipeID(rec)
    return id and data[id] or nil
end

function Src:AddTooltip(tt, rec)
    local label, kind, detail = self:For(rec)
    if not label then return end
    tt:AddLine(" ")
    tt:AddLine("|cffd9a441Where to learn it|r")
    if kind == "trainer" then
        tt:AddDoubleLine("Trainer", detail.npc or "?", 0.8, 0.8, 0.8, 1, 1, 1)
        if detail.zone then tt:AddDoubleLine("Where", detail.zone, 0.8, 0.8, 0.8, 1, 1, 1) end
        if detail.cost then tt:AddDoubleLine("Training cost", ns.Money(detail.cost), 0.8, 0.8, 0.8) end
        if detail.skill then tt:AddDoubleLine("Skill needed", tostring(detail.skill), 0.8, 0.8, 0.8, 1, 1, 1) end
    elseif kind == "game" then
        tt:AddLine(detail, 0.85, 0.85, 0.85, true)
        local db = ns.SourceData and ns.SourceData[norm(rec.n)]
        if db then tt:AddLine("Public sources: " .. db[3], 0.6, 0.6, 0.6, true) end
    elseif kind == "data" and detail.fdb then
        for _, x in ipairs(detail.fdb) do
            tt:AddLine(self.LABEL[x[1]] or "Source", 0.8, 0.8, 0.8)
            tt:AddLine(x[2], 1, 1, 1, true)
        end
        tt:AddLine("From ForeverDB (" .. (ns.ForeverDB.build or "") .. ").", 0.5, 0.5, 0.5, true)
    elseif kind == "data" then
        tt:AddDoubleLine(self.LABEL[detail[2]] or "Source", " ", 0.8, 0.8, 0.8)
        tt:AddLine(detail[3], 1, 1, 1, true)
        tt:AddLine("From public sources (wow.gg, Warcraft Wiki), Nov 2026.", 0.5, 0.5, 0.5, true)
        -- other ways ForeverDB knows of
        local seen = { [detail[2]] = true }
        if detail[2] == "A" then seen.T = true end
        for _, x in ipairs(self:ForeverDB(rec) or {}) do
            if not seen[x[1]] and x[1] ~= "N" then
                seen[x[1]] = true
                tt:AddLine("Also (ForeverDB): " .. (self.LABEL[x[1]] or "Source") .. " - " .. x[2], 0.7, 0.7, 0.7, true)
            end
        end
    elseif kind == "unknown" then
        tt:AddLine("No public source documents this recipe yet, and the game lists none.", 0.85, 0.85, 0.85, true)
        tt:AddLine("If a trainer teaches it, it will show here after you visit one.", 0.6, 0.6, 0.6, true)
    end
    -- rep details are added by the reputation tooltip
end
