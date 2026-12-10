# Review Actions: RD Browser
*Generated: 2026-12-08T23-44-50 · Source: docs/review-reports/code-review-rdbrowser-2026-12-08.md*

> **Status 2026-12-09: done.** Both components, the three Medium items and the Low items were applied on branch `claude/awesome-hypatia-l0hd3o`; results in the review report, "Results after the changes".

## Overview
RD Browser is a PowerShell/WPF search bar for RD folders, protocols and client projects on the NAS. This remediation covers 2 High findings, both about speed on the window thread: the folder-list preparation (`$scanTimer`) and the settings read on each opening (`Show-Bar` → `Read-Config`). Medium findings are listed as optional scope.

## Components

### ProjectIndex (folder list: background reading and preparation)
**File:** `RD_Bar.ps1` (lines 1494–1585; `Get-Plain` 1169–1172)
**Role:** reads every search location's folder and document names in the background, then keeps them in memory for typing searches.

**Fixes required:**
- 🟠 **Bar freezes when the refreshed list arrives** (`RD_Bar.ps1:1562`, `RD_Bar.ps1:1169`). Build `Plain` (lower case, accents removed) as a property when each item is created **inside** the background script, and sort there too. `$scanTimer` then only assigns the list. Rewrite the plain-name code as a `foreach` + `StringBuilder` loop (the background script needs its own copy, since functions are not shared with readers).
- 🔵 (bundled) Keep the protocols (`Docs` set) as a separate `$projDocs` list when the list arrives, and use it in `Get-RecentMinis` (`RD_Bar.ps1:1143`) and `Update-FromInput` (`RD_Bar.ps1:1198`).

**Acceptance criteria:**
- With a sample of 3,000 names, the `$scanTimer` tick takes under 50 ms (measured in the check script).
- `Get-Plain 'Stabilité ÉLISA'` and the background copy both give `stabilite elisa`.
- Word, code, number and protocol searches give the same results as before on the sample folders.

---

### SettingsLoader (settings at each opening)
**File:** `RD_Bar.ps1` (`Read-Config` lines 216–274; `Show-Bar` line 1599; tray menu line 1845)
**Role:** reads `RD_Browser.ini` from the NAS (fallback: the PC's copy) and derives locations, buttons and the shortcut.

**Fixes required:**
- 🟠 **Opening the bar waits for the NAS** (`RD_Bar.ps1:1599`). At opening, re-read the shared settings only if the last read is over 60 s old, and do the NAS read in a background reader. When it returns, apply it on the window (parse, update locations/buttons, `Update-ProjectIndex`, `Build-Links`, re-render) only if the bytes changed. Start-up keeps the current synchronous read (line 359).

**Acceptance criteria:**
- With `$SourceDir` pointing to a path that does not answer, `Show-Bar` returns in under 100 ms and the bar shows the PC's copy, with the existing "Réglages partagés illisibles" message once the background read fails.
- Editing `RD_Browser.ini` on the NAS is picked up at the first opening after the 60 s window, without restart.
- The PC's copy is still refreshed when the shared file changes.

---

## Integration Points
- **Both components share the background-reader mechanism.** If Medium finding 4 (a reusable set of 4 readers + one timer) is taken on, do it **before** SettingsLoader, so the settings read uses the shared mechanism instead of adding a fourth copy of the start/check/collect code.
- SettingsLoader must call `Update-ProjectIndex` after applying new settings: a changed `[SearchPaths]` changes `$scanKey`, which already resets the folder list.
- `$recentMinis` holds button numbers; if new settings reorder `[Buttons]`, clear `$recentMinis` when applying them so stale squares are not clicked.

## Design Decisions
- **Nothing reads the NAS on the window thread after start-up.** Start-up may (the window is not built yet); openings and typing may not.
- **Background readers return ready-to-use data.** Sorting and derived fields (plain names) are computed in the reader, not in the timer tick.
- **One refresh rule:** "older than 60 s, refreshed in the background on opening" applies to both the folder list and the settings.
- No change to `RD_Browser.ini`, the per-PC files, or what people see.

## Implementation Notes
- Order: ProjectIndex first (largest gain, no change in behaviour), then the check script (Medium 8), then readers (Medium 4), then SettingsLoader.
- Windows PowerShell 5.1 is slower than the PowerShell 7 used for measuring; re-measure on one office PC with the check script.
- Risk: background readers do not see script functions; any helper used there (plain names) must be included in the reader's own script.
- Medium findings, optional scope:
  - 3. Word search as a plain loop (`Find-ByWords`, `RD_Bar.ps1:1179–1183`); ~190 ms → ~8 ms per key at 3,000 folders.
  - 4. One reusable set of 4 background readers and one check timer, replacing three copies (`RD_Bar.ps1:1105`, `1248`, `1500`; timers `1088`, `1276`, `1556`).
  - 8. Keep the release checks in `tests\Check-RDBar.ps1` (syntax, XAML, settings parsing, square finding, timing on a 3,000-name sample).
- Full finding detail in: `docs/review-reports/code-review-rdbrowser-2026-12-08.md`
