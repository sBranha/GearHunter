local ADDON, GHN = ...
-- Character-owned information, read from Blizzard's in-game journal APIs.
-- No remote lookups, guesses, mount-guide fallbacks, or background game actions.
local function lower(v) return tostring(v or ""):lower() end
local function matches(name, filter)
 return filter == nil or filter == "" or lower(name):find(lower(filter), 1, true) ~= nil
end
local function read(fn, ...)
 if type(fn) ~= "function" then return nil end
 local ok, a,b,c,d,e,f,g,h,i,j,k,l,m,n,o = pcall(fn, ...)
 if ok then return a,b,c,d,e,f,g,h,i,j,k,l,m,n,o end
 return nil
end
-- Quests picked up this session go to the top of the list, newest first, so
-- the one you just grabbed is never buried on page 4.
local acceptedAt=setmetatable({},{__index=function(_,id)
  local saved=GHN.db and GHN.db.questAcceptedAt
  return saved and saved[id]
end})
do
  local qf=CreateFrame("Frame")
  qf:RegisterEvent("QUEST_ACCEPTED")
  qf:SetScript("OnEvent",function(_,_,a,b)
    local id=type(b)=="number" and b or a
    if type(id)=="number" then
      local t=time()
      rawset(acceptedAt,id,t)
      if GHN.db then GHN.db.questAcceptedAt=GHN.db.questAcceptedAt or {};GHN.db.questAcceptedAt[id]=t end
      local v=GHN.progressPages and GHN.progressPages["Quests"]
      if v then v.selected=nil;v.page=1 end
    end
  end)
