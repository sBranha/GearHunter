local ADDON, GHN = ...
-- Tells you when something in your bags is an upgrade for what you're
-- wearing (higher item level, an armor/weapon type your class can use,
-- and a level you can equip). Works for new loot and for anything you've
-- had before. One alert per item; /ghbag lists every bag upgrade now.

local function plain(v)
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g, h, i, j = pcall(fn, ...)
  if ok then return a, b, c, d, e, f, g, h, i, j end
end
local function say(t) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffd6bb78Navigator|r " .. t) end end
local function opt(k) if GHN.AlertOption then return GHN:AlertOption(k) end return true end

local SLOTS = {
  INVTYPE_HEAD = {1}, INVTYPE_NECK = {2}, INVTYPE_SHOULDER = {3}, INVTYPE_CLOAK = {15},
  INVTYPE_CHEST = {5}, INVTYPE_ROBE = {5}, INVTYPE_WRIST = {9}, INVTYPE_HAND = {10},
  INVTYPE_WAIST = {6}, INVTYPE_LEGS = {7}, INVTYPE_FEET = {8},
  INVTYPE_FINGER = {11, 12}, INVTYPE_TRINKET = {13, 14},
  INVTYPE_WEAPON = {16, 17}, INVTYPE_2HWEAPON = {16}, INVTYPE_WEAPONMAINHAND = {16},
  INVTYPE_WEAPONOFFHAND = {17}, INVTYPE_HOLDABLE = {17}, INVTYPE_SHIELD = {17},
  INVTYPE_RANGED = {16}, INVTYPE_RANGEDRIGHT = {16},
}
local SLOT_NAME = {[1]="Head",[2]="Neck",[3]="Shoulders",[15]="Back",[5]="Chest",[9]="Wrists",[10]="Hands",
  [6]="Waist",[7]="Legs",[8]="Feet",[11]="Ring",[12]="Ring",[13]="Trinket",[14]="Trinket",[16]="Main Hand",[17]="Off Hand"}

-- Armor type each class wears (armor class 4: 1 cloth, 2 leather, 3 mail, 4 plate).
local ARMOR = {WARRIOR=4, PALADIN=4, DEATHKNIGHT=4, HUNTER=3, SHAMAN=3, EVOKER=3,
  ROGUE=2, DRUID=2, MONK=2, DEMONHUNTER=2, MAGE=1, PRIEST=1, WARLOCK=1}
local ARMOR_SLOTS = {INVTYPE_HEAD=true, INVTYPE_SHOULDER=true, INVTYPE_CHEST=true, INVTYPE_ROBE=true,
  INVTYPE_WRIST=true, INVTYPE_HAND=true, INVTYPE_WAIST=true, INVTYPE_LEGS=true, INVTYPE_FEET=true}
-- Weapon types (weapon class 2 subclasses) each class can use.
local function set(...) local t = {} for _, v in ipairs({...}) do t[v] = true end return t end
local WEAPONS = {
  WARRIOR = set(0,1,2,3,4,5,6,7,8,10,13,15,18), PALADIN = set(0,1,4,5,6,7,8),
  DEATHKNIGHT = set(0,1,4,5,6,7,8), HUNTER = set(0,1,2,3,6,7,8,10,13,15,18),
  SHAMAN = set(0,1,4,5,10,13,15), EVOKER = set(0,1,4,5,7,8,10,13,15),
  ROGUE = set(0,2,3,4,7,13,15,18), DRUID = set(4,5,6,10,13,15), MONK = set(0,4,6,7,10,13),
  DEMONHUNTER = set(0,7,9,13,15), MAGE = set(7,10,15,19), PRIEST = set(4,10,15,19), WARLOCK = set(7,10,15,19),
}
local SHIELD = set("WARRIOR", "PALADIN", "SHAMAN")
local OFFHAND = set("MAGE", "PRIEST", "WARLOCK", "DRUID", "SHAMAN", "MONK", "PALADIN", "EVOKER")

local function ilvl(link)
  if not link then return nil end
  local v = C_Item and C_Item.GetDetailedItemLevelInfo and call(C_Item.GetDetailedItemLevelInfo, link)
  if not v and GetDetailedItemLevelInfo then v = call(GetDetailedItemLevelInfo, link) end
  return plain(v)
end

