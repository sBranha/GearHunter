local _, GHN = ...
-- Top player talent builds: when the spec you're in has no talents set up
-- (no saved loadout, or points left unspent), offer the top build for it
-- (Raid, Mythic+ or Delves) and set it with one click. The builds live in
-- Data/TalentBuilds.lua and are refreshed each patch.

local function setButtonsSoon()
  -- New talents mean new abilities: once they're learned, lay out the
  -- buttons for this spec's rotation (RotationBars.lua).
  if GHN.SetRotationBar then C_Timer.After(2, function() pcall(GHN.SetRotationBar, GHN, true) end) end
end

local function say(msg)
  if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Gear Hunter Talents:|r " .. msg) end
end

local function plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local function currentSpec()
  local index = GetSpecialization and GetSpecialization()
  if not index then return end
  local id, name, _, icon = GetSpecializationInfo(index)
  return plain(id), plain(name), plain(icon)
end

-- Unspent talent points in the loadout you have on now.
local function unspentPoints()
  if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then return 0 end
  local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
  configID = ok and plain(configID)
  if not configID then return 0 end
  local okI, info = pcall(C_Traits.GetConfigInfo, configID)
  if not okI or type(info) ~= "table" or type(info.treeIDs) ~= "table" then return 0 end
  -- Count only the class and spec trees (the two biggest pools). Hero and
  -- bonus points have their own small pools and don't mean "talents not set".
  local seen, pools = {}, {}
  for _, treeID in ipairs(info.treeIDs) do
    local okC, currencies = pcall(C_Traits.GetTreeCurrencyInfo, configID, treeID, false)
    if okC and type(currencies) == "table" then
      for _, c in ipairs(currencies) do
        local id, q, max = plain(c.traitCurrencyID), plain(c.quantity), plain(c.maxQuantity)
        if id and not seen[id] and type(q) == "number" then
          seen[id] = true
          pools[#pools + 1] = {q = q, max = type(max) == "number" and max or 0}
        end
      end
    end
  end
  table.sort(pools, function(a, b) return a.max > b.max end)
  local total = 0
  for i = 1, math.min(2, #pools) do
    if pools[i].q > 0 then total = total + pools[i].q end
  end
  return total
end

local function savedLoadouts(specID)
  if not (C_ClassTalents and C_ClassTalents.GetConfigIDsBySpecID) then return {} end
  local ok, ids = pcall(C_ClassTalents.GetConfigIDsBySpecID, specID)
  return (ok and type(ids) == "table") and ids or {}
end

local function findLoadout(specID, name)
  for _, id in ipairs(savedLoadouts(specID)) do
    local ok, info = pcall(C_Traits.GetConfigInfo, id)
    if ok and type(info) == "table" and info.name == name then return id end
  end
end

-- Does this spec need talents set? Only when points are actually left
-- unspent (3 or more). A spec you've already filled in is left alone, even
-- if you never saved it as a named loadout.
function GHN:SpecNeedsTalents(specID)
  return unspentPoints() >= 3
end


-- Read a talent import string ourselves (the same format WoW's Import box
-- uses), so it works without WoW's talent window being open on this spec.
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64V = {}
for i = 1, #B64 do B64V[B64:sub(i, i)] = i - 1 end

local function reader(text)
  local bits, n = {}, 0
  for i = 1, #text do
    local v = B64V[text:sub(i, i)]
    if not v then return nil end
    for b = 0, 5 do n = n + 1; bits[n] = math.floor(v / 2 ^ b) % 2 end
  end
  local pos = 0
  return function(count)
    local val = 0
    for b = 0, count - 1 do
      pos = pos + 1
      val = val + (bits[pos] or 0) * 2 ^ b
    end
    return val
  end
end

local function buildEntries(code, specID, configID)
  local read = reader(code)
  if not read then return nil, "bad characters" end
  local version, codeSpec = read(8), read(16)
  for _ = 1, 16 do read(8) end -- tree hash
  if version ~= 2 then return nil, "string version " .. version end
  if codeSpec ~= specID then return nil, "string is for another spec" end
  local treeID = C_ClassTalents.GetTraitTreeForSpec and C_ClassTalents.GetTraitTreeForSpec(specID)
  if not treeID then
    local info = C_Traits.GetConfigInfo(configID)
    treeID = info and info.treeIDs and info.treeIDs[1]
  end
  if not treeID then return nil, "no talent tree" end
  local entries = {}
  for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
    local selected = read(1) == 1
    local purchased, partial, ranks, isChoice, choice = false, false, 0, false, 0
    if selected then
      purchased = read(1) == 1
      if purchased then
        partial = read(1) == 1
        if partial then ranks = read(6) end
        isChoice = read(1) == 1
        if isChoice then choice = read(2) + 1 end
      end
    end
    if selected then
      local node = C_Traits.GetNodeInfo(configID, nodeID)
      if node and node.ID and node.ID ~= 0 then
        local entryID
        if isChoice then entryID = node.entryIDs and node.entryIDs[choice]
        else entryID = (node.activeEntry and node.activeEntry.entryID) or (node.entryIDs and node.entryIDs[1]) end
        entries[#entries + 1] = {
          nodeID = node.ID,
          ranksGranted = purchased and 0 or (node.ranksGranted or 0),
          ranksPurchased = purchased and (partial and ranks or node.maxRanks) or 0,
          selectionEntryID = entryID,
        }
      end
    end
  end
  if #entries == 0 then return nil, "no talents in string" end
  return entries
end

local function loadName(build)
  return "GH " .. build[1]
end

-- After switching loadouts the game can leave the change waiting on the
-- "Apply Changes" button; press it for you.
local function commitPending()
  local active = C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID()
  if active and C_Traits.ConfigHasStagedChanges and C_Traits.ConfigHasStagedChanges(active) then
    if C_ClassTalents.CommitConfig then pcall(C_ClassTalents.CommitConfig, active)
    else pcall(C_Traits.CommitConfig, active) end
  end
end

-- Points the build leaves over (like the apex talent at the bottom of the
-- spec tree, which keeps unlocking ranks): spend them, topping up talents
-- you already have first, then anything else that's open.
local function spendLeftover()
  local configID = C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID()
  if not configID or unspentPoints() <= 0 then return end
  local info = C_Traits.GetConfigInfo(configID)
  if not info or not info.treeIDs then return end
  local spent = false
  for pass = 1, 2 do
    for _, treeID in ipairs(info.treeIDs) do
      for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
        local node = C_Traits.GetNodeInfo(configID, nodeID)
        local isChoice = node and node.type == (Enum.TraitNodeType and Enum.TraitNodeType.Selection)
        if node and node.ID ~= 0 and node.isVisible ~= false and not isChoice
          and (node.ranksPurchased or 0) < (node.maxRanks or 0)
          and (pass == 2 or (node.ranksPurchased or 0) > 0) then
          for _ = 1, (node.maxRanks or 0) - (node.ranksPurchased or 0) do
            local ok, done = pcall(C_Traits.PurchaseRank, configID, nodeID)
            if ok and done then spent = true else break end
          end
        end
      end
    end
  end
  return spent
end
GHN.SpendLeftoverTalents = spendLeftover

local function finishLoadout()
  pcall(spendLeftover)
  commitPending()
end

local function applyLoadout(specID, id, label)
  C_Timer.After(1.5, commitPending)
  C_Timer.After(4, finishLoadout)
  local ok, result = pcall(C_ClassTalents.LoadConfig, id, true)
  if ok and result ~= 0 and result ~= false then
    if C_ClassTalents.UpdateLastSelectedSavedConfigID then
      pcall(C_ClassTalents.UpdateLastSelectedSavedConfigID, specID, id)
    end
    say("Set your talents to the top " .. label .. " build.")
    setButtonsSoon()
    return true
  end
  say("Couldn't switch to " .. label .. " yet. Open your talents (N) and pick it from the loadout list.")
end

function GHN:ApplyTopBuild(specID, build)
  if InCombatLockdown and InCombatLockdown() then
    say("You're in combat. Try again once you're out.")
    return
  end
  if build.starter then
    local ok = pcall(C_ClassTalents.SetStarterBuildActive, true)
    if ok then
      say("Set your talents to Blizzard's recommended build.")
      C_Timer.After(1.5, function() pcall(GHN.SpendLeftoverTalents) end)
      C_Timer.After(2, function()
        local a = C_ClassTalents.GetActiveConfigID()
        if a and C_Traits.ConfigHasStagedChanges and C_Traits.ConfigHasStagedChanges(a) then pcall(C_ClassTalents.CommitConfig, a) end
        if GHN.SetRotationBar then pcall(GHN.SetRotationBar, GHN, true) end
      end)
    else
      say("Couldn't switch to Blizzard's recommended build. Open talents (N) and pick Starter Build from the loadout list.")
    end
    return
  end
  local name = loadName(build)
  -- Already imported before? Just switch to it.
  local existing = findLoadout(specID, name)
  if existing then return applyLoadout(specID, existing, build[1]) end

  local configID = C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID()
  local okB, entries, why = pcall(buildEntries, build[2], specID, configID)
  if not okB then entries, why = nil, tostring(entries) end
  local imported, err = false, why
  if entries and C_ClassTalents.ImportLoadout then
    local okI, res, msg = pcall(C_ClassTalents.ImportLoadout, configID, entries, name)
    imported = okI and res ~= false
    err = (not okI and tostring(res)) or msg
  end
  if not imported then
    -- Fall back to WoW's own talent window import.
    if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_PlayerSpells") end
    local talents = PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame
    if talents and talents.ImportLoadout then
      local ok, success, e2 = pcall(talents.ImportLoadout, talents, build[2], name)
      imported = ok and success ~= false
      err = err or e2
    end
  end
  if not imported then
    say("Couldn't set that build (" .. tostring(err or "unknown") .. "). Your talents weren't changed.")
    return
  end
  -- The import saves a new loadout; switch to it once the game has made it.
  local tries = 0
  local function finish()
    tries = tries + 1
    local id = findLoadout(specID, name)
    if id then
      local active = C_ClassTalents.GetLastSelectedSavedConfigID and C_ClassTalents.GetLastSelectedSavedConfigID(specID)
      if active ~= id then applyLoadout(specID, id, build[1])
      else say("Set your talents to the top " .. build[1] .. " build."); setButtonsSoon() end
    elseif tries < 6 then
      C_Timer.After(0.5, finish)
    else
      say("Saved the " .. build[1] .. " build. Open your talents (N) to check it.")
    end
  end
  C_Timer.After(0.5, finish)
end

local box
local function makeBox()
  box = CreateFrame("Frame", "GearHunterNavigatorTalentPrompt", UIParent, "BackdropTemplate")
  box:SetPoint("TOP", UIParent, "TOP", 0, -240)
  box:SetFrameStrata("DIALOG")
  box:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
  box:SetBackdropColor(0.02, 0.05, 0.09, 0.95)
  box:SetBackdropBorderColor(1, 0.8, 0.25, 1)
  box:EnableMouse(true); box:SetMovable(true); box:RegisterForDrag("LeftButton")
  box:SetScript("OnDragStart", box.StartMoving)
  box:SetScript("OnDragStop", box.StopMovingOrSizing)
  box.icon = box:CreateTexture(nil, "ARTWORK")
  box.icon:SetSize(36, 36); box.icon:SetPoint("TOPLEFT", 10, -10)
  box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  box.title:SetPoint("TOPLEFT", box.icon, "TOPRIGHT", 8, -1)
  box.title:SetTextColor(1, 0.82, 0.2)
  box.sub = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  box.sub:SetPoint("TOPLEFT", box.title, "BOTTOMLEFT", 0, -3)
  box.close = CreateFrame("Button", nil, box, "UIPanelCloseButton")
  box.close:SetPoint("TOPRIGHT", 2, 2)
  box.close:SetScript("OnClick", function() box:Hide() end)
  box.buttons = {}
  box:Hide()
end

function GHN:ShowTalentPrompt(force)
  local specID, specName, icon = currentSpec()
  if not specID then return end
  local data = GHN.TalentBuilds and GHN.TalentBuilds[specID]
  -- Specs with no saved top build get WoW's own recommended build instead.
  local hasStarter = C_ClassTalents and C_ClassTalents.GetHasStarterBuild and C_ClassTalents.GetHasStarterBuild()
  if not data then
    if hasStarter then
      data = {{"Blizzard's recommended build", nil, starter = true}}
    else
      if force then say("No top build saved for " .. (specName or "this spec") .. " yet.") end
      return
    end
  end
  if not box then makeBox() end
  box.icon:SetTexture(icon or 134400)
  box.title:SetText("Set your " .. (specName or "") .. " talents?")
  box.sub:SetText("Top player builds, patch " .. (GHN.TalentBuildsPatch or "?") .. ". Pick one:")
  for _, b in ipairs(box.buttons) do b:Hide() end
  local y = -54
  for i, build in ipairs(data) do
    local b = box.buttons[i]
    if not b then
      b = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
      b:SetSize(300, 24)
      box.buttons[i] = b
    end
    b:ClearAllPoints(); b:SetPoint("TOP", box, "TOP", 0, y)
    b:SetText(build[1])
    b:SetScript("OnClick", function()
      box:Hide()
      GHN:ApplyTopBuild(specID, build)
    end)
    b:Show()
    y = y - 28
  end
  box:SetSize(330, -y + 10)
  box:Show()
end

-- Ask once per spec per session, when you log in or change spec.
local asked = {}
local function check()
  local specID = currentSpec()
  if not specID or asked[specID] then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local hasStarter = C_ClassTalents and C_ClassTalents.GetHasStarterBuild and C_ClassTalents.GetHasStarterBuild()
  if not (GHN.TalentBuilds and GHN.TalentBuilds[specID]) and not hasStarter then return end
  if GHN:SpecNeedsTalents(specID) then
    asked[specID] = true
    GHN:ShowTalentPrompt()
  end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
f:RegisterEvent("TRAIT_CONFIG_UPDATED")
f:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
  if event == "TRAIT_CONFIG_UPDATED" then
    -- Talents just changed; nothing to ask unless we haven't asked yet.
    C_Timer.After(1, function() pcall(check) end)
    return
  end
  C_Timer.After(event == "PLAYER_ENTERING_WORLD" and 8 or 2, function() pcall(check) end)
end)

SLASH_GHTALENTS1 = "/ghtalents"
SlashCmdList.GHTALENTS = function()
  say("Unspent points right now: " .. tostring(unspentPoints()) .. ".")
  GHN:ShowTalentPrompt(true)
end
