# KeepAlive

KeepAlive is a standalone druid healer addon for WoW Forever (Interface 16001). It highlights injured players and missing HoTs in parties and raids. The same layout is used for healing practice. Development lives in its own local Git repository on the gaming PC. Check `git status` before editing. The pre-Git snapshot in `.claude/work/v210` stays outside the index.

- `UI.lua`: the look all windows share: window, panel, button, switch, slider (`ns.UI`)
- `Themes.lua`: color themes (`ns.THEMES`), bar styles, helpers that paint a bar
- `KeepAlive.lua`: settings, overlay, click buttons, sample party (edit mode), commands, events
- `Move.lua`: moving panels with SHIFT, also in combat; the lock
- `Party.lua`: our own player panels, and what is written on them (`Face`, shared with edit mode)
- `Heal.lua`: estimates of the healing a HoT still has to give, and the stretch on the health bar
- `Bar.lua`: group bar (Wild Growth, Tranquility, Swiftmend, Innervate, your mana) with one light per party member
- `Raid.lua` groups raid panels and binds Wild Growth strips.
- `Tools.lua` draws optional dispel slots, other healers' casts, hit markers and HoT cues. `Priority.lua` manages the separate panel, pins and stars.
- `Review.lua` keeps local notes for up to 60 group fights. `ReviewPage.lua` shows death timelines, practice windows and mana estimates.
- `Record.lua` collects hit times, group identities and meter totals.
- `Replay.lua` encodes and decodes fights and clicks, rebuilds damage, and checks scores.
- `Share.lua` handles pasted codes, group messages, whispers, the inbox and saved runs.
- `Fights.lua` lists and filters fights. `Fight.lua` shows one fight, damage pages and results.
- `Count.lua`: counts your real casts, Blooms and healing per spell (`KeepAliveDB.stats`)
- `Dashboard.lua`: "My healing", the window with your real healing: rank, days, spells, records, fights
- `Edit.lua`: the box at the top of the screen in edit mode
- `Trial.lua`: healer trial without any frames: fight script, rules, coach (`Advise`), score
- `TrialMenu.lua`: menu of the trial: fights, stats of earlier tries, what you cast, spell guide
- `TrialCard.lua`: result card and sharing; "Screenshot" hides the buttons and shows the fight code instead
- `TrialWindow.lua`: the trial window and the fight on screen
- `Minimap.lua`: minimap icon (left click: on/off, edit mode, settings, trials; right click on/off; drag to move)
- `Options.lua`: settings window, generated from `PAGES` (pages of cards); `calm` options may change in combat, `needs` dims a row

Called HotWatch until 0.6.0 (folder, `HotWatchDB`, `/hotwatch`); the old command still works.

## How it works

Health and auras are secret in combat, so nothing is read or compared:

- **Hurt**: step curves (`C_CurveUtil`) evaluated by the client through
  `UnitHealthPercent(unit, true, curve)`; the secret result goes straight into `SetAlpha` /
  `SetVertexColor`. The curve is 0 below `DEAD_EDGE`, so dead players show nothing.
- **HoT missing**: the red marker is always there, drawn *under* an aura slot
  (`AuraContainer` + `CustomAuraContainerTemplate`, `AddAuraSlot` with `includeSpellIDs`). The
  opaque HoT icon covers it. There is no "is missing" test anywhere.
- One host per unit token, created at login and never re-parented. `Place()` (ticker, 0.3 s)
  anchors it to whichever visible party button has that unit: our own panels (`db.party`, the default), or
  with them switched off EllesmereUI, then Blizzard.
- **Own player panels** (`Party.lua`): `SecureUnitButtonTemplate` per unit token, shown by `RegisterUnitWatch`, so
  joining in combat works. While `db.party` is on, `Candidates()` lists only them, also when they are hidden.
  Everything that changes in combat sits on `panel.art`. The names of secret players go straight into `SetText`.
  They show no debuffs. The sample party of edit mode is their stand-in: same key `partyPos`, same size.
