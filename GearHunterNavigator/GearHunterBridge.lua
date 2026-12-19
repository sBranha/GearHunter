local ADDON, GHN = ...
-- One release archive installs Navigator, original Gear Hunter, and MapHub.
-- Their saved-variable databases remain independent, so upgrades preserve
-- existing user progress. These explicit launch bridges keep Navigator the
-- main navigation experience without cloning legacy code or opening overlays.
function GHN:OpenFullGearHunter(section)
  if InCombatLockdown and InCombatLockdown() then
    return false,"Gear Hunter cannot be opened from Navigator in combat."
  end
  local legacy=_G.GearHunter
  if (not legacy or type(legacy.ShowTab)~="function") and C_AddOns and C_AddOns.LoadAddOn then
    pcall(C_AddOns.LoadAddOn,"GearHunter")
    legacy=_G.GearHunter
  end
  if not legacy or type(legacy.ShowTab)~="function" then
    return false,"The bundled GearHunter addon is disabled or unavailable. Enable it on the game's AddOns screen."
  end
  local wasShown=self.frame and self.frame:IsShown()
  if wasShown then self.frame:Hide() end
  local ok,err=pcall(legacy.ShowTab,legacy,section or "Gear Search")
  if not ok then
    if wasShown then self.frame:Show() end
    self:Log("INTEGRATION","Gear Hunter: "..tostring(err))
    return false,"Gear Hunter screen unavailable: "..tostring(err)
  end
  return true,"Opened the complete Gear Hunter "..tostring(section or "Gear Search").." window. /ghnav returns to Navigator."
end
function GHN:OpenFullMapHub()
  if InCombatLockdown and InCombatLockdown() then return false,"Unavailable in combat." end
  -- Opening the actual WoW map shows MapHub's automatic rare/treasure/secret pins.
  -- Navigator also keeps its own embedded current-zone map and location list.
  if type(MapHubRefreshMapPins)=="function" then pcall(MapHubRefreshMapPins) end
  if self.OpenNativeMap then self:OpenNativeMap() end
  if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
    return true,"World map opened with bundled MapHub pins and known rare labels."
  end
  return false,"Open the normal World Map (M). Ensure MapHub is enabled to show its pins."
end
function GHN:SyncMapHubVisited(r)
  if type(MapHubTogglePinComplete)~="function" or not r then return end
  -- Avoid modifying MapHub state automatically: Navigator's 'Visited'
  -- and MapHub's 'Collected' may have different meanings.
  return false
end
