local ADDON, GHN = ...
_G.GearHunterNavigator = GHN
GHN.version = "0.8.6"
GHN.EVENT_LIMIT = 40
local defaults = { steps = {}, notes = {}, diagnostic = {}, mountID = nil, tab = "Dashboard" }

local function InitializeSaved()
  if type(GearHunterNavigatorDB) ~= "table" then GearHunterNavigatorDB = {} end
  for k,v in pairs(defaults) do
    if GearHunterNavigatorDB[k] == nil then
      GearHunterNavigatorDB[k] = type(v) == "table" and {} or v
    end
  end
  GHN.db = GearHunterNavigatorDB
end

function GHN:Log(kind, message)
  if not self.db then return end
  local events = self.db.diagnostic
  if type(events) ~= "table" then events = {}; self.db.diagnostic = events end
  local stamp = date and date("%Y-%m-%d %H:%M:%S") or "unknown time"
  table.insert(events, 1, {at=stamp, kind=tostring(kind or "INFO"), message=tostring(message or "")})
  while #events > self.EVENT_LIMIT do table.remove(events) end
  if self.RefreshDiagnostics and self.db.tab == "Diagnostics" then pcall(function() self:RefreshDiagnostics() end) end
end

-- Shortens text for a label without cutting a multi-byte (accented) character
-- in half, which showed as broken characters on non-English clients.
function GHN:ClipText(text, max)
  text = tostring(text or "")
  if #text <= max then return text end
  local cut = max - 3
  while cut > 0 do
    local byte = text:byte(cut + 1)
    if not byte or byte < 128 or byte >= 192 then break end
    cut = cut - 1
  end
  return text:sub(1, cut) .. "..."
end

function GHN:Safe(label, fn)
  local ok, result = pcall(fn)
  if not ok then self:Log("ERROR", label .. ": " .. tostring(result)) end
  return ok, result
end

function GHN:GetCharacterSummary()
  local className = UnitClass and UnitClass("player") or "Unknown"
  local faction = UnitFactionGroup and UnitFactionGroup("player") or "Unknown"
  local specName = "Not selected"
  if GetSpecialization and GetSpecializationInfo then
    local spec = GetSpecialization()
    if spec then local _, n = GetSpecializationInfo(spec); if n then specName = n end end
  end
  local ilevel = 0
  if GetAverageItemLevel then
    local _, equipped = GetAverageItemLevel()
    ilevel = tonumber(equipped) or 0
  end
  local mapName = "Unknown"
  if C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo then
    local mapID = C_Map.GetBestMapForUnit("player")
    if mapID then local info = C_Map.GetMapInfo(mapID); if info and info.name then mapName = info.name end end
  end
  return {name=UnitName("player") or "Character", level=UnitLevel("player") or 0,
    class=className, spec=specName, faction=faction, ilevel=ilevel, zone=mapName}
end

function GHN:GetRecommendation()
  if self.GetSmartRecommendation then
    local title, why=self:GetSmartRecommendation()
    if title then return title, why end
  end
  if self.gearScan and self.gearScan.results and self.gearScan.results[1] then
    local best=self.gearScan.results[1]
    return "Potential bag upgrade: "..best.name,
      string.format("Already in bag %d, slot %d. %s: +%d item levels. Review stats and usability before equipping; this is not a BiS guarantee.",
        best.bag,best.bagSlot,best.slotName,best.delta)
  end
  local c = self:GetCharacterSummary()
  if c.level < 10 then
    return "Focus on your starting experience and available introductory quests.",
    "At this level, completing the nearby quest chain is a straightforward way to progress. This beta has no measured route rankings yet."
  end
  if c.level < 80 then
    return "Follow your current campaign and consider an available dungeon queue.",
    "Your level is "..c.level..". This is a general recommendation, NOT a verified fastest route; future guide data will compare actual XP routes."
  end
  return "Check achievable item upgrades and your current campaign.",
    "Your equipped average item level is "..string.format("%.1f",c.ilevel)..". Open Gear to review slots; open Gear to scan the in-game Encounter Journal for possible dungeon/raid upgrades."
end

