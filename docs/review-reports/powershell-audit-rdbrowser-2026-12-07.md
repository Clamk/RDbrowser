# PowerShell Audit: RD Browser
*Date: 2026-12-07 · Scope: `RD_Bar.ps1` (1,680 lines) and `RD_Browser.config.json`, plus the launchers that call them · Earlier reviews: [2026-12-01](code-review-rdbrowser-2026-12-01.md), [2026-12-07](code-review-rdbrowser-2026-12-07.md)*

> **How this audit was done, and its limits.** Every line of the script, the settings file, `Setup.cmd`, `Uninstall.cmd` and both earlier reviews were read, and the main paths were traced by hand (start-up, self-update, typing a search, opening a file, quitting). **Nothing was run.** The review ran on a Linux machine with no Windows PowerShell, and installing PowerShell there was refused. So no finding below has been confirmed by running it. Each one says whether it is **confirmed by reading the code**, **likely**, or **to measure**. Timing claims are estimates until they are measured on a Windows PC (section 11 gives the commands).

> **Status at the end of 2026-12-07:** the quick wins (section 10) and the code shortening that was agreed are done on branch `claude/amazing-keller-rwkibo`. The script went from 1,680 to 1,624 lines, and nothing people see should change, apart from three things: the new messages, the Alt numbers, and the icon if WPF draws it slightly differently. **Not yet tested on Windows:** test it on one PC before it goes on the NAS (README, "Releasing a new version").
> - **Done:** K1 (BOM check, fingerprint of the copy, marker cleared, errors shown and the previous copy put back), K2, K4, K6, K9 (except the protocol refresh point, left as is), and the ✏️ items in section 9 (`$S.Kind`, the `On` style, `Get-Live`, all `$S` fields declared together).
> - **Shortened:** the French usage notes at the top (now in the README only); the app icon is now drawn from the same kidney shape as the window (WPF) instead of a second, step-by-step copy; the spare "RD" tray icon is replaced by the standard Windows icon; the old setting names (`RDPath`, `RootPath`, `ClientPath`, `ProjectsPath`) and the old `Nouveautes.txt` location are removed. Without any settings file, the built-in defaults now include an RD location at `..`.
> - **Kept on purpose:** the icon refresh at every start, because PCs whose `.ico` file still holds the old "RD" picture need it. The shared layout for the file list and the cards was also kept apart: on closer reading the two differ in almost every detail (size, fonts, colours when selected), so sharing would save under 10 lines and risk visible changes.
> - **Phase 2, done the same day (not yet tested on Windows):**
>   - **K3:** one pool of up to 4 background workers, opened at start-up and shared by the folder reads and the list of folders.
>   - **K5:** a changed shared shortcut is now registered at the next opening. If another program already has it, the old one stays.
>   - **K7:** only the locations that could not be read are named. A folder that cannot be read says so, instead of "Aucun fichier".
>   - **Safe saving:** every personal file of the PC, and the PC's copy of the settings, is written to a temporary copy and then swapped in (`Save-File`), always in UTF-8 with BOM.
> - **Still open:** K8 (settings read from the NAS at each opening). It waits for a measurement on a PC away from the NAS, or for your answer on whether laptops are used off-site.

---

## 1. Executive summary

The script is in **good condition** for a tool that grew through many rounds of changes. The sections are clear, the names are plain, and the comments explain *why*. The earlier reviews already removed most of the duplicated logic and the scattered on/off switches. The slow network reads run in the background, everything a person types is escaped before it is searched, and a broken update is caught and undone. This audit found **no bug that gives a wrong search result or loses shared data**.

What is left falls into four groups:

1. **The self-update could be made safer at low cost** (finding K1). In particular, a file saved without the "UTF-8 with BOM" encoding would still be installed on every PC and garble all French accents. Nothing currently catches this.
2. **Two likely sources of slowness have simple fixes** (K2, K3). Removing accents from folder names is done one letter at a time, and a new background worker is started for every folder shown. Both should be measured on Windows before and after the change.
3. **A handful of small, confirmed inconsistencies** (K4–K9). Examples: an empty RD path does not mean "the folder above" as the comment says, and a changed shared shortcut is only half applied. None of them matters with today's settings.
4. **Some leftovers from earlier versions** (section 9) that can go once you confirm every PC has been updated.

