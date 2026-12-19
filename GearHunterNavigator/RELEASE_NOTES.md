# Gear Hunter Navigator v0.5.6

Bug-fix release built on v0.5.5. Saved settings, goals and visit history are unchanged; no data migration.

- Navigator window: it stays hidden while it is built. If building fails, the partial window is removed, the error is printed and logged, and /ghnav tries again. This fixes a blank full-screen window that could not be closed with its X button.
- A failed refresh no longer leaves every later refresh skipped (which showed blank pages until /reload).
- If the Gear Hunter page fails to load, Navigator opens Diagnostics with the error instead of hiding its own content. The Support Center no longer leaves a partial panel on screen.
- Achievements: tracking uses WoW's current C_ContentTracking system (the older functions were removed in WoW 10.1.5). All steps of achievement series are listed. Categories are labelled "Parent > Child". Progress updates refresh the details after a short delay instead of rescanning every achievement.
- Gear Hunter's SHOW ON WORLD MAP and OPEN ADVENTURE GUIDE now hide all of Navigator and bring it back on the same page when the map or guide closes. Before, only the Gear Hunter page was hidden, leaving an empty framed window over the map with no way back.
- Hide Visited is saved and shared between the world map and Navigator's Map page.
- Map preview: pins follow parent-map art when a zone has no art of its own, and no longer stay on the Mounts and Leveling previews.
- World map pins: the pin templates no longer inherit Blizzard's MapCanvasPinTemplate, which is not loaded when the addon loads and caused "Couldn't find inherited node: MapCanvasPinTemplate" (present since earlier versions). Pins also respond to clicks.
- Item data bursts and gear-set swaps now refresh the Gear and Character pages once. Items that fail to load are not requested again on every refresh.
- Only one Encounter Journal scan runs at a time; the Gear page scan and Gear Hunter's scan no longer change the journal's selection under each other.
- Tracking a quest from the Quests page now updates the Smart Tracker focus and adds the quest to the objective tracker.
- Observed gear sources record the player's map position again.
- Item, icon, count and merchant lookups fall back to C_Item / C_MerchantFrame on clients without the old global functions.
- Version labels now show the TOC version; Navigator appears in the addon compartment menu.
- Text shortening no longer splits accented characters.

Known limitation: bundled rare locations are still matched by English zone names, so non-English clients show few of them. Fixing this needs the source data keyed by map ID.

In-game behavior must be verified inside WoW.

# Gear Hunter Navigator v0.5.5 (historical)

- Improved achievement loading with guarded WoW API calls.
- Improved earned/incomplete status checks, including supported account-wide completion state.
- Search by achievement name or ID and filter by achievement category.
- Safer achievement criteria/progress display for missing records.
- Toggle tracking or untracking with Blizzard APIs where available. (Correction: on current Retail these APIs were not available, so tracking did not work until v0.5.6.)
- Refresh achievement data on earned, criteria update, and login events.
- Retains the v0.5.3 working map-art rendering, rare locations, and all previous artwork.

The addon is statically packaged by GitHub Actions. In-game behavior must be verified inside WoW.
