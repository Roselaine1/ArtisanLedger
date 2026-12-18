-- Leveling planner: the cheapest way from your current skill to 300
--   * "Right now": your known recipes ranked by cost per skill point, using each recipe's real
--     colour from your last scan and live prices
--   * "Route to 300": a step-by-step route computed from WoW Forever game data (build 1.60.1)
--     by wowforever.be, priced with your own prices
local _, ns = ...
local L = ns.Module("Leveling")

-- { from, to, recipe, crafts } or { "TRAIN", rank, beforeSkill }
L.ROUTES = {
    Leatherworking = {
        { 1, 27, "Light Leather", 28 }, { 27, 52, "Light Armor Kit", 42 }, { 52, 58, "Cured Light Hide", 8 },
        { "TRAIN", "Journeyman", 75 },
        { 58, 87, "Embossed Leather Gloves", 37 }, { 87, 100, "Cured Medium Hide", 19 }, { 100, 107, "Fine Leather Belt", 19 },
        { 107, 125, "Hillman's Shoulders", 18 }, { 125, 131, "Heavy Leather", 9 }, { 131, 142, "Cured Heavy Hide", 15 },
        { "TRAIN", "Expert", 150 },
        { 142, 158, "Heavy Armor Kit", 24 }, { 158, 165, "Hillman's Leather Gloves", 21 }, { 165, 192, "Guardian Gloves", 29 },
        { 192, 203, "Thick Armor Kit", 13 }, { 203, 215, "Nightscape Headband", 24 }, { 215, 225, "Nightscape Pants", 10 },
        { "TRAIN", "Artisan", 225 },
        { 225, 243, "Rugged Armor Kit", 42 }, { 243, 250, "Nightscape Boots", 52 }, { 250, 259, "Helm of Fire", 14 },
        { 259, 270, "Dragonscale Breastplate", 46 }, { 270, 300, "Runic Leather Headband", 42 },
    },
    Blacksmithing = {
        { 1, 40, "Rough Sharpening Stone", 53 },
        { "TRAIN", "Journeyman", 75 },
        { 40, 85, "Rough Grinding Stone", 157 }, { 85, 91, "Silver Skeleton Key", 17 }, { 91, 125, "Rough Bronze Leggings", 35 },
        { 125, 129, "Iron Buckle", 7 }, { 129, 143, "Bronze Shortsword", 23 },
        { "TRAIN", "Expert", 150 },
        { 143, 175, "Bronze Warhammer", 44 }, { 175, 185, "Solid Sharpening Stone", 30 }, { 185, 211, "Heavy Mithril Gauntlet", 31 },
        { 211, 225, "Mithril Coif", 14 },
        { "TRAIN", "Artisan", 225 },
        { 225, 235, "Dense Sharpening Stone", 17 }, { 235, 250, "Heavy Mithril Boots", 67 }, { 250, 269, "Blight", 35 },
        { 269, 285, "Truesilver Champion", 80 }, { 285, 294, "Ornate Thorium Handaxe", 22 }, { 294, 300, "Goregasher Support", 13 },
    },
    Tailoring = {
        { 1, 39, "Bolt of Linen Cloth", 44 }, { 39, 45, "Simple Linen Pants", 7 }, { 45, 52, "Brown Linen Vest", 9 },
        { "TRAIN", "Journeyman", 75 },
        { 52, 77, "Linen Belt", 48 }, { 77, 106, "Woolen Cape", 50 }, { 106, 133, "Double-stitched Woolen Shoulders", 41 },
        { 133, 144, "Gloves of Meditation", 21 }, { 144, 148, "Bolt of Mageweave", 5 },
        { "TRAIN", "Expert", 150 },
        { 148, 154, "Red Swashbuckler's Shirt", 7 }, { 154, 176, "Crimson Silk Vest", 23 }, { 176, 180, "Crimson Silk Pantaloons", 4 },
        { 180, 190, "Orange Mageweave Shirt", 12 }, { 190, 213, "Long Silken Cloak", 25 },
        { "TRAIN", "Artisan", 225 },
        { 213, 248, "Black Mageweave Leggings", 82 }, { 248, 255, "Runecloth Belt", 68 }, { 255, 293, "Runecloth Cuffs", 85 },
        { 293, 300, "Swarmtender's Cord", 14 },
    },
    Enchanting = {
        { 1, 25, "Enchant Bracer - Inferior Stamina", 31 },
        { "TRAIN", "Journeyman", 75 },
        { 25, 95, "Enchant Chest - Inferior Stamina", 84 }, { 95, 110, "Enchant Bracer - Minor Stamina", 17 },
        { 110, 134, "Enchant Cloak - Minor Protection", 36 }, { 134, 144, "Enchant 2H Weapon - Minor Impact", 13 },
        { "TRAIN", "Expert", 150 },
        { 144, 160, "Enchant Boots - Minor Stamina", 18 }, { 160, 198, "Enchant Boots - Lesser Agility", 44 },
        { 198, 210, "Enchant Bracer - Strength", 14 },
        { "TRAIN", "Artisan", 225 },
        { 210, 249, "Enchant Cloak - Greater Defense", 51 }, { 249, 267, "Enchant Gloves - Agility", 73 },
        { 267, 278, "Enchant Chest - Superior Stamina", 68 }, { 278, 294, "Enchant Bracer - Greater Strength", 50 },
        { 294, 300, "Enchant Gloves - Minor Haste", 19 },
    },
    Alchemy = {
        { 1, 13, "Elixir of Minor Force", 13 },
        { "TRAIN", "Journeyman", 75 },
        { 13, 83, "Elixir of Minor Defense", 90 }, { 83, 94, "Minor Mana Potion", 27 }, { 94, 111, "Elixir of Minor Fortitude", 42 },
        { 111, 135, "Elixir of Wisdom", 28 },
        { "TRAIN", "Expert", 150 },
        { 135, 167, "Discolored Healing Potion", 63 }, { 167, 175, "Mana Potion", 8 }, { 175, 194, "Greater Discolored Healing Potion", 26 },
        { "TRAIN", "Artisan", 225 },
        { 194, 230, "Troll's Blood Elixir", 60 }, { 230, 279, "Draught of Detect Undead", 89 },
        { 279, 300, "Major Discolored Healing Potion", 23 },
    },
    Engineering = {
        { 1, 35, "Rough Blasting Powder", 46 }, { 35, 58, "Rough Dynamite", 70 }, { 58, 72, "Rough Copper Bomb", 17 },
        { "TRAIN", "Journeyman", 75 },
        { 72, 83, "Copper Tube", 12 }, { 83, 89, "Crafted Heavy Shot", 7 }, { 89, 98, "Crude Scope", 11 },
        { 98, 125, "Silver Contact", 33 }, { 125, 137, "Heavy Blasting Powder", 18 }, { 137, 145, "Whirring Bronze Gizmo", 12 },
        { "TRAIN", "Expert", 150 },
        { 145, 175, "Bronze Framework", 46 }, { 175, 186, "Solid Blasting Powder", 16 }, { 186, 201, "Iron Grenade", 29 },
        { 201, 210, "Mechanical Repair Kit", 11 },
        { "TRAIN", "Artisan", 225 },
        { 210, 245, "Hi-Impact Mithril Slugs", 80 }, { 245, 250, "Mithril Gyro-Shot", 6 }, { 250, 260, "Dense Blasting Powder", 30 },
        { 260, 300, "Thorium Widget", 92 },
    },
    Cooking = {
        { 1, 70, "Roasted Boar Meat", 83 },
        { "TRAIN", "Journeyman", 75 },
        { 70, 99, "Boiled Clams", 31 }, { 99, 128, "Dry Pork Ribs", 30 },
        { "TRAIN", "Expert", 150 },
        { 128, 198, "Goblin Deviled Clams", 105 },
        { "TRAIN", "Artisan", 225 },
        { 198, 237, "Barbecued Buzzard Wing", 49 }, { 237, 280, "Spider Sausage", 155 }, { 280, 300, "Poached Sunscale Salmon", 22 },
    },
    ["First Aid"] = {
        { 1, 44, "Linen Bandage", 48 },
        { "TRAIN", "Journeyman", 75 },
        { 44, 84, "Minor Healing Potion", 62 }, { 84, 129, "Wool Bandage", 80 },
        { "TRAIN", "Expert", 150 },
        { 129, 153, "Heavy Wool Bandage", 39 }, { 153, 210, "Silk Bandage", 228 },
        { "TRAIN", "Artisan", 225 },
        { 210, 252, "Mageweave Bandage", 72 }, { 252, 260, "Heavy Mageweave Bandage", 11 }, { 260, 300, "Runecloth Bandage", 65 },
    },
}

