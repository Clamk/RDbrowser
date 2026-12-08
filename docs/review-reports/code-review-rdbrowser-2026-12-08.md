# Code Review: RD Browser
*Date: 2026-12-08 · Focus: architecture & design, code quality, bugs, and **speed / simplification** (whole project, including the recent-item squares on branch `claude/awesome-hypatia-l0hd3o`) · Previous review: [code-review-rdbrowser-2026-12-07.md](code-review-rdbrowser-2026-12-07.md)*

## Executive Summary
RD Browser is a search bar near the Windows clock that finds RD folders, protocols and client projects on the NAS and opens their files. The code is in good shape: no bug was found that gives a wrong result, and the new recent-item squares follow the existing patterns. This review looked mainly for **slowness**, and measured it rather than guessing. **The most important point:** each time the list of folders is refreshed (at most once a minute, when the bar is opened), the bar does a preparation step on the window itself that took **about 3 seconds for 3,000 folders** in the test. During that time the bar does not react to typing. The fix moves that step out of sight and makes it about 10 times cheaper (finding 1). Opening the bar also reads the settings file on the NAS while the window waits (finding 2), so a slow NAS delays the bar.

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

#### 🟠 1. The bar freezes for a few seconds each time the folder list is refreshed
**Location:** `RD_Bar.ps1`, `$scanTimer` (line 1562) and `Get-Plain` (lines 1169–1172)
Reading the NAS is done out of sight, as intended. But once the reading ends, the result is prepared **on the window itself**: sorted, and each name turned into its "plain" form (lower case, no accents) for word searches. The plain form is built one letter at a time through PowerShell's slowest mechanism (a "pipeline" per letter). Measured: **~2.9 s for 3,000 folders**, of which ~1.8 s is the plain form alone. The list is refreshed when the bar is opened and the list is over a minute old, so this happens **while the person is typing**: the bar ignores keys for a moment, then catches up.
> **Recommendation:** do the sorting and plain names **inside the background reader**, so the window only receives a ready list. Write the plain form as a simple loop (measured ~6× faster), so the reader also finishes sooner.

#### 🟠 2. Opening the bar waits for the NAS to give the settings file
**Location:** `RD_Bar.ps1`, `Show-Bar` → `Read-Config` (line 1599; also the tray menu, line 1845)
Each time the bar opens, it reads `RD_Browser.ini` on the NAS **before** showing the window, then reads the PC's copy to compare. Usually this is instant. When the NAS is slow or unreachable, Windows can wait many seconds before giving up, and only then does the bar fall back to the PC's copy. The fallback copy exists exactly for that case, but the bar still waits for the NAS first. Settings rarely change, so reading them at every opening is not needed.
> **Recommendation:** read the shared settings at most **once a minute** (as already done for the folder list), and **in the background**: the bar opens at once with the settings it has, and applies new ones when they arrive. Keep the current behaviour at start-up (settings are read once before the window is built).

#### 🟡 3. Searching a word is slow with a long folder list
**Location:** `RD_Bar.ps1`, `Find-ByWords` (lines 1179–1183)
Each key typed in a word search (ELISA, stabilité) goes through the whole list using nested pipelines. Measured: **~190 ms per key for 3,000 folders**, enough to feel sluggish when typing quickly. The same search written as a plain loop takes ~8 ms. Number searches (RD123) are already fast.
> **Recommendation:** rewrite the search as a plain loop (same rules, same results). Optionally apply the same to `Find-Projects` and the protocol search for consistency.

#### 🟡 4. Every background reading starts a new reader from scratch, written three times
**Location:** `RD_Bar.ps1`, `Start-ProjectScan` (line 1500), `Select-Folder` (line 1248), `Start-RecentScan` (line 1105), and their three timers (lines 1088, 1276, 1556)
Each reading (the folder list, a folder's files, each recent folder's files) creates a new background reader, which PowerShell must set up from nothing, then throws away. Opening the bar starts up to 4 of them (recent squares), and each folder shown starts one. The "start, check every 100 ms, collect" logic is also written three times, with three timers. Measured: a reused reader starts ~8× faster; on Windows PowerShell 5.1 the saving is larger.
> **Recommendation:** create a small **set of 4 readers once**, at start-up, and reuse them; write the "start, check, collect" logic once (one function, one timer). With 4 readers, a slow folder does not hold up the others (the concern raised for a single shared reader). This also settles the earlier deferred point about up to 4 readers per opening for the squares.

#### 🔵 5. The icon file is redrawn and rewritten at every start
**Location:** `RD_Bar.ps1`, `Update-ShortcutIcons` → `Save-AppIco` (line 131)
At every log-in, the icon is drawn at 5 sizes and the file rewritten, though it is the same each time. Small cost, but wasted.
> **Recommendation:** only draw it when the file is missing. The file's name already changes when the drawing changes (`RD_Browser_petrole.ico`), so a new design still reaches every PC.