- **Click to cast**: separate `SecureActionButtonTemplate` buttons *parented to the party button*
  with `useparent-unit`, so the unit follows the frame even when a header is reordered in combat.
  `SyncClicks()` builds/places them out of combat only (signature per set, retried by the ticker).
  They are never children of, or anchored to, a host: that would make the host protected and
  `Place()` could no longer move it in combat.
- **Right clicks** keep the overlay small: Swiftmend sits on the Rejuvenation and Regrowth icons, the cheap
  Healing Touch rank on the Healing Touch icon (`RightClick()`, attributes `type2`/`spell2`, by spell ID).
  `type2` must be `""` when there is nothing to cast, otherwise the right click falls back to the left
  spell; the click is then passed through so the party frame menu still opens.
- `HOTS` (three HoTs) vs `SPELLS` (HOTS plus Healing Touch, `direct = true`): anything about auras, lines or
  the stretch loops over `HOTS`.
- Swiftmend on Forever (Dec 2026): needs your own Rejuvenation or Regrowth, does not consume it, 15 s cooldown.
- **Mana**: `UnitPower()` and `UnitPowerPercent()` may be secret; they go straight into `SetValue` / `SetFormattedText`.
  `FitMana()` measures the widest possible text instead of the real one and shrinks or shortens it to fit the bar.
- **Healing left**: the remaining time is secret, so `ns.TextOptions()` builds a
  `NumericRuleFormatter` with one breakpoint per tick ("3 to 6 seconds left" = literal text) and the
  client picks the line. Amounts = rank total + bonus healing, times Genesis / Gift of Nature /
  Improved Rejuvenation, plus Spirit for Bloom; Nature's Splendor adds ticks. Numbers are read and
  rebound out of combat only. Rank totals and coefficients came from talentsforever.com (client
  build 70755): check them after balance patches. Wild Growth's taper is a guess. The sum over several
  HoTs cannot be shown: which ones are up is secret.
- **Healing forecast** in `Heal.lua` uses one plan for the number, thin line and health bar.
  `SetDurationBar` binds a native timer in the aura button creation callback. Keep the opaque
  object from `GetTimerDuration()`. Forever updates it on assignment, refresh and clear.
  Feed `EvaluateRemainingDuration` results directly into status bars. No reading, comparing
  or logging secret results in Lua. The step curves use remaining ticks, including Wild Growth's
  estimated taper. Rejuvenation and Regrowth keep their full Bloom until expiry.
- **Thin lines** use estimated remaining HP as the value and `UnitHealthMax(unit)` directly as
  the maximum, even when it is hidden. A separate transparent ruler sizes a backup time bar.
- **Health bar** uses addon-owned fills in this order, clipped to missing health. Wild Growth
  starts at the native health edge, followed by Rejuvenation, Regrowth and both final Blooms.
  `splitBloom` only changes their color. A separate aura source per spell covers hidden icons.
  If a duration cannot drive curves, that spell falls back to native timers. Look for "simple
  timers" in `/keepalive status`. A timer cannot show tick weights or a separate final heal.
  The live clock binding still needs confirmation on the installed client.
- **Safe layout** keeps the overlay unprotected and uses `DisableUntrustedLayoutScriptsTemplate`
  for linked frames. Size a live sizer to SPAN before linking. Never resize it after linking.
  The invisible ruler takes `fullHeal * healthBarLength / SPAN` and the native maximum HP.
  The visible bar scales its fill by the remaining share from the curve. Do not read the fill's
  size. Retry refused spells individually and refresh even a hidden maximum on roster and
  `UNIT_MAXHEALTH` changes. Verify reversed and vertical bars and different effective scales.
