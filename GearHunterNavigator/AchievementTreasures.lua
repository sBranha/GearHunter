local ADDON, GHN = ...
-- Treasure and rare achievements ("Treasures of the Waking Shores",
-- "Adventurer of Azsuna"...). WoW's own achievement data says which treasures
-- and rares count and which you've already done, so the map can:
--   * mark a treasure or rare visited once its achievement step is done,
--   * show the achievement and your progress in the pin's tooltip,
--   * list what's still missing in this zone:  /ghach
--   * pin the closest one you still need:      /ghach pin
-- The index is read from the game's Exploration achievements a few at a time
-- after login, so it never causes a hitch.

local function plain(v)
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g, h, i = pcall(fn, ...)
  if ok then return a, b, c, d, e, f, g, h, i end
end
local function norm(s) return type(s) == "string" and s:lower():gsub("[^%w]", "") or "" end
local function say(t) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r " .. t) end end

local EXPLORATION = 97        -- Achievements > Exploration (all expansions sit under it)
local index = nil             -- normalized criteria name -> {achID, criteriaIndex}
local building = false
local achCount = {}           -- achID -> number of criteria

local function underExploration(cat)
  local guard = 0
  while type(cat) == "number" and cat > 0 and guard < 8 do
    if cat == EXPLORATION then return true end
    local _, parent = call(GetCategoryInfo, cat)
    cat = plain(parent)
    guard = guard + 1
  end
  return false
end

