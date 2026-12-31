# KeepAlive

A healing addon for **druids on WoW Forever**. It shows who needs healing, which HoT is missing and how much healing is already on its way, and it comes with scored practice fights.

![Sample party with KeepAlive](.claude/curseforge/images/shot-1-party.png)

## Features

- **Party and raid panels** for up to 20 players, with an icon per HoT that casts it on click
- **Warnings** for missing HoTs, players in danger and players out of range
- **Healing to come** on the health bar, with the final heal of Bloom in its own color
- **Trials**: practice fights with a score, hints and codes to share
- **Your real group fights** rebuilt as practice fights
- **Statistics** of your healing, fight history, reviews of deaths and mana
- **Themes** and an edit mode with a sample party or raid

## Install

Download the zip from the [releases](https://github.com/goosefraba/wow-addon-keepalive/releases) and unpack it into `World of Warcraft\_forever_\Interface\AddOns`. It is also on its way to [CurseForge](https://www.curseforge.com/wow/addons/keepalive).

In the game, type `/keepalive edit` for a sample party, `/keepalive trial` for the practice fights and `/keepalive` for the settings.

## Development

Notes on how it works are in [CLAUDE.md](CLAUDE.md). The tests run without the game: `pip install lupa`, then `python .claude/tests/run.py`.

To release, raise the version in `KeepAlive.toc`, add its section to `CHANGELOG.md` and push to `main`. GitHub runs the tests, tags the version and publishes it.

## License

Copyright (C) 2026 goosefraba. GNU General Public License version 3, see [LICENSE](LICENSE).
