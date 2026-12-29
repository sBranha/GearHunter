local ADDON, GHN = ...
-- One settings page for the noisy bits, so nobody has to type commands:
-- Esc > Options > AddOns > Gear Hunter Navigator, or /ghsettings, or
-- Shift-click the minimap button.

local OPTIONS = {
  {head = "Rare and treasure alerts"},
  {key = "rareAlerts", label = "Rare alerts", tip = "Tell me when a rare is up nearby.", default = true},
  {key = "treasureAlerts", label = "Treasure alerts", tip = "Tell me when a treasure is nearby.", default = true},
  {key = "rareAutoPin", label = "Put a map pin on rares automatically", tip = "Drops a map pin and arrow on a rare when it's spotted, and removes it when the rare dies.", default = true},
  {key = "achNext", label = "Pin the next one when I finish an achievement step", tip = "When you find a treasure, rare or painting for an achievement, puts the pin on the closest one you still need for it. Leaves a pin you set yourself alone.", default = true},
  {key = "bagUpgrades", label = "Tell me when my bags have a gear upgrade", tip = "Alerts when an item in your bags has a higher item level than what you wear in that slot. /ghbag lists them.", default = true},
  {head = "How alerts show up"},
  {key = "alertSound", label = "Play a sound", tip = "The warning sound when a rare or treasure is spotted.", default = true},
  {key = "alertBanner", label = "Big text in the middle of the screen", tip = "The raid-warning style message.", default = true},
  {key = "alertChat", label = "Messages in chat", tip = "Alert and map pin messages in the chat window.", default = true},
  {head = "Auction house"},
  {key = "auctionPrice", label = "Show auction prices on item tooltips", tip = "What it was going for the last time you were at an auction house.", default = true},
  {key = "auctionMark", label = "Mark what's worth auctioning in my bags", tip = "A small mark on things that should sell for 50 gold or more, and at least twice what a vendor pays. Gear is a long shot, so it isn't marked. /ghauction lists them.", default = true},
  {key = "auctionCheck", label = "Check my things' prices at the auction house", tip = "Looks up what you're carrying when you open the auction house's Sell page, every half hour at most.", default = true},
  {key = "auctionSkin", label = "Gear Hunter look on the auction house", tip = "Your spec's scene, the ornate frame and a glow in your class color. Type /reload after you turn it off.", default = true},
  {key = "mapLook", label = "Give the world map the Gear Hunter look", tip = "The frame, the glow and a scene around the world map and quest log. Drag the top to move it and the corner to resize it. Type /reload after you change this.", default = true},
  {key = "miniLook", label = "Square Gear Hunter minimap", tip = "Drag its frame to move it and its corner to resize it. The little buttons around it go in a drawer on the side. Type /reload after you change this.", default = true},
  {key = "bigCoords", label = "Big coordinates on the minimap", tip = "Shows where you are in large numbers at the bottom of the minimap.", default = true},
  {key = "auctionSlides", label = "Change the backgrounds as I go", tip = "For the auction house, the big bag and the world map. Starts on your own spec's scene, then fades to another class's scene every 20 seconds, and the glow changes to match.", default = true},
  {head = "Your characters", column = 2},
  {key = "itemCounts", label = "Show how many I own on item tooltips", tip = "Hover over an item to see how many each of your characters has in bags, bank and mail, plus the Warband bank.", default = true},
  {key = "altGear", label = "Tell me when another character has better gear for me", tip = "Only counts gear you could send over, not soulbound gear. /ghalts lists it.", default = true},
  {key = "altLoot", label = "Tell me when loot is an upgrade for another character", tip = "Only for account bound and bind on equip gear, never soulbound.", default = true},
  {key = "wantedChat", label = "Tell me when someone in chat wants something made", tip = "Watches trade and guild chat for people looking for a crafted item, and says which of your characters can make it. Item tooltips show which profession makes it. /ghwanted lists the last ones.", default = true},
  {head = "Your bags"},
  {key = "bagLook", label = "One big Gear Hunter bag", tip = "Sorts the Combined Backpack into gear, crafting, junk and more, with the Gear Hunter look. Drag the top to move it and the corner to resize it. Type /reload after you change this.", default = true},
  {key = "bankLook", label = "Gear Hunter look on the bank", tip = "The frame, the glow and the scenes on your bank, Warband bank and guild bank. Drag the top to move it and the corner to resize it. Type /reload after you change this.", default = true},
  {key = "mailLook", label = "Gear Hunter look on the mailbox", tip = "The frame, the glow and the scenes on your mailbox. Drag the top to move it and the corner to resize it. Type /reload after you change this.", default = true},
  {key = "bankUpgrades", label = "Show upgrades waiting in my bank", tip = "When you open your bank, lists the gear in it and in the Warband bank that this character can wear and that beats what you have on.", default = true},
  {key = "bankExpansion", label = "Show my bank by expansion", tip = "A list under the bank window: how much you have from each expansion, and a button to take it all out.", default = true},
  {key = "openMark", label = "Remind me to open or use things", tip = "A glow on bags and chests to open, and on profession knowledge, pets, toys and recipes you could use. You get a line in chat too.", default = true},
  {key = "junkMark", label = "Put a coin on junk in my bags", tip = "Marks gray items and white armor and weapons and adds a Sell button to vendors. Skips upgrades, gear sets and looks you haven't collected.", default = true},
  {key = "junkSell", label = "Sell it by itself when I open a vendor", tip = "Sells up to 12 marked items each time, so you can always buy them back.", default = false},
  {head = "Updates"},
  {key = "updateNotice", label = "Tell me when there's a new version", tip = "Compares version numbers with other Navigator users in your guild and group. /ghversion checks now.", default = true},
  {head = "Map"},
  {key = "discoveryHideVisited", label = "Hide treasures and rares I've already done", tip = "Same as the Hide Visited box on the world map.", default = false,
    set = function(v) if GHN.SetHideVisited then GHN:SetHideVisited(v) end end},
}