function GHN:TakeMeThere(guide)
  if not guide or not guide.mapID then return false, "This mount does not have a verified route in this test build." end
  if InCombatLockdown and InCombatLockdown() then return false, "Map/waypoint actions are paused in combat." end
  if not (C_Map and C_Map.GetMapInfo) then return false, "World map API not available." end
  local info = C_Map.GetMapInfo(guide.mapID)
  if not info or info.name ~= guide.mapName then
    return false, "The zone map identifier did not match; no waypoint was placed."
  end
  local made = false
  if C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
    local ok = pcall(function()
      local point = UiMapPoint.CreateFromCoordinates(guide.mapID, guide.x, guide.y)
      C_Map.SetUserWaypoint(point)
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        C_SuperTrack.SetSuperTrackedUserWaypoint(true)
      end
    end)
    made = ok
    if not ok then self:Log("WAYPOINT", "Waypoint placement was unavailable") end
  end
  -- Do not open the Blizzard world map behind the Navigator interface.
  -- The separate OPEN MAP control opens the map with Navigator hidden.
  if made and self.StartMeasuredRoute then self:StartMeasuredRoute(guide) end
  return made, made and "Waypoint set. Choose OPEN MAP to view your destination." or
    "Waypoint API unavailable. Use OPEN MAP to view the destination manually."
end

local event = CreateFrame("Frame")
event:RegisterEvent("ADDON_LOADED")
event:RegisterEvent("PLAYER_LOGIN")
event:RegisterEvent("QUEST_LOG_UPDATE")
event:RegisterEvent("UPDATE_FACTION")
event:RegisterEvent("MAJOR_FACTION_RENOWN_LEVEL_CHANGED")
event:RegisterEvent("TOYS_UPDATED")
event:RegisterEvent("NEW_TOY_ADDED")

event:RegisterEvent("PLAYER_ENTERING_WORLD")
event:RegisterEvent("ZONE_CHANGED_NEW_AREA")
event:RegisterEvent("ZONE_CHANGED")
event:RegisterEvent("ZONE_CHANGED_INDOORS")
event:RegisterEvent("COMPANION_UPDATE")
event:RegisterEvent("BAG_UPDATE_DELAYED")
event:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
event:RegisterEvent("UNIT_MODEL_CHANGED")
event:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
event:RegisterEvent("PLAYER_LEVEL_UP")
event:RegisterEvent("UPDATE_EXPANSION_LEVEL")
event:RegisterEvent("GET_ITEM_INFO_RECEIVED")
event:RegisterEvent("ITEM_DATA_LOAD_RESULT")
event:RegisterEvent("ADDON_ACTION_BLOCKED")
event:RegisterEvent("ADDON_ACTION_FORBIDDEN")
-- Item data arrives in bursts of dozens of events. Collect them and refresh
-- the visible gear/character page once, instead of a full bag scan per item.
local itemRefreshPending=false
local function RefreshAfterItemData()
  itemRefreshPending=false
  if not GHN.db then return end
  GHN.gearTooltipCache={}
  GHN.gearScanDirty=true
  -- Item data arriving doesn't change how you look. Only reload the 3D model
  -- when gear or spec actually changed (flag set by the event below);
  -- reloading it on every item/bag event made the character blink.
  if not (GHN.frame and GHN.frame:IsShown()) then return end
  if GHN.db.tab == "Character" then
    GHN:Safe("CharacterChanged",function()GHN:RefreshCharacterStage();GHN:Refresh()end)
  elseif GHN.db.tab == "Gear" then
    GHN:Safe("GearChange",function()GHN:Refresh()end)
  end
end
local function QueueItemRefresh()
  if itemRefreshPending then return end
  itemRefreshPending=true
  if C_Timer and C_Timer.After then C_Timer.After(0.25,RefreshAfterItemData) else RefreshAfterItemData() end
end