**Performance:** fine for normal use. The two likely gains above are the only ones worth the effort. **Maintainability:** good. The largest risk to future changes is that there are no automated checks (section 11). **Security:** the code is careful. The real risk is outside the code: who can write to the NAS folder (carried over from 2026-12-01).

**About the "exactly two files" rule.** Today the program is one script and one settings file, as required. But it is not literally a two-file tool. Beside them on the NAS are `Setup.cmd`, `Uninstall.cmd` and `Nouveautes.txt`, and each PC keeps about ten small personal files in `%LOCALAPPDATA%\RD_Browser`: links, colours, shortcut, recent items, update markers. These are deliberate and already in use. **This audit proposes no new file and no change to these.** Merging the personal files into one would mean moving every person's existing data, for little gain.

---

## 2. Architecture and execution flow

### What runs, in order
| Step | Lines | What happens |
|---|---|---|
| 1. Start | 37–51 | Reads its parameters (`-Install`, `-Uninstall`, `-SourceDir`, `-Welcome`) and sets the paths of the personal files. `-SourceDir` is the NAS folder. The script itself runs from the PC's copy. |
| 2. Install / uninstall | 202–233 | Copies the script to the PC, creates the two shortcuts, starts the bar, then stops. Uninstall removes the shortcuts and the personal folder. |
| 3. Self-update | 235–278 | Only when running from the PC's copy. If the NAS script differs and has no typing mistakes, it replaces the PC's copy and starts it. If the new one dies before its window is up, the old one is put back. |
| 4. Single instance | 280–286 | A second bar started by mistake stops here. Then the settings are read and the shortcut icons are refreshed. |
| 5. Building the window | 288–765 | Search functions, two small C# helpers (global shortcut, Windows file picker), the window layout (XAML), icons, colour schemes. |
| 6. State and drawing | 767–913 | `$S` holds everything about the current situation. `$S.Mode` is one of eight modes, and `Render` draws the screen from it. |
| 7. Features | 915–1302 | Recent items, "Mes liens", "Nouveautés", right-click menus. |
| 8. Background list | 1304–1396 | Reads the names of every RD folder, client project and protocol on the NAS without blocking the window. Typing searches only this list. |
| 9. Actions and keys | 1398–1600 | Opening things, Entrée, Échap, ↑ ↓, Ctrl+letter, Alt+digit. |
| 10. Tray and run | 1602–1680 | Colours, tray icon and menu, global shortcut, the "started OK" marker for the self-update, then the window loop. |

### The main path: typing a search
`Box.TextChanged` → `Update-FromInput` → `Get-Query` decides what was typed (RD number, protocol, client code, word). Then `Find-NumberedFolder`, `Find-Projects` or `Find-ByWords` search the background list `$projIndex`, and the mode is chosen. With exactly one result, `Select-Folder` reads that folder's files in the background. It waits up to 0.25 s, so a fast folder is drawn in one go, and `Complete-FolderFiles` sorts the files into shortcut cards and the list. `Render` draws.

### Shared state
- **Script-level variables** (`$config`, `$locations`, `$buttons`, `$projIndex`, `$hk`, `$myList` …) are changed inside functions with `$script:`. This is done consistently, and no case was found where a change went to the wrong place.
- **`$S`** (a table) holds the bar's situation. Since the 2026-12-07 review a single `Mode` value drives the screen and the keys, which is a real improvement.
- **Settings:** the shared `RD_Browser.config.json` is read from the NAS each time the bar opens. A copy on the PC is used if the shared file cannot be read. The script **never writes the shared settings file**, so it cannot damage it.

---

## 3. Key findings (prioritised)

Kinds: 🐞 confirmed problem · ⚡ inefficiency (likely, to measure) · 🔧 worthwhile refactor · ✏️ optional tidy-up.

