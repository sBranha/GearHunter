-- Gear Hunter Support Center. Keep the latest release at the top of RELEASES,
-- and add a short how-to when a future feature is introduced.
local addonName, NAV = ...
local GH = NAV.GearEngine
local ROOT="Interface\\AddOns\\GearHunterNavigator\\Art\\OriginalGearHunter\\Frames\\"
local COLORS={gold={1,0.82,0.34},blue={0.49,0.77,1},muted={0.73,0.83,0.94}}

-- RELEASE NOTES MAINTENANCE: Every new release must have its own entry here,
-- including what changed and instructions for using the newly added feature.
GH.supportReleases={
    {version="0.8.7",title="Achievements, take me there",items={
        "Pick an achievement and hit Take Me There. It pins the closest thing you still need, and the portals on the way if it's far.",
        "Near Me shows what you can still get where you are, closest first.",
        "Achievements show their expansion and zone. Earned ones are grayed out, and the list is saved between logins.",
        "Finish a step and the next closest one is pinned for you.",
        "When a rare is dead or gone, your arrow goes back to what you were following. Far-off rares leave it alone.",
        "Your coordinates are in big numbers on the minimap.",
        "Hover over a locked chest's map pin to see how to open it."},
        how="Type /ghnav and click Achievements. The pins, alerts and coordinates are in /ghsettings."},
    {version="0.8.6",title="Banks, mailbox and minimap",items={
        "The guild bank has your guild's name in gold, who is online, your emblem, and your own character in the guild's tabard. Click them for a surprise.",
        "Open your bank and it shows any upgrade in it or the Warband bank that this character can wear. Take it out with one click.",
        "The mailbox has the look too, with your side's own mailbox on top.",
        "A list under your bank and Warband bank shows how much you have from each expansion. Click one to see just those things.",
        "Take out pulls a whole expansion into your bags. Click one thing to take only that.",
        "The bank window has the Gear Hunter look. Move it by the top and resize it by the corner.",
        "The minimap is square now. Drag its frame to move it and its corner to resize it. Its little buttons are in a drawer on the side.",
        "Drag the corner of the world map to make it any size."},
        how="Open your bank, guild bank or mail. Turn any of it off in /ghsettings."},
    {version="0.8.5",title="World map",items={
        "The world map and quest log have the Gear Hunter look, with the frame, the glow and scenes that change as you go.",
        "Drag the top to move it. It remembers the spot.",
        "Priest scenes glow purple."},
        how="Press M. Turn it off in /ghsettings."},
    {version="0.8.4",title="One big bag",items={
        "Your Combined Backpack has the Gear Hunter look and sorts itself into gear, crafting, quest items, junk and more.",
        "Drag the top to move it and the bottom right corner to resize it.",
        "Using separate bags? The small bag on your backpack's title bar brings the big one back.",
        "The glow around the windows is softer and fades all the way out."},
        how="Press B. Turn it off in /ghsettings."},
    {version="0.8.3",title="Level a profession",items={
        "The cheapest way from your skill, or from level 1, to 100: what to make, how many, and a shopping list from your saved auction prices.",
        "With the auction house open, click something on the shopping list to search for it.",
        "The auction house window has the Gear Hunter look: scenes for every class, the ornate frame and a glow to match. Drag the top bar to move it and the corner to resize it. Turn it off in /ghsettings."},
        how="Type /ghlevel, or click Level a profession on the auction house window."},
    {version="0.8.2",title="Wanted in chat",items={
        "When someone in trade or guild chat wants something crafted, you get a line saying who's asking, which profession makes it and which of your characters can.",
        "Item tooltips say which profession makes the item.",
        "Fixed: checking prices too often could jam the auction house, so your own searches showed nothing.",
        "Things to open or use have a much bigger glow in your bags: orange for open, blue for use.",
        "Open each character's profession window once, so Navigator knows their recipes."},
        how="Type /ghwanted for the last ones. Turn it off in /ghsettings."},
    {version="0.8.1",title="Hey, open this",items={
        "Bags and chests glow in your bags until you open them, and you get a line in chat when you pick one up.",
        "Profession knowledge, pets, toys and recipes you don't have, and pieces you can combine get a Hey, use this.",
        "Locked boxes aren't marked: they need a key or a lockpick first."},
        how="Open your bags. Turn it off in /ghsettings."},
    {version="0.8.0",title="Auction house prices",items={
        "Open an auction house and Navigator looks up what your things are going for. Tooltips show the price from then on.",
        "Things that should sell get a mark in your bags. Gear and one-offs are listed apart as long shots, because an asking price isn't a sale.",
        "Scan all prices, on top of the auction house window, saves a price for everything for sale."},
        how="Type /ghauction, or open Gear and click Worth selling. Settings are in /ghsettings."},
    {version="0.7.6",title="Junk marker",items={
        "Gray items and white armor and weapons get a coin in your bags, and vendors get a Sell button for them. It skips upgrades, gear sets and looks you haven't collected.",
        "Turn on Sell it by itself in /ghsettings and it sells when you open a vendor.",
        "Prey hunts: the help now says to take the hunt from the table and go to the zone it shows."},
        how="Open your bags. /ghjunk lists what's marked and why anything was kept."},
    {version="0.7.5",title="Prey quest help",items={
        "Prey: A Slithering Threat: WoW's marker is empty until you start a hunt. Navigator now pins Astalor, who gives you the hunt, and says what to do next."},
        how="Open Quests, pick the quest and click I'M STUCK - SHOW ME WHERE."},
    {version="0.7.4",title="Mount Farm for all your characters",items={
        "Mount Farm lists the mounts you're missing from raid, dungeon and world bosses, and which of your characters can still try this week.",
        "It knows when a mount only drops on Heroic or Mythic, so a Normal kill doesn't count as your try."},
        how="Open the Mounts page and click Mount Farm, or type /ghmounts. Log in to each character once to add it. Click a mount for a map pin."},
    {version="0.7.3",title="Professions for all your characters",items={
        "The Professions window has a new All Characters view: who has knowledge points to spend, and what each profession still has to get this week.",
        "When a profession's trees are full it says so, instead of telling you to spend extra points.",
        "Fixed: the empty map box on the Dashboard, the missing drop source for your tracked mount, and the cut-off map legend."},
        how="Type /ghprof all, or open Professions from the talent window (N) and click All characters. Log in to each character once to add it."},
    {version="0.7.2",title="Loot for your other characters",items={
        "When you pick up an account bound or bind on equip piece that is an upgrade for one of your other characters, Navigator tells you who it is for. Soulbound gear is left out.",
        "Navigator tells you in chat when someone in your guild or group has a newer version. Only the version number is shared."},
        how="Log in to each character once so Navigator knows what they wear. Type /ghversion to see your version, or turn the message off in /ghsettings."},
    {version="0.7.0",title="All your characters in one place",items={
        "Hover over any item to see how many you own on every character: bags, bank, mail and worn, plus the Warband bank.",
        "Navigator tells you when another character has a better piece of gear you could send over. Soulbound gear is left out.",
        "Knowledge points in the Professions helper stay up to date after you spend them."},
        how="Log in to each character once, and open the bank and mailbox once on each. /ghalts lists better gear and the characters it knows. Turn either one off in /ghsettings."},
    {version="0.6.3",title="No more freezes, and upgrades that show up",items={
        "Gear page: dungeon and raid upgrades now show right after you log in or reload. Before, it could say 0 upgrades until you scanned again.",
        "Transmog and Achievements load in the background with a progress count instead of freezing the game.",
        "Gear Search no longer lags while you type.",
        "The world map no longer causes a blocked-action warning in combat because of Navigator's pins.",
        "Mythic+ item tooltips say what item level the item drops at from that chest.",
        "Class previews show the background for the spec named in the class list."},
        how="Open /ghnav > Gear for upgrades, /gh > Transmog for missing looks, and /ghnav > Achievements. The first load of Transmog or Achievements takes a few seconds; you can keep playing."},
    {version="0.6.0",title="Talents, buttons, This Week and Professions",items={
        "Top talent builds: one click sets the top Raid, Mythic+ or Delves build (/ghtalents).",
        "Rotation buttons: one click lays out your bar for your spec (/ghbars, /ghbars undo).",
        "One-click spec swap (/ghswap), bag upgrade alerts (/ghbag), This Week window (/ghweek) and Professions helper (/ghprof)."},
        how="Press N for the talent window; the buttons are on it. Or type the commands."},
    {version="0.5.6",title="Reliability fixes",items={
        "Fixed causes of a blank Navigator window: the window now stays hidden while it is built, a failed refresh no longer stops later refreshes, and a Gear Hunter page that fails to load no longer hides Navigator.",
        "Achievement tracking uses WoW's current tracking system; achievement series and Parent > Child categories are listed; progress updates no longer rescan every achievement.",
        "Hide Visited is saved and shared by the world map and the Map page; preview pins follow parent-map art and no longer linger on other pages.",
        "Item data bursts and gear-set swaps now refresh once instead of once per item or slot."},
        how="Use Navigator as before. If a page fails to load, Navigator opens Diagnostics with the error so it can be reported."},
    {version="0.4.7",title="Collections layout readability",items={
        "Moved Mounts and Toys counts to a separate line below the search and filters so they no longer overlap the TOYS and COLLECTED ONLY buttons.",
        "Reduced progress-page lists to ten rows to reserve a visible status line beneath the list; the final item is no longer covered by the Toy Box filter note.",
        "Added search hints for Quests, Reputation, and Collections while preserving original Gear Hunter Midnight frame, navigation, and map textures."},
        how="Open /ghnav > Collections and switch MOUNTS/TOYS. Type into the search field to filter; use PREVIOUS/NEXT to move between pages, and SHOW ALL TOYS IN BLIZZARD LIST to clear Toy Box filters."},
    {version="0.4.5",title="Live Quests, Reputation and Collections pages",items={
        "Replaced the placeholder Quests page with your active quest log and per-quest progress. Select a quest for objectives and use Help With This Quest for an objective-specific suggestion.",
        "Reputation now lists your factions, standings, progress and supported Renown levels. Expand collapsed groups to show additional reputations.",
        "Collections now lists collected mounts and toys with search and filters, using Blizzard journal information. The lists are separate from the Mount Hunter acquisition guides.",
        "The unrelated gear/map sidebar is hidden on these pages and the incorrect Open Mount Guides shortcut was removed."},
        how="Open /ghnav, then select Quests, Reputation, or Collections. In Quests choose a task, press HELP WITH THIS QUEST, or TRACK QUEST. In Reputation search or expand faction groups. In Collections switch MOUNTS/TOYS and COLLECTED ONLY/ALL ITEMS. If Toy Box filters hide some toys, choose SHOW ALL TOYS IN BLIZZARD LIST."},
    {version="0.4.1",title="Approved map icons installed in Navigator",items={
        "Rares & Treasures now uses the eight approved icon designs from the supplied reference screenshot: red rare skull, gold chest, white elite skull, orange boss skull, purple secret eye, yellow quest marker, green vendor bag and blue flight-path wings.",
        "These icons appear as real textures in Navigator's Map preview, the location list and filters, and on the Blizzard World Map pins.",
        "The map's icon-category checkboxes let you show or hide categories and remember your selections. Pins indicate documented locations, not confirmed active spawns."},
        how="Open /ghnav > Map to see the icon legend and markers. Click the eight checkboxes to control which known markers appear. Open the full World Map and click NAVIGATOR ICONS for the matching filters. A category shows markers only when location data exists."},
    {version="0.4.0",title="Original Gear Hunter appearance restored in Navigator",items={
        "The Gear Hunter page now uses the full original Gear Hunter window, Midnight border, character/equipment scene, side panels, tool tabs, and class previews.",
        "All artwork and panels load as children of the single Navigator addon; no separate Gear Hunter install or minimap button is needed.",
        "The header includes BACK TO NAVIGATOR for mounts, maps, and planning. The X closes all of Navigator."},
        how="Open /ghnav and choose GEAR HUNTER, or type /gh. Use the original Gear Hunter controls. Press BACK TO NAVIGATOR to return to the other tools."},
    {version="0.11.7", title="GearHunter.net Companion compatibility", items={
        "Added optional GearHub companion load reporting and update notices through a separate helper addon.",
        "Gear Hunter works normally without Companion, registration, or website access.",
        "Added /ghwebsite to show the official download and support address."},
        how="Download the optional Windows GearHub Companion from gearhunter.net, choose whether to share anonymous statistics, and let it install the helper. Restart WoW or /reload for the latest update notice. Type /ghwebsite to find the site. No background reporting happens from Gear Hunter itself."},
    {version="0.11.6", title="In-game Support Center", items={
        "The top-right ? now opens its own Midnight-styled help window.",
        "Added What's New, Quick Start, Feature Guides, Troubleshooting, Commands, and About pages.",
        "Added a bug-reporting page with copyable diagnostics and a release-note NEW marker."},
        how="Click ? at the top of Gear Hunter or type /gh support. Open What's New to clear the NEW marker. Use REPORT ISSUE for information on troubleshooting and sharing diagnostic details."},
    {version="0.11.5",title="Farm Session Tracker",items={"Track successful boss encounters and your own loot events across saved farming sessions."},how="Open Gear Search > Boss Loot > Farm Session Tracker, or type /gh session. Press Start Session before farming and Finish Session afterward."},
    {version="0.11.4",title="Boss and Instance Favorites",items={"Save favorite raids, dungeons and bosses. Filter the Boss Loot browser to favorites only."},how="Open Gear Search > Boss Loot and select Save Instance or Save Boss. Use /gh favorites to reopen bookmarks."},
    {version="0.11.3",title="Collection Dashboard",items={"Added a combined overview for tracked gear, appearance wishlists, alts and saved lockouts."},how="Open Hunt List > Dashboard, or type /gh collection."},
    {version="0.11.2",title="Gear Upgrade Planner",items={"Set upgrade priorities and view known upgrade tracks; inspect exact costs while at an item upgrade NPC."},how="Open My Gear > Upgrade Planner, or /gh plan. Select an item at a Blizzard upgrade NPC and refresh costs."},
    {version="0.11.1",title="Boss Loot Hunter",items={"Browse indexed raid/dungeon bosses and their loot, with hunt and map actions."},how="Open Gear Search > Boss Loot, or /gh bosses. Index the Adventure Guide to expand results."},
    {version="0.11.0",title="Transmog Layout Repair",items={"Removed overlapping shared controls from the Transmog view and improved empty results guidance."},how="Open /gh mog. Choose a category and index appearances to populate the list."},
    {version="0.10.9",title="Alt Tracker",items={"Added saved gear and boss-lockout snapshots for characters you have played."},how="Open Hunt List > Alt Tracker, or /gh alts. Switch characters to refresh their snapshots."},
    {version="0.10.8",title="Weekly Farm Tracker",items={"Added lockout and defeated-boss information reported by WoW."},how="Open Hunt List > Weekly Lockouts, or /gh weekly. Refresh lockouts for current data."},
    {version="0.10.7",title="Smart Upgrade Recommendations",items={"Rank upgrades by item-level gain and estimated source accessibility."},how="Open Smart Picks or /gh smart. Scan the Journal first; choose a ranking mode and filters."},
    {version="0.10.6",title="Farm Route Planner",items={"Group unfinished Hunt List items by known farming destination and organize your stops."},how="Open Hunt List > Plan Farm Route, or /gh route. Choose a stop and use Show Entrance or Show Boss when available."},
    {version="0.10.5",title="Hunt List",items={"Save desired equipment, mark items completed, and track progress."},how="Open Hunt List or /gh hunt. Add items from Gear Search or paste an item link."},
    {version="0.10.4",title="Transmog Hunter",items={"Browse missing/collected appearances and keep an appearance wishlist."},how="Open Transmog or /gh mog and choose Index All Categories to build your collection browser."},
    {version="0.10.3",title="Gear Source Expansion",items={"Capture observed vendor equipment, quest rewards and profession recipes."},how="Open a merchant, quest or profession window and use /gh capture. Additional sources are saved when seen in game."},
    {version="0.10.2",title="Map Source Fixes",items={"Separated known instance entrances from boss-floor navigation and improved source matching."},how="Select an indexed item and use Show Entrance or Show Boss. Unknown coordinates stay unavailable."},
    {version="0.10.1",title="Gear Search",items={"Search a local gear index by name, item ID or pasted link, including Adventure Guide loot."},how="Open Gear Search or /gh search. Index All Dungeons / Raids for broader historical loot."},
}