event:SetScript("OnEvent", function(_, name, arg1, arg2)
  if name=="GET_ITEM_INFO_RECEIVED" or name=="ITEM_DATA_LOAD_RESULT" then
    -- Only a successful load may be requested again later; a failed item
    -- stays marked so it is not re-requested on every refresh.
    if GHN.gearRequestedItemIDs and type(arg1)=="number" and arg2~=false then
      GHN.gearRequestedItemIDs[arg1]=nil
    end
    if GHN.journalJob then
      GHN.gearTooltipCache={}
      GHN.gearScanDirty=true
      GHN:Safe("JournalItemCache",function() GHN:JournalItemDataLoaded(arg1,arg2) end)
    elseif GHN.db then
      QueueItemRefresh()
    end
    return
  end
  if name == "ADDON_LOADED" and arg1 == ADDON then
    InitializeSaved()
    GHN:Log("INFO", "Gear Hunter Navigator "..GHN.version.." initialized")
  elseif name == "PLAYER_LOGIN" then
    if not GHN.db then InitializeSaved() end
    GHN:Safe("IntelligenceProfile",function() GHN:Profile() end)
    GHN:Safe("Discovery icon filters",function() GHN:InitializeDiscoveryFilters() end)
    GHN:Safe("CreateUI",function() GHN:CreateUI() end)
    GHN:Safe("MinimapLauncher",function() GHN:CreateMinimapLauncher() end)
  elseif (name == "PLAYER_ENTERING_WORLD" or name == "ZONE_CHANGED_NEW_AREA" or name == "ZONE_CHANGED" or name == "ZONE_CHANGED_INDOORS") and GHN.db then
    GHN:Safe("RouteProgress",function() GHN:UpdateMeasuredRoute() end)
    if GHN.db.tab=="Map" and GHN.frame and GHN.frame:IsShown() then GHN:Safe("Zone Explorer",function()GHN:UpdateDiscoveryZone(true)end)end
    GHN:Safe("CollectionProgress",function() GHN:CheckCollectedGoal() end)
  elseif (name == "PLAYER_LEVEL_UP" or name == "UPDATE_EXPANSION_LEVEL") and GHN.db then
    -- A level change changes the five-level eligibility window; never show
    -- candidates evaluated under the previous window as if they were current.
    GHN.gearScanDirty=true
    GHN.gearSelected=nil
    GHN.gearSelectedData=nil
    if GHN.gearSource=="journal" then
      GHN:Safe("LevelChangedJournal",function() GHN:ScanJournalUpgrades() end)
    end
    if GHN.frame and GHN.frame:IsShown() then
      GHN:Safe("LevelChangedUI",function() GHN:Refresh() end)
    end
  elseif (name == "BAG_UPDATE_DELAYED" or name == "PLAYER_EQUIPMENT_CHANGED" or name == "PLAYER_SPECIALIZATION_CHANGED" or (name == "UNIT_MODEL_CHANGED" and arg1 == "player")) and GHN.db then
    -- A gear-set swap fires one event per slot; refresh the page once.
    GHN.gearScanDirty=true
    if name == "PLAYER_EQUIPMENT_CHANGED" or name == "PLAYER_SPECIALIZATION_CHANGED" then
      GHN.characterModelNeedsRefresh=true
    end
    QueueItemRefresh()
  elseif (name == "QUEST_LOG_UPDATE" or name == "UPDATE_FACTION" or name == "MAJOR_FACTION_RENOWN_LEVEL_CHANGED" or name == "TOYS_UPDATED" or name == "NEW_TOY_ADDED") and GHN.db then
    local current=GHN.db.tab
    if GHN.frame and GHN.frame:IsShown() and
       ((name=="QUEST_LOG_UPDATE" and current=="Quests") or
       ((name=="UPDATE_FACTION" or name=="MAJOR_FACTION_RENOWN_LEVEL_CHANGED") and current=="Reputation") or
       ((name=="TOYS_UPDATED" or name=="NEW_TOY_ADDED") and current=="Collections")) then
      GHN:Safe("Live journal refresh",function()GHN:RefreshProgressPage()end)
    end
  elseif name == "COMPANION_UPDATE" and GHN.db then
    -- Mount collection state changed; cached journal records must refresh.
    GHN.mountCache=nil
    GHN:Safe("CollectionUpdate",function() GHN:CheckCollectedGoal() end)
    if GHN.frame and GHN.frame:IsShown() then
      GHN:Safe("MountCollectionUI",function() GHN:Refresh();GHN:RefreshChooser() end)
    end
  elseif (name == "ADDON_ACTION_BLOCKED" or name == "ADDON_ACTION_FORBIDDEN") and GHN.db then
    local offender = tostring(arg1 or "unknown")
    if offender == ADDON or offender == "GearHunterNavigator" then
      GHN:Log("PROTECTED_UI", name .. ": " .. tostring(arg2 or "unknown function"))
    end
  end
end)

local elapsed=0
local zoneElapsed=0
event:SetScript("OnUpdate",function(_,dt)
  if GHN.db and GHN.db.tab=="Map" and GHN.frame and GHN.frame:IsShown() then
    zoneElapsed=zoneElapsed+dt
    if zoneElapsed>=2 then
      zoneElapsed=0
      GHN:Safe("Auto zone map",function() GHN:UpdateDiscoveryZone(false) end)
    end
  else
    zoneElapsed=0
  end
  if GHN.activeRoute then
    elapsed=elapsed+dt
    if elapsed>=5 then
      elapsed=0
      GHN:Safe("RouteTick",function() GHN:UpdateMeasuredRoute() end)
    end
  else elapsed=0 end
end)

