# Code Review: RD Browser
*Date: 2026-12-07 · Focus: architecture & design, code quality, bugs; special attention to the two new features (shortcut column, recently opened items) · Previous review: [code-review-rdbrowser-2026-12-01.md](code-review-rdbrowser-2026-12-01.md)*

## Executive Summary
RD Browser is a search bar near the Windows clock that finds RD folders, protocols and client projects on the NAS and opens their files. The code remains in good shape: clear sections, plain names, comments that explain *why*, and the two new features follow the existing patterns closely. No bug was found that would give a wrong result. **The most important point is the update mechanism:** a new version that contains no typing mistakes but fails while starting (for example a window layout that Windows refuses) would replace the working copy on every PC, with no automatic way back. Since neither new feature has run on Windows yet, test on one PC before putting the file on the NAS, and consider adding an automatic fallback (finding 1).

> **Status at the end of 2026-12-07:** every code finding below is fixed or settled (finding 3: kept as one file, by decision). The shortcut column, recent items, update safety net and single mode were tested on Windows and are live on the NAS. The last fixes (findings 7, 9, 10 and the table of contents) are on `main` but still to be tested on one PC before the NAS. Still open, outside the code: write access to the shared folder on the NAS (2026-12-01, finding 2). How to release and test: [docs/MAINTENANCE.md](../MAINTENANCE.md).

## Project Overview

| | |
|---|---|
| **Type** | Windows desktop tool (tray icon + search bar), installed per user |
| **Primary language** | PowerShell 5.1, with WPF/WinForms for the interface and two small embedded C# helpers |
| **Framework(s)** | WPF (window layout written in XAML inside the script) |
| **Approx. size** | 1 main script (`RD_Bar.ps1`, ~1,580 lines), 2 launchers, 1 settings file, 1 news text |
| **Tests present** | No automated tests; tested by hand on Windows |

How the parts fit: `Setup\Setup.cmd` copies `RD_Bar.ps1` to each PC (`%LOCALAPPDATA%\RD_Browser`) and creates start-up shortcuts. At each start, the bar compares its copy with the shared one on the NAS and adopts the shared one if it has no typing mistakes. Shared settings (`RD_Browser.config.json`) and news (`Setup\Nouveautes.txt`) come from the NAS; personal things (colours, shortcut, "Mes liens", and now the recent items in `recents.json`) stay on each PC.

## Findings

> **Severity guide:**
> 🔴 **Critical**: broken behaviour, data loss risk, or security hole
> 🟠 **High**: significant problem affecting correctness or maintainability
> 🟡 **Medium**: noticeable issue worth addressing
> 🔵 **Low**: minor improvement or style inconsistency

---

### Architecture & Design

#### 🟠 1. A new version that fails while starting would break the bar on every PC, with no way back: **fixed**
**Location:** `RD_Bar.ps1`, self-update (lines 211–232)
The update checks the new file for typing mistakes (the "parser" check) before adopting it, which is good. But some errors only appear when the program actually runs, for example a window layout (XAML) that Windows refuses, or a misspelt property. In that case the new file has already **replaced** the working copy on the PC (`Move-Item`), the bar fails silently, and there is no icon near the clock and no message. The PC stays without a bar until the NAS file is corrected **and** the person logs in again. Both new features add window layout that has only been checked outside Windows, so this risk is real right now.
> **Recommendation:** in the short term, always try a new version on one PC before putting it on the NAS (as described in the update instructions). In the code: keep the previous copy as `RD_Bar.previous.ps1`, and have the bar write a small "started OK" marker once its window is built. If a new version starts without leaving the marker, the next start goes back to the previous copy and shows a message near the clock.

> **Done (same day):** the copy being replaced is kept as `RD_Bar.previous.ps1`. The working version waits up to a minute for the new one to write `version_ok.txt` once its window and icon are up. If the new one stops before that, the previous copy is put back at once, the bar carries on with it and says so near the clock, and that shared version is recorded in `version_annulee.txt` so it is not tried again on this PC until the NAS file changes. No update is attempted while another bar is already running (it would otherwise look like a failed start). Limits: a new version that hangs for more than a minute and only then stops is not caught; and the very first adoption of this version is done by the previous code, which does not have the fallback yet.

#### 🟡 2. The bar's "modes" are spread over many separate switches: **fixed**
**Location:** `RD_Bar.ps1`, the `$S` state (lines 751–753), `Render` (lines 781–833), key handling (lines 1454–1530)
The bar can be in about six situations: empty box with recent items, a folder found, a protocol found, a list of folders to choose from, a list of files to choose from, and waiting for the background list. Each is described by a combination of separate on/off values (`RecentMode`, `Pick`, `PickKind`, `FolderPick`, `Doc`, `Folder`, `Loading`, `Restore`). Every function has to check the right combination, in the right order. It works today, but each new feature (step 2 added two more switches) makes it easier to forget a case. Example: `Move-Sel` and `Get-Live` both had to be taught about the recent items separately.
> **Recommendation:** next time this area changes, replace the switches with a single "mode" value (`recent`, `folder`, `protocol`, `chooseFolder`, `chooseFile`, `loading`), set in one place (`Update-FromInput` / `Select-Folder`). `Render` and the keyboard then pick their behaviour from that one value.

