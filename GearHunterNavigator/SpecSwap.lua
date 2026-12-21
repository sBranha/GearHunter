local _, GHN = ...
-- One-click spec swap: when you change spec, Gear Hunter gets that spec
-- ready for you in one go:
--   1. Talents: if the spec has nothing set, the top-build box pops up
--      (Talents.lua), and picking one also lays out your buttons.
--   2. Buttons: the first time you play a spec, its rotation buttons are
--      laid out (RotationBars.lua). After that your own changes are kept.
--   3. Gear: soulbound upgrades in your bags for the new spec go on.
-- Turn it off with /ghswap off (and back on with /ghswap on).

local function say(msg)
  if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Gear Hunter Spec Swap:|r " .. msg) end
end

local function plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local function db()
  GearHunterNavigatorDB = GearHunterNavigatorDB or {}
  return GHN.db or GearHunterNavigatorDB
end

local function enabled() return db().specSwap ~= false end

local function isBound(bag, slot)
  if not (ItemLocation and C_Item and C_Item.IsBound) then return false end
  local ok, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
  if not ok or not loc then return false end
  local okB, bound = pcall(C_Item.IsBound, loc)
  return okB and bound == true
end

-- Put on the soulbound bag upgrades for the spec you're in now.
function GHN:EquipSpecUpgrades(quietIfNone)
  if InCombatLockdown and InCombatLockdown() then return end
  if not self.FindBagUpgrades then return end
  local ok, ups = pcall(self.FindBagUpgrades, self)
  if not ok or type(ups) ~= "table" then return end
  local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName
  local done, skipped = {}, 0
  for i, u in ipairs(ups) do
    if u.bag and u.index and isBound(u.bag, u.index) then
      C_Timer.After((#done) * 0.4, function()
        if not (InCombatLockdown and InCombatLockdown()) then pcall(equip, u.link, u.slot) end
      end)
      done[#done + 1] = u.link
    else
      skipped = skipped + 1
    end
  end
  if #done > 0 then
    say("Put on " .. #done .. " upgrade" .. (#done > 1 and "s" or "") .. " for this spec: " .. table.concat(done, ", ") .. ".")
  elseif not quietIfNone then
    say("No soulbound upgrades in your bags for this spec.")
  end
  if skipped > 0 then
    say(skipped .. " upgrade" .. (skipped > 1 and "s aren't" or " isn't") .. " bound yet; use the Equip popup so it doesn't bind by surprise.")
  end
end

function GHN:SwapSpecSetup(manual)
  if InCombatLockdown and InCombatLockdown() then
    if manual then say("You're in combat. Try again once you're out.") end
    return
  end
  local index = GetSpecialization and GetSpecialization()
  local specID, specName = index and GetSpecializationInfo(index)
  specID, specName = plain(specID), plain(specName)
  if not specID then return end
  local d = db()
  d.barsLaidOut = d.barsLaidOut or {}
  local needsTalents = self.SpecNeedsTalents and self:SpecNeedsTalents(specID)
  if needsTalents then
    -- The talent box sets the buttons once you pick a build.
    if self.ShowTalentPrompt then self:ShowTalentPrompt() end
  elseif manual or not d.barsLaidOut[specID] then
    if self.SetRotationBar then self:SetRotationBar(true) end
  end
  if self.SetRotationBar and not needsTalents then d.barsLaidOut[specID] = true end
  self:EquipSpecUpgrades(not manual)
  if manual then say((specName or "This spec") .. " is set up.") end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
f:SetScript("OnEvent", function(_, _, unit)
  if unit and unit ~= "player" then return end
  if not enabled() then return end
  -- Give the game a moment to finish the swap and learn the new spells.
  C_Timer.After(3, function() pcall(GHN.SwapSpecSetup, GHN, false) end)
end)

SLASH_GHSWAP1 = "/ghswap"
SlashCmdList.GHSWAP = function(msg)
  msg = (msg or ""):lower()
  if msg:find("off") then db().specSwap = false; say("Off. Changing spec won't touch your talents, buttons or gear.")
  elseif msg:find("on") then db().specSwap = true; say("On. Changing spec sets up talents, buttons and gear.")
  else GHN:SwapSpecSetup(true) end
end
