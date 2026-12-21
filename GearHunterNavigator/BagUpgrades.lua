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
  local equipped = {}
  for slot in pairs(SLOT_NAME) do
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    equipped[slot] = link and ilvl(link) or 0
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
  table.sort(out, function(a, b) return a.gain > b.gain end)
  return out
end

local alerted = {}
local function announce(list)
  for _, u in ipairs(list) do
    if not alerted[u.link] then
      alerted[u.link] = true
      local text = "|cff55ff77Upgrade in your bags:|r " .. u.link .. "  +" .. u.gain .. " item levels (" .. (SLOT_NAME[u.slot] or "?") .. ")"
      if opt("alertChat") then say(text) end
      if opt("alertBanner") and RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
        RaidNotice_AddMessage(RaidWarningFrame, "Upgrade in your bags: +" .. u.gain .. " " .. (SLOT_NAME[u.slot] or ""), ChatTypeInfo["RAID_WARNING"])
      end
      if opt("alertSound") and PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then
        pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST)
      end
    end
  end
end

function GHN:CheckBagUpgrades()
  if not opt("bagUpgrades") then return end
  announce(self:FindBagUpgrades())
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
local pending = false
f:SetScript("OnEvent", function(_, event)
  if pending then return end
  pending = true
  -- Let the game finish moving items (and item data load) before checking.
  local delay = event == "PLAYER_ENTERING_WORLD" and 6 or 1
  C_Timer.After(delay, function()
    pending = false
    pcall(GHN.CheckBagUpgrades, GHN)
  end)
end)
