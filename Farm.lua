-- Material farming: track a farm run, learn where things are, and plot the best loop through them.
--   * A run counts what you loot of one material, per zone, and works out items and gold per hour.
--   * Every time you gather or skin a crafting material, the spot is remembered (map and position).
--   * The route is the shortest loop through the known spots on your current map, drawn on the
--     world map, with an arrow on screen pointing at the next spot.
--   * If GatherMate2 is installed, the herb and ore nodes it knows are used too.
local _, ns = ...
local Farm = ns.Module("Farm")

local MERGE = 0.012      -- spots closer than this (in map units, ~1% of the map) are the same spot
local REACHED = 30       -- yards: close enough to count as "there"
local MIN_RATE_SECS = 300 -- a zone needs 5 minutes of farming before its rate is trusted

------------------------------------------------------------------------
-- Where am I
------------------------------------------------------------------------
function Farm:PlayerPos()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then return nil end
    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    if not x or (x == 0 and y == 0) then return nil end
    return mapID, x, y
end

-- Yards between two points on the same map (nil inside instances)
function Farm:Yards(mapID, x1, y1, x2, y2)
    if not (C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local _, a = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x1, y1))
    local _, b = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x2, y2))
    if not (a and b) then return nil end
    local ax, ay = a:GetXY()
    local bx, by = b:GetXY()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2), bx - ax, by - ay
end

