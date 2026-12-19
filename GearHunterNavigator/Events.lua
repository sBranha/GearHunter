local ADDON, GHN = ...
-- Holiday and world events. What's on comes from WoW's own in-game calendar,
-- so every holiday, Darkmoon Faire, Timewalking week and bonus event shows up
-- by itself. Where AllTheThings has map spots for an event (Data/Holidays.lua),
-- its NPCs, vendors and quests are listed and pinned on the world map while
-- the event is running.

local function plain(v)
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(fn, ...)
  if ok then return a, b, c, d end
end
local function norm(s) return type(s) == "string" and s:lower():gsub("[^%w]", "") or "" end

-- Calendar title -> Data/Holidays.lua key.
local dataKeyCache = {}
local function dataKeyFor(title)
  if dataKeyCache[title] ~= nil then return dataKeyCache[title] or nil end
  local t, best = norm(title), false
  for key in pairs(GHN.HolidayLocations or {}) do
    local k = norm(key)
    if t:find(k, 1, true) or k:find(t, 1, true) then best = key; break end
  end
  if not best then
    if t:find("timewalking", 1, true) then best = "Timewalking"
    elseif t:find("winterveil", 1, true) then best = "Feast of Winter Veil"
    elseif t:find("anniversary", 1, true) then best = "WoW Anniversary"
    elseif t:find("fishingderby", 1, true) then best = "Kalu'ak Fishing Derby" end
    if best and not (GHN.HolidayLocations or {})[best] then best = false end
  end
  dataKeyCache[title] = best
  return best or nil
end

local function stamp(t)
  if type(t) ~= "table" then return nil end
  local y, m, d = plain(t.year), plain(t.month), plain(t.monthDay)
  if not (y and m and d) then return nil end
  return time({year = y, month = m, day = d, hour = plain(t.hour) or 0, min = plain(t.minute) or 0})
end

local opened = false
local active, activeAt = nil, 0
-- Events running today (and starting within a week), from the in-game calendar.
function GHN:ReadCalendarEvents()
  if not (C_Calendar and C_Calendar.GetNumDayEvents and C_Calendar.GetDayEvent) then return {} end
  local now = GetTime and GetTime() or 0
  if active and now - activeAt < 60 then return active end
  if not opened and C_Calendar.OpenCalendar then call(C_Calendar.OpenCalendar); opened = true end
  local cur = call(C_Calendar.GetCurrentCalendarTime) or call(C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime)
  if type(cur) ~= "table" then return {} end
  -- Make sure offset 0 is this month (another addon or the calendar window
  -- may have moved it). Skip while the calendar is open so it doesn't jump.
  if C_Calendar.SetAbsMonth and not (CalendarFrame and CalendarFrame:IsShown()) then
    call(C_Calendar.SetAbsMonth, cur.month, cur.year)
  end
  local nowStamp = time()
  local list, seen = {}, {}
  local daysInMonth = call(C_Calendar.GetMonthInfo, 0)
  daysInMonth = type(daysInMonth) == "table" and daysInMonth.numDays or 31
  for offset = 0, 7 do
    local month, day = 0, cur.monthDay + offset
    if day > daysInMonth then month, day = 1, day - daysInMonth end
    local n = call(C_Calendar.GetNumDayEvents, month, day) or 0
    for i = 1, n do
      local e = call(C_Calendar.GetDayEvent, month, day, i)
      local title = e and plain(e.title)
      if type(title) == "string" and title ~= "" and plain(e.calendarType) == "HOLIDAY" and not seen[title] then
        local startsAt, endsAt = stamp(e.startTime), stamp(e.endTime)
        if endsAt and endsAt > nowStamp then
          seen[title] = true
          local info = call(C_Calendar.GetHolidayInfo, month, day, i)
          list[#list + 1] = {
            id = title, name = title, startsAt = startsAt, endsAt = endsAt,
            running = (not startsAt) or startsAt <= nowStamp,
            description = type(info) == "table" and plain(info.description) or nil,
            dataKey = dataKeyFor(title),
          }
        end
      end
    end
  end
  table.sort(list, function(a, b)
    if a.running ~= b.running then return a.running end
    return (a.endsAt or 0) < (b.endsAt or 0)
  end)
  active, activeAt = list, now
  return list
end

