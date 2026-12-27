local ADDON, GHN = ...
-- Map pins that work from anywhere in the world: a Blizzard user waypoint
-- (the yellow pin and on-screen arrow) plus the world map opened at the spot.
-- Used by Quests ("I'm stuck"), Mounts and Help Me.

local function call(fn,...)
  if type(fn)~="function" then return nil end
  local r={pcall(fn,...)}
  if not r[1] then return nil end
  return select(2,unpack(r))
end

local function mapName(id)
  local info=C_Map and call(C_Map.GetMapInfo,id)
  return type(info)=="table" and info.name or ("Map "..tostring(id))
end

-- Some maps (cities, caves, dungeons) refuse user waypoints. Walk up to a
-- parent map that accepts one and convert the coordinates onto it.
local function placeableTarget(mapID,x,y)
  if not (C_Map and C_Map.GetMapInfo) then return mapID,x,y end
  local id,px,py=mapID,x,y
  for _=1,8 do
    local can=true
    if C_Map.CanSetUserWaypointOnMap then can=call(C_Map.CanSetUserWaypointOnMap,id)~=false end
    if can then return id,px,py end
    local info=call(C_Map.GetMapInfo,id)
    local parent=type(info)=="table" and info.parentMapID
    if type(parent)~="number" or parent<=0 then break end
    local cont,world
    if C_Map.GetWorldPosFromMapPos and CreateVector2D then
      cont,world=call(C_Map.GetWorldPosFromMapPos,id,CreateVector2D(px,py))
    end
    if cont and world and C_Map.GetMapPosFromWorldPos then
      local _,pos=call(C_Map.GetMapPosFromWorldPos,cont,world,parent)
      if pos and pos.GetXY then px,py=pos:GetXY() end
    end
    id=parent
  end
  return mapID,x,y
end

-- x and y are 0..1 map fractions. Returns ok, message.
function GHN:PlaceMapPin(mapID,x,y,label,openMap)
  if type(mapID)~="number" or type(x)~="number" or type(y)~="number" then
    return false,"No map location is known for this yet."
  end
  if InCombatLockdown and InCombatLockdown() then return false,"Map pins are paused in combat. Try again after the fight." end
  if not (C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then
    return false,"This WoW client does not allow map pins."
  end
  local pid,px,py=placeableTarget(mapID,x,y)
  local ok=pcall(function()
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(pid,px,py))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
  end)
  if not ok then return false,"WoW refused a pin on "..mapName(mapID).."." end
  if openMap~=false then
    if self.frame and self.frame:IsShown() then self.frame:Hide() end
    if type(OpenWorldMap)=="function" then pcall(OpenWorldMap,pid) end
  end
  return true,string.format("Map pin set%s: %s (%.1f, %.1f). Follow the arrow on your screen.",
    label and (" for "..label) or "",mapName(mapID),x*100,y*100)
end

-- Where to go for a quest right now: Blizzard's own routing waypoint first
-- (it handles portals and other continents), then the quest's area on its map.
function GHN:LocateQuest(questID)
  if type(questID)~="number" or not C_QuestLog then return nil end
  local mapID=call(GetQuestUiMapID,questID)
  if (type(mapID)~="number" or mapID<=0) and C_TaskQuest then mapID=call(C_TaskQuest.GetQuestZoneID,questID) end
  if type(mapID)~="number" or mapID<=0 then mapID=nil end
  -- Cross-zone routing point (portal, zeppelin, boat...).
  if C_QuestLog.GetNextWaypoint then
    local wMap,wx,wy=call(C_QuestLog.GetNextWaypoint,questID)
    if type(wMap)=="number" and type(wx)=="number" and type(wy)=="number" and wx>0 and wy>0 then
      local text=C_QuestLog.GetNextWaypointText and call(C_QuestLog.GetNextWaypointText,questID)
      return {mapID=wMap,x=wx,y=wy,kind="route",text=text}
    end
  end
  if mapID then
    if C_QuestLog.GetQuestsOnMap then
      for _,q in ipairs(call(C_QuestLog.GetQuestsOnMap,mapID) or {}) do
        if q.questID==questID and type(q.x)=="number" and type(q.y)=="number" then
          return {mapID=mapID,x=q.x,y=q.y,kind="objective"}
        end
      end
    end
    if C_TaskQuest and C_TaskQuest.GetQuestLocation then
      local tx,ty=call(C_TaskQuest.GetQuestLocation,questID,mapID)
      if type(tx)=="number" and type(ty)=="number" and tx>0 then
        return {mapID=mapID,x=tx,y=ty,kind="objective"}
      end
    end
    if C_QuestLog.GetNextWaypointForMap then
      local wx,wy=call(C_QuestLog.GetNextWaypointForMap,questID,mapID)
      if type(wx)=="number" and type(wy)=="number" and wx>0 then
        return {mapID=mapID,x=wx,y=wy,kind="route"}
      end
    end
  end
  return mapID and {mapID=mapID,kind="zone"} or nil
