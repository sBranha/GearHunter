local ADDON, GHN = ...
-- Live rare and treasure alerts. WoW only reports a rare once it is actually
-- up and close enough to show on the minimap (a "vignette"). When one appears,
-- Navigator announces it on screen and in chat, plays a sound, marks the
-- matching map pin LIVE, and /ghrare drops a map pin with the arrow on it.
--   /ghrare          pin the last rare or treasure spotted
--   /ghrare on|off   turn alerts on or off
--   /ghrare treasure turn treasure alerts on or off (rares stay on)
--   /ghrare autopin  turn automatic rare map pins on or off (on by default)
--   /ghrare debug    list the minimap markers WoW reports right now
-- Old-world rares with no minimap skull are caught from their nameplate,
-- target or mouseover instead.

local recent = {}     -- vignette key -> time announced
local yards           -- distance on a map, defined below
local farOff = {}     -- rares too far away to take the arrow: norm(name) -> true
local FAR = 500       -- yards
local lost = {}       -- rares given up on because their marker went out: norm(name) -> when
GHN.liveDiscoveries = GHN.liveDiscoveries or {}  -- normalized name -> {time, mapID, x, y}

local function plain(v)
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c = pcall(fn, ...)
  if ok then return a, b, c end
end
local function norm(s) return type(s) == "string" and s:lower():gsub("[^%w]", "") or "" end
local function options()
  local db = GHN.db
  if not db then return nil end
  if db.rareAlerts == nil then db.rareAlerts = true end
  if db.treasureAlerts == nil then db.treasureAlerts = true end
  return db
end

-- Rare = kill vignette; treasure = loot vignette. Atlas names are the stable
-- signal Blizzard's own minimap uses.
local function kindOf(info)
  local atlas = plain(info.atlasName)
  if type(atlas) ~= "string" then return nil end
  -- Atlas names vary by expansion ("VignetteKill", "Vignette-Kill-Elite",
  -- "vignettekillboss"...); compare letters only.
  local a = atlas:lower():gsub("[^%a]", "")
  if a:find("vignettekill") or a:find("vignetteeventelite") or a:find("killelite") then return "Rare" end
  if a:find("vignetteloot") or a:find("treasure") then return "Treasure" end
  return nil
end

local function announce(kind, name, mapID, x, y)
  local where = ""
  if mapID and x and y then
    local info = call(C_Map.GetMapInfo, mapID)
    where = string.format("  %s (%.1f, %.1f)", (info and info.name) or "", x * 100, y * 100)
  end
  local color = kind == "Rare" and "|cffff5555" or "|cffffd200"
  local text = color .. (kind == "Rare" and "Rare up: " or "Treasure nearby: ") .. "|r" .. name .. where
  local opt = function(k) if GHN.AlertOption then return GHN:AlertOption(k) end return true end
  if DEFAULT_CHAT_FRAME and opt("alertChat") then
    DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r " .. text .. (kind == "Rare" and "" or ""))
  end
  if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and opt("alertBanner") then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo["RAID_WARNING"])
  end
  if PlaySound and SOUNDKIT and opt("alertSound") then
    pcall(PlaySound, kind == "Rare" and (SOUNDKIT.RAID_WARNING or 8959) or (SOUNDKIT.UI_EPICLOOT_TOAST or 8959), "Master")
  end
end

