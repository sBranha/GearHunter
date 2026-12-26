local _, GHN = ...
-- Profession helper: for each of your professions shows
--   skill level, unspent knowledge points, concentration,
--   and the patterns/recipes you haven't learned yet with where they come
--   from (drop, vendor, quest...).
-- WoW only shares recipe lists while a profession window is open, so open
-- each profession once (press K, or click it in your spellbook) and Gear
-- Hunter remembers it. Open the helper with /ghprof or the "Professions"
-- button on the talent window (N).

local function plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local GREEN, GREY, GOLD, WHITE, ORANGE = "|cff40ff60", "|cff8a8a8a", "|cffffd040", "|cffffffff", "|cffff9933"

local function store()
  GearHunterNavigatorDB = GearHunterNavigatorDB or {}
  local db = GHN.db or GearHunterNavigatorDB
  db.professions = db.professions or {}
  local key = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
  db.professions[key] = db.professions[key] or {}
  return db.professions[key]
end

-- Read the profession window that's open right now.
local function scanOpenProfession()
  if not (C_TradeSkillUI and C_TradeSkillUI.IsTradeSkillReady and C_TradeSkillUI.IsTradeSkillReady()) then return end
  if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return end
  if C_TradeSkillUI.IsTradeSkillGuild and C_TradeSkillUI.IsTradeSkillGuild() then return end
  local base = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
  local child = C_TradeSkillUI.GetChildProfessionInfo and C_TradeSkillUI.GetChildProfessionInfo()
  if not (base and base.professionID and child and child.professionID) then return end
  local childID = child.professionID
  local rec = {
    name = plain(base.professionName) or plain(child.professionName) or "Profession",
    expansion = plain(child.expansionName) or plain(child.professionName),
    skill = plain(child.skillLevel), maxSkill = plain(child.maxSkillLevel),
    childID = childID, scanned = time(), missing = {}, known = 0, total = 0,
  }
  -- Knowledge points waiting to be spent.
  if C_ProfSpecs and C_ProfSpecs.GetCurrencyInfoForSkillLine then
    local ok, ci = pcall(C_ProfSpecs.GetCurrencyInfoForSkillLine, childID)
    if ok and ci then rec.knowledge = plain(ci.numAvailable); rec.knowledgeName = plain(ci.currencyName) end
  end
  -- Concentration.
  if C_TradeSkillUI.GetConcentrationCurrencyID and C_CurrencyInfo then
    local ok, cid = pcall(C_TradeSkillUI.GetConcentrationCurrencyID, childID)
    if ok and cid and cid > 0 then
      local info = C_CurrencyInfo.GetCurrencyInfo(cid)
      if info then rec.conc, rec.concMax = plain(info.quantity), plain(info.maxQuantity) end
    end
  end
  -- Recipes for this expansion: which ones you don't have, and where from.
  for _, recipeID in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
    local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
    if info and not info.isDummyRecipe and not info.isRecraft then
      local okL, line = pcall(C_TradeSkillUI.GetTradeSkillLineForRecipe, recipeID)
      if okL and line == childID then
        rec.total = rec.total + 1
        if info.learned then
          rec.known = rec.known + 1
        else
          local src = C_TradeSkillUI.GetRecipeSourceText and C_TradeSkillUI.GetRecipeSourceText(recipeID)
          src = src and src:gsub("|n", "  "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or nil
          table.insert(rec.missing, {name = plain(info.name) or "?", source = src})
        end
      end
    end
  end
  table.sort(rec.missing, function(a, b) return a.name < b.name end)
  store()[rec.name] = rec
  if GHN.RefreshProfessions then pcall(GHN.RefreshProfessions, GHN) end
end

-- Window ---------------------------------------------------------------------
local win
local function makeWindow()
  win = CreateFrame("Frame", "GearHunterNavigatorProfessions", UIParent, "BackdropTemplate")
  win:SetSize(520, 480)
  win:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
  win:SetFrameStrata("DIALOG")
  win:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
  win:SetBackdropColor(0.02, 0.05, 0.09, 0.96)
  win:SetBackdropBorderColor(1, 0.8, 0.25, 1)
  win:EnableMouse(true); win:SetMovable(true); win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  tinsert(UISpecialFrames, "GearHunterNavigatorProfessions")
  win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  win.title:SetPoint("TOPLEFT", 14, -12); win.title:SetText("Professions")
  win.close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  win.close:SetPoint("TOPRIGHT", 2, 2)
  win.scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
  -- Two views: the character you're on, and everyone.
  local function tab(label, x, all)
    local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    b:SetSize(130, 22); b:SetPoint("TOPLEFT", x, -38); b:SetText(label)
    b:SetScript("OnClick", function() win.showAll = all; win.scroll:SetVerticalScroll(0); GHN:RefreshProfessions() end)
    return b
  end
  win.tabMine = tab("This character", 14, false)
  win.tabAll = tab("All characters", 150, true)
  win.scroll:SetPoint("TOPLEFT", 14, -68); win.scroll:SetPoint("BOTTOMRIGHT", -32, 12)
  win.body = CreateFrame("Frame", nil, win.scroll)
  win.body:SetSize(470, 10)
  win.scroll:SetScrollChild(win.body)
  win.text = win.body:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  win.text:SetPoint("TOPLEFT"); win.text:SetWidth(470)
  win.text:SetJustifyH("LEFT"); win.text:SetJustifyV("TOP"); win.text:SetSpacing(3)
  win:Hide()
end

function GHN:RefreshProfessions()
  if not (win and win:IsShown()) then return end
  win.tabMine:SetEnabled(win.showAll == true)
  win.tabAll:SetEnabled(not win.showAll)
  if win.showAll then
    win.text:SetText(table.concat(self:AllProfessionLines(), "\n"))
    win.body:SetHeight(win.text:GetStringHeight() + 10)
    return
  end
  local lines, saved = {}, store()
  -- Is every specialization tree of this profession already full?
  local full = {}
  local week = self.db and self.db.profWeekly and self.db.profWeekly[(UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")]
  for _, l in ipairs(week and week.lines or {}) do full[l.name] = l.room and l.used and l.used >= l.room end
  local p1, p2, _, fish, cook
  if GetProfessions then p1, p2, _, fish, cook = GetProfessions() end
  local any = false
  for _, idx in ipairs({p1 or false, p2 or false, cook or false, fish or false}) do
    if idx then
      local name = plain((GetProfessionInfo(idx)))
      if name then
        any = true
        local rec = saved[name]
        lines[#lines + 1] = GOLD .. name:upper() .. "|r"
        -- Points get spent after the profession window was read, so ask again.
        if rec and rec.childID and C_ProfSpecs and C_ProfSpecs.GetCurrencyInfoForSkillLine then
          local okNow, now = pcall(C_ProfSpecs.GetCurrencyInfoForSkillLine, rec.childID)
          if okNow and type(now) == "table" and plain(now.numAvailable) then rec.knowledge = plain(now.numAvailable) end
        end
        if not rec then
          lines[#lines + 1] = "   " .. GREY .. "Open your " .. name .. " window once so I can read it.|r"
        else
          lines[#lines + 1] = "   " .. WHITE .. (rec.expansion or name) .. ":|r  skill " .. (rec.skill or "?") .. "/" .. (rec.maxSkill or "?")
          if rec.knowledge then
            lines[#lines + 1] = "   " .. (rec.knowledge > 0 and ORANGE or GREEN) .. "Knowledge points to spend: " .. rec.knowledge .. "|r" ..
              (rec.knowledge > 0 and GREY .. (full[name] and "  (extra: every tree is already full)|r" or "  (open the profession window, Specializations tab)|r") or "")
          end
          if rec.conc and rec.concMax then
            lines[#lines + 1] = "   " .. WHITE .. "Concentration: " .. rec.conc .. "/" .. rec.concMax .. "|r"
          end
          lines[#lines + 1] = "   " .. WHITE .. "Patterns known: " .. rec.known .. "/" .. rec.total .. "|r"
          -- Where to spend knowledge: which specialization unlocks the most
          -- of the patterns you're missing (read from each pattern's source).
          local specs, order = {}, {}
          for _, m in ipairs(rec.missing) do
            local src = m.source or ""
            local spec, perk, cost = src:match("Specialization:%s*(.-)%s+%-%s+(.-)%s*%((%d+)%)")
            if not spec then
              spec, perk = src:match("Specialization:%s*(.-)%s+%-%s+(.-)%s*$")
              if spec then perk = perk:gsub("%s+%u%l+:.*$", "") end
            end
            if spec then
              if not specs[spec] then specs[spec] = {count = 0, perks = {}}; order[#order + 1] = spec end
              local sp = specs[spec]
              sp.count = sp.count + 1
              local c = tonumber(cost) or 999
              if not sp.perks[perk] or sp.perks[perk] > c then sp.perks[perk] = c end
            end
          end
          if #order > 0 then
            table.sort(order, function(a, b) return specs[a].count > specs[b].count end)
            lines[#lines + 1] = "   " .. GOLD .. "Best places to spend knowledge:|r"
            for i, spec in ipairs(order) do
              if i > 4 then break end
              local perks = {}
              for perk, c in pairs(specs[spec].perks) do perks[#perks + 1] = {perk = perk, c = c} end
              table.sort(perks, function(a, b) return a.c < b.c end)
              local first = perks[1]
              lines[#lines + 1] = "      " .. (i == 1 and GREEN or WHITE) .. spec .. "|r" .. GREY .. " unlocks " .. specs[spec].count ..
                " pattern" .. (specs[spec].count > 1 and "s" or "") ..
                (first and ("; start with " .. first.perk .. (first.c < 999 and (" (" .. first.c .. " points)") or "")) or "") .. "|r"
            end
          end
          if #rec.missing > 0 then
            lines[#lines + 1] = "   " .. GOLD .. "Still to learn:|r"
            for _, m in ipairs(rec.missing) do
              lines[#lines + 1] = "      " .. WHITE .. m.name .. "|r" .. (m.source and ("  " .. GREY .. m.source .. "|r") or "")
            end
          else
            lines[#lines + 1] = "   " .. GREEN .. "You know every pattern for this expansion.|r"
          end
          lines[#lines + 1] = "   " .. GREY .. "Last checked " .. date("%b %d, %I:%M %p", rec.scanned) .. "|r"
        end
        lines[#lines + 1] = " "
      end
    end
  end
  if not any then lines[#lines + 1] = GREY .. "You don't have any professions on this character.|r" end
  win.text:SetText(table.concat(lines, "\n"))
  win.body:SetHeight(win.text:GetStringHeight() + 10)
end

function GHN:ToggleProfessions()
  if not win then makeWindow() end
  if win:IsShown() then win:Hide() return end
  win:Show()
  if self.ReadProfessionWeek then pcall(self.ReadProfessionWeek) end
  self:RefreshProfessions()
end

SLASH_GHPROF1 = "/ghprof"
SlashCmdList.GHPROF = function(msg)
  local all = type(msg) == "string" and msg:lower():match("^%s*all%s*$") ~= nil
  if all then
    if not win then makeWindow() end
    win.showAll = true
    if win:IsShown() then GHN:RefreshProfessions() return end
  end
  GHN:ToggleProfessions()
end

local f = CreateFrame("Frame")
f:RegisterEvent("TRADE_SKILL_SHOW")
f:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
f:RegisterEvent("NEW_RECIPE_LEARNED")
local pending
f:SetScript("OnEvent", function()
  if pending then return end
  pending = true
  C_Timer.After(1, function() pending = nil; pcall(scanOpenProfession) end)
end)
-- ===================================================== all characters ==
-- Every character's professions in one list: knowledge points not spent yet
-- and which of this week's knowledge is still out there. Each character is
-- read while you play it; the weekly marks clear by themselves at the reset.
do
  -- Midnight: hidden or visible quests the game marks done each week.
  -- quest = any one of these; finds = {quest, points}; treatise = one quest.
  local MIDNIGHT = {
    [171] = {id = 2906, quest = {93690}, questPts = 1, finds = {{93528, 1}, {93529, 1}}, treatise = 95127},
    [164] = {id = 2907, quest = {93691}, questPts = 2, finds = {{93530, 2}, {93531, 2}}, treatise = 95128},
    [333] = {id = 2909, quest = {93697, 93698, 93699}, questPts = 3, treatise = 95129,
      finds = {{93532, 2}, {93533, 2}, {95048, 1}, {95049, 1}, {95050, 1}, {95051, 1}, {95052, 1}, {95053, 4}}},
    [202] = {id = 2910, quest = {93692}, questPts = 1, finds = {{93534, 1}, {93535, 1}}, treatise = 95138},
    [182] = {id = 2912, quest = {93700, 93701, 93702, 93703, 93704}, questPts = 3, treatise = 95130,
      finds = {{81425, 1}, {81426, 1}, {81427, 1}, {81428, 1}, {81429, 1}, {81430, 4}}},
    [773] = {id = 2913, quest = {93693}, questPts = 4, finds = {{93536, 2}, {93537, 2}}, treatise = 95131},
    [755] = {id = 2914, quest = {93694}, questPts = 3, finds = {{93538, 2}, {93539, 2}}, treatise = 95133},
    [165] = {id = 2915, quest = {93695}, questPts = 2, finds = {{93540, 2}, {93541, 2}}, treatise = 95134},
    [186] = {id = 2916, quest = {93705, 93706, 93707, 93708, 93709}, questPts = 3, treatise = 95135,
      finds = {{88673, 1}, {88674, 1}, {88675, 1}, {88676, 1}, {88677, 1}, {88678, 3}}},
    [393] = {id = 2917, quest = {93710, 93711, 93712, 93713, 93714}, questPts = 3, treatise = 95136,
      finds = {{88534, 1}, {88549, 1}, {88537, 1}, {88536, 1}, {88530, 1}, {88529, 3}}},
    [197] = {id = 2918, quest = {93696}, questPts = 2, finds = {{93542, 2}, {93543, 2}}, treatise = 95137},
  }
  local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return plain(a) end
  end
  local function done(id) return try(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted, id) == true end

  -- Points already put into a profession's trees, and how many fit in total.
  local function trees(line)
    local config = try(C_ProfSpecs and C_ProfSpecs.GetConfigIDForSkillLine, line)
    if not config or config == 0 or not C_Traits then return nil end
    local info = try(C_Traits.GetConfigInfo, config)
    if type(info) ~= "table" or type(info.treeIDs) ~= "table" then return nil end
    local used, room = 0, 0
    for _, tree in ipairs(info.treeIDs) do
      for _, node in ipairs(try(C_Traits.GetTreeNodes, tree) or {}) do
        local n = try(C_Traits.GetNodeInfo, config, node)
        if type(n) == "table" then
          -- The first rank of every node is the free unlock, not a point.
          room = room + math.max(0, (plain(n.maxRanks) or 1) - 1)
          used = used + math.max(0, (plain(n.currentRank) or 0) - 1)
        end
      end
    end
    if room == 0 then return nil end
    return used, room
  end

  local function readMine()
    if InCombatLockdown and InCombatLockdown() then return end
    if not GHN.db or not GetProfessions then return end
    local name, realm = try(UnitName, "player"), try(GetRealmName)
    if not name or not realm then return end
    local all = GHN.db.profWeekly
    if type(all) ~= "table" then all = {}; GHN.db.profWeekly = all end
    local old = all[name .. "-" .. realm]
    local me = {name = name, realm = realm, class = plain(select(2, UnitClass("player"))), at = time(), lines = {}}
    local left = try(C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset)
    me.reset = left and left > 0 and time() + left or nil
    local first, second = GetProfessions()
    for _, index in ipairs({first or false, second or false}) do
      local title, _, _, _, _, _, base
      if index then title, _, _, _, _, _, base = GetProfessionInfo(index) end
      base = plain(base)
      local w = base and MIDNIGHT[base]
      if w then
        local used, room = trees(w.id)
        local info = try(C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID, w.id)
        local before
        for _, l in ipairs(old and old.lines or {}) do if l.base == base then before = l end end
        local skill = type(info) == "table" and plain(info.skillLevel) or 0
        local maxSkill = type(info) == "table" and plain(info.maxSkillLevel) or 0
        if skill == 0 and before then skill, maxSkill = before.skill or 0, before.maxSkill or 0 end
        if skill == 0 then
          local seen = GHN.db.professions and GHN.db.professions[name .. "-" .. realm]
          seen = seen and seen[plain(title) or ""]
          if seen then skill, maxSkill = seen.skill or 0, seen.maxSkill or 0 end
        end
        if used or skill > 0 then
          local ci = try(C_ProfSpecs and C_ProfSpecs.GetCurrencyInfoForSkillLine, w.id)
          local l = {base = base, name = plain(title) or "Profession", skill = skill, maxSkill = maxSkill,
            points = type(ci) == "table" and plain(ci.numAvailable) or 0, used = used, room = room, finds = 0}
          for _, q in ipairs(w.quest) do if done(q) then l.quest = true end end
          for _, f in ipairs(w.finds) do if done(f[1]) then l.finds = l.finds + 1; l.findPts = (l.findPts or 0) + f[2] end end
          l.treatise = done(w.treatise)
          me.lines[#me.lines + 1] = l
        end
      end
    end
    all[name .. "-" .. realm] = me
    if win and win:IsShown() then pcall(GHN.RefreshProfessions, GHN) end
  end
  GHN.ReadProfessionWeek = readMine

  -- What one saved line means right now: full = nothing left to buy.
  local function status(c, l)
    local w = MIDNIGHT[l.base]
    local fresh = c.reset and time() < c.reset
    local s = {finds = fresh and l.finds or 0, total = #w.finds, quest = fresh and l.quest or false, treatise = fresh and l.treatise or false}
    s.full = l.room and l.used and l.used >= l.room or false
    local findPts = 0
    for _, f in ipairs(w.finds) do findPts = findPts + f[2] end
    s.left = (s.quest and 0 or w.questPts) + (s.treatise and 0 or 1) + findPts - (fresh and l.findPts or 0)
    return s
  end
  GHN.ProfessionStatus = function(_, c, l) return status(c, l) end

  function GHN:AllProfessionLines()
    local out, list, mine = {}, {}, (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
    local toSpend, toFind = 0, 0
    for key, c in pairs(self.db and self.db.profWeekly or {}) do
      if type(c) == "table" and c.lines and #c.lines > 0 then
        local spend = 0
        for _, l in ipairs(c.lines) do
          local s = status(c, l)
          if not s.full then
            spend = spend + (l.points or 0)
            if s.left > 0 then toFind = toFind + 1 end
          end
        end
        toSpend = toSpend + (spend > 0 and 1 or 0)
        list[#list + 1] = {key = key, c = c, spend = spend}
      end
    end
    if #list == 0 then
      return {GREY .. "Nothing to show yet. This fills in as you log in to characters that have Midnight professions.|r"}
    end
    table.sort(list, function(a, b)
      if (a.key == mine) ~= (b.key == mine) then return a.key == mine end
      if a.spend ~= b.spend then return a.spend > b.spend end
      return a.key < b.key
    end)
    out[#out + 1] = (toSpend > 0 and ORANGE .. toSpend .. (toSpend == 1 and " character has" or " characters have") .. " knowledge points to spend.|r"
      or GREEN .. "No knowledge points waiting to be spent.|r")
    out[#out + 1] = (toFind > 0 and WHITE .. toFind .. (toFind == 1 and " profession still has" or " professions still have") .. " knowledge to get this week.|r"
      or GREEN .. "All of this week's knowledge is done.|r")
    out[#out + 1] = " "
    local _, _, realm = nil, nil, GetRealmName()
    for _, e in ipairs(list) do
      local c = e.c
      local col = RAID_CLASS_COLORS and c.class and RAID_CLASS_COLORS[c.class]
      local who = (c.name or e.key) .. (c.realm and c.realm ~= realm and ("-" .. c.realm) or "")
      out[#out + 1] = (col and col.colorStr and ("|c" .. col.colorStr) or GOLD) .. who .. "|r" .. (e.key == mine and GREY .. "  (you)|r" or "")
      for _, l in ipairs(c.lines) do
        local s = status(c, l)
        local head = "   " .. WHITE .. l.name .. "|r" .. (l.skill and l.skill > 0 and GREY .. "  " .. l.skill .. "/" .. (l.maxSkill or "?") .. "|r" or "") .. "   "
        if s.full then
          out[#out + 1] = head .. GREEN .. "Every tree is full.|r" .. (l.points > 0 and GREY .. "  " .. l.points .. " extra, nothing left to spend them on.|r" or "")
        else
          out[#out + 1] = head .. (l.points > 0 and ORANGE .. l.points .. " to spend|r" or GREY .. "0 to spend|r") ..
            (l.used and l.room and GREY .. "   (" .. l.used .. " of " .. l.room .. " used)|r" or "")
          local function mark(ok, label) return (ok and GREEN or ORANGE) .. label .. (ok and " done" or " not done") .. "|r" end
          out[#out + 1] = "      " .. mark(s.quest, "Quest") .. GREY .. ",|r " .. (s.finds >= s.total and GREEN or ORANGE) .. "finds " .. s.finds .. "/" .. s.total .. "|r" ..
            GREY .. ",|r " .. mark(s.treatise, "treatise") .. (s.left > 0 and GREY .. "   (" .. s.left .. " points left)|r" or "")
        end
      end
      out[#out + 1] = " "
    end
    out[#out + 1] = GREY .. "Quest: from the Artisan's Consortium or your trainer in Silvermoon, once a week.|r"
    out[#out + 1] = GREY .. "Finds: drop from treasures, or while gathering and disenchanting.|r"
    out[#out + 1] = GREY .. "Treatise: made by Inscription. Buy one or place a crafting order.|r"
    return out
  end

  local waiting
  local ev = CreateFrame("Frame")
  for _, e in ipairs({"PLAYER_ENTERING_WORLD", "QUEST_TURNED_IN", "SKILL_LINES_CHANGED", "TRAIT_CONFIG_UPDATED", "CURRENCY_DISPLAY_UPDATE",
    "BAG_UPDATE_DELAYED", "TRADE_SKILL_SHOW", "PLAYER_REGEN_ENABLED"}) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e)
    if waiting then return end
    waiting = true
    C_Timer.After(e == "PLAYER_ENTERING_WORLD" and 6 or 3, function() waiting = nil; GHN:Safe("Professions, all characters", readMine) end)
  end)
end
