# Code review: RD Browser
*Date: 2026-12-01 · Focus: safety, efficiency, cleanliness (plus architecture, code quality, bugs)*

## Executive summary
RD Browser is a small Windows tool: a search bar near the clock that finds RD folders, client projects and protocols on the NAS and opens their files. The code is in good shape for a tool of this size: user input is handled safely, slow network reads happen in the background, and each person's settings are kept separate from the shared ones. The review found one real bug (the file list was not sorted by type), one safety point that depends on NAS permissions rather than on code, and a few efficiency and tidiness issues. All code findings marked "fixed" below were corrected in the same change; **the most important remaining action is on the NAS: limit who can write to the RD Browser folder** (finding 2).

## Project overview

| | |
|---|---|
| **Type** | Windows desktop tool (tray icon + search bar), installed per user |
| **Language** | PowerShell 5.1, with WPF/WinForms for the interface and two small embedded C# helpers |
| **Size** | 1 main script (`RD_Bar.ps1`, ~1,450 lines), 2 launchers (`Setup.cmd`, `Uninstall.cmd`), 1 settings file, 2 help/news text files |
| **Tests** | None automated; tested by hand on Windows, plus a browser simulator of the interface |

How the parts fit: `Setup.cmd` copies `RD_Bar.ps1` to each PC (`%LOCALAPPDATA%\RD_Browser`) and creates start-up shortcuts. At each start, the bar compares its copy with the shared one on the NAS and adopts the shared one if it is newer and free of syntax errors. Settings (`RD_Browser.config.json`) and news (`Nouveautes.txt`) are read from the shared folder; each person's preferences (colours, shortcut, "Mes liens") stay on their own PC.

## Findings

> **Severity:** 🔴 Critical — broken or unsafe · 🟠 High — real problem · 🟡 Medium — worth addressing · 🔵 Low — minor

### Bugs & logic errors

#### 🟠 1. The folder's file list was not sorted by type — **fixed**
**Location:** `RD_Bar.ps1`, `Get-FolderFiles` (line 282 before the fix)
A comment had been placed after the `|` sign that passes the list on to the sorting step, so PowerShell treated that sign as part of the comment. The list was shown in Windows' own order instead of Excel → Word → PDF → … → newest first.
> **Done:** the comment moved; the list is sorted again.

#### 🟡 3. A settings file that cannot be read was ignored silently — **fixed**
**Location:** `RD_Bar.ps1`, `Read-Config`
If `RD_Browser.config.json` had a typing mistake, or the NAS was unreachable, the bar quietly used an old copy kept on the PC since installation, or built-in defaults. People saw missing links or wrong search locations with no explanation (this contributed to the confusion with the old IP-address installation).
> **Done:** the bar now shows, in red in the bottom strip, *"Réglages partagés illisibles (...) : reason - copie de ce PC utilisée."* And whenever the shared file is read successfully, the copy on the PC is refreshed, so a fallback is never out of date.

### Safety

#### 🟠 2. Anyone who can write to the shared RD Browser folder can run code on every colleague's PC — **action on the NAS**
**Location:** `RD_Bar.ps1`, self-update (lines 197–216) and `Open-Target` (quick links)
This is how automatic updates work: each bar adopts the `RD_Bar.ps1` it finds in the shared folder. The same applies to quick links in the settings file, which can point to any program. That is fine as long as only trusted people can **change** files in that folder. If everyone can write there, a mistake or a malicious file would reach every PC at the next start.
> **Recommendation:** on the NAS, give **write** access to the RD Browser folder to one or two maintainers only; everyone else needs **read** access. Nothing to change in the code.

What was checked and is fine: everything typed in the search box is "escaped" before being used in a search pattern (it cannot be turned into a command); the news text is shown as plain text, never interpreted; no passwords or personal data are stored or sent anywhere; quitting other bars only ever touches the current user's own session.

### Efficiency