local function timeLeft(secs)
  if not secs then return "?" end
  secs = math.max(0, secs)
  local d, h = math.floor(secs / 86400), math.floor(secs % 86400 / 3600)
  if d > 0 then return d .. "d " .. h .. "h" end
  local m = math.floor(secs % 3600 / 60)
  return h .. "h " .. m .. "m"
end
GHN.EventTimeLeft = timeLeft

-- Spots for one event: {kind, id, mapID, x, y, name, daily}.
function GHN:EventSpots(event)
  local data = event and event.dataKey and (self.HolidayLocations or {})[event.dataKey]
  return type(data) == "table" and data or {}
end

local function mapName(id)
  local info = C_Map and call(C_Map.GetMapInfo, id)
  return info and plain(info.name) or ("map " .. tostring(id))
end

-- Rows for the Events page.
function GHN:ReadEvents(search)
  local q = norm(search or "")
  local out = {}
  for _, e in ipairs(self:ReadCalendarEvents()) do
    if q == "" or norm(e.name):find(q, 1, true) then out[#out + 1] = e end
  end
  local info = nil
  if not (C_Calendar and C_Calendar.GetNumDayEvents) then info = "The in-game calendar isn't available on this client." end
  if #out == 0 and not info then info = "No events found in the calendar right now. Open the calendar once and press REFRESH." end
  return out, info
end

function GHN:EventDetail(e)
  local now = time()
  local lines = {e.name}
  if e.running then lines[#lines + 1] = "On now  |  ends in " .. timeLeft((e.endsAt or now) - now)
  else lines[#lines + 1] = "Starts in " .. timeLeft((e.startsAt or now) - now) end
  if e.description and e.description ~= "" then
    local d = e.description:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if #d > 220 then d = d:sub(1, 217) .. "..." end
    lines[#lines + 1] = ""; lines[#lines + 1] = d
  end
  local spots = self:EventSpots(e)
  if #spots == 0 then
    lines[#lines + 1] = ""; lines[#lines + 1] = "No map spots on file for this event."
    return table.concat(lines, "\n")
  end
  local dailies, npcs, seenD, seenN = {}, {}, {}, {}
  for _, s in ipairs(spots) do
    if s[1] == "q" and s[7] == 1 and not seenD[s[6]] then
      seenD[s[6]] = true
      local done = C_QuestLog and call(C_QuestLog.IsQuestFlaggedCompleted, s[2]) == true
      dailies[#dailies + 1] = (done and "[Done] " or "[ ] ") .. s[6]
    elseif s[1] == "n" and not seenN[s[6]] then
      seenN[s[6]] = true
      npcs[#npcs + 1] = s[6]:gsub("%s*<.->", "") .. " (" .. mapName(s[3]) .. ")"
    end
  end
  if #dailies > 0 then
    lines[#lines + 1] = ""; lines[#lines + 1] = "DAILIES:"
    for i = 1, math.min(#dailies, 6) do lines[#lines + 1] = dailies[i] end
    if #dailies > 6 then lines[#lines + 1] = "...and " .. (#dailies - 6) .. " more" end
  end
  if #npcs > 0 then
    lines[#lines + 1] = ""; lines[#lines + 1] = "NPCS AND VENDORS:"
    for i = 1, math.min(#npcs, 5) do lines[#lines + 1] = npcs[i] end
    if #npcs > 5 then lines[#lines + 1] = "...and " .. (#npcs - 5) .. " more" end
  end
  lines[#lines + 1] = ""; lines[#lines + 1] = "PIN NEAREST puts a map pin on the closest one. Spots also show on the world map while it's on."
  return table.concat(lines, "\n")
end

-- Pin the closest spot for an event: same map first, then same continent,
-- then anywhere (a vendor before a quest).
function GHN:PinEventNearest(e)
  local spots = self:EventSpots(e)
  if #spots == 0 then return false, "No map spots on file for this event." end
  local here = C_Map and call(C_Map.GetBestMapForUnit, "player")
  local pos = here and call(C_Map.GetPlayerMapPosition, here, "player")
  local px, py
  if pos and pos.GetXY then px, py = pos:GetXY() end
  px, py = plain(px), plain(py)
  local function continent(id)
    local guard, info = 0, C_Map and call(C_Map.GetMapInfo, id)
    while info and guard < 6 do
      if plain(info.mapType) == 2 then return info.mapID end
      info = plain(info.parentMapID) and call(C_Map.GetMapInfo, info.parentMapID) or nil
      guard = guard + 1
    end
  end
  local myCont = here and continent(here)
  local best, bestScore
  for _, s in ipairs(spots) do
    local score = s[1] == "n" and 0 or 5
    if s[3] == here and px then score = score + ((s[4] / 100 - px) ^ 2 + (s[5] / 100 - py) ^ 2)
    elseif myCont and continent(s[3]) == myCont then score = score + 100
    else score = score + 1000 end
    if not bestScore or score < bestScore then best, bestScore = s, score end
  end
  if not (best and self.PlaceMapPin) then return false, "Couldn't place a pin." end
  local ok, text = self:PlaceMapPin(best[3], best[4] / 100, best[5] / 100, best[6]:gsub("%s*<.->", ""), false)
  return ok, text or ("Map pin set on " .. best[6] .. " in " .. mapName(best[3]) .. ".")
end

-- World map: running events add their spots (NPCs as Vendors, quests as Quests).
local byMap, byMapAt = nil, 0
local function eventRecords(mapID)
  local now = GetTime and GetTime() or 0
  if not byMap or now - byMapAt > 60 then
    -- Build into a local: reading the calendar can fire its update event
    -- right away, which clears byMap mid-build.
    local built = {}
    local events = GHN:ReadCalendarEvents()
    for _, e in ipairs(events) do
      if e.running then
        local short = e.name:gsub("^Feast of ", "")
        for _, s in ipairs(GHN:EventSpots(e)) do
          if s[1] ~= "o" then
            local list = built[s[3]] or {}
            built[s[3]] = list
            list[#list + 1] = {
              id = ("event:%s:%s:%d:%d:%.1f:%.1f"):format(norm(e.name), s[1], s[2], s[3], s[4], s[5]),
              mapID = s[3], x = s[4], y = s[5], name = short .. ": " .. s[6]:gsub("%s*<.->", ""),
              category = s[1] == "q" and "Quest" or "Vendor",
              questID = s[1] == "q" and s[2] or nil,
              source = "AllTheThings (MIT) holiday data",
              description = e.name .. (s[7] == 1 and " daily quest." or " event spot."),
            }
          end
        end
      end
    end
    byMap, byMapAt = built, now
  end
  return byMap and byMap[mapID]
end
local baseZone = GHN.GetZoneDiscoveries
if baseZone then
  function GHN:GetZoneDiscoveries(mapID)
    local items = baseZone(self, mapID)
    local extra = eventRecords(mapID)
    if extra then
      local copy = {}
      for i, r in ipairs(items) do copy[i] = r end
      for _, r in ipairs(extra) do copy[#copy + 1] = r end
      return copy
    end
    return items
  end
end

function GHN:RefreshEvents() active, byMap = nil, nil end

SLASH_GHEVENTS1 = "/ghevents"
SlashCmdList.GHEVENTS = function(msg)
  local say = function(t) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r " .. t) end end
  active = nil
  local list = GHN:ReadCalendarEvents()
  if #list == 0 then say("No events found in the calendar right now."); return end
  local now = time()
  for _, e in ipairs(list) do
    say((e.running and "|cff66ff66On now|r " or "|cffffd200Soon|r ") .. e.name .. "  " ..
      (e.running and ("ends in " .. timeLeft((e.endsAt or now) - now)) or ("starts in " .. timeLeft((e.startsAt or now) - now))))
  end
  if type(msg) == "string" and msg:lower():find("pin") then
    for _, e in ipairs(list) do
      if e.running and #GHN:EventSpots(e) > 0 then
        local _, text = GHN:PinEventNearest(e); say(text); break
      end
    end
  end
end

local f = CreateFrame("Frame")
f:RegisterEvent("CALENDAR_UPDATE_EVENT_LIST")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_ENTERING_WORLD" then
    if C_Timer and C_Timer.After then
      C_Timer.After(10, function() if not opened and C_Calendar and C_Calendar.OpenCalendar then call(C_Calendar.OpenCalendar); opened = true end end)
    end
    return
  end
  active, byMap = nil, nil
  if GHN.db and GHN.db.tab == "Events" and GHN.frame and GHN.frame:IsShown() and GHN.RefreshProgressPage then
    pcall(GHN.RefreshProgressPage, GHN)
  end
end)
