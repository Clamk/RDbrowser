# Code Review: RD Browser (second pass)
*Date: 2026-12-07 (afternoon) · Focus: a full read of the code after all earlier findings were fixed; edge cases and speed on a slow or unreachable NAS · Previous review: [code-review-rdbrowser-2026-12-07.md](code-review-rdbrowser-2026-12-07.md)*

## Executive Summary
The code is in good shape and the earlier fixes hold up. This pass found two small bugs (shortcut cards briefly shown for files that do not exist; Ctrl+5 / Ctrl+6 giving an error instead of a blink) and four situations where a slow or unreachable NAS could make the bar pause or give a misleading message. **All findings are fixed in the same change.** None of it has run on Windows yet, and PowerShell could not be run while reviewing. **Test on one PC before putting it on the NAS** (see "To test" below).

## How it works (summary)
1. **Install** (`Setup\Setup.cmd`): copies `RD_Bar.ps1` to the PC (`%LOCALAPPDATA%\RD_Browser`) and adds start-up shortcuts.
2. **At each login, self-update:** the PC's copy is compared with the NAS copy by fingerprint. A NAS copy with no typing mistakes is adopted. If it then fails to start within a minute, the previous copy is put back and that version is not tried again on this PC.
3. **One bar per person:** a second one closes at once.
4. **Background list:** the names of RD folders, client projects and protocols are read in the background and refreshed when over a minute old. Typing searches only this list, so it never waits for the network.
5. **The search box:** what is typed is sorted into a number (RD/PR), a client code, letters alone, or words. The bar is always in one mode, and the screen and keys follow it.
6. **A folder found:** its files are read in the background. Cards for the key files that exist are on the left, the other files on the right.
7. **Per PC:** "Mes liens", colours, own shortcut, 4 recent items. **Shared:** settings and "Nouveautés".

## Findings

> **Severity guide:**
> 🔴 **Critical**: broken behaviour, data loss risk, or security hole
> 🟠 **High**: significant problem affecting correctness or maintainability
> 🟡 **Medium**: noticeable issue worth addressing
> 🔵 **Low**: minor improvement or style inconsistency

### Bugs

#### 🟡 1. Shortcut cards for missing files could appear briefly: **fixed**
**Location:** `Build-Tiles`
While a slow folder's files were being read, the Manip, Study Plan and Rapport final cards all showed, with an empty second line, even for files that do not exist. They vanished once the files arrived. This broke the rule that missing files are never shown. The cause is a PowerShell quirk: an empty value wrapped as a list counts as one item.
> **Done:** a card is shown only for files actually found.

#### 🟡 2. Ctrl+5 / Ctrl+6 in a folder gave a red error instead of a blink: **fixed**
**Location:** `Invoke-Button`
Ctrl+1 to Ctrl+6 also open the shortcut buttons by position. Buttons 5 and 6 are not set up (`"Type": "none"`), and pressing their key tried to open "nothing" because of the same quirk.
> **Done:** a button that is not set up makes the box blink, like any key with nothing to open. Ctrl+1–6 is now in the README.

### Speed on a slow or unreachable NAS

#### 🟡 3. The bar could pause each time the background list arrived: **fixed**
**Location:** the background list (`Start-ProjectScan`), `Get-Plain`
Each folder name was converted to an accent-free version (for word search) letter by letter, on the bar itself. With thousands of names that is estimated at up to a second, during which typing is not taken. It happened just after the bar opens, when people type.
> **Done:** one fast step per name (same result), done in the background together with the reading.

#### 🟡 4. Opening the bar waited for the NAS settings file: **fixed**
**Location:** `Show-Bar`
The settings file was read from the NAS before the window appeared. With the NAS unreachable, Windows can take several seconds to give up, so the shortcut seemed not to work.
> **Done:** the bar opens at once with the settings it has, and reads the file again in the background. New settings are applied as soon as they are read. The tray menu's "Ouvrir l'emplacement des dossiers RD" no longer reads the file either. The settings are still read directly once at start-up.

#### 🔵 5. One unreachable location was not reported: **fixed**
**Location:** the background list, `Render` ("none")
"Emplacements inaccessibles" only appeared when every location failed. With only the RD location down, `7` gave "RD007 introuvable", as if the folder did not exist.
> **Done:** the bar remembers which locations could not be read. When nothing is found, it names them: for RD7 / PR12 only the location searched, for a code or a word any of them.

#### 🔵 6. Typing a number read several folders on the way: **fixed**
**Location:** `Select-Folder`
Typing `123` could find and read RD001, RD012, then RD123, and each time the bar waited up to a quarter of a second, adding up to a lag on a slow NAS.
> **Done:** a folder's files are read only once typing pauses (0.15 s), and the bar never waits for them. The screen keeps what it showed and draws the folder in one go when its files arrive. If that takes over 0.4 s, it shows the folder with "Lecture des fichiers…", then the files.

### Smaller points

#### 🔵 7. Smaller points: **fixed**
- **Settings changed during a background read:** the list read for the old locations was kept. Now it is dropped and the new locations are read.
- **Two warnings at the same login:** when the shortcut could not be activated, the "update not applied" warning was never shown. Now the update warning comes first, with a short note about the shortcut.
- **A misleading comment:** an RD location without a `Path` means the RD Browser folder itself, not the folder above.

### Code structure
The three separate background readers (settings, list of folders, a folder's files) now share one helper, `Start-Background`, in a new "background work" section listed in the table of contents. One timer replaces three.

## To test on one PC (before the NAS)
1. **Normal use:** type `7`, a client code, a word. Open a folder, press Ctrl+M / Ctrl+D, Ctrl+5 (blink), Échap back to a list.
2. **Slow folder:** a folder with many files. The cards appear only for files that exist.
3. **NAS unplugged** (or a wrong `Path` for one location): the bar opens at once, and "introuvable" comes with "Emplacements inaccessibles : …" naming the location.
4. **Settings change:** edit the settings file while the bar is open, then reopen it. The change applies within a second.
5. **File names with square brackets** (e.g. `Manip [v2].xlsx`): check they open. Windows PowerShell may misread `[ ]`. Not changed in this pass.

## Still open (outside the code)
- **Write access to the RD Browser folder on the NAS:** one or two maintainers only (carried over from 2026-12-01, finding 2).

## What's Working Well
- **Fails gently:** missing or damaged personal files, settings with typing mistakes and unreachable locations never stop the bar.
- **Safe with typed text:** every search pattern escapes what is typed.
- **Self-update with a way back:** a broken version is never installed, and one that fails to start is undone.
- **Readable:** plain names, a table of contents, and comments that explain *why*.
