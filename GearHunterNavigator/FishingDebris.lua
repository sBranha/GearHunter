local ADDON, GHN = ...
-- Fishing debris spots (Floating Debris, Wreckage, Driftwood and similar
-- junk pools that give crates and recipes). WoW doesn't publish where these
-- pools spawn, so Navigator learns them: every time you fish loot out of a
-- debris pool, that spot is saved and shows on the world map and Map page
-- from then on, for all your characters. Normal fish pools are ignored.

local DEBRIS_WORDS = { "debris", "wreckage", "driftwood", "flotsam", "floating wreck", "junk", "crate", "detritus" }

local LOOT_WORDS = { "crate", "bottle", "chest", "salvage", "waterlogged", "sunken", "barnacle", "flotsam", "lockbox", "strongbox", "satchel", "coffer" }

local function plain(v)
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f = pcall(fn, ...)
  if ok then return a, b, c, d, e, f end
end
local function isDebrisName(name)
  if type(name) ~= "string" then return false end
  local n = name:lower()
  for _, w in ipairs(DEBRIS_WORDS) do
    if n:find(w, 1, true) then return true end
  end
  return false
end
local function store()
  local db = GHN.db
  if not db then return nil end
  db.debrisSpots = db.debrisSpots or {}      -- [mapID] = { {x,y,name,objectID,count}, ... }
  db.debrisObjects = db.debrisObjects or {}  -- [objectID] = pool name, learned from tooltips
  return db
end
local function objectIDFromGUID(guid)
  guid = plain(guid)
  if type(guid) ~= "string" or not guid:find("^GameObject") then return nil end
  local id = select(6, strsplit("-", guid))
  return tonumber(id)
end

-- Remember the last world object you hovered: that is the pool you cast into.
local lastHover = { name = nil, time = 0 }
if GameTooltip and GameTooltip.HookScript then
  GameTooltip:HookScript("OnShow", function(tip)
    if tip.GetUnit and plain(select(2, tip:GetUnit())) then return end
    if tip.GetItem and plain(select(2, tip:GetItem())) then return end
    local line = _G.GameTooltipTextLeft1
    local text = line and plain(line:GetText())
    if isDebrisName(text) then
      lastHover.name = text
      lastHover.time = GetTime and GetTime() or 0
    end
  end)
end

function GHN:RecordDebrisSpot(name, objectID)
  local db = store()
  if not db then return end
  local mapID = C_Map and call(C_Map.GetBestMapForUnit, "player")
  if type(mapID) ~= "number" then return end
  local pos = call(C_Map.GetPlayerMapPosition, mapID, "player")
  local x, y
  if pos and pos.GetXY then x, y = pos:GetXY() end
  x, y = plain(x), plain(y)
  if type(x) ~= "number" or type(y) ~= "number" or x <= 0 or y <= 0 then return end
  x, y = math.floor(x * 1000 + .5) / 10, math.floor(y * 1000 + .5) / 10  -- 0..100, one decimal
  local list = db.debrisSpots[mapID] or {}
  db.debrisSpots[mapID] = list
  for _, s in ipairs(list) do
    if math.abs(s[1] - x) < 1.2 and math.abs(s[2] - y) < 1.2 then
      s[5] = (s[5] or 1) + 1
      if name and not s[3] then s[3] = name end
      return
    end
  end
  list[#list + 1] = { x, y, name or "Fishing Debris", objectID, 1 }
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage(string.format("|cffd6bb78Navigator|r New debris spot saved: %s (%.1f, %.1f).", name or "Fishing Debris", x, y))
  end
  if self.InvalidateDiscoveries then self:InvalidateDiscoveries(mapID) end
  if self.RefreshMapDiscoveryPins then self:RefreshMapDiscoveryPins() end
end

-- Records for Discoveries / map pins.
function GHN:GetDebrisDiscoveries(mapID)
  local db = store()
  local out = {}
  if not db or type(db.debrisSpots[mapID]) ~= "table" then return out end
  for i, s in ipairs(db.debrisSpots[mapID]) do
    out[#out + 1] = {
      id = ("debris:%d:%d"):format(mapID, i), mapID = mapID, x = s[1], y = s[2],
      name = s[3] or "Fishing Debris", category = "Debris", objectID = s[4],
      source = "Learned while fishing (" .. (s[5] or 1) .. (s[5] == 1 and " catch)" or " catches)"),
      description = "Debris pools respawn among a set of spots; one may not be up right now.",
    }
  end
  return out
end

local f = CreateFrame("Frame")
f:RegisterEvent("LOOT_OPENED")
f:SetScript("OnEvent", function()
  if not (IsFishingLoot and IsFishingLoot()) then return end
  local db = store()
  if not db then return end
  -- Which pool did this loot come from? GameObject GUID of the loot source.
  local objectID
  local n = call(GetNumLootItems) or 0
  for slot = 1, n do
    local guid = call(GetLootSourceInfo, slot)
    objectID = objectIDFromGUID(guid)
    if objectID then break end
  end
  local now = GetTime and GetTime() or 0
  local name
  if lastHover.name and now - lastHover.time < 120 then name = lastHover.name end
  if objectID and name then db.debrisObjects[objectID] = name end
  if objectID and not name then name = db.debrisObjects[objectID] end
  -- No pool name known yet: debris pools give crates, bottles and salvage,
  -- fish pools give fish. Use the loot itself as the tell.
  if not name and objectID then
    for slot = 1, n do
      local _, itemName = call(GetLootSlotInfo, slot)
      itemName = plain(itemName)
      if type(itemName) == "string" then
        local l = itemName:lower()
        for _, w in ipairs(LOOT_WORDS) do
          if l:find(w, 1, true) then name = "Fishing Debris"; break end
        end
      end
      if name then break end
    end
    if name then db.debrisObjects[objectID] = name end
  end
  -- Only debris pools; plain fish pools and open water are skipped.
  if name and isDebrisName(name) then GHN:RecordDebrisSpot(name, objectID) end
end)

-- /ghdebris : save the spot you're standing at as a debris spot by hand.
SLASH_GHDEBRIS1 = "/ghdebris"
SlashCmdList.GHDEBRIS = function()
  GHN:RecordDebrisSpot("Fishing Debris", nil)
end