### K1. Self-update: four small gaps 🐞 · Reliability · **Medium**
**Location:** self-update, lines 243–278.
**Current:** the NAS script is fingerprinted, copied, checked for typing mistakes, installed, started, and undone if it dies before its window is up.
**Issues (all confirmed by reading):**
1. **Encoding is not checked.** Windows PowerShell 5.1 reads a file without the UTF-8 "BOM" mark as old Western encoding. Such a file has no typing mistake, starts normally and would be adopted on every PC, and every *é*, *à*, *«* would then show as garbage (`Ã©`). The safety net would not trigger, because the bar does start. The README asks for UTF-8 with BOM, but nothing enforces it. (The file in the repository does have the BOM today.)
2. **The fingerprint is taken from the NAS file, then the file is copied separately.** If the file changes between the two (an admin saving over it), the fingerprint does not describe the copy. Today's release method (rename) makes this unlikely.
3. **The "started OK" marker is not cleared before waiting.** If `version_ok.txt` already holds the new fingerprint, the old version stops waiting at once. That happens on the PC where the new file was tested from the NAS (README step 3). Low impact, since that PC already proved the version works.
4. **Any error in the whole block is ignored silently** (line 275). If the new copy is in place but cannot be started, the PC keeps running the old code in memory. At the next login it starts the new file directly, without the safety net, and nobody is told.

**Proposal:**
1. Refuse a copy whose first three bytes are not the BOM, with a message near the clock.
2. Take the fingerprint from the copied file.
3. Delete `version_ok.txt` just before starting the new version.
4. In the catch, put the error into `$updateRefused` so it is shown near the clock.

About 8 lines in total.
**Benefit:** a badly saved release cannot garble the whole lab's bars, and update failures become visible.
**Risk:** low. Test a normal update and a refused one (a file without BOM) on one PC.

### K2. Removing accents letter by letter, on the window ⚡ · Performance · **Medium (measure first)**
**Location:** `Get-Plain`, line 987. Called for every name each time the background list arrives (line 1372).
**Current:** each name is split into letters, and each letter goes through a PowerShell filter. For about 1,500 names of about 30 letters, that is around 45,000 filter calls. This runs on the window's own thread right after each refresh, and a refresh happens whenever the bar is opened after more than a minute.
**Issue:** this is probably the costliest step in the script. It could cause a short freeze just after the bar opens. This is an estimate, to measure.
**Proposal:** one line with the same result: `[regex]::Replace("$text".ToLowerInvariant().Normalize('FormD'), '\p{Mn}', '')`. `\p{Mn}` is exactly the "NonSpacingMark" category the current code removes.
**Benefit:** likely 50–100× faster for this step.
**Risk:** very low; same output. Check that "stabilite" still finds "Stabilité".

### K3. A new background worker for every folder shown ⚡ · Performance · **Medium (measure first)**
**Location:** `Select-Folder` line 1058, `Start-ProjectScan` line 1310.
**Current:** `[powershell]::Create()` starts a complete new PowerShell environment (a "runspace") each time a folder is found and each time the list is refreshed, then throws it away.
**Issue:** starting a runspace in Windows PowerShell 5.1 typically takes tens of milliseconds or more. That time counts against the 0.25 s that `Select-Folder` allows before showing "Lecture des fichiers…". So folders may show that message more often than the NAS alone would cause.
**Proposal:** open one small shared pool of workers at start-up (`[runspacefactory]::CreateRunspacePool(1, 2)`) and attach each job to it (`$ps.RunspacePool = $pool`). Everything else stays as it is.
**Benefit:** faster folder display and less CPU per search.
**Risk:** low to medium. Background code is the hardest part to test. Check fast folders, a slow folder, switching folders quickly, and Redémarrer.

### K4. An empty RD path does not mean "the folder above" 🐞 · Reliability · **Low**
**Location:** `Read-Config`, line 185.
**Current:** the comment says "RD keeps '..' as its default", but an RD location with `"Path": ""` resolves to the RD Browser folder itself. The same applies to the old settings without `RDPath`.
**Proposal:** when the RD path is empty, use `..`.
**Risk:** none with today's settings (`".."` is written explicitly).

### K5. A shared shortcut changed in the settings is only half applied 🐞 · Consistency · **Low**
**Location:** `Read-Config` line 197–199, `Show-Bar`.
**Current:** each opening re-reads `Hotkey`, but the key actually registered with Windows and the tooltip and tray labels stay the old ones until a restart. Starting and then cancelling "change shortcut" silently switches to the new one.
**Proposal:** after `Read-Config` in `Show-Bar`, if `$hotkey` changed and the person has no shortcut of their own, register the new one and call `Update-HotkeyLabels`. Or read `Hotkey` only at start-up and say so in the README.
**Risk:** low. It only affects people who never chose their own shortcut.