> **Done (same day):** the bar now has a single `$S.Mode` value (empty, recent, loading, none, folder, protocol, chooseFolder, chooseFile), described at the top of the state section. The search sets it in one place (`Update-FromInput` / `Select-Folder`), and the screen (`Render`, `Build-Tiles`) and the keys follow it. Six separate switches were removed.

#### 🟡 3. One large script (carried over): **addressed**
**Location:** `RD_Bar.ps1` (~1,580 lines, up from ~1,450)
As noted on 2026-12-01: well organised, but long. The update copies only this one file, so splitting it would also mean changing the update. Still not urgent.
> **Recommendation:** no change now. If finding 1's fallback is built, it is a good moment to reconsider, since the update code is being touched anyway.

> **Decision (2026-12-07):** kept as one file, so the update stays simple and safe. A table of contents at the top of the file now lists each section and what it does.

---

### Code Quality & Maintainability

#### 🟡 4. The shortcut card and the recent-item card are two near-identical copies: **fixed**
**Location:** `RD_Bar.ps1`, window layout: recent items (lines 456–494) and shortcut column (lines 497–530)
Both cards (coloured square with a white icon, title, grey line, key badge, highlighted when selected) are described twice, about 30 lines each, with the same colours and the same highlight rules. A future change to the look (say, a rounder corner) has to be made twice, and the two will drift apart.
> **Recommendation:** describe the card once as a shared style in the window's resources, and have both lists use it.

> **Done (same day):** both lists use one shared card template (`CardTpl`). The recent items now show the time under the name, like the shortcut cards, and the selected card shows ↵.

#### 🔵 5. Card colours are typed directly in the code, in two places: **fixed**
**Location:** `RD_Bar.ps1`, `$typeTints` (line 836) and `New-RecentCard` (lines 912–922, `#9A5B00`, `#5B4BA8`)
The colours for file types are in one list, but the protocol and client colours of the recent items are typed separately in the function.
> **Recommendation:** add `protocol` and `client` to the same `$typeTints` list.

> **Done (same day):** one list of colours (`$cardTints`) for file types and for protocols and client projects.

#### 🔵 6. A comment promises something the code does not do: **fixed**
**Location:** `RD_Bar.ps1`, `Find-NumberedFolder` (line 267)
The comment says the NAS is read "only for a folder created since (under a minute ago)". The code actually reads the NAS for **any** number not in the background list, including numbers that do not exist. See finding 8. The previous review repeated the same claim.
> **Recommendation:** fix the code (finding 8), then the comment will be true.

---

### Bugs & Logic Errors

#### 🟡 7. A "recent" protocol or project can come back as a list instead of the item: **fixed**
**Location:** `RD_Bar.ps1`, `Update-FromInput` restore step (lines 980–988), `Get-RecentKey` (line 873)
A recent item is found again by retyping what was typed and then picking the same entry from the results. This works in normal use. It falls back to showing the full list (no harm, but one extra step) when: the protocol's Word file was renamed (its name is part of the key); a word search (ELISA…) now gives more than 30 results and the item is beyond the 30th; or the folder was moved.
> **Recommendation:** acceptable as is. If it becomes annoying, identify protocols by their number and subfolder instead of the file name.

> **Done (2026-12-07):** the item is looked for among all results, not only the first 30. It is recognised by its saved key, else by its folder (and number, for protocols), else by its name, so a renamed Word file or a moved folder still opens directly. Opening it again replaces the old entry instead of adding a second one.

#### 🟡 8. Typing a number that does not exist reads the whole RD folder on the NAS: **fixed**
**Location:** `RD_Bar.ps1`, `Find-NumberedFolder` (lines 265–273)
When a number is not in the background list (for example while typing `1` on the way to `123`, if there is no RD001, or a mistyped number), the bar checks the NAS directly and then lists the whole RD folder. This happens on the window itself, so on a slow network the typing stalls for a moment. It also happens for every number while the background list is still loading just after start-up.
> **Recommendation:** when the background list is less than a minute old, trust it: a number not in it does not exist yet. Only ask the NAS when the list is missing or older. Then update the comment (finding 6).

> **Done (same day):** while typing, only the background list is used. A number not in a list read under a minute ago does not exist yet; if the list is older, a new one is read in the background, the bar shows "Chargement de la liste…" and searches again when it arrives, so a folder created a moment ago is still found. If the locations cannot be read at all, the bar now says so for RD numbers too, instead of just "introuvable". The comment was rewritten.

