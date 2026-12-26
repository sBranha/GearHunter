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
  win.scroll:SetPoint("TOPLEFT", 14, -42); win.scroll:SetPoint("BOTTOMRIGHT", -32, 12)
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
  local lines, saved = {}, store()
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
              (rec.knowledge > 0 and GREY .. "  (open the profession window, Specializations tab)|r" or "")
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
  win:Show(); self:RefreshProfessions()
end

SLASH_GHPROF1 = "/ghprof"
SlashCmdList.GHPROF = function() GHN:ToggleProfessions() end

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