------------------------------------------------------------------------
-- Spot memory: ns.db.spots[itemID][mapID] = { {x, y, n = times, mob = true?}, ... }
------------------------------------------------------------------------
function Farm:RecordSpot(itemID, mapID, x, y, fromMob)
    ns.db.spots = ns.db.spots or {}
    local byMap = ns.db.spots[itemID] or {}
    ns.db.spots[itemID] = byMap
    local list = byMap[mapID] or {}
    byMap[mapID] = list
    for _, p in ipairs(list) do
        if math.abs(p.x - x) < MERGE and math.abs(p.y - y) < MERGE then
            -- same spot: nudge it toward the average position
            p.x = (p.x * p.n + x) / (p.n + 1)
            p.y = (p.y * p.n + y) / (p.n + 1)
            p.n = p.n + 1
            return p
        end
    end
    local p = { x = x, y = y, n = 1, mob = fromMob or nil }
    list[#list + 1] = p
    return p
end

------------------------------------------------------------------------
-- GatherMate2 (optional): its herb and ore databases, matched to the material by node name
------------------------------------------------------------------------
local function nodeMatches(nodeName, itemName)
    if not (nodeName and itemName) then return false end
    local n = nodeName:lower()
    local i = itemName:lower()
    if n == i then return true end
    -- "Rich Thorium Vein" / "Small Thorium Vein" / "Ooze Covered Mithril Deposit" -> "thorium ore" / "mithril ore"
    local base = n:gsub("^rich ", ""):gsub("^small ", ""):gsub("^ooze covered ", ""):gsub("^hakkari ", "")
        :gsub(" vein$", ""):gsub(" deposit$", "")
    return base .. " ore" == i
end

function Farm:GatherMateSpots(itemID, mapID)
    local GM = _G.GatherMate2
    if not (GM and GM.nodeIDs) then return {} end
    local itemName = ns.ItemInfo(itemID)
    if not itemName then return {} end
    local out = {}
    local dbs = { ["Herb Gathering"] = _G.GatherMate2HerbDB, ["Mining"] = _G.GatherMate2MineDB }
    for kind, db in pairs(dbs) do
        local ids = GM.nodeIDs[kind]
        local want = {}
        if ids and db then
            for nodeName, nodeID in pairs(ids) do
                if nodeMatches(nodeName, itemName) then want[nodeID] = true end
            end
        end
        local zone = db and db[mapID]
        if next(want) and type(zone) == "table" then
            for coord, nodeID in pairs(zone) do
                if want[nodeID] and type(coord) == "number" then
                    -- GatherMate2 packs coordinates as XXXXYYYYLL (x and y in 1/10000ths)
                    local x = math.floor(coord / 1000000) / 10000
                    local y = math.floor((coord % 1000000) / 100) / 10000
                    out[#out + 1] = { x = x, y = y, n = 1, gm = true }
                end
            end
        end
    end
    return out
end
Farm.NodeMatches = nodeMatches

-- All known spots for a material on one map: yours first, then GatherMate2's that aren't duplicates
function Farm:Spots(itemID, mapID)
    local list = {}
    local mine = ns.db.spots and ns.db.spots[itemID] and ns.db.spots[itemID][mapID] or {}
    for _, p in ipairs(mine) do list[#list + 1] = p end
    for _, g in ipairs(self:GatherMateSpots(itemID, mapID)) do
        local dup = false
        for _, p in ipairs(mine) do
            if math.abs(p.x - g.x) < MERGE and math.abs(p.y - g.y) < MERGE then dup = true break end
        end
        if not dup then list[#list + 1] = g end
    end
    return list
end

-- Maps where you know spots for this material, most spots first
function Farm:KnownMaps(itemID)
    local out = {}
    for mapID, list in pairs(ns.db.spots and ns.db.spots[itemID] or {}) do out[#out + 1] = { mapID, #list } end
    table.sort(out, function(a, b) return a[2] > b[2] end)
    return out
end

------------------------------------------------------------------------
-- The route: shortest loop through the spots (nearest neighbour, then 2-opt to remove crossings)
------------------------------------------------------------------------
local function dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end

function Farm.PlanLoop(points, startX, startY)
    local n = #points
    if n == 0 then return {} end
    -- start at the spot nearest to you
    local start, best = 1, math.huge
    if startX then
        for i, p in ipairs(points) do
            local d = (p.x - startX) ^ 2 + (p.y - startY) ^ 2
            if d < best then best, start = d, i end
        end
    end
    local used, tour = {}, { points[start] }
    used[start] = true
    for _ = 2, n do
        local last, pick, pd = tour[#tour], nil, math.huge
        for i, p in ipairs(points) do
            if not used[i] then
                local d = dist(last, p)
                if d < pd then pd, pick = d, i end
            end
        end
        used[pick] = true
        tour[#tour + 1] = points[pick]
    end
    -- 2-opt: reverse any segment that makes the loop shorter
    if n >= 4 then
        local improved, passes = true, 0
        while improved and passes < 40 do
            improved, passes = false, passes + 1
            for i = 1, n - 2 do
                for j = i + 2, n do
                    local a, b = tour[i], tour[i + 1]
                    local c, d = tour[j], tour[(j % n) + 1]
                    if (j % n) + 1 ~= i then
                        if dist(a, c) + dist(b, d) < dist(a, b) + dist(c, d) - 1e-9 then
                            local lo, hi = i + 1, j
                            while lo < hi do tour[lo], tour[hi] = tour[hi], tour[lo] lo, hi = lo + 1, hi - 1 end
                            improved = true
                        end
                    end
                end
            end
        end
    end
    return tour
end

function Farm.LoopLength(tour)
    local total = 0
    for i = 1, #tour do total = total + dist(tour[i], tour[(i % #tour) + 1]) end
    return total
end

------------------------------------------------------------------------
-- Farm runs
------------------------------------------------------------------------
function Farm:Active() return self.run end

function Farm:Start(itemID)
    if self.run then self:Stop() end
    local mapID, x, y = self:PlayerPos()
    self.run = { id = itemID, t0 = time(), count = 0, zones = {}, zoneStart = time(), zone = GetRealZoneText and GetRealZoneText() or "?" }
    self:Replan()
    if ns.UI and ns.UI.ShowFarmBar then ns.UI:ShowFarmBar() end
    ns.Print("Farming " .. (select(2, ns.ItemInfo(itemID)) or "this material") .. ". Gather or skin as usual: I'll count, time and map it.")
end

local function closeZone(run)
    local secs = time() - (run.zoneStart or time())
    local z = run.zones[run.zone] or { secs = 0, count = 0 }
    run.zones[run.zone] = z
    z.secs = z.secs + secs
    run.zoneStart = time()
end

function Farm:Stop()
    local run = self.run
    if not run then return end
    closeZone(run)
    ns.db.farmLog = ns.db.farmLog or {}
    local log = ns.db.farmLog[run.id] or {}
    ns.db.farmLog[run.id] = log
    for zone, z in pairs(run.zones) do
        if z.secs > 0 then log[#log + 1] = { zone = zone, secs = z.secs, count = z.count, t = time() } end
    end
    while #log > 200 do table.remove(log, 1) end
    self.run, self.route, self.target = nil, nil, nil
    if ns.UI and ns.UI.HideFarmBar then ns.UI:HideFarmBar() end
    self:DrawMap()
    ns.Print(("Farm finished: %d %s in %s."):format(run.count, ns.ItemInfo(run.id) or "items", SecondsToTime and SecondsToTime(time() - run.t0) or ((time() - run.t0) .. "s")))
end

-- Items per hour for the current run
function Farm:Rate()
    local run = self.run
    if not run then return 0, 0 end
    local secs = math.max(1, time() - run.t0)
    local perHour = run.count * 3600 / secs
    local unit = ns.Prices:AH(run.id) or ns.Prices:ReagentCost(run.id) or 0
    return perHour, perHour * unit
end

-- Your best zones for a material, by items per hour over all your runs
function Farm:BestZones(itemID)
    local by = {}
    for _, e in ipairs(ns.db.farmLog and ns.db.farmLog[itemID] or {}) do
        local z = by[e.zone] or { zone = e.zone, secs = 0, count = 0 }
        by[e.zone] = z
        z.secs, z.count = z.secs + e.secs, z.count + e.count
    end
    local list = {}
    for _, z in pairs(by) do
        if z.secs >= MIN_RATE_SECS then
            z.perHour = z.count * 3600 / z.secs
            list[#list + 1] = z
        end
    end
    table.sort(list, function(a, b) return a.perHour > b.perHour end)
    return list
end

------------------------------------------------------------------------
-- Route following
------------------------------------------------------------------------
function Farm:Replan()
    local run = self.run
    if not run then return end
    local mapID, x, y = self:PlayerPos()
    self.route = nil
    self.target = nil
    if not mapID then self:DrawMap() return end
    local spots = self:Spots(run.id, mapID)
    if #spots >= 2 then
        self.route = { mapID = mapID, points = self.PlanLoop(spots, x, y) }
        self.target = 1
        -- if the nearest spot is where we stand, aim for the next one
        local d = self:Yards(mapID, x, y, self.route.points[1].x, self.route.points[1].y)
        if d and d < REACHED then self.target = 2 end
    end
    self:DrawMap()
end

function Farm:Next()
    if not (self.route and self.target) then return end
    self.target = (self.target % #self.route.points) + 1
    self:DrawMap()
end

-- Where to go next: distance in yards, and the angle to turn (radians, for the arrow)
function Farm:Guide()
    local r = self.route
    if not (r and self.target) then return nil end
    local mapID, x, y = self:PlayerPos()
    if mapID ~= r.mapID then return nil, "other map" end
    local p = r.points[self.target]
    local yards, dx, dy = self:Yards(mapID, x, y, p.x, p.y)
    if not yards then return nil end
    if yards < REACHED then
        self:Next()
        return self:Guide()
    end
    -- world X points north, world Y points west; facing is measured from north toward west
    local angle = math.atan2(dy, dx)
    local facing = GetPlayerFacing and GetPlayerFacing() or 0
    return yards, angle - facing, self.target, #r.points
end

------------------------------------------------------------------------
-- Loot: count the run and remember the spot
------------------------------------------------------------------------
local function lootSourceIsMob(slot)
    if not GetLootSourceInfo then return false end
    local guid = GetLootSourceInfo(slot)
    return type(guid) == "string" and (guid:find("^Creature") or guid:find("^Vehicle")) and true or false
end

ns.On("LOOT_READY", function()
    if not (GetNumLootItems and GetLootSlotLink) then return end
    local mapID, x, y = Farm:PlayerPos()
    local run = Farm.run
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink(slot)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id then
            local _, _, qty = GetLootSlotInfo(slot)
            qty = qty or 1
            if mapID and ns.Materials.IsReagent(id) then
                local spot = Farm:RecordSpot(id, mapID, x, y, lootSourceIsMob(slot))
                if run and id == run.id and spot.n == 1 then run.newSpot = true end
            end
            if run and id == run.id then
                run.count = run.count + qty
                local z = run.zones[run.zone] or { secs = 0, count = 0 }
                run.zones[run.zone] = z
                z.count = z.count + qty
            end
        end
    end
    if run and run.newSpot then
        -- a new spot for this material: plan the loop again so it's included
        run.newSpot = nil
        Farm:Replan()
    elseif run then
        -- looting at the spot we were heading for counts as reaching it
        if Farm.route and Farm.target and mapID == Farm.route.mapID then
            local p = Farm.route.points[Farm.target]
            local d = Farm:Yards(mapID, x, y, p.x, p.y)
            if d and d < REACHED * 2 then Farm:Next() end
        end
        if ns.UI and ns.UI.UpdateFarmBar then ns.UI:UpdateFarmBar() end
    end
end)

ns.On("ZONE_CHANGED_NEW_AREA", function()
    local run = Farm.run
    if not run then return end
    closeZone(run)
    run.zone = GetRealZoneText and GetRealZoneText() or "?"
    Farm:Replan()
end)

------------------------------------------------------------------------
-- World map overlay: dots for the spots, lines for the loop, the next spot highlighted
------------------------------------------------------------------------
local overlay
local function canvas()
    return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
end

function Farm:DrawMap()
    local child = canvas()
    if not child then return end
    if not overlay then
        overlay = CreateFrame("Frame", nil, child)
        overlay:SetAllPoints(child)
        overlay:SetFrameLevel((child:GetFrameLevel() or 1) + 50)
        overlay.dots, overlay.lines = {}, {}
        overlay.label = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        overlay.label:SetPoint("TOP", 0, -16)
    end
    for _, d in ipairs(overlay.dots) do d:Hide() end
    for _, l in ipairs(overlay.lines) do l:Hide() end
    overlay.label:SetText("")
    local r = self.route
    local shown = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    if not (r and shown == r.mapID) then return end
    local w, h = child:GetWidth(), child:GetHeight()
    if not (w and h and w > 0) then return end
    local scale = w / 1000
    local pts = r.points
    local c = ns.UI and ns.UI.theme and ns.UI.theme.border or { 1, 0.8, 0.3 }
    for i, p in ipairs(pts) do
        local q = pts[(i % #pts) + 1]
        local l = overlay.lines[i]
        if not l then l = overlay:CreateLine(nil, "ARTWORK") overlay.lines[i] = l end
        l:SetThickness(math.max(2, 3 * scale))
        l:SetColorTexture(c[1], c[2], c[3], 0.75)
        l:SetStartPoint("TOPLEFT", overlay, p.x * w, -p.y * h)
        l:SetEndPoint("TOPLEFT", overlay, q.x * w, -q.y * h)
        l:Show()
        local d = overlay.dots[i]
        if not d then
            d = overlay:CreateTexture(nil, "OVERLAY")
            d:SetTexture("Interface\\AddOns\\ArtisanLedger\\Media\\FX\\glow")
            d:SetBlendMode("ADD")
            overlay.dots[i] = d
        end
        local isNext = i == self.target
        local size = (isNext and 26 or 14) * math.max(1, scale)
        d:SetSize(size, size)
        if isNext then d:SetVertexColor(0.3, 1, 0.3) else d:SetVertexColor(1, 0.85, 0.3) end
        d:ClearAllPoints()
        d:SetPoint("CENTER", overlay, "TOPLEFT", p.x * w, -p.y * h)
        d:Show()
    end
    overlay.label:SetText(("Artisan Ledger farm loop: %d spots, next one in green"):format(#pts))
end

function Farm:OnLogin()
    if WorldMapFrame and WorldMapFrame.OnMapChanged and hooksecurefunc then
        hooksecurefunc(WorldMapFrame, "OnMapChanged", function() Farm:DrawMap() end)
    end
    if WorldMapFrame and WorldMapFrame.HookScript then
        WorldMapFrame:HookScript("OnShow", function() Farm:DrawMap() end)
    end
end
