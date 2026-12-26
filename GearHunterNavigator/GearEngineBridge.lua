local ADDON,NAV=...
local GH=NAV.GearEngine

-- Open the *authentic* Gear Hunter UI as a child of Navigator's one
-- fullscreen frame. It remains one installed addon and one launcher.
function NAV:ShowOriginalGearHunter()
  if not (self.frame and GH and GH.frame and GH.frame~=self.frame) then return false end
  if self.layoutFrame then self.layoutFrame:Hide() end
  GH.frame:Show()
  GH:FitWindowToScreen()
  GH:ScanEquipped()
  GH:Refresh()
  if GH.AutoScanJournalOnce then GH:AutoScanJournalOnce() end
  return true
end

function NAV:HideOriginalGearHunter()
  -- Only hide the Gear Hunter page itself, never the whole Navigator window.
  if GH and GH.frame and GH.frame~=self.frame then GH.frame:Hide() end
  if GH and GH.supportFrame then GH.supportFrame:Hide() end
  if self.layoutFrame then self.layoutFrame:Show() end
end

function GH:ShowTab(tab)
  if not NAV.frame or not self.frame or self.frame==NAV.frame then return end
  NAV.frame:Show()
  if NAV.db and NAV.db.tab~="Gear Hunter" then NAV:Select("Gear Hunter") end
  if not self.frame:IsShown() then NAV:ShowOriginalGearHunter() end
  if self.SetTab then self:SetTab(tab or "Character") end
  if tab=="Weekly Farm" and self.RequestWeeklyFarmData then self:RequestWeeklyFarmData() end
  self:AutoScanJournalOnce()
end

-- Upgrade lists are built from the Encounter Journal scan, so start it the
-- first time Gear Hunter opens instead of showing empty lists until the
-- player presses SCAN JOURNAL.
function GH:AutoScanJournalOnce()
  if self.scanRunning or self.firstScanStarted or self.gearCatalogRunning then return end
  if not self.StartJournalScan then return end
  if self.items and #self.items>0 then return end
  if InCombatLockdown and InCombatLockdown() then return end
  self.firstScanStarted=true
  if C_Timer and C_Timer.After then
    C_Timer.After(0.2,function() if not GH.scanRunning then GH:StartJournalScan() end end)
  else
    self:StartJournalScan()
  end
end

function GH:Toggle()
  if NAV.frame and NAV.frame:IsShown() and NAV.db and NAV.db.tab=="Gear Hunter" then
    NAV.frame:Hide()
  else
    self:ShowTab(self.tab or "Character")
  end
end

-- Navigator covers the whole screen, so a Blizzard window (world map,
-- Adventure Guide) opened from it would sit behind it. Hide all of Navigator
-- (never just the Gear Hunter page, which left an empty framed window) and
-- bring it back, on the same page, when that Blizzard window closes.
local stepAsideHooks={}
function NAV:StepAsideFor(blizzardFrame)
  if not (self.frame and self.frame:IsShown()) then return end
  self.frame:Hide()
  if not (blizzardFrame and blizzardFrame.HookScript) then return end
  self.restoreAfterFrame=blizzardFrame
  if not stepAsideHooks[blizzardFrame] then
    stepAsideHooks[blizzardFrame]=true
    blizzardFrame:HookScript("OnHide",function(closed)
      if NAV.restoreAfterFrame==closed then
        NAV.restoreAfterFrame=nil
        if NAV.frame and not NAV.frame:IsShown() then NAV.frame:Show() end
      end
    end)
  end
end

-- Old internal navigation hooks now go to the authentic Gear Hunter view.
function NAV:OpenFullGearHunter(section)
  GH:ShowTab(section or "Character")
  return true,"Gear Hunter opened inside Navigator"
end

-- The existing self-contained MapHub data and world-map pins remain intact.
-- Opens Blizzard's world map (which shows the pins) on the zone you're in and
-- brings Navigator back when the map closes.
function NAV:OpenFullMapHub()
  if InCombatLockdown and InCombatLockdown() then return false,"The map is unavailable from here in combat. Press M instead." end
  local id=self.CurrentDiscoveryMapID and self:CurrentDiscoveryMapID() or nil
  if C_Map and C_Map.OpenWorldMap then pcall(C_Map.OpenWorldMap,id) end
  if not (WorldMapFrame and WorldMapFrame:IsShown()) and ToggleWorldMap then pcall(ToggleWorldMap) end
  if not (WorldMapFrame and WorldMapFrame:IsShown()) then
    return false,"The world map did not open. Press M to open it."
  end
  self:StepAsideFor(WorldMapFrame)
  return true,"World map opened with Navigator's pins"
end
function NAV:SyncMapHubVisited(r)
  if r then self:ToggleDiscoveryVisited(r) end
  if self.RefreshDiscoveries then self:RefreshDiscoveries() end
  if self.RefreshMapDiscoveryPins then self:RefreshMapDiscoveryPins() end
end