-- Native, click-only launcher. Never controls the player's character.
-- Stored minimap position is cosmetic and does not alter intelligence history.
function GHN:CreateMinimapLauncher()
  if self.minimapButton or not (Minimap and CreateFrame) then return end
  local btn=CreateFrame("Button","GearHunterNavigatorMinimapButton",Minimap)
  btn:SetSize(33,33)
  btn:SetFrameStrata("MEDIUM")
  btn:SetFrameLevel((Minimap:GetFrameLevel() or 0)+8)
  btn:RegisterForClicks("LeftButtonUp","RightButtonUp")
  btn:RegisterForDrag("LeftButton")
  local border=btn:CreateTexture(nil,"BACKGROUND")
  border:SetAllPoints()
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  local icon=btn:CreateTexture(nil,"ARTWORK")
  icon:SetTexture("Interface\\AddOns\\GearHunterNavigator\\Art\\UIIcons\\shield.tga")
  icon:SetPoint("CENTER",btn,"CENTER",0,0)
  icon:SetSize(21,21)
  local function Reposition()
    if not GHN.db then return end
    local angle=math.rad(tonumber(GHN.db.minimapAngle) or 230)
    local radius=(Minimap:GetWidth() or 140)*.57
    btn:ClearAllPoints()
    btn:SetPoint("CENTER",Minimap,"CENTER",math.cos(angle)*radius,math.sin(angle)*radius)
  end
  local dragging=false
  local function UpdateAngle()
    if not (GHN.db and GetCursorPosition and Minimap:GetCenter()) then return end
    local x,y=GetCursorPosition()
    local mx,my=Minimap:GetCenter()
    local scale=Minimap:GetEffectiveScale() or 1
    if not (x and y and mx and my and scale>0) then return end
    local dx=x/scale-mx
    local dy=y/scale-my
    local a
    if math.atan2 then
      a=math.deg(math.atan2(dy,dx))
    elseif dx==0 then
      a=dy>=0 and 90 or -90
    else
      a=math.deg(math.atan(dy/dx))
      if dx<0 then a=a+180 end
    end
    GHN.db.minimapAngle=a
    Reposition()
  end
  btn:SetScript("OnDragStart",function()dragging=true;UpdateAngle()end)
  btn:SetScript("OnUpdate",function()if dragging then UpdateAngle()end end)
  btn:SetScript("OnDragStop",function()dragging=false;UpdateAngle()end)
  btn:SetScript("OnClick",function(_,button)
    if dragging then return end
    if IsShiftKeyDown and IsShiftKeyDown() and GHN.OpenAlertSettings then GHN:OpenAlertSettings()
    elseif button=="RightButton" and GHN.ToggleSmartTracker then GHN:ToggleSmartTracker()
    elseif SlashCmdList and SlashCmdList.GHNAV then SlashCmdList.GHNAV() end
  end)
  btn:SetScript("OnEnter",function(f)
    if not GameTooltip then return end
    GameTooltip:SetOwner(f,"ANCHOR_LEFT")
    GameTooltip:AddLine("Gear Hunter Navigator")
    GameTooltip:AddLine("Click: Open or close full-screen Navigator",1,1,1)
    GameTooltip:AddLine("Right-click: Show / hide Smart Tracker",.76,.84,.95)
    GameTooltip:AddLine("Shift-click: Alert and map settings",.76,.84,.95)
    if not GHN.inDrawer then GameTooltip:AddLine("Drag: Move around minimap",.76,.84,.95) end
    GameTooltip:Show()
  end)
  btn:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide()end end)
  self.minimapButton=btn
  Reposition()
end

SLASH_GHNAV1 = "/ghnav"
SLASH_GHNAV2 = "/gearnav"
SlashCmdList.GHNAV = function()
  local err
  if not GHN.frame then
    local ok, result = GHN:Safe("CreateUI", function() GHN:CreateUI() end)
    if not ok then err = result end
  end
  if GHN.frame then
    if GHN.frame:IsShown() then GHN.frame:Hide()
    else
      GHN.frame:Show()
      GHN:Safe("Open Navigator", function() GHN:Refresh() end)
    end
  else
    print("Gear Hunter Navigator: the window could not be built"..(err and (": "..tostring(err)) or ".").." Type /ghnav to try again.")
  end
end

-- Opens Navigator on a page, building the window first if needed.
function GHN:OpenNavigator(tab)
  if not self.frame then
    local ok, err = self:Safe("CreateUI", function() self:CreateUI() end)
    if not ok then
      print("Gear Hunter Navigator: the window could not be built: "..tostring(err))
      return false
    end
  end
  if not self.frame then return false end
  self.frame:Show()
  if tab and self.Select then self:Safe("Open "..tostring(tab), function() self:Select(tab) end) end
  return true
end

function GearHunterNavigator_OnAddonCompartmentClick()
  SlashCmdList.GHNAV()
end