local function text(parent,s,font)
    local t=parent:CreateFontString(nil,"OVERLAY",font or "GameFontNormal")
    t:SetText(s or "")
    return t
end
local function paint(frame,r,g,b,a,edge)
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    frame:SetBackdropColor(r,g,b,a)
    if edge then frame:SetBackdropBorderColor(unpack(edge)) end
end
local function makeButton(parent,title,x,y,w,h,cb)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:SetSize(w,h);b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    paint(b,0.027,0.072,0.124,1,{0.34,0.56,0.73,1})
    b.text=text(b,title,"GameFontNormal")
    b.text:SetAllPoints(b);b.text:SetJustifyH("CENTER")
    b.text:SetTextColor(0.94,0.95,0.99)
    b:SetScript("OnEnter",function(self) self:SetBackdropBorderColor(1,0.83,0.32,1) end)
    b:SetScript("OnLeave",function(self)
        self:SetBackdropBorderColor(0.34,0.56,0.73,1)
    end)
    b:SetScript("OnClick",cb)
    return b
end
function GH:GetSupportDiagnostics()
    local cl=UnitClass and (select(2,UnitClass("player"))) or "Unknown"
    local level=UnitLevel and UnitLevel("player") or "?"
    return "Gear Hunter v"..tostring(self.version).." | WoW interface: 120100 | Class: "..tostring(cl).." | Level: "..tostring(level).." | Scan: "..tostring(self.journalStatus or "not started")