end
function GHN:ReadActiveQuests(search)
 local results={}
 local log=C_QuestLog
 if not (log and log.GetNumQuestLogEntries and log.GetInfo) then
   return results,"Quest Journal API unavailable on this client."
 end
 local n=read(log.GetNumQuestLogEntries) or 0
 for index=1,math.min(n,1000) do
   local info=read(log.GetInfo,index)
   if type(info)=="table" and not info.isHeader and info.questID and info.title and not info.isHidden then
     if matches(info.title,search) then
       local objectives=read(log.GetQuestObjectives,info.questID)
       local complete=read(log.IsComplete,info.questID)==true
       local todo=0
       if type(objectives)=="table" then
         for _,obj in ipairs(objectives) do if not obj.finished then todo=todo+1 end end
       end
       results[#results+1]={id=info.questID,name=info.title,level=info.level or 0,
          complete=complete,objectives=type(objectives)=="table" and objectives or {},remaining=todo,
          campaign=info.campaignID~=nil and info.campaignID~=0,zone=info.header or "",
          acceptedAt=(acceptedAt[info.questID] and time()-acceptedAt[info.questID]<86400) and acceptedAt[info.questID] or nil}
     end
   end
 end
 table.sort(results,function(a,b)
   if a.notStarted~=b.notStarted then return not a.notStarted end
   if (a.acceptedAt or b.acceptedAt) and a.acceptedAt~=b.acceptedAt then return (a.acceptedAt or -1)>(b.acceptedAt or -1) end
   if a.complete~=b.complete then return a.complete end
   if a.campaign~=b.campaign then return a.campaign end
   local level=UnitLevel and UnitLevel("player") or 1
   local da=math.abs((a.level or level)-level);local db=math.abs((b.level or level)-level)
   if da~=db then return da<db end
   return a.name<b.name
 end)
 -- Searching also finds quests you haven't picked up yet (from the quest
 -- start list), so I'M STUCK can pin where they start.
 if type(search)=="string" and #search>=3 and type(GHN.QuestStarts)=="table" then
   local have,extra={},{}
   for _,r in ipairs(results) do have[r.id]=true end
   local done=C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
   for qid,st in pairs(GHN.QuestStarts) do
     if not have[qid] and matches(st[4],search) and not (done and read(done,qid)==true) then
       extra[#extra+1]={id=qid,name=st[4],level=0,complete=false,objectives={},remaining=0,
         notStarted=true,startMap=st[1],startX=st[2],startY=st[3]}
       if #extra>=60 then break end
     end
   end
   table.sort(extra,function(a,b) return a.name<b.name end)
   for _,r in ipairs(extra) do results[#results+1]=r end
 end
 return results,nil
end
function GHN:ReadReputations(search)
 local list={}
 local api=C_Reputation
 if not (api and api.GetNumFactions and api.GetFactionDataByIndex) then
   return list,"Reputation API unavailable on this client."
 end
 local n=read(api.GetNumFactions) or 0
 local hidden=0
 for idx=1,math.min(n,1500) do
   local data=read(api.GetFactionDataByIndex,idx)
   if type(data)=="table" and data.isHeader and data.isCollapsed then hidden=hidden+1 end
   if type(data)=="table" and data.name and (not data.isHeader or data.isHeaderWithRep) and matches(data.name,search) then
     local value=tonumber(data.currentStanding) or 0
     local low=tonumber(data.currentReactionThreshold) or 0
     local high=tonumber(data.nextReactionThreshold) or low
     local label=(_G and _G["FACTION_STANDING_LABEL"..tostring(data.reaction or 4)]) or
          ({"Hated","Hostile","Unfriendly","Neutral","Friendly","Honored","Revered","Exalted"})[data.reaction or 4] or "Standing"
     local renown=nil
     if data.factionID and C_MajorFactions and C_MajorFactions.GetMajorFactionData then
       local major=read(C_MajorFactions.GetMajorFactionData,data.factionID)
       if type(major)=="table" and type(major.renownLevel)=="number" then
         renown=major.renownLevel
         label="Renown "..renown
         value=tonumber(major.renownReputationEarned) or 0
         low=0;high=tonumber(major.renownLevelThreshold) or 0
       end
     end
     list[#list+1]={id=data.factionID,name=data.name,label=label,current=value,
       low=low,high=high,description=data.description or "",accountWide=data.isAccountWide,
       watched=data.isWatched,renown=renown}
   end
 end
 table.sort(list,function(a,b) return a.name<b.name end)
 return list, hidden>0 and (hidden.." collapsed reputation group(s) may hide additional factions. Choose EXPAND GROUPS to show them.") or nil
end
function GHN:ExpandReputationGroups()
 local api=C_Reputation
 if not (api and api.GetNumFactions and api.GetFactionDataByIndex and api.ExpandFactionHeader) then
    return false,"Faction group expansion is not supported by this client."
 end
 local expanded=0
 -- Expand from the bottom so earlier list indices stay stable.
 local n=math.min(read(api.GetNumFactions) or 0,1500)
 for idx=n,1,-1 do
    local faction=read(api.GetFactionDataByIndex,idx)
    if type(faction)=="table" and faction.isHeader and faction.isCollapsed then
      local ok=pcall(api.ExpandFactionHeader,idx)
      if ok then expanded=expanded+1 end
    end
 end
 return true,"Expanded "..expanded.." reputation group(s) in the Blizzard list."
end
function GHN:ReadCollectionItems(collectionType,onlyCollected,search)
 local items={}
 local total=0;local learned=0
 if collectionType=="Toys" then
   local api=C_ToyBox
   if not (api and api.GetNumFilteredToys and api.GetToyFromIndex and api.GetToyInfo) then
     return items,0,0,"Toy Box API unavailable."
   end
   local n=read(api.GetNumFilteredToys) or 0
   for idx=1,math.min(n,5000) do
     local id=read(api.GetToyFromIndex,idx)
     if type(id)=="number" and id>0 then
       local _,name,icon=read(api.GetToyInfo,id)
       local hasToy=read(PlayerHasToy,id)==true
       if hasToy then learned=learned+1 end
       total=total+1
       if name and matches(name,search) and (not onlyCollected or hasToy) then
         items[#items+1]={id=id,name=name,icon=icon,collected=hasToy,kind="Toy"}
       end
     end
   end
   table.sort(items,function(a,b) return a.name<b.name end)
   return items,learned,total,"Toy Box filters may hide items. Use SHOW ALL TOYS to reset."
 end
 local api=C_MountJournal
 if not (api and api.GetMountIDs and api.GetMountInfoByID) then
   return items,0,0,"Mount Journal API unavailable."
 end
 local ids=read(api.GetMountIDs)
 if type(ids)~="table" then return items,0,0,"Mount information is not loaded yet." end
 for _,id in ipairs(ids) do
   local name,_,icon,_,_,_,_,_,_,hideOnChar,collected=read(api.GetMountInfoByID,id)
   if name and not hideOnChar then
     total=total+1
     if collected then learned=learned+1 end
     if matches(name,search) and (not onlyCollected or collected) then
       items[#items+1]={id=id,name=name,icon=icon,collected=collected==true,kind="Mount"}
     end
   end
 end
 table.sort(items,function(a,b) return a.name<b.name end)
 return items,learned,total,nil
end
function GHN:QuestHelp(quest)
 if not quest then return "Select one of your active quests first." end
 if quest.notStarted then return "You haven't picked this quest up yet. I'M STUCK pins where it starts." end
 if quest.complete then
   return "All tracked objectives are complete. Follow the quest's return marker and speak to its quest giver to turn it in."
 end
 local hunt=GHN.HuntStart and GHN:HuntStart(quest)
 if hunt then return "Nothing is at the marker yet: you need a hunt first. "..hunt[5].." I'M STUCK pins "..hunt[4].."." end
 for _,objective in ipairs(quest.objectives or {}) do
   if not objective.finished then
     local action="Work on this objective"
     if objective.type=="monster" or objective.type=="kill" then action="Defeat the enemies named in this objective"
     elseif objective.type=="item" then action="Collect the required items"
     elseif objective.type=="object" or objective.type=="interact" then action="Interact with the objective in the world" end
     local progress=""
     if type(objective.numFulfilled)=="number" and type(objective.numRequired)=="number" and objective.numRequired>0 then
       progress=" ("..objective.numFulfilled.."/"..objective.numRequired.." completed)"
     end
     return action..": "..tostring(objective.text or "Quest objective")..progress..". Track the quest and follow Blizzard's map marker. If no quest marker is available, check the in-game Quest Log's description."
   end
 end
 return "This quest has no incomplete objectives exposed by WoW right now. Open your Quest Log for the quest description or turn-in details."
end
function GHN:TrackActiveQuest(id)
 if not id then return false,"Choose an active quest first." end
 if C_SuperTrack and type(C_SuperTrack.SetSuperTrackedQuestID)=="function" then
   local ok=pcall(C_SuperTrack.SetSuperTrackedQuestID,id)
   -- Also add it to the objective tracker, matching the button's "Track" label.
   if ok and C_QuestLog and type(C_QuestLog.AddQuestWatch)=="function" then pcall(C_QuestLog.AddQuestWatch,id) end
   if ok then return true,"Tracking the selected quest. Follow Blizzard's quest marker." end
 end
 return false,"Quest tracking is unavailable on this client. Open the WoW Quest Log."
end

-- ------------------------------------------------------------ Dungeons & Raids --
-- Current-expansion dungeons and raids from the Encounter Journal (all
-- expansions when searching), with this character's lockouts for the week.
local function norm(s) return type(s)=="string" and s:lower():gsub("[^%w]","") or "" end
local function plain(v)
 if v==nil or (issecretvalue and issecretvalue(v)) then return nil end
 return v
end
function GHN:JournalBusy()
 local engine=self.GearEngine
 return (engine and engine.scanRunning) or (self.journalJob and self.journalJob.busy) or false
end
local function readLockouts()
 local saves={}
 local n=read(GetNumSavedInstances) or 0
 for i=1,math.min(n,200) do
   local name,_,reset,_,locked,_,_,isRaid,_,diffName,numEnc,progress=read(GetSavedInstanceInfo,i)
   name=plain(name)
   if type(name)=="string" and locked then
     local key=norm(name)
     saves[key]=saves[key] or {}
     local killed={}
     for j=1,math.min(tonumber(numEnc) or 0,40) do
       local boss,_,dead=read(GetSavedInstanceEncounterInfo,i,j)
       if plain(boss) and dead then killed[#killed+1]=boss end
     end
     table.insert(saves[key],{difficulty=plain(diffName) or "?",progress=tonumber(progress) or 0,
       total=tonumber(numEnc) or 0,reset=tonumber(reset) or 0,killed=killed})
   end
 end
 return saves
end
function GHN:ReadInstances(search)
 if not (EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex) then
   if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn,"Blizzard_EncounterJournal") end
 end
 if not (EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex) then
   return {},"The Adventure Guide is not available on this client."
 end
 local allTiers=search~=nil and search~=""
 local cacheKey=allTiers and "all" or "current"
 self.instanceCache=self.instanceCache or {}
 local list=self.instanceCache[cacheKey]
 if not list then
   if self:JournalBusy() then return {},"A journal scan is running. This list fills in when it finishes." end
   list={}
   local old=read(EJ_GetCurrentTier)
   local last=read(EJ_GetNumTiers) or 0
   local first=allTiers and 1 or last
   for tier=last,first,-1 do
     do
       read(EJ_SelectTier,tier)
       local tierName=read(EJ_GetTierInfo,tier)
       for _,isRaid in ipairs({true,false}) do
         for i=1,120 do
           local id,name,desc,_,button,_,_,areaMap=read(EJ_GetInstanceByIndex,i,isRaid)
           if not id then break end
           list[#list+1]={id=id,name=name or ("Instance "..id),raid=isRaid,description=desc or "",
             icon=button,dungeonAreaMapID=areaMap,tier=tier,tierName=tierName or ""}
         end
       end
     end
   end
   if old then read(EJ_SelectTier,old) end
   self.instanceCache[cacheKey]=list
 end
 local saves=readLockouts()
 local results={}
 for _,inst in ipairs(list) do
   if matches(inst.name,search) or matches(inst.tierName,search) then
     inst.saves=saves[norm(inst.name)]
     results[#results+1]=inst
   end
 end
 return results,nil
end
function GHN:InstanceBosses(inst)
 if not inst or self:JournalBusy() then return nil end
 if inst.bosses then return inst.bosses end
 local old=read(EJ_GetCurrentTier)
 if inst.tier then read(EJ_SelectTier,inst.tier) end
 read(EJ_SelectInstance,inst.id)
 local bosses={}
 for i=1,30 do
   local name=read(EJ_GetEncounterInfoByIndex,i,inst.id)
   if not name then break end
   bosses[#bosses+1]=name
 end
 if old then read(EJ_SelectTier,old) end
 inst.bosses=bosses
 return bosses
end
function GHN:PinInstanceEntrance(inst)
 if not inst then return false,"Choose a dungeon or raid first." end
 local e=self.FindGearEntrance and self:FindGearEntrance({instanceID=inst.id,dungeonAreaMapID=inst.dungeonAreaMapID,instanceName=inst.name})
 if not e then return false,"WoW has no entrance location for "..inst.name..". Open it in the Adventure Guide instead." end
 return self:PlaceMapPin(e.mapID,e.x,e.y,inst.name.." entrance",true)
end
function GHN:OpenInstanceInJournal(inst)
 if not inst then return false,"Choose a dungeon or raid first." end
 if InCombatLockdown and InCombatLockdown() then return false,"Open the Adventure Guide after combat." end
 if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn,"Blizzard_EncounterJournal") end
 if self.frame and self.frame:IsShown() then self.frame:Hide() end
 if EncounterJournal_OpenJournal then pcall(EncounterJournal_OpenJournal,nil,inst.id)
 elseif ToggleEncounterJournal then pcall(ToggleEncounterJournal) end
 return true,"Opened "..inst.name.." in the Adventure Guide."
end