-- Shared by the minimap scan and the nameplate check: record the find,
-- alert once per name every 5 minutes, and auto-pin rares.
function GHN:ReportLiveFind(kind, name, mapID, x, y)
  local db = options()
  if not db or not db.rareAlerts then return false end
  local now = GetTime and GetTime() or 0
  local key = kind .. ":" .. norm(name)
  GHN.liveDiscoveries[norm(name)] = {time = now, mapID = mapID, x = x, y = y, name = name, kind = kind}
  local function distance()
    local here = C_Map and plain(call(C_Map.GetBestMapForUnit, "player"))
    local pos = here and here == mapID and call(C_Map.GetPlayerMapPosition, here, "player")
    local px, py
    if pos and pos.GetXY then px, py = pos:GetXY() end
    return yards(mapID, plain(px), plain(py), x, y)
  end
  if recent[key] and now - recent[key] <= 300 then
    -- It was too far to bother you with, and now you've come closer. Or its
    -- marker went out (walls, another floor) and here it is again.
    local back = lost[norm(name)]
    if kind == "Rare" and (farOff[key] or back) and db.rareAutoPin ~= false and not self.autoPinned then
      local d = distance()
      if d and d <= FAR then
        farOff[key] = nil; lost[norm(name)] = nil
        if back and now - back > 15 then announce(kind, name, mapID, x, y) end
        if InCombatLockdown and InCombatLockdown() then self.pendingAutoPin = {name = name, mapID = mapID, x = x, y = y}
        elseif self.PlaceMapPin then self:PinRare(name, mapID, x, y) end
      end
    end
    return false
  end
  recent[key] = now
  GHN.lastLiveDiscovery = {kind = kind, name = name, mapID = mapID, x = x, y = y}
  if kind == "Rare" then GHN.lastLiveRare = {kind = kind, name = name, mapID = mapID, x = x, y = y, time = now} end
  announce(kind, name, mapID, x, y)
  farOff[key] = nil; lost[norm(name)] = nil
  local d = kind == "Rare" and db.rareAutoPin ~= false and distance()
  if d and d > FAR then
    farOff[key] = true
    if DEFAULT_CHAT_FRAME and (not GHN.AlertOption or GHN:AlertOption("alertChat")) then
      DEFAULT_CHAT_FRAME:AddMessage(("|cffd6bb78Navigator|r It's far off (%d yards), so your arrow stays put. |cff9aa7b8/ghrare to go there.|r"):format(d))
    end
    return true
  end
  -- Rares get the map pin and arrow straight away (treasures don't,
  -- so a chest never steals the pin from a rare). /ghrare re-pins.
  if kind == "Rare" and db.rareAutoPin ~= false and mapID and x and y and InCombatLockdown and InCombatLockdown() then
    -- Map pins can't be placed mid-fight; drop it as soon as combat ends.
    self.pendingAutoPin = {name = name, mapID = mapID, x = x, y = y}
  elseif kind == "Rare" and db.rareAutoPin ~= false and mapID and x and y and self.PlaceMapPin then
    local ok = self:PinRare(name, mapID, x, y)
    if ok and DEFAULT_CHAT_FRAME and (not GHN.AlertOption or GHN:AlertOption("alertChat")) then
      DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r Map pin set on " .. name .. ". Follow the arrow.")
    end
  end
  return true
end

function GHN:ScanLiveVignettes()
  local db = options()
  if not db or not db.rareAlerts then return end
  if not (C_VignetteInfo and C_VignetteInfo.GetVignettes and C_VignetteInfo.GetVignetteInfo) then return end
  local guids = call(C_VignetteInfo.GetVignettes)
  if type(guids) ~= "table" then return end
  local now = GetTime and GetTime() or 0
  local mapID = C_Map and call(C_Map.GetBestMapForUnit, "player")
  local changed = false
  local present, dead = {}, {}
  for _, guid in ipairs(guids) do
    guid = plain(guid)
    local info = guid and call(C_VignetteInfo.GetVignetteInfo, guid)
    if type(info) == "table" then
      local kind = kindOf(info)
      local name = plain(info.name)
      -- Somebody already killed it: no alert, and don't send you there.
      local isDead = plain(info.isDead) == true
      if isDead and type(name) == "string" then dead[norm(name)] = true end
      if kind and not isDead and type(name) == "string" and name ~= "" then present[norm(name)] = true end
      if kind and not isDead and type(name) == "string" and name ~= "" and (kind == "Rare" or db.treasureAlerts) then
        -- One alert per rare/treasure name: some rares move or respawn their
        -- minimap marker with a new GUID, which used to repeat the alert.
        local key = kind .. ":" .. norm(name)
        local x, y
        if mapID and C_VignetteInfo.GetVignettePosition then
          local pos = call(C_VignetteInfo.GetVignettePosition, guid, mapID)
          if pos and pos.GetXY then x, y = pos:GetXY() end
          x, y = plain(x), plain(y)
        end
        if self:ReportLiveFind(kind, name, mapID, x, y) then changed = true end
      end
    end
  end
  if changed and self.RefreshMapDiscoveryPins then self:RefreshMapDiscoveryPins() end
  -- Rares found by nameplate have no minimap marker: they count as present
  -- while a living one is still on screen, so their pin and LIVE label stay.
  if self.AddVisibleRareUnits then self:AddVisibleRareUnits(present) end
  self:CheckAutoPinCleared(present, dead)
  self:ExpireDeadLive(present)
