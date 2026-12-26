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
  local view={page=1,filter="All",category="All",selected=nil,records=nil,results={}}
  self.achievementView=view
  local search=CreateFrame("EditBox",nil,p,"InputBoxTemplate")
  search:SetPoint("TOPLEFT",p,"TOPLEFT",25,-94);search:SetSize(390,28)
  search:SetAutoFocus(false);search:SetMaxLetters(90)
  view.search=search
  view.categoryButton=button(p,"ALL CATEGORIES",857,-94,192,30,function()
    local options=view.categories or {"All"}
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
  button(p,"PREVIOUS",20,-517,135,32,function()view.page=view.page-1;GHN:RefreshAchievements()end)
  button(p,"NEXT",165,-517,135,32,function()view.page=view.page+1;GHN:RefreshAchievements()end)
  button(p,"TRACK ACHIEVEMENT",315,-517,208,32,function()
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
  button(p,"OPEN BLIZZARD ACHIEVEMENTS",537,-517,294,32,function()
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
  button(p,"REFRESH",848,-517,200,32,function()view.records=nil;GHN:RefreshAchievements()end)
  search:SetScript("OnTextChanged",function()
    view.page=1
    if GHN.db and GHN.db.tab=="Achievements" then GHN:RefreshAchievements() end
  end)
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
    if shown>0.2 then
      shown=0
      view.summary:SetText(string.format("Loading achievements... %d%%  (%d so far)",math.floor(job.cat/math.max(1,#job.categories)*100),#job.entries))
    end
  end)
end
function GHN:FinishAchievementScan(records)
  local view=self.achievementView
  table.sort(records,function(a,b)
    if a.sortName~=b.sortName then return a.sortName<b.sortName end
    return a.id<b.id
  end)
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
    view.job=newScan()
    if view.job then
      view.summary:SetText("Loading achievements...")
      view.notice:SetText("The first time takes a few seconds. You can keep playing.")
      for _,b in ipairs(view.rows) do b.record=nil;b:Hide() end
      return
    end
    view.records={};view.available=false
  end
  local query=(view.search:GetText() or ""):lower():match("^%s*(.-)%s*$")
  local earned,results=0,{}
  for _,r in ipairs(view.records) do
    if r.done then earned=earned+1 end
    if (view.filter=="All" or (view.filter=="Earned")==r.done) and
       (view.category=="All" or view.category==r.category) and
       (query=="" or r.sortName:find(query,1,true) or tostring(r.id):find(query,1,true)) then
      results[#results+1]=r
    end
  end
  local total=#view.records
  local pages=math.max(1,math.ceil(#results/10))
  view.page=math.max(1,math.min(view.page,pages))
  view.summary:SetText(string.format("Earned: %d  |  Incomplete: %d  |  Total loaded: %d  |  Matches: %d  |  Page %d/%d",
    earned,total-earned,total,#results,view.page,pages))
  if not view.available then
    view.notice:SetText("WoW achievement APIs are unavailable. Try opening Blizzard's Achievements window.")
  elseif view.keepNotice then view.keepNotice=nil
  else view.notice:SetText("Showing the achievements currently available from your logged-in WoW client.") end
  for i,b in ipairs(view.rows) do
    local r=results[(view.page-1)*10+i]
    b.record=r
    if r then
      local label=clip((r.done and "[EARNED]  " or "[INCOMPLETE]  ")..r.name,79)
      b:SetText(label);b:Show()
    else b:Hide() end
  end
  if view.selected then
    local r=view.selected
    local lines={r.name,"Achievement ID: "..r.id,"Category: "..tostring(r.category),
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
