local ADDON,NAV=...
local provider
NAV.mapPinHideVisited=false

-- Blizzard's map canvas code may not be loaded yet when this file runs, so the
-- base pin methods are copied in later by AdoptMapCanvasPinMixin (before any
-- pin is created). Our own methods always take priority over the base ones.
GHNDiscoveryPinMixin={}
local function AdoptMapCanvasPinMixin(target)
 if type(MapCanvasPinMixin)~="table" then return false end
 for k,v in pairs(MapCanvasPinMixin) do
  if target[k]==nil then target[k]=v end
 end
 return true
end
NAV.AdoptMapCanvasPinMixin=AdoptMapCanvasPinMixin
function GHNDiscoveryPinMixin:OnLoad()
 if self.caption then return end
 if MapCanvasPinMixin and MapCanvasPinMixin.OnLoad then MapCanvasPinMixin.OnLoad(self) end
 -- Without scaling limits a pin shrinks with the map canvas (about 1/4 size,
 -- effectively invisible). Keep it a readable size like Blizzard's own POIs.
 if self.SetScalingLimits then self:SetScalingLimits(1,1.0,1.25) end
 if self.UseFrameLevelType then pcall(self.UseFrameLevelType,self,"PIN_FRAME_LEVEL_AREA_POI") end
 self:SetSize(22,22)
 self.caption=self:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
 self.caption:SetPoint("LEFT",self,"RIGHT",3,0)
 self.caption:SetShadowOffset(1,-1)
 self.caption:SetShadowColor(0,0,0,1)
end
-- The map canvas asserts if a pin carries inherited OnEnter/OnLeave scripts
-- (that assertion was the MAP_PINS error in Diagnostics). Pins use
-- OnMouseEnter/OnMouseLeave through the canvas instead.
function GHNDiscoveryPinMixin:DisableInheritedMotionScriptsWarning() return true end
-- Blizzard's versions call SetPassThroughButtons / SetPropagateMouseClicks,
-- which addons may not use in combat ("action blocked" when opening the map in
-- a fight). These pins use both mouse buttons themselves, so skip them.
function GHNDiscoveryPinMixin:CheckMouseButtonPassthrough() end
function GHNDiscoveryPinMixin:UpdateMousePropagation() end
-- Keep pins a constant on-screen size whatever the map zoom. The canvas calls
-- this on zoom; Blizzard's version leaves unscaled pins at ~1/4 size here.
function GHNDiscoveryPinMixin:ApplyCurrentScale()
 local map=self.GetMap and self:GetMap()
 local canvas=map and map.GetCanvasScale and map:GetCanvasScale() or 1
 local global=map and map.GetGlobalPinScale and map:GetGlobalPinScale() or 1
 if type(canvas)~="number" or canvas<=0 then canvas=1 end
 self:SetScale((global or 1)*1.15/canvas)
 if self.ApplyCurrentPosition then self:ApplyCurrentPosition() end
end
function GHNDiscoveryPinMixin:OnAcquired(record)
 if not self.caption then self:OnLoad() end
 self.record=record
 self:SetPosition(record.x/100,record.y/100)
 pcall(self.ApplyCurrentScale,self)
 self.Icon:SetTexture(NAV:DiscoveryIcon(record.category))
 local visited=NAV:DiscoveryVisited(record)
 self.Icon:SetVertexColor(visited and .55 or 1,visited and .55 or 1,visited and .55 or 1,visited and .65 or 1)
 local live=NAV.IsDiscoveryLive and NAV:IsDiscoveryLive(record)
 if live then
   -- Spotted live in the last few minutes: full colour, green LIVE label.
   self.Icon:SetVertexColor(1,1,1,1)
   self.caption:SetText("|cff33ff66LIVE|r "..record.name)
   self.caption:SetShown(true)
 else
   self.caption:SetText(record.category=="Rare" and record.name or "")
   self.caption:SetShown(record.category=="Rare")
 end
end
function GHNDiscoveryPinMixin:OnMouseEnter()
 if not (self.record and GameTooltip) then return end
 local r=self.record
 GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
 GameTooltip:AddLine(r.name,1,.84,.42)
 GameTooltip:AddLine((r.category or "Discovery").." | "..string.format("%.1f, %.1f",r.x,r.y),.8,.9,1)
 GameTooltip:AddLine("Known location; spawn availability is not confirmed.",.8,.8,.8,true)
 if r.source then GameTooltip:AddLine("Source: "..r.source,.7,.85,1,true) end
 if NAV.AddDiscoveryAchievementTooltip then NAV:AddDiscoveryAchievementTooltip(r) end
 GameTooltip:AddLine("Left-click: waypoint   Right-click: visited",.8,.9,.8)
 GameTooltip:Show()
end
function GHNDiscoveryPinMixin:OnMouseLeave() if GameTooltip then GameTooltip:Hide() end end
-- Map canvas pins receive clicks through OnMouseClickAction on current Retail;
-- OnClick is kept for clients that still call it. A short guard stops one
-- click from being handled twice (which would undo a visited toggle).
function GHNDiscoveryPinMixin:OnClick(button)
 if not self.record then return end
 local now=GetTime and GetTime() or 0
 if self.lastClickAt and now-self.lastClickAt<0.2 then return end
 self.lastClickAt=now
 if button=="RightButton" then
   NAV:ToggleDiscoveryVisited(self.record)
   NAV:RefreshMapDiscoveryPins()
   if NAV.RefreshDiscoveries then NAV:RefreshDiscoveries() end
 else NAV:SetDiscoveryWaypoint(self.record) end
end
function GHNDiscoveryPinMixin:OnMouseClickAction(button)
 self:OnClick(button)
