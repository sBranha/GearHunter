# Gear Hunter Navigator v0.5.7

Fixes from an in-game test on a level 90 Vengeance Demon Hunter.

- Upgrade Planner no longer marks every item "At Cap". WoW can report a max item level of 0; the planner now uses upgrade ranks (for example "5 RANKS LEFT" for Hero 1/6).
- My Gear no longer labels your equipped items "Unverified source" and shows the upgrade track and rank.
- Gear Hunter starts the Adventure Guide scan by itself the first time it opens, so Upgrades, Best in Slot and What to Farm are no longer empty.
- Navigator's Gear page shows dungeon and raid upgrades when your bags have none, and labels them "UPGRADE" instead of "EQUIP NOW".
- Placeholder mounts ("[PH]" / "(PH)") are never suggested on the Dashboard, Mounts page or Help panel.
- Fixed the world map pin error (Blizzard_MapCanvas assertion) logged on every load.
- What to Farm now shows the easiest real upgrade per slot (different from Best in Slot).
- Upgrade Route lists every upgrade grouped by destination, busiest destination first.
- Item level gains are re-read once WoW has the item cached, so they match the tooltip.
- Hunt List shows real item names instead of "Item #1234".
- Gear Search shows the difficulty of each result.
- The bottom list row is no longer covered by the scan bar.

New:
- Quests: "I'M STUCK - SHOW ME WHERE" tracks the quest and drops a map pin with the on-screen arrow at the objective (or Blizzard's next routing point when it's on another continent), and opens the map there.
- Mounts: SET WAYPOINT now pins the dungeon/raid entrance or zone named in the Mount Journal when no exact coordinates are known.
- Weekly lockouts: bosses you already killed this week are marked "KILLED THIS WEEK" and skipped on Smart Picks, Tonight, What to Farm and Upgrade Route until reset.
- Rares for every expansion: about 4,900 rare spawn points across 150 zones (Classic through Midnight) now show on the world map and the Map page, including Legion, Shadowlands, Draenor and the new Quel'Thalas zones.

# Gear Hunter Navigator v0.5.5

- Improved achievement loading with guarded WoW API calls.
- Improved earned/incomplete status checks, including supported account-wide completion state.
- Search by achievement name or ID and filter by achievement category.
- Safer achievement criteria/progress display for missing records.
- Toggle tracking or untracking with Blizzard APIs where available.
- Refresh achievement data on earned, criteria update, and login events.
- Retains the v0.5.3 working map-art rendering, rare locations, and all previous artwork.

The addon is statically packaged by GitHub Actions. In-game behavior must be verified inside WoW.
