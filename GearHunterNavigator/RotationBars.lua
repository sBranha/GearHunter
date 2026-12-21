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
  [62] = {"Prismatic Bolt", "Arcane Barrage", "Arcane Missiles", "Arcane Blast", "Arcane Surge", "Touch of the Magi", "Arcane Orb", "Arcane Pulse", "Presence of Mind", "Evocation"},
  [63] = {"Pyroblast", "Fire Blast", "Fireball", "Scorch", "Frostfire Bolt", "Combustion", "Meteor", "Flamestrike", "Time Warp"},
  [64] = {"Glacial Spike", "Comet Storm", "Flurry", "Ice Lance", "Ray of Frost", "Frozen Orb", "Frostfire Bolt", "Frostbolt", "Blizzard", "Ice Nova", "Cone of Cold"},
  [65] = {"Holy Shock", "Light of Dawn", "Word of Glory", "Eternal Flame", "Shield of the Righteous", "Flash of Light", "Judgment", "Holy Light", "Divine Toll", "Holy Prism", "Beacon of Virtue", "Holy Armaments", "Avenging Wrath", "Aura Mastery"},
  [66] = {"Avenging Wrath", "Sacred Weapon", "Divine Toll", "Hammer of Light", "Consecration", "Avenger's Shield", "Shield of the Righteous", "Hammer of Wrath", "Judgment", "Blessed Hammer", "Hammer of the Righteous", "Word of Glory"},
  [70] = {"Final Verdict", "Divine Storm", "Blade of Justice", "Hammer of Wrath", "Templar Strikes", "Judgment", "Crusader Strike", "Wake of Ashes", "Hammer of Light", "Avenging Wrath", "Execution Sentence", "Divine Toll", "Templar Slash"},
  [71] = {"Mortal Strike", "Colossus Smash", "Cleave", "Execute", "Overpower", "Slam", "Rend", "Heroic Strike", "Avatar", "Bladestorm", "Ravager", "Demolish", "Sweeping Strikes", "Charge"},
  [72] = {"Rampage", "Crushing Blow", "Bloodbath", "Execute", "Thunder Blast", "Thunder Clap", "Raging Blow", "Bloodthirst", "Whirlwind", "Recklessness", "Avatar", "Bladestorm", "Odyn's Fury", "Charge"},
  [73] = {"Avatar", "Shield Slam", "Thunder Clap", "Revenge", "Ravager", "Demoralizing Shout", "Thunder Blast", "Execute", "Champion's Spear", "Demolish", "Shield Charge", "Shield Block", "Ignore Pain", "Shield Wall"},
  [102] = {"Starsurge", "Wrath", "Starfire", "Moonfire", "Sunfire", "Starfall", "Celestial Alignment", "Incarnation: Chosen of Elune", "Force of Nature", "Fury of Elune", "Convoke the Spirits"},
  [103] = {"Tiger's Fury", "Berserk", "Feral Frenzy", "Rake", "Rip", "Ferocious Bite", "Shred", "Convoke the Spirits", "Frantic Frenzy", "Chomp", "Moonfire", "Ravage", "Swipe", "Primal Wrath"},
  [104] = {"Thrash", "Mangle", "Lunar Beam", "Red Moon", "Heart of the Wild", "Incarnation: Guardian of Ursoc", "Raze", "Ironfur", "Swipe", "Moonfire", "Barkskin", "Survival Instincts", "Frenzied Regeneration"},
  [105] = {"Lifebloom", "Rejuvenation", "Regrowth", "Wild Growth", "Swiftmend", "Efflorescence", "Tranquility", "Convoke the Spirits", "Incarnation: Tree of Life", "Ironbark", "Innervate", "Nature's Swiftness", "Barkskin", "Wrath"},
  [250] = {"Death Strike", "Marrowrend", "Blood Boil", "Heart Strike", "Death and Decay", "Consumption", "Reaper's Mark", "Dancing Rune Weapon", "Vampiric Strike", "Death's Caress", "Death Grip", "Raise Dead", "Anti-Magic Shell", "Vampiric Blood"},
  [251] = {"Obliterate", "Frost Strike", "Howling Blast", "Frostscythe", "Glacial Advance", "Empower Rune Weapon", "Remorseless Winter", "Pillar of Frost", "Breath of Sindragosa", "Reaper's Mark", "Frostwyrm's Fury", "Raise Dead"},
  [252] = {"Festering Strike", "Scourge Strike", "Outbreak", "Death Coil", "Epidemic", "Putrefy", "Soul Reaper", "Dark Transformation", "Army of the Dead", "Festering Scythe", "Blightfall", "Death and Decay", "Raise Abomination", "Summon Gargoyle"},
  [253] = {"Barbed Shot", "Bestial Wrath", "Kill Command", "Cobra Shot", "Wild Thrash", "Black Arrow", "Wailing Arrow", "Hunter's Mark"},
  [254] = {"Explosive Shot", "Aimed Shot", "Arcane Shot", "Rapid Fire", "Multi-Shot", "Volley", "Trueshot", "Kill Shot", "Black Arrow", "Steady Shot", "Moonlight Chakram", "Wailing Arrow", "Hunter's Mark", "Aspect of the Hydra"},
  [255] = {"Kill Command", "Takedown", "Wildfire Bomb", "Boomstick", "Raptor Strike", "Moonlight Chakram", "Hunter's Mark"},
  [256] = {"Power Word: Shield", "Penance", "Mind Blast", "Shadow Word: Pain", "Smite", "Void Shield", "Void Blast", "Power Word: Radiance", "Shadow Word: Death", "Flash Heal", "Evangelism", "Ultimate Penitence", "Pain Suppression", "Shadow Mend"},
  [257] = {"Holy Word: Serenity", "Holy Word: Sanctify", "Prayer of Mending", "Flash Heal", "Prayer of Healing", "Holy Word: Chastise", "Benediction", "Holy Nova", "Smite", "Divine Hymn", "Apotheosis", "Guardian Spirit", "Halo", "Holy Fire"},
  [258] = {"Vampiric Touch", "Shadow Word: Pain", "Shadow Word: Madness", "Mind Blast", "Void Volley", "Tentacle Slam", "Void Torrent", "Mind Flay", "Shadow Word: Death", "Voidform", "Power Infusion", "Halo", "Void Blast"},
  [259] = {"Garrote", "Rupture", "Envenom", "Mutilate", "Deathmark", "Kingsbane", "Vanish", "Ambush", "Fan of Knives", "Crimson Tempest", "Thistle Tea", "Shiv", "Mark for Death"},
  [260] = {"Roll the Bones", "Blade Flurry", "Keep It Rolling", "Adrenaline Rush", "Blade Rush", "Between the Eyes", "Preparation", "Killing Spree", "Dispatch", "Pistol Shot", "Sinister Strike"},
  [261] = {"Shadow Dance", "Shadow Blades", "Shadowstrike", "Eviscerate", "Backstab", "Shuriken Storm", "Secret Technique", "Black Powder", "Coup de Grace", "Goremaw's Bite", "Vanish"},
  [262] = {"Stormkeeper", "Ascendance", "Ancestral Swiftness", "Flame Shock", "Voltaic Blaze", "Lava Burst", "Elemental Blast", "Earth Shock", "Lightning Bolt", "Tempest", "Chain Lightning", "Earthquake"},
  [263] = {"Voltaic Blaze", "Stormstrike", "Crash Lightning", "Lava Lash", "Windstrike", "Lightning Bolt", "Primordial Storm", "Sundering", "Doom Winds", "Ascendance", "Surging Totem", "Chain Lightning", "Tempest"},
  [264] = {"Riptide", "Healing Stream Totem", "Chain Heal", "Healing Wave", "Unleash Life", "Nature's Swiftness", "Ancestral Swiftness", "Stormstream Totem", "Healing Rain", "Surging Totem", "Totemic Projection", "Spirit Link Totem", "Ascendance", "Healing Tide Totem"},
  [265] = {"Agony", "Corruption", "Wither", "Unstable Affliction", "Haunt", "Malevolence", "Dark Harvest", "Summon Darkglare", "Seed of Corruption", "Drain Soul", "Shadow Bolt", "Malefic Grasp"},
  [266] = {"Demonbolt", "Hand of Gul'dan", "Shadow Bolt", "Power Siphon", "Implosion", "Call Dreadstalkers", "Infernal Bolt", "Summon Demonic Tyrant", "Grimoire: Imp Lord", "Grimoire: Fel Ravager", "Summon Doomguard"},
  [267] = {"Immolate", "Wither", "Summon Infernal", "Malevolence", "Shadowburn", "Soul Fire", "Chaos Bolt", "Cataclysm", "Infernal Bolt", "Channel Demonfire", "Conflagrate", "Incinerate", "Rain of Fire", "Havoc"},
  [268] = {"Keg Smash", "Blackout Kick", "Tiger Palm", "Breath of Fire", "Purifying Brew", "Rushing Jade Wind", "Exploding Keg", "Invoke Niuzao, the Black Ox", "Black Ox Brew", "Celestial Brew", "Chi Burst", "Spinning Crane Kick", "Touch of Death"},
  [269] = {"Fists of Fury", "Rising Sun Kick", "Whirling Dragon Punch", "Strike of the Windlord", "Blackout Kick", "Tiger Palm", "Spinning Crane Kick", "Rushing Wind Kick", "Invoke Xuen, the White Tiger", "Celestial Conduit", "Zenith", "Touch of Death", "Slicing Winds"},
  [270] = {"Renewing Mist", "Vivify", "Enveloping Mist", "Rising Sun Kick", "Blackout Kick", "Spinning Crane Kick", "Rushing Wind Kick", "Thunder Focus Tea", "Mana Tea", "Sheilun's Gift", "Life Cocoon", "Invoke Yu'lon, the Jade Serpent", "Invoke Chi-Ji, the Red Crane", "Revival"},
  [1467] = {"Fire Breath", "Eternity Surge", "Disintegrate", "Living Flame", "Azure Strike", "Azure Sweep", "Pyre", "Dragonrage", "Deep Breath", "Hover"},
  [1468] = {"Stasis", "Temporal Anomaly", "Dream Breath", "Emerald Blossom", "Echo", "Reversion", "Merithra's Blessing", "Verdant Embrace", "Living Flame", "Fire Breath", "Tip the Scales", "Rewind", "Disintegrate", "Dream Flight", "Zephyr"},
  [1473] = {"Ebon Might", "Breath of Eons", "Fire Breath", "Upheaval", "Eruption", "Prescience", "Tip the Scales", "Deep Breath", "Time Skip", "Hover", "Azure Strike", "Chrono Flame", "Blistering Scales"},
  [1480] = {"Void Ray", "Consume", "Reap", "Void Metamorphosis", "Collapsing Star", "Devour", "Eradicate", "Cull", "Soul Immolation", "Voidblade", "Hungering Slash", "The Hunt", "Vengeful Retreat", "Reaper's Toll"},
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
  if C_Spell.IsSpellPassive and C_Spell.IsSpellPassive(id) then return end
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
  do
    local d = GHN.db or GearHunterNavigatorDB
    if d then d.barsLaidOut = d.barsLaidOut or {}; d.barsLaidOut[specID] = true end
  end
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