### K6. A 7th shared link would show "Alt+7", which opens "Mes liens" 🐞 · Consistency · **Low (latent)**
**Location:** `Build-Links` line 1104, keys at line 1583.
**Current:** shared links are numbered 1, 2, 3 … without a limit, but Alt+7 to Alt+0 belong to "Mes liens". With today's six links nothing is wrong.
**Proposal:** show no number after the 6th shared link.

### K7. Partial failures are not reported 🐞 · Reliability · **Low–Medium**
**Location:** scan timer line 1371; folder read line 1059.
1. "Emplacements inaccessibles" appears only when **every** location failed. If the Protocoles share is down but RD works, PR12 just says "introuvable".
2. A folder that cannot be read (no permission, NAS dropped) shows "Aucun fichier à la racine de ce dossier", which is misleading.

**Proposal:**
1. Keep the names of the locations that failed (the background job already reports them as errors) and show them when a search finds nothing.
2. Have the folder read return a "could not read" marker, and show "Dossier illisible".

**Risk:** low. Messages only.

### K8. The settings are read from the NAS on every opening, on the window ⚡ · Reliability · **Medium if laptops are used away from the NAS, else Low (measure first)**
**Location:** `Show-Bar` → `Read-Config` line 156.
**Current:** each time the shortcut is pressed, the shared settings file is read before the bar appears. On the network this takes milliseconds. When the NAS is unreachable (VPN down, off-site), Windows may wait several seconds before giving up, and the bar opens only after that.
**Proposal (only if the measurement shows a delay):** re-read the shared file at most once a minute, like the background list, and use the copy in memory in between.
**Risk:** low. Settings changes would take up to a minute to appear.

### K9. Smaller confirmed points 🐞 · **Low**
- **Case-only changes are not copied to the PC's fallback settings** (line 159): `-ne` ignores capitals. Use `-cne`.
- **When the shortcut fails to register, the "update not applied" message is never shown** (lines 1669–1675), because the two messages are alternatives. Show both.
- **Install may not stop an old bar** if the NAS path contains "-install" or "-uninstall" (line 144). Match ` -Install` and ` -Uninstall` with the leading space.
- **A protocol added a moment ago** is not found until the list is refreshed at the next opening. An RD folder added a moment ago triggers a refresh while typing (line 1011 versus 1014–1016). This is a small inconsistency. Align it only if anyone notices.

---

## 4. PowerShell best practices

| Topic | Assessment |
|---|---|
| **Function names** | All follow the PowerShell *Verb-Noun* form with approved verbs, except `Render` (and the tiny internal `IconPt`). **Do not rename `Render`:** the README's release check (step 2) looks for the line `^function Render`. |
| **`CmdletBinding`, parameter validation** | Not useful here. These are internal functions of a window program, never called by people from a console. Adding them would be clutter. **No change recommended.** |
| **Scope** | Consistent: reads use the script-level variable, and writes use `$script:`. The two small dialogs (`Show-News`, `Read-NewName`) let their buttons reach the dialog's local `$dlg` only because the dialog is modal. This works, but leave a comment there in case it is ever made non-modal. |
| **Collections and `$null`** | `@()` is used consistently to keep lists as lists, which is good. One harmless quirk: settings without `Buttons` give a list holding one empty entry, which is then ignored. |
| **Comparisons** | Correct use of `-in`, `-contains`, `-match` and of operator precedence (checked in `Render`, `Escape`, `Update-FromInput`). The one slip is `-ne` on text in K9. |
| **Output streams** | Unwanted output is consistently discarded (`[void]`, `$null =`). `Write-Host` appears only in install and uninstall, where a console is shown, which is appropriate. |
| **Strict mode** | Not used, and the code relies on that, since it reads properties of possibly empty values in many places. **Do not add `Set-StrictMode`:** it would break working code for no user benefit. |
| **Empty `catch { }`** | There are 20. Most are justified and commented (an icon, a preference file, a convenience list). Three deserve a visible message: the self-update (K1), the folder read (K7) and a damaged "Mes liens" file (section 6). |
| **Input safety** | Everything typed is escaped before it goes into a search pattern (`[regex]::Escape`), or restricted to letters and digits first. Good. |