end

-- ---------------------------------------------------------------- auto unpin --
-- Remove the automatic rare pin once the rare is dead: its tracking quest is
-- flagged done, or its minimap marker vanished while you were standing next
-- to it. Flying away from a live rare keeps the pin.
local function sameWaypoint(p)
  if not (C_Map and C_Map.GetUserWaypoint) then return false end
  local wp = call(C_Map.GetUserWaypoint)
  if not wp or not wp.position then return false end
  local wx, wy = wp.position.x, wp.position.y
  if wp.position.GetXY then wx, wy = wp.position:GetXY() end
  wx, wy = plain(wx), plain(wy)
  return type(wx) == "number" and math.abs(wx - p.pinX) < 0.002 and math.abs(wy - p.pinY) < 0.002
end
-- A rare borrows your arrow: what you were following is kept, and comes back
-- when the rare is dead or gone.
local function readPin()
  local wp = C_Map and C_Map.GetUserWaypoint and call(C_Map.GetUserWaypoint)
  if not wp or not wp.position then return nil end
  local x, y = wp.position.x, wp.position.y
  if wp.position.GetXY then x, y = wp.position:GetXY() end
  x, y = plain(x), plain(y)
  if type(x) ~= "number" or type(y) ~= "number" then return nil end
  return {mapID = plain(wp.uiMapID), x = x, y = y}
end
-- Saved, so a reload in the middle doesn't leave your pin stuck on the rare.
local function me() return (UnitName and UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?") end
local function savePins()
  if not GHN.db then return end
  local p = GHN.autoPinned
  GHN.db.rarePin = p and {who = me(), when = time and time() or 0, held = GHN.heldPin,
    auto = {name = p.name, key = p.key, mapID = p.mapID, x = p.x, y = p.y, pinX = p.pinX, pinY = p.pinY, questID = p.questID}} or nil
end
function GHN:RestoreRarePin()
  local s = self.db and self.db.rarePin
  if type(s) ~= "table" or type(s.auto) ~= "table" or s.who ~= me() or self.autoPinned then return end
  self.db.rarePin = nil
  if not sameWaypoint(s.auto) then return end -- you've moved the pin since
  self.autoPinned, self.heldPin = s.auto, s.held
  savePins()
end
function GHN:PinRare(name, mapID, x, y)
  -- One rare after another: keep the pin from before the first one.
  if not (self.autoPinned and (sameWaypoint(self.autoPinned) or not readPin())) then
    local quest = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and plain(call(C_SuperTrack.GetSuperTrackedQuestID))
    if type(quest) ~= "number" or quest <= 0 then quest = nil end
    local pin = readPin()
    self.heldPin = (pin or quest) and {pin = pin, quest = quest} or nil
  end
  local ok, text = self:PlaceMapPin(mapID, x, y, name, false)
  if ok then self:RememberAutoPin(name, mapID, x, y); savePins() end
  return ok, text
end
function GHN:GiveBackPin()
  local held = self.heldPin
  self.heldPin = nil
  if not held then return end
  if held.pin and UiMapPoint and UiMapPoint.CreateFromCoordinates then
    pcall(function() C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(held.pin.mapID, held.pin.x, held.pin.y)) end)
    if not held.quest and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
  end
  if held.quest and C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, held.quest) end
  if DEFAULT_CHAT_FRAME and (not GHN.AlertOption or GHN:AlertOption("alertChat")) then
    DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r Back to " .. (held.quest and "your quest." or "the pin you were following."))
  end
  if self.ContinueTrip then self:ContinueTrip() end