-- Chance of a skill point by colour: orange always, yellow usually, green sometimes, gray never
local CHANCE = { [0] = 1, [1] = 0.75, [2] = 0.25, [3] = 0 }
local COLOR = { [0] = "|cffff8040", [1] = "|cffffff00", [2] = "|cff40c040", [3] = "|cff808080" }
L.CHANCE, L.COLOR = CHANCE, COLOR

-- Net cost of one craft: reagents minus what you can sell the result for (if that setting is on)
function L:NetCost(recipeID)
    local est = ns.Recipes:Estimate(recipeID)
    if not est or not est.cost then return nil, est end
    local net = est.cost
    if ns.db.settings.levelCountResale ~= false and est.value then net = est.cost - est.value end
    return net, est
end

-- The recipe for a route step, by name. Some names have more than one recipe id: take one this
-- character knows, then one with a known output, then the lowest id (the same answer every time;
-- table order differs between Lua versions, and it picked an unknown copy in the game's Lua).
local function findRecipe(prof, name)
    local key = ns.Sources.Norm(name)
    local p = prof and ns.char and ns.char.professions and ns.char.professions[prof]
    local known = p and p.known or {}
    local function rank(id, rec) return (known[id] and 2 or 0) + (rec.out and 1 or 0) end
    local best, bestRank
    for id, rec in pairs(ns.db.recipes) do
        if (not prof or rec.prof == prof) and not rec.dummy and ns.Sources.Norm(rec.n) == key then
            local r = rank(id, rec)
            if not best or r > bestRank or (r == bestRank and id < best) then best, bestRank = id, r end
        end
    end
    return best
end

-- Known recipes that still give skill-ups, cheapest per expected skill point first
function L:BestNow(profID, p)
    local out = {}
    for id in pairs(p.known or {}) do
        local rec = ns.db.recipes[id]
        local diff = p.diff and p.diff[id]
        if rec and not rec.dummy and diff and CHANCE[diff] and CHANCE[diff] > 0 then
            local net, est = self:NetCost(id)
            out[#out + 1] = {
                id = id, rec = rec, diff = diff, chance = CHANCE[diff], net = net, est = est,
                perPoint = net and (net / CHANCE[diff]) or nil,
            }
        end
    end
    table.sort(out, function(a, b)
        if a.perPoint and b.perPoint then
            if a.perPoint ~= b.perPoint then return a.perPoint < b.perPoint end
        elseif a.perPoint then return true
        elseif b.perPoint then return false end
        return a.diff < b.diff
    end)
    -- dedupe by name
    local seen, list = {}, {}
    for _, r in ipairs(out) do
        local k = ns.Sources.Norm(r.rec.n)
        if not seen[k] then seen[k] = true list[#list + 1] = r end
    end
    return list
end

-- The route from `skill` to 300, priced. Returns steps and the total remaining cost (nil if any price is missing)
function L:Route(profID, profName, skill, knownNames)
    local route = self.ROUTES[profName]
    if not route then return nil end
    local steps, total, complete = {}, 0, true
    for _, s in ipairs(route) do
        if s[1] == "TRAIN" then
            if skill < s[3] then steps[#steps + 1] = { train = true, rank = s[2], before = s[3] } end
        elseif s[2] > skill then
            local id = findRecipe(profID, s[3])
            local crafts = s[4]
            local current = skill >= s[1]
            if current then
                -- part-way through this step: scale the remaining crafts
                crafts = math.ceil(s[4] * (s[2] - skill) / math.max(1, s[2] - s[1]))
            end
            local net = id and self:NetCost(id)
            local stepCost = net and net * crafts
            if stepCost then total = total + stepCost else complete = false end
            steps[#steps + 1] = {
                from = math.max(s[1], skill), to = s[2], name = s[3], crafts = crafts, id = id,
                rec = id and ns.db.recipes[id], net = net, cost = stepCost, current = current,
                known = knownNames and knownNames[ns.Sources.Norm(s[3])] or false,
            }
        end
    end
    return steps, total, complete
end

-- Everything the rest of the route needs, minus what earlier steps make and what's in your bags and bank
function L:Shopping(steps)
    local need, produced, order, unknown = {}, {}, {}, 0
    for _, st in ipairs(steps or {}) do
        if not st.train then
            local rec = st.rec
            if rec and rec.r and #rec.r > 0 then
                for _, r in ipairs(rec.r) do
                    if not need[r.id] then order[#order + 1] = r.id end
                    need[r.id] = (need[r.id] or 0) + r.q * st.crafts
                end
                if rec.out then
                    local each = ((rec.qmin or 1) + (rec.qmax or rec.qmin or 1)) / 2
                    produced[rec.out] = (produced[rec.out] or 0) + st.crafts * each
                end
            else
                unknown = unknown + 1
            end
        end
    end
    local list, total, complete = {}, 0, true
    for _, id in ipairs(order) do
        local n = math.ceil(need[id] - (produced[id] or 0))
        if n > 0 then
            local have = ns.Bank:Have(id)
            local buy = math.max(0, n - have)
            local unit, src = ns.Prices:ReagentCost(id)
            local cost = unit and unit * buy
            if buy > 0 then
                if cost then total = total + cost else complete = false end
            end
            list[#list + 1] = { id = id, need = n, have = have, buy = buy, unit = unit, src = src, cost = cost }
        end
    end
    table.sort(list, function(a, b)
        if (a.buy > 0) ~= (b.buy > 0) then return a.buy > 0 end
        return (a.cost or -1) > (b.cost or -1)
    end)
    return list, total, complete, unknown
end

------------------------------------------------------------------------
-- The leveling guide: the route from your skill to a target, where to learn each recipe,
-- how many crafts, and what the materials cost bought (vendor + AH) or farmed.
------------------------------------------------------------------------
-- Character level each rank asks for (Classic rules, which Forever keeps)
L.RANK_LEVEL = { Journeyman = 10, Expert = 20, Artisan = 35 }
L.TARGETS = { 75, 150, 225, 300 }

-- Materials you can gather or loot yourself (the rest come from vendors or crafting)
local FARMABLE = { SKIN = true, SCALE = true, MINE = true, GEM = true, BAR = true, HERB = true, CLOTH = true,
    ELEM = true, DROP = true, FISH = true, MEAT = true, DE = true }
L.FARMABLE = FARMABLE

-- Profession name for an ID, from this character or the route table
local function profName(profID)
    local p = ns.char and ns.char.professions[profID]
    return p and p.name
end

-- Names of the recipes you know in this profession, normalized
local function knownNames(p)
    local out = {}
    for id in pairs(p and p.known or {}) do
        local rec = ns.db.recipes[id]
        if rec and rec.n then out[ns.Sources.Norm(rec.n)] = true end
    end
    return out
end

function L:HasRoute(profID)
    local name = profName(profID)
    return name and self.ROUTES[name] ~= nil
end

-- guide = { name, skill, target, steps, crafts, mats, vendor, ah, farmSave, complete, farmItems }
--   step: { train, rank, before, level } or { from, to, name, crafts, id, rec, known, cost }
--   mat:  { id, need, have, buy, unit, src, cost, farm, info }
function L:Guide(profID, target)
    local p = ns.char and ns.char.professions[profID]
    local name = p and p.name
    if not (name and self.ROUTES[name]) then return nil end
    local skill = p.skill or 1
    target = math.max(skill + 1, math.min(target or 300, 300))
    local route = self:Route(profID, name, skill, knownNames(p)) or {}
    local steps, crafts = {}, 0
    for _, st in ipairs(route) do
        if st.train then
            if target > st.before then
                steps[#steps + 1] = { train = true, rank = st.rank, before = st.before, level = self.RANK_LEVEL[st.rank] }
            end
        elseif st.from < target then
            local s = {}
            for k, v in pairs(st) do s[k] = v end
            if st.to > target then
                -- the target falls inside this step: only the crafts up to it
                s.crafts = math.max(1, math.ceil(st.crafts * (target - st.from) / math.max(1, st.to - st.from)))
                s.to = target
            end
            -- materials cost of this step (what you pay, before selling anything)
            local est = s.id and ns.Recipes:Estimate(s.id)
            s.cost = est and est.cost and est.cost * s.crafts or nil
            crafts = crafts + s.crafts
            steps[#steps + 1] = s
        end
    end

    -- materials for every step, less what you have and what earlier steps make
    local list, _, complete, unknown = self:Shopping(steps)
    local vendor, ah, farmSave, farmItems = 0, 0, 0, 0
    for _, m in ipairs(list) do
        m.info = ns.Materials:Info(m.id)
        m.farm = ns.Materials:IsFarmable(m.id, m.info)
        if m.buy > 0 and m.cost then
            if m.src == "vendor" or m.src == "vendor (est.)" then vendor = vendor + m.cost
            else ah = ah + m.cost end
            if m.farm then farmSave = farmSave + m.cost farmItems = farmItems + 1 end
        end
    end
    return {
        name = name, skill = skill, target = target, steps = steps, crafts = crafts, mats = list,
        vendor = vendor, ah = ah, buy = vendor + ah, farm = vendor + ah - farmSave, farmSave = farmSave,
        farmItems = farmItems, complete = complete and unknown == 0,
    }
end