- **Opt-in live tools** use the [Forever client API](https://github.com/reckhou/WoWBlzCode/tree/main/index/Forever).
  `HARMFUL|RAID` and `includeDispelTypes` drive the curse and poison indicators. The secure buttons
  never change based on a debuff. Check the known ranks of [Remove Curse](https://www.wowhead.com/forever/spell%3D2782/remove-curse),
  [Abolish Poison](https://www.wowhead.com/forever/spell%3D2893/abolish-poison) and [Cure Poison](https://www.wowhead.com/forever/spell%3D8946/cure-poison).
  Pass result three of `GetIncomingHeals()` directly to a clipped bar. Never subtract secret values.
  Additional `HELPFUL|PLAYER` slots handle ownership, [Bloom](https://www.wowhead.com/forever/spell%3D1328621/bloom)
  and the [Swiftmend](https://www.wowhead.com/forever/spell%3D18562/swiftmend) prerequisite independently of the main caster filter.
- **Priority** uses at most four explicit GUID pins and two tank roles in the displayed roster. Each secure
  row stays bound to its token. Cover stale rows until combat ends. Stars are local textures only.
- **Review** attaches local data to an unambiguous meter pull. Avoid attributing a resumed meter session
  to a single pull. Keep review data out of share codes. Death practice uses a fresh, unscored replay
  window. The order map in Replay.Build links a local death to the correct anonymous player.
  HPM uses meter healing for spells with known costs. Early HoT refresh estimates are proportional to
  remaining duration. A potential unused Innervate requires a readable ready state and low ending mana.
- **Alone there are no party frames**, so the icons have nothing to sit on; `WhyEmpty()` says so. The group bar
  has a place of its own then (`barAlone`), and edit mode shows everything with a sample party.
- **Edit mode** (`ns.ShowEdit`, `/keepalive edit`, also `test`): the sample party plus a stand-in for the group
  bar. `SyncBar()` hides the real (protected) bar meanwhile and puts the stand-in at its place; dragging it
  writes the same `barPos`. It ends in `PLAYER_REGEN_DISABLED`, the last moment the real bar can be shown.
- **Group bar**: its lights are `SetAlpha(UnitHealthPercent(...))`, so "how many are hurt" is seen,
  never counted. The bar is protected; what changes in combat sits on `button.art`.
- **Healer trial**: a fight is built from its code ("2-48213") with its own random numbers and runs in
  fixed 0.1 s steps, so a code gives everyone the same fight. Any change to the rules, the script or the
  order of `random()` calls changes the fights behind existing codes: mention it when releasing. Scores
  are not cheat-proof. After balance changes run `python .claude/tests/bots.py`: following the coach
  should reach S, "tops everyone up" must stay clearly below it, random clicks and idling near D.
- **Nature's Splendor** (+3 s Rejuvenation, +6 s Regrowth): `ns.ExtraTime(key)` is the only place that asks for it. Edit mode
  uses `demoTimes`, a fight of your own in the trial starts with the long HoTs and its code ends in "N"
  ("2-48213N"); a code always decides the HoTs itself, so both players get the same fight. Check balance with `bots.py 60 N`.
- **Clicks in the trial are never refused** for being early or a poor choice: a click while busy becomes
  `game.queue` (latest wins), `Judge()` only lowers the score. Refused only: dead, out of range, cooldown, mana,
  Swiftmend without a HoT. `Trial.Cancel()` (Escape, moving, cast bar) also takes back what the cast
  counted for: choice, reaction (`episode.by`), foresight (`event.by`) and its note.
- Innervate in the trial: half of the maximum mana over 20 s (until 0.16 five times the regeneration, which was less than
  casting costs, so it looked broken). Forever's real numbers were not found (Dec 2026). It is the only queued spell a
  later click does not replace (`queue.after`).
- **Meltdown** (`hopeless`, with `ramp` and `rush`) cannot be won: the result is the seconds survived (`result.total`,
  `trialBest[4]`). Its tries are in `trialHistory` like all others, but seconds and points do not mix: `Trial.Summary()` without a
  level and `Trial.Totals()` leave them out, only its own tab in My stats shows them. `bots.py` shows seconds there; the coach
  must not reach the end.
- A wipe (Tank or you dead, or three players) is counted at once (`FinishFight`), but the fight stays on screen for
  `WIPE_PAUSE` seconds before the card, otherwise nobody sees who died.
- **Menu**: fights are listed from `Trial.LEVELS`; a new `group` name starts a new heading (meant for boss
  fights later). Append only, the position is part of the fight code. More than about five fights need scrolling.
  Finished tries go to `KeepAliveDB.trialHistory` (newest 300, never with hints), read through `Trial.CleanHistory`.
- **Statistics of real play** (`Count.lua`): your own casts are never secret. The target comes from
  `UNIT_SPELLCAST_SENT` (its name can be secret) or from the click on our own icon (`PreClick`). Blooms are
  worked out: a HoT not renewed within its duration has bloomed; dead targets and roster changes drop it.
  Healing per spell is read from `C_DamageMeter` one second after a fight (secret in combat); sessions that
  existed at login are ignored, they were counted before the `/reload`. Bloom is recognized by its English name.
- **My healing** keeps 1,000 group fights in `stats.fights`. Filter by kind, place, boss or trash. A missing kind can be inferred from another fight at that place. Missing boss flags in old history are unknown. Only an explicit false means trash. All places includes unnamed locations. The ticker watches deaths across the roster. A session can grow, so count healing deltas. Keep each pull's location, group state, deaths, encounter and recording together until a quiet meter read. Match by ascending session ID, including zero-healing sessions. When counts disagree, leave the records unclassified. Wait for a late boss outcome before exposing the code. Records per second need 20 seconds.
- **Raids** use one block per group for up to 20 players. Larger raids show your party. Settings include a Raids page and `/keepalive edit 10` and `/keepalive edit 20` show samples. [Wild Growth](https://www.wowhead.com/forever/spell%3D408120/wild-growth) heals the target's party. Left and right clicks try living members in opposite orders. When membership changes, cover stale strips until the secure bindings can be refreshed outside combat. [Blizzard's preview](https://worldofwarcraft.blizzard.com/en-us/news/24303862/world-of-warcraft-forever-whats-next) describes the 10-player Barrow Deeps challenge and 20-player Hyjal Summit.
- **Earlier trials** reopen the saved result card from My stats. A separate action replays it. The list and card both copy the trial code.
- **Reconstructions** use observed `UNIT_COMBAT` wound timing plus end-of-pull damage totals, anonymized players, scaled health and mana, and estimated healing by others. Missing hit times are distributed. Ambiguous damage or partial timelines are marked. The code is a practice scenario. It cannot reproduce the actual choices of other players. Recordings cover 2 to 20 players and 15 to 600 seconds. A fight keeps up to 12,000 raw hits and 2,000 merged hits. Oversize recordings are refused. Up to 100 recent fights keep a code, with preference for bosses.
- **Sharing** uses `KA1` for fights and `KR1` for click logs. Increment `RULES` in `Replay.lua` whenever trial rules, scoring or replay behavior change. It is now 2. A scored run must replay from its full click log before saving. Keep at most 2,200 clicks and eight results per fight. A paste has no recipient. Return a result by copying it. A direct message keeps the original address separate from the sender label. Reception accepts group messages and direct whispers from any player when enabled. Opting out discards pending messages. Group sends stop when the roster changes. The inbox keeps 30 fights and at most ten from each sender.
- **Colors**: every bar color is a `color...` setting; a theme (`ns.UseTheme`) only fills in all ten and switches class
  colors off. The first theme must equal `DEFAULTS`, and a new color setting needs a value in every theme (tests check
  both). Bars that are no status bars go through `ns.PaintFill()`. The HoT lines belong to aura buttons: recolored out
  of combat only. The windows keep their own green look (`UI.lua`). `partyColor = "green"` means "one color".
- **Smooth bars**: simulated fights move in 0.1 s steps, `ns.GlideSimRow()` moves the bars on every frame.
- **Out of range**: `UnitInRange()` is always secret, so everything goes through `SetAlphaFromBoolean`: the panel
  (`partyFar`), markers and lights (`far`) and the symbol (`host.sign`, `farSign`). The symbol hangs on the host, so it
  stays bright and works on foreign party frames too; dead and offline players have no visible host and no symbol.
- **Moving** (`Move.lua`): while SHIFT is down a handle frame covers each panel; with a label it also gets a tab, with
  `drag` parts a plain drag works (edit mode, also while locked). In combat a protected panel (`secure`) is moved by a
  secure snippet on `handle.grip`: `SetPoint("BOTTOMLEFT", "$cursor", ...)` on mouse up; until then only an outline follows.
  Such a panel must be a `SecureFrameTemplate`: frame references need an explicitly protected frame. `db.locked` works
  through the state driver of the grip, so a change during combat counts from the end of the fight.
- **Stand-in rows** (`CreateSimRow`, `simHosts`) are shared by edit mode and the trial;
  `demo.everything` shows all spells and click buttons whatever the settings say.
- **Sample party**: four demo hosts without a unit (`host.demo`, simulated health and HoTs, plain
  buttons) and one row with the real aura slots and real protected buttons on `player`.

## Traps

- Slots and click buttons share `PlaceSlot()`. Anything that changes the layout must be refused or
  deferred in combat (`NOT_IN_COMBAT`, `LayoutAll`), or a click casts the wrong HoT.
- The dim "ghost" icon is always shown while clicking is on: visibility cannot depend on health.
- Wild Growth has an icon and click button per player but no red marker (no `curves.wild`).
- New files in the TOC: on 2026-12-18 a running client loaded a whole new addon folder without a restart (after a
  relog or `/reload`, not known which). `Complete()` still tells the user when files are missing.
- Aura buttons may only be touched inside `initializeFrame`; never put scripts on them.
- Never fade the HoT icon (e.g. by range): the marker would shine through. Range alpha is on
  `slot.range`, a parent of the marker only.
- `party1` can become another player without the container noticing: `GROUP_ROSTER_UPDATE` must
  call `UpdateAllAuras()`.
- Spell ID filters are allowed for helpful auras on group members, not on arbitrary units
  (`AuraContainerUtil.CanApplyIdentityCandidateFilters`).
- Not possible on this client: sorting by health, sounds on low health, overheal maths.

## Testing

From this folder with Python, lupa (Lua 5.1) and Pillow for drawings, run the following.

```text
python .claude/tests/run.py
python .claude/tests/mutations.py
python .claude/tests/replays.py
python .claude/tests/bots.py
python .claude/tests/bots.py 60 N
python .claude/work/same.py .claude/work/v210 .
python .claude/tests/draw.py ../KeepAlive-shots --native
```

The strict mock rejects secret value misuse and protected changes in combat. The fault tests mutate disposable copies. Drawings use placeholder fonts and icons. Test real events and secure clicks in WoW.

Run `bash .claude/work/install.sh` in Git Bash on the PC to mirror the source into the Forever release client and verify the TOC files by SHA-256. Close the game or run `/reload` afterwards. Restart it if it cannot see new files. Keep SavedVariables separate.

## Releasing

One push releases. `.github/workflows/release.yml` checks every push (`.github/release.py` and all tests); when the version in
the TOC is new on `main`, it tags the commit, creates the GitHub release with the zip, and the tag makes CurseForge
package the same files (webhook, `.pkgmeta`). A failed check releases nothing: fix it and push again.

1. Ask the user which version (patch, minor or major). Set it in `KeepAlive.toc`.
2. Add `## vX.Y.Z` at the top of `CHANGELOG.md`. Its text becomes the release notes.
3. Run `python .github/release.py check` and the tests, get the user's OK, commit as `vX.Y.Z: summary` and push `main`.

This replaces the tag, zip and GitHub release steps of the `release-addon` skill: **never tag by hand here**.
Do not change the version on `main` for anything else than a release. `release.py` is the same file in KeepAlive and
WTFAY, keep both equal.

## Not built yet

Hand-authored boss scenarios and group healing assignments remain deferred. The existing replay system can already reconstruct recorded boss fights.
