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
  local level = who and who.level or (not who and UnitLevel and UnitLevel("player")) or 0
  if minLevel and minLevel > level then return nil end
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
      if plain(info.hasNoValue) then return nil end
      local keep = GHN.db and GHN.db.junkKeep
      if type(keep) == "table" and keep[id] then return false, "you told me to keep it", info end
      if newLook(link) then return false, "you haven't collected its look yet", info end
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
