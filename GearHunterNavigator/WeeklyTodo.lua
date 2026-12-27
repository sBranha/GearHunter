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
  win.mounts = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  win.mounts:SetSize(100, 22); win.mounts:SetPoint("RIGHT", win.refresh, "LEFT", -6, 0); win.mounts:SetText("Mount Farm")
  win.mounts:SetScript("OnClick", function() win:Hide(); GHN:ToggleMountFarm() end)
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
  if GearHunterNavigatorMountFarm then GearHunterNavigatorMountFarm:Hide() end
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

-- ========================================================= mount farm ==
-- Mounts you're missing that drop from a boss, and which of your characters
-- can still try this week. The mounts, bosses and places come from WoW's own
-- Mount Journal; the lockouts are saved for each character while you play it.
do
  local ORANGE, GREEN = "|cffffa040", "|cff66ff66"
  local function norm(s) return type(s) == "string" and s:lower():gsub("[%s%p]", "") or "" end
  local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local r = {pcall(fn, ...)}
    if not r[1] then return nil end
    for i = 2, 16 do if issecretvalue and issecretvalue(r[i]) then r[i] = nil end end
    return unpack(r, 2, 16)
  end
  -- Place names: no "The", no "(Mythic)".
  local function placeKey(s) return type(s) == "string" and norm((s:gsub("%s*%b()", ""):gsub("^%s*[Tt]he%s+", ""))) or "" end
  -- Where the journal leaves out the boss, the place or the difficulty.
  local FIX = {
    [183] = {map = 550}, [246] = {map = 616, boss = "Malygos"}, [247] = {map = 616, boss = "Malygos"},
    [253] = {map = 615}, [478] = {map = 1008, boss = "Elegon"}, [213] = {map = 585},
    [442] = {boss = "Madness of Deathwing"}, [444] = {boss = "Madness of Deathwing", need = "heroic"}, [445] = {boss = "Ultraxion"},
    [363] = {need = "heroic"}, [559] = {need = "mythic"}, [954] = {map = 1712, need = "mythic"},
    [1227] = {map = 2097, need = "mythic"}, [1437] = {map = 2293, boss = "Mordretha, the Endless Empress", need = "mythic"},
    [264] = {need = "heroic"}, [410] = {need = "heroic"}, [411] = {need = "heroic"}, [883] = {boss = "Nightbane"}, 
    -- World bosses: where they stand.
    [634] = {where = "Spires of Arak", pin = {542, .37, .38}}, [533] = {pin = {507, .50, .54}}, [542] = {pin = {504, .60, .37}},
    [515] = {pin = {376, .71, .64}}, [473] = {pin = {379, .54, .63}},
  }
  -- Named after a dungeon or raid, but not a boss drop you can farm.
  local SKIP = {[1305] = true, [1309] = true, [1422] = true, [1423] = true, [1417] = true, [1445] = true, [1774] = true, [2778] = true, [2786] = true}
  local NEEDS = {heroic = {[2] = true, [5] = true, [6] = true, [15] = true}, mythic = {[8] = true, [16] = true, [23] = true}}
  -- Difficulties that keep their own lockout; the old 10 and 25 player ones share one.
  local SEPARATE = {[1] = true, [2] = true, [7] = true, [8] = true, [14] = true, [15] = true, [16] = true, [17] = true, [23] = true}
  -- World bosses that drop a mount once a week and aren't inside an instance.
  local WORLD = {shaofanger = true, galleon = true, oondasta = true, nalak = true, nalakthestormlord = true, rukhmar = true}

  -- Lockouts ---------------------------------------------------------------
  local function myKey() return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?") end
  local function readLocks()
    if not GHN.db or not UnitName("player") then return end
    local all = GHN.db.mountLocks
    if type(all) ~= "table" then all = {}; GHN.db.mountLocks = all end
    local me = {name = UnitName("player"), realm = GetRealmName(), class = select(2, UnitClass("player")),
      level = UnitLevel("player"), at = time(), locks = {}, world = {}}
    for i = 1, math.min(try(GetNumSavedInstances) or 0, 200) do
      local name, _, reset, diff, locked, extended, _, isRaid, _, diffName, total, progress, _, map = try(GetSavedInstanceInfo, i)
      if name and (locked or extended) and (reset or 0) > 0 then
        local l = {name = name, map = map, diff = diff, diffName = diffName, raid = isRaid == true,
          total = total or 0, progress = progress or 0, ends = time() + reset, dead = {}, alive = {}}
        for j = 1, math.min(l.total, 40) do
          local boss, _, dead = try(GetSavedInstanceEncounterInfo, i, j)
          if boss then l[dead and "dead" or "alive"][norm(boss)] = true end
        end
        me.locks[#me.locks + 1] = l
      end
    end
    for i = 1, math.min(try(GetNumSavedWorldBosses) or 0, 60) do
      local name, _, reset = try(GetSavedWorldBossInfo, i)
      if name and (reset or 0) > 0 then me.world[norm(name)] = time() + reset end
    end
    all[myKey()] = me
  end

  -- Mounts -----------------------------------------------------------------
  local places, byMap
  local function readPlaces()
    if places then return places end
    if GHN.JournalBusy and GHN:JournalBusy() then return nil end
    -- The Adventure Guide's list of every dungeon and raid.
    GHN:ReadInstances("a")
    local list = GHN.instanceCache and GHN.instanceCache.all
    if not list or #list == 0 then return nil end
    places, byMap = {}, {}
    for _, inst in ipairs(list) do
      local map = select(10, try(EJ_GetInstanceInfo, inst.id))
      local p = {id = inst.id, area = inst.dungeonAreaMapID, name = inst.name, raid = inst.raid, map = type(map) == "number" and map or nil, order = inst.tier or 0}
      if p.map and not byMap[p.map] then byMap[p.map] = p end
      local key = placeKey(inst.name)
      if key ~= "" and not places[key] then places[key] = p end
      local zone = p.map and placeKey(try(GetRealZoneText, p.map))
      if zone and zone ~= "" and not places[zone] then places[zone] = p end
    end
    return places
  end

  local function sourceLines(src)
    src = tostring(src or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|H[^|]+|h([^|]*)|h", "%1"):gsub("|n", "\n")
    local values = {}
    for line in src:gmatch("[^\n]+") do
      local v = line:match("^[^:]+:%s*(.-)%s*$") or line:match("^%s*(.-)%s*$")
      if v ~= "" then values[#values + 1] = v end
    end
    return values, src
  end

  function GHN:ReadMountFarms()
    local where = readPlaces()
    if not where then return nil end
    local out = {}
    for _, id in ipairs(try(C_MountJournal and C_MountJournal.GetMountIDs) or {}) do
      local name, spell, icon, _, _, kind, _, _, _, hide, collected = try(C_MountJournal.GetMountInfoByID, id)
      if name and not collected and not hide and kind == 1 and not SKIP[id] then
        local _, _, src = try(C_MountJournal.GetMountInfoExtraByID, id)
        local values, text = sourceLines(src)
        local fix = FIX[id] or {}
        local place, at = fix.map and byMap[fix.map], nil
        for i = #values, 1, -1 do
          if place then break end
          place = where[placeKey(values[i])]
          for part in values[i]:gmatch("[^,]+") do place = place or where[placeKey(part)] end
          if place then at = i end
        end
        -- The boss is the first line, unless that line is the place itself.
        local boss = fix.boss or (at == 1 and values[2] or at ~= 1 and values[1]) or nil
        if boss then boss = boss:gsub("%s*%b()", "") end
        if boss and placeKey(boss) == (place and placeKey(place.name)) then boss = nil end
        local need = fix.need
        for word, label in pairs({heroic = PLAYER_DIFFICULTY2, mythic = PLAYER_DIFFICULTY6}) do
          if not need and label and text:find(label, 1, true) then need = word end
        end
        local world = not place and boss and WORLD[norm(boss)]
        if place or world then
          out[#out + 1] = {id = id, name = name, icon = icon, source = src, boss = boss, text = text, place = place, need = need, pin = fix.pin,
            kind = world and "World" or place.raid and "Raid" or "Dungeon", where = place and place.name or fix.where or values[2] or ""}
        end
      end
    end
    local rank = {Raid = 1, World = 2, Dungeon = 3}
    table.sort(out, function(a, b)
      if a.kind ~= b.kind then return rank[a.kind] < rank[b.kind] end
      local x, y = a.place and a.place.order or 0, b.place and b.place.order or 0
      if x ~= y then return x > y end
      if a.where ~= b.where then return a.where < b.where end
      return a.name < b.name
    end)
    return out
  end

  -- "open", "done" or "part" for one mount on one character.
  function GHN:MountFarmStatus(c, m)
    local now, boss = time(), norm(m.boss)
    if m.kind == "World" then
      for name, ends in pairs(c.world or {}) do
        if ends > now and (name == boss or name:find(boss, 1, true) or boss:find(name, 1, true)) then return "done" end
      end
      return "open"
    end
    local need, beaten, seen, part = m.need and NEEDS[m.need], {}, {}, nil
    for _, l in ipairs(c.locks or {}) do
      local here = l.ends > now and (l.map and l.map == m.place.map or not l.map and placeKey(l.name) == placeKey(m.place.name))
      -- A Normal kill doesn't use up a mount that only drops on Mythic.
      if here and not (need and SEPARATE[l.diff] and not need[l.diff]) then
        local hit
        if #boss > 3 then
          for _, set in ipairs({"dead", "alive"}) do
            for name in pairs(l[set]) do
              if #name > 3 and (name == boss or name:find(boss, 1, true) or boss:find(name, 1, true)) then hit = hit or set end
            end
          end
        end
        if hit == "dead" or (not hit and l.total > 0 and l.progress >= l.total) then
          beaten[#beaten + 1] = l.diffName or "this week"
          seen[l.diff or 0] = true
          -- From Draenor on, each raid difficulty is its own try; so is each dungeon difficulty.
          local more = not need and ((m.kind == "Raid" and (m.place.order or 0) >= 6 and not (seen[14] and seen[15] and seen[16]))
            or m.kind == "Dungeon")
          if not more then return "done", table.concat(beaten, ", ") end
        elseif not hit and l.progress > 0 then
          part = "started " .. l.progress .. "/" .. l.total
        end
      end
    end
    if #beaten > 0 then return "open", table.concat(beaten, ", ") .. " done" end
    return "open", part
  end

  -- Window -----------------------------------------------------------------
  local mf
  local FILTERS = {{"All"}, {"Raid", "Raids"}, {"Dungeon", "Dungeons"}, {"World", "World bosses"}}
  local function build()
    mf = CreateFrame("Frame", "GearHunterNavigatorMountFarm", UIParent, "BackdropTemplate")
    mf:SetSize(560, 560); mf:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    mf:SetFrameStrata("FULLSCREEN_DIALOG") -- above the Navigator window
    mf:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
    mf:SetBackdropColor(0.02, 0.05, 0.09, 0.96); mf:SetBackdropBorderColor(1, 0.8, 0.25, 1)
    mf:EnableMouse(true); mf:SetMovable(true); mf:RegisterForDrag("LeftButton")
    mf:SetScript("OnDragStart", mf.StartMoving); mf:SetScript("OnDragStop", mf.StopMovingOrSizing)
    tinsert(UISpecialFrames, "GearHunterNavigatorMountFarm")
    local title = mf:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12); title:SetText("Mount Farm")
    CreateFrame("Button", nil, mf, "UIPanelCloseButton"):SetPoint("TOPRIGHT", 2, 2)
    mf.filter, mf.tabs = "All", {}
    for i, f in ipairs(FILTERS) do
      local b = CreateFrame("Button", nil, mf, "UIPanelButtonTemplate")
      b:SetSize(100, 22); b:SetPoint("TOPLEFT", 14 + (i - 1) * 104, -38); b:SetText(f[2] or f[1])
      b:SetScript("OnClick", function() mf.filter = f[1]; mf.scroll:SetVerticalScroll(0); GHN:RefreshMountFarm() end)
      mf.tabs[f[1]] = b
    end
    mf.mine = CreateFrame("CheckButton", nil, mf, "UICheckButtonTemplate")
    mf.mine:SetSize(24, 24); mf.mine:SetPoint("TOPLEFT", 12, -64)
    local ml = mf:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ml:SetPoint("LEFT", mf.mine, "RIGHT", 2, 0); ml:SetText("Only what this character can still do")
    mf.mine:SetScript("OnClick", function() mf.scroll:SetVerticalScroll(0); GHN:RefreshMountFarm() end)
    mf.head = mf:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    mf.head:SetPoint("TOPLEFT", 16, -94); mf.head:SetWidth(524); mf.head:SetJustifyH("LEFT")
    mf.scroll = CreateFrame("ScrollFrame", nil, mf, "UIPanelScrollFrameTemplate")
    mf.scroll:SetPoint("TOPLEFT", 14, -132); mf.scroll:SetPoint("BOTTOMRIGHT", -34, 14)
    mf.body = CreateFrame("Frame", nil, mf.scroll); mf.body:SetSize(506, 10); mf.scroll:SetScrollChild(mf.body)
    mf.rows = {}
    mf:Hide()
  end

  function GHN:PinMountFarm(m)
    local p = m.place
    if m.pin then return self:PlaceMapPin(m.pin[1], m.pin[2], m.pin[3], m.boss, true) end
    if not p then return self:PinMount({name = m.name, source = m.source}) end
    return self:PinInstanceEntrance({id = p.id, name = p.name, dungeonAreaMapID = p.area})
  end

  local function row(i)
    local r = mf.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, mf.body)
    r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(28, 28); r.icon:SetPoint("TOPLEFT", 2, -3)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.text:SetPoint("TOPLEFT", 38, -3); r.text:SetWidth(464); r.text:SetJustifyH("LEFT"); r.text:SetSpacing(2)
    r:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:ClearLines()
      GameTooltip:AddLine(self.m.name, 1, 0.82, 0.2)
      GameTooltip:AddLine(self.m.text, 1, 1, 1, true)
      GameTooltip:AddLine("Click to put a pin on the map and point you there.", 0.6, 0.85, 1, true)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
      local ok, msg = GHN:PinMountFarm(self.m)
      if ok then mf:Hide() end -- the map opens; don't cover it
      if msg and DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Gear Hunter:|r " .. msg) end
    end)
    mf.rows[i] = r
    return r
  end

  function GHN:RefreshMountFarm()
    if not (mf and mf:IsShown()) then return end
    for k, b in pairs(mf.tabs) do b:SetEnabled(k ~= mf.filter) end
    for _, r in ipairs(mf.rows) do r:Hide() end
    local farms = self:ReadMountFarms()
    if not farms then
      mf.head:SetText(GREY .. "Waiting for the Adventure Guide. This fills in by itself.|r")
      if not mf.waiting then
        mf.waiting = true
        C_Timer.After(3, function() mf.waiting = nil; GHN:RefreshMountFarm() end)
      end
      return
    end
    local mine, chars = myKey(), {}
    for key, c in pairs(self.db.mountLocks or {}) do chars[#chars + 1] = {key = key, c = c} end
    table.sort(chars, function(a, b)
      if (a.key == mine) ~= (b.key == mine) then return a.key == mine end
      return a.key < b.key
    end)
    local realm = GetRealmName()
    local y, n, openMine = 0, 0, 0
    for _, m in ipairs(farms) do
      if mf.filter == "All" or mf.filter == m.kind then
        local open, done, mineOpen = {}, {}, true
        for _, e in ipairs(chars) do
          local c = e.c
          local col = RAID_CLASS_COLORS and c.class and RAID_CLASS_COLORS[c.class]
          local who = (col and col.colorStr and "|c" .. col.colorStr or WHITE) .. c.name .. (c.realm ~= realm and "-" .. c.realm or "") .. "|r" ..
            ((c.level or 90) < 70 and GREY .. " (level " .. c.level .. ")|r" or "")
          local s, note = self:MountFarmStatus(c, m)
          if s == "done" then
            done[#done + 1] = who .. (note and GREY .. " (" .. note .. ")|r" or "")
            if e.key == mine then mineOpen = false end
          else
            open[#open + 1] = who .. (note and GREY .. " (" .. note .. ")|r" or "")
          end
        end
        if mineOpen then openMine = openMine + 1 end
        if mineOpen or not mf.mine:GetChecked() then
          n = n + 1
          local r = row(n)
          r.m = m
          r.icon:SetTexture(m.icon)
          r.text:SetText(GOLD .. m.name .. "|r  " .. WHITE .. (m.boss and m.boss .. ", " or "") .. m.where .. "|r" ..
            (m.need and GREY .. " (" .. (m.need == "mythic" and PLAYER_DIFFICULTY6 or PLAYER_DIFFICULTY2 or "") .. ")|r" or "") ..
            (#open > 0 and "\n" .. GREEN .. "Open:|r " .. table.concat(open, ", ") or "") ..
            (#done > 0 and "\n" .. ORANGE .. "Done:|r " .. table.concat(done, ", ") or ""))
          local h = math.max(36, r.text:GetStringHeight() + 9)
          r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetSize(504, h); r:Show()
          y = y + h
        end
      end
    end
    mf.body:SetHeight(math.max(10, y))
    mf.head:SetText(WHITE .. openMine .. (openMine == 1 and " missing mount" or " missing mounts") .. " this character can still try for.|r\n" ..
      GREY .. "Log in to your other characters once to add them. Click a mount for a map pin.|r")
  end

  function GHN:ToggleMountFarm()
    if not mf then build() end
    if mf:IsShown() then mf:Hide() return end
    if win then win:Hide() end
    mf:Show()
    if RequestRaidInfo then pcall(RequestRaidInfo) end
    self:RefreshMountFarm()
  end
  SLASH_GHMOUNTS1 = "/ghmounts"
  SlashCmdList.GHMOUNTS = function() GHN:ToggleMountFarm() end

  -- WoW answers RequestRaidInfo with UPDATE_INSTANCE_INFO; only then are the
  -- lockouts real, so that's the one place they're saved.
  local ev, asked = CreateFrame("Frame"), nil
  for _, e in ipairs({"PLAYER_ENTERING_WORLD", "UPDATE_INSTANCE_INFO", "BOSS_KILL", "ENCOUNTER_END", "NEW_MOUNT_ADDED"}) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e)
    if e == "UPDATE_INSTANCE_INFO" then
      GHN:Safe("Mount farm lockouts", readLocks)
      GHN:Safe("Mount farm", function() GHN:RefreshMountFarm() end)
    elseif e == "NEW_MOUNT_ADDED" then
      GHN:Safe("Mount farm", function() GHN:RefreshMountFarm() end)
    elseif not asked then
      asked = true
      C_Timer.After(5, function() asked = nil; if RequestRaidInfo then pcall(RequestRaidInfo) end end)
    end
  end)
end