end

-- Where a quest starts (giver or object), from Data/QuestStarts.lua.
function GHN:PinQuestStart(questID,label)
  local st=type(self.QuestStarts)=="table" and self.QuestStarts[questID]
  if not st then return false,"No start location on file for this quest." end
  local ok,msg=self:PlaceMapPin(st[1],st[2]/100,st[3]/100,(label or st[4]).." (start)",true)
  return ok,msg
end
-- Prey quests that count a boss kill, but nothing stands at WoW's marker until
-- you pick up a hunt. Send people to the hunt giver first: {map, x, y, who, how}.
local HUNTS={
  [96004]={2393,.566,.656,"Astalor Bloodsworn",
    "At the table in his room, take the Nightmare hunt for Batani, Kadani, Janoa or Kursak. In the zone it shows, do rares, chests and world quests until the red crystal glows, then click the crystal on your map to fight."},
}
local function activeHunt()
  local id=C_QuestLog and type(C_QuestLog.GetActivePreyQuest)=="function" and call(C_QuestLog.GetActivePreyQuest)
  return type(id)=="number" and id>0 and id or nil
end
function GHN:HuntStart(quest)
  local h=quest and not quest.complete and not quest.notStarted and HUNTS[quest.id]
  if h and not activeHunt() then return h end
end
function GHN:PinQuest(quest)
  if not quest or not quest.id then return false,"Select one of your active quests first." end
  if quest.notStarted then return self:PinQuestStart(quest.id,quest.name) end
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID,quest.id) end
  local hunt=self:HuntStart(quest)
  if hunt then
    local ok,msg=self:PlaceMapPin(hunt[1],hunt[2],hunt[3],hunt[4],true)
    if ok then
      msg="Pinned "..hunt[4].." in "..mapName(hunt[1])..". "..hunt[5]
      if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Gear Hunter:|r "..msg) end
    end
    return ok,msg
  end
  -- With a hunt running, the hunt's own marker is the useful one.
  local where=HUNTS[quest.id] and not quest.complete and activeHunt() and self:LocateQuest(activeHunt())
  if not (where and where.x) then where=self:LocateQuest(quest.id) end
  if where and where.x then
    local label=quest.complete and (quest.name.." (turn in)") or quest.name
    local ok,msg=self:PlaceMapPin(where.mapID,where.x,where.y,label,true)
    if ok and where.kind=="route" and where.text and where.text~="" then msg=msg.." Next: "..where.text end
    return ok,msg
  end
  if where and where.mapID then
    if self.frame and self.frame:IsShown() then self.frame:Hide() end
    if type(OpenWorldMap)=="function" then pcall(OpenWorldMap,where.mapID) end
    return true,"WoW has no exact spot for this quest; the quest is tracked and the map is open on "..mapName(where.mapID).."."
  end
  -- WoW gave nothing: the quest giver is usually also where it's turned in.
  if type(self.QuestStarts)=="table" and self.QuestStarts[quest.id] then
    local ok,msg=self:PinQuestStart(quest.id,quest.name)
    if ok then return ok,(msg or "").." (WoW had no spot; pinned the quest giver.)" end
  end
  return false,"WoW has no map location for this quest. It's tracked now; check the quest text in your log."
end

-- ---------------------------------------------------------------- mounts --
-- Curated guides carry exact coordinates. Otherwise read the Mount Journal
-- source text ("Drop: X / Zone: Y", "Vendor: X / Location: Y") and pin the
-- dungeon/raid entrance, the named zone, or the vendor's zone.
local function clean(s)
  if type(s)~="string" then return "" end
  s=s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t",""):gsub("|n","\n")
  return s
end
local function sourceFields(src)
  local f={}
  for line in (clean(src).."\n"):gmatch("(.-)\n") do
    local k,v=line:match("^%s*([^:]+):%s*(.-)%s*$")
    if k and v and v~="" then f[k:lower()]=v end
  end
  return f
end

local zoneIndex
local function findZone(name)
  if type(name)~="string" or name=="" or not (C_Map and C_Map.GetMapChildrenInfo) then return nil end
  local want=name:lower():gsub("[^%w]","")
  if not zoneIndex then
    zoneIndex={}
    local root=946 -- Cosmic
    local kids=call(C_Map.GetMapChildrenInfo,root,nil,true) or {}
    for _,m in ipairs(kids) do
      local key=(m.name or ""):lower():gsub("[^%w]","")
      -- Prefer zones over sub-areas when names collide.
      if key~="" and (not zoneIndex[key] or (Enum and Enum.UIMapType and m.mapType==Enum.UIMapType.Zone)) then
        zoneIndex[key]=m.mapID
      end
    end
  end
  return zoneIndex[want]
