"""Inject one fault at a time into disposable copies. Run with Python and lupa."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ADDON = HERE.parent.parent
# Each mutant must be rejected by the named test, with a Lua assertion.
CASES = [
    ("Heal", "value = plan.bloom / plan.full", "value = plan.bloom / (2 * plan.full)",
     "forecast: both Blooms stay whole until expiry and tint is optional"),
    ("Heal", "{ w, r, g, r.bloom, g.bloom }", "{ r, g, w, r.bloom, g.bloom }",
     "forecast: Wild Growth alone follows each tick at the health edge"),
    ("Heal", "if not hidden and (type(maximum)", "if hidden or (type(maximum)",
     "health bar stretch: wounded party member has a secret maximum from login"),
    ("Heal", "if partial then return usable,", "if partial then return false,",
     "healing tools: forbidden resize during a roster change keeps other HoTs visible"),
    ("Heal", "amount * length / SPAN", "amount * length / (SPAN * 2)",
     "health bar stretch: scaled, reversed raid frames with hidden health"),
    ("Raid", "strip.guard:SetShown(stale)", "strip.guard:SetShown(false)", "guard stale raid strips"),
    ("Party", "panel.art:SetAlpha(1)", "panel.art:SetAlpha(0.5)", "self stops fading"),
    ("Count", "fight.boss == boss", "(fight.boss or false) == boss", "unknown history stays unclassified"),
    ("Count", "and pulls[i] or nil", "and pulls[#pulls] or nil", "rapid boss and trash pulls"),
    ("Count", "#pulls == #changed", "#pulls > 0", "ambiguous meter sessions"),
    ("Record", "guid == member.guid then rank = 5", "true then rank = 5", "exact damage identity"),
    ("Record", "not name and not guid and file", "file", "exact damage identity"),
    ("Record", "entry.pendingCode, fight.replay, fight.why = code, nil", "entry.pendingCode, fight.replay, fight.why = code, code", "late boss outcome"),
    ("Replay", "Digits(deaths, 1)", "Digits(0, 1)", "late boss outcome"),
    ("Replay", "record.seconds > LONGEST", "record.seconds > LONGEST + 60", "recording and click limits"),
    ("Replay", "#log > MOST_CLICKS", "#log > 10000", "recording and click limits"),
    ("Replay", "again.total == score.total", "true", "recording and click limits"),
    ("Replay", "event.groups[players[who].group] = true", "event.groups[1] = true", "group readiness"),
    ("Trial", "outlook >= 0.65 and (game.rules.others", "false and (game.rules.others", "coach conserves mana in shared healing"),
    ("Trial", "not affected or affected[cast.group]", "true", "group readiness"),
    ("TrialWindow", "if code then\n                ns.Share.AddRun", "if true then\n                ns.Share.AddRun", "unverified score cannot be saved"),
    ("TrialWindow", "restoreHealing = ns.HideHealing() or restoreHealing", "restoreHealing = true", "play practice watch and restore"),
    ("TrialCard", 'or "Copy result"', 'or "Send result"', "pasted result copies"),
    ("Fight", "order[skipped + i]", "order[i]", "raid viewport and damage pages"),
    ("Fight", "page.copyBox.Copy(mine.code)", "page.copyBox.Copy(page.fight.replay)", "pasted result copies"),
    ("Fights", 'row.from:SetText(fight.replyTo and fight.from or "Pasted code")', "row.from:SetText(fight.from)", "pasted result copies"),
    ("Share", "job.members ~= Roster()", "false", "cancel group delivery"),
    ("Share", 'channel ~= "WHISPER" and channel ~= GroupChannel()', "false", "receive policy and queue"),
    ("Share", "coming, waiting = {}, {}\nend", "coming = {}\nend", "receive policy and queue"),
    ("Share", "replyTo = replyTo, replay", "replyTo = from or 'a friend', replay", "pasted result copies"),
]


def check(root, *tests):
    return subprocess.run([sys.executable, "-B", str(HERE / "run.py"), str(root), *tests],
                          capture_output=True, text=True, timeout=120)


def main():
    clean = check(ADDON, *dict.fromkeys(case[-1] for case in CASES))
    if clean.returncode:
        raise SystemExit(clean.stdout + clean.stderr)
    caught = 0
    with tempfile.TemporaryDirectory(prefix="keepalive-test-") as temp:
        folder = Path(temp)
        for file in [ADDON / "KeepAlive.toc", *ADDON.glob("*.lua")]:
            shutil.copyfile(file, folder / file.name)
        for module, before, after, name in CASES:
            file = folder / (module + ".lua")
            source = file.read_text(encoding="utf-8")
            if source.count(before) != 1:
                raise SystemExit(f"Update mutation in {module}: {before!r}")
            file.write_text(source.replace(before, after), encoding="utf-8")
            result = check(folder, name)
            file.write_text(source, encoding="utf-8")
            failure = result.stdout.partition("FAIL " + name + " ")[2]
            if result.returncode == 1 and "[C]: in function 'assert'" in failure and "in main chunk" in failure:
                caught += 1
                print("caught", module, name)
            else:
                print("CHECK", module, name, result.stdout, result.stderr)
    print(f"{caught} of {len(CASES)} faults caught")
    return caught != len(CASES)


if __name__ == "__main__":
    sys.exit(main())