end
function GHNDiscoveryPinMixin:OnMouseUp(button,upInside)
 if upInside==false then return end
 self:OnClick(button)
end
local function getPins(id)
 local found={}
 if type(id)~="number" then return found end
 for _,r in ipairs(NAV:GetZoneDiscoveries(id)) do
  if NAV:DiscoveryTypeVisible(r.category) and (not NAV.mapPinHideVisited or not NAV:DiscoveryVisited(r)) then
   found[#found+1]=r
  end
 end
 return found
end
function NAV:RefreshMapDiscoveryPins()
 if provider and provider.GetMap and provider:GetMap() then provider:RefreshAllData() end
end
local function installFilters(map)
 if map.GHNPinFilters then return end
 local btn=CreateFrame("Button",nil,map,"UIPanelButtonTemplate")
 btn:SetSize(112,19);btn:SetPoint("TOPRIGHT",map,"TOPRIGHT",-56,-2) -- the title bar: lower down it sat on the quest list
 btn:SetFrameStrata("HIGH");btn:SetFrameLevel(900)
 btn:SetNormalFontObject("GameFontNormalSmall");btn:SetHighlightFontObject("GameFontHighlightSmall")
 btn:SetText("Navigator Icons")
 map.GHNPinFilters=btn
 local menu=CreateFrame("Frame",nil,map,"BackdropTemplate")
 menu:SetSize(221,334);menu:SetPoint("TOPRIGHT",map,"TOPRIGHT",-10,-62)
 menu:SetFrameStrata("DIALOG")
 menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12})
 menu:SetBackdropColor(.025,.050,.083,.98);menu:Hide()
 NAV.worldMapIconFilters={}
 for i,t in ipairs(NAV.discoveryIconTypes) do
  local key=t.key
  local b=CreateFrame("CheckButton",nil,menu,"UICheckButtonTemplate")
  b:SetSize(23,23);b:SetPoint("TOPLEFT",menu,"TOPLEFT",9,-8-(i-1)*30)
  if b.text then b.text:SetText("") end
  b:SetChecked(NAV.mapPinVisible[key]~=false)
  local tex=menu:CreateTexture(nil,"ARTWORK")
  tex:SetSize(24,24);tex:SetPoint("LEFT",b,"RIGHT",1,0)
  tex:SetTexture(NAV.discoveryIconTextures[key])
  local label=menu:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
  label:SetPoint("LEFT",tex,"RIGHT",5,0);label:SetText(t.label)
  b:SetScript("OnClick",function(w)NAV:SetDiscoveryTypeEnabled(key,w:GetChecked())end)
  NAV.worldMapIconFilters[key]=b
 end
 local hide=CreateFrame("CheckButton",nil,menu,"UICheckButtonTemplate")
 hide:SetPoint("TOPLEFT",10,-286)
 if hide.text then hide.text:SetText("Hide visited") end
 hide:SetChecked(NAV.mapPinHideVisited)
 NAV.worldMapHideVisitedCheck=hide
 hide:SetScript("OnClick",function(w)
   NAV:SetHideVisited(w:GetChecked())
 end)
 btn:SetScript("OnClick",function()menu:SetShown(not menu:IsShown())end)
end
-- One saved Hide Visited setting shared by the world map and Navigator's Map page.
function NAV:SetHideVisited(hide)
 hide=hide==true
 self.mapPinHideVisited=hide
 self.discoveryHideVisited=hide
 if self.db then self.db.discoveryHideVisited=hide end
 if self.worldMapHideVisitedCheck then self.worldMapHideVisitedCheck:SetChecked(hide) end
 self.discoveryPage=1
 self:RefreshMapDiscoveryPins()
 if self.RefreshDiscoveries then self:RefreshDiscoveries() end
end
function NAV:InstallMapDiscoveryPins()
 local map=WorldMapFrame
 self:InitializeDiscoveryFilters()
 if not (map and map.AddDataProvider and MapCanvasDataProviderMixin) then return false end
 if not AdoptMapCanvasPinMixin(GHNDiscoveryPinMixin) then
  self:Log("MAP_PINS","World map pin support is not loaded yet; pins will be added when the map loads.")
  return false
 end
 if not provider then
  provider=CreateFromMixins(MapCanvasDataProviderMixin)
  function provider:RemoveAllData()
    if self:GetMap() then self:GetMap():RemoveAllPinsByTemplate("GHNDiscoveryPinTemplate") end
  end
  function provider:OnMapChanged()self:RefreshAllData() end
  function provider:OnShow()self:RefreshAllData() end
  function provider:RefreshAllData()
    self:RemoveAllData()
    local canvas=self:GetMap()
    local id=canvas and canvas.GetMapID and canvas:GetMapID()
    if not id then return end
    for _,r in ipairs(getPins(id)) do
      local ok,err=pcall(canvas.AcquirePin,canvas,"GHNDiscoveryPinTemplate",r)
      if not ok then
        if not self.warned then self.warned=true;NAV:Log("MAP_PINS",tostring(err)) end
        break
      end
    end
  end
 end
 if not map.GHNDiscoveryProvider then
  local ok,err=pcall(map.AddDataProvider,map,provider)
  if not ok then NAV:Log("MAP_PINS",err);return false end
  map.GHNDiscoveryProvider=provider
 end
 installFilters(map)
 self:RefreshMapDiscoveryPins()
 return true
end
local f=CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent",function(_,event,name)
 if event=="PLAYER_LOGIN" or (event=="ADDON_LOADED" and name=="Blizzard_WorldMap") then
  if C_Timer and C_Timer.After then C_Timer.After(.5,function()NAV:InstallMapDiscoveryPins()end)
  else NAV:InstallMapDiscoveryPins() end
 end
end)