#### 🔵 9. A found folder's files are read on the window itself: **fixed**
**Location:** `RD_Bar.ps1`, `Select-Folder` → `Get-FolderFiles` (lines 298–302, 991–1003)
Each time a folder is found, its files are listed from the NAS before anything is drawn. It is one folder at a time, so it is usually quick, but a large folder on a slow network makes the bar pause.
> **Recommendation:** fine for now. If people notice pauses, draw the header first and fill the files in when they arrive, like the background list.

> **Done (2026-12-07):** the files are read in the background. If they arrive within a quarter of a second (the usual case), the bar looks exactly as before. Otherwise it shows the folder and its Dossier card at once with "Lecture des fichiers…", then the rest. A shortcut key pressed meanwhile (Ctrl+M…) is carried out as soon as the files are there. Results from a folder no longer on screen are dropped.

#### 🔵 10. A shortcut key for a missing file does nothing, silently: **fixed**
**Location:** `RD_Bar.ps1`, `Invoke-Button` (lines 1370–1378)
Since step 1, a missing file (say no Rapport final) has no card, as you asked. Pressing Ctrl+R in that folder then does nothing at all. This is consistent with "don't mention what is missing", but someone pressing the key out of habit may wonder whether the bar froze.
> **Recommendation:** optional: show a short grey message ("Pas de Rapport final dans ce dossier") only when the key is pressed.

> **Done (2026-12-07), as decided:** no words; the search box blinks once, so the key is clearly received while missing files are still never named. Same for Ctrl+P / Ctrl+W on a protocol without a PDF or Word.

---

### Checked and fine (new features)
- **Recent items file:** read and written only on this PC; a damaged or missing file simply gives an empty list (no error); deleted by `Uninstall.cmd` with the other personal files.
- **Remembering:** only things opened from a found item are recorded, after Windows confirmed it opened; quick links and "Mes liens" are not.
- **Keyboard:** ↑ ↓ wrap around the 4 cards; Entrée, Échap and Ctrl+letters behave correctly in every mode I traced.
- **Times:** "il y a … min / h", "hier", the weekday, then the date; a clock set back shows "à l'instant" rather than a negative time.
- **Shortcut column:** only buttons of type `folder`/`file` are shown, files on a card are not repeated in the list, and Entrée still opens the folder when nothing else is highlighted.

---

## Summary Table

| # | Severity | Area | Finding |
|---|----------|------|---------|
| 1 | 🟠 High | Architecture | A new version that fails at start breaks every PC, no way back: **fixed** |
| 2 | 🟡 Medium | Architecture | Bar "modes" spread over many separate switches: **fixed** |
| 3 | 🟡 Medium | Architecture | One large script (carried over): **kept as one file, table of contents added** |
| 4 | 🟡 Medium | Code quality | Shortcut card and recent card are near-identical copies: **fixed** |
| 5 | 🔵 Low | Code quality | Card colours typed in two places: **fixed** |
| 6 | 🔵 Low | Code quality | Comment in `Find-NumberedFolder` is inaccurate: **fixed** |
| 7 | 🟡 Medium | Bugs | A recent protocol/project can come back as a list: **fixed** |
| 8 | 🟡 Medium | Bugs / speed | A number that does not exist reads the whole RD folder on the NAS: **fixed** |
| 9 | 🔵 Low | Bugs / speed | A found folder's files are read on the window itself: **fixed** |
| 10 | 🔵 Low | Bugs / usability | Shortcut key for a missing file does nothing, silently: **fixed** (blink) |
| (2026-12-01 #2) | 🟠 High | Safety | Write access to the shared folder: still to confirm on the NAS |

## Recommended Actions

1. **🟠 [High] Test before sharing (now):** try `RD_Bar.ps1` on one PC before copying it to the NAS, especially for the two new features, whose window layout has not run on Windows yet.
2. **🟠 [High] Automatic fallback for updates (finding 1):** done; test it on one PC (see the pull request).
3. **🟠 [High] NAS permissions (carried over):** only one or two maintainers should be able to change files in the RD Browser folder.
4. **🟡 [Medium] Stop reading the NAS for numbers that do not exist (findings 8 and 6):** done.
5. **🟡 [Medium] Share one card design (finding 4)** and **one list of colours (finding 5):** done.
6. **🟡 [Medium] One "mode" value instead of many switches (finding 2):** done.
7. **🔵 Optional:** short message for a missing file's key (finding 10); show a folder's files once read (finding 9): done.

## What's Working Well
- **New features follow the existing patterns:** personal data stays on each PC like "Mes liens"; nothing new is read on the NAS to draw the recent items; the same colours and highlight rules as the rest of the bar.
- **Graceful failure:** a missing or damaged personal file (recent items, links, colours) never stops the bar; it just starts empty.
- **Self-update refuses broken files:** a file with typing mistakes is never adopted, and the bar says so near the clock.
- **Careful with what people type:** every search pattern escapes the typed text, so it cannot be turned into a command.
- **Readable:** sections, plain names, and comments explaining *why*, which is what made both features quick to add.
