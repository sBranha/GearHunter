local _, GHN = ...
-- This Week: what's worth doing this week at a glance.
--   Great Vault progress (dungeons, raids, delves/world) and rewards to claim
--   Coffer keys and key shards you're holding
--   Bountiful delves up right now on your continent
-- Open with /ghweek or the "This Week" button on the talent window (N).

local function plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local GREEN, GREY, GOLD, WHITE = "|cff40ff60", "|cff8a8a8a", "|cffffd040", "|cffffffff"

-- Great Vault rows ------------------------------------------------------
local VAULT_ROWS = {
  {type = 1, name = "Dungeons (Mythic+)"},
  {type = 3, name = "Raids"},
  {type = 6, name = "Delves & World"},
}

local function vaultLines()
  local out = {}
  if not (C_WeeklyRewards and C_WeeklyRewards.GetActivities) then
    out[#out + 1] = GREY .. "Great Vault info isn't available right now.|r"
    return out
  end
  if C_WeeklyRewards.HasAvailableRewards and C_WeeklyRewards.HasAvailableRewards() then
    out[#out + 1] = GOLD .. "You have Great Vault rewards to pick up!|r"
  end
  for _, row in ipairs(VAULT_ROWS) do
    local ok, acts = pcall(C_WeeklyRewards.GetActivities, row.type)
    if ok and type(acts) == "table" and #acts > 0 then
      table.sort(acts, function(a, b) return (a.index or 0) < (b.index or 0) end)
      local parts, unlocked = {}, 0
      for _, a in ipairs(acts) do
        local p, t = plain(a.progress) or 0, plain(a.threshold) or 0
        if t > 0 and p >= t then
          unlocked = unlocked + 1
          parts[#parts + 1] = GREEN .. math.min(p, t) .. "/" .. t .. "|r"
        else
          parts[#parts + 1] = WHITE .. p .. "/" .. t .. "|r"
        end
      end
      out[#out + 1] = GOLD .. row.name .. ":|r  " .. table.concat(parts, "   ") ..
        "   " .. (unlocked > 0 and GREEN or GREY) .. unlocked .. "/" .. #acts .. " slots|r"
    end
  end
  return out
end

-- Coffer keys ------------------------------------------------------------
local function keyLines()
  local out = {}
  if not (C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize) then return out end
  local found = {}
  -- Open every currency header so we can read all of them, then put them
  -- back the way they were.
  local reclosed = {}
  local i = 1
  while i <= (C_CurrencyInfo.GetCurrencyListSize() or 0) do
    local info = C_CurrencyInfo.GetCurrencyListInfo(i)
    if info and info.isHeader and not info.isHeaderExpanded then
      C_CurrencyInfo.ExpandCurrencyList(i, true)
      reclosed[#reclosed + 1] = info.name
    end
    i = i + 1
  end
  for n = 1, C_CurrencyInfo.GetCurrencyListSize() or 0 do
    local info = C_CurrencyInfo.GetCurrencyListInfo(n)
    local name = info and plain(info.name)
    if name and not info.isHeader and name:lower():find("coffer key") then
      found[#found + 1] = {name = name, qty = plain(info.quantity) or 0, icon = info.iconFileID}
    end
  end
  for n = C_CurrencyInfo.GetCurrencyListSize() or 0, 1, -1 do
    local info = C_CurrencyInfo.GetCurrencyListInfo(n)
    if info and info.isHeader and info.isHeaderExpanded then
      for _, nm in ipairs(reclosed) do
        if nm == info.name then C_CurrencyInfo.ExpandCurrencyList(n, false) end
      end
    end
  end
  if #found == 0 then
    out[#out + 1] = GREY .. "No coffer keys yet this season.|r"
  else
    for _, k in ipairs(found) do
      local icon = k.icon and ("|T" .. k.icon .. ":14|t ") or ""
      out[#out + 1] = icon .. WHITE .. k.name .. ":|r  " .. (k.qty > 0 and GREEN or GREY) .. k.qty .. "|r"
    end
  end
  return out
end

-- Bountiful delves -------------------------------------------------------
local function continentOf(mapID)
  local guard = 0
  while mapID and guard < 10 do
    local info = C_Map.GetMapInfo(mapID)
    if not info then return end
    if info.mapType == Enum.UIMapType.Continent then return mapID, info.name end
    mapID = info.parentMapID
    guard = guard + 1
  end
end

local function delveLines()
  local out = {}
  if not (C_Map and C_AreaPoiInfo and C_AreaPoiInfo.GetDelvesForMap) then
    out[#out + 1] = GREY .. "Delve info isn't available right now.|r"
    return out
  end
  local here = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local continent, contName = continentOf(here)
  if not continent then
    out[#out + 1] = GREY .. "Go outside to see this week's Bountiful delves.|r"
    return out
  end
  local zones = C_Map.GetMapChildrenInfo(continent, Enum.UIMapType.Zone, true) or {}
  local seen, list = {}, {}
  for _, z in ipairs(zones) do
    local ok, ids = pcall(C_AreaPoiInfo.GetDelvesForMap, z.mapID)
    if ok and type(ids) == "table" then
      for _, poiID in ipairs(ids) do
        local info = C_AreaPoiInfo.GetAreaPOIInfo(z.mapID, poiID)
        local atlas = info and plain(info.atlasName)
        if info and not seen[poiID] and atlas and atlas:lower():find("bountiful") then
          seen[poiID] = true
          list[#list + 1] = {name = plain(info.name) or "Delve", zone = z.name, map = z.mapID, poi = info}
        end
      end
    end
  end
  table.sort(list, function(a, b) return a.zone .. a.name < b.zone .. b.name end)
  if #list == 0 then
    out[#out + 1] = GREY .. "No Bountiful delves showing on " .. (contName or "this continent") .. " right now.|r"
  else
    for _, d in ipairs(list) do
      out[#out + 1] = "|A:delves-bountiful:14:14|a " .. WHITE .. d.name .. "|r  " .. GREY .. "(" .. d.zone .. ")|r"
    end
    out[#out + 1] = GREY .. "Bring a coffer key for the Bountiful chest at the end.|r"
  end
  return out, list
end

function GHN:PinDelve(d)
  local pos = d.poi and d.poi.position
  if not (pos and C_Map.SetUserWaypoint and UiMapPoint) then return end
  local x, y = pos:GetXY()
  C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(d.map, x, y))
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Gear Hunter:|r Pinned " .. d.name .. " (" .. d.zone .. "). Follow the arrow.")
  end
end

-- Window -------------------------------------------------------------------
local win
local function makeWindow()
  win = CreateFrame("Frame", "GearHunterNavigatorThisWeek", UIParent, "BackdropTemplate")
  win:SetSize(460, 420)
  win:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  win:SetFrameStrata("DIALOG")
  win:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
  win:SetBackdropColor(0.02, 0.05, 0.09, 0.96)
  win:SetBackdropBorderColor(1, 0.8, 0.25, 1)
  win:EnableMouse(true); win:SetMovable(true); win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  tinsert(UISpecialFrames, "GearHunterNavigatorThisWeek")
  win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  win.title:SetPoint("TOPLEFT", 14, -12)
  win.title:SetText("This Week")
  win.close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  win.close:SetPoint("TOPRIGHT", 2, 2)
  win.refresh = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  win.refresh:SetSize(80, 22); win.refresh:SetPoint("TOPRIGHT", -32, -10); win.refresh:SetText("Refresh")
  win.refresh:SetScript("OnClick", function() GHN:RefreshThisWeek() end)
  win.delveButtons = {}
  win.text = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  win.text:SetPoint("TOPLEFT", 16, -44)
  win.text:SetWidth(428)
  win.text:SetJustifyH("LEFT"); win.text:SetJustifyV("TOP")
  win.text:SetSpacing(3)
  win:Hide()
end

local function section(lines, title, rows)
  lines[#lines + 1] = GOLD .. title .. "|r"
  for _, r in ipairs(rows) do lines[#lines + 1] = "   " .. r end
  lines[#lines + 1] = " "
end

function GHN:RefreshThisWeek()
  if not win then return end
  if C_WeeklyRewards and C_WeeklyRewards.OnUIInteract then pcall(C_WeeklyRewards.OnUIInteract) end
  local lines = {}
  section(lines, "GREAT VAULT", vaultLines())
  section(lines, "COFFER KEYS", keyLines())
  local delves, list = delveLines()
  section(lines, "BOUNTIFUL DELVES", {})
  win.text:SetText(table.concat(lines, "\n"))
  -- Delves are buttons: click one to drop a map pin and point you there.
  for _, b in ipairs(win.delveButtons) do b:Hide() end
  local y = -44 - win.text:GetStringHeight() + 6
  local rows = list and #list > 0 and list or nil
  local n = rows and #rows or #delves
  for i = 1, n do
    local b = win.delveButtons[i]
    if not b then
      b = CreateFrame("Button", nil, win)
      b:SetSize(420, 18)
      b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      b.label:SetPoint("LEFT", 6, 0); b.label:SetJustifyH("LEFT")
      b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
      win.delveButtons[i] = b
    end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", win, "TOPLEFT", 16, y)
    b.label:SetText(delves[i] or "")
    local d = rows and rows[i]
    b:SetScript("OnClick", d and function() GHN:PinDelve(d) end or nil)
    b:SetScript("OnEnter", d and function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:ClearLines()
      GameTooltip:AddLine(d.name, 1, 0.82, 0.2)
      GameTooltip:AddLine("Click to put a pin on the map and point you there.", 1, 1, 1, true)
      GameTooltip:Show() end or nil)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Show()
    y = y - 19
  end
  if rows then
    local b = win.delveButtons[n + 1]
    if not b then
      b = CreateFrame("Button", nil, win)
      b:SetSize(420, 18)
      b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      b.label:SetPoint("LEFT", 6, 0); b.label:SetJustifyH("LEFT")
      win.delveButtons[n + 1] = b
    end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", win, "TOPLEFT", 16, y)
    b.label:SetText(delves[n + 1] or ""); b:SetScript("OnClick", nil); b:SetScript("OnEnter", nil)
    b:Show(); y = y - 19
  end
  win:SetHeight(math.max(200, -y + 20))
end

function GHN:ToggleThisWeek()
  if not win then makeWindow() end
  if win:IsShown() then win:Hide() return end
  win:Show()
  self:RefreshThisWeek()
end

SLASH_GHWEEK1 = "/ghweek"
SlashCmdList.GHWEEK = function() GHN:ToggleThisWeek() end

-- Keep it fresh while it's open.
local f = CreateFrame("Frame")
f:RegisterEvent("WEEKLY_REWARDS_UPDATE")
f:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
f:RegisterEvent("AREA_POIS_UPDATED")
f:SetScript("OnEvent", function()
  if win and win:IsShown() then pcall(GHN.RefreshThisWeek, GHN) end
end)