end
local function formatReleases()
    local parts={"WHAT'S NEW / UPDATE HISTORY", "Every release lists its changes and how to use the new feature.",""}
    for _,r in ipairs(GH.supportReleases) do
        parts[#parts+1]="v"..r.version.."  -  "..r.title
        for _,change in ipairs(r.items or {}) do parts[#parts+1]="  *  "..change end
        if r.how then parts[#parts+1]="HOW TO USE: "..r.how end
        parts[#parts+1]=""
    end
    return table.concat(parts,"\n")
end
local PAGES={
    {"HOME","HOME"},
    {"WHAT'S NEW","NEWS"},
    {"QUICK START","START"},
    {"FEATURE GUIDES","GUIDES"},
    {"TROUBLESHOOT","TROUBLE"},
    {"COMMANDS","COMMANDS"},
    {"REPORT ISSUE","SUPPORT"},
    {"ABOUT","ABOUT"},
}
local BODY={
    HOME=table.concat({
        "WELCOME TO GEAR HUNTER SUPPORT", "", 
        "This help window stays separate from the main Gear Hunter screen. Choose any topic on the left to view instructions without losing your place.","",
        "NEW IN THIS VERSION", "v"..GH.supportReleases[1].version..": "..GH.supportReleases[1].title..". See WHAT'S NEW.","",
        "START HERE", "1. Click QUICK START for your first gear scan.","2. Click WHAT'S NEW to see exactly what was added and how to use it.",
        "3. Click FEATURE GUIDES for all of Gear Hunter's major tools.",
        "4. If an item or map source is missing, check TROUBLESHOOT.","",
        "Information comes from WoW APIs, indexed Adventure Guide loot, and sources you've encountered. Gear Hunter cannot fetch Wowhead live inside the game."
    },"\n"),
    START=table.concat({
        "QUICK START - 5 MINUTES", "",
        "1. OPEN GEAR HUNTER", "Click its minimap button or type /gh. Click CHARACTER to view your live 3D character and equipped gear.","",
        "2. SCAN THE JOURNAL", "Press SCAN JOURNAL. The addon checks loot available to your character from supported Adventure Guide sources. Large scans can take time.","",
        "3. FIND BETTER GEAR", "Choose UPGRADES or SMART PICKS. Gear Hunter compares supported loot against your actual equipped item levels. It does not simulate best-in-slot damage or healing.","",
        "4. SEARCH ANY INDEXED GEAR", "Open GEAR SEARCH. Type a full or partial item name, an item ID, or paste an item link. Use INDEX ALL DUNGEONS / RAIDS to broaden the stored loot catalog.","",
        "5. CHOOSE A LOCATION", "Use Show Entrance or Show Boss when a reliable source is available. Unverified places are deliberately not pinned.","",
        "6. BUILD A HUNT LIST", "Add interesting items to HUNT LIST, mark them complete when you wish, and use PLAN FARM ROUTE to group stops.","",
        "7. EXPLORE TRANSMOG", "Go to TRANSMOG, choose a category and index appearances. Missing/Collected uses WoW's collection information where available."
    },"\n"),
    GUIDES=table.concat({
        "GEAR HUNTER FEATURE GUIDES", "",
        "CHARACTER & EQUIPMENT", "Open CHARACTER or /gh character. Drag the live player to rotate it. Click an equipment slot to see known upgrades.","",
        "UPGRADES & SMART PICKS", "Run SCAN JOURNAL. UPGRADES shows items higher than your equipped gear; SMART PICKS ranks known candidates. Neither guarantees a drop or best-in-slot stats.","",
        "MY GEAR & UPGRADE PLANNER", "Open MY GEAR, then the planner, or type /gh plan. Choose upgrade targets and priorities. For exact currency costs, visit an item-upgrade NPC and use Refresh Costs with an item selected.","",
        "GEAR SEARCH", "Open /gh search. Search the saved item index or scan Adventure Guide dungeons and raids. Vendor, quest, and crafting sources are captured when their game windows are open; use /gh capture.","",
        "BOSS LOOT & FAVORITES", "Open /gh bosses. Choose an indexed instance and boss to inspect loot. Favorite them with Save Instance / Save Boss and reopen with /gh favorites.","",
        "TRANSMOG HUNTER", "Open /gh mog. Index categories, browse missing or collected appearances, and keep a wishlist. Collection results depend on WoW data.","",
        "HUNT LIST & FARM ROUTE", "Open /gh hunt. Add desired gear, check off completed items, then open Plan Farm Route or /gh route. Routes group known stops; they do not calculate travel times.","",
        "WEEKLY FARM & ALTS", "Open /gh weekly to view lockouts reported for this character. Open /gh alts for the last saved gear and boss-progress snapshots of your other characters.","",
        "COLLECTION DASHBOARD", "Open /gh collection for your gear goals, appearance wishlist and last-seen alt information.","",
        "FARM SESSIONS", "Open /gh session. Start Session before farming; Finish Session afterward. The tracker records successful encounter events and your own loot events separately.","",
        "MAP NAVIGATION", "Show Entrance and Show Boss only work when the game or saved source data supplies a reliable location. LAST SEEN on vendors is a remembered observation, not a guarantee.","",
        "WHAT'S NEW", "Read each version's feature-specific instructions under What's New."
    },"\n"),
    TROUBLE=table.concat({
        "TROUBLESHOOTING", "",
        "NO GEAR APPEARS", "Click Scan Journal. Check source filters, your character level, and whether the item is available in the Blizzard Adventure Guide. For a broad search, use Gear Search > Index All Dungeons / Raids.","",
        "TRANSMOG RESULTS ARE EMPTY", "Select a category and index the collection. The UI can take time to populate the local appearance cache. Not every appearance is exposed to an addon.","",
        "MAP PIN IS MISSING OR WRONG", "Check that the item's dungeon, difficulty, boss and source match the Adventure Guide. Show Entrance and Show Boss have different purposes. Do not assume an unknown destination is accurate.","",
        "BOSS OR VENDOR HAS NO KNOWN SOURCE", "Visit the source in game or scan an Adventure Guide entry. Gear Hunter cannot connect to Wowhead in real time from inside WoW.","",
        "ALTS OR LOCKOUTS LOOK OUTDATED", "Log onto each character to update snapshots. Press Refresh Lockouts for the current character; saved lockouts are not a live check of offline characters.","",
        "ICONS OR ART LOOK OUTDATED", "Exit WoW fully before installing updates. Extract into _retail_/Interface/AddOns and allow overwriting. If files were renamed between versions, remove only the old GearHunter addon folder first; do NOT delete your WTF saved settings.","",
        "REPORT A PROBLEM", "Include your Gear Hunter version, the tab that fails, steps to reproduce it, and a screenshot if available. For addon errors, turn on WoW Lua error reporting or use an error-capturing addon. Gear Hunter does not automatically transmit diagnostics."
    },"\n"),
    COMMANDS=table.concat({
        "CHAT COMMANDS", "",
        "/gh                     Open Gear Hunter", "/gh support          Open this Support Center", "/gh whatsnew        Open release notes", "/gh report              Report an addon issue",
        "/gh character       Live character and equipment", "/gh scan               Scan Adventure Guide loot", "/gh gear                Equipped items", "/gh smart              Smart Picks", "/gh plan                Upgrade Planner",
        "/gh search             Gear Search", "/gh catalog           Index the broader Adventure Guide", "/gh capture           Capture open vendor, quest or profession sources",
        "/gh bosses           Boss Loot Hunter", "/gh favorites        Saved bosses and instances", "/gh mog               Transmog Hunter", "/gh hunt               Hunt List", "/gh route              Farm Route",
        "/gh weekly           Saved lockouts", "/gh alts                 Saved character snapshots", "/gh collection       Collection Dashboard", "/gh session          Farm Session Tracker",
        "/gh farmstart       Begin a farming session", "/gh farmstop        Finish a farming session", "/gh status             Scan and source status", "/gh scene              Character scene information", "/gh auto                Automatic scene background",
        "", "Most tools also have buttons on the main Gear Hunter interface."
    },"\n"),
    SUPPORT=table.concat({
        "REPORT AN ISSUE OR ASK FOR HELP", "",
        "If Gear Hunter behaves incorrectly, record which screen was open and what happened.","",
        "1. CHECK THE VERSION", "Look at the version shown on Gear Hunter's main window. The About page also provides copyable diagnostics.","",
        "2. RECORD WHAT HAPPENED", "Include the feature, the item or encounter, steps to reproduce, expected result, and actual result.","",
        "3. INCLUDE A SCREENSHOT", "A screenshot makes UI overlaps, disappearing icons, and misplaced pins much easier to investigate.","",
        "4. CHECK LUA ERRORS", "If possible, enable WoW Lua error reporting or use a trusted error-viewing addon and include the error text.","",
        "5. COPY THE REPORT DETAILS", "Use SELECT DIAGNOSTICS below, press Ctrl+C, and include the text with your report.","",
        "Gear Hunter does not automatically transmit bug reports or personal information."
    },"\n"),
    ABOUT=table.concat({
        "ABOUT GEAR HUNTER", "", "A community-oriented World of Warcraft gear and collection companion.","",
        "Gear Hunter is a fan-made addon. Not affiliated with, endorsed by, or sponsored by Blizzard Entertainment or Wowhead.","",
        "Gear data is subject to the game's available interfaces, item caches, and Adventure Guide coverage. Gear Hunter never claims to access Wowhead live inside WoW.","",
        "SUPPORT & UPDATES", "Release notes and guides are shipped with each addon ZIP. When the version changes, the top-right ? shows NEW until you view What's New.","",
        "LOCAL DATA", "Saved goals, snapshots, and bookmarks live in the WoW GearHunterDB saved variables. Uninstalling the addon folder does not normally remove your WoW WTF settings.","",
        "DIAGNOSTICS", "For a support report, use the selectable details field below and press Ctrl+C."
    },"\n"),
}
local function currentBody(page)
    if page=="NEWS" then return formatReleases() end
    return BODY[page] or BODY.HOME
end
local function scaleToScreen(frame)
    if not UIParent then return end
    local w,h=(NAV.frame or UIParent):GetWidth(),(NAV.frame or UIParent):GetHeight()
    if not w or not h or w<=0 or h<=0 then return end
    frame:SetScale(math.min(1.14,(w-65)/1080,(h-65)/740))
    frame:ClearAllPoints()
    frame:SetPoint("CENTER",NAV.frame or UIParent,"CENTER",0,0)
end
function GH:UpdateSupportNewBadge()
    local viewed=self.db and self.db.options and self.db.options.supportSeenVersion
    if self.supportNewBadge then self.supportNewBadge:SetShown(viewed~=self.version) end
end
function GH:ShowSupportPage(page)
    self.supportPage=page or self.supportPage or "HOME"
    if not self.supportFrame then return end
    local f=self.supportFrame
    for _,b in ipairs(self.supportNavButtons or {}) do
        local selected=b.page==self.supportPage
        b:SetBackdropColor(selected and 0.14 or 0.027,selected and 0.15 or 0.072,selected and 0.21 or 0.124,1)
        b:SetBackdropBorderColor(selected and 1 or 0.34,selected and 0.83 or 0.56,selected and 0.32 or 0.73,1)
    end
    local headings={HOME="SUPPORT CENTER",NEWS="WHAT'S NEW",START="GETTING STARTED",GUIDES="FEATURE GUIDES",TROUBLE="TROUBLESHOOTING",COMMANDS="SLASH COMMANDS",SUPPORT="REPORT AN ISSUE",ABOUT="ABOUT GEAR HUNTER"}
    self.supportHeading:SetText(headings[self.supportPage] or "SUPPORT CENTER")
    local showReport=self.supportPage=="SUPPORT" or self.supportPage=="ABOUT"
    self.supportLinkArea:SetShown(showReport)
    self.supportDiagnosticControls:SetShown(showReport)
    if showReport then self.supportDiagnosticText:SetText(self:GetSupportDiagnostics()) end
    -- Keep the report detail field below the help text on Report/About pages.
    self.supportScroll:ClearAllPoints()
    self.supportScroll:SetPoint("TOPLEFT",self.supportContentPanel,"TOPLEFT",17,-53)
    self.supportScroll:SetPoint("BOTTOMRIGHT",self.supportContentPanel,"BOTTOMRIGHT",-38,showReport and 146 or 21)
    self.supportBody:SetText(currentBody(self.supportPage))
    local bodyHeight=self.supportBody:GetStringHeight() or 400
    self.supportContent:SetHeight(math.max(bodyHeight+45,455))
    self.supportScroll:SetVerticalScroll(0)
    if self.supportPage=="NEWS" then
        if self.db and self.db.options then self.db.options.supportSeenVersion=self.version end
        self:UpdateSupportNewBadge()
    end
end
function GH:OpenSupportCenter(page)
    if not self.supportFrame then
        local ok,err=pcall(self.CreateSupportCenter,self)
        if not ok then
            if NAV.Log then NAV:Log("ERROR","Support Center: "..tostring(err)) end
            self:Print("Support Center could not be opened: "..tostring(err))
            return
        end
    end
    if not self.supportFrame then return end
    scaleToScreen(self.supportFrame)
    self.supportFrame:Show()
    self:ShowSupportPage(page or "HOME")
end
function GH:ToggleSupportCenter()
    if self.supportFrame and self.supportFrame:IsShown() then self.supportFrame:Hide()
    else self:OpenSupportCenter("HOME") end
end
function GH:CreateSupportCenter()
    if self.supportFrame then return end
    local f=CreateFrame("Frame","GearHunterNavigatorSupportFrame",NAV.frame,"BackdropTemplate")
    -- 0.5.6: start hidden so a failed build cannot leave a partial panel showing.
    f:Hide()
    f:SetSize(1080,740)
    f:SetPoint("CENTER",NAV.frame,"CENTER")
    f:SetFrameStrata("DIALOG");f:SetFrameLevel(40)
    f:SetClampedToScreen(true);f:SetMovable(false);f:EnableMouse(true)
    paint(f,0.012,0.030,0.057,0.99,{0.85,0.67,0.27,1})
    local glow=f:CreateTexture(nil,"BACKGROUND",nil,-3)
    glow:SetTexture(ROOT.."ReferenceBlueGlow.tga")
    glow:SetPoint("TOPLEFT",f,"TOPLEFT",-14,14)
    glow:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",14,-14)
    glow:SetBlendMode("ADD");glow:SetVertexColor(0.40,0.65,1,0.78)
    local crest=f:CreateTexture(nil,"ARTWORK")
    crest:SetTexture(ROOT.."MidnightCorner.tga")
    crest:SetSize(75,75);crest:SetPoint("TOPLEFT",f,"TOPLEFT",5,-1)
    local heading=text(f,"GEAR HUNTER  |  SUPPORT CENTER","GameFontNormalLarge")
    heading:SetPoint("TOPLEFT",f,"TOPLEFT",90,-24)
    heading:SetTextColor(unpack(COLORS.gold));heading:SetWidth(750)
    self.supportVersion=text(f,"v"..tostring(self.version),"GameFontNormalSmall")
    self.supportVersion:SetPoint("TOPLEFT",f,"TOPLEFT",94,-49)
    self.supportVersion:SetTextColor(unpack(COLORS.blue))
    makeButton(f,"X",1024,-22,35,32,function() f:Hide() end)
    local divider=f:CreateTexture(nil,"ARTWORK")
    divider:SetColorTexture(0.88,0.68,0.26,0.92)
    divider:SetPoint("TOPLEFT",f,"TOPLEFT",23,-89);divider:SetSize(1033,2)
    local nav=CreateFrame("Frame",nil,f,"BackdropTemplate")
    nav:SetPoint("TOPLEFT",f,"TOPLEFT",21,-106);nav:SetSize(226,607)
    paint(nav,0.016,0.041,0.075,0.98,{0.35,0.49,0.72,1})
    self.supportNavButtons={}
    for i,entry in ipairs(PAGES) do
        local b=makeButton(nav,entry[1],10,-13-(i-1)*56,206,47,function() GH:ShowSupportPage(entry[2]) end)
        b.page=entry[2]
        b.text:SetJustifyH("LEFT")
        b.text:ClearAllPoints();b.text:SetPoint("LEFT",b,"LEFT",13,0)
        self.supportNavButtons[#self.supportNavButtons+1]=b
    end
    local navFooter=text(nav,"Find  |  Upgrade  |  Navigate","GameFontNormalSmall")
    navFooter:SetPoint("BOTTOM",nav,"BOTTOM",0,18)
    navFooter:SetTextColor(unpack(COLORS.blue))
    local content=CreateFrame("Frame",nil,f,"BackdropTemplate")
    content:SetPoint("TOPLEFT",f,"TOPLEFT",260,-106)
    content:SetSize(796,607)
    paint(content,0.018,0.041,0.076,0.97,{0.46,0.51,0.55,1})
    self.supportContentPanel=content
    self.supportHeading=text(content,"SUPPORT CENTER","GameFontNormalLarge")
    self.supportHeading:SetPoint("TOPLEFT",content,"TOPLEFT",19,-13)
    self.supportHeading:SetTextColor(unpack(COLORS.gold))
    local scroll=CreateFrame("ScrollFrame","GearHunterSupportTextScroll",content,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",content,"TOPLEFT",17,-53)
    scroll:SetPoint("BOTTOMRIGHT",content,"BOTTOMRIGHT",-38,21)
    scroll:EnableMouseWheel(true)
    local child=CreateFrame("Frame",nil,scroll)
    child:SetWidth(716);child:SetHeight(500)
    scroll:SetScrollChild(child)
    local body=text(child,"","GameFontHighlight")
    body:SetPoint("TOPLEFT",child,"TOPLEFT",1,-8)
    body:SetWidth(706);body:SetJustifyH("LEFT");body:SetJustifyV("TOP")
    body:SetWordWrap(true);body:SetTextColor(0.88,0.93,0.99,1)
    self.supportScroll=scroll
    self.supportContent=child
    self.supportBody=body
    local linkArea=CreateFrame("Frame",nil,content,"BackdropTemplate")
    linkArea:SetPoint("BOTTOMLEFT",content,"BOTTOMLEFT",8,8)
    linkArea:SetSize(780,118)
    paint(linkArea,0.025,0.066,0.115,1,{0.44,0.63,0.77,1})
    linkArea:Hide()
    self.supportLinkArea=linkArea
    -- Report details are selectable, but never transmitted by the addon.
    local diagnostic=CreateFrame("Frame",nil,linkArea)
    diagnostic:SetAllPoints(linkArea);self.supportDiagnosticControls=diagnostic
    local dl=text(diagnostic,"SELECTABLE REPORT DETAILS","GameFontNormalSmall")
    dl:SetPoint("TOPLEFT",diagnostic,"TOPLEFT",10,-10);dl:SetTextColor(unpack(COLORS.gold))
    local dfield=CreateFrame("EditBox",nil,diagnostic,"InputBoxTemplate")
    dfield:SetPoint("TOPLEFT",diagnostic,"TOPLEFT",15,-36);dfield:SetSize(725,28)
    dfield:SetAutoFocus(false);dfield:SetMaxLetters(650)
    dfield:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    self.supportDiagnosticText=dfield
    makeButton(diagnostic,"SELECT DIAGNOSTICS",12,-76,215,29,function()
        dfield:SetText(GH:GetSupportDiagnostics());dfield:SetFocus();dfield:HighlightText()
    end)
    local extra=text(diagnostic,"Ctrl+C to copy; paste into a bug report.","GameFontNormalSmall")
    extra:SetPoint("TOPLEFT",diagnostic,"TOPLEFT",250,-84)
    extra:SetTextColor(unpack(COLORS.blue))
    self.supportFrame=f
    -- Navigator is the only special frame.
    local watch=CreateFrame("Frame",nil,NAV.frame)
    watch:RegisterEvent("DISPLAY_SIZE_CHANGED");watch:RegisterEvent("UI_SCALE_CHANGED")
    watch:SetScript("OnEvent",function() if f:IsShown() then scaleToScreen(f) end end)
    f:Hide()
    self:ShowSupportPage("HOME")
end
