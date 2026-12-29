local _,GHN=...
-- Uses the WoW client achievement APIs; no external network or manual imports.
local function text(parent,content,x,y,w,h,size)
  local f=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
  f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);f:SetSize(w,h)
  f:SetJustifyH("LEFT");f:SetJustifyV("TOP")
  if size then f:SetFont("Fonts\\FRIZQT__.TTF",size) end
  f:SetText(content or "");return f
end
local function button(parent,label,x,y,w,h,click)
  local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
  b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);b:SetSize(w,h);b:SetText(label)
  b:SetScript("OnClick",click);return b
end
local function clip(s,max) return GHN:ClipText(s,max) end
-- Retail 10.1.5+ tracks achievements through C_ContentTracking. The older
-- global functions are kept only as a fallback for clients that still have them.
local function contentTrackingType()
  return C_ContentTracking and Enum and Enum.ContentTrackingType and Enum.ContentTrackingType.Achievement
end
local function tracked(id)
  local kind=contentTrackingType()
  if kind and type(C_ContentTracking.IsTracking)=="function" then
    local ok,value=pcall(C_ContentTracking.IsTracking,kind,id)
    if ok then return value==true end
  end
  if type(IsTrackedAchievement)=="function" then
    local ok,value=pcall(IsTrackedAchievement,id)
    if ok then return value==true end
  end
  if type(GetTrackedAchievements)=="function" then
    local ok,ids=pcall(GetTrackedAchievements)
    if ok and type(ids)=="table" then for _,v in pairs(ids) do if v==id then return true end end end
  end
  return false
end
-- Returns true on success, plus whether the achievement is now tracked.
local function setTracked(id,want)
  local kind=contentTrackingType()
  if kind and type(C_ContentTracking.StartTracking)=="function" and type(C_ContentTracking.StopTracking)=="function" then
    local ok,err
    if want then
      ok,err=pcall(C_ContentTracking.StartTracking,kind,id)
    else
      local stopType=Enum.ContentTrackingStopType and Enum.ContentTrackingStopType.Manual
      ok,err=pcall(C_ContentTracking.StopTracking,kind,id,stopType)
    end
    return ok,err
  end
  local action=want and AddTrackedAchievement or RemoveTrackedAchievement
  if type(action)=="function" then return pcall(action,id) end
  return false,"unavailable"
end
local function completedSafely(id,reported)
  if reported==true then return true end
  if type(IsAchievementComplete)=="function" then
    local ok,result=pcall(IsAchievementComplete,id)
    if ok then return result==true end
  end
  return false
end
-- Reading every achievement at once froze the game for many seconds, so this
-- returns a job that reads a few milliseconds' worth per frame.
local function newScan()
  if type(GetCategoryList)~="function" or type(GetCategoryNumAchievements)~="function" then return nil end
  local ok,categories=pcall(GetCategoryList)
  if not ok or type(categories)~="table" then return nil end
  -- Child category names repeat under different parents (for example
  -- "Eastern Kingdoms" under both Quests and Exploration), so label each
  -- category as "Parent > Child".
  local titles,parents={},{}
  if type(GetCategoryInfo)=="function" then
    for _,category in ipairs(categories) do
      local okName,categoryName,parentID=pcall(GetCategoryInfo,category)
      if okName and type(categoryName)=="string" then titles[category]=categoryName;parents[category]=parentID end
    end
  end
  return {categories=categories,titles=titles,parents=parents,entries={},seen={},cat=0,index=0,count=0}
end
-- The list is saved, so it shows at once after a reload or a new login. It's
-- only read again for a new game version, a character it hasn't seen, or when
-- the number you've earned doesn't match (something earned on another one).
-- WoW doesn't say which expansion an achievement is from, but most categories
-- are named for one. The rest (PvP, pets, holidays...) count as General.
local EXPANSIONS={"Classic","Burning Crusade","Wrath of the Lich King","Cataclysm","Mists of Pandaria","Warlords of Draenor",
  "Legion","Battle for Azeroth","Shadowlands","Dragonflight","The War Within","Midnight","General"}