end

local instanceIndex
local function findInstance(name)
  if type(name)~="string" or not (EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex) then return nil end
  -- "Freehold (Mythic)" is still Freehold.
  local want=name:gsub("%s*%b()",""):lower():gsub("[^%w]","")
  if not instanceIndex then
    instanceIndex={}
    if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn,"Blizzard_EncounterJournal") end
    local old=EJ_GetCurrentTier and EJ_GetCurrentTier()
    for tier=1,(EJ_GetNumTiers() or 0) do
      pcall(EJ_SelectTier,tier)
      for _,raid in ipairs({false,true}) do
        for i=1,200 do
          local id,iname,_,_,_,_,_,areaMap=EJ_GetInstanceByIndex(i,raid)
          if not id then break end
          instanceIndex[(iname or ""):lower():gsub("[^%w]","")]={instanceID=id,instanceName=iname,dungeonAreaMapID=areaMap}
        end
      end
    end
    if old then pcall(EJ_SelectTier,old) end
  end
  return instanceIndex[want]
end

function GHN:LocateMount(mount,guide)
  if guide and guide.mapID and guide.x and guide.y then
    return {mapID=guide.mapID,x=guide.x,y=guide.y,label=guide.mapName}
  end
  if not mount then return nil end
  local f=sourceFields(mount.source)
  local zone=f.zone or f.location
  local where=f.drop or f.boss or f.dungeon or f.raid
  -- Dungeon or raid drops: pin the entrance.
  for _,candidate in ipairs({f.zone,f.location,f.dungeon,f.raid}) do
    local inst=findInstance(candidate)
    -- The middle of a dungeon's own map is not its door.
    if inst and candidate==zone then zone=nil end
    if inst and self.FindGearEntrance then
      local e=self:FindGearEntrance(inst)
      if e then return {mapID=e.mapID,x=e.x,y=e.y,label=(e.name or inst.instanceName).." entrance"} end
    end
  end
  local zoneID=findZone(zone)
  -- Rare drops: use the rare's known spawn point from the bundled rare data.
  if zoneID and where and self.GetZoneDiscoveries then
    local want=where:lower():gsub("[^%w]","")
    for _,r in ipairs(self:GetZoneDiscoveries(zoneID)) do
      if r.category=="Rare" and type(r.name)=="string" and r.name:lower():gsub("[^%w]","")==want then
        return {mapID=zoneID,x=r.x/100,y=r.y/100,label=r.name}
      end
    end
  end
  if zoneID then return {mapID=zoneID,x=.5,y=.5,label=zone,approx=true,what=where} end
  return nil
end

function GHN:PinMount(mount,guide)
  if not mount then return false,"Choose a mount first." end
  local where=self:LocateMount(mount,guide)
  if not where then
    return false,"The Mount Journal doesn't name a place for "..mount.name..". Source: "..clean(mount.source or "unknown"):gsub("\n"," | ")
  end
  local ok,msg=self:PlaceMapPin(where.mapID,where.x,where.y,mount.name,true)
  if ok and where.approx then
    msg="Pinned "..(where.label or "the zone").." for "..mount.name..". The journal names the zone, not an exact spot"..
      (where.what and (": look for "..where.what) or "").."."
  end
  return ok,msg
end

-- /ghquest <name>: pin where a quest starts.
SLASH_GHQUEST1="/ghquest"
SlashCmdList.GHQUEST=function(msg)
  local say=function(t) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r "..t) end end
  msg=type(msg)=="string" and msg:match("^%s*(.-)%s*$") or ""
  if #msg<3 then say("Type /ghquest and part of a quest name, like /ghquest frontier.");return end
  local q=msg:lower()
  local hits={}
  for qid,st in pairs(GHN.QuestStarts or {}) do
    if st[4]:lower():find(q,1,true) and not (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and call(C_QuestLog.IsQuestFlaggedCompleted,qid)==true) then hits[#hits+1]={qid,st} end
  end
  if #hits==0 then say("No quest found named like \""..msg.."\".");return end
  table.sort(hits,function(a,b)
    local ea,eb=a[2][4]:lower()==q,b[2][4]:lower()==q
    if ea~=eb then return ea end
    return a[2][4]<b[2][4]
  end)
  local _,text=GHN:PinQuestStart(hits[1][1],hits[1][2][4])
  say(text or ("Pinned "..hits[1][2][4]))
  if #hits>1 then say((#hits-1).." more quests match; be more specific to pick another.") end
end