---

## 5. Performance

| Item | Kind | Verdict |
|---|---|---|
| Accent removal letter by letter (K2) | Likely bottleneck | **Fix**: one line, same result |
| New worker per folder or list refresh (K3) | Likely, measurable | **Fix after measuring** |
| Settings read from the NAS at each opening (K8) | Only when the NAS is slow or unreachable | **Measure off-network**, then decide |
| Search filters on each key press (`Where-Object` over the list) | Probably a few to tens of ms for ~1,500 names | Leave as it is unless typing feels slow. `.Where({ })` would be 2–5× faster |
| Icon redrawn and rewritten at every start (`Update-ShortcutIcons`) | Small cost at login | Optional: skip when the file is already there (section 9) |
| Colour mixing, redrawing the screen, card building | Small lists, rare | **Already fine**, no change |
| Background list and folder files read off the window | | **Already good design** |

---

## 6. JSON handling

**Finding the file.** The shared settings are read from `-SourceDir` (the NAS folder), and the copy on the PC from `%LOCALAPPDATA%`. Paths in `SearchPaths` are resolved against `-SourceDir`, so **the current folder never matters**. That meets the requirement. `-SourceDir` defaults to the script's own folder (`$PSScriptRoot`). One caveat: someone running the PC's copy by hand without `-SourceDir` would get `..` resolved under `%LOCALAPPDATA%`. This happens only by misuse, and the shortcuts always pass `-SourceDir`.

**Reading.** The file is read with explicit UTF-8, so it works with or without a BOM. Unreadable JSON produces a red message and the last good copy is used, which is good. When there is no usable copy at all, minimal built-in defaults are used.

**Writing.** The shared file is **never modified** by the script. It is only copied as-is to the PC, so **there is no risk of losing shared settings**. Personal files (`recents.json`, `mes_liens.json`) hold flat lists, so the default `ConvertTo-Json` depth is enough. Single-item lists are written as lists (`-InputObject @(…)`), which is correct.

**Validation.** Lenient by design: unknown values are ignored rather than refused. Optional additions (Low), shown as a grey hint rather than an error:
- an `Extensions` entry without its dot (`"xlsx"` silently never matches),
- an unknown `Icon` name,
- two buttons with the same `Shortcut`,
- a `Shortcut` of C, V, X, A or Z, which would take over copy and paste in the search box while a folder is shown.

**Personal files.** These are written in place. A crash during writing would leave a damaged file. For `recents.json` that is harmless. For `mes_liens.json` the damaged file is read as "no links", and the next "Ajouter un lien" then overwrites it, so the person's links are lost silently. **Proposal (Low):** write to a temporary name in the same folder and then rename it, and do not overwrite a file that could not be read.

**Schema.** No change proposed. Old keys (`RDPath`, `RootPath`, `ClientPath`, `ProjectsPath`) are still understood. See section 9 for whether to keep them.

---

## 7. Reliability and robustness

Already well handled:
- an unreachable NAS at start-up or during a search (background reads, clear messages),
- damaged personal files (empty lists, no crash),
- a second bar (single instance per Windows session),
- a broken update (refused, or undone within a minute),
- a shortcut already taken by another program (tray message, keyboard button),
- protocols with several PDF or Word files (newest kept),
- Excel's temporary `~$` files and hidden system files left out.

Gaps: K1, K7 and K8 above, and the damaged "Mes liens" case in section 6.

**Known limit of the self-update safety net** (already documented in the earlier review): a new version that runs for more than a minute and only then fails is not undone.

**Windows compatibility.** The script targets Windows PowerShell 5.1, which is built into Windows 10 and 11 and always called by full path, so PowerShell 7 is never used by accident. Nothing used is newer than 5.1 (`::new()`, `Get-ItemPropertyValue`, `TryOpenExisting` all exist there). No administrator rights are needed. Everything is per user, and the one registry read is in the user's own branch (light or dark mode). External programs used: `powershell.exe`, `explorer.exe`, the WScript shell for shortcuts. All are standard Windows parts.