#### 🔵 6. The recent list filters the whole folder list on every redraw
**Location:** `RD_Bar.ps1`, `Get-RecentMinis` (line 1143); the same filter in `Update-FromInput` (line 1198)
For each recent protocol, every redraw (each ↑ ↓ key) goes through the whole folder list to keep only protocols. Cheap today, but it grows with the list.
> **Recommendation:** keep the protocols in their own small list once, when the folder list arrives (part of finding 1's change), and use it in both places.

---

### Code Quality & Maintainability

#### 🔵 7. A button's letter is worked out in three different ways
**Location:** `RD_Bar.ps1`, `Build-Tiles` (line 1002), `Get-ButtonLetter` (line 1126), key handler (line 1800)
The shortcut column, the recent squares and the Ctrl+letter key each compute "which letter belongs to which button" with their own code. Today they agree; if one is changed alone (e.g. lower-case letters, or a new rule), the card would show one letter and the key would answer to another.
> **Recommendation:** use `Get-ButtonLetter` in all three places.

#### 🟡 8. The checks run before each release are not kept in the project
**Location:** project root (no `tests` folder)
Before each change, the script is checked for typing mistakes, its window layouts are checked, and the settings reading and square finding are tried on sample folders. These checks live in a temporary folder and are lost after each session, so each round rebuilds them. They are also the natural place to keep the speed measurements of this review, to see whether a later change slows the bar down.
> **Recommendation:** keep a small `tests\Check-RDBar.ps1` with those checks and sample folders. It needs no NAS and changes nothing on the PC. Release instructions (README) would say to run it before putting a new version on the NAS.

#### 🔵 9. Comments still name the former colour scheme
**Location:** `RD_Bar.ps1`, lines 54, 60, 77 (`$teal`) and 801
The icon comments say "white on the Sarcelle teal" and the colours section says the first-time scheme is Sarcelle; both are now Pétrole.
> **Recommendation:** update the words (no change in behaviour).

---

### Bugs & Logic Errors

#### 🔵 10. A new default shortcut in the settings only half-applies until restart
**Location:** `RD_Bar.ps1`, `Read-Config` (lines 271–273) and the shortcut set-up (line 1871)
If the person has not chosen their own shortcut and the default `Hotkey` is changed in `RD_Browser.ini`, the next opening updates the shortcut **shown** in messages, but Windows still listens to the old keys until the bar restarts. The messages then name keys that do not work.
> **Recommendation:** after reading the settings, if the shortcut changed, register the new one (and keep the old one if the new one is taken). Simpler alternative: note in the README that a new default shortcut applies at the next log-in or "Redémarrer".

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
| 1 | 🟠 High | Speed | Bar freezes ~3 s when the refreshed folder list arrives |
| 2 | 🟠 High | Speed | Opening the bar waits for the NAS settings file |
| 3 | 🟡 Medium | Speed | Word search ~190 ms per key with 3,000 folders |
| 4 | 🟡 Medium | Speed / simplification | New background reader each time; same logic written three times |
| 5 | 🔵 Low | Speed | Icon file redrawn at every start |
| 6 | 🔵 Low | Speed | Recent list filters the whole folder list on each redraw |
| 7 | 🔵 Low | Code quality | Button letter computed in three ways |
| 8 | 🟡 Medium | Code quality | Release checks not kept in the project |
| 9 | 🔵 Low | Code quality | Comments still say Sarcelle |
| 10 | 🔵 Low | Bugs | New default shortcut half-applies until restart |

## Recommended Actions

1. **🟠 Prepare the folder list out of sight** (1, with 6): sort and plain names in the background reader; faster plain-name code; protocols kept apart. Removes the freeze.
2. **🟠 Read the shared settings at most once a minute, in the background** (2): the bar always opens at once.
3. **🟡 Plain-loop word search** (3): same results, ~20× faster per key.
4. **🟡 One reusable set of 4 background readers, one "check" timer** (4): faster folder opening, ~40 fewer lines.
5. **🟡 Keep the release checks in `tests\`** (8): run before each NAS release.
6. **🔵 Small tidy-ups** (5, 7, 9, 10): icon only when missing, one button-letter function, comments, shortcut re-registration (or a README note).

Suggested order: 1 and 3 first (biggest gain, no change in behaviour), then 8 (so the next changes are checked), then 2 and 4 (they change how background work is organised), then the tidy-ups. Nothing here needs a change to `RD_Browser.ini` or to what people see.

## What's Working Well
- **Slow work is already kept away from typing:** the "never ask the NAS while typing" rule from the last review holds everywhere.
- **One clear "mode" for the bar** (`$S.Mode`) drives both the screen and the keys, which made this review fast to follow.
- **Safe updates:** a broken NAS version is refused or rolled back on each PC, and says so near the clock.
- **Forgiving settings:** one wrong line in `RD_Browser.ini` is named and skipped; the rest of the bar keeps working.
- **Comments explain why**, in plain words, and match the code (apart from finding 9).
