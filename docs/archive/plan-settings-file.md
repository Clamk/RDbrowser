# Plan: replace the JSON settings file with a plain text file

Status: **done.** Decisions: file `RD_Browser.ini`, English names, JSON support removed with no transition period (backups handled by the owner). Kept for the record.

## Why

The shared settings `RD_Browser.config.json` are hard to edit by hand. Every `\` must be typed twice, and a missing comma or bracket makes the whole file unreadable. The goal is a file anyone can edit in Notepad without breaking it.

## The new file

Name (to confirm): `RD_Browser.ini`, in the same NAS folder as `RD_Bar.ps1`.

```ini
# RD Browser - shared settings. Lines starting with # are notes and are ignored.
# Format: Name = path | Option=value | Option ...
# The order of the lines is the order in the bar (links Alt+1..6, shortcut cards).

[Settings]
Hotkey = Ctrl+Alt+F

[SearchPaths]
# Prefix = numbered folders (RD7, PR12). No prefix = client folders.
# Words = also search names by word. Files = PDF/Word protocols, subfolders included.
RD         = ..  | Prefix=RD
Protocoles =     | Prefix=PR | Words | Files
Clients    =

[QuickLinks]
Dossiers RD = D:\Github\Testing place
Stocks      = D:\A_DEFINIR\Stocks   | Icon=carton
Cellules    = D:\A_DEFINIR\Cellules | Icon=cellule
Calculateur = https://clamk-tools.github.io/Converter/ | Icon=calculatrice
Lien 5      =
Lien 6      =

[Buttons]
# Name = folder / file / none
Dossier       = folder | Shortcut=D
Manip         = file   | Pattern=manip         | Extensions=.xlsx .xlsm .xls | Shortcut=M
Study Plan    = file   | Pattern=plan          | Extensions=.docx .doc .pdf  | Shortcut=S
Rapport final = file   | Pattern=rapport final | Extensions=.docx .doc .pdf  | Shortcut=R
Bouton 5      = none
Bouton 6      = none
```

### Rules

- Paths are typed normally, with a single `\`.
- Each line reads as `Name = value`, then optional `| Option=value` parts. Only the first `=` separates the name, so web addresses containing `=` still work. `|` cannot appear in a Windows path, so it is a safe separator.
- An option without `=` (`Words`, `Files`) means "on".
- `Extensions` takes a list separated by spaces.
- Blank lines and lines starting with `#` are ignored.
- Spaces around `=` and `|` don't matter, so columns can be lined up.
- Lines keep their order, which matters for Alt+1–6, Ctrl+1–6 and "digits alone go to the first numbered location".

### Mistakes

- **One bad line** (no `=`, unknown section or option, outside a section): that line alone is skipped. The bar shows a red message naming the line number, and everything else works.
- **File unreadable** (NAS unreachable): this PC's last good copy is used, as today.
- **Accents** (é, è): the file is read as UTF-8, which is Notepad's default. If someone saves it in the old "ANSI" encoding, the bar notices and reads it that way, so accents still display correctly.

## Changes to the code (`RD_Bar.ps1`)

The rest of the program keeps working unchanged. The new reader produces exactly the same internal settings the JSON produced.

1. **New function `ConvertFrom-Settings`** (~50 lines, in the install/uninstall section next to `Read-Config`): turns the text into the same settings as today, and collects the line warnings.
2. **`Read-Config`**: reads `RD_Browser.ini` if present, otherwise `RD_Browser.config.json` (transition only, see below). This PC's backup copy follows the same rule.
3. **Install** (line ~209): copies the `.ini` instead of the `.json`.
4. **Cog button / tray menu "Ouvrir les fichiers de RD Browser"** (line ~1432): selects the `.ini` in Explorer.
5. **Header comment** at the top of the script: names the new file.

## Changes to documents

- `README.md`: the "Settings" section describes the new file and drops the doubled `\` rule.
- `Setup/Nouveautes.txt`: one line for the person who edits the settings (optional, since most users never see the file).

## Transition and clean-up

PCs that haven't updated yet still read the JSON. So the switch happens in steps:

1. **Release 1:** new script plus `RD_Browser.ini` on the NAS. The JSON stays in place, untouched, for PCs still on the old version. The new version ignores the JSON as soon as the `.ini` exists. **During this period, change only the `.ini`.**
2. **About a week later**, once every PC has restarted: move `RD_Browser.config.json` to an `archive/` folder (on the NAS and in the repository).
3. **Release 2** (small): remove the JSON-reading code from the script, so only one way remains.

## Testing

There's no Windows PC here. I'll install PowerShell in the cloud workspace and check that:

- the new reader, given the converted file, produces exactly the same settings as the JSON does today;
- bad lines are skipped and named, and the rest still loads;
- web addresses with `=`, empty paths, accents and an ANSI-saved file all work;
- the script still passes the PowerShell syntax check, the same one the self-update uses.

You then test on one PC with the usual "Releasing a new version" steps from the README.

## Open questions

1. **File name:** `RD_Browser.ini` (double-click opens Notepad on Windows) or `RD_Browser.reglages.txt`?
2. **Section and option names:** keep the current English names (`SearchPaths`, `Prefix`, `Icon` …, same as the README), or switch to French (`[Recherche]`, `Préfixe`, `Icône` …)?
3. **JSON support after the transition:** remove it (release 2 above, the cleaner option), or keep it permanently as a fallback?