**Clean-up.** The window, tray icon, shortcut and background workers are released properly. Only the tray icon handle is never freed, a one-time cost that is not worth fixing.

---

## 8. Security

| Point | Verdict |
|---|---|
| **Who can write to the NAS folder** | 🟠 **The real risk** (carried over from 2026-12-01). Every PC runs whatever `RD_Bar.ps1` is on the NAS, and the settings' `QuickLinks` can point to any program. Only one or two maintainers should have write access. This is an action on the NAS, not in the code. |
| Typed text | Safe: escaped before searching, and never run as a command. |
| Paths passed to new PowerShell windows | Safe: quoted. `Setup.cmd` already avoids the "trailing backslash before a quote" trap for drive roots. |
| `-ExecutionPolicy Bypass` | Needed for a script run from a shortcut. It applies to this process only and gives no extra rights. |
| Elevation | None needed or used. |
| Credentials, secrets | None in the code or settings. |
| Temporary files | Only in the person's own `%LOCALAPPDATA%`. |
| Destructive actions | Uninstall deletes only `%LOCALAPPDATA%\RD_Browser` and the two shortcuts, both built from fixed names. "Stop the old bar" affects only the person's own Windows session. |

No further protection is recommended. Anything more, such as signing the script, would complicate releases for a small team without a matching gain, as long as NAS write access is limited.

---

## 9. Technical debt

