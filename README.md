# RD Browser

A search bar near the Windows clock: press **Ctrl+Alt+F**, type, and the folder or file opens. It is one PowerShell script (`RD_Bar.ps1`) in a shared NAS folder. Each PC runs its own copy and updates itself from the NAS.

## Files

| File | Role |
|---|---|
| `RD_Bar.ps1` | The program |
| `RD_Browser.config.json` | Shared settings |
| `Setup/Setup.cmd`, `Setup/Uninstall.cmd` | Install / remove on a PC |
| `Setup/Nouveautes.txt` | "What's new" message, shown once to each person whenever its text changes |

**Install:** double-click `Setup\Setup.cmd` on the NAS. **Remove:** `Setup\Uninstall.cmd`, which also deletes that PC's personal settings.

## Use

| Type | Finds |
|---|---|
| `7`, `RD7` | RD folder 7 |
| `PR12` | Protocol 12 (PDF / Word) |
| `ALP2`, `AL` | Client project ALP002 / all codes starting with AL |
| `ELISA` | Names containing the word |

- **Folder found:** on the left, shortcut cards for the files that exist (Ctrl+D/M/S/R); on the right, its other files. Entrée opens the folder. A key with nothing to open makes the box blink.
- **Protocol:** Ctrl+P = PDF, Ctrl+W = Word.
- **Empty box:** your last 4 opened items (this PC only).
- **Keys:** ↑ ↓ Entrée to choose, Échap to go back or hide, Alt+1–6 for shared links, Alt+7–0 for your own links.
- **Icon menu (right-click):** Nouveautés, Redémarrer (applies an update), Quitter.

## Settings (`RD_Browser.config.json`)

Read each time the bar opens. Type every `\` twice (`"N:\\Protocoles"`). If the file has a typing mistake, the bar uses its last good copy and shows a red message.

- **SearchPaths:** `Name`, `Path` (`".."` = the folder above RD Browser), `Prefix` (RD, PR: numbered folders; none = client folders), `"Words": true` (word search), `"Files": true` (PDF/Word protocols, subfolders included).
- **QuickLinks:** `Name`, `Path` (file, folder or web address), `Icon`: dossier, document, tableau, calculatrice, web, carton, rein, cellule, horloge, calendrier, fiole, microscope, thermometre, congelateur, pipette, tube, seringue, planning, liste, equipe.
- **Buttons** (shortcut cards): `Label`, `Type` (folder / file / none), `Pattern` (text in the file name; capitals, spaces, `_` and `-` are ignored), `Extensions`, `Shortcut` (letter used with Ctrl).
- **Hotkey:** the default shortcut. Each person can choose their own with the keyboard button.

Each PC also keeps its own links, colours, shortcut and recent items in `%LOCALAPPDATA%\RD_Browser`.

## Releasing a new version

1. Open **https://github.com/Clamk/RDbrowser/raw/main/RD_Bar.ps1**, press Ctrl+S, and save it in the NAS folder as `RD_Bar New.ps1` (Save as type: All files).
2. Check it is the right file. The number printed must match the one given with the release:
   `(Select-String -Path "<folder>\RD_Bar New.ps1" -Pattern '^function Render').LineNumber`
3. Quit your bar (icon → Quitter), then test in a Windows PowerShell window:
   `powershell -NoProfile -ExecutionPolicy Bypass -STA -File "<folder>\RD_Bar New.ps1"`
   Red text means an error: send it. No red text means the bar is running: try the changes.
4. Go live: rename `RD_Bar.ps1` → `RD_Bar old.ps1`, then `RD_Bar New.ps1` → `RD_Bar.ps1`. PCs update at their next start, or straight away with Redémarrer. Delete `RD_Bar old.ps1` after a few days.

**Going back:** put `RD_Bar old.ps1` back as `RD_Bar.ps1`.
**Safety net:** a new version that refuses to start is undone on each PC within a minute, and a message near the clock says so. A file with a typing mistake, or not saved as UTF-8 with BOM (accents would be unreadable), is never installed; the reason is shown near the clock.

## Troubleshooting

| What you see | What to do |
|---|---|
| Window closes, nothing happens | Another bar is running: quit it first |
| Red error with a line number | Typing mistake or old download: check step 2 |
| "Réglages partagés illisibles" | Typing mistake in the settings file |
| "Emplacements inaccessibles" | Wrong path in `SearchPaths`, or the NAS is unreachable |
| "Impossible de lire les fichiers de ce dossier" | No permission on that folder, or the network dropped |

**Security:** every PC runs the NAS's `RD_Bar.ps1`, so only one or two people should be able to edit that folder.

**Code changes:** keep one file (the update copies only that one), saved as UTF-8 with BOM. The table of contents is at the top of the script. Reviews are in `docs/review-reports/`.