end
function GHN:RememberAutoPin(name, mapID, x, y)
  local questID
  if self.GetZoneDiscoveries then
    for _, r in ipairs(self:GetZoneDiscoveries(mapID)) do
      if r.category == "Rare" and norm(r.name) == norm(name) and r.questID then questID = r.questID; break end
    end
  end
  local wp = C_Map and call(C_Map.GetUserWaypoint)
  local px, py = x, y
  if wp and wp.position then
    px, py = wp.position.x, wp.position.y
    if wp.position.GetXY then px, py = wp.position:GetXY() end
  end
  self.autoPinned = {name = name, key = norm(name), mapID = mapID, x = x, y = y,
    pinX = plain(px) or x, pinY = plain(py) or y, questID = questID}
end
function GHN:ClearAutoPin(reason)
  local p = self.autoPinned
  if not p then return end
  self.autoPinned = nil
  if self.db then self.db.rarePin = nil end
  -- It's dead: drop the LIVE label straight away, whatever happens to the pin.
  self.liveDiscoveries[p.key] = nil
  if self.RefreshMapDiscoveryPins then self:RefreshMapDiscoveryPins() end
  if readPin() and not sameWaypoint(p) then self.heldPin = nil; return end  -- you set a different pin since; leave it
  if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
  if DEFAULT_CHAT_FRAME and (not GHN.AlertOption or GHN:AlertOption("alertChat")) then
    DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r " .. p.name .. " " .. reason .. " - map pin removed.")
  end
  self:GiveBackPin()
end
-- Right on top of it: 40 yards. A share of the map was too loose in big zones,
-- and called rares dead that had only gone out of minimap range.
function yards(mapID, px, py, x, y)
  if type(px) ~= "number" or type(py) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then return nil end
  local w, h
  if C_Map and C_Map.GetMapWorldSize then
    local ok, a, b = pcall(C_Map.GetMapWorldSize, mapID)
    if ok then w, h = plain(a), plain(b) end
  end
  if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then w, h = 6000, 4000 end
  return (((px - x) * w) ^ 2 + ((py - y) * h) ^ 2) ^ .5
end
local function rightThere(mapID, px, py, x, y)
  local d = yards(mapID, px, py, x, y)
  return d ~= nil and d <= 40
end
function GHN:CheckAutoPinCleared(present, dead)
  local p = self.autoPinned
  if not p then return end
  local fighting = InCombatLockdown and InCombatLockdown() -- pins wait until the fight is over
  if dead and dead[p.key] or p.questID and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    and call(C_QuestLog.IsQuestFlaggedCompleted, p.questID) == true then
    if not fighting then self:ClearAutoPin("is down") end
    return
  end
  if not present then return end
  local now = GetTime and GetTime() or 0
  local mapID = C_Map and call(C_Map.GetBestMapForUnit, "player")
  local pos = mapID == p.mapID and call(C_Map.GetPlayerMapPosition, mapID, "player")
  local px, py
  if pos and pos.GetXY then px, py = pos:GetXY() end
  local d = yards(p.mapID, plain(px), plain(py), p.x, p.y)
  if present[p.key] then
    p.goneSince = nil
    p.seenFrom = d or p.seenFrom -- how far away you could see it from
    if d and d <= 40 then p.met = true end
    return
  end
  p.goneSince = p.goneSince or now
  -- Gone while you're on top of it, or closer than where you last saw it:
  -- somebody killed it. Gone because you flew off: see below.
  local closer = d and (d <= 40 or p.seenFrom and d < p.seenFrom - 15)
  if not closer then p.closeSince = nil else p.closeSince = p.closeSince or now end
  if fighting then return end
  -- You're leaving it (well past where you last saw it, or in another zone):
  -- ten seconds. Out of sight for no clear reason: thirty.
  local leaving = not d or (p.seenFrom and d > p.seenFrom + 40)
  if not leaving then p.leftSince = nil else p.leftSince = p.leftSince or now end
  -- Up close with it and then it's gone: it died. Never saw it up close: it may
  -- be inside or on another floor, so give it longer.
  if (p.closeSince and now - p.closeSince >= (p.met and 3 or 15)) or (p.leftSince and now - p.leftSince >= 10) or now - p.goneSince >= 30 then
    if not p.met then lost[p.key] = now end
    self:ClearAutoPin("is gone")
  end
