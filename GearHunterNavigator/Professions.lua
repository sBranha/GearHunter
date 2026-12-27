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
    childID = childID, scanned = time(), missing = {}, knows = {}, known = 0, total = 0,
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
        -- For the leveling plan: when it stops giving points, and whether the
        -- first one is still to be made (1) or already done (0).
        local gray = plain(info.maxTrivialLevel)
        if gray and gray > 0 and GHN.db then
          GHN.db.skillGray = type(GHN.db.skillGray) == "table" and GHN.db.skillGray or {}
          GHN.db.skillGray[recipeID] = gray
        end
        if info.learned then rec.knows[recipeID] = plain(info.firstCraft) and 1 or 0 end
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
  if GHN.RefreshLevel then pcall(GHN.RefreshLevel, GHN) end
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
  local lv = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  lv:SetSize(150, 22); lv:SetPoint("TOPLEFT", 334, -38); lv:SetText("Level a profession")
  lv:SetScript("OnClick", function() win:Hide(); GHN:ToggleLevel() end)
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

-- ============================================================ wanted ==
-- Someone in trade chat is looking for something you could make: say who's
-- asking, which profession makes it, and which of your characters can.
-- /ghwanted shows the last ones again, on any character.
do
  -- {recipe group, profession, "itemIDs=Name;..."}. Read from the game itself.
  local RECIPES = {
    {2437, 164, "252397=Brennadam Grinder;252399=Stormsong Stove;283303=Nomad's Steel Forge"},
    {2454, 164, "247922=Suramar Fence;247909=Suramar Fencepost;245408=Tauren Soup Pot;282124=Gleaming Lightforge"},
    {2472, 164, "245600=Frostwall Forge;245436=Blackrock Weapon Rack"},
    {2473, 164, "247752=Pandaren Fireplace;247661=Pandaren Signal Brazier"},
    {2474, 164, "257042=Gilnean Pitchfork;257409=Standing Smoke Lamp"},
    {2475, 164, "257040=Dalaran Runic Anvil;264710=Dalaran Sun Sconce;264676=Dalaran Sewer Gate"},
    {2476, 164, "257035=Bronze Banner of the Exiled;257039=Draenei Crystal Forge;257036=Draenei Smith's Anvil"},
    {2477, 164, "246111=Shadowforge Sconce;246489=Steel Ironforge Emblem"},
    {2478, 171, "257046=Boralus Bottle Lamp;257047=Zandalari Bottle Shipment"},
    {2479, 171, "257045=Starry Scrying Pool;256680=Arcan'dor Cutting Fountain"},
    {2480, 171, "244318=Wine Barrel;257044=Orcish Felblood Cauldron"},
    {2481, 171, "257043=Pandaren Alchemist's Retort;258214=Pandaren Alchemist's Kit"},
    {2482, 171, "245517=Gilnean Cauldron;257694=Gilnean Green Potion"},
    {2483, 171, "258212=San'layn Blood Orb;258213=Icecrown Plague Canister"},
    {2484, 171, "264705=Glazed Sin'dorei Vial;264709=Stranglekelp Sack;264706=Shadow Council Torch;264900=Arakkoan Alchemist's Bottle;264899=Arakkoan Alchemist's Concoction"},
    {2485, 171, "257041=Stoppered Black Potion;257100=Apothecary's Worktable"},
    {2486, 333, "258559=Tidesage's Totem;258560=Drust Enchanter's Rod"},
    {2487, 333, "247923=Suramar Containment Cell;256681=Nightspire Fountain;282140=Shimmering Lightforged Canister"},
    {2488, 333, "245601=Ancestral Signal Brazier;251655=Draenethyst String Lights"},
    {2489, 333, "257097=Intense Mogu Brazier;257096=Pandaren Table Lamp"},
    {2491, 333, "257095=Twilight Fire Canister;257404=Pyrewood Glass Bottle"},
    {2492, 333, "257094=Mark of the Mages' Eye;257101=Stampwhistle's Postal Portal"},
    {2493, 333, "257037=Draenei Holo-Dais;257038=Draenei Holo-Path;257093=Aldor Stellar Console;265331=Draenei Holo-Junction"},
    {2494, 333, "253250=Tirisfal Hollow Campfire;263027=Darkmaster's Mystical Brazier"},
    {2499, 202, "246604=Deactivated Atomic Recalibrator;246486=Gnomish Tesla Mega-Coil;246500=Mechagon Miniature Artificial Sun;283291=Nomad's Campfire Grill"},
    {2500, 202, "258226=Dalaran Auto-Hammer;258225=Failed Failure Detection Pylon;282144=Lightforged Recall Beacon"},
    {2501, 202, "251482=Draenei Stargazer's Telescope;244314=Frostwall Architect's Table"},
    {2502, 202, "247733=Halfhill Cookpot;258216=Reconstructed Mogu Lightning Drill"},
    {2503, 202, "245602=Gilnean Problem Solver;257689=Small Gilnean Windmill"},
    {2504, 202, "264711=Joybuzz's Joyful Wall of Trains;264708=Home Defense Gadget;264707=Resizable All-Purpose Gear"},
    {2505, 202, "258194=Tempest Keep Cryo-Pod;258193=Draenei Holo-Projector Pedestal;258196=Draenei Transmitter"},
    {2506, 202, "246700=Gnomish Steam-Powered Bed;246410=Dark Iron Table Saw"},
    {2507, 773, "245416=Zuldazar Fencepost;245415=Zuldazar Fence;245499=Gilded Zandalari Table;252035=Boralus Barrel;252389=Proudmoore Shipping Crate;252401=Boralus Bookshelf;283321=Closed Vulpera Scroll"},
    {2508, 773, "245459=Tauren Storage Chest;247916=Covered Square Suramar Table;247918=Nightborne Jeweler's Table;247925=Suramar Storage Crate;245396=Suramar Dresser;258224=Dalaran Display Shelves;282132=Eredath Artisan's Workbench;284644=Arcanist's Research Board"},
    {2509, 773, "245534=Frostwall Elevated Brazier;244319=Wooden Shipping Crate;244317=Orcish Banded Barrel;244313=Orcish Fence;245441=Orcish Fencepost"},
    {2510, 773, "247731=Hanging Paper Lanterns;245514=Pandaren Wooden Table;245513=Square Pandaren Table;247735=Lucky Traveler's Bench;247669=Lorewalker's Bookcase"},
    {2511, 773, "245621=Gilnean Wooden Table;245623=Gilnean Rocking Chair;245622=Gilnean Wall Shelf;257696=Gilnean Map;257695=Gilnean Postbox"},
    {2512, 773, "258203=Silver Dalaran Bench;258210=Dalaran Street Sign;258207=Dalaran Scholar's Bookcase;258209=Kirin Tor Crate;258204=Dalaran Post"},
    {2513, 773, "258199=Aldor Bookcase;258198=Gilded Draenei Round Table;258215=Halaa Bench;258197=Crystal Signpost;258192=Talon King's Totem"},
    {2514, 773, "245503=Brill Coffin Lid;245502=Brill Coffin;246420=Kharanos Bookcase;246423=Wooden Ironforge Table;258289=Thunder Bluff Totem"},
    {2517, 755, "245414=Zandalari Skullfire Lamp;245496=Small Mask of Bwonsamdi, Loa of Graves"},
    {2518, 755, "245557=Shaded Suramar Window;258227=Suramar Jeweler's Assortment;282126=Hanging Argunite Lamp"},
    {2519, 755, "251495=Draenic Basin;251550=Draenethyst Sconce"},
    {2520, 755, "247736=Jade Temple Dragon Fountain;245509=Pandaren Stone Wall;247728=Pandaren Stone Post"},
    {2521, 755, "249143=Smoke Sconce;257406=Smoke Lamp"},
    {2522, 755, "258211=Kirin Tor Glass Table;258208=Kirin Tor Sun Chandelier"},
    {2523, 755, "258201=Shattrath Lamppost;258200=Shattrath Sconce;262347=Draenei Crystal Chandelier"},
    {2524, 755, "246488=Ironforge Chandelier;246413=Blackrock Lamppost"},
    {2525, 165, "245412=Zandalari Ritual Drum;258558=Sandfury Diplomat's Banner"},
    {2526, 165, "245406=Tauren Leather Fence;245407=Tauren Fencepost;257400=Highmountain Tanner's Frame"},
    {2527, 165, "245432=Blackrock Bunkbed;244323=Orcish Sleeping Cot"},
    {2528, 165, "247856=Serenity Peak Tent;247767=Wise Pandaren's Bed"},
    {2529, 165, "257806=Scaled Twilight Mosaic;264712=Gilnean Spare Saddle;264677=Rolled Scarab Rug"},
    {2530, 165, "258205=Wolvar Postbag;257693=Snowfall Tribe Scare-Totem"},
    {2531, 165, "258191=Arakkoa Decoy Scarecrow;258190=Outland Mag'har Banner"},
    {2532, 165, "242948=Loch Modan Bearskin Rug;257725=Camp Narache Rug"},
    {2533, 197, "243101=Red Dazar'alor Rug;245418=Zanchuli Tapestry;283299=Round Nomad's Cushion"},
    {2534, 197, "248010=Shal'dorei Open-Air Tent;247920=Circular Shal'dorei Rug;258557=Beloved Raptor Plushie;282158=Decorative Lightweave Bolt"},
    {2535, 197, "251546=Argussian Circular Rug;245421=Karabor Bed;258303=Beloved Elekk Plushie;284238=Beloved Murloc Plushie"},
    {2536, 197, "247738=Pandaren Meander Rug;258302=Pandaren Fishing Net"},
    {2537, 197, "245618=Surwich Expedition Tent;257402=\"Unity of Thorns\" Tapestry"},
    {2538, 197, "258206=Gilded Dalaran Banner;258298=Kirin Tor Skyline Banner"},
    {2539, 197, "258202=Grand Drape of the Exiles;258195=Draenei Weaver's Loom"},
    {2540, 197, "243336=Elder Rise Rug;246685=Dwarven District Banner;284246=Beloved Plush Doll"},
    {2541, 185, "245484=Boralus-Style Lobster Platter"},
    {2543, 185, "245428=Hungry Human's Platter"},
    {2544, 185, "247220=Mushan Dumpling Stack"},
    {2750, 171, "257050=Veil-Secured Animacone;257051=Sintallow Candles;284552=Venthyr Alchemy Rack"},
    {2751, 164, "257049=Bejeweled Venthyr Chalice;257048=Aspirant's Meditation Pool;283260=Anima-Powered Anvil"},
    {2752, 185, "246705=Caramel Mint Noodle Dish"},
    {2753, 333, "257098=Venthyr Anima Bottle;258237=Ardenweald Lamppost"},
    {2755, 202, "258240=Kyrian Anima Barrel;258252=Cartel Xy Capture Crate"},
    {2756, 773, "258244=Broker's Hex Table;258250=Cartel Ta Bookcase;258245=Ardenweald Hanging Baskets;258235=Aspiring Soul's Chair;258247=Large Revendreth Storage Crate;258239=Tome of Maldraxxian Rituals;258242=Hollow Night Fae Shrine;283301=Fae Moonbough Scroll;284504=Levitating Lich Library"},
    {2757, 755, "262663=Kyrian Floating Lamp;260699=Maldraxxian Runic Tablet"},
    {2758, 165, "258248=Margrave's Stitched Leather Rug;258238=Maldraxxian Crate"},
    {2759, 197, "258561=Kyrian Aspirant's Rolled Cushion;264713=Heart of the Forest Banner;264678=Aspirant's Ringed Banner"},
    {2822, 164, "211567=Draconic Combatant's Draconium Greaves;211568=Draconic Combatant's Draconium Pauldrons;211566=Draconic Combatant's Draconium Helm;211569=Draconic Combatant's Draconium Waistguard;211563=Draconic Combatant's Draconium Breastplate;210646=Flourishing Dream Helm;211565=Draconic Combatant's Draconium Gauntlets;211570=Draconic Combatant's Draconium Armguards;211564=Draconic Combatant's Draconium Sabatons;256430=Valdrakken Hanging Cauldron;256427=Wingrest Signal Brazier"},
    {2823, 171, "257052=Dragon's Elixir Bottle;248111=Verdant Valdrakken Vase"},
    {2824, 185, "247224=Valdrakken Blossomfruit Platter;247225=Bruffalon Rib Platter;247222=Drake Kebab Platter"},
    {2825, 333, "256171=Five Flights' Grimoire;256170=Draconic Scribe's Basin"},
    {2827, 202, "248113=Thaldraszus Telescope;258253=Titanic Tyrhold Fountain"},
    {2828, 773, "211607=Draconic Combatant's Insignia of Alacrity;211606=Draconic Combatant's Medallion;211608=Draconic Combatant's Emblem;248118=Literature of the Blue Dragonflight;248120=Literature of the Red Dragonflight;248119=Literature of the Green Dragonflight;248106=Valdrakken Banded Barrel;248107=Valdrakken Storage Crate;248108=Long Valdrakken Storage Crate;264679=Valdrakken Wall Shelf"},
    {2829, 755, "248654=Valdrakken Gilded Throne;248109=Valdrakken Fence;248110=Valdrakken Fencepost"},
    {2830, 165, "211542=Draconic Combatant's Resilient Belt;211545=Draconic Combatant's Resilient Wristwraps;211538=Draconic Combatant's Resilient Boots;211540=Draconic Combatant's Resilient Mask;211549=Draconic Combatant's Adamant Epaulets;211550=Draconic Combatant's Adamant Girdle;211547=Draconic Combatant's Adamant Chainmail;211541=Draconic Combatant's Resilient Shoulderpads;211546=Draconic Combatant's Adamant Treads;211553=Draconic Combatant's Adamant Cuffs;211548=Draconic Combatant's Adamant Cowl;211551=Draconic Combatant's Adamant Leggings;211544=Draconic Combatant's Resilient Gloves;211552=Draconic Combatant's Adamant Gauntlets;211543=Draconic Combatant's Resilient Trousers;211539=Draconic Combatant's Resilient Chestpiece;248114=Draconic Nesting Bed;248657=Valdrakken Market Tent;284240=Beloved Ottuk Plushie;284242=Beloved Ottuuuuuuk Plushie"},
    {2831, 197, "248121=Draconic Circular Rug;257053=Tapestry of the Five Flights;284244=Lillistrasza's Lucky Duck Plushie"},
    {2871, 171, "244835+244838+244839=Invigorating Healing Potion;248331+248585+248586=Umbral Essentia;252758=Boulder Springs Hot Tub;257102=Nerubian Alchemist's Retort"},
    {2872, 164, "222448=Charged Halberd;222468=Ironclaw Great Mace;225373=Algari Competitor's Shield;222466=Ironclaw Sword;222477=Dredger's Plate Vambraces;222447=Charged Claymore;222471=Dredger's Plate Sabatons;222443=Everforged Greataxe;222441=Everforged Warglaive;222437=Everforged Gauntlets;222463=Siphoning Stiletto;222478=Dredger's Developed Pauldrons;217144=Algari Competitor's Plate Sabatons;222431=Everforged Greatbelt;222470=Ironclaw Great Axe;225375=Algari Competitor's Skewer;222474=Dredger's Developed Defender;217148=Algari Competitor's Plate Pauldrons;217146=Algari Competitor's Plate Helm;222442=Everforged Mace;222473=Dredger's Developed Greatbelt;222450=Charged Invoker;222472=Dredger's Plate Breastplate;217149=Algari Competitor's Plate Waistguard;222459=Beledar's Bulwark;222440=Everforged Longsword;222446=Charged Facesmasher;222475=Dredger's Developed Helm;222465=Ironclaw Dirk;222451=Charged Slicer;222444=Charged Hexsword;225367=Algari Competitor's Dagger;222449=Charged Crusher;217147=Algari Competitor's Plate Greaves;222429=Everforged Sabatons;217145=Algari Competitor's Plate Gauntlets;222435=Everforged Vambraces;222467=Ironclaw Knuckles;222433=Everforged Helm;222432=Everforged Defender;222436=Everforged Pauldrons;225377=Algari Competitor's Sword;225371=Algari Competitor's Scepter;222476=Dredger's Developed Legplates;225376=Algari Competitor's Greatsword;222439=Everforged Dagger;225374=Algari Competitor's Axe;217143=Algari Competitor's Plate Breastplate;222445=Charged Runeaxe;222464=Ironclaw Stiletto;225366=Algari Competitor's Pickaxe;217150=Algari Competitor's Plate Armguards;222479=Dredger's Developed Gauntlets;222469=Ironclaw Axe;222438=Everforged Stabber;222430=Everforged Breastplate;222434=Everforged Legplates;222458=Sanctified Steps;245312=Rusting Bolted Bench;245323=Shredderwheel Storage Chest"},
    {2873, 185, "235805=Authentic Undermine Clam Chowder;239170=Dornic Mine and Cheese Platter;246709=Earthen Hospitality Cheese-Like Brick;246708=Dornic Sliced Mineloaf;245326=Kaheti Predator's Assortment"},
    {2874, 333, "249706+249707+249708=Gleeful Glamour - Ethereal;253171=Replica Awakening Machine Stasis Pod;253039=Dornogal Hanging Sconce"},
    {2875, 202, "232985=22H Slicks;246066=Schmancy Goblin String Lights;253252=Replica Rumbling Wastes Drill Pod"},
    {2878, 773, "222566=Vagabond's Torch;219931=Algari Competitor's Medallion;225369=Algari Competitor's Staff;222565=Inquisitor's Torch;219933=Algari Competitor's Emblem;222570=Inquisitor's Baton;222567=Vagabond's Careful Crutch;222568=Vagabond's Bounding Baton;225372=Algari Competitor's Lamp;225368=Algari Competitor's Pillar;219932=Algari Competitor's Insignia of Alacrity;222569=Inquisitor's Crutch;234248=Glyph of the Twilight Pistol Shot;234247=Glyph of the Gilded Pistol Shot;234246=Glyph of the Admiral's Pistol Shot;234245=Glyph of the Ashvane Pistol Shot;243051=Glyph of the Strix;243821+243822+243823=Contract: The K'aresh Trust;244147+244148+244149=Vantus Rune: Manaforge Omega;246809=Inspired Writer's Quill;249700=Deal: Cartel Zo;249702=Deal: Cartel Ba;249704=Deal: Cartel Om;253167=Forgeground Market Bins;253022=Dornogal Bookcase;253169=Meadery Storage Chest;253036=Freywold Table;253164=Algari Fence;253165=Algari Fencepost"},
    {2879, 755, "235712=Void-Crystal Panther;245559=Octagonal Ochre Window;253253=Gundargaz Candelabra"},
    {2880, 165, "217137=Algari Competitor's Chain Epaulets;217129=Algari Competitor's Leather Shoulderpads;219337=Glyph-Etched Guise;217128=Algari Competitor's Leather Mask;219329=Rune-Branded Hood;219331=Rune-Branded Waistband;217138=Algari Competitor's Chain Girdle;219479=Spelunker's Practiced Britches;219477=Spelunker's Practiced Shoulders;219492=Sanctified Torchbearer's Grips;219472=Spelunker's Leather Jerkin;217141=Algari Competitor's Chain Cuffs;217133=Algari Competitor's Leather Wristwraps;219336=Glyph-Etched Breastplate;219328=Rune-Branded Tunic;219481=Tracker's Toughened Headgear;219484=Tracker's Toughened Links;219335=Glyph-Etched Stompers;219507=Smoldering Pollen Hauberk;219478=Spelunker's Practiced Mitts;219513=Roiling Thunderstrike Talons;219474=Tracker's Chitin Cuffs;219485=Tracker's Toughened Girdle;219480=Spelunker's Practiced Sash;217139=Algari Competitor's Chain Leggings;217131=Algari Competitor's Leather Trousers;219333=Rune-Branded Grasps;217136=Algari Competitor's Chain Cowl;219509=Busy Bee's Buckle;219482=Tracker's Toughened Shoulderguards;219332=Rune-Branded Legwraps;219471=Spelunker's Leather Bands;219338=Glyph-Etched Epaulets;219483=Tracker's Toughened Handguards;217135=Algari Competitor's Chain Chainmail;219342=Glyph-Etched Vambraces;219473=Tracker's Chitin Galoshes;217132=Algari Competitor's Leather Gloves;219511=Rook Feather Wristwraps;219470=Spelunker's Leather Footpads;219340=Glyph-Etched Cuisses;219327=Rune-Branded Kickers;219475=Tracker's Chitin Hauberk;217134=Algari Competitor's Chain Treads;219339=Glyph-Etched Binding;219341=Glyph-Etched Gauntlets;217126=Algari Competitor's Leather Boots;217127=Algari Competitor's Leather Chestpiece;217130=Algari Competitor's Leather Belt;219476=Spelunker's Practiced Hat;219512=Weathered Stormfront Vest;219330=Rune-Branded Mantle;219508=Reinforced Setae Flyers;219489=Waders of the Unifying Flame;219334=Rune-Branded Armbands;217140=Algari Competitor's Chain Gauntlets;219501=Vambraces of Deepening Darkness;219502=Adrenal Surge Clasp;235335+235337+235336=Charged Armor Kit;243327=Zhevra-Stripe Rug;239214=Well-Lit Incontinental Couch"},
    {2883, 197, "238046=Pure Energizing Fiber;238044=Pure Precise Fiber;238042=Pure Dexterous Fiber;238045=Pure Chronomantic Fiber;252755=Dornogal Framed Rug;245305=Undermine Bean Bag Chair"},
    {2906, 171, "268954+268955=Entropic Extract;241281+241280=Composite Flora;241283+241282=Wondrous Synergist;241285+241284=Voidlight Potion Cauldron;241287+241286=Light's Preservation;241289+241288=Potion of Recklessness;241293+241292=Draught of Rampant Abandon;241291=Primal Philosopher's Stone;241295+241294=Potion of Devoured Dreams;241297+241296=Potion of Zealotry;241299+241298=Amani Extract;241301+241300=Lightfused Mana Potion;241305+241304=Silvermoon Health Potion;241303+241302=Void-Shrouded Tincture;241307+241306=Refreshing Serum;241309+241308=Light's Potential;241311+241310=Haranir Phial of Finesse;241313+241312=Haranir Phial of Ingenuity;241317+241316=Haranir Phial of Perception;241319+241318=Cauldron of Sin'dorei Flasks;241321+241320=Flask of Thalassian Resistance;241323+241322=Flask of the Magisters;241325+241324=Flask of the Blood Knights;241327+241326=Flask of the Shattered Sun;241334=Vicious Thalassian Flask of Honor;241340=Magister's Alchemist Stone;241339+241338=Enlightenment Tonic;236951=Transmute: Mote of Wild Magic;236952=Transmute: Mote of Pure Void;236950=Transmute: Mote of Primal Energy;236949=Transmute: Mote of Light;242650+245644=Box of Rocks;245650+245651=Bouquet of Herbs;245647+245648=School of Gems;242637=Recycle Potions;242638=Recycle Flasks;262355=Entropic Illuminant;253506=Rootbound Vat;256356=Sunsmoke Censer;262354=Riftstone;262356=Haranir Preserving Agents;257420=Silvermoon Spire Fountain;=Multicraft;=Knowledge;=Quality;=Sparks;=Artisan Alchemist's Moxie;=Concentration;=Resourcefulness;=Ingenuity;=Skill;271883+271884=Concentrated Silvermoon Health Potion;271886+271887=Liquid Luster;271889+271890=Alluring Nostrum;279359=Ersatz Venom Splatter"},
    {2907, 164, "238018=Sun-Blessed Blacksmith's Hammer;238017=Sun-Blessed Leatherworker's Knife;238016=Sun-Blessed Skinning Knife;238015=Sun-Blessed Pickaxe;238014=Sun-Blessed Sickle;237952=Sun-Blessed Blacksmith's Toolbox;237951=Sun-Blessed Leatherworker's Toolset;237950=Sun-Blessed Needle Set;238013=Thalassian Blacksmith's Hammer;238012=Thalassian Leatherworker's Knife;238011=Thalassian Skinning Knife;238010=Thalassian Pickaxe;238009=Thalassian Sickle;237948=Thalassian Blacksmith's Toolbox;237947=Thalassian Leatherworker's Toolset;237946=Thalassian Needle Set;237932=Primalforged Heavy Axe;237931=Dawnforged Splitter;237930=Dawnforged War Mace;237929=Primalforged Knuckles;237928=Dawnforged Long Blade;237927=Dawnforged Edge;237926=Dawnforged Ritual Knife;237925=Blood-Tempered Gauntlets;237924=Blood-Tempered Pauldrons;237923=Blood-Tempered Bracers;237922=Blood-Tempered Leggings;237921=Blood-Tempered Basinet;237920=Blood-Tempered Bulwark;237919=Blood-Tempered Greatbelt;237918=Blood-Tempered Chestplate;237917=Blood-Tempered Greaves;237916=Thalassian Competitor's Sword;237915=Thalassian Competitor's Greatsword;237914=Thalassian Competitor's Skewer;237913=Thalassian Competitor's Splitter;237912=Thalassian Competitor's Bulwark;237911=Thalassian Competitor's Maxim;237910=Thalassian Competitor's Knife;237909=Thalassian Competitor's Pickaxe;237908=Thalassian Competitor's Plate Armguards;237907=Thalassian Competitor's Plate Waistguard;237906=Thalassian Competitor's Plate Pauldrons;237904=Thalassian Competitor's Plate Helm;237903=Thalassian Competitor's Plate Gauntlets;237902=Thalassian Competitor's Plate Sabatons;237905=Thalassian Competitor's Plate Greaves;237901=Thalassian Competitor's Plate Breastplate;237850=Farstrider's Chopper;237849=Magister's Valediction;237846=Blood Knight's Warblade;237845=Bloomforged Claw;237838=Magister's Ritual Knife;237843=Magister's Mana Sword;237848=Blood Knight's Mercy;237847=Blood Knight's Impetus;237844=Magister's Cleaver;237842=Bloomforged Greataxe;237841=Spellbreaker's Ultimatum;237840=Spellbreaker's Warglaive;237839=Spellbreaker's Blade;237837=Farstrider's Mercy;237836=Spellbreaker's Resolve;237835=Spellbreaker's Mantle;237834=Spellbreaker's Bracers;237833=Spellbreaker's Legguards;237832=Spellbreaker's Cover;237831=Spellbreaker's Rebuke;237830=Spellbreaker's Girdle;237829=Spellbreaker's Shelter;237828=Spellbreaker's March;237370+237371=Refulgent Whetstone;237367+237369=Refulgent Weightstone;237372+237373=Refulgent Razorstone;238197+238198=Refulgent Copper Ingot;238202+238203=Gloaming Alloy;238204+238205=Sterling Alloy;238209=Refulgent Repair Hammer;238020=Thalassian Master Repair Hammer;244463=Murder Row Fleet Feet;244472=Knight-Commander's Palisade;244679=Murder Row Fishhook;246537=Sunforged Blacksmith's Hammer;246536=Sunforged Leatherworker's Knife;246535=Sunforged Skinning Knife;246534=Sunforged Pickaxe;259230=Sunforged Blacksmith's Toolbox;259232=Sunforged Leatherworker's Toolset;259234=Sunforged Needle Set;246533=Sunforged Sickle;=Multicraft;=Knowledge;=Quality;=Sparks;=Artisan Blacksmith's Moxie;=Concentration;=Skill;=Resourcefulness;=Ingenuity;260232=Thalassian Skeleton Key;262451=Gilded Silvermoon Anvil;262456=Ornamental Silvermoon Hanger;262457=Gilded Silvermoon Hanger;262460=Ren'dorei Anvil;262452=Masterwork Crafting Hammer;=Odious Alloy;273059+273060=Hunter's Ritual Stone;263709=Amani Forgemaster's Workbench;275305=Amani Forgemaster's Decorative Spear;279329=Amani Forgemaster's Rack"},
    {2908, 185, "242309=Farstrider Rations;222693=Hearty Food;242272=Quel'dorei Medley;242273=Blooming Feast;242274=Champion's Bento;242275=Royal Roast;242276=Braised Blood Hunter;242277=Crimson Calamari;242278=Tasty Smoked Tetra;255846=Harandar Celebration;242280=Buttered Root Crab;242281=Glitter Skewers;242282=Null and Void Plate;242283=Sun-Seared Lumifin;242284=Void-Kissed Fish Rolls;242285=Warped Wise Wings;242286=Fel-Kissed Filet;242287=Arcano Cutlets;242288=Twilight Angler's Medley;242289=Spellfire Filet;242290=Wise Tails;242291=Fried Bloomtail;242292=Eversong Pudding;242293=Sunwell Delight;242294=Felberry Figs;242295=Hearthflame Supper;242296=Bloodthistle-Wrapped Cutlets;242297=Mana Lily Tea;242298=Argentleaf Tea;242299=Sanguithorn Tea;242300=Tranquility Bloom Tea;242301=Azeroot Tea;242302=Bloom Skewers;242303=Mana-Infused Stew;242304=Spiced Biscuits;242305=Silvermoon Standard;242306=Forager's Medley;242307=Quick Sandwich;242308=Portable Snack;228721=Hearty Feast;255845=Silvermoon Parade;255847=Impossibly Royal Roast;253403=Thalassian Fillet;255848=Flora Frenzy;=Multicraft;=Skill;=Resourcefulness;275264=Amani Cornucopia;275265=Loa's Gathering;275266=Feast of Knowledge;275258=Venom-Spiced Cutlets;275260=Puffer Plate;275261=Sweet-And-Sour Skewers;242639=Practically Pork;242640=Plant Protein"},
    {2909, 333, "245934=Shatter Essence;=Enchant Chest - Mark of Nalorakk;=Enchant Helm - Hex of Leeching;=Enchant Helm - Empowered Hex of Leeching;=Enchant Boots - Lynx's Dexterity;=Enchant Ring - Amani Mastery;=Enchant Ring - Eyes of the Eagle;=Enchant Ring - Zul'jin's Mastery;=Enchant Shoulders - Flight of the Eagle;=Enchant Shoulders - Akil'zon's Swiftness;=Enchant Tool - Amani Perception;=Enchant Tool - Amani Resourcefulness;=Enchant Weapon - Strength of Halazzi;=Enchant Weapon - Jan'alai's Precision;=Enchant Weapon - Berserker's Rage;=Enchant Chest - Mark of the Rootwarden;=Enchant Chest - Mark of the Worldsoul;=Enchant Helm - Blessing of Speed;=Enchant Helm - Empowered Blessing of Speed;=Enchant Boots - Shaladrassil's Roots;=Enchant Ring - Nature's Wrath;=Enchant Ring - Nature's Fury;=Enchant Shoulders - Nature's Grace;=Enchant Shoulders - Amirdrassil's Grace;=Enchant Tool - Haranir Finesse;=Enchant Tool - Haranir Multicrafting;=Enchant Weapon - Worldsoul Cradle;=Enchant Weapon - Worldsoul Aegis;=Enchant Weapon - Worldsoul Tenacity;=Enchant Chest - Mark of the Magister;=Enchant Helm - Rune of Avoidance;=Enchant Helm - Empowered Rune of Avoidance;=Enchant Boots - Farstrider's Hunt;=Enchant Ring - Thalassian Haste;=Enchant Ring - Thalassian Versatility;=Enchant Ring - Silvermoon's Alacrity;=Enchant Ring - Silvermoon's Tenacity;=Enchant Shoulders - Thalassian Recovery;=Enchant Shoulders - Silvermoon's Mending;=Enchant Tool - Sin'dorei Deftness;=Enchant Tool - Ren'dorei Ingenuity;=Enchant Weapon - Flames of the Sin'dorei;=Enchant Weapon - Acuity of the Ren'dorei;=Enchant Weapon - Arcane Mastery;244032+244033=Illusory Adornment - Blooming Light;244034+244035=Illusory Adornment - Nature's Embrace;244036+244037=Illusory Adornment - Voidtouched;243773+243797=Gleeful Glamour - Blood Elf;243774+243798=Gleeful Glamour - Dark Iron Dwarf;244056+244057=Gleeful Glamour - Haranir;243775+243799=Gleeful Glamour - Draenei;243776+243800=Gleeful Glamour - Dwarf;243778+243802=Gleeful Glamour - Gnome;243779+243803=Gleeful Glamour - Goblin;243780+243804=Gleeful Glamour - Highmountain Tauren;243781+243805=Gleeful Glamour - Human;243782+243806=Gleeful Glamour - Kul Tiran;243783+243807=Gleeful Glamour - Lightforged Draenei;243784+243808=Gleeful Glamour - Mag'har Orc;243785+243809=Gleeful Glamour - Mechagnome;243786+243810=Gleeful Glamour - Night Elf;243787+243811=Gleeful Glamour - Nightborne;243788+243812=Gleeful Glamour - Orc;243789+243813=Gleeful Glamour - Pandaren;243790+243814=Gleeful Glamour - Tauren;243791+243815=Gleeful Glamour - Troll;243792+243816=Gleeful Glamour - Undead;243793+243817=Gleeful Glamour - Void Elf;243794+243818=Gleeful Glamour - Vulpera;243795+243819=Gleeful Glamour - Worgen;243796+243820=Gleeful Glamour - Zandalari Troll;244175=Runed Refulgent Copper Rod;244176=Runed Brilliant Silver Rod;244177=Runed Dazzling Thorium Rod;244178=Thalassian Spellweaver's Wand;244179=Magister's Grand Focus;243733+243734=Thalassian Phoenix Oil;243735+243736=Oil of Dawn;243737+243738=Smuggler's Enchanted Edge;243777+243801=Gleeful Glamour - Earthen;262458=Animated Sin'dorei Pick;262468=Ren'dorei Postal Repository;262450=Ensorcelled Broom;262455=Font of Gleaming Water;262459=Animated Sin'dorei Hammer;262470=Spellbound Tome of Thalassian Magics;262590=Rootflame Campfire;246693=Self-Pouring Thalassian Sunwine;=Multicraft;=Knowledge;=Quality;=Sparks;=Artisan Enchanter's Moxie;=Concentration;=Skill;=Resourcefulness;=Ingenuity;267393=Radiant Shatter;267401=Dawn Shatter;=Disenchant;268038=Endless Codex of Blooming Light;268039=Endless Codex of Nature's Grace;268041=Endless Codex of the Voidtouched;=Enchant Weapon - Rite of the Hash'ey;279332=Keen Hex Mask;279362=Furious Tiki Mask;279335=Enchanted Voidwell Fish"},
    {2910, 202, "243574+243575=Song Gear;243576+243577=Soul Sprocket;244701+244702=Perfected Cogwheel;244699+244700=Greased Cogwheel;244703+244704=Consistent Cogwheel;244697+244698=Flux Cogwheel;244751=Evercore Zoomshroud;244752=Evercore Shade;244753=Evercore Reconnaissance;244754=Evercore Vision Guard;245341=Evercore Wrist Latch;245342=Evercore Binding;245343=Evercore Chainguards;245344=Evercore Gear Weight;244743=Aetherlume Eye Wrap;244744=Aetherlume Optics;244745=Aetherlume Vision Shroud;244746=Aetherlume Sun Guard;244747=Aetherlume Silken Cuffs;244748=Aetherlume Bands;244749=Aetherlume Bracelets;244750=Aetherlume Guards;244771=Aetherlume Softsteppers;244772=Aetherlume Runners;244773=Aetherlume Clonkers;244774=Aetherlume Stompers;244759=Quel'dorei Cloth Goggles;244760=Quel'dorei Leather Optics;244761=Quel'dorei Mail Shroud;244762=Quel'dorei Visor;244755=Quel'dorei Silken Cuffs;244756=Quel'dorei Bands;244757=Quel'dorei Bracelets;244758=Quel'dorei Guards;244767=Quel'dorei Softsteppers;244768=Quel'dorei Runners;244769=Quel'dorei Clonkers;244770=Quel'dorei Stompers;244710=Sin'dorei Headlamp;244711=Farstrider Hobbyist Rod;244717=Junker's Multitool;244716=Sin'dorei Gilded Hardhat;244713=Farstrider Clampers;244719=Farstrider Rock Satchel;244707=Farstrider Fabric Cutters;244709=Junker's Junk Visor;244712=Sin'dorei Angler's Rod;244718=Turbo-Junker's Multitool;244715=Farstrider Hardhat;244714=Sin'dorei Clampers;244720=Junker's Big Ol' Bag;244708=Sin'dorei Snippers;244735=Thalassian Competitor's Cloth Goggles;244736=Thalassian Competitor's Leather Optics;244737=Thalassian Competitor's Mail Visor;244738=Thalassian Competitor's Plate Guard;244739=Thalassian Competitor's Cloth Cuffs;244740=Thalassian Competitor's Leather Bands;244741=Thalassian Competitor's Mail Links;244742=Thalassian Competitor's Plate Bindings;248130=Lucky Keychain;248136=M3DDY, Travel-Sized;248132+248133=Kinetic Ankle Primers;255843+255844=HU5H, Nonchalant Pup;248135+248592=B1P, Scorcher of Souls;248486+269586=Emergency Soul Link;248137=M3DDY;248409=W-47CH D0G;248138=Curious Red Button;248485=Wormhole Generator: Quel'Thalas;253849=Recycling;245337=Evercore Swiftfeet;245338=Evercore Stitchwraps;245339=Evercore Turbochains;245340=Evercore Greaseplates;262618=Ren'dorei Void Projector;263049=Ren'dorei Lightpost;246460=Ambient Aethercharged Crystal;262465=Ren'dorei Stargazer;262789=Small Telogrus Lamp;262617=Ren'dorei Crafting Framework;262602=Ren'dorei Warp Orb;244763=Thalassian Competitor's Cloth Tip-Toes;244764=Thalassian Competitor's Leather Sliders;244765=Thalassian Competitor's Mail Footlinks;244766=Thalassian Competitor's Plate Dunkers;257745+257746=Farstrider's Hawkeye;257747+257748=Smuggler's Lynxeye;257749+257750=Laced Zoomshots;257751+257752=Weighted Boomshots;257735+257741=B0P, Curator of Booms;259171=Head-Mounted Beam Bummer;259173=Rock Bonkin' Hardhat;259175=Heavy-Duty Rock Assister;259177=Self-Sharpening Sin'dorei Snippers;259179=Sin'dorei Reeler's Rod;259181=Giga-Gem Grippers;259183=Turbo-Junker's Multitool v9;=Multicraft;=Knowledge;=Quality;=Sparks;=Artisan Engineer's Moxie;=Concentration;=Skill;=Resourcefulness;=Ingenuity;268475=Evercore Dome Dinger;268477=P.O.W. x3;268479=Thalassian Competitor's Rifle;273062+273063=Coiled Snake-Eye;279337=Coiled Amani Hookshot;279339=Proudmoore Ship-in-a-Bottle;279341=Aetherlume Field Lamp;=R0CKY;275683=G-00;275676=R0CKY-To-Go"},
    {2913, 773, "245805+245806=Sienna Ink;245801+245802=Munsell Ink;245764+245765=Codified Azeroot;245766+245767=Soul Cipher;245779=Hobbyist Rolling Pin;245777=Hobbyist Alchemist's Mixing Rod;245775=Hobbyist Scribe's Quill;245780=Sin'dorei Rolling Pin;245778=Sin'dorei Alchemist's Mixing Rod;245776=Sin'dorei Quill;245763=Thalassian Treatise on Blacksmithing;245762=Thalassian Treatise on Mining;245761=Thalassian Treatise on Herbalism;245760=Thalassian Treatise on Jewelcrafting;245759=Thalassian Treatise on Enchanting;245758=Thalassian Treatise on Leatherworking;245757=Thalassian Treatise on Inscription;245756=Thalassian Treatise on Tailoring;245755=Thalassian Treatise on Alchemy;245828=Thalassian Treatise on Skinning;245809=Thalassian Treatise on Engineering;245791+245792=Thalassian Missive of the Quickblade;245789+245790=Thalassian Missive of the Peerless;245787+245788=Thalassian Missive of the Harmonious;245785+245786=Thalassian Missive of the Fireflash;245783+245784=Thalassian Missive of the Feverflare;245781+245782=Thalassian Missive of the Aurora;245826+245827=Thalassian Missive of Deftness;245824+245825=Thalassian Missive of Perception;245822+245823=Thalassian Missive of Finesse;245820+245821=Thalassian Missive of Crafting Speed;245818+245819=Thalassian Missive of Multicraft;245816+245817=Thalassian Missive of Resourcefulness;245814+245815=Thalassian Missive of Ingenuity;245879+245880=Vantus Rune: Radiant;245799+245800=Contract: The Silvermoon Court;245797+245798=Contract: The Amani Tribe;245795+245796=Contract: The Hara'ti;245793+245794=Contract: The Singularity;245773=Faunatender's Baton;245772=Floratender's Crutch;245768=Rootwarden's Lamp;265336=Faunatender's Trust;245771=Aln'hara Pikestaff;245770=Aln'hara Cane;245769=Aln'hara Lantern;265337=Aln'hara Sprigshot;245870=Thalassian Competitor's Lamp;268365=Thalassian Competitor's Staff;245868=Thalassian Competitor's Pillar;245753=Thalassian Competitor's Emblem;245752=Thalassian Competitor's Insignia of Alacrity;245751=Thalassian Competitor's Medallion;246305=Darkmoon Dominion: Blood;246306=Darkmoon Dominion: Rot;246304=Darkmoon Dominion: Hunt;246307=Darkmoon Dominion: Void;245871=Darkmoon Sigil: Blood;245877=Darkmoon Sigil: Rot;245875=Darkmoon Sigil: Hunt;245873=Darkmoon Sigil: Void;245813=Transcribe: Void;251922=Inscribe: Void;245811=Transcribe: Rot;251920=Inscribe: Rot;245812=Transcribe: Hunt;251921=Inscribe: Hunt;245810=Transcribe: Blood;251919=Inscribe: Blood;262612=Sturdy Ren'dorei Cask;262790=Restful Bronze Bench;262464=Floating Void-Touched Tome;262594=Homely Sin'dorei Shelf;262616=Lively Songwriter's Quill;262598=Open Sin'dorei Scroll;262597=Gilded Eversong Book;262615=Sin'dorei Phoenix Quill;262595=Homely Wall Shelves;262601=Wild Hanging Scroll;253508=Harandar Signpost;263034=Magnificent Towering Bookcase;245869=Thalassian Competitor's Bow;259205=Gilded Alchemist's Mixing Rod;259207=Gilded Sin'dorei Rolling Pin;259209=Gilded Sin'dorei Quill;=Multicraft;=Knowledge;=Quality;=Sparks;=Artisan Scribe's Moxie;=Concentration;=Skill;=Resourcefulness;=Ingenuity;262908=Midnight Milling;272194+272195=Vantus Rune: Tides;280752=\"Cursed Gaze of Ula'tek\" Mural;280757=Chiseled Amani Tablet;277968+277969=Contract: Zul'jarra's Forces;282190=Apple Bobbing Bucket"},
    {2914, 755, "240855+240856=Quick Peridot;240857+240858=Deadly Peridot;240859+240860=Masterful Peridot;240861+240862=Versatile Peridot;240887+240888=Flawless Quick Peridot;240889+240890=Flawless Deadly Peridot;240891+240892=Flawless Masterful Peridot;240893+240894=Flawless Versatile Peridot;240883+240884=Quick Lapis;240881+240882=Deadly Lapis;240885+240886=Masterful Lapis;240879+240880=Versatile Lapis;240915+240916=Flawless Quick Lapis;240913+240914=Flawless Deadly Lapis;240917+240918=Flawless Masterful Lapis;240911+240912=Flawless Versatile Lapis;240867+240868=Quick Amethyst;240865+240866=Deadly Amethyst;240863+240864=Masterful Amethyst;240869+240870=Versatile Amethyst;240899+240900=Flawless Quick Amethyst;240897+240898=Flawless Deadly Amethyst;240895+240896=Flawless Masterful Amethyst;240901+240902=Flawless Versatile Amethyst;240873+240874=Quick Garnet;240871+240872=Deadly Garnet;240875+240876=Masterful Garnet;240877+240878=Versatile Garnet;240905+240906=Flawless Quick Garnet;240903+240904=Flawless Deadly Garnet;240907+240908=Flawless Masterful Garnet;240909+240910=Flawless Versatile Garnet;240966+240967=Powerful Eversong Diamond;240968+240969=Telluric Eversong Diamond;240970+240971=Stoic Eversong Diamond;240982+240983=Indecipherable Eversong Diamond;240974+240975=Kaleidoscopic Prism;240972+240973=Sin'dorei Lens;240991+240990=Sunglass Vial;251487+251488=Prismatic Focusing Iris;251489+251490=Stabilizing Gemstone Bandolier;251513=Loa Worshiper's Band;241137+241138=Harandar Peridot Prism;241132+241131=Amani Lapis Prism;241133+241134=Tenebrous Amethyst Prism;241135+241136=Sanguine Garnet Prism;240949=Masterwork Sin'dorei Band;240950=Masterwork Sin'dorei Amulet;241140=Signet of Azerothian Blessings;241139=Thalassian Phoenix Torque;240947=Gleaming Copper Band;240948=Nocturnal Charm;240956=Silvermoon Focusing Shard;240955=Silvermoon Loupes;240954=Fantastic Font Focuser;240953=Bold Biographer's Bifocals;240960=Sin'dorei Enchanter's Crystal;240959=Sin'dorei Jeweler's Loupes;240958=Improved Right-Handed Magnifying Glass;240957=Sin'dorei Scribe's Spectacles;241141=Monologuer's Chalice;241142=Determined Heliotrope;241143=Cognitive Heliotrope;241144=Enduring Heliotrope;240951=Thalassian Competitor's Signet;240952=Thalassian Competitor's Amulet;194709=Midnight Prospecting;201926=Midnight Crushing;246526=Mage-Eye Precision Loupes;246525=Thalassian Scribe's Crystalline Lens;246524=Flawless Text Scrutinizers;246527=Attuned Thalassian Rune-Prism;262461=Tenebrous Ren'dorei Armillary;262471=Bejeweled Sin'dorei Lyre;248965=Resplendent Highborne Statue;262613=Replica Haranir Mural;262454=Shining Sin'dorei Hourglass;262469=Brilliant Phoenix Harp;251073=Voidstone Shielding Array;=Multicraft;=Knowledge;=Quality;=Sparks;=Artisan Jewelcrafter's Moxie;=Concentration;=Skill;=Resourcefulness;=Ingenuity;273065+273066=Polished Ammolite;279356=Opalescent Amani Peridot;279343=Piercing Amani Lapis;280762=Roaring Amani Garnet;242786=Refine Crystalline Glass |A:Professions-ChatIcon-Quality-12-Tier2:20:20|a;242789=Refine Dusk-Shrouded Stone |A:Professions-ChatIcon-Quality-12-Tier2:20:20|a"},
    {2915, 165, "244612=Row Walker's Deflectors;244613=Row Walker's Insurance;244614=Row Walker's Swiftgrips;244606=Hexwoven Strand;244553=Thalassian Competitor's Leather Boots;244554=Thalassian Competitor's Leather Chestpiece;244559=Thalassian Competitor's Leather Gloves;244555=Thalassian Competitor's Leather Mask;244558=Thalassian Competitor's Leather Trousers;244556=Thalassian Competitor's Leather Shoulderpads;244557=Thalassian Competitor's Leather Belt;244560=Thalassian Competitor's Leather Wristwraps;244601=World Tree Rootwraps;244587=Smuggler's Leather Tunic;244585=Smuggler's Leather Footpads;244593=Smuggler's Reinforced Gloves;244591=Smuggler's Reinforced Hood;244594=Smuggler's Reinforced Pants;244592=Smuggler's Reinforced Shoulderguards;244595=Smuggler's Reinforced Binding;244586=Smuggler's Leather Wristbands;244570=Silvermoon Agent's Coat;244569=Silvermoon Agent's Sneakers;244575=Silvermoon Agent's Handwraps;244571=Silvermoon Agent's Cover;244574=Silvermoon Agent's Leggings;244572=Silvermoon Agent's Mantle;244573=Silvermoon Agent's Utility Belt;244576=Silvermoon Agent's Deflectors;244602=Ranger-General's Grips;244605=Axe-Flingin' Bands;244609=World Tender's Trunkplate;244610=World Tender's Rootslippers;244611=World Tender's Barkclasp;244562=Thalassian Competitor's Chain Tunic;244561=Thalassian Competitor's Chain Stompers;244567=Thalassian Competitor's Chain Grips;244563=Thalassian Competitor's Chain Cowl;244566=Thalassian Competitor's Chain Leggings;244564=Thalassian Competitor's Chain Epaulets;244565=Thalassian Competitor's Chain Girdle;244568=Thalassian Competitor's Chain Cuffs;244590=Scout's Scaled Vest;244588=Scout's Scaled Boots;244598=Scout's Polished Gauntlets;244596=Scout's Polished Skullcap;244599=Scout's Polished Legguards;244597=Scout's Polished Spaulders;244600=Scout's Polished Wrap;244589=Scout's Scaled Bracers;244578=Farstrider's Scouting Vest;244577=Farstrider's Razor Talons;244583=Farstrider's Sharpened Claws;244579=Farstrider's Unwavering Visage;244582=Farstrider's Reinforced Faulds;244580=Farstrider's Brilliant Plumes;244581=Farstrider's Trophy Belt;244584=Farstrider's Plated Bracers;244640+244641=Forest Hunter's Armor Kit;244642+244643=Blood Knight's Armor Kit;244644+244645=Thalassian Scout Armor Kit;244639=Void-Touched Drums;244620=Chemist's Cap;244626=Sin'dorei Alchemist's Hat;244812=Thalassian Alchemist's Mixcap;244627=Apprentice Smith's Apron;244628=Sin'dorei Forgemaster's Cover;244813=Thalassian Ironbender's Regalia;244618=Tinker's Handguard;244624=Sin'dorei Engineer's Gloves;244810=Thalassian Scrapmaster's Gauntlets;244615=Eversong Botanist's Satchel;244621=Sin'dorei Herbalist's Backpack;244807=Thalassian Herbtender's Cradle;244629=Apprentice Jeweler's Apron;244630=Sin'dorei Jeweler's Cover;244814=Thalassian Gemshaper's Grand Cover;244619=Hideworker's Cover;244625=Sin'dorei Leathershaper's Smock;244811=Thalassian Hideshaper's Regalia;244616=Skinner's Backpack;244622=Sin'dorei Hunter's Pack;244808=Thalassian Wildseeker's Workbag;244617=Skinner's Cap;244623=Eversong Hunter's Headcover;244809=Thalassian Wildseeker's Stridercap;244631+244632=Scalewoven Hide;244633+244634=Infused Scalewoven Hide;244635+244636=Sin'dorei Armor Banding;244637+244638=Silvermoon Weapon Wrap;244603+244604=Blessed Pango Charm;244607+244608=Primal Spore Binding;244674+244675=Devouring Banding;262449=Embossed Sin'dorei Fur Rug;253457=Leather-Bound Haranir Wall Shelf;265791=Haranir Canopy Bed;262589=Simple Haranir Table;262600=Stitched Haranir Rug;243090=Sturdy Haranir Chair;264244=Plush Haranir Leather Pillow;=Multicraft;=Knowledge;=Quality;=Sparks;=Artisan Leatherworker's Moxie;=Concentration;=Skill;=Resourcefulness;=Ingenuity;270058=Rope Lynx Harness;273068+273069=Adorned Fang;266170=Flat Snakeskin Canopy;279346=Stretched Snakeskin Rack;279348=Mounted Moby"},
    {2918, 197, "239198+239200=Arcanoweave Bolt;239201+239202=Sunfire Silk Bolt;239700+239701=Bright Linen Bolt;239702+239703=Imbued Bright Linen Bolt;239711+239713=Bright Linen Bandage;239652=Martyr's Crown;239653=Martyr's Gloves;239649=Martyr's Waistwrap;239648=Martyr's Bindings;239655=Martyr's Vestments;239651=Martyr's Leggings;239654=Martyr's Slippers;239650=Martyr's Mantle;239656=Adherent's Silken Shroud;239668=Courtly Helm;239669=Courtly Gloves;239670=Courtly Belt;239671=Courtly Wrists;239672=Courtly Robes;239676=Courtly Pants;239673=Courtly Slippers;239674=Courtly Cloak;239675=Courtly Shoulders;240164+240165=Sunfire Silk Lining;240166+240167=Arcanoweave Lining;239635=Elegant Artisan's Alchemy Coveralls;239636=Elegant Artisan's Cooking Hat;239637=Elegant Artisan's Enchanting Hat;239638=Elegant Artisan's Fishing Hat;239639=Elegant Artisan's Herbalism Hat;239640=Elegant Artisan's Tailoring Robe;239641=Bright Linen Alchemy Apron;239642=Chef's Bright Linen Cooking Chapeau;239643=Bright Linen Enchanting Hat;239644=Bright Linen Fishing Hat;239645=Bright Linen Herbalism Hat;239646=Bright Linen Tailoring Robe;240094+240133=Sunfire Silk Spellthread;240154+240155=Arcanoweave Spellthread;240156+240157=Bright Linen Spellthread;240160=Imbued Bright Linen Backpack;240159=Bright Linen Reagent Satchel;240158=Arcanoweave Reagent Rucksack;240161=Sunfire Silk Backpack;239657=Sunfire Bracers;239658=Sunfire Cloak;239659=Sunfire Treads;239660=Arcanoweave Bracers;239661=Arcanoweave Cloak;239662=Arcanoweave Treads;239663=Sunfire Sash;239664=Arcanoweave Cord;239677=Thalassian Competitor's Cloth Bands;239678=Thalassian Competitor's Cloth Cloak;239679=Thalassian Competitor's Cloth Gloves;239680=Thalassian Competitor's Cloth Hood;239681=Thalassian Competitor's Cloth Leggings;239682=Thalassian Competitor's Cloth Sash;239683=Thalassian Competitor's Cloth Shoulderpads;239684=Thalassian Competitor's Cloth Treads;239685=Thalassian Competitor's Cloth Tunic;262599=Silvermoon Curtains;262352=Lush Telogrus Carpet;262591=Luxurious Silvermoon Lounge Cushion;262592=Plush Silvermoon Bed;262593=Chic Silvermoon Pillow;262611=Voidstrider Saddlebag;=Multicraft;=Knowledge;=Quality;=Sparks;=Artisan Tailor's Moxie;=Concentration;=Skill;=Resourcefulness;=Ingenuity;267052=Thalassian Alchemy Coveralls;267054=Thalassian Chef's Chapeau;267056=Thalassian Enchanter's Bonnet;267060=Thalassian Herbalist's Cowl;267062=Thalassian Tailor's Threads;267444=Smuggler's Cloak;267445=Silvermoon Agent's Drape;267446=Scout's Cape;267447=Farstrider's Embroidered Cover;267448=Blood-Tempered Cape;267449=Spellbreaker's Shroud;270898+270899=Snakeskin Lining;279350=Twilight's Blade Bedroll;279353=Tortollan Slingsack;282184=Spidery Witch Hat"},
  }
  local ENGLISH = {[164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [185] = "Cooking", [197] = "Tailoring",
    [202] = "Engineering", [333] = "Enchanting", [755] = "Jewelcrafting", [773] = "Inscription"}
  local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return plain(a), plain(b), plain(c) end
  end
  local function profName(base)
    local n = call(C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName, base)
    return type(n) == "string" and n ~= "" and n or ENGLISH[base] or "a profession"
  end
  local function say(t) print("|cffd6bb78Navigator|r " .. t) end

  -- Built the first time it's needed.
  local byID, byName
  local function build()
    if byID then return end
    byID, byName = {}, {}
    for _, g in ipairs(RECIPES) do
      for ids, name in g[3]:gmatch("([%d%+]*)=([^;]+)") do
        local r = {line = g[1], base = g[2], name = name}
        for id in ids:gmatch("%d+") do byID[tonumber(id)] = byID[tonumber(id)] or r end
        byName[name:lower()] = byName[name:lower()] or r
      end
    end
    RECIPES = nil
  end
  function GHN:CraftFor(itemID) build(); return byID[itemID] end

  -- Which of your characters could make it: can, maybe (never looked at the
  -- recipes) and lacks (has the profession, not this recipe).
  local function makers(r)
    local can, maybe, lacks, seen = {}, {}, {}, {}
    local me = (call(UnitName, "player") or "?") .. "-" .. (call(GetRealmName) or "?")
    local db = GHN.db or {}
    local function put(list, key) seen[key] = true; if key == me then table.insert(list, 1, key) else list[#list + 1] = key end end
    local pname = profName(r.base)
    for key, profs in pairs(type(db.professions) == "table" and db.professions or {}) do
      for name, p in pairs(profs) do
        if not seen[key] and (name == pname or name == ENGLISH[r.base]) then
          if p.childID == r.line then
            local known = true
            for _, m in ipairs(p.missing or {}) do if m.name == r.name then known = false end end
            put(known and can or lacks, key)
          else
            put(maybe, key)
          end
        end
      end
    end
    for key, c in pairs(type(db.profWeekly) == "table" and db.profWeekly or {}) do
      for _, l in ipairs(c.lines or {}) do if l.base == r.base and not seen[key] then put(maybe, key) end end
    end
    return can, maybe, lacks, me
  end
  local function names(list, me)
    local t = {}
    for i, k in ipairs(list) do t[i] = k == me and "you" or (k:match("^([^%-]+)") or k) end
    return table.concat(t, ", ")
  end
  -- "Inscription makes it. You can make it!" and whether it's worth a shout.
  local function answer(r)
    local can, maybe, lacks, me = makers(r)
    local p = profName(r.base)
    if #can > 0 then
      local who = names(can, me)
      return GREEN .. (who:gsub("^you", "You")) .. " can make it|r (" .. p .. ").", true
    elseif #maybe > 0 then
      return "Made by " .. p .. ". " .. ORANGE .. (names(maybe, me):gsub("^you", "You")) .. (maybe[1] == me and #maybe == 1 and " have" or " has") ..
        " that profession|r, but I haven't seen the recipes. Open the profession window once.", true
    elseif #lacks > 0 then
      return "Made by " .. p .. ". " .. (names(lacks, me):gsub("^you", "You")) .. (lacks[1] == me and #lacks == 1 and " have" or " has") .. " that profession, but not this recipe.", false
    end
    return "Made by " .. p .. ". I haven't seen that profession on any of your characters.", false
  end
  GHN.CraftAnswer = function(_, r) return answer(r) end

  local WANT = {"%f[%w]lf%f[%W]", "%f[%w]lfc%f[%W]", "%f[%w]iso%f[%W]", "%f[%w]wtb%f[%W]", "looking for", "%f[%w]need%f[%W]", "%f[%w]needs%f[%W]",
    "anyone craft", "anyone make", "anyone who can", "anyone able", "someone craft", "someone make", "who can craft", "who can make", "any crafter"}
  local SELL = {"%f[%w]wts%f[%W]", "%f[%w]lfw%f[%W]", "selling", "lf work", "looking for work", "lf orders", "lf crafting orders", "looking for orders",
    "i can craft", "i can make", "crafting for", "free craft", "crafting all", "all crafts", "can craft all", "send me", "send orders", "orders to me", "need anything", "need something"}
  local function any(text, list) for _, p in ipairs(list) do if text:find(p) then return true end end end

  -- What a chat line is asking for: a list of {r, link}.
  local function wantedIn(msg)
    local bare = msg:gsub("|H.-|h.-|h", " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", ""):gsub("|A.-|a", ""):gsub("|T.-|t", "")
    local low = " " .. bare:lower() .. " "
    if not any(low, WANT) or any(low, SELL) then return {} end
    build()
    local out, seen = {}, {}
    local function add(r, link) if r and not seen[r.name] then seen[r.name] = true; out[#out + 1] = {r = r, link = link or r.name} end end
    for whole, kind, id in msg:gmatch("(|H(%a+):(%d+)[^|]*|h.-|h)") do
      id = tonumber(id)
      if kind == "item" then add(byID[id], whole)
      elseif kind == "enchant" or kind == "spell" then
        local name = whole:match("|h%[(.-)%]|h")
        name = name and name:gsub("^[^:]+: ", ""):gsub("%s*|A.*$", "")
        local r = name and byName[name:lower()]
        if not r then
          local line, _, base = call(C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillLineForRecipe, id)
          if line and base and ENGLISH[base] then r = {line = line, base = base, name = name or "?"} end
        end
        add(r, whole)
      end
    end
    if #out == 0 then -- typed by hand; the longest name wins
      local best
      for name, r in pairs(byName) do
        if #name >= 8 and (not best or #name > #best.name) and low:find(name, 1, true) then best = r end
      end
      add(best)
    end
    return #out <= 4 and out or {} -- a long list of links is an advert
  end
  GHN.WantedInChat = function(_, msg) return wantedIn(msg) end

  local function nameLink(who) return "|Hplayer:" .. who .. "|h[" .. (who:match("^([^%-]+)") or who) .. "]|h" end
  local function heard(msg, who, guild)
    msg, who = plain(msg), plain(who)
    if type(msg) ~= "string" or type(who) ~= "string" or who == "" then return end
    if not GHN.db or not GHN:AlertOption("wantedChat") then return end
    local short = who:match("^([^%-]+)")
    if short == call(UnitName, "player") then return end
    local list = wantedIn(msg)
    if #list == 0 then return end
    local db = GHN.db
    if type(db.wanted) ~= "table" then db.wanted = {} end
    for _, w in ipairs(list) do
      local again
      for i = #db.wanted, 1, -1 do
        local o = db.wanted[i]
        if o.who == who and o.name == w.r.name then again = time() - o.at < 900 and o.at or nil; table.remove(db.wanted, i) end
      end
      -- Asked again within 15 minutes: keep the first time, don't repeat it.
      table.insert(db.wanted, 1, {who = who, name = w.r.name, line = w.r.line, base = w.r.base, link = w.link, at = again or time(), guild = guild or nil})
      if not again then
        local text, shout = answer(w.r)
        say(nameLink(who) .. " wants " .. w.link .. ". " .. text)
        if shout then -- the sound is only for something you could make
          if GHN:AlertOption("alertSound") and PlaySound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then pcall(PlaySound, SOUNDKIT.TELL_MESSAGE) end
        end
      end
    end
    while #db.wanted > 30 do table.remove(db.wanted) end
  end
  GHN.HeardInChat = function(_, ...) heard(...) end

  SLASH_GHNWANTED1 = "/ghwanted"
  SlashCmdList.GHNWANTED = function()
    local shown = 0
    for _, o in ipairs(GHN.db and GHN.db.wanted or {}) do
      local mins = math.floor((time() - (o.at or 0)) / 60)
      if mins <= 120 and shown < 12 then
        if shown == 0 then say("Asked for in chat, newest first. Click a name to whisper:") end
        shown = shown + 1
        print("   " .. nameLink(o.who) .. " wants " .. (o.link or o.name) .. GREY .. "  " .. (mins < 1 and "just now" or mins .. " min ago") .. "|r  " .. (answer(o)))
      end
    end
    if shown == 0 then say("Nobody has asked for anything crafted in the last two hours, that I've seen.") end
  end

  -- Point at anything craftable, or click it in chat: who makes it.
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
      if not GHN.db or not tooltip or not tooltip.AddLine or not GHN:AlertOption("wantedChat") then return end
      local id = type(data) == "table" and plain(data.id)
      if type(id) ~= "number" then return end
      build()
      local r = byID[id]
      if not r then return end
      local can, maybe, lacks, me = makers(r)
      local who = #can > 0 and GREEN .. (names(can, me):gsub("^you", "You")) .. " can make it|r"
        or #maybe > 0 and ORANGE .. (names(maybe, me):gsub("^you", "You")) .. " might|r"
        or #lacks > 0 and GREY .. (names(lacks, me):gsub("^you", "You")) .. (lacks[1] == me and #lacks == 1 and " don't" or " doesn't") .. " have the recipe|r"
        or GREY .. "none of yours|r"
      tooltip:AddLine("Made by " .. profName(r.base) .. ": " .. who, 1, .82, .4)
    end)
  end

  local ev = CreateFrame("Frame")
  for _, e in ipairs({"CHAT_MSG_CHANNEL", "CHAT_MSG_GUILD", "CHAT_MSG_SAY", "CHAT_MSG_YELL"}) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e, msg, who) GHN:Safe("Wanted in chat", function() heard(msg, who, e == "CHAT_MSG_GUILD") end) end)
end

-- ===================================================== level a profession ==
-- The cheapest way from the skill you have (or from 1) to 100: what to make,
-- how many, and what to buy, from the prices saved at the auction house.
-- /ghlevel, or Level a Profession on the auction house window.
do
  -- Recipes you're taught along the way: recipe:skill, by Midnight skill line.
  local LEARN = {
    [2906] = "1230854:5 1230855:10 1230866:1 1230868:15 1230886:5 1230887:5 1233129:1 1233130:1",
    [2907] = "1229606:20 1229607:20 1229608:10 1229609:10 1229610:10 1229611:25 1229612:25 1229613:25 1229614:20 1229615:25 1229616:35 1229617:40 1229618:25 1229619:20 1229620:20 1229621:30 1229622:30 1229623:20 1229624:35 1229625:25 1229626:25 1229627:20 1229628:10 1229629:5 1230759:40 1230760:45 1230761:1 1230762:15 1230763:25 1230764:5",
    [2908] = "1226166:25 1226168:85 1226169:85 1226170:65 1226171:65 1226172:65 1226173:65 1226174:65 1226175:85 1226176:45 1226177:45 1226178:45 1226179:45 1226180:45 1226181:45 1226182:45 1226183:45 1226184:45 1226185:45 1226186:45 1226187:25 1226188:25 1226189:25 1226190:25 1226191:25 1226192:25 1226193:25 1226194:25 1226195:25 1226196:25 1226197:25 1226198:10 1226199:1 1226200:1 1226201:1 1226202:1 1226203:1 1226204:1 1257796:85 1259654:65 1295534:85",
    [2909] = "1236055:35 1236058:45 1236061:30 1236066:55 1236067:20 1236070:50 1236073:25 1236075:10 1236080:55 1236083:15 1236086:1 1236087:5 1236090:50 1236097:40 1236098:25 1236461:5 1236463:45 1236465:20 1236466:10 1236467:50 1236468:50 1236469:40 1236470:15 1236471:35 1236472:40 1236473:55 1236474:55 1236475:5 1236476:25 1236477:15 1236478:45 1236479:20 1236480:45 1236481:10 1236482:25 1236483:30 1236484:30 1236485:35 1236486:1 1236489:40 1236491:20 1236594:10 1246904:80 1246905:80",
    [2910] = "1229755:1 1229853:25 1229856:1 1229857:20 1229858:25 1229859:5 1229862:20 1229863:1 1229864:20 1229865:15 1229866:35 1229867:35 1229868:35 1229869:35 1229895:35 1229896:35 1229898:35 1229899:35 1229900:35 1229901:35 1229904:35 1229935:35 1229936:35 1229937:35 1229938:35 1282455:20",
    [2913] = "1230016:10 1230017:15 1230018:25 1230019:20 1230020:25 1230021:25 1230022:25 1230037:45 1230038:45 1230039:35 1230040:35 1230041:25 1230042:25 1230050:50 1230055:20 1230056:20 1230057:20 1230058:35",
    [2914] = "1230437:10 1230439:15 1230440:20 1230441:25 1230442:50 1230446:25 1230447:15 1230448:20 1230449:10 1230453:50 1230454:25 1230455:20 1230456:10 1230457:30 1230460:50 1230462:20 1230463:10 1230464:25 1230465:30 1230467:50 1230474:40 1230475:10 1230476:5 1230489:20 1230490:30 1230491:25 1230492:15 1230493:35 1230494:45 1230499:40 1231132:5 1246889:80 1246895:80",
    [2915] = "1237499:10 1237500:5 1237501:25 1237502:50 1237503:45 1237504:40 1237505:20 1237506:1 1237528:10 1237529:5 1237530:25 1237531:50 1237532:45 1237533:40 1237534:20 1237535:1 1237546:10 1237547:50 1237548:35 1237551:35 1237554:30 1237557:10 1237560:30 1237563:25 1237566:15 1237569:5 1237572:25 1237573:25 1237574:25 1237575:25 1246937:80 1246938:80",
    [2918] = "1228939:1 1228940:25 1228941:1 1228951:25 1228952:15 1228953:10 1228954:5 1228955:30 1228956:20 1228957:15 1228958:15 1228959:30 1228968:25 1228969:25 1228970:25 1228971:25 1228972:25 1228973:25 1228976:35 1228977:35 1228978:35 1228979:50 1228980:50 1280541:50 1280542:50 1280543:50 1280544:50 1280545:50 1280546:50",
  }
  local LINES = {{2906, 171, "Alchemy"}, {2907, 164, "Blacksmithing"}, {2908, 185, "Cooking"}, {2909, 333, "Enchanting"}, {2910, 202, "Engineering"},
    {2913, 773, "Inscription"}, {2914, 755, "Jewelcrafting"}, {2915, 165, "Leatherworking"}, {2918, 197, "Tailoring"}}
  local TOP = 100
  local DEAR = 300 * 10000 -- more than this for one point: crafting orders are the better way
  local GAP = {[2913] = "Mill herbs (Midnight Milling)", [2914] = "Prospect ore (Midnight Prospecting)", [2909] = "Disenchant gear"}
  local T = C_TradeSkillUI
  local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return plain(a) end
  end
  local function say(t) print("|cffd6bb78Navigator|r " .. t) end
  local function money(c)
    c = math.floor(c or 0)
    if c >= 100000 then c = math.floor(c / 10000 + 0.5) * 10000 elseif c >= 100 then c = math.floor(c / 100) * 100 end
    return GetMoneyString and GetMoneyString(c, true) or (math.floor(c / 10000) .. "g")
  end
  local function profName(l) local n = call(T and T.GetTradeSkillDisplayName, l[2]); return type(n) == "string" and n ~= "" and n or l[3] end
  local function itemName(id) return call(C_Item and C_Item.GetItemNameByID, id) end
  local function price(id)
    local p = GHN.AuctionPrice and call(GHN.AuctionPrice, GHN, "item:" .. id)
    return p or (GHN.db and GHN.db.vendorPrices and GHN.db.vendorPrices[id])
  end
  local function vendorSell(id)
    local ok, v = pcall(function() return (select(11, ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(id))) end)
    return ok and plain(v) or 0
  end
  local function owned(id) return call((C_Item and C_Item.GetItemCount) or GetItemCount, id, true, false, true, true) or 0 end

  -- What this character's saved profession says, if it has been opened.
  local function mine(line)
    for _, p in pairs(store()) do if type(p) == "table" and p.childID == line then return p end end
  end
  local function mySkill(line, base)
    local p = mine(line)
    local s = p and p.skill
    local info = call(T and T.GetProfessionInfoBySkillLineID, line)
    if type(info) == "table" and (plain(info.skillLevel) or 0) > 0 then s = plain(info.skillLevel) end
    if not s then
      local w = GHN.db and GHN.db.profWeekly and GHN.db.profWeekly[(UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")]
      for _, l in ipairs(w and w.lines or {}) do if l.base == base then s = l.skill end end
    end
    return s and s > 0 and s or nil
  end

  -- One recipe: what it takes and what that costs. The cheapest quality will do.
  local function recipe(id, learn)
    local sc = call(T and T.GetRecipeSchematic, id, false)
    if type(sc) ~= "table" then return nil end
    local r = {id = id, learn = learn, name = plain(sc.name) or "?", item = plain(sc.outputItemID), icon = plain(sc.icon), makes = plain(sc.quantityMin) or 1, needs = {}, cost = 0}
    for _, slot in ipairs(sc.reagentSlotSchematics or {}) do
      if plain(slot.required) and plain(slot.reagentType) == 1 then
        local best, bestPrice, first
        for _, q in ipairs(slot.reagents or {}) do
          local item = plain(q.itemID)
          if item then
            first = first or item
            local p = price(item)
            if p and (not bestPrice or p < bestPrice) then best, bestPrice = item, p end
          end
        end
        local n = plain(slot.quantityRequired) or 1
        if best or first then r.needs[#r.needs + 1] = {item = best or first, n = n} end
        if bestPrice then r.cost = r.cost + bestPrice * n else r.unknown = true end
      end
    end
    if #r.needs == 0 then return nil end
    local info = call(T.GetRecipeInfo, id)
    r.points = type(info) == "table" and math.max(1, plain(info.numSkillUps) or 1) or 1
    local gray = GHN.db and GHN.db.skillGray and GHN.db.skillGray[id]
    r.gray = gray or math.min(TOP, learn + 25)
    r.guess = not gray
    -- What comes back: only things that really sell, or a vendor's price.
    local back = r.item and vendorSell(r.item) or 0
    if r.item and GHN.SellsWell and call(GHN.SellsWell, GHN, "item:" .. r.item) then back = math.max(back, (price(r.item) or 0) * 0.95) end
    r.back = back * r.makes
    -- Never free in the plan, or one lucky price would swallow everything.
    r.net = math.max(r.cost - r.back, r.cost * 0.15)
    return r
  end

  -- Orange until 20 below gray, yellow until 10 below, then green.
  local function chance(r, s)
    if s >= r.gray then return 0 elseif s < r.gray - 20 then return 1 elseif s < r.gray - 10 then return 0.75 end
    return 0.35
  end

  function GHN:LevelPlan(line, from)
    local plan = {steps = {}, buy = {}, cost = 0, back = 0, from = from, to = from, unknown = 0}
    local pool, seen = {}, {}
    local me = from > 1 and mine(line)
    local function add(id, learn)
      if seen[id] then return end
      seen[id] = true
      local r = recipe(id, learn)
      if not r then return end
      if r.unknown then plan.unknown = plan.unknown + 1 return end
      -- The first time you make something is worth an extra point.
      local known = me and me.knows and me.knows[id]
      r.known = known == 0 or known == 1
      r.first = not (known == 0)
      pool[#pool + 1] = r
    end
    for id, learn in (LEARN[line] or ""):gmatch("(%d+):(%d+)") do add(tonumber(id), tonumber(learn)) end
    for id in pairs(me and me.knows or {}) do add(id, 1) end
    local s, crafts = from, 0
    while s < TOP and crafts < 400 do
      local best, bestCost, bestGain
      for _, r in ipairs(pool) do
        if r.learn <= s then
          local c = chance(r, s)
          if c > 0 then
            local gain = c * r.points + (r.first and 1 or 0)
            local each = r.net / gain
            if not bestCost or each < bestCost then best, bestCost, bestGain = r, each, gain end
          end
        end
      end
      if not best then
        -- Nothing to make yet: these start by breaking materials down.
        local nextUp
        for _, r in ipairs(pool) do if r.learn > s and chance(r, r.learn) > 0 and (not nextUp or r.learn < nextUp) then nextUp = r.learn end end
        if not nextUp then break end
        plan.steps[#plan.steps + 1] = {gap = GAP[line] or "Crafting orders, or your profession's quests", from = math.floor(s), to = nextUp}
        s = nextUp
      elseif bestCost > DEAR then
        plan.dear = true
        break
      else
      crafts = crafts + 1
      local last = plan.steps[#plan.steps]
      if not last or last.r ~= best then
        last = {r = best, n = 0, from = math.floor(s), bonus = best.first}
        plan.steps[#plan.steps + 1] = last
      end
      best.first = false
      last.n = last.n + 1
      s = math.min(TOP, s + bestGain)
      last.to = math.floor(s)
      plan.cost = plan.cost + best.cost; plan.back = plan.back + best.back
      for _, need in ipairs(best.needs) do plan.buy[need.item] = (plan.buy[need.item] or 0) + need.n end
      end
    end
    plan.to = math.floor(s)
    return plan
  end

  -- Window -------------------------------------------------------------------
  local win
  local function flat(f, bg, line)
    f:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    f:SetBackdropColor(unpack(bg)); f:SetBackdropBorderColor(unpack(line))
  end
  local BLUE, DARK, TRIM, STEEL = {.045, .24, .46, 1}, {.065, .105, .155, 1}, {1, .79, .36, .95}, {.34, .56, .73, .7}
  local function button(parent, label, w, click)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, 24); flat(b, DARK, STEEL)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); b.text:SetPoint("CENTER"); b.text:SetText(label)
    b:SetScript("OnClick", click)
    b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(unpack(TRIM)) end)
    b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(unpack(self.on and TRIM or STEEL)) end)
    function b:Mark(on) self.on = on; self:SetBackdropColor(unpack(on and BLUE or DARK)); self:SetBackdropBorderColor(unpack(on and TRIM or STEEL)) end
    return b
  end
  -- Look something up at the auction house, the same as typing it in.
  local function search(name)
    local bar = AuctionHouseFrame and AuctionHouseFrame:IsShown() and AuctionHouseFrame.SearchBar
    if not bar or not bar.SearchBox or not name then return false end
    if AuctionHouseFrame.SetDisplayMode and AuctionHouseFrameDisplayMode then pcall(AuctionHouseFrame.SetDisplayMode, AuctionHouseFrame, AuctionHouseFrameDisplayMode.Buy) end
    bar.SearchBox:SetText(name)
    if bar.StartSearch then bar:StartSearch() end
    return true
  end
  local function row(i)
    local b = win.rows[i]
    if b then return b end
    b = CreateFrame("Button", nil, win.body)
    b:SetSize(516, 24); b:SetPoint("TOPLEFT", 0, -(i - 1) * 25)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(.075, .38, .65, .35)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(20, 20); b.icon:SetPoint("LEFT", 74, 0); b.icon:SetTexCoord(.08, .92, .08, .92)
    b.lead = b:CreateFontString(nil, "OVERLAY", "GameFontNormal"); b.lead:SetPoint("LEFT", 4, 0); b.lead:SetWidth(66); b.lead:SetJustifyH("LEFT")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); b.text:SetPoint("LEFT", 100, 0); b.text:SetWidth(300); b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
    b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); b.right:SetPoint("RIGHT", -4, 0); b.right:SetJustifyH("RIGHT")
    b:SetScript("OnEnter", function(self)
      if not self.item then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.item)
      if self.needs then
        GameTooltip:AddLine(" "); GameTooltip:AddLine("Each one takes", 1, .82, .2)
        for _, n in ipairs(self.needs) do GameTooltip:AddLine(n.n .. " x " .. (itemName(n.item) or "?"), 1, 1, 1) end
      end
      if AuctionHouseFrame and AuctionHouseFrame:IsShown() then GameTooltip:AddLine("Click to search the auction house for it.", .5, .8, 1) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self) if self.item and not self.needs then search(itemName(self.item)) end end)
    win.rows[i] = b
    return b
  end
  local function make()
    win = CreateFrame("Frame", "GearHunterNavigatorLevel", UIParent, "BackdropTemplate")
    win:SetSize(570, 560); win:SetPoint("CENTER", 120, 20); win:SetFrameStrata("DIALOG"); win:SetClampedToScreen(true)
    flat(win, {.018, .034, .056, .985}, TRIM)
    win:EnableMouse(true); win:SetMovable(true); win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
    tinsert(UISpecialFrames, "GearHunterNavigatorLevel")
    local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); title:SetPoint("TOPLEFT", 14, -12); title:SetText("Level a profession")
    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", 2, 2)
    win.icons, win.rows = {}, {}
    for i, l in ipairs(LINES) do
      local b = CreateFrame("Button", nil, win, "BackdropTemplate")
      b:SetSize(38, 38); b:SetPoint("TOPLEFT", 14 + (i - 1) * 44, -38)
      b:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
      local t = b:CreateTexture(nil, "ARTWORK"); t:SetPoint("TOPLEFT", 2, -2); t:SetPoint("BOTTOMRIGHT", -2, 2); t:SetTexCoord(.08, .92, .08, .92)
      t:SetTexture(call(T and T.GetTradeSkillTexture, l[2]) or "Interface\\Icons\\INV_Misc_Book_09")
      b.pic = t
      b:SetScript("OnClick", function() win.pick = i; win.fromOne = nil; win.scroll:SetVerticalScroll(0); GHN:RefreshLevel() end)
      b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(profName(l)); GameTooltip:Show() end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      win.icons[i] = b
    end
    win.fromMe = button(win, "From my skill", 126, function() win.fromOne = false; GHN:RefreshLevel() end); win.fromMe:SetPoint("TOPLEFT", 14, -86)
    win.from1 = button(win, "From level 1", 126, function() win.fromOne = true; GHN:RefreshLevel() end); win.from1:SetPoint("LEFT", win.fromMe, "RIGHT", 6, 0)
    win.toMake = button(win, "What to make", 126, function() win.shop = false; win.scroll:SetVerticalScroll(0); GHN:RefreshLevel() end); win.toMake:SetPoint("LEFT", win.from1, "RIGHT", 18, 0)
    win.toBuy = button(win, "What to buy", 126, function() win.shop = true; win.scroll:SetVerticalScroll(0); GHN:RefreshLevel() end); win.toBuy:SetPoint("LEFT", win.toMake, "RIGHT", 6, 0)
    win.head = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); win.head:SetPoint("TOPLEFT", 14, -118); win.head:SetWidth(540); win.head:SetJustifyH("LEFT"); win.head:SetSpacing(3)
    win.scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate"); win.scroll:SetPoint("TOPLEFT", 14, -176); win.scroll:SetPoint("RIGHT", -34, 0)
    win.body = CreateFrame("Frame", nil, win.scroll); win.body:SetSize(516, 10); win.scroll:SetScrollChild(win.body)
    win.foot = win:CreateFontString(nil, "OVERLAY", "GameFontDisable"); win.foot:SetPoint("BOTTOMLEFT", 14, 10); win.foot:SetWidth(540); win.foot:SetJustifyH("LEFT"); win.foot:SetSpacing(2)
    win.scroll:SetPoint("BOTTOM", win.foot, "TOP", 0, 8)
    win:Hide()
  end

  function GHN:RefreshLevel()
    if not (win and win:IsShown()) then return end
    if not win.pick then -- start on a profession you have that isn't done
      for pass = 1, 2 do
        for i, l in ipairs(LINES) do
          local s = l[2] ~= 185 and mySkill(l[1], l[2])
          if s and (pass == 2 or s < TOP) and not win.pick then win.pick = i end
        end
      end
      win.pick = win.pick or 8
    end
    local l = LINES[win.pick]
    local skill = mySkill(l[1], l[2])
    if win.fromOne == nil then win.fromOne = not skill end
    if not skill then win.fromOne = true end
    for i, b in ipairs(win.icons) do
      b:SetBackdropBorderColor(unpack(i == win.pick and TRIM or {.2, .28, .36, 1}))
      b.pic:SetDesaturated(i ~= win.pick and not mySkill(LINES[i][1], LINES[i][2]))
    end
    win.fromMe:SetEnabled(skill ~= nil); win.fromMe:SetAlpha(skill and 1 or .45)
    win.fromMe:Mark(not win.fromOne); win.from1:Mark(win.fromOne == true); win.toMake:Mark(not win.shop); win.toBuy:Mark(win.shop == true)
    win.fromMe.text:SetText(skill and "From my skill, " .. skill or "Not learned here")
    for _, r in ipairs(win.rows) do r:Hide() end
    local from = win.fromOne and 1 or skill
    local name = profName(l)
    if from >= TOP then
      win.head:SetText(GOLD .. name .. "|r: you're already at " .. TOP .. "." .. "\nClick From level 1 to see the whole path anyway.")
      win.foot:SetText(""); win.body:SetHeight(10)
      return
    end
    local plan = self:LevelPlan(l[1], from)
    local n, guess, unnamed = 0, false, false
    local toSpend = 0
    if win.shop then
      local list = {}
      for item, count in pairs(plan.buy) do
        local have = owned(item)
        list[#list + 1] = {item = item, need = count, have = have, left = math.max(0, count - have), name = itemName(item)}
      end
      for _, i in ipairs(list) do i.cost = i.left * (price(i.item) or 0); toSpend = toSpend + i.cost end
      table.sort(list, function(a, b) if a.cost ~= b.cost then return a.cost > b.cost end return a.item < b.item end)
      for _, i in ipairs(list) do
        n = n + 1
        local r = row(n)
        r.item, r.needs = i.item, nil
        r.lead:SetText(i.left > 0 and i.left .. " x" or GREEN .. "have it|r")
        r.icon:SetTexture(call(C_Item and C_Item.GetItemIconByID, i.item) or 134400)
        r.text:SetText((i.name or "Loading...") .. (i.have > 0 and i.left > 0 and GREY .. "  (you have " .. i.have .. ")|r" or ""))
        r.right:SetText(i.left > 0 and money(i.cost) or "")
        if not i.name then unnamed = true; call(C_Item and C_Item.RequestLoadItemDataByID, i.item) end
        r:Show()
      end
    else
      for _, st in ipairs(plan.steps) do
        n = n + 1
        local r = row(n)
        if st.gap then
          r.item, r.needs = nil, nil
          r.lead:SetText(st.from .. " - " .. st.to); r.icon:SetTexture(134400); r.text:SetText(st.gap); r.right:SetText("")
        else
        r.item, r.needs = st.r.item, st.r.needs
        r.lead:SetText(st.from .. " - " .. st.to)
        r.icon:SetTexture((st.r.item and call(C_Item and C_Item.GetItemIconByID, st.r.item)) or st.r.icon or 134400)
        r.text:SetText("Make " .. st.n .. " " .. WHITE .. st.r.name .. "|r" .. (not st.r.known and st.r.learn > 1 and GREY .. "  learn at " .. st.r.learn .. "|r" or ""))
        r.right:SetText(money(st.r.cost * st.n))
        if st.r.guess then guess = true end
        for _, need in ipairs(st.r.needs) do if not itemName(need.item) then call(C_Item and C_Item.RequestLoadItemDataByID, need.item) end end
        end
        r:Show()
      end
      for item, count in pairs(plan.buy) do toSpend = toSpend + math.max(0, count - owned(item)) * (price(item) or 0) end
    end
    win.body:SetHeight(math.max(10, n * 25))
    local head = GOLD .. name .. "|r: " .. from .. " to " .. plan.to .. " for about " .. money(plan.cost)
    if toSpend < plan.cost * 0.98 then head = head .. ", or " .. money(toSpend) .. " with what you have" end
    head = head .. "."
    if plan.back >= 10000 then head = head .. "\nYou could get about " .. money(plan.back) .. " of that back by selling what you make." end
    if n == 0 and plan.dear then head = GOLD .. name .. "|r: you're at " .. from .. ". Nothing your trainer teaches is a cheap point from here."
    elseif n == 0 and not win.fromOne and not (mine(l[1]) and mine(l[1]).knows) then head = GOLD .. name .. "|r: you're at " .. from .. ". Open your " .. name .. " window once, so I can see your recipes."
    elseif n == 0 and plan.unknown == 0 then head = GOLD .. name .. "|r: you're at " .. from .. ". The recipes I know of don't give points any more."
    elseif n == 0 then head = GOLD .. name .. "|r: I need prices first.\nOpen the auction house and press Scan all prices, then come back." end
    win.head:SetText(head)
    local foot = {}
    if plan.dear then foot[#foot + 1] = ORANGE .. "After " .. plan.to .. " it costs over 300 gold a point.|r Crafting orders and recipes from vendors, drops and your specialization are the better way."
    elseif plan.to < TOP and n > 0 then foot[#foot + 1] = ORANGE .. "Trainer recipes run out at " .. plan.to .. ".|r From there, crafting orders and recipes from vendors, drops and your specialization." end
    if guess then foot[#foot + 1] = "Open your " .. name .. " window once and this gets more exact. The first of each item gives an extra point." 
    elseif n > 3 then foot[#foot + 1] = "The first of each item gives an extra point, so it hops around. See your trainer every 5 to 10 points." end
    if plan.unknown > 0 and n > 0 then foot[#foot + 1] = plan.unknown .. (plan.unknown == 1 and " recipe" or " recipes") .. " left out: no price for something in them yet." end
    win.foot:SetText(table.concat(foot, "\n"))
    if unnamed and not win.again then
      win.again = true
      C_Timer.After(1, function() win.again = nil; GHN:Safe("Level a profession", function() GHN:RefreshLevel() end) end)
    end
  end
  function GHN:ToggleLevel()
    if not win then make() end
    if win:IsShown() then win:Hide() return end
    win:Show()
    self:RefreshLevel()
  end
  SLASH_GHLEVEL1 = "/ghlevel"
  SlashCmdList.GHLEVEL = function() GHN:Safe("Level a profession", function() GHN:ToggleLevel() end) end

  -- Remember what vendors charge for materials the auction house doesn't have.
  local ev = CreateFrame("Frame")
  for _, e in ipairs({"MERCHANT_SHOW", "AUCTION_HOUSE_SHOW", "TRADE_SKILL_SHOW"}) do pcall(ev.RegisterEvent, ev, e) end
  local opener, profOpener
  ev:SetScript("OnEvent", function(_, e)
    C_Timer.After(0.3, function()
      GHN:Safe("Level a profession", function()
        if e == "MERCHANT_SHOW" and GHN.db then
          GHN.db.vendorPrices = type(GHN.db.vendorPrices) == "table" and GHN.db.vendorPrices or {}
          for i = 1, (call(GetMerchantNumItems) or 0) do
            local id = call(GetMerchantItemID, i)
            local info = call(C_MerchantFrame and C_MerchantFrame.GetItemInfo, i)
            if id and type(info) == "table" and not plain(info.hasExtendedCost) and (plain(info.price) or 0) > 0 then
              local _, _, _, _, _, class = GetItemInfoInstant(id)
              if plain(class) == 7 then GHN.db.vendorPrices[id] = math.ceil(info.price / math.max(1, plain(info.stackCount) or 1)) end
            end
          end
        elseif e == "AUCTION_HOUSE_SHOW" and not opener and AuctionHouseFrame then
          opener = CreateFrame("Button", nil, AuctionHouseFrame, "UIPanelButtonTemplate")
          GHN.auctionLevelButton = opener
          opener:SetSize(150, 22); opener:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "TOPRIGHT", -158, 1); opener:SetText("Level a profession")
          opener:SetScript("OnClick", function() GHN:ToggleLevel() end)
        end
      end)
    end)
  end)
end
