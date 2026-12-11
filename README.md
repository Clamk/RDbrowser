# RD Browser

A search bar near the Windows clock: press **Ctrl+Alt+F**, type, and the folder or file opens. It is one PowerShell script (`RD_Bar.ps1`) in a shared NAS folder. Each PC runs its own copy and updates itself from the NAS.

## Files

| File | Role |
|---|---|
| `RD_Bar.ps1` | The program |
| `RD_Browser.ini` | Shared settings |
| `Setup/Setup.cmd`, `Setup/Uninstall.cmd` | Install / remove on a PC |
| `Setup/Nouveautes.txt` | "What's new" message, shown once to each person whenever its text changes |
| `tests/Check-RDBar.ps1` | Checks the program before a release (not needed on the NAS) |

**Install:** double-click `Setup\Setup.cmd` on the NAS. **Remove:** `Setup\Uninstall.cmd`, which also deletes that PC's personal settings.

## Use

| Type | Finds |
|---|---|
| `7`, `RD7`, `rd 007` | RD folder 7 (only RD007, never RD070: numbers are exact) |
| `PR12` | Protocol 12 (PDF / Word) |
| `ALP2`, `ALP-002`, `IL-6`, `alp 2` | That exact code, in every location (with a space: if no name has that code, the word and the number, as for `essai 42`) |
| `elisa`, `lyse cell`, `alpha` | Names with all these words, each from its start (`lyse` finds "Lyse", not "Analyse"), in every location; a client's name finds its projects |
| `pr12 elisa`, `essai 42` | A number or code with words: both must be in the name |
| `stabilte` | Nothing exact: names one typing mistake away, labelled "résultats approchants" (words of 5 letters or more) |

One result opens at once (never a guess); so does an RD number two folders share: the one opened last, else the first by name (another word reaches the other one, e.g. `rd42 copie`). Several results are listed: whole words before word starts; within each, recently opened items first, then by location and name. How it works: the "search" section near the top of `RD_Bar.ps1`.

- **Folder found:** on the left, shortcut cards for the files that exist (Ctrl+D/M/S/R); on the right, its other files. ↓ goes from the Dossier card to the other cards, then to the files; Entrée opens what is highlighted (the folder, at first). A key with nothing to open makes the box blink.
- **Protocol:** Ctrl+P = PDF, Ctrl+W = Word (or ↓ then Entrée for the Word).
- **Empty box:** your last 4 opened items (this PC only). Each has small squares for its key files (D, M, S, R; P, W for a protocol): click one, or press Ctrl+its letter on the highlighted item, to open that file. A small number means several files: a list opens to choose.
- **Keys:** ↑ ↓ Entrée to choose, Échap to go back one step (from a search, to your recent items), then to hide, Alt+1–6 for shared links, Alt+7–0 for your own links.
- **Icon menu (right-click):** Nouveautés, Redémarrer (applies an update), Quitter.

## Settings (`RD_Browser.ini`)

A text file, edited in Notepad. The bar reads it again when it opens, at most once a minute and out of sight, so a slow NAS never delays it. A change is applied the next time the bar is opened, once a minute has passed since its last read (the default shortcut included). Each line is `Name = value`, followed by optional `| Option=value` parts:

```ini
[QuickLinks]
Stocks = D:\A_DEFINIR\Stocks | Icon=carton
```

- Paths are typed normally, with one `\`. Spaces around `=` and `|` don't matter, so columns can be lined up.
- Lines starting with `#` are notes. The order of the lines is the order in the bar.
- A line the bar can't understand is skipped, and a red message names its line number. Everything else still works. If the file can't be read at all (NAS unreachable), the bar uses this PC's last copy and says so in red.

Sections:

- **[Settings]:** `Hotkey`, the default shortcut. Each person can choose their own with the keyboard button.
- **[SearchPaths]:** `Name = folder` (`..` = the folder above RD Browser; empty = not used yet). Options: `Prefix=RD` (numbered folders: RD, PR; none = client folders), `Files` (PDF/Word protocols, subfolders included). The first location with a prefix receives numbers typed alone. (The former option `Words` is no longer needed and is ignored: words are searched everywhere.)
- **[QuickLinks]:** `Name = file, folder or web address` (Alt+1–6, in order; empty = hidden). Option `Icon`: dossier, document, tableau, calculatrice, web, carton, rein, cellule, horloge, calendrier, fiole, microscope, thermometre, congelateur, pipette, tube, seringue, planning, liste, equipe.
- **[Buttons]** (shortcut cards): `Name = folder`, `file` or `none`. Options: `Pattern` (text in the file name; capitals, spaces, `_` and `-` are ignored), `Extensions` (separated by spaces: `.docx .pdf`), `Shortcut` (letter used with Ctrl).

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
**Safety net:** a new version that refuses to start is undone on each PC within a minute, and a message near the clock says so. A file with a typing mistake is never installed.
**Just after logging on**, the network drive can take a moment to connect: the bar waits for it (up to 90 seconds) so the update is not missed. Later starts (Redémarrer, a PC away from the office) do not wait.

## Troubleshooting

| What you see | What to do |
|---|---|
| Window closes, nothing happens | Another bar is running: quit it first |
| Red error with a line number | Typing mistake or old download: check step 2 |
| "Réglages partagés illisibles" | `RD_Browser.ini` missing from the NAS folder, or the NAS is unreachable |
| A PC keeps the old version after logging on | The network drive took over 90 seconds to connect: use Redémarrer (icon menu) |
| "Réglages (RD_Browser.ini) : ligne …" | That line of the settings file has a mistake; the rest works |
| "Emplacements inaccessibles" | Wrong path in `SearchPaths`, or the NAS is unreachable |

**Security:** every PC runs the NAS's `RD_Bar.ps1`, so only one or two people should be able to edit that folder.

**Code changes:** keep one file (the update copies only that one), saved as UTF-8 with BOM. The table of contents is at the top of the script. Reviews are in `docs/review-reports/`.
Before each release, run the checks (no NAS needed, nothing on the PC is changed); every line must say PASS. The window itself still needs a try on one PC (step 3).

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Check-RDBar.ps1
```