-- Blizzard ships unfinished "[PH]"/"(PH)" placeholder mounts in the journal.
-- They can't be obtained, so Navigator must never suggest or plan them.
function GHN:IsPlaceholderMount(name,hideOnChar)
  if hideOnChar==true then return true end
  if type(name)~="string" then return false end
  local n=name:gsub("^%s+","")
  return n:find("^%[PH%]")~=nil or n:find("^%(PH%)")~=nil or n:find("^PH ")~=nil
    or n:find("^%[DND%]")~=nil or n:find("^%(DND%)")~=nil or n:find("^Test Mount")~=nil
end

-- ------------------------------------------------------ new version notice --
-- Addons can't go online, so copies of Navigator compare version numbers with
-- each other in your guild and group. Only a version number is ever sent, and
-- the download address always comes from this file, never from a message.
do
  local PREFIX, SITE = "GHNAV", "gearhunter.net"
  local lastSent, answer, told, wasGrouped = {}, {}, nil, {}
  local function plain(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return v
  end
  local function parse(text)
    if type(text) ~= "string" then return nil end
    local a, b, c = text:match("^(%d%d?)%.(%d%d?%d?)%.(%d%d?%d?)$")
    if not a then return nil end
    return tonumber(a) * 1000000 + tonumber(b) * 1000 + tonumber(c)
  end
  local mine = parse(GHN.version) or 0
  local function notify(version, always)
    if told == version and not always then return end
    if GHN.AlertOption and not GHN:AlertOption("updateNotice") and not always then return end
    told = version
    if DEFAULT_CHAT_FRAME then
      DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r |cff55ff77Version " .. version .. " is out|r (you have " .. GHN.version .. "). Get it free at |cff66bbff" .. SITE .. "|r")
    end
  end
  -- The newest version heard of, kept for two weeks so you're reminded at login.
  local function newest()
    local seen = GHN.db and GHN.db.newestVersion
    if type(seen) ~= "table" then return nil end
    local n = parse(seen.version)
    if not n or n <= mine or (time and time() - (tonumber(seen.at) or 0) > 14 * 86400) then
      GHN.db.newestVersion = nil
      return nil
    end
    return seen.version, n
  end
  local function send(channel)
    local now = GetTime and GetTime() or 0
    if lastSent[channel] and now - lastSent[channel] < 60 then return end
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    if C_ChatInfo.InChatMessagingLockdown then
      local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
      if ok and locked then return end
    end
    lastSent[channel] = now
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, "V " .. GHN.version, channel)
  end
  local function groupChannel()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
  end
  local ALLOWED = {GUILD = true, PARTY = true, RAID = true, INSTANCE_CHAT = true}
  local function heard(text, channel)
    text, channel = plain(text), plain(channel)
    if type(text) ~= "string" or not ALLOWED[channel or ""] then return end
    local version = text:match("^V (%S+)$")
    local n = parse(version)
    if not n then return end
    if n >= mine then answer[channel] = nil end -- somebody already said it
    if n > mine then
      local _, known = newest()
      if GHN.db and (not known or n >= known) then GHN.db.newestVersion = {version = version, at = time and time() or 0} end
      if not known or n >= known then notify(version) end
    elseif n < mine and not answer[channel] then
      -- Someone is behind: one copy answers, after a short random wait.
      local ticket = {}
      answer[channel] = ticket
      C_Timer.After(2 + math.random() * 6, function()
        if answer[channel] == ticket then answer[channel] = nil; send(channel) end
      end)
    end
  end
  local f = CreateFrame("Frame")
  for _, e in ipairs({"PLAYER_LOGIN", "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE"}) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, e, prefix, text, channel)
    if e == "CHAT_MSG_ADDON" then
      if plain(prefix) == PREFIX then pcall(heard, text, channel) end
    elseif e == "PLAYER_LOGIN" then
      if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
      C_Timer.After(12, function()
        if IsInGuild and IsInGuild() then send("GUILD") end
        local g = groupChannel()
        if g then wasGrouped[g] = true; send(g) end
        local v = newest()
        if v then notify(v) end
      end)
    else
      local g = groupChannel()
      if g and not wasGrouped[g] then C_Timer.After(3, function() if groupChannel() == g then send(g) end end) end
      wasGrouped = g and {[g] = true} or {}
    end
  end)
  SLASH_GHVERSION1 = "/ghversion"
  SlashCmdList.GHVERSION = function()
    local v = newest()
    if v then notify(v, true)
    elseif DEFAULT_CHAT_FRAME then
      DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r You have version " .. GHN.version .. ". I haven't heard of a newer one from your guild or group. You can check at |cff66bbff" .. SITE .. "|r")
    end
  end
end
