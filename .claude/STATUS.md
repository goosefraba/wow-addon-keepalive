# KeepAlive 0.23.2 · 19 December 2026

The user tested 0.22.0 in WoW and reported that it seemed to work well. The specific raid and sharing scenarios below remain unconfirmed. Version 0.22.1 shows the loaded TOC version above the settings tabs and uses the same label for `/keepalive status`. It also shortens the receive option's explanation to fit the row.

Target the WoW Forever release client only, in `_forever_\Interface\AddOns\KeepAlive`. The 0.22.0 rollback copy is in `D:\development\keepalive-backups\20261219-214824\installed`. The previous 0.21.0 source is in `.claude/work/v210`. The backups exclude SavedVariables.

## Current build

- Version 0.23.2 addresses a party screenshot where Wild Growth showed 108 on injured members but no visible forecast. The screenshot does not establish which client restriction or layout condition caused it. Wild Growth now starts at the health edge. Its forecast follows the remaining estimated ticks. The thin line and the icon use the same amounts.
- Rejuvenation and Regrowth retain their entire pending Bloom until the aura ends. Gold marks the final heals at the end of the combined forecast. Healing to come → Show Bloom separately defaults on and changes the color only. This is separate from the optional three-second countdown ring in Healing tools.
- The bar clips at full health. Thin lines can still show pending healing there. If a duration cannot be used for tick estimates, the affected spell falls back to a time-based display. Check `/keepalive status` for "simple timers". The tick path still needs in-game testing. Wild Growth's exact taper is an estimate.
- The 0.23.1 rollback is `D:\development\keepalive-backups\20261219-231034`. The 0.23.0 backup is `D:\development\keepalive-backups\20261219-224821`. The 0.23.1 change moved hidden maximum HP scaling into native bars, including first layout.
- The 0.22.1 rollback is `D:\development\keepalive-backups\20261219-222604` on the gaming PC. The `source` and `installed` subfolders exclude SavedVariables.
- In `/keepalive`, Healing tools has independent switches for known dispels, hit fading, incoming casts from others, personal HoT dots, the three-second Bloom cue and Swiftmend eligibility. All start off. Click to cast controls the dispel bindings too.
- Priority has separate switches for the movable timer panel and stars. Both start off. The tank filter defaults on when either is enabled. Pin up to four group targets. No group assignments.
- Fight review defaults on, separately for deaths and mana. Open a new local group fight under My healing. Notes are limited to the newest 60 fights, 12 deaths per fight and 30 events per death. Turning a review off hides old notes and stops that collection. Shared codes exclude them. Ambiguous or resumed meter pulls omit review data.
- Death practice uses the last available 15 seconds of matching replay data with fresh health and mana. The window cannot submit a run. Hit times come from unit events. Damage sizes, expected HoT expiry and early refresh loss are estimates. Mana efficiency uses supported spells with readable costs. Potential unused Innervate is flagged only when observed ready at low ending mana.
- A player leaving triggered a forbidden SetWidth on a healing sizer in 0.22.1. Version 0.23.0 hid the entire forecast on a single refusal. Version 0.23.1 removes the live resize and handles each estimate independently.

## What changed

- **0.20.0** added group history filters by place, kind, boss and trash. Unclassified history stays out of trash. All places includes unnamed locations.
- **0.21.0** added raid panels, sample raids and [Wild Growth](https://www.wowhead.com/forever/spell%3D408120/wild-growth) for the target's group. The layout supports [10 and 20 players](https://worldofwarcraft.blizzard.com/en-us/news/24303862/world-of-warcraft-forever-whats-next), then falls back to your own party. A changed roster covers stale strips until secure buttons can be rebound. A panel that becomes yours regains full opacity.
- **0.22.0** lets you reopen earlier trial cards, copy codes, practice reconstructed group fights, share them and watch returned runs. The dashboard hides during play. Every player is reachable on the damage pages. Friends show the sender. Pasted codes offer Copy result. Incomplete damage, simulated timing and partial recordings are labelled.
- Rapid pulls keep separate recordings and outcomes. Ambiguous sessions stay unclassified. Late encounter results settle before sharing. Exact identities take priority over class. Readiness requires the right group. The coach conserves mana when other healers can cover a small gap. A saved run must reproduce its score. Oversize recordings and click logs fail visibly. Group sends stop after roster changes. Turning reception off clears pending traffic.

## Offline evidence

The Lua 5.1 suite passed 151 of 151 tests, including 1280×720, 1366×768 and 1920×1080. The earlier failure used a 100×40 mock screen. The disposable mutation suite caught 30 of 30 faults. All 320 old trial cases matched 0.21.0. Both 60-seed bot runs completed. All 240 synthetic replay runs verified. The renderer produced 55 views. Healing to come was inspected for the new switch and version. The fight pages, sender list, earlier and real result cards, and raid replay were inspected. The Copy code button moved clear of the score.

See CLAUDE.md for the test and install commands. Commit or push only when asked: a new version on `main` is released at once.

## Still needs WoW

Run `/reload` if the client was open. Check that the top left of `/keepalive` and `/keepalive status` both show v0.23.2. Restart if the client still shows the previous version.

1. In a party and raid, check whether other members generate UNIT_COMBAT wounds. Compare timing and damage totals. Try a boss kill after your death, then a quick trash pull.
2. Cast Wild Growth with both mouse buttons on different groups. Switch raid members during combat. Confirm stale strips stop accepting clicks, recover after combat and produce no blocked-action errors.
3. With a second player on the same version, exchange a fight and a result. Compare the watched score. Repeat by pasting a code, changing groups during delivery and disabling reception.

4. With Healing to come → Lighter stretch on, cast Wild Growth alone on an injured party member. Check that the stretch starts at current HP and shrinks in steps down to the last tick. Add Rejuvenation and Regrowth. Gold should stay at full estimated Bloom size until each expires, clipped by missing HP. Turn off Show Bloom separately and compare the total. Repeat the party departure that triggered Heal.lua. Check `/keepalive status` for errors or fallback.
5. Turn each new live tool on separately. Check a curse and poison, casts from a second healer, your HoTs beside another druid's, the gold ring just before Bloom, and the prerequisite icon. Check the separate priority panel, stars, pins, Shift-drag, raid changes and the normal click toggle.
6. Review a new local fight with a death. Compare the observed timeline to what happened, practice its last seconds and confirm the full replay record stays untouched. Check mana against a second pull of the same boss. Repeat with reviews switched off.