| Item | Location | Recommendation |
|---|---|---|
| **`$S.Kind`** is written but never read | line 1006 | Remove (✏️). |
| **Row field `On`** is always true. The "dimmed row" style that uses it can never appear | lines 582–587, 810, 884 | Remove the style. The click handlers' `if ($d.On)` actually means "a row was clicked", so write it as `if ($null -ne $d.I)` (✏️). |
| **`Get-Live`** now only returns 0…n-1, a leftover from when some rows could be dimmed | lines 800, 1092–1097, 1446 | Simplify `Move-Sel` and `Invoke-Row` to use the count (🔧, low). |
| **State fields created outside the `$S` declaration** (`MsgText`, `MsgErr`, `HoverSaved`, `EditIdx`) | lines 785, 1400, 1515 | Declare them with the others, so the state is listed in one place (✏️). |
| **Old setting names** (`RDPath`, `RootPath`, `ClientPath`, `ProjectsPath`) | lines 178–182 | Keep until you confirm that the NAS settings and every PC's fallback copy have `SearchPaths`. Then remove (5 lines). |
| **`Nouveautes.txt` next to the script** (from before the `Setup` folder) | line 1175 | Remove the second location once you confirm no old file remains on the NAS. |
| **Icon migration at every start** (redraws the `.ico`, rewrites both shortcuts) | lines 128–139, 286 | When every PC shows the kidney icon, reduce it to "only if the `.ico` is missing". |
| **Spare "RD" letters tray icon** (18 lines) | lines 1618–1634 | It uses the same drawing library as the main icon, so it would probably fail in the same cases. It could become one line (`[Drawing.SystemIcons]::Application`). Optional. |
| **Background list instructions passed as text** joined with `|` | lines 192–195, 1314 | A location name containing `|` would break it. Pass the location objects directly (🔧, low). |
| **Confusing internal names**: `Enterprise` (= group label shown in grey), `$projIndexRoot` (holds the list's settings key), `$S.Rd` (= label of any search) | various | Rename only if those parts are being changed anyway. |
| The kidney drawn twice (path text for the window, drawing steps for the icon file) | lines 54, 79–91 | **Intentional:** the drawing library cannot read the path text. Keep it. |

No superseded function, duplicate implementation or obsolete workaround remains beyond the items above. The earlier reviews already removed the main ones (the classic window, the separate mode switches, the two card designs).

---

## 10. Quick wins (low risk, clear benefit)
1. **K2:** one-line accent removal.
2. **K1:** self-update checks (BOM, fingerprint of the copy, clear the marker, show errors).
3. **K9:** `-cne`; show both start-up messages; tighter install/uninstall match.
4. **K4:** empty RD path means `..`.
5. **K6:** no Alt number after the 6th shared link.
6. Section 9 ✏️ items: remove `$S.Kind`, the `On` style, and declare all `$S` fields together.

Together these come to roughly 30 changed lines, all inside `RD_Bar.ps1`.

## 11. Structural refactoring (all inside `RD_Bar.ps1`)
1. **One shared pool of background workers** (K3). This is the only structural change with a likely measurable gain.
2. **Settings kept in memory for up to a minute** (K8), only if the measurement justifies it.
3. **Clear reporting of partial failures** (K7): one small "what could not be read" list shared by the background list and the folder read.
4. **Safe writing of personal files** (section 6): one helper used by `Save-MyLinks`, `Add-Recent` and `Save-Pref`, replacing three similar write blocks.

**Not recommended:**
- splitting the file,
- adding `CmdletBinding`, `Set-StrictMode` or parameter validation everywhere,
- renaming `Render`,
- merging the personal files,
- signing the script,
- rewriting search loops for speed without a measured need.

### Validation: what exists and what to add
- **Today:** no automated tests. The only automatic check is the typing-mistake check inside the self-update. Testing is done by hand on one PC (README steps 2–4).
- **PSScriptAnalyzer** (Microsoft's free style checker) has never been run. Running it once on a Windows PC would be useful. Expect noise ("empty catch", "Render is not a verb", "state-changing functions should support -WhatIf") that should be ignored here. It checks style, not whether the bar works.
- **Pester** (automated tests) conflicts with your rule: test files would be extra `.ps1` files. See the questions below.
- **Baseline to record before any change** (on one Windows PC, about 15 minutes):

| Check | How |
|---|---|
| Search results | Type `7`, `RD7`, `PR12`, `ALP2`, `AL`, `ELISA`, `stabilite`, an unknown number. Note what each shows. |
| Folder view | Shortcut cards, the other files and their order, Ctrl+D/M/S/R, a key with no file (blink), Échap back to the list. |
| Protocol | Ctrl+P, Ctrl+W, Entrée. |
| Recent items | Open three things, empty the box, ↑ ↓ Entrée. |
| Settings | Put a typing mistake in the JSON: red message, old copy used. Remove a `SearchPaths` path. |
| NAS unreachable | Disconnect the network: message, and how long the bar takes to open. |
| Update | Release a harmless change: adopted. Release a file with a typing mistake: refused. |
| Timings (PowerShell window) | `Measure-Command { $p=[powershell]::Create(); [void]$p.AddScript({1}).Invoke(); $p.Dispose() }` (K3) · `Measure-Command { Get-Content '<NAS>\RD_Browser.config.json' -Raw }`, online and offline (K8) · the time to run `Get-Plain` over all folder names, before and after K2 |

## 12. Recommended roadmap

| Phase | Content | Risk | Validation |
|---|---|---|---|
| **0. Baseline** | Run the checklist and the three timings above. Run PSScriptAnalyzer once. | None | Note the results |
| **1. Quick wins** | Section 10 | Low | Parse check, plus the checklist on one PC, then the NAS |
| **2. Measured improvements** | K3 worker pool. K8 only if offline opening is slow. K7 messages. Safe personal-file writing. K5 shortcut. | Low–medium | The checklist, plus repeat the timings and compare |
| **3. Clean-up after confirmation** | Old setting names, old `Nouveautes.txt` location, icon migration, spare tray icon, objects to the background list | Low, but needs confirmation that every PC and the NAS are up to date | The checklist |
| **Outside the code** | Limit write access to the NAS folder | None | Ask IT |

---

## Questions before any change
1. **Should Phase 1 be implemented now?** It is about 30 lines, on a separate branch, tested by you on one PC before the NAS.
2. **Is RD Browser used on laptops away from the NAS?** If yes, K8 moves up to Medium.
3. **Testing within the two-file rule:** which do you prefer?
   - (a) A written checklist in `docs/` (Markdown only, no code). This is my recommendation.
   - (b) A hidden `-SelfTest` option inside `RD_Bar.ps1` that checks the search rules without opening the window.
   - (c) Pester test files kept only on the maintainer's PC, never on the NAS or in the repository.
4. **Have all PCs been updated** to the kidney icon and `SearchPaths`? This decides Phase 3.
