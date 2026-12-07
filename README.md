# RD Browser

A small search bar for Windows that sits near the clock. You press a shortcut, type an RD number, protocol number, client code or a word, and it opens the folder or file straight away.

It is one PowerShell script (`RD_Bar.ps1`) placed in a shared folder on the NAS. Each PC runs its own copy and picks up new versions from the NAS by itself.

- To use the bar: [Using the bar](#using-the-bar)
- To change shared links, search locations or shortcut cards: [The settings file](#the-settings-file)
- To release a new version, test it, or fix a problem: [docs/MAINTENANCE.md](docs/MAINTENANCE.md)

---

## What is in this folder

| File | What it is |
|---|---|
| `RD_Bar.ps1` | The program. The only file that runs. |
| `RD_Browser.config.json` | Shared settings: where to search, quick links, shortcut cards, default shortcut key. |
| `Setup/Setup.cmd` | Double-click to install RD Browser on a PC. |
| `Setup/Uninstall.cmd` | Double-click to remove it from a PC, including that PC's personal settings. |
| `Setup/Nouveautes.txt` | The "Nouveautés" message, shown once to each person whenever its text changes. |
| `README.md`, `docs/` | This documentation and the code review reports. Not needed on the NAS. |

On the NAS, the RD Browser folder holds `RD_Bar.ps1`, `RD_Browser.config.json` and the `Setup` folder. That is all.

---

## Installing on a PC

1. On the NAS, open the RD Browser folder, then `Setup`.
2. Double-click `Setup.cmd`.
3. A black window says "Terminé". Press a key to close it.

The bar now runs near the clock and starts by itself at each login. The default shortcut is **Ctrl+Alt+F**.

Installing copies the program to the PC (`%LOCALAPPDATA%\RD_Browser`) and adds a Start menu shortcut and a start-up shortcut. Both point to the copy, and they remember where the shared folder is, so that the copy can update itself.

To remove it: double-click `Setup\Uninstall.cmd`. This also deletes that PC's own links, colours, shortcut and recent items.

---

## Using the bar

Open it with the shortcut (default **Ctrl+Alt+F**) or by clicking the icon near the clock.

### What you can type

| You type | It finds |
|---|---|
| `7`, `RD7`, `RD007` | The RD folder numbered 7. |
| `PR12` | Protocol 12: its PDF and/or Word file, in any subfolder of the protocols location. |
| `ALP2` | The client project with code ALP002 (in any client's folder). |
| `AL` | Every client project whose code starts with AL. |
| `ELISA`, `western` | Folders and protocols whose name contains that word, in the locations where word search is switched on. |

If several things match, a list appears: use ↑ ↓ and Entrée.

### When one RD folder is found

- **On the left**, a column of shortcut cards: the folder itself and its key files (Manip, Study Plan, Rapport final). Only files that exist get a card. Each card has a key: **Ctrl+D**, **M**, **S**, **R**.
- **On the right**, the folder's other files, sorted by type (spreadsheets, documents, PDFs …), newest first.
- **Entrée** with nothing highlighted opens the folder in Explorer. ↓ highlights a file.
- If a key has nothing to open (say Ctrl+R in a folder with no Rapport final), the search box blinks once.
- If two files match one card (two Manip files), pressing its key shows both to choose from.
- If a folder is slow to read, the folder card appears first with "Lecture des fichiers…", then the rest. A key pressed in the meantime still works once the files are there.

### When a protocol is found

Two cards: **PDF** (Ctrl+P) and **Word** (Ctrl+W). Entrée opens the PDF, or the Word file if there is no PDF.

### Récemment ouverts

When the box is empty, the bar shows the last 4 things you opened from it (RD folders, protocols, client projects), with how long ago. ↑ ↓ and Entrée show that item again. This list is kept on your PC only.

### Other keys and buttons

| Key / button | Does |
|---|---|
| Échap | Back one step (file list → folder → result list), or hides the bar. |
| Alt+1 … Alt+6 | The shared quick links (right-hand side). |
| Alt+7, 8, 9, 0 | The first four of your own links ("Mes liens"). |
| « Ajouter un lien » | Adds your own link (file, folder or web page). Right-click a link to rename, move or delete it. |
| Sun/moon button | Light or dark mode. |
| Palette button | Colour scheme (about twenty to choose from). |
| Keyboard button | Choose your own shortcut to open the bar. |
| Cog button | Opens the RD Browser folder with the settings file selected. |

### Right-click on the icon near the clock

- **Ouvrir l'emplacement des dossiers RD**: opens the RD folder location.
- **Nouveautés**: shows the "what's new" message again.
- **Redémarrer**: restarts the bar, which also applies a new version from the NAS.
- **Quitter**: closes the bar until the next login.

---

## The settings file

`RD_Browser.config.json`, in the shared RD Browser folder. The bar reads it again each time it opens, so changes apply without restarting.

Rules for editing it:
- Open it with Notepad. Keep the quotes, commas and brackets as they are.
- Every backslash is typed twice: `N:\Protocoles` is written `"N:\\Protocoles"`.
- A path can be complete (`"N:\\Protocoles"`) or relative to the RD Browser folder (`".."` = the folder just above it).
- If the file has a typing mistake, the bar keeps working with the last good copy and shows a red message saying so.

### SearchPaths: where to search

```json
"SearchPaths": [
  { "Name": "RD",         "Path": "..", "Prefix": "RD" },
  { "Name": "Protocoles", "Path": "N:\\Protocoles", "Prefix": "PR", "Words": true, "Files": true },
  { "Name": "Clients",    "Path": "N:\\Clients" }
]
```

| Field | Meaning |
|---|---|
| `Name` | Name shown in the bar. |
| `Path` | The folder to search. Empty = not used yet. |
| `Prefix` | For numbered folders: `RD` finds RD007, `PR` finds PR012. A number typed alone goes to the first location with a prefix. Without a prefix, the location holds client folders, each with project folders named by code (ALP002). |
| `"Words": true` | A word typed (ELISA) is also looked for in this location's names. |
| `"Files": true` | The location holds documents instead of folders (protocols): PDF and Word files, also in its subfolders (A, B …), grouped by number. |

### QuickLinks: the shared links (Alt+1 … Alt+6)

```json
{ "Name": "Stocks", "Path": "N:\\Stocks\\Stock.xlsx", "Icon": "tableau" }
```

`Path` can be a file, a folder or a web address. An empty `Path` hides the link.
Available icons: `dossier`, `document`, `tableau`, `calculatrice`, `web`, `carton`, `rein`, `cellule`, `horloge`, `calendrier`, `fiole`, `microscope`, `thermometre`, `congelateur`, `pipette`, `tube`, `seringue`, `planning`, `liste`, `equipe`.

### Buttons: the shortcut cards of a found folder

```json
{ "Label": "Manip", "Type": "file", "Pattern": "manip", "Extensions": [".xlsx", ".xlsm", ".xls"], "Shortcut": "M" }
```

| Field | Meaning |
|---|---|
| `Label` | Card title. |
| `Type` | `folder` opens the folder; `file` looks for a file; `none` = not used (hidden). |
| `Pattern` | Text the file name must contain. Capitals, spaces, `_` and `-` are ignored, so `rapport final` also finds `Rapport_Final_v2`. |
| `Extensions` | Allowed file types. |
| `Shortcut` | The letter used with Ctrl. |

### Hotkey

`"Hotkey": "Ctrl+Alt+F"` is the default shortcut for everyone. Anyone can choose their own with the keyboard button; that choice stays on their PC.

---

## What is kept on each PC

In `%LOCALAPPDATA%\RD_Browser` (removed by `Uninstall.cmd`):

| File | Holds |
|---|---|
| `RD_Bar.ps1` | This PC's copy of the program. |
| `RD_Browser.config.json` | A copy of the shared settings, used if the NAS cannot be reached. |
| `mes_liens.json` | This person's own links. |
| `recents.json` | The last 4 items opened. |
| `hotkey.txt`, `theme.txt`, `scheme.txt` | Own shortcut, light/dark mode, colour scheme. |
| `nouveautes_vues.txt` | Which "Nouveautés" message was already seen. |
| `RD_Browser.ico` | The kidney icon used by the shortcuts. |
| `RD_Bar.previous.ps1`, `version_ok.txt`, `version_annulee.txt` | The safety net for updates (see [docs/MAINTENANCE.md](docs/MAINTENANCE.md)). |