end

-- True when a map record's rare/treasure was seen live in the last 5 minutes.
function GHN:IsDiscoveryLive(record)
  if not record or not record.name then return false end
  local live = self.liveDiscoveries[norm(record.name)]
  return live ~= nil and (GetTime and GetTime() or 0) - live.time < 300
end

local back = CreateFrame("Frame")
back:RegisterEvent("PLAYER_ENTERING_WORLD")
back:SetScript("OnEvent", function()
  if C_Timer and C_Timer.After then C_Timer.After(2, function() GHN:RestoreRarePin() end) end
end)
local regen = CreateFrame("Frame")
regen:RegisterEvent("PLAYER_REGEN_ENABLED")
regen:SetScript("OnEvent", function()
  local p = GHN.pendingAutoPin
  GHN.pendingAutoPin = nil
  if p and GHN.PlaceMapPin and GHN.liveDiscoveries[norm(p.name)] then
    GHN:PinRare(p.name, p.mapID, p.x, p.y)
  end
  GHN:ScanLiveVignettes()
end)

local f = CreateFrame("Frame")
f:RegisterEvent("VIGNETTE_MINIMAP_UPDATED")
f:RegisterEvent("VIGNETTES_UPDATED")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("LOOT_CLOSED")
f:RegisterEvent("QUEST_LOG_CRITERIA_UPDATE")
local pending = false
f:SetScript("OnEvent", function()
  -- Vignette events burst; check once shortly after.
  if pending then return end
  pending = true
  local function run() pending = false; GHN:ScanLiveVignettes() end
  if C_Timer and C_Timer.After then C_Timer.After(0.3, run) else run() end
end)