-- Read a setting with its default, for the alert code.
function GHN:AlertOption(key)
  local db = self.db
  for _, o in ipairs(OPTIONS) do
    if o.key == key then
      if not db or db[key] == nil then return o.default end
      return db[key] ~= false
    end
  end
  return db and db[key]
end

local panel = CreateFrame("Frame")
panel.name = "Gear Hunter Navigator"
panel:Hide()
local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("Gear Hunter Navigator")
local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
sub:SetText("Turn alerts, sounds and map pins on or off. Changes apply right away.")

local boxes, x, y, lowest = {}, 0, -64, 0
for _, o in ipairs(OPTIONS) do
  if o.column then x, y = 310, -64 end
  if o.head then
    local h = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    h:SetPoint("TOPLEFT", 16 + x, y - 8)
    h:SetText(o.head)
    y = y - 30
  else
    local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 20 + x, y)
    local text = cb.Text or cb.text
    if not text then
      text = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
      text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    end
    text:SetText(o.label)
    cb:SetScript("OnClick", function(self)
      local v = self:GetChecked() and true or false
      if GHN.db then GHN.db[o.key] = v end
      if o.set then o.set(v) end
      if GHN.RefreshMapDiscoveryPins then pcall(GHN.RefreshMapDiscoveryPins, GHN) end
      if GHN.RefreshAuctionMarks then pcall(GHN.RefreshAuctionMarks, GHN) end
      if GHN.RefreshOpenMarks then pcall(GHN.RefreshOpenMarks, GHN) end
      if GHN.RefreshJunkCoins then pcall(GHN.RefreshJunkCoins, GHN) end
    end)
    cb:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(o.label)
      GameTooltip:AddLine(o.tip, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    boxes[#boxes + 1] = {cb = cb, o = o}
    y = y - 28
  end
  lowest = math.min(lowest, y)
end
local note = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
note:SetPoint("TOPLEFT", 16, lowest - 14)
note:SetWidth(560)
note:SetJustifyH("LEFT")
note:SetText("Chat commands still work too: /ghrare, /ghach, /ghdebris, /ghalts, /ghjunk, /ghauction.")

panel:SetScript("OnShow", function()
  for _, b in ipairs(boxes) do b.cb:SetChecked(GHN:AlertOption(b.o.key) and true or false) end
end)

local category
if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
  local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, panel.name)
  if ok and cat then
    category = cat
    pcall(Settings.RegisterAddOnCategory, cat)
  end
elseif InterfaceOptions_AddCategory then
  pcall(InterfaceOptions_AddCategory, panel)
end

-- Standalone window fallback when the Options screen can't be opened.
local function showStandalone()
  if not panel.standalone then
    local f = CreateFrame("Frame", "GearHunterNavigatorSettings", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(650, 480)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if UISpecialFrames then table.insert(UISpecialFrames, "GearHunterNavigatorSettings") end
    panel.standalone = f
  end
  panel:SetParent(panel.standalone)
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", 4, -24)
  panel:SetPoint("BOTTOMRIGHT", -4, 4)
  panel.standalone:Show()
  panel:Show()
end

function GHN:OpenAlertSettings()
  if InCombatLockdown and InCombatLockdown() then
    showStandalone(); return
  end
  if category and Settings and Settings.OpenToCategory then
    local id = category.GetID and category:GetID() or category.ID
    if pcall(Settings.OpenToCategory, id) then return end
  end
  showStandalone()
end

SLASH_GHSETTINGS1 = "/ghsettings"
SlashCmdList.GHSETTINGS = function() GHN:OpenAlertSettings() end