-- Buttons on WoW's talent window (press N): "Set My Buttons" and "Top Build",
-- so you don't have to type /ghbars or /ghtalents. Right-click "Set My
-- Buttons" to put your old buttons back.
local function addTalentWindowButtons()
  local frame = PlayerSpellsFrame
  if not frame or frame.GHButtons then return end
  frame.GHButtons = true
  local function make(text, width, x, onClick, tip)
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", x, 2)
    b:SetText(text)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:ClearLines()
      GameTooltip:AddLine(text, 1, 0.82, 0.2)
      GameTooltip:AddLine(tip, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  make("Set My Buttons", 130, 60, function(_, button)
    if button == "RightButton" then GHN:UndoRotationBar() else GHN:SetRotationBar() end
  end, "1 attack (picks a target), 2 Single-Button Assistant, 3 through = your rotation.\nRight-click to put your old buttons back.")
  make("Top Talent Build", 140, 194, function()
    if GHN.ShowTalentPrompt then GHN:ShowTalentPrompt(true) end
  end, "Pick the top Raid, Mythic+ or Delves build for this spec.")
  make("This Week", 100, 338, function()
    if GHN.ToggleThisWeek then GHN:ToggleThisWeek() end
  end, "Great Vault progress, coffer keys and this week's Bountiful delves.")
  make("Professions", 100, 442, function()
    if GHN.ToggleProfessions then GHN:ToggleProfessions() end
  end, "Skill, knowledge points to spend, and the patterns you still need with where they come from.")
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(_, event, name)
  if event == "PLAYER_LOGIN" or name == "Blizzard_PlayerSpells" then pcall(addTalentWindowButtons) end
end)