SLASH_GHRARE1 = "/ghrare"
SlashCmdList.GHRARE = function(msg)
  local db = options()
  msg = type(msg) == "string" and msg:lower():match("^%s*(.-)%s*$") or ""
  local say = function(t) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r " .. t) end end
  if not db then say("Navigator is still loading."); return end
  if msg == "debug" then
    -- Lists every minimap marker WoW reports right now, to see why one didn't alert.
    local guids = C_VignetteInfo and call(C_VignetteInfo.GetVignettes) or {}
    say("Minimap markers right now: " .. #guids)
    for _, guid in ipairs(guids) do
      local info = call(C_VignetteInfo.GetVignetteInfo, plain(guid))
      if type(info) == "table" then
        say("  " .. tostring(plain(info.name)) .. "  atlas=" .. tostring(plain(info.atlasName)) ..
          "  type=" .. tostring(info.vignetteType and plain(info.vignetteType) or "?") .. "  -> " .. tostring(kindOf(info) or "ignored"))
      end
    end
    return
  end
  if msg == "on" or msg == "off" then
    db.rareAlerts = msg == "on"
    say("Rare alerts " .. (db.rareAlerts and "on." or "off."))
  elseif msg == "autopin" then
    db.rareAutoPin = db.rareAutoPin == false
    say("Automatic rare map pins " .. (db.rareAutoPin ~= false and "on." or "off."))
  elseif msg == "treasure" then
    db.treasureAlerts = not db.treasureAlerts
    say("Treasure alerts " .. (db.treasureAlerts and "on." or "off."))
  else
    -- A rare first, if one popped in the last five minutes; else the last find.
    local rare = GHN.lastLiveRare
    local last = rare and (GetTime and GetTime() or 0) - rare.time < 300 and rare or GHN.lastLiveDiscovery
    if not last then say("No rare or treasure spotted yet. Alerts are " .. (db.rareAlerts and "on." or "off (/ghrare on).")); return end
    local _, text = GHN:PlaceMapPin(last.mapID, last.x, last.y, last.name, false)
    say(text or "Couldn't place a pin.")
  end
end

-- Any LIVE rare/treasure whose minimap marker is gone while you're right next
-- to it was killed or looted: remove its LIVE label now rather than after the
-- five-minute timeout. (Out of range, the label just times out as before.)
function GHN:ExpireDeadLive(present)
  if not present then return end
  local mapID = C_Map and call(C_Map.GetBestMapForUnit, "player")
  local pos = mapID and call(C_Map.GetPlayerMapPosition, mapID, "player")
  local px, py
  if pos and pos.GetXY then px, py = pos:GetXY() end
  px, py = plain(px), plain(py)
  local changed = false
  for key, live in pairs(self.liveDiscoveries) do
    if not present[key] and live.mapID == mapID and rightThere(mapID, px, py, live.x, live.y) then
      self.liveDiscoveries[key] = nil
      changed = true
    end
  end
  if changed and self.RefreshMapDiscoveryPins then self:RefreshMapDiscoveryPins() end
end

-- Vignette events don't always fire for a marker that is already on the
-- minimap (after a /reload or when it was up before you arrived). Re-check
-- every few seconds so those still alert.
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(4, function()
    if not (InCombatLockdown and InCombatLockdown()) or GHN.autoPinned then GHN:ScanLiveVignettes() end
  end)
end

-- ------------------------------------------------------------- nameplates --
-- Many old-world rares (Classic, Burning Crusade...) never got a minimap skull,
-- so the minimap scan can't see them. WoW still marks them as rare on the unit
-- itself, so check every nameplate, target and mouseover as it appears.
-- Nameplates only show close by, so the rare's spot is taken as yours.
local seenUnits = {}
local function checkUnit(unit)
  if not unit or not UnitExists or not call(UnitExists, unit) then return end
  if call(UnitIsPlayer, unit) or call(UnitIsDead, unit) or call(UnitPlayerControlled, unit) then return end
  local class = plain(call(UnitClassification, unit))
  local guid = plain(call(UnitGUID, unit))
  local name = plain(call(UnitName, unit))
  if type(name) ~= "string" or name == "" then return end
  -- WoW doesn't always say "rare" (or hides it); a name on this zone's rare
  -- list counts too.
  if class ~= "rare" and class ~= "rareelite" and not GHN:IsKnownRareHere(name) then return end
  if guid then
    if seenUnits[guid] then return end
    seenUnits[guid] = true
  end
  local mapID = C_Map and call(C_Map.GetBestMapForUnit, "player")
  local x, y
  if mapID and C_Map.GetPlayerMapPosition then
    local pos = call(C_Map.GetPlayerMapPosition, mapID, "player")
    if pos and pos.GetXY then x, y = pos:GetXY() end
    x, y = plain(x), plain(y)
  end
  if GHN:ReportLiveFind("Rare", name, mapID, x, y) and GHN.RefreshMapDiscoveryPins then
    GHN:RefreshMapDiscoveryPins()
  end
end
GHN.CheckRareUnit = checkUnit

local rareNames, rareNamesMap = nil, nil
function GHN:IsKnownRareHere(name)
  local mapID = C_Map and call(C_Map.GetBestMapForUnit, "player")
  if not mapID then return false end
  if rareNamesMap ~= mapID then
    rareNames, rareNamesMap = {}, mapID
    for _, r in ipairs((GHN.WorldRareLocationsByMap or {})[mapID] or {}) do
      if type(r[4]) == "string" then rareNames[norm(r[4])] = true end
    end
  end
  return rareNames[norm(name)] == true
end

-- Also sweep every visible nameplate and the soft-target units every few
-- seconds: a nameplate that appeared before /reload, or while alerts were
-- busy, never sends the "added" event again.
local SOFT = {"target", "mouseover", "softenemy", "softinteract", "focus"}
function GHN:SweepRareUnits()
  for _, u in ipairs(SOFT) do pcall(checkUnit, u) end
  if C_NamePlate and C_NamePlate.GetNamePlates then
    for _, plate in ipairs(call(C_NamePlate.GetNamePlates) or {}) do
      local token = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
      if token then pcall(checkUnit, token) end
    end
  end
end
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(2, function() GHN:SweepRareUnits() end)
end

local function livingRareName(unit)
  if not call(UnitExists, unit) or call(UnitIsDead, unit) then return nil end
  local class = plain(call(UnitClassification, unit))
  local name = plain(call(UnitName, unit))
  if type(name) ~= "string" or name == "" then return nil end
  if class ~= "rare" and class ~= "rareelite" and not GHN:IsKnownRareHere(name) then return nil end
  return name
end
function GHN:AddVisibleRareUnits(present)
  local units = {"target", "mouseover"}
  if C_NamePlate and C_NamePlate.GetNamePlates then
    for _, plate in ipairs(call(C_NamePlate.GetNamePlates) or {}) do
      local token = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
      if token then units[#units + 1] = token end
    end
  end
  for _, unit in ipairs(units) do
    local name = livingRareName(unit)
    if name then present[norm(name)] = true end
  end
end

local np = CreateFrame("Frame")
np:RegisterEvent("NAME_PLATE_UNIT_ADDED")
np:RegisterEvent("PLAYER_TARGET_CHANGED")
np:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
np:RegisterEvent("PLAYER_SOFT_ENEMY_CHANGED")
np:RegisterEvent("ZONE_CHANGED_NEW_AREA")
np:SetScript("OnEvent", function(_, event, unit)
  if event == "ZONE_CHANGED_NEW_AREA" then wipe(seenUnits) return end
  if event == "PLAYER_TARGET_CHANGED" then unit = "target"
  elseif event == "UPDATE_MOUSEOVER_UNIT" then unit = "mouseover"
  elseif event == "PLAYER_SOFT_ENEMY_CHANGED" then unit = "softenemy" end
  pcall(checkUnit, unit)
end)

-- ------------------------------------------------------------ where am I --
-- Your spot in big numbers on the minimap, in place of the game's tiny ones.
if Minimap then
  local box = CreateFrame("Frame", nil, Minimap)
  box:SetSize(120, 22); box:SetPoint("BOTTOM", Minimap, "BOTTOM", 0, 3); box:SetFrameLevel(Minimap:GetFrameLevel() + 20)
  box:EnableMouse(false)
  local back = box:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints(); back:SetColorTexture(0, 0, 0, .5)
  local text = box:CreateFontString(nil, "OVERLAY")
  text:SetFont("Fonts\\FRIZQT__.TTF", 17, "OUTLINE"); text:SetPoint("CENTER"); text:SetTextColor(1, .85, .35)
  back:Hide(); text:Hide()
  local wait = 0
  box:SetScript("OnUpdate", function(_, dt)
    wait = wait + (dt or 0)
    if wait < .2 then return end
    wait = 0
    local x, y
    if GHN.db and GHN:AlertOption("bigCoords") then
      local mapID = C_Map and plain(call(C_Map.GetBestMapForUnit, "player"))
      local pos = mapID and call(C_Map.GetPlayerMapPosition, mapID, "player")
      if pos and pos.GetXY then x, y = pos:GetXY() end
      x, y = plain(x), plain(y)
    end
    local show = type(x) == "number" and type(y) == "number" and (x > 0 or y > 0)
    if show then text:SetText(("%.1f, %.1f"):format(x * 100, y * 100)) end
    text:SetShown(show); back:SetShown(show)
    local theirs = MinimapCluster and MinimapCluster.MinimapContainer and MinimapCluster.MinimapContainer.PlayerCoords
    if theirs and theirs.SetAlpha then theirs:SetAlpha(show and 0 or 1) end
  end)
end