function GHN:BuildTreasureAchievementIndex(done)
  if index or building then return end
  if not (GetCategoryList and GetCategoryNumAchievements and GetAchievementInfo and GetAchievementNumCriteria and GetAchievementCriteriaInfo) then return end
  building = true
  local work = {}
  for _, cat in ipairs(call(GetCategoryList) or {}) do
    if underExploration(cat) then
      local n = call(GetCategoryNumAchievements, cat, true) or 0
      for i = 1, n do work[#work + 1] = {cat, i} end
    end
  end
  local built, pos = {}, 1
  local function step()
    local stop = math.min(#work, pos + 39)
    for k = pos, stop do
      local id = plain((call(GetAchievementInfo, work[k][1], work[k][2])))
      if type(id) == "number" and not achCount[id] then
        local n = plain(call(GetAchievementNumCriteria, id)) or 0
        achCount[id] = n
        for c = 1, n do
          local text = plain((call(GetAchievementCriteriaInfo, id, c)))
          local key = norm(text)
          if key ~= "" and not built[key] then built[key] = {id, c} end
        end
      end
    end
    pos = stop + 1
    if pos <= #work and C_Timer and C_Timer.After then
      C_Timer.After(0.05, step)
    else
      index, building = built, false
      if GHN.RefreshMapDiscoveryPins then GHN:RefreshMapDiscoveryPins() end
      if done then done() end
    end
  end
  step()
end

-- Achievement info for a map record, read live so progress is always current.
function GHN:DiscoveryAchievement(r)
  if not index or not r or not r.name then return nil end
  local hit = index[norm(r.name)]
  if not hit then return nil end
  local id, c = hit[1], hit[2]
  local _, achName, _, achDone = call(GetAchievementInfo, id)
  local _, _, critDone = call(GetAchievementCriteriaInfo, id, c)
  local total, have = achCount[id] or 0, 0
  for i = 1, total do
    local _, _, d = call(GetAchievementCriteriaInfo, id, i)
    if plain(d) == true then have = have + 1 end
  end
  return {id = id, name = plain(achName) or ("Achievement " .. id), done = plain(critDone) == true or plain(achDone) == true,
    have = have, total = total}
end

-- Done achievement steps count as visited, so Hide Visited also hides them.
local baseVisited = GHN.DiscoveryVisited
function GHN:DiscoveryVisited(r)
  if baseVisited and baseVisited(self, r) then return true end
  if r and (r.category == "Treasure" or r.category == "Rare" or r.category == "Treasures" or r.category == "Rares") then
    local a = self:DiscoveryAchievement(r)
    if a and a.done then return true end
  end
  return false
end

-- Chests you can't just open: what they need, shown when you hover the pin.
local NEEDS = {
  decrepitcache = {item = 275048, key = "Decrepit Key", text = "Drops from venom enemies in Atal'Utek, once you have Slithering Secrets at the Altar of Corrosion. One key per chest."},
  rookerycache = {text = "Buy Tasty Meat from Farstrider Aerieminder next to it and put it on the plate by the Mischievous Chick. The chick drops the key."},
  sunkendiverschest = {text = "Get 3 Diver's Key Fragments from Glittering Grouper Brinetail nearby and combine them."},
  brinecrustedchestancientamanichest = {text = "Get a Luminescent Pearl from a Bubbling Clam near 71.9, 82.8 and place it by Nacretta at 70.6, 77.1 for the key."},
  vulzahnssmuggledtreasure = {text = "Talk to Vul'zahn, then the Witherbark Cook (58.0, 48.8) and Apothecary Dezi (57.2, 48.5). Take the medicine to the cook, then the stew back to Vul'zahn for the key."},
  abandonedamaniprivateerscache = {text = "Fish a Grisly Morsel at 73.4, 66.1 and feed the dolphin. Then get the two key halves underwater at 73.1, 67.0 and 72.4, 68.4."},
  profaneritualspoilsritualchest = {text = "Click the Mysterious Trinkets in all four corners of the table."},
  graveofsomeoneforgotten = {text = "Click the grave and talk to the ghost, then the spirits at 70.4, 58.4, at 66.4, 57.2 and at 69.1, 52.7. Then come back."},
}
local function addNeeds(r)
  local n = r and NEEDS[norm(r.name)]
  if not n or not GameTooltip then return end
  if n.item then
    local have = plain(call((C_Item and C_Item.GetItemCount) or GetItemCount, n.item)) or 0
    GameTooltip:AddLine(have > 0 and ("You have " .. have .. " " .. n.key .. (have == 1 and "" or "s") .. "!") or ("Needs a " .. n.key),
      have > 0 and .4 or 1, have > 0 and 1 or .5, have > 0 and .4 or .3, true)
  end
  GameTooltip:AddLine("How: " .. n.text, .6, .85, 1, true)
end
function GHN:AddDiscoveryAchievementTooltip(r)
  addNeeds(r)
  local a = self:DiscoveryAchievement(r)
  if not a or not GameTooltip then return end
  GameTooltip:AddLine(string.format("Achievement: %s  (%d/%d)", a.name, a.have, a.total), .95, .8, .3, true)
  GameTooltip:AddLine(a.done and "Done for the achievement." or "Still needed for the achievement.", a.done and .6 or .4, a.done and .6 or 1, a.done and .6 or .4)
end

-- Missing treasures and rares in the zone you're in, grouped by achievement.
local function missingHere()
  local mapID = C_Map and call(C_Map.GetBestMapForUnit, "player")
  if not mapID then return nil end
  local groups, order = {}, {}
  for _, r in ipairs(GHN:GetZoneDiscoveries(mapID) or {}) do
    local a = GHN:DiscoveryAchievement(r)
    if a then
      local g = groups[a.id]
      if not g then g = {a = a, missing = {}, seen = {}}; groups[a.id] = g; order[#order + 1] = g end
      if not a.done and not g.seen[norm(r.name)] then
        g.seen[norm(r.name)] = true
        g.missing[#g.missing + 1] = r
      end
    end
  end
  return mapID, order
end

local function report(pinIt)
  local mapID, order = missingHere()
  if not mapID then say("Can't tell which zone you're in."); return end
  if #order == 0 then say("No treasure or rare achievements found for this zone."); return end
  local best, bestD
  local pos = call(C_Map.GetPlayerMapPosition, mapID, "player")
  local px, py
  if pos and pos.GetXY then px, py = pos:GetXY() end
  px, py = plain(px), plain(py)
  for _, g in ipairs(order) do
    local names = {}
    for _, r in ipairs(g.missing) do
      names[#names + 1] = r.name
      if px then
        local d = (r.x / 100 - px) ^ 2 + (r.y / 100 - py) ^ 2
        if not bestD or d < bestD then best, bestD = r, d end
      end
    end
    local head = string.format("|cffffd200%s|r  %d/%d", g.a.name, g.a.have, g.a.total)
    if #names == 0 then say(head .. "  |cff66ff66all found here|r")
    else say(head .. "  still need: " .. table.concat(names, ", ")) end
  end
  if pinIt then
    if best and GHN.PlaceMapPin then
      local _, text = GHN:PlaceMapPin(mapID, best.x / 100, best.y / 100, best.name, false)
      say(text or ("Map pin set on " .. best.name .. "."))
    else
      say("Nothing left to pin here.")
    end
  end
end

SLASH_GHACH1 = "/ghach"
SlashCmdList.GHACH = function(msg)
  msg = type(msg) == "string" and msg:lower():match("^%s*(.-)%s*$") or ""
  if not index then
    say("Reading your treasure and rare achievements...")
    GHN:BuildTreasureAchievementIndex(function() report(msg == "pin") end)
    return
  end
  report(msg == "pin")
end

-- When you finish a step of an achievement, pin the closest one you still need
-- for that same achievement in this zone.
local spots, spotsMap, doneSteps, lastPin = nil, nil, {}, nil
local function near(ax, ay, bx, by) return ((ax - bx) * 1.5) ^ 2 + (ay - by) ^ 2 < 2.5 end
-- A pin you set yourself for something else is left alone.
local function pinIsFree(mapID, r)
  if not (C_Map and C_Map.HasUserWaypoint and C_Map.GetUserWaypoint) then return true end
  if not call(C_Map.HasUserWaypoint) then return true end
  local p = call(C_Map.GetUserWaypoint)
  local pos = p and p.position
  if not pos then return true end
  local x, y = plain(pos.x), plain(pos.y)
  if not x or not y or plain(p.uiMapID) ~= mapID then return false end
  x, y = x * 100, y * 100
  return near(x, y, r.x, r.y) or (lastPin and lastPin.mapID == mapID and near(x, y, lastPin.x, lastPin.y)) or false
end
function GHN:CheckAchievementSteps()
  if not index then return end
  local mapID = C_Map and plain(call(C_Map.GetBestMapForUnit, "player"))
  if not mapID then return end
  local fresh = spotsMap ~= mapID
  if fresh then
    spots, spotsMap = {}, mapID
    for _, r in ipairs(self:GetZoneDiscoveries(mapID) or {}) do
      local hit = index[norm(r.name)]
      if hit then spots[#spots + 1] = {r = r, id = hit[1], c = hit[2], key = hit[1] .. ":" .. hit[2]} end
    end
  end
  local now, finished, order = {}, {}, {}
  for _, s in ipairs(spots) do
    if now[s.key] == nil then
      local _, _, d = call(GetAchievementCriteriaInfo, s.id, s.c)
      now[s.key] = plain(d) == true
    end
    if not fresh and now[s.key] and doneSteps[s.key] == false and not finished[s.key] then
      finished[s.key] = true; order[#order + 1] = s
    end
  end
  doneSteps = now
  if #order == 0 or not self:AlertOption("achNext") then return end
  local pos = call(C_Map.GetPlayerMapPosition, mapID, "player")
  local px, py
  if pos and pos.GetXY then px, py = pos:GetXY() end
  px, py = plain(px), plain(py)
  for _, f in ipairs(order) do
    local x, y = px and px * 100 or f.r.x, py and py * 100 or f.r.y
    local best, bestD
    for _, s in ipairs(spots) do
      if s.id == f.id and not now[s.key] then
        local d = ((s.r.x - x) * 1.5) ^ 2 + (s.r.y - y) ^ 2
        if not bestD or d < bestD then best, bestD = s.r, d end
      end
    end
    if best then
      -- On a rare's pin right now? What you were following comes back after it,
      -- unless this was the very thing you were following.
      local free
      if self.autoPinned then
        local held = self.heldPin and self.heldPin.pin
        free = not self.heldPin or (held and held.mapID == mapID and near(held.x * 100, held.y * 100, f.r.x, f.r.y))
        if free then self.autoPinned, self.heldPin = nil, nil end
      else free = pinIsFree(mapID, f.r) end
      if free and self.PlaceMapPin then
        local ok = self:PlaceMapPin(mapID, best.x / 100, best.y / 100, best.name, false)
        if ok then
          lastPin = {mapID = mapID, x = best.x, y = best.y}
          local a = self:DiscoveryAchievement(best)
          say("Got " .. f.r.name .. "! Next one: " .. best.name .. (a and ("  (" .. a.name .. " " .. a.have .. "/" .. a.total .. ")") or "") .. ". It's pinned on your map.")
        end
      end
      return
    end
  end
end

-- "Take me there" on the Achievements page: every known spot in every zone,
-- by name. Built the first time it's asked for.
local places
local function buildPlaces()
  places = {}
  local function add(mapID, x, y, name)
    if type(mapID) ~= "number" or type(x) ~= "number" or type(y) ~= "number" or x < 0 or x > 100 or y < 0 or y > 100 then return end
    local key = norm(name)
    if key == "" then return end
    local l = places[key]
    if not l then l = {}; places[key] = l end
    l[#l + 1] = {mapID = mapID, x = x, y = y, name = name}
  end
  for _, data in ipairs({GHN.WorldTreasureLocationsByMap or {}, GHN.WorldRareLocationsByMap or {}, GHN.WorldRareLocations or {}}) do
    for mapID, list in pairs(data) do
      mapID = tonumber(mapID)
      if mapID and type(list) == "table" then
        for _, r in ipairs(list) do add(mapID, r[2], r[3], r[4]) end
      end
    end
  end
  for _, r in ipairs(GHN.CuratedLocations or {}) do add(r.mapID, r.x, r.y, r.name) end
end
local EARN_ACHIEVEMENT = 8 -- a step that is an achievement of its own
-- The closest spot still needed for an achievement, or nil and why not.
function GHN:NextSpotForAchievement(id, depth)
  depth = depth or 0
  local total = plain(call(GetAchievementNumCriteria, id)) or 0
  if not places then buildPlaces() end
  local here = C_Map and plain(call(C_Map.GetBestMapForUnit, "player"))
  local perMap, matched, needed, inside = {}, 0, {}, {}
  for c = 1, total do
    local text, kind, d, _, _, _, _, asset = call(GetAchievementCriteriaInfo, id, c)
    text, kind, d, asset = plain(text), plain(kind), plain(d) == true, plain(asset)
    if kind == EARN_ACHIEVEMENT and type(asset) == "number" then
      if not d then inside[#inside + 1] = asset end
    else
      local list = places[norm(text)]
      if list then
        matched = matched + 1
        local seen = {}
        for _, p in ipairs(list) do
          if not seen[p.mapID] then seen[p.mapID] = true; perMap[p.mapID] = (perMap[p.mapID] or 0) + 1 end
          if not d then needed[#needed + 1] = p end
        end
      end
    end
  end
  -- One matching name out of many is a coincidence, not a place to send you.
  if #needed > 0 and (matched >= 2 or total == 1) then
    local px, py
    local pos = here and call(C_Map.GetPlayerMapPosition, here, "player")
    if pos and pos.GetXY then px, py = pos:GetXY() end
    px, py = plain(px), plain(py)
    -- This zone first, then the zone with the most of this achievement in it.
    local best, bestZone, bestD
    for _, p in ipairs(needed) do
      local zone = p.mapID == here and 1e6 or perMap[p.mapID]
      local d = p.mapID == here and px and ((p.x - px * 100) * 1.5) ^ 2 + (p.y - py * 100) ^ 2 or 0
      if not best or zone > bestZone or (zone == bestZone and (p.mapID < best.mapID or (p.mapID == best.mapID and d < bestD))) then
        best, bestZone, bestD = p, zone, d
      end
    end
    return best, id
  end
  if depth < 3 then
    for _, sub in ipairs(inside) do
      local spot, from = self:NextSpotForAchievement(sub, depth + 1)
      if spot then return spot, from end
    end
  end
end
-- Achievements with something still to find, closest first. This zone; if it's
-- all done, the other zones on this continent. Returns the list and whether it
-- had to look past this zone, or nil while the list is still being read.
local function worldSpot(mapID, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local cont, pos = call(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
  if not pos or not pos.GetXY then return nil end
  local wx, wy = pos:GetXY()
  return plain(cont), plain(wx), plain(wy)
end
function GHN:AchievementsNearMe()
  if not index then self:BuildTreasureAchievementIndex(); return nil end
  local here = C_Map and plain(call(C_Map.GetBestMapForUnit, "player"))
  if not here then return {}, false end
  local pos = call(C_Map.GetPlayerMapPosition, here, "player")
  local px, py
  if pos and pos.GetXY then px, py = pos:GetXY() end
  px, py = plain(px) or .5, plain(py) or .5
  local cont, wx, wy = worldSpot(here, px, py)
  local known = {}
  local function open(hit)
    local key = hit[1] .. ":" .. hit[2]
    if known[key] == nil then
      local _, _, stepDone = call(GetAchievementCriteriaInfo, hit[1], hit[2])
      local _, _, _, achDone = call(GetAchievementInfo, hit[1])
      known[key] = plain(stepDone) ~= true and plain(achDone) ~= true
    end
    return known[key]
  end
  local byID, out = {}, {}
  local function look(mapID)
    local zone = self.DiscoveryMapName and self:DiscoveryMapName(mapID) or nil
    for _, r in ipairs(self:GetZoneDiscoveries(mapID) or {}) do
      local hit = index[norm(r.name)]
      if hit and open(hit) then
        local d
        if mapID == here then d = ((r.x - px * 100) * 1.5) ^ 2 + (r.y - py * 100) ^ 2
        else
          local c, x, y = worldSpot(mapID, r.x / 100, r.y / 100)
          d = c and c == cont and wx and (x - wx) ^ 2 + (y - wy) ^ 2 or 1e15
        end
        local o = byID[hit[1]]
        if not o then o = {id = hit[1]}; byID[hit[1]] = o; out[#out + 1] = o end
        if not o.d or d < o.d then o.d, o.spot, o.mapID, o.x, o.y, o.zone = d, r.name, mapID, r.x, r.y, zone end
      end
    end
  end
  look(here)
  local wider = false
  if #out == 0 and C_Map.GetMapInfo and C_Map.GetMapChildrenInfo then
    wider = true
    local ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
    local CONTINENT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
    local up, guard = here, 0
    while up and guard < 8 do
      local info = call(C_Map.GetMapInfo, up)
      if not info or not info.mapType then up = nil; break end
      if info.mapType <= CONTINENT then break end
      up = info.parentMapID ~= 0 and info.parentMapID or nil
      guard = guard + 1
    end
    for _, m in ipairs(up and call(C_Map.GetMapChildrenInfo, up, ZONE, true) or {}) do
      if m.mapID ~= here then look(m.mapID) end
    end
  end
  table.sort(out, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.id < b.id end)
  return out, wider
end
-- ------------------------------------------------------------- portals --
-- Too far to fly? Pin the portal first, then the next step once you're through.
-- Portal rooms: Stormwind (84), Orgrimmar (85) and Silvermoon (2393).
local PORTALS = {
  Alliance = {hub = 84, home = 13, city = "Stormwind", to = {
    [12] = {43.7, 85.4, "Caverns of Time"}, [101] = {44.9, 85.7, "Shattrath"}, [113] = {44.4, 89.7, "Dalaran"},
    [424] = {45.7, 87.2, "Jade Forest"}, [572] = {41.3, 90.0, "Ashran"}, [619] = {42.0, 91.4, "Azsuna"},
    [875] = {40.9, 92.7, "Boralus"}, [876] = {40.9, 92.7, "Boralus"}, [1550] = {47.6, 94.9, "Oribos"},
    [1978] = {48.8, 93.5, "Valdrakken"}, [2274] = {49.1, 92.0, "Dornogal"}, quel = {48.7, 95.1, "Silvermoon"}}},
  Horde = {hub = 85, home = 12, city = "Orgrimmar", to = {
    [101] = {57.4, 91.6, "Shattrath"}, [113] = {56.2, 91.7, "Dalaran"}, [424] = {57.5, 92.3, "Jade Forest"},
    [572] = {55.2, 92.0, "Ashran"}, [619] = {57.2, 88.3, "Azsuna"}, [875] = {57.8, 89.9, "Zuldazar"},
    [876] = {57.8, 89.9, "Zuldazar"}, [1550] = {58.3, 87.9, "Oribos"}, [1978] = {57.1, 87.3, "Valdrakken"},
    [2274] = {58.6, 91.3, "Dornogal"}, quel = {56.0, 88.2, "Silvermoon"}}},
}
local SILVERMOON = 2393
local FROM_SILVERMOON = {void = {35.3, 65.5, "Voidstorm"}, harandar = {36.8, 68.4, "Harandar"},
  coiled = {56.8, 67.4, "The Coiled Isle"}, room = {53.3, 66.1}}
local SPECIAL = {[2393] = "quel", [2395] = "quel", [2437] = "quel", [2405] = "void", [2413] = "harandar", [2512] = "coiled"}
-- Some zones have more than one map with the same name, so go by name too.
local specialNames
local function specialByName(name)
  if not specialNames then
    specialNames = {}
    for id, where in pairs(SPECIAL) do
      local info = C_Map and call(C_Map.GetMapInfo, id)
      if type(info) == "table" and info.name and id ~= 2395 and id ~= 2393 then specialNames[info.name] = where end
    end
  end
  return name and specialNames[name]
end
local function region(mapID)
  local id, guard = mapID, 0
  while type(id) == "number" and id > 0 and guard < 10 do
    if SPECIAL[id] then return SPECIAL[id] end
    local info = C_Map and call(C_Map.GetMapInfo, id)
    if type(info) ~= "table" then return nil end
    if specialByName(info.name) then return specialByName(info.name) end
    if info.mapType == 2 then return id end
    id = info.parentMapID; guard = guard + 1
  end
end
-- What to pin right now to get to a spot: {mapID, x, y, name}, and the words for
-- it. No pin but words: it knows the way, not the exact spot of that portal.
local function route(spot)
  local here = C_Map and plain(call(C_Map.GetBestMapForUnit, "player"))
  local from, to = here and region(here), region(spot.mapID)
  if not from or not to or from == to then return spot, nil end
  local p = PORTALS[plain(call(UnitFactionGroup, "player")) or ""]
  if not p then return spot, nil end
  local function gate(mapID, g, text) return {mapID = mapID, x = g[1], y = g[2], name = g[3] and ("Portal to " .. g[3]) or "Portal room"}, text end
  if from == "quel" then
    local g = FROM_SILVERMOON[to]
    if g then return gate(SILVERMOON, g, "Take the portal to " .. g[3] .. " in Silvermoon" .. (to == "coiled" and " (inside Astalor's Sanctum)." or ".")) end
    -- Somewhere it has no route for: pin the spot itself, don't guess.
    if to ~= p.home and not p.to[to] then return spot, nil end
    return gate(SILVERMOON, FROM_SILVERMOON.room, "Go to the portal room in Silvermoon (upper level) and take the portal to " .. p.city .. ".")
  end
  if from == "coiled" then return gate(2512, {58.3, 48.5, "Silvermoon"}, "Take the portal back to Silvermoon, at Tokka's Landing.") end
  if from == "void" or from == "harandar" then return nil, "Take the portal back to Silvermoon first." end
  if from == p.home then
    local g = p.to[to] or ((to == "void" or to == "harandar" or to == "coiled") and p.to.quel)
    if g then return gate(p.hub, g, "Take the portal to " .. g[3] .. " in " .. p.city .. ".") end
    return spot, nil
  end
  return nil, "Get to " .. p.city .. " first (your hearthstone or a portal). The next step gets pinned when you're there."
end
local trip
local function pinTrip(openMap)
  local step, text = route(trip.spot)
  if not step then return true, text end
  local ok, message = GHN:PlaceMapPin(step.mapID, step.x / 100, step.y / 100, step.name, openMap)
  if not ok then return false, message end
  local wp = C_Map.GetUserWaypoint and call(C_Map.GetUserWaypoint)
  local pos = wp and wp.position
  trip.pin = pos and {mapID = plain(wp.uiMapID), x = plain(pos.x), y = plain(pos.y)} or nil
  lastPin = {mapID = step.mapID, x = step.x, y = step.y}
  return true, text or message
end
-- New zone: pin the next step, unless you've pinned something else meanwhile.
function GHN:ContinueTrip()
  if not trip then return end
  local here = plain(call(C_Map.GetBestMapForUnit, "player"))
  local now = here and region(here)
  if not now or now == trip.region then return end
  if InCombatLockdown and InCombatLockdown() then return end
  if GHN.autoPinned then return end -- off after a rare; the trip goes on after it
  if trip.pin and call(C_Map.HasUserWaypoint) then
    local wp = call(C_Map.GetUserWaypoint)
    local pos = wp and wp.position
    if pos and (plain(wp.uiMapID) ~= trip.pin.mapID or math.abs((plain(pos.x) or 0) - (trip.pin.x or 0)) > .002
      or math.abs((plain(pos.y) or 0) - (trip.pin.y or 0)) > .002) then trip = nil; return end
  end
  trip.region = now
  local _, text = pinTrip(false)
  if text then say("Next: " .. text) end
  if now == region(trip.spot.mapID) then trip = nil end
end
-- Where an achievement sends you: spot, zone name, and the portal words if any.
function GHN:AchievementWhere(id, chosen)
  local spot = chosen or self:NextSpotForAchievement(id)
  if not spot then return nil end
  local _, text = route(spot)
  return spot, self.DiscoveryMapName and self:DiscoveryMapName(spot.mapID) or nil, text
end
function GHN:PinNextForAchievement(id, chosen)
  local _, name, _, done = call(GetAchievementInfo, id)
  if plain(done) == true then return false, "You already have this one." end
  local spot, from = chosen, id
  if not spot then spot, from = self:NextSpotForAchievement(id) end
  if not spot then return false, "Gear Hunter doesn't have map spots for this one yet." end
  local here = plain(call(C_Map.GetBestMapForUnit, "player"))
  trip = {spot = spot, region = here and region(here)}
  local ok, text = pinTrip(true)
  if not ok then trip = nil; return false, text end
  local _, fromName = call(GetAchievementInfo, from)
  say("|cffffd200" .. (plain(fromName) or plain(name) or "") .. "|r: " .. spot.name .. (self.DiscoveryMapName and " in " .. self:DiscoveryMapName(spot.mapID) or "") .. ". " .. (text or ""))
  if trip.region and trip.region == region(spot.mapID) then trip = nil end
  return true, text
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("ACHIEVEMENT_EARNED")
f:RegisterEvent("CRITERIA_UPDATE")
local pending, waitingFight = false, false
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_ENTERING_WORLD" then
    if C_Timer and C_Timer.After then C_Timer.After(3, function() GHN:ContinueTrip() end) end
    if not index and C_Timer and C_Timer.After then
      C_Timer.After(8, function() GHN:BuildTreasureAchievementIndex(function() GHN:CheckAchievementSteps() end) end)
    end
    return
  end
  if event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_REGEN_ENABLED" then
    local function go() GHN:ContinueTrip() end
    if C_Timer and C_Timer.After then C_Timer.After(2, go) else go() end
  end
  if event == "PLAYER_REGEN_ENABLED" and not waitingFight then return end
  -- Progress changed: redraw pins once (these events can burst).
  if not index or pending then return end
  pending = true
  local function run()
    pending = false
    if InCombatLockdown and InCombatLockdown() then waitingFight = true -- pins wait until the fight is over
    else waitingFight = false; GHN:CheckAchievementSteps() end
    if GHN.RefreshMapDiscoveryPins then GHN:RefreshMapDiscoveryPins() end
  end
  if C_Timer and C_Timer.After then C_Timer.After(1, run) else run() end
end)
