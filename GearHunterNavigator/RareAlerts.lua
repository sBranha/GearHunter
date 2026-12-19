local ADDON, GHN = ...
-- Live rare and treasure alerts. WoW only reports a rare once it is actually
-- up and close enough to show on the minimap (a "vignette"). When one appears,
-- Navigator announces it on screen and in chat, plays a sound, marks the
-- matching map pin LIVE, and /ghrare drops a map pin with the arrow on it.
--   /ghrare          pin the last rare or treasure spotted
--   /ghrare on|off   turn alerts on or off
--   /ghrare treasure turn treasure alerts on or off (rares stay on)

local recent = {}     -- vignette key -> time announced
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
  local a = atlas:lower()
  if a:find("vignettekill") or a:find("vignetteeventelite") then return "Rare" end
  if a:find("vignetteloot") then return "Treasure" end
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
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r " .. text .. "  |cff9aa7b8(/ghrare to pin it)|r")
  end
  if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo["RAID_WARNING"])
  end
  if PlaySound and SOUNDKIT then
    pcall(PlaySound, kind == "Rare" and (SOUNDKIT.RAID_WARNING or 8959) or (SOUNDKIT.UI_EPICLOOT_TOAST or 8959), "Master")
  end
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
  for _, guid in ipairs(guids) do
    guid = plain(guid)
    local info = guid and call(C_VignetteInfo.GetVignetteInfo, guid)
    if type(info) == "table" then
      local kind = kindOf(info)
      local name = plain(info.name)
      if kind and type(name) == "string" and name ~= "" and (kind == "Rare" or db.treasureAlerts) then
        local key = tostring(plain(info.vignetteID) or name) .. ":" .. tostring(plain(info.objectGUID) or guid)
        local x, y
        if mapID and C_VignetteInfo.GetVignettePosition then
          local pos = call(C_VignetteInfo.GetVignettePosition, guid, mapID)
          if pos and pos.GetXY then x, y = pos:GetXY() end
          x, y = plain(x), plain(y)
        end
        GHN.liveDiscoveries[norm(name)] = {time = now, mapID = mapID, x = x, y = y, name = name, kind = kind}
        if not recent[key] or now - recent[key] > 300 then
          recent[key] = now
          GHN.lastLiveDiscovery = {kind = kind, name = name, mapID = mapID, x = x, y = y}
          announce(kind, name, mapID, x, y)
          changed = true
        end
      end
    end
  end
  if changed and self.RefreshMapDiscoveryPins then self:RefreshMapDiscoveryPins() end
end

-- True when a map record's rare/treasure was seen live in the last 5 minutes.
function GHN:IsDiscoveryLive(record)
  if not record or not record.name then return false end
  local live = self.liveDiscoveries[norm(record.name)]
  return live ~= nil and (GetTime and GetTime() or 0) - live.time < 300
end

local f = CreateFrame("Frame")
f:RegisterEvent("VIGNETTE_MINIMAP_UPDATED")
f:RegisterEvent("VIGNETTES_UPDATED")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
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
  if msg == "on" or msg == "off" then
    db.rareAlerts = msg == "on"
    say("Rare alerts " .. (db.rareAlerts and "on." or "off."))
  elseif msg == "treasure" then
    db.treasureAlerts = not db.treasureAlerts
    say("Treasure alerts " .. (db.treasureAlerts and "on." or "off."))
  else
    local last = GHN.lastLiveDiscovery
    if not last then say("No rare or treasure spotted yet. Alerts are " .. (db.rareAlerts and "on." or "off (/ghrare on).")); return end
    local _, text = GHN:PlaceMapPin(last.mapID, last.x, last.y, last.name, false)
    say(text or "Couldn't place a pin.")
  end
end
