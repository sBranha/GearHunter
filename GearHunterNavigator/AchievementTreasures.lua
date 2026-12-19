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

function GHN:AddDiscoveryAchievementTooltip(r)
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

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("ACHIEVEMENT_EARNED")
f:RegisterEvent("CRITERIA_UPDATE")
local pending = false
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_ENTERING_WORLD" then
    if not index and C_Timer and C_Timer.After then
      C_Timer.After(8, function() GHN:BuildTreasureAchievementIndex() end)
    end
    return
  end
  -- Progress changed: redraw pins once (these events can burst).
  if not index or pending then return end
  pending = true
  local function run() pending = false; if GHN.RefreshMapDiscoveryPins then GHN:RefreshMapDiscoveryPins() end end
  if C_Timer and C_Timer.After then C_Timer.After(1, run) else run() end
end)