local WORDS={
  {"Midnight","midnight","quel'thalas","prey"},{"The War Within","war within","khaz algar","delve"},{"Dragonflight","dragonflight","dragon isles"},
  {"Shadowlands","shadowlands","torghast","covenant"},
  {"Battle for Azeroth","battle for azeroth","battle dungeon","battle raid","island expedition","war effort","heart of azeroth","visions of n'zoth","zandalar","kul tiras"},
  {"Legion","legion","broken isles","class hall"},{"Warlords of Draenor","draenor","garrison"},
  {"Mists of Pandaria","pandaria","proving grounds"},{"Cataclysm","cataclysm","tol barad"},
  {"Wrath of the Lich King","lich king","northrend","argent tournament"},{"Burning Crusade","burning crusade","outland"},
  {"Classic","classic","eastern kingdoms","kalimdor"}}
local expansionOf={}
local function expansion(category)
  local key=category or ""
  if not expansionOf[key] then
    local low,found=key:lower(),"General"
    for _,row in ipairs(WORDS) do
      for i=2,#row do if low:find(row[i],1,true) then found=row[1];break end end
      if found~="General" then break end
    end
    expansionOf[key]=found
  end
  return expansionOf[key]
end
local function whoami() return (UnitName("player") or "?").."-"..(GetRealmName and GetRealmName() or "?") end
local function gameVersion()
  local version,build
  if GetBuildInfo then version,build=GetBuildInfo() end
  return tostring(version).."."..tostring(build)..":"..tostring(GetLocale and GetLocale() or "")
end
local function signature()
  if type(GetNumCompletedAchievements)~="function" then return "?" end
  local ok,total,done=pcall(GetNumCompletedAchievements)
  return ok and (tostring(total)..":"..tostring(done)) or "?"