#### 🟡 4. RD searches read the NAS on every keystroke — **fixed**
**Location:** `RD_Bar.ps1`, `Find-NumberedFolder`
For RD folders named like "RD007 Culture cellulaire", each key typed listed the whole RD folder on the NAS. On a slow network this makes typing lag.
> **Done:** the bar now looks first in the list of folder names it already reads in the background (instant). It only asks the NAS directly for a folder created in the last minute, which is not yet in that list.

Already efficient: client projects, protocols and word searches only use the background list; a folder's own files are read once, when it is found; the settings file is small and read once per opening.

### Architecture & cleanliness

#### 🟡 5. The old "classic window" duplicated the search with outdated rules — **archived**
**Location:** `RD_Browser.ps1`, `RD_Browser.cmd`
It only knew RD folders, had its own matching rules, and had fallen behind the bar. Keeping two programs in sync costs effort and causes confusion.
> **Done:** both files moved to `Archives/`, with `Archives/LISEZ-MOI.txt` explaining why and how to restore them if ever needed.

#### 🟡 6. One large script
**Location:** `RD_Bar.ps1` (~1,450 lines: install, update, icon drawing, search, interface)
It is well commented and organised in sections, but it is long. Splitting it into several files would make it easier to work on, **but** the automatic update currently copies only `RD_Bar.ps1`, so splitting would mean changing the update too. Not worth doing now; worth keeping in mind if the tool keeps growing.

#### 🔵 7. Leftovers and outdated comments — **fixed**
Two unused variables (`$codeRoots`, `$projRoot`), one unused calculation in `Render`, and two comments that named things that no longer exist (`Set-Theme`, `ClientPath`).

#### 🔵 8. Some errors are ignored on purpose, without a trace
There are about a dozen places where an error is deliberately ignored (an icon that cannot be drawn, a folder that cannot be opened). Each is reasonable on its own, but when something goes wrong there is no record to look at. A small log file in `%LOCALAPPDATA%\RD_Browser` would help future troubleshooting. Optional.

#### 🔵 9. Uninstalling also deletes personal links
`Uninstall.cmd` removes `%LOCALAPPDATA%\RD_Browser`, which includes "Mes liens", colours and shortcut. This is documented and expected, but there is no warning. Optional.

## Summary table

| # | Severity | Area | Finding | Status |
|---|---|---|---|---|
| 1 | 🟠 High | Bug | File list not sorted by type | Fixed |
| 2 | 🟠 High | Safety | Write access to the shared folder = code on every PC | **Action on the NAS** |
| 3 | 🟡 Medium | Bug | Unreadable settings ignored silently | Fixed |
| 4 | 🟡 Medium | Efficiency | NAS read on every keystroke for RD | Fixed |
| 5 | 🟡 Medium | Cleanliness | Outdated classic window | Archived |
| 6 | 🟡 Medium | Architecture | One large script | Noted |
| 7 | 🔵 Low | Cleanliness | Unused variables, outdated comments | Fixed |
| 8 | 🔵 Low | Cleanliness | Errors ignored without a trace | Optional |
| 9 | 🔵 Low | Safety | Uninstall deletes personal links without warning | Optional |

## Remaining actions
1. **🟠 NAS permissions (finding 2):** limit write access to the RD Browser folder to one or two maintainers.
2. **🟡 Test on Windows:** the fixes above were checked by reading the code, not on Windows. After updating, check that a folder's files are listed Excel first, then Word, PDF…; that a deliberate typing mistake in the settings file shows the red message; and that typing an RD number feels instant.
3. **Optional:** a small log file (finding 8); a warning before uninstalling (finding 9).

## What's working well
- **Safe self-update:** a new version is checked for errors before being adopted, and the bar now says so if it refuses one.
- **Careful handling of what people type:** every search pattern escapes the typed text.
- **Fast on the network:** the slow part (reading hundreds of folders on the NAS) happens in the background, so typing only searches a list in memory.
- **Clear separation:** shared settings on the NAS, personal preferences on each PC, explained in French in `Aide_reglages.txt`.
- **Readable code:** sections, plain names and comments explaining *why*, which makes changes like the ones above quick and low-risk.