local function canUse(link, class)
  local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local _, _, _, equipLoc, _, classID, subID = call(getInstant, link)
  equipLoc, classID, subID = plain(equipLoc), plain(classID), plain(subID)
  if not equipLoc or not SLOTS[equipLoc] then return nil end
  if classID == 4 then
    if ARMOR_SLOTS[equipLoc] and subID ~= ARMOR[class] then return nil end
    if equipLoc == "INVTYPE_SHIELD" and not SHIELD[class] then return nil end
    if equipLoc == "INVTYPE_HOLDABLE" and not OFFHAND[class] then return nil end
    if equipLoc == "INVTYPE_CLOAK" or equipLoc == "INVTYPE_NECK" or equipLoc == "INVTYPE_FINGER" or equipLoc == "INVTYPE_TRINKET" then
      -- any type
    end
  elseif classID == 2 then
    if not (WEAPONS[class] and WEAPONS[class][subID]) then return nil end
  else
    return nil
  end
  -- Your current spec: the main stat must match (Strength, Agility or
  -- Intellect); shields only for specs that use them.
  local spec = GetSpecialization and GetSpecialization()
  if spec and GetSpecializationInfo then
    local _, _, _, _, role, primary = GetSpecializationInfo(spec)
    primary, role = plain(primary), plain(role)
    if equipLoc == "INVTYPE_SHIELD" and primary ~= 4 and role ~= "TANK" then return nil end
    local stats = (C_Item and C_Item.GetItemStats and call(C_Item.GetItemStats, link)) or (GetItemStats and call(GetItemStats, link))
    if type(stats) == "table" and primary then
      local has = {
        [1] = stats.ITEM_MOD_STRENGTH_SHORT, [2] = stats.ITEM_MOD_AGILITY_SHORT, [4] = stats.ITEM_MOD_INTELLECT_SHORT,
      }
      local anyPrimary = has[1] or has[2] or has[4] or stats.ITEM_MOD_AGILITY_STRENGTH_INTELLECT_SHORT
        or stats.ITEM_MOD_STRENGTH_AGILITY_SHORT or stats.ITEM_MOD_AGILITY_INTELLECT_SHORT or stats.ITEM_MOD_STRENGTH_INTELLECT_SHORT
      local fits = has[primary] or stats.ITEM_MOD_AGILITY_STRENGTH_INTELLECT_SHORT
        or (primary == 1 and (stats.ITEM_MOD_STRENGTH_AGILITY_SHORT or stats.ITEM_MOD_STRENGTH_INTELLECT_SHORT))
        or (primary == 2 and (stats.ITEM_MOD_STRENGTH_AGILITY_SHORT or stats.ITEM_MOD_AGILITY_INTELLECT_SHORT))
        or (primary == 4 and (stats.ITEM_MOD_AGILITY_INTELLECT_SHORT or stats.ITEM_MOD_STRENGTH_INTELLECT_SHORT))
      -- Items with no main stat (many rings, necks, trinkets) still count.
      if anyPrimary and not fits then return nil end
    end
  end
  -- Level requirement.
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local minLevel = select(5, call(getInfo, link))
  minLevel = plain(minLevel)
  if minLevel and UnitLevel and minLevel > (UnitLevel("player") or 0) then return nil end
  return equipLoc
end

