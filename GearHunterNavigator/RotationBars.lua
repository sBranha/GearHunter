local _, GHN = ...
-- Button 1 Auto Attack, button 2 WoW's Single-Button Assistant, then your
-- spec's main abilities on 3 through = ,
-- in the order the top-player rotation uses them, first = most important.
-- Your old buttons are saved first; /ghbars undo puts them back.

local function say(msg)
  if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Gear Hunter Buttons:|r " .. msg) end
end

-- Rotation priority per spec (Icy Veins, patch 12.1.7). Base spell names:
-- the game swaps in the upgraded version on the button by itself
-- (Blade Dance -> Death Sweep, Chaos Strike -> Annihilation, and so on).
GHN.RotationBars = {
  [577] = { -- Havoc
    "Metamorphosis", "The Hunt", "Felblade", "Vengeful Retreat", "Reaver's Glaive",
    "Blade Dance", "Immolation Aura", "Chaos Strike", "Eye Beam", "Essence Break",
    "Fel Rush", "Throw Glaive",
  },
  [581] = { -- Vengeance
    "Reaver's Glaive", "Fracture", "Soul Cleave", "Sigil of Spite", "Fiery Brand",
    "Metamorphosis", "Spirit Bomb", "Soul Carver", "Immolation Aura", "Fel Devastation",
    "Sigil of Flame", "Felblade", "Demon Spikes", "Throw Glaive",
  },
}

local function plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

-- The 11 action slots under keys 1..- on your main bar (stance/form bars
-- like Cat Form or Stealth use their own page).
local function mainSlots()
  local base = 0
  local offset = GetBonusBarOffset and plain(GetBonusBarOffset()) or 0
  if offset and offset > 0 then base = (6 + offset - 1) * 12 end
  local out = {}
  for i = 1, 12 do out[i] = base + i end
  return out
end

local function knownSpell(name)
  local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)
  local id = info and plain(info.spellID)
  if not id then return end
  local base = C_Spell.GetBaseSpell and plain(C_Spell.GetBaseSpell(id)) or id
  for _, sid in ipairs({base, id}) do
    if sid and ((IsPlayerSpell and IsPlayerSpell(sid)) or (C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(sid))) then
      return sid
    end
  end
end

local function pickupSpell(id)
  if C_Spell and C_Spell.PickupSpell then C_Spell.PickupSpell(id) else PickupSpell(id) end
end

local function saveBar(specID, slots)
  local db = GHN.db or GearHunterNavigatorDB
  if not db then return end
  db.barBackup = db.barBackup or {}
  local saved = {}
  for i, slot in ipairs(slots) do
    local kind, id, sub = GetActionInfo(slot)
    saved[i] = {slot = slot, kind = plain(kind), id = plain(id), sub = plain(sub)}
  end
  db.barBackup[specID] = saved
end

local function placeOn(slot, pickup)
  ClearCursor()
  pickup()
  if GetCursorInfo() then PlaceAction(slot) end
  ClearCursor()
end

local function clearSlot(slot)
  if HasAction(slot) then PickupAction(slot); ClearCursor() end
end

function GHN:SetRotationBar(quiet)
  if InCombatLockdown and InCombatLockdown() then say("You're in combat. Try again once you're out."); return end
  local index = GetSpecialization and GetSpecialization()
  local specID, specName = index and GetSpecializationInfo(index)
  specID, specName = plain(specID), plain(specName)
  local list = specID and GHN.RotationBars[specID]
  if not list then
    if not quiet then say("No button layout saved for " .. (specName or "this spec") .. " yet.") end
    return
  end
  local spells, seen = {}, {}
  for _, name in ipairs(list) do
    local id = knownSpell(name)
    if id and not seen[id] then seen[id] = true; spells[#spells + 1] = {id = id, name = name} end
    if #spells == 10 then break end
  end
  if #spells == 0 then say("None of the " .. (specName or "") .. " abilities are learned yet."); return end
  local slots = mainSlots()
  saveBar(specID, slots)
  -- 1 = Auto Attack, 2 = WoW's one-button rotation helper (Single-Button
  -- Assistant), 3 through = = the rotation in priority order. Don't want
  -- the helper? Drag it off; /ghbars puts it back only when you run it.
  -- Button 1 is an attack that picks a target for you: if you have no enemy
  -- targeted (or it's dead), it grabs the nearest one, then starts attacking.
  local macro = GetMacroIndexByName and GetMacroIndexByName("GH Attack") or 0
  local body = "#showtooltip Auto Attack\n/targetenemy [noharm][dead]\n/startattack"
  if macro == 0 and CreateMacro then
    local ok, idx = pcall(CreateMacro, "GH Attack", "INV_MISC_QUESTIONMARK", body, true)
    if not ok or not idx then ok, idx = pcall(CreateMacro, "GH Attack", "INV_MISC_QUESTIONMARK", body, false) end
    macro = (ok and idx) or 0
  elseif macro > 0 and EditMacro then
    pcall(EditMacro, macro, "GH Attack", "INV_MISC_QUESTIONMARK", body)
  end
  if macro and macro > 0 then placeOn(slots[1], function() PickupMacro(macro) end)
  else placeOn(slots[1], function() pickupSpell(6603) end) end
  local assist = 1229376
  local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo("Single-Button Assistant")
  if info and plain(info.spellID) then assist = plain(info.spellID) end
  placeOn(slots[2], function() pickupSpell(assist) end)
  for i = 3, 12 do
    local s = spells[i - 2]
    if s then placeOn(slots[i], function() pickupSpell(s.id) end) else clearSlot(slots[i]) end
  end
  local names = {}
  local keys = {"3", "4", "5", "6", "7", "8", "9", "0", "-", "="}
  for i, s in ipairs(spells) do names[#names + 1] = keys[i] .. " " .. s.name end
  say("Set buttons for " .. (specName or "your spec") .. ": 1 Attack (auto-targets), 2 Single-Button Assistant, " .. table.concat(names, ", ") .. ". (/ghbars undo puts your old ones back)")
end

function GHN:UndoRotationBar()
  if InCombatLockdown and InCombatLockdown() then say("You're in combat. Try again once you're out."); return end
  local index = GetSpecialization and GetSpecialization()
  local specID = index and plain((GetSpecializationInfo(index)))
  local db = GHN.db or GearHunterNavigatorDB
  local saved = db and db.barBackup and db.barBackup[specID]
  if not saved then say("No saved buttons to put back for this spec."); return end
  for _, a in ipairs(saved) do
    if a.kind == "spell" and a.id then placeOn(a.slot, function() pickupSpell(a.id) end)
    elseif a.kind == "macro" and a.id then placeOn(a.slot, function() PickupMacro(a.id) end)
    elseif a.kind == "item" and a.id then placeOn(a.slot, function()
      if C_Item and C_Item.PickupItem then C_Item.PickupItem(a.id) else PickupItem(a.id) end end)
    elseif a.kind == "companion" and a.sub and a.id and PickupCompanion then placeOn(a.slot, function() PickupCompanion(a.sub, a.id) end)
    elseif not a.kind then clearSlot(a.slot)
    end
  end
  say("Put your old buttons back.")
end

SLASH_GHBARS1 = "/ghbars"
SlashCmdList.GHBARS = function(msg)
  if msg and msg:lower():find("undo") then GHN:UndoRotationBar() else GHN:SetRotationBar() end
end
