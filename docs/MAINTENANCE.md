# RD Browser: maintenance guide

For the person who looks after RD Browser: releasing a new version, testing it, and what to do when something goes wrong.
How to use the bar and edit the settings: see the [README](../README.md).

---

## How updates reach every PC

1. Each PC runs its own copy of `RD_Bar.ps1`, in `%LOCALAPPDATA%\RD_Browser`.
2. When the bar starts (at login, or with right-click → Redémarrer), it compares its copy with `RD_Bar.ps1` in the shared folder on the NAS.
3. If the NAS file is different, the bar first checks it for typing mistakes. A file with a mistake is refused, and a message near the clock gives the line number.
4. A file without mistakes replaces the PC's copy. The old copy is kept as `RD_Bar.previous.ps1`.
5. **Safety net:** the old version waits up to one minute for the new one to confirm that its window is up (it writes `version_ok.txt`). If the new version stops before that, the old one is put back at once and keeps running. A message near the clock says so. That NAS version is then not tried again on this PC (`version_annulee.txt`) until the NAS file changes.

What the safety net does not catch:
- A version that starts and only fails later, for example when a particular button is pressed.
- The very first time a PC moves to a version that has the safety net, because the old code doing the move did not have it yet.

So **always test a new version on your own PC before putting it on the NAS.**

The settings file (`RD_Browser.config.json`) and the news (`Setup\Nouveautes.txt`) are read directly from the NAS. Changing them needs no new version.

---

## Releasing a new version

### 1. Download the new file

The latest version is always here (public, no login needed):
**https://github.com/Clamk/RDbrowser/raw/main/RD_Bar.ps1**

The browser shows it as text. Press **Ctrl+S** and save it in the shared RD Browser folder as **`RD_Bar New.ps1`**, with **Save as type: All files** (otherwise the browser may add `.txt`).

Your normal bar only looks for a file named exactly `RD_Bar.ps1`, so `RD_Bar New.ps1` affects no one.

**Check it is really the new file.** Browsers sometimes keep an old download or save the new one as `RD_Bar (1).ps1`. In PowerShell:

```
(Select-String -Path "<shared folder>\RD_Bar New.ps1" -Pattern '^function Render').LineNumber
```

The number must match the one given with the release. A different number means an old file.

### 2. Test it on your PC

1. Quit your bar: right-click the icon near the clock → Quitter. (Otherwise the test bar sees a bar already running and closes without a word.)
2. Open **Windows PowerShell** from the Start menu and run:

   ```
   powershell -NoProfile -ExecutionPolicy Bypass -STA -File "<shared folder>\RD_Bar New.ps1"
   ```

   Use this window rather than right-click → "Exécuter avec PowerShell": that one closes at once and hides any error.
3. Red text = an error. Copy it, including the line number, and send it to whoever made the change.
4. No red text and the window waits = the bar is running. Press the shortcut (Ctrl+Alt+F) and try what changed.
5. Quit the test bar the same way (right-click → Quitter).

The test copy reads `RD_Browser.config.json` from the same folder, so it searches the real locations as long as that file uses full paths (`N:\\...`). A path like `".."` is worked out from the folder the test file sits in.

### 3. Put it live

In the shared RD Browser folder:

1. Rename `RD_Bar.ps1` → `RD_Bar old.ps1` (kept in case you need to go back).
2. Rename `RD_Bar New.ps1` → `RD_Bar.ps1`.
3. If the release changes what people see, update `Setup\Nouveautes.txt` (see below).
4. Start your own bar (Start menu → RD Browser). It picks up the new version within a few seconds.
5. Colleagues get it at their next login, or straight away with right-click → Redémarrer.

After a few days without problems, delete `RD_Bar old.ps1`.

### Going back to the previous version

Rename `RD_Bar.ps1` → `RD_Bar broken.ps1` and `RD_Bar old.ps1` → `RD_Bar.ps1`. Each PC goes back at its next start. Send the broken file, or its error, to whoever made the change, then delete it.

---

## The "Nouveautés" message

`Setup\Nouveautes.txt` is shown once to each person, the next time their bar starts after the text changed. It can be shown again from the icon's menu (Nouveautés).

- Change it only when there is something worth telling everyone: any edit, even a comma, shows it to everyone again.
- Save it in UTF-8 (Notepad: Save as → Encoding: UTF-8) so accents display correctly.
- The window's title is always "Nouveautés". The text is shown as written, so start it with the month ("Décembre 2026") and use one line per change.

---

## Something is wrong

| What you see | Likely cause | What to do |
|---|---|---|
| No icon near the clock after login | The bar failed to start | Start menu → RD Browser. If it still does not appear, run the PowerShell test above with the PC's copy (`%LOCALAPPDATA%\RD_Browser\RD_Bar.ps1`) to see the error. |
| The test window opens and closes, nothing else | Another bar is already running | Quit it first (right-click → Quitter), then try again. |
| Red text "Accolade fermante manquante" or "Jeton inattendu", with a line number | The file has a typing mistake, or it is an old or broken download | Check the line number as in step 1. Download again if it does not match. |
| Message near the clock "La nouvelle version … n'a pas été installée" | The NAS file has a typing mistake: refused, the PC keeps its version | Put the previous file back on the NAS, report the error line. |
| Message near the clock "La dernière version … n'a pas pu démarrer" | The safety net undid an update | Same: put the previous file back, then test the new one as in step 2 to see the error. |
| Red message "Réglages partagés illisibles" | A typing mistake in `RD_Browser.config.json`, or the NAS cannot be reached | Check the quotes, commas and doubled backslashes. Until then the bar uses its last good copy. |
| "Emplacements inaccessibles" | A search path in the settings is wrong, or the NAS is not reachable | Check `SearchPaths` in the settings file. |
| A colleague's bar never updates | Their shortcut points to another shared folder (for example an old installation) | Ask them to run `Setup\Setup.cmd` from the right shared folder again. |

---

## Security

Every PC runs whatever `RD_Bar.ps1` is in the shared folder. **Only one or two people should be able to change files in the RD Browser folder on the NAS.** Everyone else needs read access only. This is set on the NAS by IT, not in the code.

---

## For whoever changes the code

- **One file.** The update copies only `RD_Bar.ps1`, so the program stays in one file. A table of contents at its top lists each section; each section starts with a line `# ------ name`.
- **Encoding.** `RD_Bar.ps1` must stay UTF-8 *with* BOM, or Windows PowerShell 5.1 misreads the accents. `Setup\Nouveautes.txt` is UTF-8 with BOM and Windows line endings.
- **The bar's situations.** The bar is always in exactly one mode (`$S.Mode`: empty, recent, loading, none, folder, protocol, chooseFolder, chooseFile), described at the start of the "state and rendering" section. The screen (`Render`) and the keys follow it.
- **No slow work while typing.** Folder names are read in the background (`Start-ProjectScan`) and typing only searches that list. A found folder's files are read in the background too (`Select-Folder` / `Complete-FolderFiles`).
- **Missing files are never named.** A shortcut card only appears when its file exists. A key with nothing to open makes the search box blink (`Show-Nothing`).
- **Before every release:** test on one PC as described above. Code review reports are in [`review-reports/`](review-reports/).