-- Every item in your bags that beats what you wear: {link, slot, gain, level}.
function GHN:FindBagUpgrades()
  local out = {}
  local class = UnitClass and select(2, UnitClass("player"))
  if not class or not (C_Container and C_Container.GetContainerNumSlots) then return out end
  local equipped, unknown = {}, false
  for slot in pairs(SLOT_NAME) do
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    local lvl = link and ilvl(link)
    -- Right after logging in the game may not have your worn gear loaded yet:
    -- a worn item with no level (or a tiny one) would make everything in your
    -- bags look like a huge upgrade. Don't guess; try again in a moment.
    if link and (not lvl or lvl <= 1) then unknown = true end
    if GetInventoryItemID and not link and GetInventoryItemID("player", slot) then unknown = true end
    equipped[slot] = lvl or 0
  end
  if unknown then
    if not self._bagRetry then
      self._bagRetry = true
      C_Timer.After(3, function() self._bagRetry = nil; pcall(GHN.CheckBagUpgrades, GHN) end)
    end
    return out
  end
  local offhandIsWeapon = false
  do
    local link = GetInventoryItemLink and GetInventoryItemLink("player", 17)
    local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local _, _, _, _, _, cid = call(getInstant, link or 0)
    offhandIsWeapon = plain(cid) == 2
  end
  for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
    for i = 1, call(C_Container.GetContainerNumSlots, bag) or 0 do
      local link = plain(call(C_Container.GetContainerItemLink, bag, i))
      local loc = link and canUse(link, class)
      if loc then
        local lvl = ilvl(link)
        local slots = SLOTS[loc]
        if loc == "INVTYPE_WEAPON" and not offhandIsWeapon then slots = {16} end
        -- Compare with the weakest of the slots it can go in.
        local target, worst
        for _, s in ipairs(slots) do
          if not worst or equipped[s] < worst then target, worst = s, equipped[s] end
        end
        if lvl and worst and lvl > worst then
          out[#out + 1] = {link = link, slot = target, gain = lvl - worst, level = lvl, bag = bag, index = i}
        end
      end
    end
  end
  -- Two of the same kind (rings, trinkets, one-handers): the best goes to
  -- your weaker slot and the next best to the other slot, so two
  -- Spirit-Reavers read "Off Hand" and "Main Hand", not both "Off Hand".
  local groups, rest = {}, {}
  for _, u in ipairs(out) do
    local loc = select(4, call((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, u.link))
    local slots = SLOTS[plain(loc) or ""]
    if slots and #slots == 2 and not (loc == "INVTYPE_WEAPON" and not offhandIsWeapon) then
      local key = slots[1] .. "-" .. slots[2]
      groups[key] = groups[key] or {slots = slots, items = {}}
      table.insert(groups[key].items, u)
    else
      rest[#rest + 1] = u
    end
  end
  for _, g in pairs(groups) do
    table.sort(g.items, function(a, b) return a.level > b.level end)
    local order = {g.slots[1], g.slots[2]}
    table.sort(order, function(a, b) return equipped[a] < equipped[b] end)
    for i, u in ipairs(g.items) do
      local s = order[i]
      if s and u.level > equipped[s] then
        u.slot, u.gain = s, u.level - equipped[s]
        rest[#rest + 1] = u
      elseif not s then
        -- More than two candidates: only worth it if it beats the weaker slot.
        if u.level > equipped[order[1]] and u.level > g.items[2].level then rest[#rest + 1] = u end
      end
    end
  end
  out = rest
  table.sort(out, function(a, b) return a.gain > b.gain end)
  return out
end

local alerted = {}
local PAIRED = {[11]=true,[12]=true,[13]=true,[14]=true,[16]=true,[17]=true}
local function announce(list)
  -- Only the best item(s) for each slot: when your bags hold two upgrades for
  -- the same spot, you hear about the better one (two for rings, trinkets
  -- and one-handers), not a weaker one first.
  local perSlot = {}
  for _, u in ipairs(list) do
    local key = PAIRED[u.slot] and ((u.slot <= 12 and "ring") or (u.slot <= 14 and "trinket") or "hands") or u.slot
    perSlot[key] = (perSlot[key] or 0) + 1
    local limit = PAIRED[u.slot] and 2 or 1
    if perSlot[key] <= limit and not alerted[u.link] then
      alerted[u.link] = true
      local text = "|cff55ff77Upgrade in your bags:|r " .. u.link .. "  +" .. u.gain .. " item levels (" .. (SLOT_NAME[u.slot] or "?") .. ")"
      if opt("alertChat") then say(text) end
      if opt("alertBanner") and RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
        RaidNotice_AddMessage(RaidWarningFrame, "Upgrade in your bags: +" .. u.gain .. " " .. (SLOT_NAME[u.slot] or ""), ChatTypeInfo["RAID_WARNING"])
      end
      if opt("alertSound") and PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then
        pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST)
      end
      if GHN.ShowEquipPrompt then GHN:ShowEquipPrompt(u) end
    end
  end
end

local quietUntil = 0
local prompt
function GHN:CheckBagUpgrades()
  if not opt("bagUpgrades") then return end
  -- Right after gear is swapped a slot can be empty for a moment, which made
  -- leftovers (like an old shortsword) look like upgrades. Wait it out.
  local now = GetTime and GetTime() or 0
  if now < quietUntil then
    C_Timer.After(quietUntil - now + 0.2, function() pcall(GHN.CheckBagUpgrades, GHN) end)
    return
  end
  announce(self:FindBagUpgrades())
  if prompt and prompt:IsShown() then self:NextEquipPrompt() end
end

-- ------------------------------------------------------ one-click equip --
local function equipUpgrade(u)
  if not u then return end
  if InCombatLockdown and InCombatLockdown() then say("Can't change gear in combat. Try again after the fight.") return end
  local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName
  if not equip then say("This client can't equip from an addon.") return end
  quietUntil = (GetTime and GetTime() or 0) + 2.5
  local ok = pcall(equip, u.link, u.slot)
  if ok then say("Equipped " .. u.link .. ".") end
end
function GHN:ShowEquipPrompt(u)
  if not opt("bagUpgrades") then return end
  if not prompt then
    prompt = CreateFrame("Frame", "GearHunterNavigatorEquipPrompt", UIParent, "BackdropTemplate")
    prompt:SetSize(330, 74)
    prompt:SetPoint("TOP", UIParent, "TOP", 0, -150)
    prompt:SetFrameStrata("DIALOG")
    prompt:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
    prompt:SetBackdropColor(0.02, 0.05, 0.09, 0.95)
    prompt:SetBackdropBorderColor(0.3, 1, 0.45, 1)
    prompt:EnableMouse(true); prompt:SetMovable(true); prompt:RegisterForDrag("LeftButton")
    prompt:SetScript("OnDragStart", prompt.StartMoving)
    prompt:SetScript("OnDragStop", prompt.StopMovingOrSizing)
    prompt.icon = prompt:CreateTexture(nil, "ARTWORK")
    prompt.icon:SetSize(40, 40); prompt.icon:SetPoint("LEFT", 10, 0)
    prompt.title = prompt:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    prompt.title:SetPoint("TOPLEFT", prompt.icon, "TOPRIGHT", 8, 2); prompt.title:SetText("Upgrade in your bags")
    prompt.title:SetTextColor(0.4, 1, 0.5)
    prompt.item = prompt:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    prompt.item:SetPoint("TOPLEFT", prompt.title, "BOTTOMLEFT", 0, -3); prompt.item:SetWidth(170); prompt.item:SetJustifyH("LEFT")
    prompt.item:SetWordWrap(false)
    prompt.gain = prompt:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    prompt.gain:SetPoint("TOPLEFT", prompt.item, "BOTTOMLEFT", 0, -3)
    prompt.equip = CreateFrame("Button", nil, prompt, "UIPanelButtonTemplate")
    prompt.equip:SetSize(70, 24); prompt.equip:SetPoint("RIGHT", -28, 0); prompt.equip:SetText("EQUIP")
    prompt.close = CreateFrame("Button", nil, prompt, "UIPanelCloseButton")
    prompt.close:SetPoint("TOPRIGHT", 2, 2)
    prompt.close:SetScript("OnClick", function() prompt.queue = {}; prompt:Hide() end)
    prompt.equip:SetScript("OnClick", function()
      equipUpgrade(prompt.current)
      table.remove(prompt.queue, 1)
      C_Timer.After(0.6, function() GHN:NextEquipPrompt() end)
    end)
    prompt:SetScript("OnEnter", function(self)
      if self.current and GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); pcall(GameTooltip.SetHyperlink, GameTooltip, self.current.link); GameTooltip:Show()
      end
    end)
    prompt:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    prompt.queue = {}
    prompt:Hide()
  end
  for _, q in ipairs(prompt.queue) do if q.link == u.link then return end end
  table.insert(prompt.queue, u)
  if not prompt:IsShown() then self:NextEquipPrompt() end
end
function GHN:NextEquipPrompt()
  if not prompt then return end
  -- Drop anything no longer an upgrade (equipped, sold, or beaten).
  local still = {}
  for _, u in ipairs(self:FindBagUpgrades()) do still[u.link] = u end
  while prompt.queue[1] and not still[prompt.queue[1].link] do table.remove(prompt.queue, 1) end
  local u = prompt.queue[1] and still[prompt.queue[1].link]
  if not u then prompt:Hide() return end
  prompt.current = u
  local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local _, _, _, _, icon = call(getInstant, u.link)
  prompt.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  prompt.item:SetText(u.link)
  prompt.gain:SetText("+" .. u.gain .. " item levels  |  " .. (SLOT_NAME[u.slot] or ""))
  prompt:Show()
end

SLASH_GHBAG1 = "/ghbag"
SlashCmdList.GHBAG = function()
  local list = GHN:FindBagUpgrades()
  if #list == 0 then say("No upgrades in your bags right now.") return end
  say(#list .. " upgrade" .. (#list == 1 and "" or "s") .. " in your bags:")
  for _, u in ipairs(list) do
    say("  " .. u.link .. "  +" .. u.gain .. " (" .. (SLOT_NAME[u.slot] or "?") .. ")")
  end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
f:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
local pending = false
f:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_EQUIPMENT_CHANGED" then
    quietUntil = math.max(quietUntil, (GetTime and GetTime() or 0) + 1.5)
  end
  if event == "PLAYER_SPECIALIZATION_CHANGED" then
    if unit and unit ~= "player" then return end
    -- New spec, new rules: re-judge everything in your bags for it.
    wipe(alerted)
    if prompt then prompt.queue = {}; prompt:Hide() end
  end
  if pending then return end
  pending = true
  -- Let the game finish moving items (and item data load) before checking.
  local delay = event == "PLAYER_ENTERING_WORLD" and 6 or 1
  C_Timer.After(delay, function()
    pending = false
    pcall(GHN.CheckBagUpgrades, GHN)
  end)
end)

-- ------------------------------------------------------------ bag glow --
-- A pulsing green glow and arrow on the exact bag slot holding an upgrade,
-- in WoW's own bags (combined or separate). Cleared when it isn't one.
local marks = {}
local function markFor(button)
  local m = marks[button]
  if m then return m end
  m = CreateFrame("Frame", nil, button)
  m:SetAllPoints(button)
  m:SetFrameLevel(button:GetFrameLevel() + 5)
  local glow = m:CreateTexture(nil, "OVERLAY")
  glow:SetPoint("TOPLEFT", -3, 3); glow:SetPoint("BOTTOMRIGHT", 3, -3)
  glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(0.3, 1, 0.4, 1)
  glow:SetTexCoord(0.2, 0.8, 0.2, 0.8)
  local arrow = m:CreateTexture(nil, "OVERLAY", nil, 2)
  arrow:SetSize(16, 16)
  arrow:SetPoint("TOPLEFT", 1, -1)
  if not pcall(arrow.SetAtlas, arrow, "bags-greenarrow", false) then
    arrow:SetTexture("Interface\\Buttons\\UI-MicroStream-Green")
  end
  local ag = m:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(1); a:SetToAlpha(0.25); a:SetDuration(0.6)
  m.anim = ag
  m:Hide()
  marks[button] = m
  return m
end

local function eachBagButton(fn)
  local frames = {}
  if ContainerFrameCombinedBags then frames[#frames + 1] = ContainerFrameCombinedBags end
  for i = 1, 13 do
    local f = _G["ContainerFrame" .. i]
    if f then frames[#frames + 1] = f end
  end
  for _, f in ipairs(frames) do
    if f:IsShown() and f.EnumerateValidItems then
      for _, button in f:EnumerateValidItems() do fn(button) end
    end
  end
end

function GHN:RefreshBagGlow()
  local wanted = {}
  if opt("bagUpgrades") then
    for _, u in ipairs(self:FindBagUpgrades()) do wanted[u.bag .. ":" .. u.index] = true end
  end
  eachBagButton(function(button)
    local bag = button.GetBagID and button:GetBagID()
    local slot = button.GetID and button:GetID()
    local on = bag and slot and wanted[bag .. ":" .. slot]
    if on then
      local m = markFor(button)
      if not m:IsShown() then m:Show(); m.anim:Play() end
    elseif marks[button] then
      marks[button].anim:Stop(); marks[button]:Hide()
    end
  end)
end

-- Refresh when bags open or change; a light check once a second while open.
local glowTick = 0
local glow = CreateFrame("Frame")
glow:RegisterEvent("BAG_UPDATE_DELAYED")
glow:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
glow:RegisterEvent("BAG_CONTAINER_UPDATE")
glow:SetScript("OnEvent", function()
  if C_Timer then C_Timer.After(0.2, function() pcall(GHN.RefreshBagGlow, GHN) end) end
end)
glow:SetScript("OnUpdate", function(_, el)
  glowTick = glowTick + (el or 0)
  if glowTick < 1 then return end
  glowTick = 0
  local open = (ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown()) or (ContainerFrame1 and ContainerFrame1:IsShown())
  if open then pcall(GHN.RefreshBagGlow, GHN) end
end)
