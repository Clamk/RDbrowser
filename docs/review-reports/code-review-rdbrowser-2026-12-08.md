# Code Review: RD Browser
*Date: 2026-12-08 · Focus: architecture & design, code quality, bugs, and **speed / simplification** (whole project, including the recent-item squares on branch `claude/awesome-hypatia-l0hd3o`) · Previous review: [code-review-rdbrowser-2026-12-07.md](code-review-rdbrowser-2026-12-07.md)*

## Executive Summary
RD Browser is a search bar near the Windows clock that finds RD folders, protocols and client projects on the NAS and opens their files. The code is in good shape: no bug was found that gives a wrong result, and the new recent-item squares follow the existing patterns. This review looked mainly for **slowness**, and measured it rather than guessing. **The most important point:** each time the list of folders is refreshed (at most once a minute, when the bar is opened), the bar does a preparation step on the window itself that took **about 3 seconds for 3,000 folders** in the test. During that time the bar does not react to typing. The fix moves that step out of sight and makes it about 10 times cheaper (finding 1). Opening the bar also reads the settings file on the NAS while the window waits (finding 2), so a slow NAS delays the bar.

> **Status on 2026-12-09:** all 10 findings are fixed on branch `claude/awesome-hypatia-l0hd3o`, and the checks now live in `tests/Check-RDBar.ps1` (50 checks after the follow-up reviews below, all passing). Every search gives the same results as before, measured on the same list. Measured results are in [Results after the changes](#results-after-the-changes). Still to do: try the window on one Windows PC before the NAS (README, "Releasing a new version").

## Project Overview

| | |
|---|---|
| **Type** | Windows desktop tool (tray icon + search bar), installed per user |
| **Primary language** | PowerShell 5.1, with WPF/WinForms for the interface and two small embedded C# helpers |
| **Framework(s)** | WPF (window layout written in XAML inside the script) |
| **Approx. size** | 1 main script (`RD_Bar.ps1`, ~1,880 lines), 2 launchers, 1 settings file (`RD_Browser.ini`), 1 news text |
| **Tests present** | No automated tests kept in the project; checks are run by hand (see finding 8) |

How the parts fit: `Setup\Setup.cmd` copies `RD_Bar.ps1` to each PC and creates start-up shortcuts. At each start the bar compares its copy with the NAS one and adopts it safely (with a way back). Shared settings (`RD_Browser.ini`) and news come from the NAS; personal things (colours, shortcut, Mes liens, recent items) stay on each PC. Slow work (reading the list of folders, a folder's files, the recent folders' files) is done by **background readers**, so typing only searches a list kept in memory.

### How the speed was measured
The slow steps were copied into a small test and timed on a made-up list of 3,000 folder names, using PowerShell 7 in the review environment. Windows PowerShell 5.1 on an office PC is usually **slower**, so the real figures are likely higher. The real NAS may hold fewer or more folders; the times grow in proportion.

| Step | Now | After the proposed change |
|---|---|---|
| Preparing the folder list after a refresh (on the window) | ~2,900 ms | ~0 ms on the window (~300 ms out of sight) |
| Searching a word (ELISA), per key typed | ~190 ms | ~8 ms |
| Starting one background reader | ~16 ms (more on 5.1) | ~2 ms |
| Searching a number (RD123), per key typed | ~2 ms | already fine |

## Findings

> **Severity guide:**
> 🔴 **Critical**: broken behaviour, data loss risk, or security hole
> 🟠 **High**: significant problem affecting correctness or maintainability
> 🟡 **Medium**: noticeable issue worth addressing
> 🔵 **Low**: minor improvement or style inconsistency

---

### Speed & Simplification

#### 🟠 1. The bar freezes for a few seconds each time the folder list is refreshed: **fixed**
**Location:** `RD_Bar.ps1`, `$scanTimer` (line 1562) and `Get-Plain` (lines 1169–1172)
Reading the NAS is done out of sight, as intended. But once the reading ends, the result is prepared **on the window itself**: sorted, and each name turned into its "plain" form (lower case, no accents) for word searches. The plain form is built one letter at a time through PowerShell's slowest mechanism (a "pipeline" per letter). Measured: **~2.9 s for 3,000 folders**, of which ~1.8 s is the plain form alone. The list is refreshed when the bar is opened and the list is over a minute old, so this happens **while the person is typing**: the bar ignores keys for a moment, then catches up.
> **Recommendation:** do the sorting and plain names **inside the background reader**, so the window only receives a ready list. Write the plain form as a simple loop (measured ~6× faster), so the reader also finishes sooner.

> **Done:** the background reader now returns the list sorted, with plain names ready; the window only keeps it. Plain names use one pattern match instead of one step per letter.

#### 🟠 2. Opening the bar waits for the NAS to give the settings file: **fixed**
**Location:** `RD_Bar.ps1`, `Show-Bar` → `Read-Config` (line 1599; also the tray menu, line 1845)
Each time the bar opens, it reads `RD_Browser.ini` on the NAS **before** showing the window, then reads the PC's copy to compare. Usually this is instant. When the NAS is slow or unreachable, Windows can wait many seconds before giving up, and only then does the bar fall back to the PC's copy. The fallback copy exists exactly for that case, but the bar still waits for the NAS first. Settings rarely change, so reading them at every opening is not needed.
> **Recommendation:** read the shared settings at most **once a minute** (as already done for the folder list), and **in the background**: the bar opens at once with the settings it has, and applies new ones when they arrive. Keep the current behaviour at start-up (settings are read once before the window is built).

> **Done:** on opening, the settings are read again only if over a minute old, by a background reader, and applied only if the file (or the reason it cannot be read) changed. Start-up still reads them before building the window. The tray menu's "Ouvrir l'emplacement" no longer reads them.

#### 🟡 3. Searching a word is slow with a long folder list: **fixed**
**Location:** `RD_Bar.ps1`, `Find-ByWords` (lines 1179–1183)
Each key typed in a word search (ELISA, stabilité) goes through the whole list using nested pipelines. Measured: **~190 ms per key for 3,000 folders**, enough to feel sluggish when typing quickly. The same search written as a plain loop takes ~8 ms. Number searches (RD123) are already fast.
> **Recommendation:** rewrite the search as a plain loop (same rules, same results). Optionally apply the same to `Find-Projects` and the protocol search for consistency.

> **Done:** word, code and number searches are plain loops; short-word patterns are prepared once per key, not once per folder.

#### 🟡 4. Every background reading starts a new reader from scratch, written three times: **fixed**
**Location:** `RD_Bar.ps1`, `Start-ProjectScan` (line 1500), `Select-Folder` (line 1248), `Start-RecentScan` (line 1105), and their three timers (lines 1088, 1276, 1556)
Each reading (the folder list, a folder's files, each recent folder's files) creates a new background reader, which PowerShell must set up from nothing, then throws away. Opening the bar starts up to 4 of them (recent squares), and each folder shown starts one. The "start, check every 100 ms, collect" logic is also written three times, with three timers. Measured: a reused reader starts ~8× faster; on Windows PowerShell 5.1 the saving is larger.
> **Recommendation:** create a small **set of 4 readers once**, at start-up, and reuse them; write the "start, check, collect" logic once (one function, one timer). With 4 readers, a slow folder does not hold up the others (the concern raised for a single shared reader). This also settles the earlier deferred point about up to 4 readers per opening for the squares.

> **Done:** 4 readers are set up at start-up and reused; one function starts a reading (`Start-Reading`), one timer collects them all. The three separate timers are gone.

#### 🔵 5. The icon file is redrawn and rewritten at every start: **fixed**
**Location:** `RD_Bar.ps1`, `Update-ShortcutIcons` → `Save-AppIco` (line 131)
At every log-in, the icon is drawn at 5 sizes and the file rewritten, though it is the same each time. Small cost, but wasted.
> **Recommendation:** only draw it when the file is missing. The file's name already changes when the drawing changes (`RD_Browser_petrole.ico`), so a new design still reaches every PC.

> **Done.**

#### 🔵 6. The recent list filters the whole folder list on every redraw: **fixed**
**Location:** `RD_Bar.ps1`, `Get-RecentMinis` (line 1143); the same filter in `Update-FromInput` (line 1198)
For each recent protocol, every redraw (each ↑ ↓ key) goes through the whole folder list to keep only protocols. Cheap today, but it grows with the list.
> **Recommendation:** keep the protocols in their own small list once, when the folder list arrives (part of finding 1's change), and use it in both places.

> **Done:** `$projDocs`, set when the list arrives.

---

### Code Quality & Maintainability

#### 🔵 7. A button's letter is worked out in three different ways: **fixed**
**Location:** `RD_Bar.ps1`, `Build-Tiles` (line 1002), `Get-ButtonLetter` (line 1126), key handler (line 1800)
The shortcut column, the recent squares and the Ctrl+letter key each compute "which letter belongs to which button" with their own code. Today they agree; if one is changed alone (e.g. lower-case letters, or a new rule), the card would show one letter and the key would answer to another.
> **Recommendation:** use `Get-ButtonLetter` in all three places.

> **Done.** Ctrl+number still works for every button, as before.

#### 🟡 8. The checks run before each release are not kept in the project: **fixed**
**Location:** project root (no `tests` folder)
Before each change, the script is checked for typing mistakes, its window layouts are checked, and the settings reading and square finding are tried on sample folders. These checks live in a temporary folder and are lost after each session, so each round rebuilds them. They are also the natural place to keep the speed measurements of this review, to see whether a later change slows the bar down.
> **Recommendation:** keep a small `tests\Check-RDBar.ps1` with those checks and sample folders. It needs no NAS and changes nothing on the PC. Release instructions (README) would say to run it before putting a new version on the NAS.

> **Done:** `tests/Check-RDBar.ps1`, 37 checks: syntax, window layouts, settings (including a NAS that cannot be read and a file changed while the bar runs), background readers, 15 searches, recent squares, button letters, and speed on 3,000 folders. It runs in Windows PowerShell 5.1 or PowerShell 7 and cleans up after itself. The README says to run it before each release.

#### 🔵 9. Comments still name the former colour scheme: **fixed**
**Location:** `RD_Bar.ps1`, lines 54, 60, 77 (`$teal`) and 801
The icon comments say "white on the Sarcelle teal" and the colours section says the first-time scheme is Sarcelle; both are now Pétrole.
> **Recommendation:** update the words (no change in behaviour).

> **Done.**

---

### Bugs & Logic Errors

#### 🔵 10. A new default shortcut in the settings only half-applies until restart: **fixed**
**Location:** `RD_Bar.ps1`, `Read-Config` (lines 271–273) and the shortcut set-up (line 1871)
If the person has not chosen their own shortcut and the default `Hotkey` is changed in `RD_Browser.ini`, the next opening updates the shortcut **shown** in messages, but Windows still listens to the old keys until the bar restarts. The messages then name keys that do not work.
> **Recommendation:** after reading the settings, if the shortcut changed, register the new one (and keep the old one if the new one is taken). Simpler alternative: note in the README that a new default shortcut applies at the next log-in or "Redémarrer".

> **Done:** a new default shortcut is listened to as soon as the settings are applied; if another program already uses it, the current one keeps working.

---

### Checked and fine
- **Recent-item squares** (branch): stale clicks, redraws and the missing-key blink were fixed in the previous round; the square shown, the key and the opened file agree.
- **Searching while typing never touches the NAS:** only the list in memory is searched (number searches ~2 ms).
- **Self-update** with its way back, single instance, and settings fallback behave as described.
- **Settings reading** (`RD_Browser.ini`): bad lines are named, the rest still loads; a missing file falls back to the PC's copy.
- Late results (a folder read after another was chosen) are dropped as intended.

## Summary Table

| # | Severity | Area | Finding |
|---|----------|------|---------|
| 1 | 🟠 High | Speed | Bar freezes ~3 s when the refreshed folder list arrives: **fixed** |
| 2 | 🟠 High | Speed | Opening the bar waits for the NAS settings file: **fixed** |
| 3 | 🟡 Medium | Speed | Word search ~190 ms per key with 3,000 folders: **fixed** |
| 4 | 🟡 Medium | Speed / simplification | New background reader each time; same logic written three times: **fixed** |
| 5 | 🔵 Low | Speed | Icon file redrawn at every start: **fixed** |
| 6 | 🔵 Low | Speed | Recent list filters the whole folder list on each redraw: **fixed** |
| 7 | 🔵 Low | Code quality | Button letter computed in three ways: **fixed** |
| 8 | 🟡 Medium | Code quality | Release checks not kept in the project: **fixed** |
| 9 | 🔵 Low | Code quality | Comments still say Sarcelle: **fixed** |
| 10 | 🔵 Low | Bugs | New default shortcut half-applies until restart: **fixed** |

## Recommended Actions

1. **🟠 Prepare the folder list out of sight** (1, with 6): sort and plain names in the background reader; faster plain-name code; protocols kept apart. Removes the freeze.
2. **🟠 Read the shared settings at most once a minute, in the background** (2): the bar always opens at once.
3. **🟡 Plain-loop word search** (3): same results, ~20× faster per key.
4. **🟡 One reusable set of 4 background readers, one "check" timer** (4): faster folder opening, ~40 fewer lines.
5. **🟡 Keep the release checks in `tests\`** (8): run before each NAS release.
6. **🔵 Small tidy-ups** (5, 7, 9, 10): icon only when missing, one button-letter function, comments, shortcut re-registration (or a README note).

Suggested order: 1 and 3 first (biggest gain, no change in behaviour), then 8 (so the next changes are checked), then 2 and 4 (they change how background work is organised), then the tidy-ups. Nothing here needs a change to `RD_Browser.ini` or to what people see.

## Results after the changes

Measured on 2026-12-09 in the review environment (PowerShell 7). The previous version and the new one ran the **same** tests on the **same** list of 3,300 folders (3,000 numbered, 300 client projects). Windows PowerShell 5.1 on an office PC is slower for both, so absolute times will be higher there; the ratios should hold.

| What | Before | After | Same results? |
|---|---|---|---|
| Window busy when the refreshed folder list arrives | 2,326 ms | 11 ms | yes (sorted, same plain names) |
| Word search, per key typed (ELISA) | 263 ms | 10 ms | yes (7 word searches compared) |
| Code search, per key typed (AL) | 20 ms | 10 ms | yes (3 code searches compared) |
| Number search, per key typed (RD2999) | 19 ms | 7 ms | yes (4 number searches compared) |
| Starting a background reading | 5.1 ms | 1.7 ms (+10 ms once, at start-up) | n/a |
| Opening the bar when the NAS takes 3 s to answer | 3,068 ms | 3 ms | settings applied when they arrive |
| Icon file drawn | every start | once | n/a |

`tests/Check-RDBar.ps1`: 37 checks, 36 PASS and 1 SKIP (the "ANSI" settings check only runs in Windows PowerShell 5.1). Not tested here: the window itself (layout, clicks, keys) and Windows PowerShell 5.1, which need one Windows PC.

## Follow-up review of the branch (2026-12-09)

A second, line-by-line review of the whole branch (recent squares and the changes above) found 8 more points, all **fixed** the same day. `tests/Check-RDBar.ps1` now has 41 checks (40 PASS, 1 SKIP outside Windows PowerShell 5.1).

| # | Point | Fix | Checked by |
|---|---|---|---|
| A | Only 4 readers: at opening, the settings, folder list and 4 recent folders filled them, so the folder the person typed could wait (up to a minute behind a share that does not answer) | A second set of 4 readers for what the person waits for (a folder's files; since round 2, the folder list too) | "A folder asked for does not wait behind background readings" |
| B | After a change of search locations, a scan of the former locations could be kept until the next opening | A list read for former locations is dropped and read again | "A list of former locations is dropped and read again" |
| C | Changed settings arriving while the bar is open reset the view (an opened folder became the list again; the shortcut prompt was replaced) | The same folder is shown again, a list keeps its line, the prompt stays | "Settings changed while a folder is open" |
| D | A damaged icon file was never redrawn | Written aside then put in place; redrawn if under 1 KB | "Icon file: redrawn if damaged, kept if fine" |
| E | The readers were set up before the tray icon appeared | Set up out of sight; the first reading waits for them if needed | code reading (start-up on Windows) |
| F | The tray's "Ouvrir l'emplacement" could use out-of-date settings | Reads the settings again first (opening the folder asks the NAS anyway) | code reading |
| G | README said a settings change applies "within a minute" | Says when it really applies | n/a |
| H | One timing of the check script mostly measured its own waiting | Times only the start of the readings | n/a |

## More review rounds (2026-12-09)

After the follow-up above, the branch went through five more "fix, then review again" rounds. Each round fixed everything it found, and the check script was run after each one.

| Round | What was found | What was done | Checks after |
|---|---|---|---|
| 1 | Changed settings could still lose the highlighted line, or a key pressed while a folder was re-shown; Ctrl+letter on a recent item whose files were not read yet only blinked; the tray's "Ouvrir l'emplacement" made the bar wait for the NAS; idle readers were kept for ever | Place kept (line, lists, pressed key mapped by button name); Ctrl+letter acts once the files are known; Explorer waits for the NAS, not the bar; idle readers let go after 2 minutes | 43 / 43 |
| 2 | The folder list shared the background readers, so it could queue behind recent folders; a set of readers that failed to start would stop every reading | Folder list read by the set the person waits on; a broken set falls back to one fresh reader per reading, as before | 45 / 45 |
| 3 | Code: nothing new. Check script: the "readers that cannot be set up" check could stop the script early on Windows PowerShell 5.1; this report was out of date | Check made the same on 5.1 and 7; this section added | 45 / 45 |
| 4 | The gear button asked the NAS whether the settings file exists while the bar waited; "Chargement…" could stay if the settings removed the locations being read; an open list of files closed when the buttons changed; Ctrl+number worked in a folder but not on a recent item; squares of items no longer recent were kept for ever | Gear uses the last settings reading; search again while loading; the list comes back (never a file not chosen); Ctrl+number on recent items; old squares forgotten | 49 / 49 |
| 5 | The squares of each recent folder were worked out slowly on the window (about 32 ms for a folder of 200 files, up to 4 at each opening); typed text was not searched again when the settings added the first locations | File types looked up in a table made once, files matched in a plain loop: 32 → 10 ms, same results; search again on the hint too | 50 / 50 |

Not tested here: the window itself and Windows PowerShell 5.1 (one Windows PC, README "Releasing a new version").

## What's Working Well
- **Slow work is already kept away from typing:** the "never ask the NAS while typing" rule from the last review holds everywhere.
- **One clear "mode" for the bar** (`$S.Mode`) drives both the screen and the keys, which made this review fast to follow.
- **Safe updates:** a broken NAS version is refused or rolled back on each PC, and says so near the clock.
- **Forgiving settings:** one wrong line in `RD_Browser.ini` is named and skipped; the rest of the bar keeps working.
- **Comments explain why**, in plain words, and match the code (apart from finding 9).