end
local function clean(v) return (tostring(v or ""):gsub("[\t\n\r]"," ")) end
local function saveList(records)
  if not GHN.db or #records==0 then return end
  local cats,catIndex,rows,done={},{},{},{}
  for _,r in ipairs(records) do
    local c=clean(r.category)
    if not catIndex[c] then cats[#cats+1]=c;catIndex[c]=#cats end
    rows[#rows+1]=r.id.."\t"..(tonumber(r.points) or 0).."\t"..catIndex[c].."\t"..clean(r.name)
    if r.done then done[#done+1]=r.id.."="..(r.date or "") end
  end
  local cache=GHN.db.achievementList
  if type(cache)~="table" or cache.version~=gameVersion() then cache={version=gameVersion(),people={}};GHN.db.achievementList=cache end
  cache.cats=cats;cache.rows=table.concat(rows,"\n")
  cache.people[whoami()]={done=table.concat(done,";"),sig=signature()}
end
-- Returns the saved list, and whether it matches what the game says now.
local function loadList()
  local cache=GHN.db and GHN.db.achievementList
  if type(cache)~="table" or cache.version~=gameVersion() or type(cache.rows)~="string" then return nil end
  local mine=cache.people and cache.people[whoami()]
  if not mine then return nil end
  local done,records={},{}
  for id,date in (mine.done or ""):gmatch("(%d+)=([^;]*)") do done[tonumber(id)]=date end
  for id,points,cat,name in cache.rows:gmatch("(%d+)\t(%-?%d+)\t(%d+)\t([^\n]*)") do
    id=tonumber(id)
    local when=done[id]
    records[#records+1]={id=id,name=name,sortName=name:lower(),points=tonumber(points),done=when~=nil,
      date=when and when~="" and when or nil,category=cache.cats[tonumber(cat)]}
  end
  if #records==0 then return nil end
  return records,mine.sig==signature()
end
local function saveEarned(id,when)
  local cache=GHN.db and GHN.db.achievementList
  local mine=type(cache)=="table" and cache.people and cache.people[whoami()]
  if not mine or type(id)~="number" then return end
  if not (";"..(mine.done or "")):find(";"..id.."=",1,true) then
    -- Only trust the saved list if this was the one thing that changed.
    local t1,d1=tostring(mine.sig):match("^(%d+):(%d+)$")
    local t2,d2=signature():match("^(%d+):(%d+)$")
    if t1 and t1==t2 and tonumber(d2)-tonumber(d1)<=1 then mine.sig=signature() end
    mine.done=(mine.done and mine.done~="" and mine.done..";" or "")..id.."="..(when or "")
  end
end
local function clock() return debugprofilestop and debugprofilestop() or 0 end
-- Returns true when the whole list has been read.
local function stepScan(job)
  local started,limited=clock(),debugprofilestop~=nil
  local entries,seen=job.entries,job.seen
  for _=1,limited and 2000 or 40 do
    if job.index>=job.count then
      job.cat=job.cat+1;job.index=0
      local category=job.categories[job.cat]
      if not category then return true end
      local name=job.titles[category] or tostring(category)
      local parent=job.parents[category]
      if type(parent)=="number" and parent>0 and job.titles[parent] then name=job.titles[parent].." > "..name end
      job.name=name
      -- includeAll=true also lists earlier/later steps of achievement series,
      -- which the default count leaves out.
      local okCount,count=pcall(GetCategoryNumAchievements,category,true)
      job.count=okCount and tonumber(count) or 0
    else
      job.index=job.index+1
      local ok,id,title,points,completed,month,day,year,description,_,icon=pcall(GetAchievementInfo,job.categories[job.cat],job.index)
      if ok and type(id)=="number" and not seen[id] then
        seen[id]=true
        if title and title~="" then
          entries[#entries+1]={id=id,name=title,sortName=title:lower(),points=points or 0,done=completedSafely(id,completed),
            date=(completed and month and day and year) and string.format("%02d/%02d/%04d",month,day,year<100 and year+2000 or year) or nil,
            description=description or "",category=job.name,icon=icon}
        end
      end
    end
    if limited and clock()-started>6 then return false end
  end
  return false
end
function GHN:CreateAchievementsPage()
  local parent=self.pages and self.pages["Achievements"]
  if not parent then return end
  local p=CreateFrame("Frame",nil,parent,"BackdropTemplate")
  p:SetPoint("TOPLEFT",parent,"TOPLEFT",14,-44);p:SetSize(1073,570)
  p:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12})
  p:SetBackdropColor(.015,.04,.07,.97)
  text(p,"YOUR WORLD OF WARCRAFT ACHIEVEMENTS",18,-15,920,30,20)
  text(p,"Search the achievements loaded by your WoW client. Earned and incomplete results are marked.",20,-52,990,27,13)
  local view={page=1,filter="All",category="All",expansion="All",selected=nil,records=nil,results={}}
  self.achievementView=view
  local search=CreateFrame("EditBox",nil,p,"InputBoxTemplate")
  search:SetPoint("TOPLEFT",p,"TOPLEFT",25,-94);search:SetSize(250,28)
  search:SetAutoFocus(false);search:SetMaxLetters(90)
  view.search=search
  view.categoryButton=button(p,"ALL CATEGORIES",857,-94,192,30,function()
    local options={"All"}
    for _,name in ipairs(view.categories or {}) do
      if name~="All" and (view.expansion=="All" or expansion(name)==view.expansion) then options[#options+1]=name end
    end
    local nextIndex=1
    for i,name in ipairs(options) do if name==view.category then nextIndex=i%#options+1;break end end
    view.category=options[nextIndex]
    view.categoryButton:SetText(view.category=="All" and "ALL CATEGORIES" or clip(view.category,24))
    view.page=1;GHN:RefreshAchievements()
  end)
  view.summary=text(p,"Loading achievements...",22,-135,1015,24,13)
  view.rows={}
  local detail=CreateFrame("Frame",nil,p,"BackdropTemplate")
  detail:SetPoint("TOPLEFT",p,"TOPLEFT",656,-163);detail:SetSize(398,332)
  detail:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12})
  detail:SetBackdropColor(.035,.07,.11,.97)
  view.detail=text(detail,"Select an achievement to see details.",14,-15,366,298,13)
  for i=1,10 do
    local index=i
    local b=button(p,"",20,-166-(i-1)*31,625,29,function()
      view.selected=view.rows[index].record
      GHN:RefreshAchievements()
    end)
    view.rows[i]=b
  end
  view.notice=text(p,"",20,-484,1020,25,12)
  button(p,"PREVIOUS",20,-517,110,32,function()view.page=view.page-1;GHN:RefreshAchievements()end)
  button(p,"NEXT",135,-517,90,32,function()view.page=view.page+1;GHN:RefreshAchievements()end)
  view.goButton=button(p,"TAKE ME THERE",235,-517,190,32,function()
    if not view.selected then view.notice:SetText("Pick an achievement first.");return end
    local ok,message=GHN:PinNextForAchievement(view.selected.id,view.near and view.selected.place or nil)
    if not ok then view.notice:SetText(message or "Gear Hunter doesn't have map spots for this one yet.");view.keepNotice=true end
  end)
  button(p,"TRACK ACHIEVEMENT",435,-517,185,32,function()
    if not view.selected then return end
    local already=tracked(view.selected.id)
    local ok,err=setTracked(view.selected.id,not already)
    if ok then
      view.notice:SetText(already and "Untrack requested." or "Tracking requested.")
    elseif err=="unavailable" then
      view.notice:SetText("Achievement tracking is not available in this WoW client.")
    else
      view.notice:SetText("WoW did not allow this tracking change: "..tostring(err))
      GHN:Log("ACHIEVEMENTS","Tracking change failed: "..tostring(err))
    end
    view.keepNotice=true
    GHN:RefreshAchievements()
  end)
  button(p,"OPEN BLIZZARD ACHIEVEMENTS",630,-517,255,32,function()
    if InCombatLockdown and InCombatLockdown() then view.notice:SetText("Open Blizzard achievements outside combat.");return end
    if GHN.frame then GHN.frame:Hide() end
    if type(ToggleAchievementFrame)=="function" then
      ToggleAchievementFrame()
    elseif type(AchievementFrame_ToggleAchievementFrame)=="function" then
      AchievementFrame_ToggleAchievementFrame()
    else
      if GHN.frame then GHN.frame:Show() end
      view.notice:SetText("Open the WoW achievements window with its normal keybind.")
    end
  end)
  button(p,"REFRESH",895,-517,155,32,function()view.records=nil;view.job=nil;view.reread=true;GHN:RefreshAchievements()end)
  search:SetScript("OnTextChanged",function()
    view.page=1
    if GHN.db and GHN.db.tab=="Achievements" then GHN:RefreshAchievements() end
  end)
  -- What you can still get in the zone you're standing in, closest first.
  view.nearButton=button(p,"NEAR ME",290,-94,125,30,function()
    view.near=not view.near;view.nearList=nil
    view.nearButton:SetText(view.near and "SHOW ALL" or "NEAR ME")
    view.page=1;view.selected=nil;GHN:RefreshAchievements()
  end)
  -- A list to pick from, rather than clicking through all of them.
  local menu=CreateFrame("Frame",nil,p,"BackdropTemplate")
  menu:SetPoint("TOPLEFT",p,"TOPLEFT",420,-126);menu:SetSize(255,(#EXPANSIONS+1)*27+14)
  menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12})
  menu:SetBackdropColor(.015,.04,.07,1);menu:SetFrameStrata("FULLSCREEN_DIALOG");menu:EnableMouse(true);menu:Hide()
  view.expansionButton=button(p,"ALL EXPANSIONS",420,-94,255,30,function() menu:SetShown(not menu:IsShown()) end)
  view.expansionChoices={}
  for i=0,#EXPANSIONS do
    local name=EXPANSIONS[i] or "All"
    view.expansionChoices[name]=button(menu,i==0 and "ALL EXPANSIONS" or name,7,-7-i*27,241,26,function()
      menu:Hide()
      view.expansion=name;view.expansionButton:SetText(name=="All" and "ALL EXPANSIONS" or string.upper(name))
      view.category="All";view.categoryButton:SetText("ALL CATEGORIES")
      view.near=false;view.nearButton:SetText("NEAR ME")
      view.page=1;view.selected=nil;GHN:RefreshAchievements()
    end)
  end
  view.filterButton=button(p,"ALL",685,-94,160,30,function()
    view.filter=view.filter=="All" and "Earned" or view.filter=="Earned" and "Incomplete" or "All"
    view.filterButton:SetText(string.upper(view.filter))
    view.page=1;GHN:RefreshAchievements()
  end)
  -- CRITERIA_UPDATE fires constantly during play. It only changes progress
  -- numbers, so it redraws the selected achievement's details (cheap) after a
  -- short delay. Earned/login events mark the full list for one rescan.
  local listener=CreateFrame("Frame")
  for _,eventName in ipairs({"ACHIEVEMENT_EARNED","CRITERIA_UPDATE","PLAYER_ENTERING_WORLD","CONTENT_TRACKING_UPDATE","TRACKED_ACHIEVEMENT_LIST_CHANGED"}) do
    pcall(listener.RegisterEvent,listener,eventName)
  end
  listener:SetScript("OnEvent",function(_,eventName,achievementID)
    -- A new achievement only changes its own row; no need to read them all again.
    if eventName=="ACHIEVEMENT_EARNED" then saveEarned(achievementID,date and date("%m/%d/%Y") or nil) end
    if eventName=="ACHIEVEMENT_EARNED" and view.records then
      for _,r in ipairs(view.records) do
        if r.id==achievementID then
          r.done=true
          if date then r.date=date("%m/%d/%Y") end
          break
        end
      end
    end
    if view.refreshPending then return end
    view.refreshPending=true
    local function run()
      view.refreshPending=false
      if GHN.db and GHN.db.tab=="Achievements" and GHN.frame and GHN.frame:IsShown() then
        GHN:Safe("Achievements",function() GHN:RefreshAchievements() end)
      end
    end
    if C_Timer and C_Timer.After then C_Timer.After(1,run) else run() end
  end)
  view.eventListener=listener
  -- Runs only while this page is open; it carries on where it left off.
  local loader=CreateFrame("Frame",nil,p)
  local shown=0
  loader:SetScript("OnUpdate",function(_,elapsed)
    local job=view.job
    if not job then return end
    local ok,done=pcall(stepScan,job)
    if not ok then GHN:Log("ACHIEVEMENTS","Reading achievements failed: "..tostring(done)) end
    if done or not ok then
      view.job=nil
      GHN:FinishAchievementScan(job.entries)
      return
    end
    shown=shown+elapsed
    if shown>0.2 and not view.records then
      shown=0
      view.summary:SetText(string.format("Loading achievements... %d%%  (%d so far)",math.floor(job.cat/math.max(1,#job.categories)*100),#job.entries))
    end
  end)
end
function GHN:FinishAchievementScan(records,fromSaved)
  local view=self.achievementView
  if not fromSaved then table.sort(records,function(a,b)
    if a.sortName~=b.sortName then return a.sortName<b.sortName end
    return a.id<b.id
  end) end
  if not fromSaved then saveList(records) end
  view.records=records;view.available=true
  local categories,seenCategories={},{}
  for _,r in ipairs(records) do
    if r.category and not seenCategories[r.category] then seenCategories[r.category]=true;categories[#categories+1]=r.category end
  end
  table.sort(categories,function(a,b) return a:lower()<b:lower() end)
  table.insert(categories,1,"All")
  view.categories=categories
  -- Point the selection at the freshly read record so its status is current.
  if view.selected then
    for _,r in ipairs(records) do
      if r.id==view.selected.id then view.selected=r;break end
    end
  end
  self:RefreshAchievements()
end
function GHN:RefreshAchievements()
  local view=self.achievementView
  if not view then return end
  if not view.records then
    if view.job then return end
    if not view.reread then
      local saved,current=loadList()
      if saved then
        -- Something changed since: check again quietly while the saved list shows.
        if not current then view.job=newScan() end
        self:FinishAchievementScan(saved,true)
        return
      end
    end
    view.reread=nil
    view.job=newScan()
    if view.job then
      view.summary:SetText("Loading achievements...")
      view.notice:SetText("This only happens the first time, or when you hit Refresh. You can keep playing.")
      for _,b in ipairs(view.rows) do b.record=nil;b:Hide() end
      return
    end
    view.records={};view.available=false
  end
  local query=(view.search:GetText() or ""):lower():match("^%s*(.-)%s*$")
  local earned,results,all=0,{},0
  for _,r in ipairs(view.records) do
    if view.expansion=="All" or expansion(r.category)==view.expansion then
      all=all+1
      if r.done then earned=earned+1 end
    end
    if (view.filter=="All" or (view.filter=="Earned")==r.done) and
       (view.category=="All" or view.category==r.category) and
       (view.expansion=="All" or expansion(r.category)==view.expansion) and
       (query=="" or r.sortName:find(query,1,true) or tostring(r.id):find(query,1,true)) then
      results[#results+1]=r
    end
  end
  local near
  if view.near and self.AchievementsNearMe then
    -- Progress events redraw this page every second or so: look again every 5.
    local now=GetTime and GetTime() or 0
    if not view.nearList or now-(view.nearAt or 0)>5 then
      view.nearList,view.nearWider=self:AchievementsNearMe();view.nearAt=now
    end
    near=view.nearList
    results={}
    if near then
      local byID={}
      for _,r in ipairs(view.records) do byID[r.id]=r end
      for _,o in ipairs(near) do
        local r=byID[o.id]
        if r and (query=="" or r.sortName:find(query,1,true)) then
          r.spot=o.spot..(view.nearWider and o.zone and ", "..o.zone or "")
          r.place={mapID=o.mapID,x=o.x,y=o.y,name=o.spot}
          results[#results+1]=r end
      end
    end
  end
  local total=all
  local pages=math.max(1,math.ceil(#results/10))
  view.page=math.max(1,math.min(view.page,pages))
  view.summary:SetText(string.format("Earned: %d  |  Incomplete: %d  |  Total loaded: %d  |  Matches: %d  |  Page %d/%d",
    earned,total-earned,total,#results,view.page,pages))
  if not view.available then
    view.notice:SetText("WoW achievement APIs are unavailable. Try opening Blizzard's Achievements window.")
  elseif view.keepNotice then view.keepNotice=nil
  elseif view.near then
    view.notice:SetText(not near and "Still reading the map spots. Hit Near Me again in a few seconds."
      or #results==0 and "Nothing left that Gear Hunter knows about in this zone or the ones around it."
      or view.nearWider and "This zone is all done! Here's what's left in the zones around it, closest first."
      or "What's left in this zone, closest first. Click one, then Take Me There.")
  else view.notice:SetText("Showing the achievements currently available from your logged-in WoW client.") end
  -- The zone each one sends you to. Kept for a while: rows redraw often.
  local function zoneOf(r)
    if r.done or view.near or not self.AchievementWhere then return nil end
    local now=GetTime and GetTime() or 0
    if not r.zoneAt or now-r.zoneAt>30 then
      local _,zone=self:AchievementWhere(r.id)
      r.zone,r.zoneAt=zone,now
    end
    return r.zone
  end
  for i,b in ipairs(view.rows) do
    local r=results[(view.page-1)*10+i]
    b.record=r
    if r then
      local label=clip((r.done and "[EARNED]  " or "[INCOMPLETE]  ")..r.name..(view.near and r.spot and "  -  "..r.spot or zoneOf(r) and "  -  "..zoneOf(r) or "")..(expansion(r.category)~="General" and "  ("..expansion(r.category)..")" or ""),79)
      b:SetText(r.done and "|cff8c8c8c"..label.."|r" or label);b:SetAlpha(r.done and .55 or 1);b:Show() -- earned ones are grayed out
    else b:Hide() end
  end
  if view.goButton then
    -- Say up front when there's nowhere to send you.
    local r=view.selected
    local spot=r and not r.done and (view.near and r.place or self.NextSpotForAchievement and self:NextSpotForAchievement(r.id))
    view.goButton:SetText(r and not r.done and not spot and "NO MAP SPOT" or "TAKE ME THERE")
    view.goButton:SetEnabled(spot and true or false)
  end
  if view.selected then
    local r=view.selected
    if not r.description then
      local okInfo,_,_,_,_,_,_,_,about=pcall(GetAchievementInfo,r.id)
      r.description=okInfo and about or ""
    end
    -- Where to go, and through which portal if it's far.
    local where="Where: Gear Hunter has no map spot for this one"
    if r.done then where="Where: already done"
    elseif self.AchievementWhere then
      local spot,zone,way=self:AchievementWhere(r.id,view.near and r.place or nil)
      if spot then where="Where: "..(zone and zone.."  -  " or "")..spot.name..(" (%.1f, %.1f)"):format(spot.x,spot.y)..(way and "\n"..way or "") end
    end
    local lines={r.name,"Achievement ID: "..r.id,where,"Expansion: "..expansion(r.category),"Category: "..tostring(r.category),
      r.done and ("EARNED"..(r.date and " on "..r.date or "")) or "NOT YET EARNED",
      "Points: "..tostring(r.points),tracked(r.id) and "Currently tracked" or "Not tracked","",r.description,""}
    if type(GetAchievementNumCriteria)=="function" and type(GetAchievementCriteriaInfo)=="function" then
      local okCount,count=pcall(GetAchievementNumCriteria,r.id)
      local n=okCount and tonumber(count) or 0
      if n>0 then
        lines[#lines+1]="OBJECTIVES:"
        for i=1,math.min(n,9) do
          local okCriteria,desc,_,done,quantity,required=pcall(GetAchievementCriteriaInfo,r.id,i)
          if okCriteria and desc then
            lines[#lines+1]=(done and "[Done] " or "[ ] ")..clip(desc,52)..
              (type(quantity)=="number" and type(required)=="number" and required>1 and (" ("..quantity.."/"..required..")") or "")
          end
        end
        if n>9 then lines[#lines+1]="Additional criteria: "..(n-9).." (view in Blizzard's window)" end
      end
    end
    view.detail:SetText(table.concat(lines,"\n"))
  else
    view.detail:SetText("Select an achievement to see completion, description, and criteria.")
  end
end
