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

-- who = {level, primary, role} checks another character; without it, you.
local function canUse(link, class, who)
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
  if who or (spec and GetSpecializationInfo) then
    local role, primary
    if who then role, primary = who.role, who.primary
    else role, primary = select(5, GetSpecializationInfo(spec)) end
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
  -- The game's own word on it: class-only and race-only pieces.
  if not who and C_PlayerInfo and C_PlayerInfo.CanUseItem then
    local id = plain((call(getInstant, link)))
    if id and plain((call(C_PlayerInfo.CanUseItem, id))) == false then return nil end
  end
  local level = who and who.level or (not who and UnitLevel and UnitLevel("player")) or 0
  if minLevel and minLevel > level then return nil end
  return equipLoc
end

-- Every item in your bags that beats what you wear: {link, slot, gain, level}.
-- more = other containers to look in too (the open bank). Second result is
-- true while something there is still loading.
function GHN:FindBagUpgrades(more)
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
    return out, true
  end
  local offhandIsWeapon, twoHander = false, false
  do
    local getLoc = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local mainLoc = plain(select(4, call(getLoc, GetInventoryItemLink and GetInventoryItemLink("player", 16) or 0)))
    twoHander = equipped[17] == 0 and (mainLoc == "INVTYPE_2HWEAPON" or mainLoc == "INVTYPE_RANGED" or mainLoc == "INVTYPE_RANGEDRIGHT")
    local link = GetInventoryItemLink and GetInventoryItemLink("player", 17)
    local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local _, _, _, _, _, cid = call(getInstant, link or 0)
    offhandIsWeapon = plain(cid) == 2
  end
  local where, waiting = {}, false
  for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do where[#where + 1] = bag end
  for _, bag in ipairs(more or {}) do where[#where + 1] = bag end
  for _, bag in ipairs(where) do
    for i = 1, call(C_Container.GetContainerNumSlots, bag) or 0 do
      local link = plain(call(C_Container.GetContainerItemLink, bag, i))
      if more and link and C_Item and C_Item.IsItemDataCachedByID then
        local id = plain((call(C_Item.GetItemInfoInstant or GetItemInfoInstant, link)))
        if id and plain(call(C_Item.IsItemDataCachedByID, id)) == false then
          waiting = true; call(C_Item.RequestLoadItemDataByID, id); link = nil
        end
      end
      local loc = link and canUse(link, class)
      if loc then
        local lvl = ilvl(link)
        local slots = SLOTS[loc]
        if loc == "INVTYPE_WEAPON" and not offhandIsWeapon then slots = {16} end
        -- Compare with the weakest of the slots it can go in.
        local target, worst
        for _, s in ipairs(slots) do
          -- With a two-hander the off hand is meant to be empty.
          if not (s == 17 and twoHander) and (not worst or equipped[s] < worst) then target, worst = s, equipped[s] end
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
  return out, waiting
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

-- ===================================================== all characters ==
-- Remembers what every character on this account is carrying, so item
-- tooltips can say how many you own and where, and Navigator can tell you when
-- another character holds a better piece of gear you could send over.
-- WoW only shows a character's things while you're logged in to it, and a bank,
-- mailbox or guild bank only while it's open, so each is read when you visit it.
do
  local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local atBank, atMail = false, false

  local function root()
    if not GHN.db then return nil end
    local r = GHN.db.altItems
    if type(r) ~= "table" then r = {}; GHN.db.altItems = r end
    r.chars, r.warband, r.guilds = r.chars or {}, r.warband or {}, r.guilds or {}
    return r
  end
  local function myKey()
    local name, realm = plain(call(UnitName, "player")), plain(call(GetRealmName))
    if not name or not realm then return nil end
    return name .. "-" .. realm, name, realm
  end
  local function me()
    local r, key, name, realm = root(), myKey()
    if not r or not key then return nil end
    local c = r.chars[key]
    if type(c) ~= "table" then c = {}; r.chars[key] = c end
    c.name, c.realm = name, realm
    c.class = plain(select(2, call(UnitClass, "player"))) or c.class
    c.seen = time and time() or 0
    return c, key
  end

  -- Can this piece still reach another character? Unbound gear can be mailed;
  -- warbound gear can go through the Warband bank. Soulbound gear can't.
  local function canSend(bag, slot, info)
    if plain(info.isBound) == false then return true end
    if C_Bank and C_Bank.IsItemAllowedInBankType and Enum and Enum.BankType and ItemLocation then
      local ok, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
      if ok and loc then return plain(call(C_Bank.IsItemAllowedInBankType, Enum.BankType.Account, loc)) == true end
    end
    return false
  end
  local function isGear(id)
    local _, _, _, loc, _, classID = call(getInstant, id)
    classID = plain(classID)
    return (classID == 2 or classID == 4) and SLOTS[plain(loc) or ""] ~= nil
  end
  -- Reads containers into {items = {[itemID] = count}, gear = {links}}.
  -- Returns nil when none of them can be read right now.
  local function readBags(list)
    local out, readable = {items = {}, gear = {}}, false
    for _, bag in ipairs(list) do
      local n = plain(call(C_Container.GetContainerNumSlots, bag)) or 0
      if n > 0 then readable = true end
      for slot = 1, n do
        local info = call(C_Container.GetContainerItemInfo, bag, slot)
        local id = type(info) == "table" and plain(info.itemID)
        if id then
          out.items[id] = (out.items[id] or 0) + (plain(info.stackCount) or 1)
          local link = plain(info.hyperlink)
          if link and isGear(id) and canSend(bag, slot, info) then out.gear[#out.gear + 1] = link end
        end
      end
    end
    return readable and out or nil
  end
  local function bankTabs(kind)
    local want = Enum and Enum.BankType and Enum.BankType[kind]
    if want == nil or not C_Bank then return {} end
    if C_Bank.CanViewBank and plain(call(C_Bank.CanViewBank, want)) == false then return {} end
    local ids = call(C_Bank.FetchPurchasedBankTabIDs, want)
    return type(ids) == "table" and ids or {}
  end

  local function readCarried()
    local c = me()
    if not c or not (C_Container and C_Container.GetContainerNumSlots) then return end
    local list = {}
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do list[#list + 1] = bag end
    c.bags = readBags(list) or c.bags
    local worn = {}
    for slot = 1, 19 do
      local id = plain(call(GetInventoryItemID, "player", slot))
      if id then worn[id] = (worn[id] or 0) + 1 end
    end
    c.worn = {items = worn}
    -- What this character wears and which spec it plays, so loot on your other
    -- characters can be compared with it. Kept only when all of it is readable.
    local levels, complete = {}, true
    for slot in pairs(SLOT_NAME) do
      local id = plain(call(GetInventoryItemID, "player", slot))
      if id then
        local link = plain(call(GetInventoryItemLink, "player", slot))
        local ready = not (C_Item and C_Item.IsItemDataCachedByID) or plain(call(C_Item.IsItemDataCachedByID, id)) ~= false
        local lvl = link and ready and ilvl(link)
        if lvl and lvl > 1 then levels[slot] = lvl else complete = false end
      else
        levels[slot] = 0
      end
    end
    local spec = plain(call(GetSpecialization))
    local role, primary
    if spec then role, primary = select(5, call(GetSpecializationInfo, spec)) end
    if complete then
      local main, off = call(GetInventoryItemLink, "player", 16), call(GetInventoryItemLink, "player", 17)
      local loc = plain(select(4, call(getInstant, main or 0)))
      c.wear = {
        levels = levels, level = plain(call(UnitLevel, "player")), role = plain(role), primary = plain(primary),
        offWeapon = plain(select(6, call(getInstant, off or 0))) == 2,
        twoHander = levels[17] == 0 and (loc == "INVTYPE_2HWEAPON" or loc == "INVTYPE_RANGED" or loc == "INVTYPE_RANGEDRIGHT"),
      }
    end
    if GHN.CheckLootForAlts then GHN:CheckLootForAlts(c) end
  end
  local function readBank()
    if not atBank then return end
    local c, r = me(), root()
    if not c then return end
    c.bank = readBags(bankTabs("Character")) or c.bank
    local w = readBags(bankTabs("Account"))
    if w then r.warband = w end
  end
  local function readMail()
    if not atMail or not GetInboxNumItems then return end
    local c = me()
    if not c then return end
    local items = {}
    for i = 1, plain(call(GetInboxNumItems)) or 0 do
      local cod = plain(select(6, call(GetInboxHeaderInfo, i))) or 0
      if cod == 0 then
        for j = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
          local _, id, _, count = call(GetInboxItem, i, j)
          id = plain(id)
          if id then items[id] = (items[id] or 0) + (plain(count) or 1) end
        end
      end
    end
    c.mail = {items = items}
  end
  local function readGuildTab()
    local r = root()
    local guild, _, _, realm = call(GetGuildInfo, "player")
    guild = plain(guild)
    local tab = plain(call(GetCurrentGuildBankTab))
    if not r or not guild or not tab or not GetGuildBankItemLink then return end
    local key = guild .. "-" .. (plain(realm) or plain(call(GetRealmName)) or "?")
    local g = r.guilds[key] or {name = guild, tabs = {}}
    r.guilds[key] = g
    local items = {}
    for slot = 1, (MAX_GUILDBANK_SLOTS_PER_TAB or 98) do
      local link = plain(call(GetGuildBankItemLink, tab, slot))
      local id = link and plain(call(getInstant, link))
      if id then
        local _, count = call(GetGuildBankItemInfo, tab, slot)
        items[id] = (items[id] or 0) + (plain(count) or 1)
      end
    end
    g.tabs[tab] = items
  end

  local function displayName(c, key)
    local col = RAID_CLASS_COLORS and c.class and RAID_CLASS_COLORS[c.class]
    local text = c.name or key
    local _, _, realm = myKey()
    if c.realm and realm and c.realm ~= realm then text = text .. "-" .. c.realm end
    return col and col.colorStr and ("|c" .. col.colorStr .. text .. "|r") or text
  end

  -- How many of an item you own: total, and one row per place.
  function GHN:CountOwned(id)
    local r, total, rows = root(), 0, {}
    if not r or not id then return 0, rows end
    local _, mine = nil, (myKey())
    for key, c in pairs(r.chars) do
      local sum, parts = 0, {}
      for _, place in ipairs({{"bags", "bags"}, {"bank", "bank"}, {"mail", "mail"}, {"worn", "wearing"}}) do
        local n = c[place[1]] and c[place[1]].items and c[place[1]].items[id]
        if n then sum = sum + n; parts[#parts + 1] = n .. " " .. place[2] end
      end
      if sum > 0 then
        total = total + sum
        rows[#rows + 1] = {name = displayName(c, key), count = sum, detail = table.concat(parts, ", "), mine = key == mine}
      end
    end
    table.sort(rows, function(a, b)
      if a.mine ~= b.mine then return a.mine end
      if a.count ~= b.count then return a.count > b.count end
      return a.name < b.name
    end)
    local w = r.warband.items and r.warband.items[id]
    if w then total = total + w; rows[#rows + 1] = {name = "Warband bank", count = w, detail = tostring(w)} end
    -- A guild bank is shared, so it is listed but not counted as yours.
    for _, g in pairs(r.guilds) do
      local n = 0
      for _, items in pairs(g.tabs or {}) do n = n + (items[id] or 0) end
      if n > 0 then rows[#rows + 1] = {name = (g.name or "Guild") .. " guild bank", count = n, detail = tostring(n), guild = true} end
    end
    return total, rows
  end

  -- Gear on other characters (or in the Warband bank) that beats what this
  -- character is wearing. Second result is true while item data is loading.
  function GHN:FindAltGear()
    local out, waiting = {}, false
    local r, class = root(), plain(select(2, call(UnitClass, "player")))
    if not r or not class then return out, false end
    local equipped = {}
    local function loaded(id)
      if not (C_Item and C_Item.IsItemDataCachedByID) or plain(call(C_Item.IsItemDataCachedByID, id)) ~= false then return true end
      if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
      waiting = true
      return false
    end
    for slot in pairs(SLOT_NAME) do
      local id = plain(call(GetInventoryItemID, "player", slot))
      if id then
        local link = plain(call(GetInventoryItemLink, "player", slot))
        local lvl = link and loaded(id) and ilvl(link)
        -- Worn gear that can't be read yet would make everything look better.
        if not lvl or lvl <= 1 then return out, true end
        equipped[slot] = lvl
      else
        equipped[slot] = 0
      end
    end
    local function wornInfo(slot)
      local link = plain(call(GetInventoryItemLink, "player", slot))
      local _, _, _, loc, _, cid = call(getInstant, link or 0)
      return plain(loc), plain(cid)
    end
    local mainLoc = wornInfo(16)
    local _, offClass = wornInfo(17)
    local twoHander = equipped[17] == 0 and (mainLoc == "INVTYPE_2HWEAPON" or mainLoc == "INVTYPE_RANGED" or mainLoc == "INVTYPE_RANGEDRIGHT")
    local function consider(link, owner, where)
      local id, _, _, loc = call(getInstant, link)
      id, loc = plain(id), plain(loc)
      if not id or not loaded(id) then return end
      if not canUse(link, class) then return end
      local slots = SLOTS[loc]
      if loc == "INVTYPE_WEAPON" and offClass ~= 2 then slots = {16} end
      local target, worst
      for _, s in ipairs(slots) do
        -- With a two-hander the off hand is meant to be empty.
        if not (s == 17 and twoHander) and (not worst or equipped[s] < worst) then target, worst = s, equipped[s] end
      end
      local lvl = ilvl(link)
      if lvl and worst and lvl > worst then
        out[#out + 1] = {link = link, slot = target, gain = lvl - worst, level = lvl, owner = owner, where = where}
      end
    end
    local mine = (myKey())
    for key, c in pairs(r.chars) do
      if key ~= mine then
        for _, place in ipairs({"bags", "bank"}) do
          for _, link in ipairs(c[place] and c[place].gear or {}) do consider(link, displayName(c, key), place) end
        end
      end
    end
    for _, link in ipairs(r.warband.gear or {}) do consider(link, "Warband bank", nil) end
    table.sort(out, function(a, b)
      if a.gain ~= b.gain then return a.gain > b.gain end
      return a.link < b.link
    end)
    return out, waiting
  end

  local bestBySlot, told, retries = {}, {}, 0
  local function line(u)
    return u.link .. "  +" .. u.gain .. " item levels (" .. (SLOT_NAME[u.slot] or "?") .. ") - " .. u.owner .. (u.where and (", " .. u.where) or "")
  end
  function GHN:CheckAltGear()
    if not opt("altGear") then bestBySlot = {}; return end
    local list, waiting = self:FindAltGear()
    if waiting and retries < 8 then
      retries = retries + 1
      C_Timer.After(2, function() pcall(GHN.CheckAltGear, GHN) end)
      return
    end
    retries = 0
    bestBySlot = {}
    local fresh = {}
    for _, u in ipairs(list) do
      if not bestBySlot[u.slot] then
        bestBySlot[u.slot] = u
        if not told[u.link] then told[u.link] = true; fresh[#fresh + 1] = u end
      end
    end
    if #fresh == 0 or not opt("alertChat") then return end
    say("|cff55ff77Better gear on your other characters:|r")
    for i = 1, math.min(3, #fresh) do say("  " .. line(fresh[i])) end
    if #fresh > 3 then say("  ...and " .. (#fresh - 3) .. " more. Type /ghalts to see them all.") end
  end

  -- Loot for your other characters ------------------------------------------
  -- Which other characters a piece would be an upgrade for, best gain first.
  -- Second result is true while the item is still loading.
  function GHN:AltsWhoWant(link)
    local out, r = {}, root()
    local id, _, _, loc = call(getInstant, link)
    id, loc = plain(id), plain(loc)
    if not r or not id or not SLOTS[loc or ""] then return out, false end
    if C_Item and C_Item.IsItemDataCachedByID and plain(call(C_Item.IsItemDataCachedByID, id)) == false then
      if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
      return out, true
    end
    local lvl = ilvl(link)
    if not lvl then return out, true end
    local mine = (myKey())
    for key, c in pairs(r.chars) do
      local w = c.wear
      if key ~= mine and type(w) == "table" and c.class and canUse(link, c.class, w) then
        local slots = SLOTS[loc]
        if loc == "INVTYPE_WEAPON" and not w.offWeapon then slots = {16} end
        local target, worst
        for _, s in ipairs(slots) do
          local have = w.levels[s] or 0
          if not (s == 17 and w.twoHander) and (not worst or have < worst) then target, worst = s, have end
        end
        if worst and lvl > worst then
          out[#out + 1] = {name = displayName(c, key), gain = lvl - worst, slot = target, key = key}
        end
      end
    end
    table.sort(out, function(a, b)
      if a.gain ~= b.gain then return a.gain > b.gain end
      return a.key < b.key
    end)
    return out, false
  end

  local before, saidFor
  local function announceForAlts(link, tries)
    local list, waiting = GHN:AltsWhoWant(link)
    if waiting then
      if tries < 6 then C_Timer.After(1, function() pcall(announceForAlts, link, tries + 1) end) end
      return
    end
    if #list == 0 then return end
    -- If you need it yourself, the bag upgrade alert already says so.
    for _, u in ipairs(GHN:FindBagUpgrades()) do if u.link == link then return end end
    local names = {}
    for i = 1, math.min(3, #list) do names[i] = list[i].name .. " +" .. list[i].gain end
    if #list > 3 then names[#names + 1] = (#list - 3) .. " more" end
    if opt("alertChat") then
      say("|cff55ff77Upgrade for another character:|r " .. link .. " (" .. (SLOT_NAME[list[1].slot] or "?") .. ") - " .. table.concat(names, ", ") .. ". You can send it.")
    end
    if opt("alertBanner") and RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
      RaidNotice_AddMessage(RaidWarningFrame, "Upgrade for " .. list[1].name .. ": +" .. list[1].gain .. " " .. (SLOT_NAME[list[1].slot] or ""), ChatTypeInfo["RAID_WARNING"])
    end
    if opt("alertSound") and PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST) end
  end
  -- c.bags.gear holds only account bound and bind on equip pieces (see canSend).
  function GHN:CheckLootForAlts(c)
    local now = {}
    for _, link in ipairs(c.bags and c.bags.gear or {}) do now[link] = true end
    local old = before
    before, saidFor = now, saidFor or {}
    -- The first look after login, and moving things at the bank or mailbox,
    -- isn't new loot.
    if not old or atBank or atMail or not opt("altLoot") then return end
    for link in pairs(now) do
      if not old[link] and not saidFor[link] then
        saidFor[link] = true
        announceForAlts(link, 0)
      end
    end
  end

  -- Tooltip ----------------------------------------------------------------
  local function addToTooltip(tooltip, data)
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    local id = type(data) == "table" and plain(data.id)
    if type(id) ~= "number" then return end
    if opt("itemCounts") and id ~= 6948 then
      local total, rows = GHN:CountOwned(id)
      if #rows > 0 then
        tooltip:AddLine(" ")
        if total > 0 then tooltip:AddDoubleLine("You own", tostring(total), .84, .73, .47, 1, 1, 1) end
        for i = 1, math.min(8, #rows) do
          tooltip:AddDoubleLine("  " .. rows[i].name, rows[i].detail, .8, .85, .95, .8, .85, .95)
        end
        if #rows > 8 then tooltip:AddLine("  ...and " .. (#rows - 8) .. " more", .6, .6, .6) end
      end
    end
    if opt("altLoot") and before then
      local link = plain(data.hyperlink) or (tooltip.GetItem and plain(select(2, call(tooltip.GetItem, tooltip))))
      if link and before[link] then
        local list = GHN:AltsWhoWant(link)
        for i = 1, math.min(3, #list) do
          tooltip:AddLine("Upgrade for " .. list[i].name .. ": +" .. list[i].gain, .35, 1, .5)
        end
      end
    end
    if opt("altGear") then
      for slot, u in pairs(bestBySlot) do
        if plain(call(GetInventoryItemID, "player", slot)) == id then
          tooltip:AddLine("Better one on " .. u.owner .. (u.where and (" (" .. u.where .. ")") or "") .. ": +" .. u.gain, .35, 1, .5)
          tooltip:AddLine("  " .. u.link)
          break
        end
      end
    end
  end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data) pcall(addToTooltip, tooltip, data) end)
  end

  SLASH_GHALTS1 = "/ghalts"
  SlashCmdList.GHALTS = function(msg)
    local r = root()
    if not r then return end
    local gone = type(msg) == "string" and msg:match("^%s*forget%s+(.-)%s*$")
    if gone and gone ~= "" then
      local hit = false
      for key, c in pairs(r.chars) do
        if key:lower() == gone:lower() or (c.name or ""):lower() == gone:lower() then 
          r.chars[key] = nil; hit = true
          if type(GHN.db.profWeekly) == "table" then GHN.db.profWeekly[key] = nil end
          if type(GHN.db.mountLocks) == "table" then GHN.db.mountLocks[key] = nil end
        end
      end
      say(hit and ("Forgot " .. gone .. ".") or ("I don't have a character called " .. gone .. "."))
      return
    end
    local list, waiting = GHN:FindAltGear()
    if waiting then say("Still loading item details. Try again in a few seconds.") end
    if #list == 0 and not waiting then say("None of your other characters has better gear you could use right now.") end
    for i = 1, math.min(12, #list) do say("  " .. line(list[i])) end
    local names = {}
    for key, c in pairs(r.chars) do local need = {}
      if not c.bank then need[#need + 1] = "open its bank" end
      if not c.wear then need[#need + 1] = "log in once" end
      names[#names + 1] = displayName(c, key) .. (#need > 0 and (" (" .. table.concat(need, ", ") .. ")") or "")
    end
    table.sort(names)
    say("Characters I know: " .. table.concat(names, ", ") .. (r.warband.items and "" or ". Open your bank once to add the Warband bank") .. ".")
  end

  -- Events come in bursts, so each kind is read once after it settles.
  local queued = {}
  local function later(name, delay, fn)
    if queued[name] then return end
    queued[name] = true
    C_Timer.After(delay, function() queued[name] = nil; GHN:Safe("Characters: " .. name, fn) end)
  end
  local ev = CreateFrame("Frame")
  for _, e in ipairs({"PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
    "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED",
    "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_CLOSED", "GUILDBANKBAGSLOTS_CHANGED"}) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e, unit)
    if e == "BANKFRAME_CLOSED" then atBank = false
    elseif e == "MAIL_CLOSED" then atMail = false
    elseif e == "MAIL_SHOW" then atMail = true
    elseif e == "MAIL_INBOX_UPDATE" then later("mail", 0.3, readMail)
    elseif e == "GUILDBANKBAGSLOTS_CHANGED" then later("guild bank", 0.3, readGuildTab)
    elseif e == "PLAYER_ENTERING_WORLD" then
      later("bags", 4, readCarried)
      later("better gear", 9, function() GHN:CheckAltGear() end)
    elseif e == "PLAYER_SPECIALIZATION_CHANGED" then
      if unit == nil or unit == "player" then later("better gear", 3, function() GHN:CheckAltGear() end) end
    elseif e == "PLAYER_EQUIPMENT_CHANGED" then
      later("bags", 0.5, readCarried)
      later("better gear", 3, function() GHN:CheckAltGear() end)
    else
      if e == "BANKFRAME_OPENED" then atBank = true end
      later("bags", 0.5, readCarried)
      if atBank then
        later("bank", 0.3, readBank)
        later("better gear", 3, function() GHN:CheckAltGear() end)
      end
    end
  end)
end

-- =========================================================== junk gear ==
-- Gray items, and white armor and weapons, are vendor money. They get a coin in your bags, and
-- a Sell Junk button on every vendor (or they sell by themselves, if you turn
-- that on). Anything you could miss is left alone.
do
  local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local MAX_SELL = 12 -- what a vendor lets you buy back
  local kept, looks = {}, {}

  -- A look you haven't collected yet is worth more than the copper.
  local function newLook(link)
    local T = C_TransmogCollection
    if not (T and T.GetItemInfo and T.PlayerHasTransmogItemModifiedAppearance) then return false end
    if looks[link] then return false end
    local _, source = call(T.GetItemInfo, link)
    source = plain(source)
    if not source then return false end
    if plain(call(T.PlayerHasTransmogItemModifiedAppearance, source)) == false then
      -- Only if this character can collect it; plate is just plate to a mage.
      local _, can = call(T.PlayerCanCollectSource, source)
      return plain(can) ~= false
    end
    looks[link] = true
    return false
  end

  -- Is this bag slot junk? Returns true, or false and why it's being kept.
  local function judge(bag, slot, upgrades)
    local info = call(C_Container.GetContainerItemInfo, bag, slot)
    local link, quality = info and plain(info.hyperlink), info and plain(info.quality)
    if not link or (quality ~= 0 and quality ~= 1) then return nil end
    local id = plain(info.itemID)
    -- Gray: junk by definition, unless you said to keep it or it's a new look.
    if quality == 0 then
      if plain(info.hasNoValue) or plain(info.hasLoot) then return nil end -- open it, don't sell it
      local keep = GHN.db and GHN.db.junkKeep
      if type(keep) == "table" and keep[id] then return false, "you told me to keep it", info end
      if newLook(link) then return false, "you haven't collected its look yet", info end
      if not plain(info.isBound) and GHN.BetterAtAuction and GHN:BetterAtAuction(link, plain(info.stackCount)) and GHN:SellsWell(link) then return false, "it's worth more at the auction house", info end
      return true, nil, info
    end
    local _, _, _, loc, _, class, sub = call(getInstant, link)
    loc, class, sub = plain(loc), plain(class), plain(sub)
    -- Real armor and weapons only: no shirts, tabards, trinkets, tools or fishing poles.
    if not loc or not SLOTS[loc] or loc == "INVTYPE_TRINKET" then return nil end
    if not (class == 4 and sub ~= 5 or class == 2 and sub ~= 14 and sub ~= 20) then return nil end
    if plain(info.hasNoValue) then return nil end
    if not ilvl(link) then return nil end -- still loading: don't guess
    local db = GHN.db
    if db and type(db.junkKeep) == "table" and db.junkKeep[id] then return false, "you told me to keep it", info end
    if C_Item and C_Item.GetItemSpell and call(C_Item.GetItemSpell, id) then return false, "it does something when used", info end
    if call(C_Container.GetContainerItemEquipmentSetInfo, bag, slot) == true then return false, "it's in one of your gear sets", info end
    if upgrades[bag .. ":" .. slot] then return false, "it's an upgrade for you", info end
    if newLook(link) then return false, "you haven't collected its look yet", info end
    local who = not plain(info.isBound) and GHN.AltsWhoWant and GHN:AltsWhoWant(link)
    if who and #who > 0 then return false, "it's an upgrade for " .. who[1].name, info end
    if not plain(info.isBound) and GHN.BetterAtAuction and GHN:BetterAtAuction(link, 1) and GHN:SellsWell(link) then return false, "it's worth more at the auction house", info end
    return true, nil, info
  end

  function GHN:FindJunkGear()
    local out, up = {}, {}
    wipe(kept)
    if not (C_Container and C_Container.GetContainerNumSlots) then return out end
    for _, u in ipairs(self:FindBagUpgrades()) do up[u.bag .. ":" .. u.index] = true end
    if self._bagRetry then return out end -- worn gear not loaded yet, so upgrades aren't known
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
      for slot = 1, call(C_Container.GetContainerNumSlots, bag) or 0 do
        local junk, why, info = judge(bag, slot, up)
        if junk then
          out[#out + 1] = {bag = bag, slot = slot, link = info.hyperlink, id = info.itemID}
          kept[info.itemID] = kept[info.itemID] or true
        elseif junk == false then
          kept[info.itemID] = why
        end
      end
    end
    return out
  end

  -- Coins in the bags --------------------------------------------------------
  local coins = {}
  local function coinFor(button)
    local c = coins[button]
    if c then return c end
    c = CreateFrame("Frame", nil, button)
    c:SetAllPoints(button)
    c:SetFrameLevel(button:GetFrameLevel() + 5)
    local t = c:CreateTexture(nil, "OVERLAY", nil, 3)
    t:SetSize(20, 18); t:SetPoint("TOPLEFT", 1, 0)
    if not pcall(t.SetAtlas, t, "bags-junkcoin", false) then t:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon") end
    c:Hide()
    coins[button] = c
    return c
  end
  function GHN:RefreshJunkCoins()
    local wanted = {}
    if opt("junkMark") then for _, j in ipairs(self:FindJunkGear()) do wanted[j.bag .. ":" .. j.slot] = true end end
    eachBagButton(function(button)
      local bag, slot = button.GetBagID and button:GetBagID(), button.GetID and button:GetID()
      if bag and slot and wanted[bag .. ":" .. slot] then coinFor(button):Show()
      elseif coins[button] then coins[button]:Hide() end
    end)
  end

  -- Selling ------------------------------------------------------------------
  local sellButton, selling
  local function atVendor() return MerchantFrame and MerchantFrame:IsShown() end
  local function updateButton()
    if not sellButton then return end
    local n = opt("junkMark") and #GHN:FindJunkGear() or 0
    sellButton:SetText("Sell " .. n .. " junk")
    sellButton:SetShown(n > 0)
    sellButton:SetEnabled(not selling)
  end
  function GHN:SellJunkGear()
    if selling or not atVendor() then return end
    local list = self:FindJunkGear()
    if #list == 0 then return end
    selling = true
    updateButton()
    local before, i, sold = GetMoney and GetMoney() or 0, 0, 0
    local function finish()
      C_Timer.After(1, function()
        selling = nil
        if sold > 0 then
          local got = math.max(0, (GetMoney and GetMoney() or 0) - before)
          local left = #GHN:FindJunkGear()
          say("Sold " .. sold .. " junk " .. (sold == 1 and "item" or "items") ..
            (got > 0 and GetCoinTextureString and (" for " .. GetCoinTextureString(got)) or "") .. "." ..
            (left > 0 and atVendor() and (" " .. left .. " left: press the button to sell more.") or "") ..
            " Changed your mind? Use the vendor's Buyback tab.")
        end
        updateButton()
        pcall(GHN.RefreshJunkCoins, GHN)
      end)
    end
    local function nextOne()
      i = i + 1
      local j = list[i]
      if not j or i > MAX_SELL or not atVendor() then finish() return end
      -- Things move around in bags: sell only if it's still the same item.
      local info = call(C_Container.GetContainerItemInfo, j.bag, j.slot)
      if info and plain(info.hyperlink) == j.link and not info.isLocked then
        if pcall(C_Container.UseContainerItem, j.bag, j.slot) then sold = sold + 1 end
      end
      C_Timer.After(0.2, nextOne)
    end
    nextOne()
  end

  local ev = CreateFrame("Frame")
  for _, e in ipairs({"MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED", "TRANSMOG_COLLECTION_UPDATED"}) do pcall(ev.RegisterEvent, ev, e) end
  local queued
  ev:SetScript("OnEvent", function(_, e)
    if e == "MERCHANT_SHOW" then
      if not sellButton and MerchantFrame then
        sellButton = CreateFrame("Button", nil, MerchantFrame, "UIPanelButtonTemplate")
        sellButton:SetSize(130, 22)
        sellButton:SetPoint("BOTTOMRIGHT", MerchantFrame, "TOPRIGHT", -4, 1)
        sellButton:SetScript("OnClick", function() GHN:SellJunkGear() end)
        sellButton:SetScript("OnEnter", function(self)
          GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:ClearLines()
          GameTooltip:AddLine("Junk in your bags", 1, .82, .2)
          for _, j in ipairs(GHN:FindJunkGear()) do GameTooltip:AddLine(j.link) end
          GameTooltip:AddLine("Up to 12 at a time, so you can always buy them back.", .7, .7, .7, true)
          GameTooltip:Show()
        end)
        sellButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
      end
      C_Timer.After(0.4, function()
        GHN:Safe("Junk gear", function()
          updateButton()
          if opt("junkMark") and opt("junkSell") and atVendor() then GHN:SellJunkGear() end
        end)
      end)
      return
    end
    if e == "TRANSMOG_COLLECTION_UPDATED" then wipe(looks) end
    if queued then return end
    queued = true
    C_Timer.After(0.4, function()
      queued = nil
      GHN:Safe("Junk gear", function() if atVendor() and not selling then updateButton() end; GHN:RefreshJunkCoins() end)
    end)
  end)
  -- Bags being opened don't fire an event of their own.
  local tick = 0
  ev:SetScript("OnUpdate", function(_, el)
    tick = tick + (el or 0)
    if tick < 1 then return end
    tick = 0
    if (ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown()) or (ContainerFrame1 and ContainerFrame1:IsShown()) then
      pcall(GHN.RefreshJunkCoins, GHN)
    end
  end)

  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
      if tooltip ~= GameTooltip or not opt("junkMark") then return end
      local why = kept[type(data) == "table" and plain(data.id) or 0]
      if why == true then tooltip:AddLine(opt("junkSell") and "Junk: sells at the next vendor" or "Junk: use the Sell button at a vendor", .85, .75, .4)
      elseif why then tooltip:AddLine("Not marked as junk: " .. why, .6, .8, 1) end
    end)
  end

  -- /ghjunk lists it; /ghjunk keep [item] protects one (again to undo).
  SLASH_GHJUNK1 = "/ghjunk"
  SlashCmdList.GHJUNK = function(msg)
    local id = tonumber((msg or ""):match("item:(%d+)"))
    if id and GHN.db then
      GHN.db.junkKeep = type(GHN.db.junkKeep) == "table" and GHN.db.junkKeep or {}
      GHN.db.junkKeep[id] = not GHN.db.junkKeep[id] or nil
      say(GHN.db.junkKeep[id] and "I'll keep that one." or "That one counts as junk again.")
      pcall(GHN.RefreshJunkCoins, GHN)
      return
    end
    local list = GHN:FindJunkGear()
    if #list == 0 then say("No junk in your bags.") else
      say(#list .. " junk items in your bags:")
      for _, j in ipairs(list) do say("  " .. j.link) end
    end
    for item, why in pairs(kept) do
      if why ~= true then say("  Keeping " .. (select(2, call((C_Item and C_Item.GetItemInfo) or GetItemInfo, item)) or ("item " .. item)) .. ": " .. why) end
    end
    say("To protect one, type /ghjunk keep, a space, then Shift-click the item.")
  end
end

-- ===================================================== auction prices ==
-- Every time you open the auction house, Navigator looks up what your things
-- are going for and remembers it, so tooltips, the bag marks and /ghauction
-- can say what's worth taking there. A full scan prices everything for sale.
do
  local A = C_AuctionHouse
  local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local WORTH = 50 * 10000 -- a stack worth less than this isn't worth the trip
  local GOLD = "|cffffd040"
  local function atAuction() return AuctionHouseFrame and AuctionHouseFrame:IsShown() end
  local function today() return math.floor(time() / 86400) end
  local function money(c)
    c = math.floor(c or 0)
    if c >= 10000 then
      -- Whole gold is plenty once it's worth over a gold or ten.
      c = c >= 100000 and math.floor(c / 10000 + 0.5) * 10000 or math.floor(c / 100) * 100
    end
    return GetMoneyString and GetMoneyString(c, true) or GetCoinTextureString and GetCoinTextureString(c) or (math.floor(c / 10000) .. "g")
  end

  -- Prices: db.prices[realm or "all"][itemID or "itemID:level"], price and day
  -- and how many were up, packed into one number (silver * 1000000 + day * 10 +
  -- digits in the count) so 40,000 of them stay small.
  -- Trade goods share one market across the whole region, gear doesn't.
  local function pack(price, day, count)
    return math.max(1, math.floor(price / 100)) * 1000000 + day * 10 + math.min(9, #tostring(math.floor(count or 1)))
  end
  local function unpackPrice(e)
    if type(e) == "number" then return math.floor(e / 1000000) * 100, math.floor(e % 1000000 / 10), e % 10 end
  end
  local function realmKey() return (GetNormalizedRealmName and GetNormalizedRealmName()) or GetRealmName() or "?" end
  local function book(which)
    local p = GHN.db and GHN.db.prices
    if type(p) ~= "table" then if not GHN.db then return {} end p = {}; GHN.db.prices = p end
    if GHN.db.pricesFormat ~= 2 then
      -- The first test version didn't save how many were up; look them up again.
      wipe(p); GHN.db.pricesFormat = 2
    end
    p[which] = type(p[which]) == "table" and p[which] or {}
    return p[which]
  end
  local function remember(r, fresh)
    local k, price = r.itemKey, plain(r.minPrice)
    if type(k) ~= "table" or not price or price <= 0 or (k.battlePetSpeciesID or 0) > 0 then return end
    local info = call(A.GetItemKeyInfo, k)
    local b = book(info and info.isCommodity and "all" or realmKey())
    local day, count = today(), plain(r.totalQuantity) or 1
    if (k.itemLevel or 0) > 0 then b[k.itemID .. ":" .. k.itemLevel] = pack(price, day, count) end
    -- The plain ID holds the cheapest of any level seen in this scan.
    if not fresh[k.itemID] or price < fresh[k.itemID] then
      fresh[k.itemID] = price
      b[k.itemID] = pack(price, day, count)
    end
  end

  -- What one of these goes for: price, days old, true if it's only "from",
  -- and how many digits the number for sale had (2 = ten or more).
  function GHN:AuctionPrice(link)
    local id, _, _, _, _, class = call(getInstant, link)
    id, class = plain(id), plain(class)
    if not id then return nil end
    local lvl = (class == 2 or class == 4) and type(link) == "string" and ilvl(link)
    for _, which in ipairs({realmKey(), "all"}) do
      local b = book(which)
      local exact = lvl and b[id .. ":" .. lvl]
      local e = exact or b[id]
      local price, day, digits = unpackPrice(e)
      if price then return price, math.max(0, today() - day), lvl and not exact or false, digits end
    end
  end
  -- What you'd get after the auction house takes its 5%.
  local function net(price) return math.floor(price * 0.95) end

  local function vendorPrice(link)
    local ok, v = pcall(function() return (select(11, ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(link))) end)
    return ok and plain(v) or 0
  end

  -- Can this bag slot go on the auction house, and is it worth it?
  local allowed = {}
  local function sellable(bag, slot, info)
    if not info or plain(info.isBound) or not plain(info.hyperlink) then return false end
    local id = plain(info.itemID)
    -- The auction house itself has the last word, and only answers while open.
    if A and A.IsSellItemValid and ItemLocation and atAuction() then
      local ok = plain(call(A.IsSellItemValid, ItemLocation:CreateFromBagAndSlot(bag, slot), false))
      if ok ~= nil then allowed[id] = ok end
    end
    if allowed[id] ~= nil then return allowed[id] end
    return plain(select(6, call(getInstant, id))) ~= 12 -- quest items
  end
  -- An asking price isn't a sale. Things that stack and that plenty of people
  -- are selling have a real market; gear and one-offs are a long shot.
  function GHN:SellsWell(link)
    local _, _, _, digits = self:AuctionPrice(link)
    if not digits or digits < 2 then return false end
    local stack = select(8, call((C_Item and C_Item.GetItemInfo) or GetItemInfo, link))
    return (plain(stack) or 1) > 1
  end
  -- Used by the junk marker: don't vendor something people pay real gold for.
  function GHN:BetterAtAuction(link, count)
    local price = self:AuctionPrice(link)
    if not price then return false end
    count = count or 1
    return net(price) * count >= WORTH and net(price) > vendorPrice(link) * 2, net(price) * count, self:SellsWell(link)
  end

  local function bagList()
    local out = {}
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
      for slot = 1, call(C_Container.GetContainerNumSlots, bag) or 0 do
        local info = call(C_Container.GetContainerItemInfo, bag, slot)
        if info and sellable(bag, slot, info) then
          out[#out + 1] = {bag = bag, slot = slot, link = info.hyperlink, id = info.itemID, count = plain(info.stackCount) or 1}
        end
      end
    end
    return out
  end
  -- Everything in your bags worth taking, best first. Stacks are added up.
  function GHN:AuctionWorthy()
    local sums, order = {}, {}
    for _, i in ipairs(bagList()) do
      local s = sums[i.link]
      if not s then s = {link = i.link, count = 0, spots = {}}; sums[i.link] = s; order[#order + 1] = s end
      s.count = s.count + i.count
      s.spots[#s.spots + 1] = i.bag .. ":" .. i.slot
    end
    local out = {}
    for _, s in ipairs(order) do
      local good, total, sells = self:BetterAtAuction(s.link, s.count)
      if good then
        s.sells = sells
        s.each, s.days = self:AuctionPrice(s.link)
        s.total = total
        out[#out + 1] = s
      end
    end
    table.sort(out, function(a, b)
      if a.sells ~= b.sells then return a.sells end
      return a.total > b.total
    end)
    return out
  end

  -- Looking prices up ------------------------------------------------------
  local job, button
  local mine = false -- true while Navigator itself is asking
  local function label()
    if not button then return end
    if not job then button:SetText("Scan all prices"); button:Enable()
    else button:SetText(job.full and ("Scanning... " .. job.seen) or "Checking..."); button:SetEnabled(job.full == true) end
  end
  -- The game only lets you ask the auction house so much before it stops
  -- answering, your own searches included. So remember when we last asked.
  local OWN_WAIT, FULL_WAIT = 1800, 900
  local function lastAsked()
    if type(GHN.db.auctionAsked) ~= "table" then GHN.db.auctionAsked = {} end
    return GHN.db.auctionAsked
  end
  local function meKey() return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?") end
  -- The Buy page opens on your favorites and has to stay that way. A lookup
  -- borrows that list, so when it's done, or you come back to the page, your
  -- favorites go back in it.
  local borrowed = false
  local function onBuy() return AuctionHouseFrame and AuctionHouseFrame.SearchBar and AuctionHouseFrame.SearchBar:IsShown() end
  local function favorites()
    if not borrowed or job or not atAuction() or not onBuy() then return end
    borrowed = false
    local bar = AuctionHouseFrame.SearchBar
    local typed = bar.SearchBox and plain(call(bar.SearchBox.GetText, bar.SearchBox)) or ""
    if typed == "" and plain(call(A.HasFavorites)) and bar.FavoritesSearchButton then
      pcall(bar.FavoritesSearchButton.Click, bar.FavoritesSearchButton)
    end
  end
  local function finish(ok, busy)
    local j = job
    job = nil
    label()
    if not j then return end
    if favorites then favorites() end
    if busy and j.full then
      say("The auction house isn't answering right now, so I stopped. " .. (j.seen > 0 and "Saved the " .. j.seen .. " prices found so far. " or "") .. "Give it a minute before you try again.")
    end
    if ok and not j.quiet then
      local list = GHN:AuctionWorthy()
      local total, n = 0, 0
      for _, s in ipairs(list) do if s.sells then total = total + s.total; n = n + 1 end end
      local long = #list - n
      if j.full then say("Saved " .. j.seen .. " auction prices.") end
      if #list > 0 then
        say((n > 0 and ("Should sell: " .. n .. (n == 1 and " item" or " items") .. " in your bags, about " .. money(total) .. ".") or "Nothing in your bags that sells quickly.") ..
          (long > 0 and (" " .. long .. (long == 1 and " long shot." or " long shots.")) or "") .. " /ghauction lists them.")
      elseif not j.full then
        say("Checked the prices of your things. Nothing in your bags is worth listing right now.")
      end
    elseif not ok and j.seen > 0 and not busy and not j.quiet then
      say("Stopped the price check. Saved the " .. j.seen .. " prices found so far.")
    end
    if GHN.RefreshAuctionMarks then pcall(GHN.RefreshAuctionMarks, GHN) end
    if GHN.RefreshAuctionList then pcall(GHN.RefreshAuctionList, GHN) end
  end
  -- The auction house only takes so many questions at once: wait for its turn.
  local function ask(fn, tries)
    local j = job
    if not j or not atAuction() then finish(false) return end
    if plain(call(A.IsThrottledMessageSystemReady)) == false then
      -- Busy: your own searches need the room more than a price check does.
      if (tries or 0) > (j.full and 60 or 16) then finish(false, true) return end
      C_Timer.After(0.25, function() if job == j then ask(fn, (tries or 0) + 1) end end)
      return
    end
    mine, borrowed = true, true
    local ok = pcall(fn)
    mine = false
    if not ok then finish(false) return end
    j.asked = GetTime()
    -- No answer at all: don't hang forever.
    C_Timer.After(20, function() if job == j and GetTime() - j.asked >= 19 then finish(false, true) end end)
  end
  local SORTS = {{sortOrder = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Name or 1, reverseSort = false}}
  local function nextBatch()
    local j = job
    if not j or j.full then return end
    local keys = table.remove(j.batches, 1)
    if not keys then finish(true) return end
    C_Timer.After(0.5, function() if job == j then ask(function() A.SearchForItemKeys(keys, SORTS) end) end end)
  end
  local function takeIn(list)
    local j = job
    if not j or type(list) ~= "table" then return end
    for _, r in ipairs(list) do
      local ok = pcall(remember, r, j.fresh)
      if ok then j.seen = j.seen + 1 end
    end
    label()
    if plain(call(A.HasFullBrowseResults)) == false then
      C_Timer.After(0.3, function() if job == j then ask(function() A.RequestMoreBrowseResults() end) end end)
    elseif j.full then finish(true)
    else nextBatch() end
  end

  -- What to look up: your bags, plus what your other characters are holding.
  local function wantedKeys()
    local keys, seen = {}, {}
    local function add(id, lvl)
      local tag = id .. ":" .. (lvl or 0)
      if seen[tag] or #keys >= 900 then return end
      seen[tag] = true
      local k = call(A.MakeItemKey, id, lvl or 0)
      if k then keys[#keys + 1] = k end
    end
    for _, i in ipairs(bagList()) do
      local _, _, _, _, _, class = call(getInstant, i.link)
      class = plain(class)
      add(i.id, (class == 2 or class == 4) and ilvl(i.link) or 0)
    end
    local r = GHN.db and GHN.db.altItems
    local function others(t)
      for id in pairs(type(t) == "table" and t or {}) do
        id = tonumber(id)
        local _, _, _, _, _, class = call(getInstant, id or 0)
        class = plain(class)
        -- Trade goods and the like; gear needs a level we don't have here.
        if id and class and class ~= 2 and class ~= 4 and class ~= 12 then add(id, 0) end
      end
    end
    if type(r) == "table" then
      others(r.warband and r.warband.items)
      for _, c in pairs(type(r.chars) == "table" and r.chars or {}) do others(c.bags and c.bags.items); others(c.bank and c.bank.items) end
    end
    return keys
  end
  local looked = {}
  function GHN:CheckMyPrices()
    if job or not A or not atAuction() then return end
    local when, me = lastAsked(), meKey()
    local keys, quiet
    if time() - (when[me] or 0) < OWN_WAIT then
      -- Checked lately: only look up things that are new since then.
      keys, quiet = {}, true
      local seen = {}
      for _, i in ipairs(bagList()) do
        if not seen[i.id] and not looked[i.id] and not self:AuctionPrice(i.link) and #keys < 100 then
          seen[i.id], looked[i.id] = true, true
          local k = call(A.MakeItemKey, i.id, 0)
          if k then keys[#keys + 1] = k end
        end
      end
    else
      keys = wantedKeys()
      when[me] = time()
    end
    if #keys == 0 then return end
    job = {seen = 0, fresh = {}, batches = {}, quiet = quiet}
    for i = 1, #keys, 100 do
      local b = {}
      for k = i, math.min(i + 99, #keys) do b[#b + 1] = keys[k] end
      job.batches[#job.batches + 1] = b
    end
    label()
    nextBatch()
  end
  function GHN:ScanAllPrices()
    if job then finish(false) return end
    if not A or not atAuction() then return end
    local when = lastAsked()
    local ago = time() - (when.full or 0)
    if ago < FULL_WAIT then
      local wait = math.ceil((FULL_WAIT - ago) / 60)
      say("You scanned everything " .. (ago < 60 and "just now" or math.floor(ago / 60) .. " min ago") .. ". Scanning again this soon can jam the auction house, so give it " .. wait .. " more " .. (wait == 1 and "minute." or "minutes."))
      return
    end
    when.full = time()
    job = {seen = 0, fresh = {}, full = true}
    label()
    ask(function() A.SendBrowseQuery({searchString = "", sorts = SORTS, filters = {}, itemClassFilters = {}}) end)
  end
  -- You searching for something always wins over a price check.
  if A and hooksecurefunc then
    for _, fn in ipairs({"SendBrowseQuery", "SearchForItemKeys", "SearchForFavorites"}) do
      if A[fn] then hooksecurefunc(A, fn, function() if not mine then borrowed = false; if job then finish(false) end end end) end
    end
  end

  -- Marks in your bags -------------------------------------------------------
  local marked = {}
  local function markOn(b)
    local m = marked[b]
    if m then return m end
    m = CreateFrame("Frame", nil, b)
    m:SetAllPoints(b); m:SetFrameLevel(b:GetFrameLevel() + 5)
    local t = m:CreateTexture(nil, "OVERLAY", nil, 3)
    t:SetSize(16, 16); t:SetPoint("TOPRIGHT", 1, 1)
    if not pcall(t.SetAtlas, t, "Auctioneer", false) then t:SetTexture("Interface\\Minimap\\Tracking\\Auctioneer") end
    m:Hide()
    marked[b] = m
    return m
  end
  function GHN:RefreshAuctionMarks()
    local want = {}
    if opt("auctionMark") then
      for _, s in ipairs(self:AuctionWorthy()) do if s.sells then for _, spot in ipairs(s.spots) do want[spot] = true end end end
    end
    eachBagButton(function(b)
      local bag, slot = b.GetBagID and b:GetBagID(), b.GetID and b:GetID()
      if bag and slot and want[bag .. ":" .. slot] then markOn(b):Show()
      elseif marked[b] then marked[b]:Hide() end
    end)
  end

  -- The list -----------------------------------------------------------------
  local win
  function GHN:RefreshAuctionList()
    if not (win and win:IsShown()) then return end
    local lines, list, total = {}, self:AuctionWorthy(), 0
    for _, s in ipairs(list) do if s.sells then total = total + s.total end end
    if not (self.db and self.db.prices and next(self.db.prices)) then
      lines[1] = "No prices saved yet. Open an auction house once and Navigator looks up your things by itself."
    elseif #list == 0 then
      lines[1] = "Nothing in your bags is worth a trip to the auction house."
    else
      lines[1] = GOLD .. "SHOULD SELL|r" .. (total > 0 and "   about " .. money(total) .. ", after the auction house's 5%" or "   nothing right now")
      local shots
      for _, s in ipairs(list) do
        if not s.sells and not shots then
          shots = true
          lines[#lines + 1] = " "
          lines[#lines + 1] = GOLD .. "LONG SHOTS|r"
          lines[#lines + 1] = "|cff8a8a8aGear and one-offs. This is what someone is asking, not what they get, so it may never sell.|r"
        end
        lines[#lines + 1] = s.link .. (s.count > 1 and "  x" .. s.count or "") .. "   " .. money(s.total) ..
          "|cff8a8a8a" .. (s.count > 1 and "  (" .. money(s.each) .. " each)" or "") ..
          ((s.days or 0) > 0 and "  " .. s.days .. (s.days == 1 and " day old" or " days old") or "") .. "|r"
      end
    end
    win.text:SetText(table.concat(lines, "\n"))
    win.body:SetHeight(win.text:GetStringHeight() + 10)
  end
  function GHN:ToggleAuctionList()
    if not win then
      win = CreateFrame("Frame", "GearHunterNavigatorAuction", UIParent, "BackdropTemplate")
      win:SetSize(500, 420); win:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
      win:SetFrameStrata("FULLSCREEN_DIALOG")
      win:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
      win:SetBackdropColor(0.02, 0.05, 0.09, 0.97); win:SetBackdropBorderColor(1, 0.8, 0.25, 1)
      win:EnableMouse(true); win:SetMovable(true); win:RegisterForDrag("LeftButton")
      win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
      tinsert(UISpecialFrames, "GearHunterNavigatorAuction")
      local t = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
      t:SetPoint("TOPLEFT", 14, -12); t:SetText("Worth Selling at the Auction House")
      CreateFrame("Button", nil, win, "UIPanelCloseButton"):SetPoint("TOPRIGHT", 2, 2)
      win.scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
      win.scroll:SetPoint("TOPLEFT", 14, -42); win.scroll:SetPoint("BOTTOMRIGHT", -34, 14)
      win.body = CreateFrame("Frame", nil, win.scroll); win.body:SetSize(446, 10); win.scroll:SetScrollChild(win.body)
      win.text = win.body:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      win.text:SetPoint("TOPLEFT"); win.text:SetWidth(446); win.text:SetJustifyH("LEFT"); win.text:SetSpacing(4)
      win:Hide()
    end
    if win:IsShown() then win:Hide() return end
    win:Show()
    self:RefreshAuctionList()
  end
  SLASH_GHAUCTION1 = "/ghauction"
  SlashCmdList.GHAUCTION = function() GHN:ToggleAuctionList() end

  -- Tooltip ------------------------------------------------------------------
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
      if (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) or not opt("auctionPrice") then return end
      pcall(function()
        local link = plain(data.hyperlink) or plain(data.id)
        if not link then return end
        -- Bind on pickup and quest things never reach the auction house.
        local bind = select(14, ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(link))
        if bind == 1 or bind == 4 then return end
        local price, days, from = GHN:AuctionPrice(link)
        if not price then return end
        tooltip:AddDoubleLine(from and "Auction house, from" or "Auction house", money(price) ..
          (days > 0 and "|cff8a8a8a  " .. days .. (days == 1 and " day ago" or " days ago") .. "|r" or ""), .84, .73, .47, 1, 1, 1)
      end)
    end)
  end

  -- Events -------------------------------------------------------------------
  local ev = CreateFrame("Frame")
  for _, e in ipairs({"AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE", "BAG_UPDATE_DELAYED"}) do pcall(ev.RegisterEvent, ev, e) end
  local queued, paged
  ev:SetScript("OnEvent", function(_, e, added)
    if e == "AUCTION_HOUSE_SHOW" then
      if not button and AuctionHouseFrame then
        button = CreateFrame("Button", nil, AuctionHouseFrame, "UIPanelButtonTemplate")
        GHN.auctionScanButton = button
        button:SetSize(150, 22)
        button:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "TOPRIGHT", -4, 1)
        button:SetScript("OnClick", function() GHN:ScanAllPrices() end)
        button:SetScript("OnEnter", function(self)
          GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:ClearLines()
          GameTooltip:AddLine("Gear Hunter prices", 1, .82, .2)
          GameTooltip:AddLine("Your own things are checked by themselves when you open the Sell page. This saves a price for everything for sale, so new loot shows one too. Takes a minute or two; click again to stop.", 1, 1, 1, true)
          GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
      end
      label()
      borrowed = false
      if not paged and AuctionHouseFrame and AuctionHouseFrame.SetDisplayMode then
        paged = true
        hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function()
          C_Timer.After(0.1, function()
            GHN:Safe("Auction prices", function()
              if not atAuction() then return end
              if onBuy() then
                if job and not job.full then finish(false) end
                favorites()
              elseif not job and opt("auctionCheck") then
                -- On the Sell page nobody is looking at the Buy list.
                GHN:CheckMyPrices()
              end
            end)
          end)
        end)
      end
    elseif e == "AUCTION_HOUSE_CLOSED" then
      if job then finish(false) end
    elseif e == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
      if job then GHN:Safe("Auction prices", function() takeIn(call(A.GetBrowseResults)) end) end
    elseif e == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
      if job then GHN:Safe("Auction prices", function() takeIn(added) end) end
    elseif e == "AUCTION_HOUSE_BROWSE_FAILURE" then
      if job then finish(false) end
    elseif not queued then
      queued = true
      C_Timer.After(0.6, function()
        queued = nil
        GHN:Safe("Auction marks", function() GHN:RefreshAuctionMarks(); GHN:RefreshAuctionList() end)
      end)
    end
  end)
  local tick = 0
  ev:SetScript("OnUpdate", function(_, el)
    tick = tick + (el or 0)
    if tick < 1.5 then return end
    tick = 0
    if (ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown()) or (ContainerFrame1 and ContainerFrame1:IsShown()) then
      pcall(GHN.RefreshAuctionMarks, GHN)
    end
  end)
end

-- ======================================================= open me ==
-- Things sitting in your bags that you should open or use: bags and chests,
-- profession knowledge, pets, toys and recipes you don't have, and pieces you
-- have enough of to combine. They glow, and you get a line in chat.
do
  -- A treatise works once a week: item -> the quest WoW marks done.
  local TREATISE = {[245755] = 95127, [245763] = 95128, [245759] = 95129, [245809] = 95138, [245761] = 95130, [245757] = 95131,
    [245760] = 95133, [245758] = 95134, [245762] = 95135, [245828] = 95136, [245756] = 95137}
  local WORDS = {two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7, eight = 8, nine = 9, ten = 10}
  -- Points in a profession whose trees are already full aren't worth a nag.
  local function treesFull(text)
    local week = GHN.db and GHN.db.profWeekly
    local mine = type(week) == "table" and week[(UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")]
    for _, l in ipairs(mine and mine.lines or {}) do
      if l.name and text:find(l.name, 1, true) then return l.room and l.used and l.used >= l.room, l.name end
    end
    return false
  end

  -- "open", or "use" and why, or nil. Read from the item's own tooltip.
  local function verdict(bag, slot, info, id)
    local data = C_TooltipInfo and call(C_TooltipInfo.GetBagItem, bag, slot)
    local lines = data and plain(data.lines)
    if type(lines) ~= "table" or #lines == 0 then return plain(info.hasLoot) and "open" or nil end
    local use, all, toy = nil, {}, false
    for _, l in ipairs(lines) do
      local t = plain(l.leftText)
      if type(t) == "string" and t ~= "" then
        if t == LOCKED then return nil end -- needs a key or a lockpick first
        if t == ITEM_SPELL_KNOWN then return nil end
        if TOY and t == TOY then toy = true end
        -- A requirement in red: this character can't use it.
        local col = l.leftColor
        if l.type == 43 or (ITEM_REQ_SKILL and t:find("^" .. (ITEM_REQ_SKILL:gsub("%%.*$", "")))) then
          if col and (col.r or 0) > 0.9 and (col.g or 1) < 0.3 then return nil end
        end
        if not use and (l.type == 44 or l.type == 38 or (ITEM_SPELL_TRIGGER_ONUSE and t:sub(1, #ITEM_SPELL_TRIGGER_ONUSE) == ITEM_SPELL_TRIGGER_ONUSE)) then use = t end
        all[#all + 1] = t
      end
    end
    local text = table.concat(all, "\n")
    if plain(info.hasLoot) or (ITEM_OPENABLE and text:find(ITEM_OPENABLE, 1, true)) then return "open" end
    local _, _, _, _, _, class, sub = call((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, id)
    class, sub = plain(class), plain(sub)
    if toy then
      return plain(call(PlayerHasToy, id)) == false and "use" or nil, "a toy you don't have"
    end
    if class == 15 and (sub == 2 or sub == 5) then
      if text:find("%(%d+/%d+%)") then return nil end -- "Collected (1/1)"
      return use and "use" or nil, sub == 2 and "a pet you don't have" or "a mount you don't have"
    end
    if class == 9 then return use and "use" or nil, "a recipe you can learn" end
    if not use then return nil end
    -- From here on it's the wording, so these only work in English.
    local low = use:lower()
    if low:find("^use: open ") or low:find("^use: open%.") or low:find("^use: open the ") then return "open" end
    -- Packs that hand you a currency: "Use: Collect 10 Hero Mistcrests."
    if class ~= 12 and low:find("^use: collect %d") then return "open" end
    if low:find("knowledge") then
      if TREATISE[id] and C_QuestLog and plain(call(C_QuestLog.IsQuestFlaggedCompleted, TREATISE[id])) then return nil end
      local full, name = treesFull(text)
      if full then return nil end
      return "use", (name and name .. " knowledge" or "profession knowledge")
    end
    local need = low:match("combine (%w+)")
    need = need and (tonumber(need) or WORDS[need])
    if need and not low:find(" and %d") then
      local have = plain(call((C_Item and C_Item.GetItemCount) or GetItemCount, id)) or 0
      return have >= need and "use" or nil, "enough to combine"
    end
    if class ~= 12 and (low:find("reputation") or low:find("renown")) then return "use", "reputation" end
  end

  -- Everything in your bags waiting for you, and what to do with it.
  function GHN:FindUnopened()
    local out = {}
    if not (C_Container and C_Container.GetContainerNumSlots) then return out end
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
      for slot = 1, call(C_Container.GetContainerNumSlots, bag) or 0 do
        local info = call(C_Container.GetContainerItemInfo, bag, slot)
        local id = info and plain(info.itemID)
        if id then
          local ok, what, why = pcall(verdict, bag, slot, info, id)
          if ok and what then
            out[#out + 1] = {bag = bag, slot = slot, id = id, link = plain(info.hyperlink), count = plain(info.stackCount) or 1, what = what, why = why}
          end
        end
      end
    end
    -- Things to open come first, so they're the ones named in chat.
    local sorted = {}
    for _, o in ipairs(out) do if o.what == "open" then sorted[#sorted + 1] = o end end
    for _, o in ipairs(out) do if o.what ~= "open" then sorted[#sorted + 1] = o end end
    return sorted
  end

  local marks2 = {}
  local function markOn(b)
    local m = marks2[b]
    if m then return m end
    m = CreateFrame("Frame", nil, b)
    m:SetPoint("TOPLEFT", -3, 3); m:SetPoint("BOTTOMRIGHT", 3, -3); m:SetFrameLevel(b:GetFrameLevel() + 5)
    local glow = m:CreateTexture(nil, "OVERLAY")
    -- A big halo that spills past the slot, a thick solid frame, and a wash
    -- of color over the picture: in a full bag anything less gets lost.
    local w = b:GetWidth() or 37
    if w < 10 then w = 37 end
    glow:SetPoint("CENTER"); glow:SetSize(w * 2.1, w * 2.1)
    glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    glow:SetBlendMode("ADD")
    m.paint = {glow}
    local function strip(a, b2, x, y)
      local e = m:CreateTexture(nil, "OVERLAY", nil, 2)
      e:SetTexture("Interface\\Buttons\\WHITE8X8")
      e:SetPoint(a); e:SetPoint(b2)
      if x then e:SetWidth(x) else e:SetHeight(y) end
      m.paint[#m.paint + 1] = e
    end
    strip("TOPLEFT", "TOPRIGHT", nil, 4); strip("BOTTOMLEFT", "BOTTOMRIGHT", nil, 4)
    strip("TOPLEFT", "BOTTOMLEFT", 4); strip("TOPRIGHT", "BOTTOMRIGHT", 4)
    m.wash = m:CreateTexture(nil, "ARTWORK")
    m.wash:SetAllPoints(m); m.wash:SetTexture("Interface\\Buttons\\WHITE8X8"); m.wash:SetBlendMode("ADD")
    local t = m:CreateTexture(nil, "OVERLAY", nil, 3)
    t:SetSize(20, 20); t:SetPoint("TOPLEFT", -2, 2)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    m.icon = t
    local ag = m:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(1); a:SetToAlpha(0.3); a:SetDuration(0.55)
    m.anim = ag
    m:Hide()
    marks2[b] = m
    return m
  end
  local function dress(m, what)
    if m.what == what then return end
    m.what = what
    m.icon:SetTexture(what == "open" and "Interface\\Icons\\INV_Misc_Bag_10" or "Interface\\Icons\\INV_Misc_Book_09")
    local cr, cg, cb = 1, 0.3, 0 -- not gold: quest items have a gold box already
    if what ~= "open" then cr, cg, cb = 0.2, 0.75, 1 end
    for _, p in ipairs(m.paint) do p:SetVertexColor(cr, cg, cb, 1) end
    m.wash:SetVertexColor(cr, cg, cb, 0.35)
  end
  local waiting = {} -- itemID -> what to do with it, for the tooltip
  local last = {} -- reading 170 tooltips every second would be rude; bags changing refreshes it
  function GHN:RefreshOpenMarks(list)
    local want = {}
    wipe(waiting)
    if opt("openMark") then
      last = list or last
      if list then GHN.openList = last; GHN.bagsChanged = true end
      for _, o in ipairs(last) do want[o.bag .. ":" .. o.slot] = o.what; waiting[o.id] = o end
    end
    eachBagButton(function(b)
      local bag, slot = b.GetBagID and b:GetBagID(), b.GetID and b:GetID()
      if bag and slot and want[bag .. ":" .. slot] then
        local m = markOn(b)
        dress(m, want[bag .. ":" .. slot])
        if not m:IsShown() then m:Show(); m.anim:Play() end
      elseif marks2[b] then marks2[b].anim:Stop(); marks2[b]:Hide() end
    end)
  end

  -- One line in chat when you get something to open; a reminder after login.
  local had
  local function check()
    local list = GHN:FindUnopened()
    local now, links, total = {}, {}, 0
    local whats = {}
    for _, o in ipairs(list) do
      now[o.id] = (now[o.id] or 0) + o.count
      links[o.id] = o.link
      whats[o.id] = o
      total = total + 1
    end
    if opt("openMark") then
      if not had then
        if total > 0 then
          local names, n = {}, 0
          local seen = {}
          for _, o in ipairs(list) do
            if o.link and not seen[o.id] then seen[o.id] = true; n = n + 1; if n <= 3 then names[n] = o.link end end
          end
          say("You have " .. total .. (total == 1 and " thing" or " things") .. " in your bags to open or use: " .. table.concat(names, ", ") .. (n > 3 and " and more." or "."))
        end
      else
        for id, c in pairs(now) do
          if c > (had[id] or 0) then
            local o = whats[id]
            say((o.what == "open" and "Hey, open this: " or "Hey, use this: ") .. (links[id] or "something in your bags") ..
              (o.why and " (" .. o.why .. ")" or "") .. (c > 1 and o.what == "open" and " (you have " .. c .. ")" or ""))
          end
        end
      end
    end
    had = now
    GHN:RefreshOpenMarks(list)
  end

  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
      if tooltip ~= GameTooltip or not opt("openMark") then return end
      local o = waiting[type(data) == "table" and plain(data.id) or 0]
      if o then tooltip:AddLine(o.what == "open" and "Hey, open this!" or "Hey, use this!" .. (o.why and " It's " .. o.why .. "." or ""), 1, .85, .3) end
    end)
  end

  local ev = CreateFrame("Frame")
  for _, e in ipairs({"PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "NEW_PET_ADDED", "NEW_MOUNT_ADDED", "NEW_TOY_ADDED", "NEW_RECIPE_LEARNED"}) do pcall(ev.RegisterEvent, ev, e) end
  local queued, ready
  ev:SetScript("OnEvent", function(_, e)
    -- Bags fill in piece by piece after login: wait, then say it once.
    if e ~= "PLAYER_ENTERING_WORLD" and not ready then return end
    if queued then return end
    queued = true
    C_Timer.After(e == "PLAYER_ENTERING_WORLD" and 9 or 0.7, function()
      queued, ready = nil, true
      GHN:Safe("Things to open", check)
    end)
  end)
  local tick = 0
  ev:SetScript("OnUpdate", function(_, el)
    tick = tick + (el or 0)
    if tick < 1 then return end
    tick = 0
    if (ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown()) or (ContainerFrame1 and ContainerFrame1:IsShown()) then
      pcall(GHN.RefreshOpenMarks, GHN)
    end
  end)
end

-- ================================================ auction house look ==
-- The auction house window dressed as Gear Hunter: your own spec's scene
-- behind it, the ornate frame with a glow in your class color, the name in
-- gold. Only paint: no button moves or works differently.
do
  local NAVY, PANEL, TRIM, STEEL, BLUE, DARK, GOLD = {.018, .034, .056, .985}, {.012, .026, .045, .64}, {1, .79, .36, .95}, {.34, .56, .73, .6},
    {.045, .24, .46, 1}, {.065, .105, .155, 1}, {.42, .27, .06, 1}
  local done = {}
  local function hide(o) if type(o) == "table" and o.SetAlpha then o:SetAlpha(0) end end
  -- A flat fill behind the frame's own content, with a thin line around it.
  local function fill(f, color, line, thick, l, t, r, b)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetPoint("TOPLEFT", l or 0, t or 0); bg:SetPoint("BOTTOMRIGHT", r or 0, b or 0)
    bg:SetColorTexture(unpack(color))
    thick = thick or 1
    for i = 1, 4 do
      local e = f:CreateTexture(nil, "BORDER", nil, 7)
      e:SetColorTexture(unpack(line))
      if i == 1 then e:SetPoint("TOPLEFT", bg); e:SetPoint("TOPRIGHT", bg); e:SetHeight(thick)
      elseif i == 2 then e:SetPoint("BOTTOMLEFT", bg); e:SetPoint("BOTTOMRIGHT", bg); e:SetHeight(thick)
      elseif i == 3 then e:SetPoint("TOPLEFT", bg); e:SetPoint("BOTTOMLEFT", bg); e:SetWidth(thick)
      else e:SetPoint("TOPRIGHT", bg); e:SetPoint("BOTTOMRIGHT", bg); e:SetWidth(thick) end
    end
    return bg
  end
  local ART = "Interface\\AddOns\\GearHunterNavigator\\Art\\OriginalGearHunter\\Frames\\"
  -- Priest white looked harsh around a window, so it glows purple.
  local function glowColor(class)
    if class == "PRIEST" then return {r = .66, g = .28, b = 1} end
    return RAID_CLASS_COLORS and RAID_CLASS_COLORS[class or ""]
  end
  local function classColor()
    local col = glowColor(select(2, UnitClass("player")))
    if col then return col.r, col.g, col.b end
    return .52, .81, 1
  end
  -- The big frame's corners and sides, cut to fit a small window.
  local function ornate(rim)
    local W, H, M, c = 2048, 1024, 150, 62
    local function piece(l, r, t, b, layer)
      local x = rim:CreateTexture(nil, "ARTWORK", nil, layer or 0)
      x:SetTexture(ART .. "ReferenceOrnateBorder.tga"); x:SetTexCoord(l / W, r / W, t / H, b / H)
      return x
    end
    local tl, tr = piece(0, M, 0, M), piece(W - M, W, 0, M)
    local bl, br = piece(0, M, H - M, H), piece(W - M, W, H - M, H)
    for x, p in pairs({[tl] = "TOPLEFT", [tr] = "TOPRIGHT", [bl] = "BOTTOMLEFT", [br] = "BOTTOMRIGHT"}) do x:SetSize(c, c); x:SetPoint(p) end
    local side = piece(M, W - M, 0, 34); side:SetPoint("TOPLEFT", tl, "TOPRIGHT"); side:SetPoint("TOPRIGHT", tr, "TOPLEFT"); side:SetHeight(14)
    side = piece(M, W - M, H - 24, H); side:SetPoint("BOTTOMLEFT", bl, "BOTTOMRIGHT"); side:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT"); side:SetHeight(10)
    side = piece(0, 36, M, H - M); side:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); side:SetPoint("BOTTOMLEFT", bl, "TOPLEFT"); side:SetWidth(15)
    side = piece(W - 36, W, M, H - M); side:SetPoint("TOPRIGHT", tr, "BOTTOMRIGHT"); side:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT"); side:SetWidth(15)
    local gem = piece(840, 1210, 0, 50, 2); gem:SetPoint("TOP"); gem:SetSize(118, 22)
  end
  -- Everything that makes a window Gear Hunter: scene, frame, name, sparks, a
  -- bar to drag it by and a corner to resize it. o.key names its saved place.
  local function window(a, o)
    local KX, KY = o.key .. "X", o.key .. "Y"
    local glowing = {} -- everything that takes the color of the scene
    local function glow(f, spread, alpha)
      -- Fades all the way out. The art is cut in nine so the soft corners
      -- keep their shape; its edge sits 100 in from the outside.
      local g = CreateFrame("Frame", nil, f)
      local k = spread / 100
      g:SetScale(k); g:EnableMouse(false)
      g:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
      g:SetPoint("TOPLEFT", f, "TOPLEFT", -100, 100); g:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 100, -100)
      local t = g:CreateTexture(nil, "BACKGROUND", nil, -8)
      t:SetAllPoints(); t:SetTexture(ART .. "MidnightOuterAura.tga"); t:SetBlendMode("ADD")
      if t.SetTextureSliceMargins then t:SetTextureSliceMargins(110, 110, 110, 110) end
      local cr, cg, cb = classColor()
      t:SetVertexColor(cr, cg, cb, alpha)
      glowing[#glowing + 1] = {t = t, a = alpha}
      return t
    end
    local scene, scene2
    -- The slideshow: your own scene first, then every spec's in turn.
    local SPECS = {71, 72, 73, 65, 66, 70, 253, 254, 255, 259, 260, 261, 256, 257, 258, 250, 251, 252, 262, 263, 264, 62, 63, 64, 265, 266, 267,
      268, 269, 270, 102, 103, 104, 105, 577, 581, 1480, 1467, 1468, 1473}
    local HOLD, FADE = 20, 3
    local show2 = {t = 0, order = {}, at = 0}
    local function tintAll(cr, cg, cb)
      for _, g in ipairs(glowing) do g.t:SetVertexColor(cr, cg, cb, g.a) end
      if show2.sub then show2.sub:SetTextColor(cr, cg, cb) end
    end
    local function nextScene()
      if #show2.order == 0 then
        for i, v in ipairs(SPECS) do show2.order[i] = v end
        for i = #show2.order, 2, -1 do local k = math.random(i); show2.order[i], show2.order[k] = show2.order[k], show2.order[i] end
      end
      local spec = table.remove(show2.order)
      local side = UnitFactionGroup("player") == "Horde" and "Horde" or "Alliance"
      local ok, class = pcall(function() return (select(6, GetSpecializationInfoByID(spec))) end)
      local col = ok and class and glowColor(class)
      return "Interface\\AddOns\\GearHunterNavigator\\Art\\Scenes\\" .. spec .. "\\" .. side .. ".blp", col and {col.r, col.g, col.b}
    end
    local function slides(dt)
      if not scene or not scene:IsShown() or not GHN:AlertOption("auctionSlides") then return end
      show2.t = show2.t + dt
      if show2.t < HOLD then return end
      if not show2.file then
        show2.file, show2.to = nextScene()
        show2.from = show2.color or {classColor()}
        show2.to = show2.to or show2.from
        scene2:SetTexture(show2.file); scene2:SetAlpha(0); scene2:Show()
      end
      local k = math.min(1, (show2.t - HOLD) / FADE)
      scene2:SetAlpha(k)
      local a, b = show2.from, show2.to
      tintAll(a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k)
      if k >= 1 then
        scene:SetTexture(show2.file); scene2:SetAlpha(0)
        show2.color, show2.file, show2.t = show2.to, nil, 0
      end
    end
    local function paintScene()
      if not scene then return end
      show2.t, show2.file, show2.color = 0, nil, nil
      scene2:SetAlpha(0)
      tintAll(classColor())
      local GH = GHN.GearEngine
      local ok, image = pcall(function() return GH and GH.GetCharacterScene and (GH:GetCharacterScene()) end)
      if ok and image then
        scene:SetTexture(image); scene:SetVertexColor(.8, .8, .85, 1); scene:Show()
      else scene:Hide() end
    end
    local cr, cg, cb = classColor()
    scene = a:CreateTexture(nil, "BACKGROUND", nil, -7)
    scene:SetPoint("TOPLEFT", 2, -2); scene:SetPoint("BOTTOMRIGHT", -2, 2)
    scene2 = a:CreateTexture(nil, "BACKGROUND", nil, -6)
    scene2:SetAllPoints(scene); scene2:SetVertexColor(.8, .8, .85, 1); scene2:SetAlpha(0)
    -- Darker at the top, so the name and the search row read well.
    local shade = a:CreateTexture(nil, "BACKGROUND", nil, -5)
    shade:SetPoint("TOPLEFT", 2, -2); shade:SetPoint("TOPRIGHT", -2, -2); shade:SetHeight(110)
    shade:SetColorTexture(1, 1, 1, 1)
    if shade.SetGradient and CreateColor then shade:SetGradient("VERTICAL", CreateColor(0, .01, .03, .1), CreateColor(0, .01, .03, .88)) else shade:SetColorTexture(0, .01, .03, .5) end

    -- The map draws into a picture of its own that cuts off whatever sticks
    -- out, so its frame and glow hang on o.front and o.back instead.
    local over = CreateFrame("Frame", nil, o.front or a)
    over:SetPoint("TOPLEFT", a, "TOPLEFT", -17, 17); over:SetPoint("BOTTOMRIGHT", a, "BOTTOMRIGHT", 17, -17)
    over:SetFrameLevel((o.front or a):GetFrameLevel() + 400); over:EnableMouse(false)
    local halo = glow(o.back or a, 80, 1)
    if o.small then
      over:SetPoint("TOPLEFT", a, "TOPLEFT", -13, 13); over:SetPoint("BOTTOMRIGHT", a, "BOTTOMRIGHT", 13, -8)
      ornate(over)
    else
      local edge = over:CreateTexture(nil, "BORDER"); edge:SetAllPoints(); edge:SetTexture(ART .. "ReferenceOrnateBorder.tga")
    end

    -- The name, with a light that runs across it.
    local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    local name = over:CreateFontString(nil, "OVERLAY"); name:SetFont(font, 21, "OUTLINE")
    name:SetPoint("TOPLEFT", a, "TOPLEFT", 14, -12); name:SetText("GEAR HUNTER"); name:SetTextColor(1, .82, .34)
    name:SetShadowColor(cr, cg, cb, .8); name:SetShadowOffset(0, -1)
    local sub = over:CreateFontString(nil, "OVERLAY"); sub:SetFont(font, 12, "OUTLINE")
    sub:SetPoint("TOP", name, "BOTTOM", 0, -2); sub:SetText("N  A  V  I  G  A  T  O  R"); sub:SetTextColor(cr, cg, cb)
    if o.inline then -- a low title bar: all on one line
      name:SetFont(font, 15, "OUTLINE"); name:ClearAllPoints(); name:SetPoint("TOPLEFT", a, "TOPLEFT", 12, -5)
      sub:SetFont(font, 10, "OUTLINE"); sub:ClearAllPoints(); sub:SetPoint("BOTTOMLEFT", name, "BOTTOMRIGHT", 9, 1)
    end
    if o.plain then name:SetText(""); sub:SetText("") end -- the window's own title says enough
    show2.sub = sub
    local line = over:CreateTexture(nil, "ARTWORK"); line:SetPoint("TOP", o.inline and name or sub, "BOTTOM", 0, 2); line:SetSize(170, 16)
    line:SetTexture(ART .. "MidnightGlow.tga"); line:SetBlendMode("ADD"); line:SetVertexColor(1, .8, .4, .9)
    local shine = over:CreateTexture(nil, "OVERLAY", nil, 7); shine:SetTexture("Interface\\Cooldown\\star4"); shine:SetBlendMode("ADD")
    shine:SetSize(46, 46); shine:SetPoint("CENTER", name, "LEFT", 0, 0); shine:SetAlpha(0)
    if o.plain then line:Hide(); shine:Hide() end
    local ag = shine:CreateAnimationGroup(); ag:SetLooping("REPEAT")
    local function anim(kind, order, dur, delay) local n = ag:CreateAnimation(kind); n:SetOrder(order); n:SetDuration(dur); if delay then n:SetStartDelay(delay) end return n end
    local up = anim("Alpha", 1, .2, 3.5); up:SetFromAlpha(0); up:SetToAlpha(1)
    anim("Translation", 2, 1.1):SetOffset(160, 0)
    local down = anim("Alpha", 3, .25); down:SetFromAlpha(1); down:SetToAlpha(0)
    ag:Play()

    -- Sparks in your class color, drifting up behind the lists.
    for i = 1, 14 do
      local sp = a:CreateTexture(nil, "BACKGROUND", nil, -4)
      sp:SetTexture("Interface\\Cooldown\\star4"); sp:SetBlendMode("ADD"); sp:SetVertexColor(cr, cg, cb, 1)
      glowing[#glowing + 1] = {t = sp, a = 1}
      local size = 10 + (i * 7) % 15
      sp:SetSize(size, size); sp:SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", 20 + (i * 137) % (o.wide or 750), 10 + (i * 53) % 130); sp:SetAlpha(0)
      local g = sp:CreateAnimationGroup(); g:SetLooping("REPEAT")
      local t = 5 + (i * 3) % 5
      local mv = g:CreateAnimation("Translation"); mv:SetOffset(-20 + (i * 29) % 40, 300); mv:SetDuration(t); mv:SetStartDelay((i * 11) % 7 * .5)
      local a1 = g:CreateAnimation("Alpha"); a1:SetFromAlpha(0); a1:SetToAlpha(.9); a1:SetDuration(t * .3); a1:SetStartDelay((i * 11) % 7 * .5)
      local a2 = g:CreateAnimation("Alpha"); a2:SetFromAlpha(.9); a2:SetToAlpha(0); a2:SetDuration(t * .5); a2:SetStartDelay((i * 11) % 7 * .5 + t * .5)
      g:Play()
    end
    -- Drag the corner for any size you like; it's remembered.
    local grip = CreateFrame("Button", nil, over)
    grip:SetSize(26, 26); grip:SetPoint("BOTTOMRIGHT", -5, 5); grip:SetFrameLevel(over:GetFrameLevel() + 5)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:RegisterForClicks("RightButtonUp")
    -- Drag the top bar to move it. The game puts its windows back in their
    -- usual place whenever one opens or closes, so put it back in yours.
    local moving, placing = false, false
    local function place()
      local x, y = GHN.db and GHN.db[KX], GHN.db and GHN.db[KY]
      if placing or moving or (o.can and not o.can()) or type(x) ~= "number" or type(y) ~= "number" then return end
      placing = true
      a:ClearAllPoints(); a:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / a:GetScale(), y / a:GetScale())
      placing = false
    end
    hooksecurefunc(a, "SetPoint", place)
    a:SetMovable(true); a:SetClampedToScreen(true)
    local function handle(l, t, w, h, r)
      local d = CreateFrame("Frame", nil, over)
      d:SetFrameLevel(over:GetFrameLevel() + 4); d:EnableMouse(true); d:RegisterForDrag("LeftButton")
      d:SetPoint("TOPLEFT", a, "TOPLEFT", l, t); d:SetHeight(h)
      if r then d:SetPoint("TOPRIGHT", a, "TOPRIGHT", r, t) else d:SetWidth(w) end
      d:SetScript("OnDragStart", function() if o.can and not o.can() then return end moving = true; a:StartMoving() end)
      local function drop()
        if not moving then return end
        a:StopMovingOrSizing(); a:SetUserPlaced(false); moving = false
        GHN.db[KX], GHN.db[KY] = a:GetLeft() * a:GetScale(), a:GetTop() * a:GetScale()
        place()
      end
      d:SetScript("OnDragStop", drop); d:SetScript("OnHide", drop)
      d:SetScript("OnMouseUp", function(_, b)
        if b == "RightButton" and not (o.can and not o.can()) then
          GHN.db[KX], GHN.db[KY] = nil, nil
          o.home()
        end
      end)
      d:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine("Drag to move the window"); GameTooltip:AddLine("Right-click to put it back", 1, 1, 1); GameTooltip:Show() end)
      d:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    handle(0, 12, nil, o.top or 40, o.right or -44) -- along the top
    if not o.inline then handle(0, -28, 164, 34) end -- and the name
    if o.crown then handle(0, 12 + o.crown, nil, o.crown, 0) end -- and whatever stands on top
    place()
    local function size(v) if o.can and not o.can() then return end GHN.db[o.key .. "Scale"] = v; a:SetScale(v); place(); if o.resized then o.resized() end end
    grip:SetScript("OnMouseDown", function(self, b)
      if b ~= "LeftButton" then return end
      self:SetScript("OnUpdate", function()
        local px = UIParent:GetEffectiveScale()
        local x = GetCursorPosition() - (a:GetLeft() or 0) * a:GetEffectiveScale()
        local most = math.min(2, UIParent:GetHeight() * .92 / (o.tall and o.tall() or a:GetHeight()), o.want and o.want(UIParent:GetWidth() * .94) or UIParent:GetWidth() * .97 / a:GetWidth())
        size(math.max(.8, math.min(most, o.want and o.want(x / px) or x / (a:GetWidth() * px))))
      end)
    end)
    grip:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    grip:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    grip:SetScript("OnClick", function(_, b) if b == "RightButton" then size(o.scale) end end)
    grip:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine("Drag to make it bigger or smaller"); GameTooltip:AddLine("Right-click for the usual size", 1, 1, 1); GameTooltip:Show() end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local at = 0
    over:SetScript("OnUpdate", function(_, dt) at = (at + (dt or 0)) % 1000; halo:SetAlpha(.72 + .28 * math.sin(at * 1.9)); slides(dt or 0) end)
    return {glow = glow, paintScene = paintScene, place = place, scene = scene, scene2 = scene2, grip = grip}
  end
  local W -- the auction house's
  local tabs = {}
  local function paintTabs()
    for tab, t in pairs(tabs) do
      local on = tab.LeftActive and tab.LeftActive:IsShown()
      t.bg:SetColorTexture(unpack(on and BLUE or DARK))
      t.halo:SetShown(on == true)
      local text = tab.Text or (tab.GetFontString and tab:GetFontString())
      if text then
        text:ClearAllPoints(); text:SetPoint("CENTER", 0, 0)
        if on then text:SetTextColor(1, 1, 1) else text:SetTextColor(1, .82, .34) end
      end
    end
  end
  local function paint(f, header)
    if done[f] then return end
    done[f] = true
    local kind = f:GetObjectType()
    if kind == "Button" and f.Left and f.Right and (f.Middle or f.Center) then
      for _, k in ipairs({"Left", "Middle", "Center", "Right", "LeftActive", "MiddleActive", "RightActive"}) do hide(f[k]) end
      if f.LeftActive then
        tabs[f] = {bg = fill(f, DARK, TRIM, 1), halo = W.glow(f, 20, .8)}
      else
        local bg = fill(f, header and DARK or BLUE, header and STEEL or TRIM, 1, 0, header and 0 or -1, 0, header and 0 or 1)
        if not header then
          W.glow(f, 18, .6)
          f:HookScript("OnEnter", function() bg:SetColorTexture(.075, .38, .65, 1) end)
          f:HookScript("OnLeave", function() bg:SetColorTexture(unpack(BLUE)) end)
        end
      end
    elseif kind == "EditBox" and f.Left and f.Right then
      hide(f.Left); hide(f.Middle); hide(f.Right)
      fill(f, {.01, .02, .035, 1}, STEEL, 1, -5, 0, 0, 0)
    elseif f.NineSlice and f ~= AuctionHouseFrame then
      hide(f.NineSlice); hide(f.Bg); hide(f.Background)
      fill(f, PANEL, STEEL)
    elseif f.NormalTexture and f.SelectedTexture and f.HighlightTexture then
      -- The category list down the left side.
      f.NormalTexture:SetDesaturated(true); f.NormalTexture:SetVertexColor(.3, .55, .9); f.NormalTexture:SetAlpha(.7)
      f.SelectedTexture:SetDesaturated(true); f.SelectedTexture:SetVertexColor(1, .79, .36)
    end
  end
  local function walk(f, depth, header)
    paint(f, header)
    if depth > 7 then return end
    for _, child in ipairs({f:GetChildren()}) do
      if child ~= f.NineSlice and not (child.IsForbidden and child:IsForbidden()) then
        walk(child, depth + 1, header or child == f.HeaderContainer)
      end
    end
  end
  -- One row under the window, clear of the frame: the three pages on the
  -- left, Gear Hunter's own two on the right.
  local function arrange(a)
    local last
    for _, tab in ipairs({a.BuyTab, a.SellTab, a.AuctionsTab}) do
      if tabs[tab] then
        tab:ClearAllPoints()
        if last then tab:SetPoint("LEFT", last, "RIGHT", 10, 0) else tab:SetPoint("TOPLEFT", a, "BOTTOMLEFT", 8, -20) end
        tab:SetSize(108, 30); tab:SetFrameLevel(a:GetFrameLevel() + 410)
        last = tab
      end
    end
    -- Out from under the name.
    local inner = a.AuctionsFrame and a.AuctionsFrame.AuctionsTab
    if inner then inner:ClearAllPoints(); inner:SetPoint("TOPLEFT", a, "TOPLEFT", 186, -40) end
    for _, f in ipairs({a.ItemSellFrame or false, a.CommoditiesSellFrame or false}) do
      if f then for _, k in ipairs({"CreateAuctionTabLeft", "CreateAuctionTabMiddle", "CreateAuctionTabRight", "CreateAuctionLabel"}) do hide(f[k]) end end
    end
    local prev
    for _, b in ipairs({GHN.auctionScanButton or false, GHN.auctionLevelButton or false}) do
      if b then
        b:ClearAllPoints()
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -10, 0) else b:SetPoint("TOPRIGHT", a, "BOTTOMRIGHT", -8, -20) end
        b:SetSize(158, 30); b:SetFrameLevel(a:GetFrameLevel() + 410)
        prev = b
      end
    end
  end
  local function dress()
    local a = AuctionHouseFrame
    if not a or not a:IsShown() or not GHN:AlertOption("auctionSkin") then return end
    if not done[a] then
      done[a] = true
      hide(a.NineSlice); hide(a.Bg); hide(a.TopTileStreaks); hide(a.PortraitContainer); hide(a.portrait)
      fill(a, NAVY, TRIM, 2)
      W = window(a, {key = "auction", scale = 1.25, home = function() if UpdateUIPanelPositions then pcall(UpdateUIPanelPositions, a) end end})
      a:SetScale(tonumber(GHN.db and GHN.db.auctionScale) or 1.25)
      if a.MoneyFrameBorder then for _, r in ipairs({a.MoneyFrameBorder:GetRegions()}) do hide(r) end end
      local title = a.TitleContainer and a.TitleContainer.TitleText
      if title then title:SetTextColor(1, .79, .36) end
    end
    walk(a, 0)
    arrange(a)
    paintTabs()
  end
  local ev = CreateFrame("Frame")
  pcall(ev.RegisterEvent, ev, "AUCTION_HOUSE_SHOW")
  local since = 0
  ev:SetScript("OnEvent", function() C_Timer.After(0, function() GHN:Safe("Auction house look", function() dress(); if W then W.paintScene() end end) end) end)
  -- Lists make their rows as you scroll, so look again now and then.
  ev:SetScript("OnUpdate", function(_, el)
    since = since + (el or 0)
    if since < 0.4 then return end
    since = 0
    if AuctionHouseFrame and AuctionHouseFrame:IsShown() then GHN:Safe("Auction house look", dress) end
  end)

  -- ========================================================= one big bag ==
  -- The game's own Combined Backpack in the same clothes, sorted into
  -- sections. The item buttons are the game's: they only change places, so
  -- using, selling and dragging work as always.
  local bagFrame = ContainerFrameCombinedBags
  if bagFrame and bagFrame.UpdateItemLayout and hooksecurefunc then
    local COLS, CELL, PAD, TOP, HEAD = 14, 42, 18, 78, 20
    local SECTIONS = {{"open", "Open or use"}, {"gear", "Gear"}, {"use", "Potions, food and scrolls"}, {"craft", "Crafting"},
      {"quest", "Quest items"}, {"other", "Everything else"}, {"junk", "Junk"}, {"free", "Free space"}}
    local CLASS = {[2] = "gear", [4] = "gear", [0] = "use", [7] = "craft", [3] = "craft", [8] = "craft", [9] = "craft", [5] = "craft", [19] = "craft", [12] = "quest"}
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local W, dirty, wait = nil, false, 0
    local boxes, slots = {}, {}
    local function on() return GHN.db and GHN:AlertOption("bagLook") end

    -- The reagent bag is a window of its own: when it's open, its items join
    -- the Crafting section and the empty window steps aside.
    local function reagentFrame()
      for i = 1, 13 do
        local r = _G["ContainerFrame" .. i]
        if r and r:IsShown() and r.GetBagID and r:GetBagID() == 5 then return r end
      end
    end
    local ART_KEYS = {"NineSlice", "Bg", "TitleContainer", "PortraitContainer", "PortraitButton", "CloseButton", "FilterIcon"}
    -- Its item buttons move into the big bag (left in their own window they
    -- didn't draw) and go home again when it closes.
    local tucked, tuck
    local moved, watched = {}, {}
    function tuck(r, away)
      for _, k in ipairs(ART_KEYS) do if r[k] and r[k].SetAlpha then r[k]:SetAlpha(away and 0 or 1) end end
      for _, k in ipairs({"PortraitButton", "CloseButton"}) do if r[k] then r[k]:EnableMouse(not away) end end
      r:EnableMouse(not away)
      if away then
        for _, b in r:EnumerateValidItems() do
          if b:GetParent() ~= bagFrame then b:SetParent(bagFrame) end
          moved[b] = r
        end
        if not watched[r] then
          watched[r] = true
          r:HookScript("OnHide", function() if tucked == r then tuck(r, false) end end)
        end
      else
        for b, home in pairs(moved) do b:SetScale(1); b:SetParent(home) end
        wipe(moved)
      end
      tucked = away and r or nil
    end

    local function kind(bag, slot, special)
      local info = call(C_Container.GetContainerItemInfo, bag, slot)
      local id = info and plain(info.itemID)
      if not id then return "free", 0, 0 end
      local _, _, _, _, _, class, sub = call(instant, id)
      class, sub = plain(class) or 15, plain(sub) or 0
      local rank = (plain(info.quality) or 0) * 1000
      local where = special[bag .. ":" .. slot]
      if not where then
        local q = call(C_Container.GetContainerItemQuestInfo, bag, slot)
        if type(q) == "table" and (plain(q.isQuestItem) or plain(q.questID)) then where = "quest" end
      end
      where = where or (class == 5 and sub == 1 and "other") or CLASS[class] or "other"
      if where == "gear" then rank = ilvl(plain(info.hyperlink)) or 0 else rank = rank - class * 100000 - sub * 10000 end
      return where, rank, id
    end

    local function box(i)
      local b = boxes[i]
      if b then return b end
      b = {}
      b.bg = bagFrame:CreateTexture(nil, "BACKGROUND", nil, -3); b.bg:SetColorTexture(.012, .026, .045, .6)
      b.line = bagFrame:CreateTexture(nil, "BORDER"); b.line:SetColorTexture(1, .79, .36, .55); b.line:SetHeight(1)
      b.text = bagFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal"); b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
      boxes[i] = b
      return b
    end

    local function fit(H)
      local want = tonumber(GHN.db.bagScale) or 1.15
      bagFrame:SetScale(math.min(want, (UIParent:GetHeight() - 60) / (H or bagFrame:GetHeight())))
      if W then W.place() end
      if tucked then
        tucked:SetScale(bagFrame:GetScale())
        tucked:ClearAllPoints(); tucked:SetPoint("TOPLEFT", bagFrame, "TOPLEFT", 0, 0)
      end
    end

    local function layout()
      if not W or not on() or not bagFrame:IsShown() then return end
      dirty = false
      local special = {}
      if GHN:AlertOption("junkMark") and GHN.FindJunkGear then
        local ok, list = pcall(GHN.FindJunkGear, GHN)
        for _, j in ipairs(ok and list or {}) do special[j.bag .. ":" .. j.slot] = "junk" end
      end
      if GHN:AlertOption("openMark") then for _, o in ipairs(GHN.openList or {}) do special[o.bag .. ":" .. o.slot] = "open" end end
      local lists = {}
      for _, s in ipairs(SECTIONS) do lists[s[1]] = {} end
      local function take(frame)
        for _, b in frame:EnumerateValidItems() do
          local bag, slot = b:GetBagID(), b:GetID()
          local where, rank, id = kind(bag, slot, special)
          local l = lists[where]
          l[#l + 1] = {b = b, rank = rank, id = id, at = bag * 1000 + slot}
        end
      end
      take(bagFrame)
      local r = reagentFrame()
      if tucked and tucked ~= r then tuck(tucked, false) end
      if r then tuck(r, true); take(r) end

      local x, y, tall, n, art = 0, 0, 0, 0, 0
      for _, s in ipairs(SECTIONS) do
        local l = lists[s[1]]
        if #l > 0 then
          table.sort(l, function(p, q)
            if p.rank ~= q.rank then return p.rank > q.rank end
            if p.id ~= q.id then return p.id < q.id end
            return p.at < q.at
          end)
          -- Small sections share a row.
          -- Every free slot shows, a size smaller so the bag stays handy.
          local free = s[1] == "free"
          if free then table.sort(l, function(p, q) return p.at < q.at end) end
          local size = free and 28 or CELL
          local cols = free and math.floor(COLS * CELL / size) or COLS
          local wide, only = free and COLS or math.min(COLS, math.max(#l, 4)), 0
          if free then for _, it in ipairs(l) do if it.at >= 5000 then only = only + 1 end end end
          if x > 0 and x + wide > COLS then x, y, tall = 0, y + tall, 0 end
          if not free then cols = wide end
          local rows = math.ceil(#l / cols)
          local left, top = PAD + x * CELL, TOP + y
          n = n + 1
          local b = box(n)
          b.bg:ClearAllPoints(); b.bg:SetPoint("TOPLEFT", left - 5, -top + 3); b.bg:SetSize(wide * CELL + 5, HEAD + rows * size + 1)
          b.text:ClearAllPoints(); b.text:SetPoint("TOPLEFT", left, -top - 1); b.text:SetWidth(wide * CELL - 6)
          b.text:SetText(s[2] .. "  |cff8fb4d8" .. #l .. (only > 0 and only < #l and ("  (" .. only .. " for crafting only)") or "") .. "|r")
          b.line:ClearAllPoints(); b.line:SetPoint("TOPLEFT", left - 3, -top - 15); b.line:SetWidth(wide * CELL)
          b.bg:Show(); b.text:Show(); b.line:Show()
          for i, it in ipairs(l) do
            local k, at = size / CELL, i - 1
            local px, py = left + at % cols * size, -(top + HEAD + math.floor(at / cols) * size)
            it.b:SetScale(k)
            it.b:ClearAllPoints(); it.b:SetPoint("TOPLEFT", bagFrame, "TOPLEFT", px / k, py / k)
            if free and it.at >= 5000 then
              art = art + 1
              local t = slots[art]
              if not t then
                t = bagFrame:CreateTexture(nil, "BORDER")
                if t.SetAtlas then t:SetAtlas("bags-item-slot64") end
                slots[art] = t
              end
              t:ClearAllPoints(); t:SetPoint("TOPLEFT", px, py); t:SetSize(37 * k, 37 * k); t:Show()
            end
          end
          tall = math.max(tall, HEAD + rows * size + 9)
          x = x + wide + .3
          if x + 4 > COLS then x, y, tall = 0, y + tall, 0 end
        end
      end
      for i = n + 1, #boxes do boxes[i].bg:Hide(); boxes[i].text:Hide(); boxes[i].line:Hide() end
      for i = art + 1, #slots do slots[i]:Hide() end
      local extra = call(bagFrame.CalculateExtraHeight, bagFrame) or 30
      local H = TOP + y + tall + extra + 10
      bagFrame:SetSize(PAD * 2 + COLS * CELL - 5, H)
      fit(H)
    end

    local function searchRow()
      if not W or not on() then return end
      if BagItemSearchBox and BagItemSearchBox:GetParent() == bagFrame then
        BagItemSearchBox:ClearAllPoints(); BagItemSearchBox:SetPoint("TOPLEFT", bagFrame, "TOPLEFT", 200, -38); BagItemSearchBox:SetWidth(300)
      end
      if BagItemAutoSortButton and BagItemAutoSortButton:GetParent() == bagFrame then
        BagItemAutoSortButton:ClearAllPoints(); BagItemAutoSortButton:SetPoint("TOPRIGHT", bagFrame, "TOPRIGHT", -14, -35)
      end
    end

    local function dressBag()
      if W or not on() then return end
      local a = bagFrame
      hide(a.NineSlice); hide(a.Bg); hide(a.TopTileStreaks); hide(a.PortraitContainer); hide(a.portrait)
      fill(a, NAVY, TRIM, 2)
      W = window(a, {key = "bag", scale = 1.15, wide = 560, resized = function() fit() end, home = function()
        a:ClearAllPoints(); a:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -30, 90)
      end})
      local title = a.TitleContainer and a.TitleContainer.TitleText
      if title then title:SetTextColor(1, .79, .36) end
      -- The game's bag menu sat under the round picture: a small gear now.
      local menu = a.PortraitButton
      if menu then
        menu:ClearAllPoints(); menu:SetPoint("TOPRIGHT", a, "TOPRIGHT", -46, -37); menu:SetSize(22, 22)
        hide(menu.Highlight)
        local g = menu:CreateTexture(nil, "ARTWORK"); g:SetAllPoints(); g:SetTexture("Interface\\Buttons\\UI-OptionsButton")
      end
      -- Look again when things change, but never while your mouse is in the
      -- bag: nothing should jump out from under a click.
      local ticker = CreateFrame("Frame", nil, a)
      ticker:SetScript("OnUpdate", function(_, dt)
        wait = wait + (dt or 0)
        if wait < .3 then return end
        wait = 0
        local r = reagentFrame()
        if r ~= tucked or GHN.bagsChanged then dirty = true; GHN.bagsChanged = nil end
        -- The top bar is fine, so the sort button tidies up right away.
        if dirty and (r ~= tucked or not a:IsMouseOver(-TOP, 0, 0, 0)) and not (GetCursorInfo and GetCursorInfo()) then GHN:Safe("One big bag", layout) end
      end)
    end

    hooksecurefunc(bagFrame, "UpdateItemLayout", function() GHN:Safe("One big bag", layout) end)
    hooksecurefunc(bagFrame, "UpdateSearchBox", function() GHN:Safe("One big bag", searchRow) end)
    if type(UpdateContainerFrameAnchors) == "function" then
      hooksecurefunc("UpdateContainerFrameAnchors", function() if W and on() and bagFrame:IsShown() then GHN:Safe("One big bag", fit) end end)
    end
    bagFrame:HookScript("OnShow", function()
      GHN:Safe("One big bag", function() dressBag(); if W then W.paintScene(); searchRow(); layout() end end)
    end)
    bagFrame:HookScript("OnHide", function() if tucked then tuck(tucked, false) end end)
    -- With separate bags, a small bag on the backpack's title bar brings the
    -- one big bag back (the game hides that choice in a menu).
    local home = ContainerFrame1
    if home and home.HookScript and SetCVar then
      local back = CreateFrame("Button", nil, home)
      back:SetSize(20, 20); back:SetPoint("TOPRIGHT", home, "TOPRIGHT", -26, -1); back:SetFrameLevel(home:GetFrameLevel() + 520)
      back:SetNormalTexture("Interface\\Buttons\\Button-Backpack-Up")
      back:SetScript("OnClick", function() SetCVar("combinedBags", 1) end)
      back:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText("One big Gear Hunter bag", 1, .79, .36)
        GameTooltip:AddLine("Click to put all your bags back in one.", 1, 1, 1); GameTooltip:Show()
      end)
      back:SetScript("OnLeave", function() GameTooltip:Hide() end)
      home:HookScript("OnShow", function() back:SetShown(on() and home.GetBagID and home:GetBagID() == 0) end)
    end
    local bev = CreateFrame("Frame")
    for _, e in ipairs({"BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED"}) do pcall(bev.RegisterEvent, bev, e) end
    bev:SetScript("OnEvent", function() dirty = true; C_Timer.After(1.2, function() dirty = true end) end)
  end

  -- ============================================================ world map ==
  -- The map and quest log in the same clothes. Only paint around the edge and
  -- the header: the map itself, its pins and your quests are untouched.
  local m = WorldMapFrame
  if m and m.BorderFrame and hooksecurefunc then
    local MW, front, back, nav
    local function on() return GHN.db and GHN:AlertOption("mapLook") end
    local function can() -- the game locks some windows in a fight
      return not m.isMaximized and not (InCombatLockdown and InCombatLockdown() and m:IsProtected())
    end
    -- A long path ran on over the quest search box: make it a bit smaller
    -- until it fits.
    local function fitPath()
      local bar, room = m.NavBar, m.TitleCanvasSpacerFrame
      local last = bar and type(bar.navList) == "table" and bar.navList[#bar.navList]
      if not last or not room or not last:GetRight() or not bar:GetLeft() or not room:GetRight() then return end
      local want = last:GetRight() - bar:GetLeft() + 12
      local k = math.max(.6, math.min(1, (room:GetRight() - room:GetLeft() - 14) / want))
      if math.abs(bar:GetScale() - k) > .01 then bar:SetScale(k); nav() end
    end
    -- Drag the corner and only the map grows: the quest list beside it is
    -- scaled back by as much, and the window is only as wide as that needs.
    -- Seen from the map its own area never changes, so clicks stay right.
    local quests, spot, tabAt = QuestMapFrame, nil, nil
    local function mapWide() return plain(m.minimizedWidth) or 702 end
    local function logWide() return plain(m.questLogWidth) or 333 end
    local function logOpen() return quests and quests:IsShown() and not m.isMaximized end
    local function locked() return InCombatLockdown and InCombatLockdown() and m:IsProtected() end
    local function usualWidth() -- before the game measures it
      if MW and logOpen() and not locked() then m:SetWidth(mapWide() + logWide()) end
    end
    local function scaled() -- the frame and the glow keep the map's size
      if not MW then return end
      local v = m.isMaximized and 1 or tonumber(GHN.db.mapScale) or 1
      if not locked() and math.abs(m:GetScale() - v) > .001 then m:SetScale(v) end
      local k = m:GetScale()
      front:SetScale(k); back:SetScale(k)
      MW.grip:SetShown(not m.isMaximized)
      if not logOpen() or locked() then return end
      if not spot then
        spot = {}
        for n = 1, quests:GetNumPoints() do spot[n] = {quests:GetPoint(n)} end
        if quests.QuestsTab and quests.QuestsTab:GetPoint() then tabAt = {quests.QuestsTab:GetPoint()} end
      end
      quests:SetScale(1 / k)
      for _, q in ipairs(spot) do quests:SetPoint(q[1], q[2], q[3], (q[4] or 0) * k, (q[5] or 0) * k) end
      -- Quests, events and the legend stick out past the frame.
      if tabAt then quests.QuestsTab:SetPoint(tabAt[1], tabAt[2], tabAt[3], (tabAt[4] or 0) + 4 + 17 * k, tabAt[5] or 0) end
      m:SetWidth(mapWide() + logWide() / k)
      if m.TitleCanvasSpacerFrame then m.TitleCanvasSpacerFrame:SetPoint("BOTTOMRIGHT", m, "TOPRIGHT", -3 - logWide() / k, -67) end
    end
    local function header()
      if not MW or not on() then return end
      local B = m.BorderFrame
      hide(B.NineSlice); hide(B.PortraitContainer); hide(B.Bg); hide(B.TopTileStreaks); hide(B.InsetBorderTop)
      if B.Tutorial then hide(B.Tutorial); B.Tutorial:EnableMouse(false) end
      local title = B.TitleContainer and B.TitleContainer.TitleText
      if title then title:SetTextColor(1, .79, .36) end
      back:SetShown(not m.isMaximized) -- the big map has its own, below
    end
    local busy
    function nav() -- where the round picture was
      if busy or not MW or not on() or not m.NavBar or not m.TitleCanvasSpacerFrame then return end
      busy = true
      local k = m.NavBar:GetScale()
      m.NavBar:SetPoint("TOPLEFT", m.TitleCanvasSpacerFrame, "TOPLEFT", 10 / k, -25 / k)
      busy = false
    end
    local function dressMap()
      if not on() or not m:IsShown() then return end
      if not MW then
        if InCombatLockdown and InCombatLockdown() then return end -- next time
        front, back = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
        front:SetAllPoints(m); back:SetAllPoints(m)
        front:SetFrameStrata("HIGH"); front:SetFrameLevel(m.BorderFrame:GetFrameLevel() + 1)
        back:SetFrameStrata("LOW"); back:SetFrameLevel(5)
        front:EnableMouse(false); back:EnableMouse(false)
        fill(m, NAVY, TRIM, 2)
        MW = window(m, {key = "map", scale = 1, wide = 680, front = front, back = back, inline = true, resized = function() scaled() end, top = 34, right = -176, can = can,
          want = function(px) return logOpen() and (px - logWide()) / mapWide() or px / m:GetWidth() end,
          home = function() if UpdateUIPanelPositions then pcall(UpdateUIPanelPositions, m) end end})
        -- With the big map, the scene and the glow fill the black on both
        -- sides. They sit on the game's own backdrop, so they cover the rest
        -- of the screen the way the black did.
        local wall = m.BlackoutFrame
        if wall then
          -- Two pictures on each side, each the size the scene has in the other
          -- windows. Stretched over the whole screen it looked blown up.
          local rim = CreateFrame("Frame", nil, wall)
          rim:SetAllPoints(m); rim:SetFrameLevel(wall:GetFrameLevel() + 3); rim:EnableMouse(false)
          MW.glow(rim, 40, .7)
          local parts = {}
          for n = 1, 4 do
            local q = {left = n <= 2, top = n % 2 == 1, at = ({.2, .66, .4, .84})[n]}
            q.a = wall:CreateTexture(nil, "BACKGROUND", nil, 1); q.b = wall:CreateTexture(nil, "BACKGROUND", nil, 2)
            q.b:SetAllPoints(q.a)
            q.line = wall:CreateTexture(nil, "BORDER"); q.line:SetColorTexture(1, .79, .36, .8); q.line:SetHeight(2)
            q.line:SetPoint(q.top and "BOTTOMLEFT" or "TOPLEFT", q.a); q.line:SetPoint(q.top and "BOTTOMRIGHT" or "TOPRIGHT", q.a)
            parts[n] = q
          end
          local was1, was2, wasW
          rim:SetScript("OnUpdate", function()
            local W, H = wall:GetWidth(), wall:GetHeight()
            local w = (W - m:GetWidth() * m:GetScale()) / 2
            if w > 4 and w ~= wasW then
              wasW = w
              local h = H / 2 - 3
              local u = math.min(.5, w / h * 9 / 16) / 2 -- how much of a 16 by 9 picture fits
              for _, q in ipairs(parts) do
                local side = (q.top and "TOP" or "BOTTOM") .. (q.left and "LEFT" or "RIGHT")
                q.a:ClearAllPoints(); q.a:SetPoint(side, wall, side); q.a:SetSize(w, h)
                local c = math.max(u, math.min(1 - u, q.at))
                q.a:SetTexCoord(c - u, c + u, 0, 1); q.b:SetTexCoord(c - u, c + u, 0, 1)
              end
            end
            local f1, f2 = MW.scene:GetTexture(), MW.scene2:GetTexture()
            if f1 ~= was1 then was1 = f1; for _, q in ipairs(parts) do q.a:SetTexture(f1) end end
            if f2 ~= was2 then was2 = f2; for _, q in ipairs(parts) do q.b:SetTexture(f2) end end
            local k = MW.scene2:GetAlpha()
            for _, q in ipairs(parts) do q.b:SetAlpha(k) end
          end)
        end
        if m.NavBar then
          hooksecurefunc(m.NavBar, "SetPoint", nav)
          local t, watch = 0, CreateFrame("Frame", nil, front)
          watch:SetScript("OnUpdate", function(_, dt) t = t + (dt or 0); if t > .2 then t = 0; GHN:Safe("World map look", fitPath) end end)
        end
        -- Let the scene show through behind the quest list.
        local q = QuestMapFrame and QuestMapFrame.QuestsFrame
        local bg = q and ((q.ScrollFrame and q.ScrollFrame.Background) or q.Background)
        if bg and bg.SetAlpha then bg:SetAlpha(.4); bg:SetPoint("BOTTOMRIGHT", bg:GetParent(), "BOTTOMRIGHT", 0, 0) end
        MW.paintScene()
      end
      front:Show(); header(); nav(); scaled(); MW.place()
    end
    local function go() GHN:Safe("World map look", dressMap) end
    m:HookScript("OnShow", go)
    m:HookScript("OnHide", function() if front then front:Hide(); back:Hide() end end)
    if type(m.SetQuestLogPanelShown) == "function" then hooksecurefunc(m, "SetQuestLogPanelShown", function() if on() then GHN:Safe("World map look", usualWidth) end end) end
    for _, k in ipairs({"SynchronizeDisplayState", "Minimize", "Maximize", "UpdateSpacerFrameAnchoring"}) do if type(m[k]) == "function" then hooksecurefunc(m, k, go) end end
  end

  -- ================================================== bank by expansion ==
  -- Under the bank window: how much you have from each expansion, across every
  -- tab. Click one to see just those things; take one out, or all of them.
  do
    local COLS, CELL, ROWS, WIDE = 18, 39, 4, 738
    local groups, picked, job, panel, scroll, loading = {}, nil, nil, nil, 0, false
    local rows, cells, wanted, dimmed = {}, {}, {}, false
    local function on() return GHN.db and GHN:AlertOption("bankExpansion") end
    local function bank() return BankFrame and (BankFrame.BankPanel or BankPanel) end
    local function open() local b = bank(); return b and b:IsVisible() and b or nil end
    local function kindOf(b) return (Enum.BankType and call(b.GetActiveBankType, b) == Enum.BankType.Account) and "Account" or "Character" end
    local function tabsOf(kind)
      local list = {}
      for name, id in pairs(Enum.BagIndex or {}) do
        local n = tostring(name):match("^" .. kind .. "BankTab_(%d+)$")
        if n then list[#list + 1] = {id = id, n = tonumber(n)} end
      end
      table.sort(list, function(x, y) return x.n < y.n end)
      return list
    end
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local function expName(id) return _G["EXPANSION_NAME" .. id] or ("Expansion " .. id) end
    local function read()
      local b = open()
      groups, loading = {}, false
      if not b then return end
      for _, tab in ipairs(tabsOf(kindOf(b))) do
        for slot = 1, plain(call(C_Container.GetContainerNumSlots, tab.id)) or 0 do
          local it = call(C_Container.GetContainerItemInfo, tab.id, slot)
          local link, id = it and plain(it.hyperlink), it and plain(it.itemID)
          if id then
            local ok, name, _, quality, _, _, _, _, _, _, _, _, _, _, _, exp, _, reagent = pcall(info, link or id)
            exp = ok and plain(exp) or nil
            if not (ok and plain(name)) and C_Item and C_Item.RequestLoadItemDataByID and not (C_PetJournal and link and link:find("battlepet:")) then
              loading = true; call(C_Item.RequestLoadItemDataByID, id)
            end
            local key = type(exp) == "number" and exp or -1
            local g = groups[key]
            if not g then g = {key = key, items = {}, tabs = {}}; groups[key] = g end
            g.items[#g.items + 1] = {bag = tab.id, slot = slot, id = id, link = link, icon = plain(it.iconFileID), count = plain(it.stackCount) or 1,
              quality = plain(it.quality) or plain(quality) or 1, reagent = plain(reagent) == true, name = plain(name) or ""}
            g.tabs[tab.n] = true
          end
        end
      end
      for _, g in pairs(groups) do
        table.sort(g.items, function(x, y)
          if x.quality ~= y.quality then return x.quality > y.quality end
          if x.name ~= y.name then return x.name < y.name end
          return x.bag * 1000 + x.slot < y.bag * 1000 + y.slot
        end)
      end
    end

    -- Moving: one pick up and one put down each, a few at a time, and only
    -- into free slots. It stops when your bags are full or the bank closes.
    local function freeSlot(it, held)
      for _, bag in ipairs(it.reagent and {5, 0, 1, 2, 3, 4} or {0, 1, 2, 3, 4}) do
        for slot = 1, plain(call(C_Container.GetContainerNumSlots, bag)) or 0 do
          local k = bag * 1000 + slot
          if not held[k] and not call(C_Container.GetContainerItemInfo, bag, slot) then return bag, slot, k end
        end
      end
    end
    local paintPanel
    local function finish(why)
      local j = job
      job = nil
      if not j then return end
      local left = 0
      for _, it in ipairs(j.list) do
        local now = call(C_Container.GetContainerItemInfo, it.bag, it.slot)
        if now and plain(now.itemID) == it.id then left = left + 1 end
      end
      local got = #j.list - left
      if #j.list > 1 or why then
        say("Took out " .. got .. (got == 1 and " thing" or " things") .. " from " .. j.name .. (why and (". " .. why .. (left > 0 and (" " .. left .. " left in the bank.") or "")) or "."))
      end
      if panel then read(); paintPanel() end
    end
    local function step()
      local j = job
      if not j then return end
      if not open() then return finish("The bank closed.") end
      if InCombatLockdown and InCombatLockdown() then return finish("You're in a fight.") end
      if GetCursorInfo and GetCursorInfo() then return end -- you're holding something
      local waiting, sent = 0, 0
      for _, it in ipairs(j.list) do
        if not it.done then
          local now = call(C_Container.GetContainerItemInfo, it.bag, it.slot)
          if not now or plain(now.itemID) ~= it.id then it.done = true
          else
            waiting = waiting + 1
            if not plain(now.isLocked) and sent < 5 and (it.tries or 0) < 4 and GetTime() - (it.at or 0) > 1.2 then
              local bag, slot, k = freeSlot(it, j.held)
              if not bag then
                if j.flying and GetTime() - j.flying < 1.5 then return end
                return finish("Your bags are full.")
              end
              it.tries, it.at, j.held[k], j.flying = (it.tries or 0) + 1, GetTime(), true, GetTime()
              C_Container.PickupContainerItem(it.bag, it.slot)
              C_Container.PickupContainerItem(bag, slot)
              if GetCursorInfo and GetCursorInfo() then ClearCursor() end
              sent = sent + 1
            elseif (it.tries or 0) >= 4 and GetTime() - (it.at or 0) > 1.5 then it.done = true end
          end
        end
      end
      if waiting == 0 then finish() end
    end
    local function take(list, name)
      if job then return finish("Stopped.") end
      local copy = {}
      for _, it in ipairs(list) do copy[#copy + 1] = {bag = it.bag, slot = it.slot, id = it.id, reagent = it.reagent} end
      if #copy == 0 then return end
      job = {list = copy, name = name, held = {}}
      step(); paintPanel()
    end

    local function text(parent, font, r, g, b) local t = parent:CreateFontString(nil, "ARTWORK", font); t:SetTextColor(r, g, b); t:SetWordWrap(false); return t end
    local function button(parent, w, h, label)
      local b = CreateFrame("Button", nil, parent)
      b:SetSize(w, h); fill(b, BLUE, TRIM, 1)
      b.text = text(b, "GameFontNormalSmall", 1, .86, .5); b.text:SetPoint("CENTER"); b.text:SetText(label)
      local hi = b:CreateTexture(nil, "HIGHLIGHT"); hi:SetAllPoints(); hi:SetColorTexture(1, 1, 1, .14)
      return b
    end
    local function build(parent)
      panel = CreateFrame("Frame", nil, parent)
      panel:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -40); panel:SetSize(WIDE, 200)
      panel:EnableMouse(true); panel:EnableMouseWheel(true)
      fill(panel, NAVY, TRIM, 2)
      panel.head = text(panel, "GameFontNormalLarge", 1, .79, .36); panel.head:SetPoint("TOPLEFT", 14, -10)
      panel.note = text(panel, "GameFontHighlightSmall", .7, .8, .9); panel.note:SetPoint("TOPRIGHT", -44, -14)
      local fold = button(panel, 24, 20, "-"); fold:SetPoint("TOPRIGHT", -10, -9); panel.fold = fold
      fold:SetScript("OnClick", function() GHN.db.bankFold = not GHN.db.bankFold or nil; if GHN.db.bankFold then picked = nil end; paintPanel() end)
      panel:SetScript("OnMouseWheel", function(_, d) scroll = scroll - d; paintPanel() end)
      local t = 0
      panel:SetScript("OnUpdate", function(_, dt)
        t = t + (dt or 0)
        if t < .25 then return end
        t = 0
        GHN:Safe("Bank by expansion", function()
          if job then step() end
          local b = open()
          if not b then return end
          local kind = kindOf(b)
          if panel.kind ~= kind or panel.stale or (loading and not job) then
            if panel.kind ~= kind then picked, scroll = nil, 0 end
            panel.kind, panel.stale = kind, nil
            read(); paintPanel()
          end
          -- Fade what doesn't belong to the expansion you picked.
          if (picked or dimmed) and b.EnumerateValidItems then
            for x, y in b:EnumerateValidItems() do
              local btn = type(x) == "table" and x or y
              if type(btn) == "table" and btn.GetBankTabID then
                local k = (plain(btn:GetBankTabID()) or 0) * 1000 + (plain(btn:GetContainerSlotID()) or 0)
                btn:SetAlpha((not picked or wanted[k]) and 1 or .22)
              end
            end
            dimmed = picked ~= nil
          end
        end)
      end)
    end
    function paintPanel()
      if not panel then return end
      local folded = GHN.db.bankFold
      panel.head:SetText((panel.kind == "Account" and "Warband bank" or "Bank") .. " by expansion")
      panel.fold.text:SetText(folded and "+" or "-")
      local list = {}
      for _, g in pairs(groups) do list[#list + 1] = g end
      table.sort(list, function(x, y) return x.key < y.key end)
      if picked and not groups[picked] then picked = nil end
      panel.note:SetText(job and "Taking things out..." or loading and "Loading items..." or picked and "Click a thing to take out just that one" or "Click one to see what's in it")
      local half = math.ceil(#list / 2)
      for i = 1, math.max(#rows, #list) do
        local g, r = list[i], rows[i]
        if g and not folded then
          if not r then
            r = CreateFrame("Button", nil, panel); r:SetSize(350, 26); rows[i] = r
            r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
            local hi = r:CreateTexture(nil, "HIGHLIGHT"); hi:SetAllPoints(); hi:SetColorTexture(1, 1, 1, .08)
            r.name = text(r, "GameFontNormal", 1, .86, .5); r.name:SetPoint("LEFT", 8, 0); r.name:SetWidth(190); r.name:SetJustifyH("LEFT")
            r.count = text(r, "GameFontHighlight", .75, .85, 1); r.count:SetPoint("RIGHT", -92, 0)
            r.out = button(r, 80, 20, "Take out"); r.out:SetPoint("RIGHT", -4, 0)
            r.out:SetScript("OnClick", function() if r.g then GHN:Safe("Bank by expansion", function() take(r.g.items, r.label) end) end end)
            r:SetScript("OnClick", function() if r.g then picked = picked ~= r.g.key and r.g.key or nil; scroll = 0; paintPanel() end end)
            r:SetScript("OnEnter", function(self)
              if not self.g then return end
              local tabs = {}
              for n in pairs(self.g.tabs) do tabs[#tabs + 1] = n end
              table.sort(tabs)
              GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.label, 1, .79, .36)
              GameTooltip:AddLine((#tabs == 1 and "On tab " or "On tabs ") .. table.concat(tabs, ", "), 1, 1, 1); GameTooltip:Show()
            end)
            r:SetScript("OnLeave", function() GameTooltip:Hide() end)
          end
          local col = i > half and 1 or 0
          r.g, r.label = g, g.key < 0 and (loading and "Still loading" or "Not marked") or expName(g.key)
          r:ClearAllPoints(); r:SetPoint("TOPLEFT", 14 + col * 360, -38 - (i - 1 - col * half) * 29)
          r.bg:SetColorTexture(unpack(picked == g.key and BLUE or DARK))
          r.name:SetText(r.label); r.count:SetText(#g.items)
          r.out.text:SetText(job and "Stop" or "Take out")
          r:Show()
        elseif r then r.g = nil; r:Hide() end
      end
      local top = folded and 38 or 38 + half * 29 + 8
      wipe(wanted)
      local g = picked and groups[picked]
      local items = g and g.items or {}
      for _, it in ipairs(items) do wanted[it.bag * 1000 + it.slot] = true end
      local lines = math.ceil(#items / COLS)
      scroll = math.max(0, math.min(scroll, lines - ROWS))
      local shown = math.min(ROWS, lines)
      for i = 1, ROWS * COLS do
        local it, c = items[scroll * COLS + i], cells[i]
        if it and not c then
          c = CreateFrame("Button", nil, panel); c:SetSize(36, 36); cells[i] = c
          c:SetPoint("TOPLEFT", 18 + (i - 1) % COLS * CELL, 0)
          c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetPoint("TOPLEFT", 2, -2); c.icon:SetPoint("BOTTOMRIGHT", -2, 2); c.icon:SetTexCoord(.07, .93, .07, .93)
          c.edge = c:CreateTexture(nil, "BACKGROUND"); c.edge:SetAllPoints()
          c.count = c:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); c.count:SetPoint("BOTTOMRIGHT", -3, 3)
          local hi = c:CreateTexture(nil, "HIGHLIGHT"); hi:SetAllPoints(); hi:SetColorTexture(1, 1, 1, .2)
          c:SetScript("OnClick", function(self) if self.it and not job then GHN:Safe("Bank by expansion", function() take({self.it}, "the bank") end) end end)
          c:SetScript("OnEnter", function(self)
            if not self.it or not self.it.link then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(self.it.link); GameTooltip:Show()
          end)
          c:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        if c then
          c.it = it
          if it then
            c:ClearAllPoints(); c:SetPoint("TOPLEFT", 18 + (i - 1) % COLS * CELL, -top - math.floor((i - 1) / COLS) * CELL)
            c.icon:SetTexture(it.icon); c.count:SetText(it.count > 1 and it.count or "")
            local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
            c.edge:SetColorTexture(q and q.r or .5, q and q.g or .5, q and q.b or .5, .9)
          end
          c:SetShown(it ~= nil)
        end
      end
      if lines > ROWS and not job then panel.note:SetText("Scroll for more. Click a thing to take out just that one") end
      panel:SetHeight(top + (shown > 0 and shown * CELL + 8 or 0))
    end

    -- Upgrades waiting in the bank: when it opens, the pieces in your bank and
    -- Warband bank that you can wear and that beat what you have on.
    local up, ups, upRows, upMarks, upSaid, upStale, upTries = nil, {}, {}, {}, false, true, 0
    local function upOn() return GHN.db and GHN:AlertOption("bankUpgrades") end
    local function findUps()
      local bags, tabOf = {}, {}
      for _, kind in ipairs({"Character", "Account"}) do
        for _, tab in ipairs(tabsOf(kind)) do bags[#bags + 1] = tab.id; tabOf[tab.id] = {kind = kind, n = tab.n} end
      end
      local list, waiting = GHN:FindBagUpgrades(bags)
      ups = {}
      local perSlot = {}
      for _, u in ipairs(list) do -- best first: one for each slot, two for rings, trinkets and one-handers
        local key = PAIRED[u.slot] and ((u.slot <= 12 and "ring") or (u.slot <= 14 and "trinket") or "hands") or u.slot
        perSlot[key] = (perSlot[key] or 0) + 1
        if perSlot[key] <= (PAIRED[u.slot] and 2 or 1) and tabOf[u.bag] and #ups < 8 then
          u.tab = tabOf[u.bag]; ups[#ups + 1] = u
        end
      end
      return waiting
    end
    local function placePanels()
      if not panel then return end
      panel:ClearAllPoints()
      if up and up:IsShown() then panel:SetPoint("TOPLEFT", up, "BOTTOMLEFT", 0, -10)
      else panel:SetPoint("TOPLEFT", BankFrame, "BOTTOMLEFT", 0, -40) end
    end
    local function paintUps()
      for i = 1, math.max(#ups, #upRows) do
        local u, r = ups[i], upRows[i]
        if u and not r then
          r = CreateFrame("Button", nil, up); r:SetSize(350, 32); upRows[i] = r
          r:SetPoint("TOPLEFT", 14 + (i - 1) % 2 * 360, -38 - math.floor((i - 1) / 2) * 35)
          local bg = r:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(unpack(DARK))
          local hi = r:CreateTexture(nil, "HIGHLIGHT"); hi:SetAllPoints(); hi:SetColorTexture(1, 1, 1, .08)
          r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(28, 28); r.icon:SetPoint("LEFT", 2, 0); r.icon:SetTexCoord(.07, .93, .07, .93)
          r.name = text(r, "GameFontNormal", 1, 1, 1); r.name:SetPoint("TOPLEFT", 36, -2); r.name:SetWidth(222); r.name:SetJustifyH("LEFT")
          r.gain = text(r, "GameFontHighlightSmall", .4, 1, .5); r.gain:SetPoint("BOTTOMLEFT", 36, 3); r.gain:SetWidth(222); r.gain:SetJustifyH("LEFT")
          r.out = button(r, 80, 22, "Take out"); r.out:SetPoint("RIGHT", -4, 0)
          r.out:SetScript("OnClick", function() if r.u and not job then GHN:Safe("Bank upgrades", function() take({{bag = r.u.bag, slot = r.u.index, id = r.id}}, "the bank") end) end end)
          r:SetScript("OnEnter", function(self) if self.u then GameTooltip:SetOwner(self, "ANCHOR_TOP"); pcall(GameTooltip.SetHyperlink, GameTooltip, self.u.link); GameTooltip:Show() end end)
          r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        if r then
          r.u = u
          if u then
            local id, _, _, _, icon = call((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, u.link)
            r.id = plain(id); r.icon:SetTexture(plain(icon)); r.name:SetText(u.link)
            r.gain:SetText(("+%d item levels, %s   |cffb8c8d8%s, tab %d|r"):format(u.gain, SLOT_NAME[u.slot] or "?", u.tab.kind == "Account" and "Warband bank" or "Bank", u.tab.n))
          end
          r:SetShown(u ~= nil)
        end
      end
      up.head:SetText(#ups == 1 and "You have an upgrade in here" or ("You have %d upgrades in here"):format(#ups))
      up:SetHeight(44 + math.ceil(#ups / 2) * 35); up:SetShown(#ups > 0)
      placePanels()
    end
    local function markUps(b) -- the same green glow and arrow as in your bags
      local want = {}
      for _, u in ipairs(upOn() and ups or {}) do want[u.bag * 1000 + u.index] = true end
      if not b.EnumerateValidItems then return end
      for x, y in b:EnumerateValidItems() do
        local btn = type(x) == "table" and x or y
        if type(btn) == "table" and btn.GetBankTabID then
          local yes = want[(plain(btn:GetBankTabID()) or 0) * 1000 + (plain(btn:GetContainerSlotID()) or 0)]
          if yes then
            local m = markFor(btn); upMarks[btn] = true
            if not m:IsShown() then m:Show(); m.anim:Play() end
          elseif upMarks[btn] then upMarks[btn] = nil; marks[btn].anim:Stop(); marks[btn]:Hide() end
        end
      end
    end
    local function buildUps()
      up = CreateFrame("Frame", nil, BankFrame)
      up:SetPoint("TOPLEFT", BankFrame, "BOTTOMLEFT", 0, -40); up:SetSize(WIDE, 80); up:EnableMouse(true)
      fill(up, NAVY, {.3, 1, .45, 1}, 2)
      up.head = text(up, "GameFontNormalLarge", .45, 1, .55); up.head:SetPoint("TOPLEFT", 14, -10)
      local note = text(up, "GameFontHighlightSmall", .7, .8, .9); note:SetPoint("TOPRIGHT", -14, -14); note:SetText("Only gear this character can wear")
      up:Hide()
      -- The list hides itself when it is empty, so something else keeps time.
      local t, watch = 0, CreateFrame("Frame", nil, BankFrame)
      watch:SetScript("OnUpdate", function(_, dt)
        t = t + (dt or 0)
        if t < .4 then return end
        t = 0
        GHN:Safe("Bank upgrades", function()
          if job and not (panel and panel:IsVisible()) then step() end
          local b = open()
          if not b then return end
          if upStale and not job then
            upStale = false
            if upOn() then upStale = findUps() else ups = {} end
            upTries = upStale and upTries + 1 or 0
            if upTries > 25 then upStale, upTries = false, 0 end -- something that never loads: show the rest
            paintUps()
            if not upStale and not upSaid and #ups > 0 then
              upSaid = true
              local line = #ups == 1 and "There's an upgrade for you in the bank" or ("There are %d upgrades for you in the bank"):format(#ups)
              if opt("alertChat") then say("|cff55ff77" .. line .. ".|r") end
              if opt("alertBanner") and RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then RaidNotice_AddMessage(RaidWarningFrame, line, ChatTypeInfo["RAID_WARNING"]) end
              if opt("alertSound") and PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST) end
            end
          end
          markUps(b)
        end)
      end)
    end

    -- The bank window itself, in the same clothes. Only paint, and the tabs
    -- down the side move out past the frame.
    local BW, pages = nil, {}
    local function press(b, dark, win, list) -- a button in our colors
      if not b or done[b] then return end
      done[b] = true
      for _, k in ipairs({"Left", "Middle", "Center", "Right", "LeftActive", "MiddleActive", "RightActive"}) do hide(b[k]) end
      local bg = fill(b, dark and DARK or BLUE, TRIM, 1, 0, dark and 0 or -1, 0, dark and 0 or 1)
      if dark then (list or pages)[b] = {bg = bg, halo = (win or BW).glow(b, 20, .8)}
      else
        b:HookScript("OnEnter", function() bg:SetColorTexture(.075, .38, .65, 1) end)
        b:HookScript("OnLeave", function() bg:SetColorTexture(unpack(BLUE)) end)
      end
    end
    local function sideTabs()
      local b = bank()
      if not BW or not b or not b.bankTabPool then return end
      local number = {}
      for _, t in ipairs(tabsOf(kindOf(b))) do number[t.id] = t.n end
      local function out(tab)
        local p, rel, rp, x, y = tab:GetPoint()
        if rel == b and p == "TOPLEFT" then tab:SetPoint(p, rel, rp, 25, y or -25) end
        if not done[tab] then
          done[tab] = true
          hide(tab.Border)
          fill(tab, DARK, TRIM, 1, -2, 2, 2, -2)
        end
      end
      for x, y in b.bankTabPool:EnumerateActive() do
        local tab = type(x) == "table" and x or y
        out(tab)
        if not tab.GHNText then
          tab.GHNText = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge"); tab.GHNText:SetTextColor(1, .82, .34)
          tab.GHNText:SetShadowColor(0, 0, 0, 1); tab.GHNText:SetShadowOffset(1, -1)
        end
        -- No picture picked for it: the number stands in for the "?".
        local n = tab.tabData and number[tab.tabData.ID]
        local plainIcon = tab.Icon and (tab.Icon:GetTexture() == 134400 or tostring(tab.Icon:GetTexture() or ""):lower():find("questionmark"))
        tab.Icon:SetAlpha(plainIcon and 0 or 1)
        tab.GHNText:SetText(n or "")
        tab.GHNText:SetFontObject(plainIcon and "GameFontNormalHuge" or "GameFontNormalSmall")
        tab.GHNText:SetTextColor(1, .82, .34)
        tab.GHNText:ClearAllPoints()
        if plainIcon then tab.GHNText:SetPoint("CENTER") else tab.GHNText:SetPoint("BOTTOMRIGHT", -1, 2) end
      end
      if b.PurchaseTab then out(b.PurchaseTab) end
    end
    local function dressBank()
      local a, b = BankFrame, bank()
      if not a or not b or not GHN.db or not GHN:AlertOption("bankLook") then return end
      if not BW then
        for _, k in ipairs({"NineSlice", "Bg", "TopTileStreaks", "PortraitContainer", "portrait", "Background"}) do hide(a[k]) end
        hide(b.NineSlice); hide(b.EdgeShadows)
        fill(a, NAVY, TRIM, 2)
        BW = window(a, {key = "bankWin", scale = 1, wide = 660, inline = true, plain = true, top = 34,
          tall = function() return a:GetHeight() + 58 + (panel and panel:IsShown() and panel:GetHeight() or 0) end,
          home = function() if UpdateUIPanelPositions then pcall(UpdateUIPanelPositions, a) end end})
        a:SetScale(tonumber(GHN.db.bankWinScale) or 1)
        local title = a.TitleContainer and a.TitleContainer.TitleText
        if title then title:SetTextColor(1, .79, .36) end
        local box = a.BankItemSearchBox
        if box then hide(box.Left); hide(box.Middle); hide(box.Right); fill(box, {.01, .02, .035, 1}, STEEL, 1, -5, 0, 0, 0) end
        if a.TabSystem then
          a.TabSystem:ClearAllPoints(); a.TabSystem:SetPoint("TOPLEFT", a, "BOTTOMLEFT", 14, -20)
          for _, tab in ipairs({a.TabSystem:GetChildren()}) do press(tab, true) end
        end
        if b.AutoDepositFrame then press(b.AutoDepositFrame.DepositButton) end
        if b.MoneyFrame then press(b.MoneyFrame.WithdrawButton); press(b.MoneyFrame.DepositButton) end
        if b.TabSettingsMenu then
          b.TabSettingsMenu:HookScript("OnShow", function(self) self:ClearAllPoints(); self:SetPoint("TOPLEFT", b, "TOPRIGHT", 66, 5) end)
        end
        if type(b.RefreshBankTabs) == "function" then hooksecurefunc(b, "RefreshBankTabs", function() GHN:Safe("Bank look", sideTabs) end) end
        local t = 0
        local watch = CreateFrame("Frame", nil, a)
        watch:SetScript("OnUpdate", function(_, dt)
          t = t + (dt or 0)
          if t < .15 then return end
          t = 0
          for tab, q in pairs(pages) do
            local on = tab.LeftActive and tab.LeftActive:IsShown()
            q.bg:SetColorTexture(unpack(on and BLUE or DARK)); q.halo:SetShown(on == true)
          end
        end)
      end
      if panel and not panel.dressed then
        panel.dressed = true
        panel:ClearAllPoints(); panel:SetPoint("TOPLEFT", a, "BOTTOMLEFT", 0, -62)
        BW.glow(panel, 30, .7)
      end
      BW.paintScene(); BW.place(); sideTabs()
    end

    -- The guild bank is a window of its own, with its own art.
    local GW, gpages, refit = nil, {}, nil
    -- The row of buttons goes in the middle under the window.
    local tabsAt
    local function middle()
      local one, last = GuildBankFrameTab1, nil
      for n = 4, 1, -1 do
        local t = _G["GuildBankFrameTab" .. n]
        if t and t:IsShown() then last = last or t end
      end
      local l, r = one and one:GetLeft(), last and last:GetRight()
      if not l or not r then return end
      local x = math.floor((GuildBankFrame:GetWidth() - (r - l)) / 2 + .5)
      if x ~= tabsAt then
        tabsAt = x
        one:ClearAllPoints(); one:SetPoint("TOPLEFT", GuildBankFrame, "BOTTOMLEFT", x, -20)
      end
    end
    local function dressGuild()
      local a = GuildBankFrame
      if not a or not GHN.db or not GHN:AlertOption("bankLook") then return end
      if not GW then
        for _, x in ipairs({a:GetRegions()}) do if x:IsObjectType("Texture") then hide(x) end end
        hide(a.NineSlice); if a.Emblem then hide(a.Emblem.Left); hide(a.Emblem.Right) end
        fill(a, NAVY, TRIM, 2)
        GW = window(a, {key = "guildBank", scale = 1.3, wide = 660, inline = true, plain = true, top = 34, crown = 110, resized = function() if refit then refit() end end,
          tall = function() return a:GetHeight() + 58 end,
          home = function() if UpdateUIPanelPositions then pcall(UpdateUIPanelPositions, a) end end})
        a:SetScale(tonumber(GHN.db.guildBankScale) or 1.3)
        local title = a.TitleText or (a.TitleContainer and a.TitleContainer.TitleText)
        if not title then title = a:CreateFontString(nil, "OVERLAY", "GameFontNormal"); title:SetPoint("TOP", 0, -5) end
        local guild = plain((call(GetGuildInfo, "player")))
        title:SetText(guild or "Guild Bank"); title:SetTextColor(1, .82, .34)
        title:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 17, "OUTLINE")
        -- Where everything around the window stands: from one of its corners, with
        -- a size and a turn. (The saved spots are from when these were picked.)
        for _, k in ipairs({"tabard", "crest", "shield", "close", "name", "count"}) do GHN.db[k .. "Spot"] = nil end
        local function stand(f, spot, corner, w, h, after)
          local function put()
            -- Someone with a scale of their own is stretched to keep up with the window.
            local k = f.own and a:GetEffectiveScale() / f.own or 1
            f:SetSize(w * spot.size * k, h * spot.size * k)
            f:ClearAllPoints(); f:SetPoint("BOTTOMLEFT", a, corner, spot.x * k, spot.y * k)
            if after then after(spot, k) end
          end
          put()
          return put
        end
        -- On the right corner, your guild's own color and emblem in a shield.
        -- Its name goes along the top, behind the window. Standing to the left of the window, your own
        -- character in the guild's tabard.
        local nameBox, nameText
        local first = GuildBankEmblemBackgroundUL
        if a.Emblem and first then
          a.Emblem:SetFrameLevel(a:GetFrameLevel() + 6)
          for _, x in ipairs({a.Emblem:GetRegions()}) do if x:IsObjectType("Texture") then hide(x) end end
          -- Room below the window for your character and the name behind it.
          if a:GetFrameLevel() < 25 then a:SetFrameLevel(25) end
          local shield = CreateFrame("Frame", nil, a.Emblem)
          shield:SetFrameLevel(a:GetFrameLevel() + 430)
          local cloth = shield:CreateTexture(nil, "BACKGROUND"); cloth:SetAllPoints(); cloth:SetTexture("Interface\\AddOns\\GearHunterNavigator\\Art\\OriginalGearHunter\\IllidariVengeance.tga"); cloth:SetTexCoord(.5, 1, 0, 1)
          local emblem = shield:CreateTexture(nil, "BORDER"); emblem:SetSize(50, 50)
          local rim = shield:CreateTexture(nil, "ARTWORK"); rim:SetAllPoints(); rim:SetTexture("Interface\\AddOns\\GearHunterNavigator\\Art\\OriginalGearHunter\\IllidariVengeance.tga"); rim:SetTexCoord(0, .5, 0, 1)
          local ew, eh = 50, 50
          local place = stand(shield, {x = 714, y = -32, size = .65, turn = -35}, "TOPLEFT", 96, 96, function(q)
            local t = math.rad(q.turn or 0)
            for _, x in ipairs({cloth, emblem, rim}) do x:SetRotation(t) end
            emblem:SetSize(ew * q.size, eh * q.size)
            emblem:ClearAllPoints(); emblem:SetPoint("CENTER", -4 * q.size * math.sin(t), 4 * q.size * math.cos(t))
          end)
          -- Your guild's own design; a guild that never made one gets your faction's.
          -- When the guild has none: which side the guild is on, then which side
          -- your character is on. They can differ now that guilds take both.
          local function noDesign()
            local info = C_GuildInfo and call(C_GuildInfo.GetGuildTabardInfo, "player")
            local side = plain((UnitFactionGroup("player")))
            if (info and info.emblemFileID) or (side ~= "Horde" and side ~= "Alliance") then return nil end
            local home = plain((call(GetGuildFactionGroup)))
            return home == 0 and "Horde" or home == 1 and "Alliance" or side, side
          end
          local function design()
            local side = noDesign()
            if side then
              emblem:SetTexture("Interface\\Timer\\" .. side .. "-Logo"); emblem:SetTexCoord(0, 1, 0, 1); emblem:SetVertexColor(1, 1, 1)
              if side == "Horde" then cloth:SetVertexColor(.62, .04, .05) else cloth:SetVertexColor(.05, .2, .66) end
              ew, eh = 76, 76
            elseif SetLargeGuildTabardTextures then
              emblem:SetSize(50, 50); pcall(SetLargeGuildTabardTextures, "player", emblem, cloth)
              ew, eh = emblem:GetSize()
            end
            place()
          end
          design()
          -- The game can be slow to say what the design is.
          shield:SetScript("OnShow", function() design(); C_Timer.After(1.5, design) end); C_Timer.After(1.5, design)
          local made, me = pcall(CreateFrame, "DressUpModel", "GearHunterTabardModel", a)
          if made and me and me.TryOn then
            -- Behind the window: it covers whatever part of him overlaps it.
            me:SetFrameLevel(a:GetFrameLevel() - 22)
            -- Only the part of him outside the window takes clicks, so the
            -- slots behind his shoulder always work.
            -- The game shrinks a character twice over when its window shrinks, so
            -- his own scale never changes; only the space he fills does.
            me.own = .949
            me:SetIgnoreParentScale(true); me:SetScale(me.own)
            refit = stand(me, {x = -337, y = -151, size = 2}, "BOTTOMLEFT", 270, 420, function(q, k)
              me:SetHitRectInsets(43 * q.size * k, math.max(43 * q.size, 270 * q.size + q.x + 4) * k, 14 * q.size * k, 78 * q.size * k)
              me.turn = math.rad(q.turn or 0); pcall(me.SetFacing, me, me.turn)
            end)
            -- A surprise every time: one of these when the bank opens, another on
            -- every click on them, never the same one twice running.
            local POSES = {{"Wave", 67}, {"Cheer", 68}, {"Flex", 82}, {"Salute", 113}, {"Point", 84}, {"Clap", 80}, {"Roar", 74},
              {"Laugh", 70}, {"Bow", 66}, {"Nod yes", 185}, {"Shake no", 186}, {"Shout", 81}, {"Talk", 60}, {"Blow a kiss", 76},
              {"Shy", 83}, {"Beg", 79}, {"Cry", 77}, {"Chicken", 78}, {"Dance", 69, true}}
            function me:Act(new)
              if new or not self.now then
                local n
                repeat n = POSES[math.random(#POSES)] until n ~= self.now
                self.now = n
              end
              self.rest, self.going = nil, 0
              pcall(self.SetAnimation, self, self.now[2])
            end
            me:EnableMouse(true)
            me:SetScript("OnMouseUp", function(self) self:Act(true) end)
            local function done(self)
              self.rest = true; pcall(self.SetAnimation, self, 0)
            end
            pcall(me.SetScript, me, "OnAnimFinished", function(self)
              if not self.rest and self.now and not self.now[3] then done(self) end
            end)
            me:SetScript("OnUpdate", function(self, dt)
              if self.rest then return end
              self.going = (self.going or 0) + (dt or 0)
              if self.going > 9 then done(self) end -- a dance goes on until it is told to stop
            end)
            function me:Pose()
              pcall(self.SetSheathed, self, true, true) -- empty hands
              pcall(self.SetPortraitZoom, self, 0) -- head to toe
              pcall(self.SetFacing, self, self.turn or 0)
              self:Act()
            end
            me:SetScript("OnModelLoaded", function(self)
              if self.dressed then self:Pose(); return end
              self.dressed = true
              -- The Guild Tabard carries your own guild's design; without one it
              -- is plain white, so they wear their city's instead. Asked for too
              -- early, the game leaves it off, so ask again.
              for _, wait in ipairs({0, .4, 1.5}) do
                C_Timer.After(wait, function() 
                  if not self:IsVisible() then return end
                  local _, side = noDesign()
                  pcall(self.TryOn, self, "item:" .. (side == "Alliance" and 45574 or side == "Horde" and 45581 or 5976))
                end)
              end
              self:Pose()
            end)
            if C_Item and C_Item.RequestLoadItemDataByID then for _, id in ipairs({5976, 45574, 45581}) do pcall(C_Item.RequestLoadItemDataByID, id) end end
            function me:Draw() self.dressed = nil; refit(); self:Act(true); pcall(self.SetUnit, self, "player") end
            me:SetScript("OnShow", me.Draw); me:Draw()
          end
          title:SetText("")
          -- The guild's name across the top in gold, light above and dark below:
          -- the same words over and over, each from a little lower down than the last.
          -- They all wear the same outline, or the letters would not line up.
          local FANCY, PLAIN = "Interface\\AddOns\\GearHunterNavigator\\Fonts\\CinzelDecorative-Bold.ttf", STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
          local words = guild or ""
          -- That lettering has no Cyrillic, Korean or Chinese in it.
          local odd = words:find("[\196-\255]") ~= nil
          local function letter(t, size, line)
            if odd or not t:SetFont(FANCY, size, line) then t:SetFont(PLAIN, size, line) end
            t:SetText(words)
          end
          local top = CreateFrame("Frame", nil, a); top:SetFrameLevel(a:GetFrameLevel() - 20) -- behind the window
          local under = top:CreateFontString(nil, "ARTWORK"); under:SetPoint("CENTER")
          under:SetTextColor(.62, .34, .05); under:SetShadowColor(0, 0, 0, 1); under:SetShadowOffset(2, -2)
          local base = 44
          repeat letter(under, base, "THICKOUTLINE"); base = base - 1 until base < 16 or under:GetStringWidth() <= a:GetWidth() - 205 -- room for the count after it
          base = base + 1
          local wide, high, STRIPS, strips = math.ceil(under:GetStringWidth()) + 12, base + 10, 14, {}
          for n = 1, STRIPS do
            local f = CreateFrame("Frame", nil, top); f:SetClipsChildren(true); f:SetFrameLevel(top:GetFrameLevel() + n)
            local t = f:CreateFontString(nil, "OVERLAY"); t:SetPoint("CENTER", top, "CENTER")
            local k = (n - 1) / (STRIPS - 1) -- cream, then gold, then bronze
            local c1, c2, u = {1, .95, .72}, {1, .76, .22}, k * 2
            if k > .5 then c1, c2, u = c2, {.70, .39, .06}, k * 2 - 1 end
            t:SetTextColor(c1[1] + (c2[1] - c1[1]) * u, c1[2] + (c2[2] - c1[2]) * u, c1[3] + (c2[3] - c1[3]) * u)
            strips[n] = {f = f, t = t}
          end
          -- A shine that sweeps across the letters now and then: the words once
          -- more in near white, seen only through a narrow soft-edged slit.
          local shine, SOFT = {}, {.15, .4, .7, .95, .7, .4, .15}
          for n, alpha in ipairs(SOFT) do
            local f = CreateFrame("Frame", nil, top); f:SetClipsChildren(true); f:SetFrameLevel(top:GetFrameLevel() + STRIPS + 1); f:Hide()
            local t = f:CreateFontString(nil, "OVERLAY"); t:SetPoint("CENTER", top, "CENTER"); t:SetTextColor(1, 1, .92, alpha)
            shine[n] = {f = f, t = t}
          end
          local SWEEP, PAUSE, clock = 1.6, 6, 4
          top:SetScript("OnUpdate", function(self, dt)
            clock = clock + (dt or 0)
            if clock > PAUSE + SWEEP then clock = 0 end
            local k = (clock - PAUSE) / SWEEP
            local w = self:GetWidth()
            local slit = math.max(3, w * .012)
            for n, x in ipairs(shine) do
              local at = k * (w + slit * #shine) - slit * n
              local on = k > 0 and at > -slit and at < w
              x.f:SetShown(on)
              if on then
                x.f:ClearAllPoints()
                x.f:SetPoint("TOPLEFT", self, "TOPLEFT", at, 0); x.f:SetPoint("BOTTOMRIGHT", self, "BOTTOMLEFT", at + slit, 0)
              end
            end
          end)
          nameBox, nameText = top, under
          top:SetSize(wide, high)
          do
            local size = base
            letter(under, size, "THICKOUTLINE")
            for _, x in ipairs(shine) do letter(x.t, size, "THICKOUTLINE") end
            -- The letters fill about the middle three quarters of their line.
            local tall, all = size * .78 / STRIPS, high
            for n, x in ipairs(strips) do
              letter(x.t, size, "THICKOUTLINE")
              x.f:ClearAllPoints()
              local y = (STRIPS / 2 - n + .5) * tall
              x.f:SetPoint("TOPLEFT", top, "LEFT", 0, n == 1 and all or y + tall / 2)
              x.f:SetPoint("BOTTOMRIGHT", top, "RIGHT", 0, -all)
            end
          end
        end
        -- Under the name: how many are in the guild and how many are on. Hover
        -- to see who, click for the game's own guild window.
        local line = CreateFrame("Button", nil, a); line:SetFrameLevel(a:GetFrameLevel() + 450)
        local count = line:CreateFontString(nil, "OVERLAY"); count:SetPoint("CENTER")
        line:SetHeight(16)
        count:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
        -- The name and the count sit side by side, centered together.
        local function together()
          local name, under = nameBox, nameText
          if not name then line:SetPoint("BOTTOM", a, "TOP", 0, 17); line:SetWidth(200); return end
          local w, c = under:GetStringWidth(), math.max(1, count:GetStringWidth())
          local x = (a:GetWidth() - w - 5 - c) / 2
          name:ClearAllPoints(); name:SetPoint("BOTTOMLEFT", a, "TOPLEFT", x - (name:GetWidth() - w) / 2, -2)
          line:SetWidth(c + 8)
          line:ClearAllPoints(); line:SetPoint("BOTTOMLEFT", a, "TOPLEFT", x + w + 1, 17)
        end
        count:SetTextColor(.95, .9, .78)
        local function number(n) n = plain(n); return type(n) == "number" and n or nil end
        local function tally()
          local ok, all, on = pcall(GetNumGuildMembers)
          all, on = ok and number(all), ok and number(on)
          count:SetText(all and all > 0 and ("%d %s, |cff5dff6a%d online|r"):format(all, all == 1 and "member" or "members", on or 0) or "")
          together()
        end
        local function ask() if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end; tally() end
        line:RegisterEvent("GUILD_ROSTER_UPDATE")
        line:SetScript("OnEvent", function(self) if self:IsVisible() then tally() end end)
        line:SetScript("OnShow", ask); ask()
        line:SetScript("OnEnter", function(self)
          GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("Online now", 1, .82, .34)
          local ok, all = pcall(GetNumGuildMembers)
          local shown, more = 0, 0
          for n = 1, ok and number(all) or 0 do
            local good, who, _, _, level, _, zone, _, _, on, _, class = pcall(GetGuildRosterInfo, n)
            who = good and plain(who)
            if who and plain(on) then
              if shown < 25 then
                shown = shown + 1
                class = plain(class)
                local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or {r = 1, g = 1, b = 1}
                GameTooltip:AddDoubleLine(("%s  %s"):format(tostring(who):match("^[^-]+") or who, tostring(plain(level) or "")), plain(zone) or "", c.r, c.g, c.b, .75, .75, .75)
              else more = more + 1 end
            end
          end
          if more > 0 then GameTooltip:AddLine("and " .. more .. " more", .75, .75, .75) end
          GameTooltip:AddLine("Click to open your guild window", .5, .8, 1); GameTooltip:Show()
        end)
        line:SetScript("OnLeave", function() GameTooltip:Hide() end)
        line:SetScript("OnClick", function() if ToggleGuildFrame and not InCombatLockdown() then ToggleGuildFrame() end end)
        -- Far left, the crest from gearhunter.net (kept under an old art name:
        -- the game only finds new files after a full restart).
        local crest = CreateFrame("Frame", nil, a)
        crest:SetFrameLevel(a:GetFrameLevel() + 430)
        -- The picture has a wide clear edge, so its corners aren't cut off when turned.
        local c = crest:CreateTexture(nil, "ARTWORK"); c:SetPoint("CENTER"); c:SetTexture(ART .. "MidnightEdgeAura.tga")
        stand(crest, {x = -30, y = -30, size = .75, turn = 35}, "TOPLEFT", 84, 84, function(q)
          c:SetSize(84 * 256 / 180 * q.size, 84 * 256 / 180 * q.size); c:SetRotation(math.rad(q.turn or 0))
        end)
        local X = a.CloseButton
        if X then
          local w, h = X:GetSize()
          X:SetFrameLevel(a:GetFrameLevel() + 440)
          stand(X, {x = 780, y = -11, size = 1}, "TOPLEFT", w, h)
        end
        a:SetClampRectInsets(-210, 0, 124, 0)
        for n = 1, 7 do
          local col = a["Column" .. n]
          if col then
            hide(col.Background)
            for i = 1, 14 do
              local b = col["Button" .. i]
              if b then
                local t = b:CreateTexture(nil, "BACKGROUND", nil, -8); t:SetAllPoints()
                if t.SetAtlas then t:SetAtlas("bags-item-slot64") end
              end
            end
          end
        end
        -- Words need something dark behind them.
        for _, q in ipairs({{a.Log, a.Log and a.Log.MessageFrame}, {a.Info, a.Info and a.Info.ScrollFrame}}) do
          if q[1] and q[2] then
            local t = q[1]:CreateTexture(nil, "BACKGROUND", nil, -8)
            t:SetPoint("TOPLEFT", q[2], "TOPLEFT", -8, 8); t:SetPoint("BOTTOMRIGHT", q[2], "BOTTOMRIGHT", 8, -8); t:SetColorTexture(.012, .026, .045, .78)
          end
        end
        local box = GuildItemSearchBox
        if box then hide(box.Left); hide(box.Middle); hide(box.Right); fill(box, {.01, .02, .035, 1}, STEEL, 1, -5, 0, 0, 0) end
        for n = 1, 4 do press(_G["GuildBankFrameTab" .. n], true, GW, gpages) end
        press(a.DepositButton, nil, GW); press(a.WithdrawButton, nil, GW)
        press(a.BuyInfo and a.BuyInfo.PurchaseButton, nil, GW); press(GuildBankInfoSaveButton, nil, GW)
        for n = 1, 8 do
          local tab = _G["GuildBankTab" .. n]
          if tab then
            for _, x in ipairs({tab:GetRegions()}) do if x:IsObjectType("Texture") then hide(x) end end
            local b = tab.Button
            if b then
              hide(b.NormalTexture)
              fill(b, DARK, TRIM, 1, -2, 2, 2, -2)
              local t = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); t:SetPoint("BOTTOMRIGHT", -2, 2); t:SetText(n); t:SetTextColor(1, .82, .34)
            end
          end
        end
        if GuildBankPopupFrame then
          GuildBankPopupFrame:HookScript("OnShow", function(self) self:ClearAllPoints(); self:SetPoint("TOPLEFT", a, "TOPRIGHT", 68, 5) end)
        end
        local t, watch = 0, CreateFrame("Frame", nil, a)
        watch:SetScript("OnUpdate", function(_, dt)
          t = t + (dt or 0)
          if t < .15 then return end
          t = 0
          for tab, q in pairs(gpages) do
            local on = tab.LeftActive and tab.LeftActive:IsShown()
            q.bg:SetColorTexture(unpack(on and BLUE or DARK)); q.halo:SetShown(on == true)
            if tab.Text then tab.Text:SetWidth(tab:GetWidth() - 4) end -- the whole word at any size
          end
          middle()
        end)
        a:HookScript("OnShow", function() C_Timer.After(0, function() GHN:Safe("Guild bank look", dressGuild) end) end)
      end
      if GuildBankFrameTab1 then tabsAt = nil; middle() end
      if GuildBankTab1 then GuildBankTab1:ClearAllPoints(); GuildBankTab1:SetPoint("TOPLEFT", a, "TOPRIGHT", 22, -17) end
      GW.paintScene(); GW.place()
    end
    local gev = CreateFrame("Frame")
    pcall(gev.RegisterEvent, gev, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW"); pcall(gev.RegisterEvent, gev, "ADDON_LOADED")
    gev:SetScript("OnEvent", function(_, e, x)
      if e == "ADDON_LOADED" and x ~= "Blizzard_GuildBankUI" then return end
      if GW or (e ~= "ADDON_LOADED" and not (GuildBankFrame and GuildBankFrame:IsShown())) then return end
      C_Timer.After(0, function() if not GW then GHN:Safe("Guild bank look", dressGuild) end end)
    end)

    -- The mailbox: the inbox, the page you write on and the letter you open.
    -- Letters stay on paper, so they read the way they always did.
    local PW, ppages = nil, {}
    local function strip(f, ...) -- hide a frame's own textures
      local keep = {...}
      for _, x in ipairs({f:GetRegions()}) do
        local skip = not x:IsObjectType("Texture")
        for _, k in ipairs(keep) do if x == k then skip = true end end
        if not skip then hide(x) end
      end
    end
    -- Your side's mailbox stands on top of the window, its foot behind it. It
    -- sways, and while you have mail, letters hop out of it. Click it for a
    -- spin and a whole burst.
    local postbox
    local BOXES = {Alliance = {model = 944905, x = -264, y = 365}, Horde = {model = 944934, x = -270, y = 350}} -- the garrison ones
    local function buildPostbox(a)
      local ok, m = pcall(CreateFrame, "PlayerModel", "GearHunterPostbox", a)
      if not ok or not m then return end
      GHN.db.postSpot, GHN.db.postbox = nil, nil -- from when these were picked
      local spot = BOXES[plain((UnitFactionGroup("player"))) or ""] or BOXES.Alliance
      m.own = .75 -- like the guild bank's character: the space it fills changes, its scale doesn't
      m:SetIgnoreParentScale(true); m:SetScale(m.own)
      -- At the very back: the window covers whatever overlaps it.
      if a:GetFrameLevel() < 12 then a:SetFrameLevel(12) end
      m:SetFrameLevel(a:GetFrameLevel() - 10)
      function m:Fit()
        local k = a:GetEffectiveScale() / self.own
        self:SetSize(200 * k, 280 * k) -- a wider space draws it bigger and cuts off the top
        self:ClearAllPoints(); self:SetPoint("BOTTOMLEFT", a, "BOTTOMRIGHT", spot.x * k, spot.y * k)
        self:SetHitRectInsets(25 * k, 25 * k, 0, 0)
      end
      function m:Load()
        pcall(self.SetModel, self, spot.model); pcall(self.SetPosition, self, 0, 0, 0)
        pcall(self.SetModelScale, self, .86) -- so nothing touches the edge
      end
      local letters, now, nextOne, spin = {}, 0, 1, 0
      for n = 1, 6 do
        local f = CreateFrame("Frame", nil, m); f:SetFrameLevel(m:GetFrameLevel() + 3); f:SetSize(40, 40); f:Hide()
        local t = f:CreateTexture(nil, "OVERLAY"); t:SetAllPoints(); t:SetTexture("Interface\\AddOns\\GearHunterNavigator\\Art\\OriginalGearHunter\\WarriorHall.tga")
        letters[n] = {f = f, t = t}
      end
      local function hop()
        for _, l in ipairs(letters) do
          if not l.age then
            l.age, l.way, l.high, l.twist = 0, (math.random() - .5) * 1.1, .30 + math.random() * .14, (math.random() - .5) * 2.4
            l.f:Show(); return
          end
        end
      end
      m:SetScript("OnUpdate", function(self, dt)
        dt = math.min(dt or 0, .1); now = now + dt
        spin = math.max(0, spin - dt)
        pcall(self.SetFacing, self, .32 * math.sin(now * .9) + (spin / 1.2) ^ 2 * math.pi * 2)
        nextOne = nextOne - dt
        if nextOne <= 0 then
          nextOne = 1.3 + math.random() * 1.6
          local have = plain((call(GetInboxNumItems)))
          if have and have > 0 then hop() end
        end
        local h = self:GetHeight()
        local w = h * 200 / 280
        for _, l in ipairs(letters) do
          if l.age then
            l.age = l.age + dt / 1.9
            local k = l.age
            if k >= 1 then l.age = nil; l.f:Hide()
            else
              local size = w * (.12 + .14 * math.min(1, k * 2.5))
              l.f:SetSize(size, size)
              l.f:ClearAllPoints()
              l.f:SetPoint("CENTER", self, "CENTER", l.way * k * w * .55, h * (.12 + l.high * (1 - (1 - 1.55 * k) ^ 2)))
              l.t:SetRotation(l.twist * (k - .15)); l.f:SetAlpha(math.min(1, k * 7, (1 - k) * 3))
            end
          end
        end
      end)
      m:EnableMouse(true)
      m:SetScript("OnMouseUp", function()
        spin = 1.2
        for n = 1, 5 do C_Timer.After(n * .12, hop) end
      end)
      m:SetScript("OnShow", function(self) self:Fit(); self:Load() end)
      a:SetClampRectInsets(0, 0, 200, 0) -- room for it at the top of the screen
      m:Fit(); m:Load()
      return m
    end
    local function dressMail()
      local a, letter = MailFrame, OpenMailFrame
      if not a or not GHN.db or not GHN:AlertOption("mailLook") then return end
      if not PW then
        for _, f in ipairs({a, letter or false}) do
          if f then
            strip(f)
            for _, k in ipairs({"NineSlice", "Bg", "TopTileStreaks", "PortraitContainer", "portrait", "Inset"}) do hide(f[k]) end
            fill(f, NAVY, TRIM, 2)
            local title = f.TitleContainer and f.TitleContainer.TitleText
            if title then title:SetTextColor(1, .79, .36) end
          end
        end
        PW = window(a, {key = "mail", scale = 1.15, wide = 290, inline = true, plain = true, small = true, top = 34,
          tall = function() return a:GetHeight() + 58 end, resized = function() if letter then letter:SetScale(a:GetScale()) end if postbox then postbox:Fit() end end,
          home = function() if UpdateUIPanelPositions then pcall(UpdateUIPanelPositions, a) end end})
        a:SetScale(tonumber(GHN.db.mailScale) or 1.15)
        hide(InboxFrameBg)
        if SendMailFrame then strip(SendMailFrame, SendMailErrorCoin) end
        hide(SendMailMoneyInset)
        if SendMailMoneyButton and SendMailMoneyText then -- something dark behind the money line
          local t = SendMailMoneyButton:CreateTexture(nil, "BACKGROUND", nil, -8)
          t:SetPoint("TOPLEFT", SendMailMoneyText, "TOPLEFT", -8, 5); t:SetSize(322, 42); t:SetColorTexture(.012, .026, .045, .84)
        end
        for n = 1, 7 do
          local row = _G["MailItem" .. n]
          if row then
            strip(row)
            fill(row, PANEL, STEEL, 1, 0, -1, 4, 1)
            hide(_G["MailItem" .. n .. "ButtonSlot"])
          end
        end
        for _, k in ipairs({"SendMailNameEditBox", "SendMailSubjectEditBox"}) do
          local box = _G[k]
          if box then
            for _, side in ipairs({"Left", "Middle", "Right"}) do hide(_G[k .. side]) end
            fill(box, {.01, .02, .035, 1}, STEEL, 1, -8, -1, 6, 1)
          end
        end
        press(OpenAllMail, nil, PW); press(SendMailCancelButton, nil, PW); press(SendMailMailButton, nil, PW)
        press(MailFrameTab1, true, PW, ppages); press(MailFrameTab2, true, PW, ppages)
        if letter then
          local rim = CreateFrame("Frame", nil, letter)
          rim:SetPoint("TOPLEFT", -13, 13); rim:SetPoint("BOTTOMRIGHT", 13, -8); rim:SetFrameLevel(letter:GetFrameLevel() + 400); rim:EnableMouse(false)
          ornate(rim); PW.glow(letter, 60, .9)
          for _, b in ipairs({OpenMailReportSpamButton or false, OpenMailCancelButton or false, OpenMailDeleteButton or false, OpenMailReplyButton or false}) do press(b, nil, PW) end
          letter:HookScript("OnShow", function() letter:SetScale(a:GetScale()) end)
          letter:SetScale(a:GetScale())
        end
        local t, watch = 0, CreateFrame("Frame", nil, a)
        watch:SetScript("OnUpdate", function(_, dt)
          t = t + (dt or 0)
          if t < .15 then return end
          t = 0
          for tab, q in pairs(ppages) do
            local on = tab.LeftActive and tab.LeftActive:IsShown()
            q.bg:SetColorTexture(unpack(on and BLUE or DARK)); q.halo:SetShown(on == true)
            if tab.Text then tab.Text:SetWidth(tab:GetWidth() - 4) end -- the whole word at any size
          end
        end)
      end
      if MailFrameTab1 then MailFrameTab1:ClearAllPoints(); MailFrameTab1:SetPoint("TOPLEFT", a, "BOTTOMLEFT", 10, -16) end
      if MailFrameTab2 then MailFrameTab2:ClearAllPoints(); MailFrameTab2:SetPoint("LEFT", MailFrameTab1, "RIGHT", 8, 0) end
      PW.paintScene(); PW.place()
      if not postbox then GHN:Safe("Mailbox", function() postbox = buildPostbox(a) end) end
    end
    local pev = CreateFrame("Frame")
    pcall(pev.RegisterEvent, pev, "MAIL_SHOW")
    pev:SetScript("OnEvent", function() C_Timer.After(0, function() GHN:Safe("Mailbox look", dressMail) end) end)

    local bev = CreateFrame("Frame")
    for _, e in ipairs({"BANKFRAME_OPENED", "BANKFRAME_CLOSED", "BAG_UPDATE_DELAYED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "PLAYERBANKSLOTS_CHANGED",
      "PLAYER_EQUIPMENT_CHANGED", "PLAYER_SPECIALIZATION_CHANGED"}) do pcall(bev.RegisterEvent, bev, e) end
    bev:SetScript("OnEvent", function(_, e)
      upStale = true
      if e == "BANKFRAME_CLOSED" then
        if job then finish("The bank closed.") end
        picked, upSaid = nil, false
        return
      end
      if e == "BANKFRAME_OPENED" then
        C_Timer.After(0, function()
          GHN:Safe("Bank by expansion", function()
            if not on() then if panel then panel:Hide() end return end
            if not panel and BankFrame then build(BankFrame) end
            if panel then panel:Show(); panel.stale = true end
          end)
          GHN:Safe("Bank look", dressBank)
          GHN:Safe("Bank upgrades", function() if not up and BankFrame and upOn() then buildUps() end placePanels() end)
        end)
      elseif panel then panel.stale = true end
    end)
  end

  -- ============================================================== minimap ==
  -- Square, in the ornate frame, any size, anywhere. The little buttons
  -- around it move into one drawer. It's the game's own minimap underneath.
  do
    local map, cluster = Minimap, MinimapCluster
    local built, drawer, tab, grip, busy, moving
    local boxes, order = {}, {}
    local function on() return GHN.db and GHN:AlertOption("miniLook") end
    local function editing() return EditModeManagerFrame and EditModeManagerFrame:IsShown() end
    local function mouse() local x, y = GetCursorPosition(); local k = UIParent:GetEffectiveScale(); return x / k, y / k end
    -- The corner nearest the edge of the screen: it stays put when you resize.
    local function corner()
      local x, y = map:GetCenter()
      if not x then return "TOPRIGHT" end
      local k = map:GetEffectiveScale() / UIParent:GetEffectiveScale()
      return (y * k > UIParent:GetHeight() / 2 and "TOP" or "BOTTOM") .. (x * k > UIParent:GetWidth() / 2 and "RIGHT" or "LEFT")
    end
    local function where(p) -- how far that corner is from the screen's own
      local k = cluster:GetScale()
      local x = p:find("RIGHT") and cluster:GetRight() * k - UIParent:GetWidth() or p:find("LEFT") and cluster:GetLeft() * k
      local y = p:find("TOP") and cluster:GetTop() * k - UIParent:GetHeight() or p:find("BOTTOM") and cluster:GetBottom() * k
      return x, y
    end
    local function place()
      local d = GHN.db and GHN.db.mini
      if busy or not built or type(d) ~= "table" or not d.p or editing() then return end
      busy = true
      local k = tonumber(d.s) or 1
      cluster:SetScale(k); cluster:ClearAllPoints(); cluster:SetPoint(d.p, UIParent, d.p, d.x / k, d.y / k)
      busy = false
    end
    local function keep(p, x, y, k) GHN.db.mini = {p = p, x = x, y = y, s = k or cluster:GetScale()}; place() end

    local function arrangeGrip()
      local p = corner()
      local top, left = p:find("BOTTOM") ~= nil, p:find("RIGHT") ~= nil -- opposite the corner that stays
      grip:ClearAllPoints(); grip:SetPoint((top and "TOP" or "BOTTOM") .. (left and "LEFT" or "RIGHT"), map, (top and "TOP" or "BOTTOM") .. (left and "LEFT" or "RIGHT"), left and 1 or -1, top and -1 or 1)
      for _, t in ipairs({grip:GetNormalTexture(), grip:GetHighlightTexture(), grip:GetPushedTexture()}) do
        t:SetTexCoord(left and 1 or 0, left and 0 or 1, top and 1 or 0, top and 0 or 1)
      end
      tab:ClearAllPoints(); drawer:ClearAllPoints()
      if left then
        tab:SetPoint("RIGHT", map, "LEFT", -12, 0); drawer:SetPoint("RIGHT", tab, "LEFT", -4, 0)
      else
        tab:SetPoint("LEFT", map, "RIGHT", 12, 0); drawer:SetPoint("LEFT", tab, "RIGHT", 4, 0)
      end
      tab.text:SetText((left == not drawer:IsShown()) and "<" or ">")
    end

    -- The drawer.
    local laying
    local function layout()
      if laying or not drawer then return end
      laying = true
      local n = 0
      for _, b in ipairs(order) do
        if b:GetParent() ~= drawer then b:SetParent(drawer) end
        if b:IsShown() then
          local size = math.max(b:GetWidth() or 0, b:GetHeight() or 0, 8)
          local k = 30 / size
          b:SetScale(k); b:ClearAllPoints()
          b:SetPoint("CENTER", drawer, "TOPLEFT", (24 + n % 4 * 38) / k, -(24 + math.floor(n / 4) * 38) / k)
          n = n + 1
        end
      end
      drawer:SetSize(10 + math.max(1, math.min(4, n)) * 38, 10 + math.max(1, math.ceil(n / 4)) * 38)
      tab:SetShown(n > 0)
      if n == 0 then drawer:Hide() end
      laying = false
    end
    local function collect()
      if not drawer then return end
      local function add(b)
        if not b or boxes[b] or b == tab or b == grip or (b.IsForbidden and b:IsForbidden()) then return end
        boxes[b] = true; order[#order + 1] = b
        b:SetParent(drawer)
        if b.SetFrameStrata then b:SetFrameStrata("MEDIUM") end
        hooksecurefunc(b, "SetPoint", function() if not laying then C_Timer.After(0, layout) end end)
        b:HookScript("OnShow", function() if not laying then C_Timer.After(0, layout) end end)
      end
      if GHN.minimapButton then
        GHN.minimapButton:SetScript("OnDragStart", nil); GHN.minimapButton:SetScript("OnDragStop", nil)
        GHN.inDrawer = true
        add(GHN.minimapButton)
      end
      add(cluster.Tracking); add(ExpansionLandingPageMinimapButton); add(AddonCompartmentFrame)
      for _, parent in ipairs({map, MinimapBackdrop or false}) do
        if parent then
          for _, b in ipairs({parent:GetChildren()}) do
            local w = b:GetWidth() or 0
            if b:IsObjectType("Button") and b:GetName() and b ~= map.ZoomIn and b ~= map.ZoomOut and w > 17 and w < 64 then add(b) end
          end
        end
      end
      layout()
    end
    -- These hung on buttons that are in the drawer now.
    local function loose()
      if not built then return end
      local I = cluster.IndicatorFrame
      if I then I:ClearAllPoints(); I:SetPoint("BOTTOMLEFT", map, "BOTTOMLEFT", 4, 4) end
      local c = cluster.MinimapContainer and cluster.MinimapContainer.PlayerCoords
      if c then c:ClearAllPoints(); c:SetPoint("BOTTOM", map, "BOTTOM", 0, 5) end
      layout()
    end
    -- Indoors the game leaves the room out unless you're zoomed in, so a
    -- square of nothing is what you'd get. Zoom in when you walk inside.
    local function indoors()
      if built and IsIndoors and IsIndoors() and (map:GetZoom() or 0) < 4 then map:SetZoom(math.min(4, (map:GetZoomLevels() or 6) - 1)) end
    end
    -- The black around a room: your scene, added as light, so it only shows
    -- where the map is dark.
    local room
    local function backdrop()
      if not built then return end
      if not room then
        room = CreateFrame("Frame", nil, map)
        room:SetAllPoints(); room:SetFrameLevel(map:GetFrameLevel() + 1); room:EnableMouse(false)
        room.t = room:CreateTexture(nil, "BACKGROUND"); room.t:SetAllPoints(); room.t:SetBlendMode("ADD")
        room.t:SetTexCoord(.22, .78, 0, 1); room.t:SetVertexColor(.34, .34, .38)
      end
      local GH = GHN.GearEngine
      local ok, image = pcall(function() return GH and GH.GetCharacterScene and (GH:GetCharacterScene()) end)
      if ok and image then room.t:SetTexture(image) end
      room:SetShown((ok and image and IsIndoors and IsIndoors()) == true)
    end
    local function square()
      map:SetMaskTexture("Interface\\Buttons\\WHITE8X8")
      for _, k in ipairs({"SetArchBlobRingScalar", "SetQuestBlobRingScalar", "SetTaskBlobRingScalar"}) do if map[k] then pcall(map[k], map, 0) end end
      hide(MinimapCompassTexture); hide(MinimapCompassTextureUnderlay)
      local H = HybridMinimap
      if H and H.CircleMask and H.MapCanvas and not H.GHNSquare then
        H.GHNSquare = true
        H.MapCanvas:SetUseMaskTexture(false); H.CircleMask:SetTexture("Interface\\Buttons\\WHITE8X8"); H.MapCanvas:SetUseMaskTexture(true)
      end
    end

    local function build()
      if built or not map or not cluster or not on() then return end
      built = true
      square()
      function GetMinimapShape() return "SQUARE" end -- other addons ask

      local rim = CreateFrame("Frame", nil, map)
      rim:SetPoint("TOPLEFT", -13, 13); rim:SetPoint("BOTTOMRIGHT", 13, -8); rim:SetFrameLevel(map:GetFrameLevel() + 6)
      ornate(rim)

      local g = CreateFrame("Frame", nil, map)
      g:SetScale(.3); g:SetFrameLevel(math.max(0, map:GetFrameLevel() - 1)); g:EnableMouse(false)
      g:SetPoint("TOPLEFT", rim, "TOPLEFT", -100, 100); g:SetPoint("BOTTOMRIGHT", rim, "BOTTOMRIGHT", 100, -100)
      local t = g:CreateTexture(nil, "BACKGROUND", nil, -8)
      t:SetAllPoints(); t:SetTexture(ART .. "MidnightOuterAura.tga"); t:SetBlendMode("ADD")
      if t.SetTextureSliceMargins then t:SetTextureSliceMargins(110, 110, 110, 110) end
      local r1, g1, b1 = classColor(); t:SetVertexColor(r1, g1, b1, .8)

      -- Drag the frame, any side, to move it.
      local function handle(p1, p2, w, h, ox, oy)
        local d = CreateFrame("Frame", nil, rim)
        d:SetPoint(p1, ox, oy); d:SetPoint(p2, ox, oy)
        if w then d:SetWidth(w) else d:SetHeight(h) end
        d:SetFrameLevel(rim:GetFrameLevel() + 2); d:EnableMouse(true); d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", function(self)
          if editing() then return end
          local p = corner(); local x0, y0 = where(p); local mx, my = mouse()
          moving = true
          self:SetScript("OnUpdate", function() local x, y = mouse(); keep(p, x0 + x - mx, y0 + y - my) end)
        end)
        local function drop(self)
          self:SetScript("OnUpdate", nil)
          if not moving then return end
          moving = false
          local p = corner(); local x, y = where(p)
          keep(p, x, y); arrangeGrip()
        end
        d:SetScript("OnDragStop", drop); d:SetScript("OnHide", drop)
        d:SetScript("OnMouseUp", function(_, b)
          if b ~= "RightButton" or moving then return end
          GHN.db.mini = nil
          cluster:SetScale(1)
          if type(cluster.ApplySystemAnchor) == "function" then pcall(cluster.ApplySystemAnchor, cluster) end
          arrangeGrip()
        end)
        d:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("Drag the frame to move the minimap"); GameTooltip:AddLine("Right-click to put it back", 1, 1, 1); GameTooltip:Show() end)
        d:SetScript("OnLeave", function() GameTooltip:Hide() end)
      end
      handle("TOPLEFT", "TOPRIGHT", nil, 16, 0, 2); handle("BOTTOMLEFT", "BOTTOMRIGHT", nil, 10, 0, -2)
      handle("TOPLEFT", "BOTTOMLEFT", 14, nil, -1, 0); handle("TOPRIGHT", "BOTTOMRIGHT", 14, nil, 1, 0)

      grip = CreateFrame("Button", nil, rim)
      grip:SetSize(22, 22); grip:SetFrameLevel(rim:GetFrameLevel() + 6); grip:RegisterForClicks("RightButtonUp")
      grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
      grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
      grip:SetScript("OnMouseDown", function(self, b)
        if b ~= "LeftButton" or editing() then return end
        local p = corner(); local x0, y0 = where(p); local k0 = cluster:GetScale()
        local fx = p:find("RIGHT") and UIParent:GetWidth() + x0 or x0
        local fy = p:find("TOP") and UIParent:GetHeight() + y0 or y0
        local mx, my = mouse()
        local far = math.max(40, math.sqrt((mx - fx) ^ 2 + (my - fy) ^ 2))
        local most = math.min(3, UIParent:GetHeight() * .85 / cluster:GetHeight())
        self:SetScript("OnUpdate", function()
          local x, y = mouse()
          keep(p, x0, y0, math.max(.6, math.min(most, k0 * math.sqrt((x - fx) ^ 2 + (y - fy) ^ 2) / far)))
        end)
      end)
      grip:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
      grip:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
      grip:SetScript("OnClick", function(_, b) if b == "RightButton" then local p = corner(); local x, y = where(p); keep(p, x, y, 1) end end)
      grip:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("Drag to make it bigger or smaller"); GameTooltip:AddLine("Right-click for the usual size", 1, 1, 1); GameTooltip:Show() end)
      grip:SetScript("OnLeave", function() GameTooltip:Hide() end)

      tab = CreateFrame("Button", nil, map)
      tab:SetSize(16, 52); tab:SetFrameLevel(map:GetFrameLevel() + 12)
      fill(tab, BLUE, TRIM, 1)
      local hi = tab:CreateTexture(nil, "HIGHLIGHT"); hi:SetAllPoints(); hi:SetColorTexture(1, 1, 1, .15)
      tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal"); tab.text:SetPoint("CENTER")
      drawer = CreateFrame("Frame", nil, map)
      drawer:SetFrameStrata("MEDIUM"); drawer:EnableMouse(true); drawer:SetSize(48, 48); drawer:Hide()
      fill(drawer, NAVY, TRIM, 1)
      tab:SetScript("OnClick", function() drawer:SetShown(not drawer:IsShown()); GHN:Safe("Minimap", collect); arrangeGrip() end)
      tab:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("Minimap buttons"); GameTooltip:AddLine("Click to open or close the drawer", 1, 1, 1); GameTooltip:Show() end)
      tab:SetScript("OnLeave", function() GameTooltip:Hide() end)

      hooksecurefunc(cluster, "SetPoint", place)
      if type(cluster.SetHeaderUnderneath) == "function" then hooksecurefunc(cluster, "SetHeaderUnderneath", function() GHN:Safe("Minimap", loose) end) end
      place(); collect(); loose(); arrangeGrip()
      local t2 = 0
      rim:SetScript("OnUpdate", function(_, dt) t2 = t2 + (dt or 0); if t2 > 4 then t2 = 0; GHN:Safe("Minimap", collect); GHN:Safe("Minimap", backdrop) end end)
    end
    local mev = CreateFrame("Frame")
    pcall(mev.RegisterEvent, mev, "PLAYER_ENTERING_WORLD"); pcall(mev.RegisterEvent, mev, "ADDON_LOADED"); pcall(mev.RegisterEvent, mev, "ZONE_CHANGED_INDOORS"); pcall(mev.RegisterEvent, mev, "ZONE_CHANGED")
    mev:SetScript("OnEvent", function(_, e, name)
      if e == "ADDON_LOADED" then
        if name == "Blizzard_HybridMinimap" and built then GHN:Safe("Minimap", square) end
        return
      end
      if e == "ZONE_CHANGED_INDOORS" or e == "ZONE_CHANGED" then C_Timer.After(.3, function() GHN:Safe("Minimap", indoors); GHN:Safe("Minimap", backdrop) end) return end
      C_Timer.After(1, function() GHN:Safe("Minimap", function() build(); if built then square(); place(); loose(); arrangeGrip(); indoors(); backdrop() end end) end)
    end)
  end
end
