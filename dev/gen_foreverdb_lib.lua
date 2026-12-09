local D = dofile("/home/claude/fdb/load.lua")
local PREFIX = { "Pattern: ", "Recipe: ", "Plans: ", "Schematic: ", "Formula: ", "Blueprint: ", "Manual: ", "Design: " }
local function stripPrefix(n) for _, p in ipairs(PREFIX) do if n:sub(1, #p) == p then return n:sub(#p + 1), true end end return n, false end
local function npcName(id) local n = D.npc[id] return n and n[1] end
local function where(kind, id)
  local spm = D.spm[kind .. id]
  if spm then
    local best, bestN
    for map, pts in pairs(spm) do if not best or #pts > bestN then best, bestN = map, #pts end end
    local um = D.umap[best]
    local pts = spm[best]
    return um and um[1], pts[1] and pts[1] / 10, pts[2] and pts[2] / 10, best
  end
end
local function fmtPlace(kind, id, withXY)
  local z, x, y = where(kind, id)
  if not z then return nil end
  if withXY and x then return ("%s %.0f,%.0f"):format(z, x, y) end
  return z
end
-- spell -> item(s) that teach it
local teach = {}
for item, effs in pairs(D.ieff) do
  local it = D.item[item]
  if it and it[1] then
    local _, isRecipe = stripPrefix(it[1])
    if isRecipe then for _, e in ipairs(effs) do if e[1] and e[1] > 0 then teach[e[1]] = teach[e[1]] or {} table.insert(teach[e[1]], item) end end end
  end
end
-- spell -> trainers
local trains = {}
for npc, t in pairs(D.trainer) do for sp, s in pairs(t.s or {}) do
  local learn = D.tspell[sp] and D.tspell[sp].learn or sp
  trains[learn] = trains[learn] or {} table.insert(trains[learn], { npc = npc, cost = s[1], skill = s[4] })
end end

local function dropText(list)
  local mobs = {}
  for i = 1, #list, 2 do mobs[#mobs + 1] = { id = list[i], ch = list[i + 1] or 0 } end
  table.sort(mobs, function(a, b) return a.ch > b.ch end)
  if #mobs <= 3 then
    local parts = {}
    for _, m in ipairs(mobs) do
      local n = npcName(m.id)
      if n then
        local z = fmtPlace("c", m.id)
        parts[#parts + 1] = n .. (z and (", " .. z) or "") .. (m.ch > 0 and (" (%s%%)"):format(m.ch >= 100 and ("%.0f"):format(m.ch / 100) or ("%.2g"):format(m.ch / 100)) or "")
      end
    end
    if #parts > 0 then return table.concat(parts, "; ") end
  end
  -- many mobs: group by zone
  local zones, order = {}, {}
  for _, m in ipairs(mobs) do
    local z = fmtPlace("c", m.id) or "?"
    if not zones[z] then zones[z] = 0 order[#order + 1] = z end
    zones[z] = zones[z] + 1
  end
  table.sort(order, function(a, b) return zones[a] > zones[b] end)
  local parts = {}
  for i = 1, math.min(3, #order) do if order[i] ~= "?" then parts[#parts + 1] = order[i] end end
  if #parts > 0 then return ("%d kinds of mobs, mostly %s"):format(#mobs, table.concat(parts, ", ")) end
  local names, seen = {}, {}
  for _, m in ipairs(mobs) do local n = npcName(m.id) if n and not seen[n] and #names < 3 then seen[n] = true names[#names + 1] = n end end
  return table.concat(names, ", ") .. (#mobs > #names and (" and %d more"):format(#mobs - #names) or "")
end

local function vendorsOf(item)
  local v, out = D.vend[item], {}
  for _, npc in ipairs(v or {}) do out[npc] = true end
  return out
end
local function bad(q) return q:find("UNUSED") or q:find("DEPRECATED") or q:find("^%[") end
-- every way to get it: list of { kind, text, item }
local function sourcesFor(spell)
  local out = {}
  local t = trains[spell]
  if t then
    local parts, seen = {}, {}
    table.sort(t, function(a, b) return (npcName(a.npc) or "") < (npcName(b.npc) or "") end)
    for _, x in ipairs(t) do local n = npcName(x.npc) if n and not seen[n] and #parts < 2 then seen[n] = true parts[#parts + 1] = n .. ((fmtPlace("c", x.npc)) and (", " .. fmtPlace("c", x.npc)) or "") end end
    local more = 0 for n in pairs(seen) do end
    out[#out + 1] = { "T", (#parts > 0 and table.concat(parts, "; ") or "Profession trainer") .. (#t > 2 and (" and %d more"):format(#t - 2) or ""), nil, cost = t[1].cost, skill = t[1].skill }
  end
  for _, item in ipairs(teach[spell] or {}) do
    local vend = vendorsOf(item)
    local v = D.vend[item]
    if v then
      local parts, seen = {}, {}
      for _, npc in ipairs(v) do
        local n = npcName(npc)
        if n and not seen[n] and #parts < 3 then seen[n] = true local p = fmtPlace("c", npc, true) parts[#parts + 1] = n .. (p and (", " .. p) or "") end
      end
      if #parts > 0 then out[#out + 1] = { "V", table.concat(parts, "; "), item } end
    end
    local q = D.rew[item]
    if q then
      local parts, seen = {}, {}
      for _, qid in ipairs(q) do local qq = D.quest[qid] if qq and not bad(qq[1]) then local n = qq[1]:gsub("%s*%(%d+%)%a*$", "") if not seen[n] and #parts < 2 then seen[n] = true parts[#parts + 1] = "\"" .. n .. "\"" end end end
      if #parts > 0 then out[#out + 1] = { "Q", "Quest " .. table.concat(parts, " or "), item } end
    end
    local d = D.drop[item]
    if d and #d > 0 then
      local keep = {}
      for i = 1, #d, 2 do if not vend[d[i]] then keep[#keep + 1] = d[i] keep[#keep + 1] = d[i + 1] end end
      if #keep > 0 then out[#out + 1] = { "D", dropText(keep), item } end
    end
    local c = D.idrop[item]
    if c then
      local parts = {}
      for i = 1, #c, 2 do local it = D.item[c[i]] if it and #parts < 2 then parts[#parts + 1] = it[1] .. (c[i + 1] and c[i + 1] > 0 and (" (%.2g%%)"):format(c[i + 1] / 100) or "") end end
      if #parts > 0 then out[#out + 1] = { "C", "Inside " .. table.concat(parts, "; "), item } end
    end
    local o = D.odrop[item]
    if o then
      local parts = {}
      for i = 1, #o, 2 do local ob = D.obj[o[i]] if ob and #parts < 2 then local p = fmtPlace("o", o[i]) parts[#parts + 1] = ob[1] .. (p and (", " .. p) or "") end end
      if #parts > 0 then out[#out + 1] = { "C", "From " .. table.concat(parts, "; "), item } end
    end
    if D.world[item] and not d then out[#out + 1] = { "D", "World drop", item } end
  end
  return out
end
local function sourceFor(spell)
  local l = sourcesFor(spell)
  if l[1] then return l[1][1], l[1][2], l[1][3], l end
  if teach[spell] then return "U", "", teach[spell][1], l end
end
return { D = D, teach = teach, trains = trains, sourceFor = sourceFor, sourcesFor = sourcesFor }
