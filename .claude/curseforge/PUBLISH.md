# Putting KeepAlive on CurseForge

**Status, 31 December 2026:** project 1923923 created, v0.23.2 submitted as a release for 1.60.1, waiting for the moderators.
Manage it at https://authors.curseforge.com/#/projects/1923923 . The page will be https://www.curseforge.com/wow/addons/keepalive .
Categories used: Combat > Healer (main), Class > Druid, Unit Frames > Raid Frames, Buffs & Debuffs. Other sites may offer it too.
Left out of the page and changelog until confirmed in the game: the Wild Growth button per raid group, and sending a real fight to a friend.

## 1. Fields to fill in

| Field | Value |
|---|---|
| Game / type | World of Warcraft, Addons |
| Name | `KeepAlive` |
| Summary | `Shows who needs healing, which HoT is missing and how much healing is on its way, with scored practice fights and replays of your own.` |
| Logo | `images/logo-400.png` |
| Description | contents of `description.md`, with the editor set to Markdown |
| Main category | the one for healers or unit frames, whichever the list offers |
| More categories | druid, raid frames, combat. Only those that fit: wrong ones can send the project back |
| License | GNU General Public License version 3 (GPLv3). The `LICENSE` file is in the package |
| Comments | on, the description asks for bug reports there |

The name leaves out "druid" and "WoW Forever" on purpose: CurseForge does not want class or game names in it.

## 2. File to upload

| Field | Value |
|---|---|
| File | `D:\development\wow_addons\_dist\KeepAlive-v0.23.2.zip` |
| Display name | `KeepAlive v0.23.2` |
| Game version | WoW Forever, 1.60.1 (nothing else) |
| Release type | Release. A project with only beta files is not listed |
| Changelog | contents of `CHANGELOG.md` |
| Related projects | EllesmereUI raid frames as optional, if they have a page |

## 3. Screenshots

Log in on your druid. Stand somewhere dark and calm, for example a forest at night. Hide the rest of the interface as far as you can.
For sharper pictures, type this once: `/console screenshotFormat png`

Press Print Screen for each one. The files land in `D:\World of Warcraft\_forever_\Screenshots`.

| # | What to do | What must be visible |
|---|---|---|
| 1 | `/keepalive edit`, wait about 10 seconds | Sample party with running HoTs, one red icon, the lighter and gold stretch. **The most important picture** |
| 2 | In edit mode click "Raid of 20" | Four raid groups with the Wild Growth buttons |
| 3 | `/keepalive trial 2-48213` with hints on, heal for about 20 seconds | A fight in full swing with a hint |
| 4 | Finish a trial **without** hints, with a good grade. On the card: Share..., then Screenshot | The result card. This button takes the picture itself and leaves the fight code on it |
| 5 | `/keepalive healing`, then "All time" | Your healing with filled charts |
| 6 | `/keepalive healing`, "Group fights", open a boss fight | The page with "Play this fight" |
| 7 | On that page "Play this fight", heal for about 20 seconds | A real fight being played again |
| 8 | `/keepalive`, page Colors | The themes |
| 9 | Optional: a real dungeon pull | KeepAlive in a real group |

**Before you publish, look for names of other people.** The death review, fights "From friends", your chat window and real groups (number 9)
show them. Pictures 4 and 5 can show your own character's name.

Order on the page: 1, 3, 4, 7, 2, 5, 6, 8.

Where they go in the description:

| Heading | Picture |
|---|---|
| Very top | `images/banner-1200x400.png` |
| In your group | number 1, then `images/how-to-read.png`, then number 2 |
| Trials | numbers 3 and 4 |
| Your real fights, played again | number 7 |
| See yourself improve | number 5 |
| Make it yours | number 8 |

`how-to-read.png` is a drawing and says so on the picture. Keep that line: CurseForge does not want pictures that could be mistaken for the real thing.

## 4. Check in the game first

Not confirmed in the real game so far:

1. A boss fight in a party: does it appear under Group fights, and does "Play this fight" work?
2. Wild Growth buttons above the groups in a real raid.
3. Sending a fight to a second player and getting the result back.
4. `/keepalive status` after an evening of play: no errors?

If 2 or 3 do not work, take them out of the description or wait with the upload.

## 5. Later versions

Raise the version in `KeepAlive.toc`, add a section to `CHANGELOG.md`, build a new zip and upload it as a new file. This can be automated
through GitHub as with WTFAY.
