# RD Bar - lanceur RD au clavier, près de l'horloge.
#   Setup\Setup.cmd / Setup\Uninstall.cmd : installe (copie locale + démarrage à la connexion) / désinstalle.
#   Raccourci global (Hotkey du fichier de réglages, ou celui choisi sur ce PC) : ouvre la barre.
#   Entrée = action surlignée, Haut/Bas = déplacer, Ctrl+lettre/chiffre = actions, Alt+1..6 = liens, Alt+7..0 = mes liens,
#   Échap = un pas en arrière (d'une recherche : retour à l'accueil, les éléments récents), puis masquer.
#   Recherche (SearchPaths) : un numéro (7, RD7, PR12) = ce dossier ou protocole, numéro exact (RD4 = RD004) ; un code (ALP2, IL-6) =
#   ce code, partout ; des mots (elisa, lyse cell, alpha) = les noms qui les ont tous, chacun au début d'un mot, partout ; si rien
#   d'exact : les noms à une faute de frappe près (« résultats approchants »). Détails : section « search » plus bas.
#   Dossier trouvé : à gauche une colonne de raccourcis (Dossier, Manip, Study Plan, Rapport final : Ctrl+D/M/S/R), seulement ceux
#   qui existent ; à droite les autres fichiers de sa racine, rangés par type. ↓ ↑ passent du Dossier aux autres raccourcis,
#   puis aux fichiers ; Entrée ouvre ce qui est surligné (rien d'autre : le dossier).
#   Une touche sans fichier à ouvrir fait clignoter la case (les fichiers absents ne sont jamais nommés).
#   Mode d'emploi, réglages, mises à jour et dépannage : README.md (dans le dépôt GitHub).
#   Récemment ouverts : case vide = les 4 derniers éléments ouverts sur ce PC (recents.json) ; Entrée le réaffiche dans la barre.
#   Chacun porte de petits carrés (D, M, S, R ; P, W pour un protocole) : un clic, ou Ctrl+lettre sur la ligne surlignée, ouvre ce fichier.
#   Protocoles (option Files) : PR12 -> le PDF et/ou le Word du protocole 12, cherchés dans tous les sous-dossiers (A, B...).
#   Nouveautés : Setup\Nouveautes.txt (dossier partagé), montré une fois à chacun quand il change ; menu de l'icône > Nouveautés.
#   Mes liens : chacun ajoute ses propres liens avec « Ajouter un lien » (enregistrés sur ce PC, dans mes_liens.json).
#   Réglages : RD_Browser.ini (relu à l'ouverture, au plus une fois par minute, sans faire attendre la barre). Mise à jour : copie partagée adoptée au démarrage si elle est valide ;
#   si elle ne démarre pas, l'ancienne est remise aussitôt (RD_Bar.previous.ps1, version_ok.txt, version_annulee.txt).
#   Juste après la connexion à Windows, la barre attend le lecteur réseau (N:) jusqu'à 90 secondes avant de démarrer.
#
# Contents (each section starts with a line "# ------ name"):
#   application icon .......... the kidney icon, drawn at each size for the shortcuts
#   install / uninstall ....... Setup.cmd and Uninstall.cmd come here (-Install, -Uninstall)
#   self-update ............... waits for the network drive after logon, adopts the shared RD_Bar.ps1, and puts the previous one
#                               back if the new one fails to start
#   single instance ........... a second bar started by mistake closes at once
#   search .................... what was typed -> what to look for; the rules for names (C#); a folder's files
#   global shortcut ........... the key that opens the bar from anywhere
#   window .................... the window's layout (XAML)
#   colours ................... light/dark mode and colour schemes
#   background readers ........ reading the NAS out of sight (2 sets of 4 readers, set up once and reused)
#   state and rendering ....... the bar's situation ($S.Mode) and drawing it
#   cards ..................... the shortcut column (one card design, shared with recent items)
#   "Récemment ouverts" ....... the last items opened on this PC
#   results ................... the items for what was typed (at each key), the bar's mode, showing one; ↑ ↓
#   "Mes liens" ............... each person's own links
#   "Nouveautés" .............. what's new, shown once
#   search locations .......... the background list of folders and protocols
#   actions ................... opening things; what Entrée and the shortcut keys do
#   changing the shortcut ..... the keyboard button
#   events .................... mouse and keyboard
#   tray icon and menu ........ the icon near the clock, Quitter and Redémarrer
param([switch]$Install, [switch]$Uninstall, [string]$SourceDir, [switch]$Welcome)

$scriptDir = $PSScriptRoot
if (-not $SourceDir) { $SourceDir = $scriptDir }
$psExe      = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$appDir     = Join-Path $env:LOCALAPPDATA 'RD_Browser'
$hotkeyFile = Join-Path $appDir 'hotkey.txt'
$themeFile  = Join-Path $appDir 'theme.txt'
$schemeFile = Join-Path $appDir 'scheme.txt'
$myLinksFile = Join-Path $appDir 'mes_liens.json'   # this person's own links ("Mes liens"), on this PC only
$newsSeenFile = Join-Path $appDir 'nouveautes_vues.txt'   # which "Nouveautés" text this person has already seen
$recentFile = Join-Path $appDir 'recents.json'   # the last items this person opened (shown when the box is empty), on this PC only
$shortcuts  = 'Startup', 'Programs' | ForEach-Object { Join-Path ([Environment]::GetFolderPath($_)) 'RD Browser.lnk' }

function Get-RunArgs($script) { "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File `"$script`" -SourceDir `"$SourceDir`"" }

# ---------------------------------------------------------------- application icon: the kidney with calyces, white on the Pétrole blue
$kidneyPath = 'M13,3 C17.5,3 20,7 20,12 C20,17 17.5,21 13,21 C9,21 6,19 6,16 C6,14 8,13.5 8,12 C8,10.5 6,10 6,8 C6,5 9,3 13,3 Z M8,12 L11.5,12 L15,8.5 M11.5,12 L16,12 M11.5,12 L15,15.5'
$icoFile    = Join-Path $appDir 'RD_Browser_petrole.ico'   # a new name when the colour changes: Windows caches icons by file name

function New-AppIconPng([int]$size) {   # the icon drawn at one size, as PNG bytes
    # Drawn with System.Drawing, like the former "RD" icon: the kidney outline ($kidneyPath) is only curves and lines,
    # so it is rebuilt here segment by segment (same points), then scaled into the blue square.
    Add-Type -AssemblyName System.Drawing
    $bmp = New-Object Drawing.Bitmap($size, $size, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([Drawing.Color]::Transparent)

    $d = [float]($size * 0.44)                            # rounded square: corner diameter
    $e = [float]($size - $d)
    $z = [float]0
    $square = New-Object Drawing.Drawing2D.GraphicsPath
    $square.AddArc((New-Object Drawing.RectangleF($z, $z, $d, $d)), [float]180, [float]90)
    $square.AddArc((New-Object Drawing.RectangleF($e, $z, $d, $d)), [float]270, [float]90)
    $square.AddArc((New-Object Drawing.RectangleF($e, $e, $d, $d)), [float]0, [float]90)
    $square.AddArc((New-Object Drawing.RectangleF($z, $e, $d, $d)), [float]90, [float]90)
    $square.CloseFigure()
    $blue = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, 0x08, 0x6F, 0x8E))   # Pétrole #086F8E
    $g.FillPath($blue, $square)

    function IconPt($x, $y) { New-Object Drawing.PointF([float]$x, [float]$y) }   # one point of the 24 x 24 drawing
    $kidney = New-Object Drawing.Drawing2D.GraphicsPath
    $kidney.StartFigure()                                 # outline: six curves, the same points as $kidneyPath
    $kidney.AddBezier((IconPt 13 3),  (IconPt 17.5 3), (IconPt 20 7),    (IconPt 20 12))
    $kidney.AddBezier((IconPt 20 12), (IconPt 20 17),  (IconPt 17.5 21), (IconPt 13 21))
    $kidney.AddBezier((IconPt 13 21), (IconPt 9 21),   (IconPt 6 19),    (IconPt 6 16))
    $kidney.AddBezier((IconPt 6 16),  (IconPt 6 14),   (IconPt 8 13.5),  (IconPt 8 12))
    $kidney.AddBezier((IconPt 8 12),  (IconPt 8 10.5), (IconPt 6 10),    (IconPt 6 8))
    $kidney.AddBezier((IconPt 6 8),   (IconPt 6 5),    (IconPt 9 3),     (IconPt 13 3))
    $kidney.CloseFigure()
    $kidney.StartFigure(); $kidney.AddLine((IconPt 8 12), (IconPt 11.5 12)); $kidney.AddLine((IconPt 11.5 12), (IconPt 15 8.5))   # calyces
    $kidney.StartFigure(); $kidney.AddLine((IconPt 11.5 12), (IconPt 16 12))
    $kidney.StartFigure(); $kidney.AddLine((IconPt 11.5 12), (IconPt 15 15.5))
    $k = [float]($size * 0.72 / 18)                       # the kidney (18 units tall) fills about 72 % of the square
    $m = New-Object Drawing.Drawing2D.Matrix
    $m.Translate([float]($size / 2 - 13 * $k), [float]($size / 2 - 12 * $k))
    $m.Scale($k, $k)
    $kidney.Transform($m)
    $pen = New-Object Drawing.Pen([Drawing.Color]::White, [float][Math]::Max(1.4, $size * 0.072))
    $pen.StartCap = [Drawing.Drawing2D.LineCap]::Round; $pen.EndCap = [Drawing.Drawing2D.LineCap]::Round
    $pen.LineJoin = [Drawing.Drawing2D.LineJoin]::Round
    $g.DrawPath($pen, $kidney)
    $g.Dispose(); $pen.Dispose(); $blue.Dispose(); $kidney.Dispose(); $square.Dispose()

    $ms = New-Object IO.MemoryStream
    $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    , $ms.ToArray()
}

function Save-AppIco {   # the icon file for the Start menu and start-up shortcuts (sizes 16 to 256)
    $sizes = 16, 24, 32, 48, 256
    $pngs = @(foreach ($z in $sizes) { , (New-AppIconPng $z) })
    $ms = New-Object IO.MemoryStream
    $w = New-Object IO.BinaryWriter($ms)
    $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$sizes.Count)
    $offset = 6 + 16 * $sizes.Count
    for ($i = 0; $i -lt $sizes.Count; $i++) {
        $b = if ($sizes[$i] -ge 256) { 0 } else { $sizes[$i] }   # 0 means 256 in an icon file
        $w.Write([byte]$b); $w.Write([byte]$b); $w.Write([byte]0); $w.Write([byte]0)
        $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$pngs[$i].Length); $w.Write([uint32]$offset)
        $offset += $pngs[$i].Length
    }
    foreach ($png in $pngs) { $w.Write([byte[]]$png) }
    $w.Flush()
    $null = New-Item -ItemType Directory -Force $appDir
    [IO.File]::WriteAllBytes("$icoFile.tmp", $ms.ToArray())   # written aside, then put in place: never left half-written
    Move-Item -LiteralPath "$icoFile.tmp" $icoFile -Force
}

function Update-ShortcutIcons {   # also brings PCs installed before the kidney icon up to date
    try {
        $ico = Get-Item -LiteralPath $icoFile -EA 0
        if (-not $ico -or $ico.Length -lt 1024) { Save-AppIco }   # drawn once (or again if damaged); a new design gets a new file name ($icoFile)
        if (-not (Test-Path -LiteralPath $icoFile)) { return }   # no kidney file: shortcuts keep the icon they have
        $shell = New-Object -ComObject WScript.Shell
        foreach ($path in $shortcuts) {
            if (-not (Test-Path -LiteralPath $path)) { continue }
            $sc = $shell.CreateShortcut($path)
            if ($sc.IconLocation -ne "$icoFile,0") { $sc.IconLocation = "$icoFile,0"; $sc.Save() }
        }
        Remove-Item -LiteralPath (Join-Path $appDir 'RD_Browser.ico') -Force -EA 0   # the former teal icon, no longer used
    } catch { }   # an icon is not worth failing over
}

function Stop-Running {   # only this user's session, never other people's bars on a shared server
    $session = (Get-Process -Id $PID).SessionId
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe' AND SessionId=$session" -EA 0 |
        Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -match 'RD_Bar\.ps1' -and $_.CommandLine -notmatch '-(un)?install' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -EA 0 }
}

$settingsName = 'RD_Browser.ini'   # the shared settings, next to RD_Bar.ps1 (format: README.md, "Settings")

function Get-SettingsText([byte[]]$bytes) {
    # Notepad saves UTF-8 by default; an older "ANSI" save is recognised (invalid as UTF-8) so accents still read right.
    try { $text = (New-Object Text.UTF8Encoding($false, $true)).GetString($bytes) }
    catch { $text = [Text.Encoding]::Default.GetString($bytes) }
    $text.TrimStart([char]0xFEFF)
}

function ConvertFrom-Settings([string]$text) {
    # RD_Browser.ini -> the settings: sections [Settings] [SearchPaths] [QuickLinks] [Buttons], then one line per item:
    #   Name = value | Option=value | Flag        (# or ; at the start = a note; the first "=" ends the name)
    # The order of the lines is kept. A line that cannot be understood is skipped and named in Warnings; the rest still loads.
    $options = @{   # what each section accepts after "|"; $true = a flag (present = on)
        SearchPaths = @{ Prefix = $false; Words = $true; Files = $true }   # Words: no longer used (words are searched everywhere), still accepted
        QuickLinks  = @{ Icon = $false }
        Buttons     = @{ Pattern = $false; Extensions = $false; Shortcut = $false }
        Settings    = @{ }
    }
    $lists = @{ SearchPaths = New-Object Collections.ArrayList; QuickLinks = New-Object Collections.ArrayList; Buttons = New-Object Collections.ArrayList }
    $hotkey = $null
    $warnings = New-Object Collections.ArrayList
    $section = $null
    $n = 0
    foreach ($raw in $text -split '\r?\n') {
        $n++
        $line = $raw.Trim()
        if (-not $line -or $line[0] -in '#', ';') { continue }
        if ($line -match '^\[\s*(.+?)\s*\]$') {
            $section = @($options.Keys) | Where-Object { $_ -eq $Matches[1] } | Select-Object -First 1   # same name, capitals ignored
            if (-not $section) { [void]$warnings.Add("ligne $n : section [$($Matches[1])] inconnue"); $section = '?' }   # its lines are skipped
            continue
        }
        if ($section -eq '?') { continue }
        if (-not $section) { [void]$warnings.Add("ligne $n ignorée (hors section)"); continue }
        $eq = $line.IndexOf('=')
        $name = if ($eq -gt 0) { $line.Substring(0, $eq).Trim() }
        if (-not $name) { [void]$warnings.Add("ligne $n ignorée (il manque « Nom = »)"); continue }
        $parts = $line.Substring($eq + 1).Split('|')
        $value = $parts[0].Trim()
        if ($section -eq 'Settings') {
            if ($name -eq 'Hotkey') { $hotkey = $value } else { [void]$warnings.Add("ligne $n : réglage « $name » inconnu") }
            continue
        }
        $item = [ordered]@{}
        switch ($section) {
            'SearchPaths' { $item.Name = $name; $item.Path = $value }
            'QuickLinks'  { $item.Name = $name; $item.Path = $value }
            'Buttons'     {
                $item.Label = $name; $item.Type = $value.ToLower()
                if ($item.Type -notin 'folder', 'file', 'none') { [void]$warnings.Add("ligne $n : type « $value » inconnu (folder, file ou none)") }
            }
        }
        foreach ($part in $parts[1..($parts.Count)] | Where-Object { $_ -and $_.Trim() }) {
            $key, $val = $part.Split('=', 2) | ForEach-Object { $_.Trim() }
            $known = @($options[$section].Keys) | Where-Object { $_ -eq $key } | Select-Object -First 1
            if (-not $known) { [void]$warnings.Add("ligne $n : option « $key » inconnue"); continue }
            if ($options[$section][$known]) { $item[$known] = $true; continue }
            if ($known -eq 'Extensions') { $val = @("$val" -split '[\s,;]+' | Where-Object { $_ } | ForEach-Object { '.' + $_.TrimStart('.').ToLower() }) }
            $item[$known] = $val
        }
        [void]$lists[$section].Add([pscustomobject]$item)
    }
    [pscustomobject]@{ Hotkey = $hotkey; SearchPaths = @($lists.SearchPaths); QuickLinks = @($lists.QuickLinks); Buttons = @($lists.Buttons); Warnings = @($warnings) }
}

# Reads the shared settings file; returns its bytes, or the reason it could not be read (text). Also run by a background reader
# (Update-Config), which does not see this script's functions: so it is written out in full, using nothing else.
$readSettings = {
    param($path)
    try { , [IO.File]::ReadAllBytes($path) }
    catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; $e.Message -replace '\s+', ' ' }   # the plain reason, not "Exception calling ..."
}

function Read-Config {   # at start-up: the shared settings, read now (the window is not up yet, so nothing waits for it)
    Use-Config (& $readSettings (Join-Path $SourceDir $settingsName))
}

function Use-Config($read) {
    # $read: the shared file's bytes, or why it could not be read (NAS unreachable, file missing). In that case the copy
    # on this PC is used and $configError says why, so the bar can show it instead of failing silently. Lines that could
    # not be understood are named the same way.
    $script:configStamp = Get-Date
    $script:configRead = if ($read -is [byte[]]) { [Convert]::ToBase64String($read) } else { "$read" }   # to tell a change (Complete-Config)
    $script:configError = $null
    $script:configFromNas = $read -is [byte[]]   # the shared file was read (the gear button then selects it, without asking the NAS again)
    $shared = Join-Path $SourceDir $settingsName
    $local  = Join-Path $appDir $settingsName
    $script:config = $null
    if ($read -is [byte[]]) {
        try { $script:config = ConvertFrom-Settings (Get-SettingsText $read) } catch { }
        # keep this PC's copy identical to the shared one, so a later fallback is not out of date
        if ($SourceDir -ne $appDir) {
            $copy = $null; try { $copy = [IO.File]::ReadAllBytes($local) } catch { }
            if (-not $copy -or [Convert]::ToBase64String($copy) -ne $configRead) {
                try { $null = New-Item -ItemType Directory -Force $appDir; [IO.File]::WriteAllBytes($local, $read) } catch { }
            }
        }
    } else {
        $script:configError = "Réglages partagés illisibles ($shared) : $read - copie de ce PC utilisée."
        try { $script:config = ConvertFrom-Settings (Get-SettingsText ([IO.File]::ReadAllBytes($local))) } catch { }
    }
    if (-not $config) {
        $script:config = [pscustomobject]@{ Hotkey = $null; QuickLinks = @(); Warnings = @()
            SearchPaths = @([pscustomobject]@{ Name = 'RD'; Prefix = 'RD'; Path = '' })
            Buttons = @([pscustomobject]@{ Label = 'Dossier'; Type = 'folder' },
                        [pscustomobject]@{ Label = 'Manip'; Type = 'file'; Pattern = 'manip'; Shortcut = 'M' }) }
    }
    if (-not $configError -and $config.Warnings.Count) {
        $more = if ($config.Warnings.Count -gt 2) { " (et $($config.Warnings.Count - 2) autres)" }
        $script:configError = "Réglages ($settingsName) : " + (@($config.Warnings)[0..1] -join ' ; ') + $more
    }
    # Search locations (SearchPaths): each has a Name, a Path and, for numbered folders, a Prefix (RD, PR ...).
    #   With a Prefix : folders directly inside, named prefix + number (RD007, PR012). Digits alone go to the FIRST of them.
    #   Without       : client folders, each holding project folders (ALP002 Essai); the client's name is searched too.
    #   Files         : documents instead of folders (protocols): PDF and Word files in the location and in each of its
    #                   subfolders (A, B ...), grouped by number (PR012 .pdf + .docx = one protocol, offered as PDF / Word).
    $list = @($config.SearchPaths)
    $script:locations = @(foreach ($l in $list) {
        $path = "$($l.Path)".Trim()
        $prefix = ("$($l.Prefix)" -replace '[\s_-]', '').ToUpper()   # RD- or "RD " is RD: a name may have - _ or spaces after it (RD-007)
        if (-not $path -and $prefix -ne 'RD') { continue }   # a location without a path is not used yet (RD keeps ".." as its default)
        try { $full = [IO.Path]::GetFullPath([IO.Path]::Combine($SourceDir, $path)) } catch { continue }
        [pscustomobject]@{ Name = "$($l.Name)"; Prefix = $prefix; Root = $full; Files = ($l.Files -eq $true) }
    })
    $numbered = @($locations | Where-Object Prefix)
    $script:root      = if ($numbered.Count) { $numbered[0].Root } else { $SourceDir }   # also the tray menu's "Ouvrir l'emplacement des dossiers RD"
    # what the background list reads: "<files|num|code>|<name>|<prefix>|<path>"; also tells when it must be read again
    $script:scanSpec  = @(foreach ($l in $locations) {
        "$(if ($l.Files) { 'files' } elseif ($l.Prefix) { 'num' } else { 'code' })|$($l.Name)|$($l.Prefix)|$($l.Root)"
    })
    $script:scanKey   = $scanSpec -join ' ; ' 
    $script:buttons = @($config.Buttons)
    $script:defaultHotkey = if ($config.Hotkey) { "$($config.Hotkey)" } else { 'Ctrl+Alt+F' }
    $own = Get-Content -LiteralPath $hotkeyFile -EA 0 | Select-Object -First 1
    $script:hotkey = if ($own) { $own.Trim() } else { $defaultHotkey }
}

# ---------------------------------------------------------------- install / uninstall
if ($Install) {
    Write-Host 'Installation de RD Browser...'
    Stop-Running
    $null = New-Item -ItemType Directory -Force $appDir
    $local = Join-Path $appDir 'RD_Bar.ps1'
    Copy-Item -LiteralPath $PSCommandPath $local -Force
    Copy-Item -LiteralPath (Join-Path $SourceDir $settingsName) $appDir -Force -EA 0
    try { Save-AppIco } catch { }
    $shell = New-Object -ComObject WScript.Shell
    foreach ($path in $shortcuts) {
        $sc = $shell.CreateShortcut($path)
        $sc.TargetPath = $psExe; $sc.Arguments = Get-RunArgs $local; $sc.WorkingDirectory = $appDir
        $sc.WindowStyle = 7; $sc.Hotkey = ''; $sc.IconLocation = $(if (Test-Path -LiteralPath $icoFile) { "$icoFile,0" } else { "$env:SystemRoot\System32\shell32.dll,3" })
        $sc.Description = 'RD Browser - tapez un numéro de RD, ouvrez son dossier ou son fichier Manip'
        $sc.Save()
    }
    Start-Process $psExe "$(Get-RunArgs $local) -Welcome" -WindowStyle Hidden
    Read-Config
    Write-Host "`nTerminé. RD Browser tourne maintenant près de l'horloge (en bas à droite)."
    Write-Host "  Appuyez sur $hotkey n'importe où pour l'ouvrir. Il démarre tout seul à chaque connexion."
    Write-Host "  Copie du programme : $appDir"
    Write-Host "  Installé depuis    : $SourceDir (réglages : $settingsName)"
    return
}
if ($Uninstall) {
    Write-Host 'Désinstallation de RD Browser...'
    Stop-Running
    foreach ($p in $shortcuts + $appDir) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force; Write-Host "  supprimé : $p" } }
    Write-Host 'Terminé.'
    return
}

# ---------------------------------------------------------------- self-update, with a way back
# 1. A shared copy with typing mistakes is never adopted.
# 2. When a new copy is adopted, the one it replaces is kept (RD_Bar.previous.ps1), and this version, which is known to work,
#    waits until the new one says its window is up (version_ok.txt). If the new one stops before that, this one is put back
#    at once and carries on, and that shared version is not tried again on this PC (version_annulee.txt) until the NAS file changes.
$okFile     = Join-Path $appDir 'version_ok.txt'        # fingerprint of the last version that started fully on this PC
$undoneFile = Join-Path $appDir 'version_annulee.txt'   # fingerprint of a shared version that did not start on this PC
$previousCopy = Join-Path $appDir 'RD_Bar.previous.ps1'
$selfHash = ''; try { $selfHash = (Get-FileHash -LiteralPath $PSCommandPath).Hash } catch { }
$shared = Join-Path $SourceDir 'RD_Bar.ps1'

# Just after logging on, the network drive (N:) can take a little while to connect. Without it the bar would start without
# its update, and with this PC's copy of the settings. So in the first minutes after logging on it waits for the shared file:
# at most $seconds, checking every 2 seconds. Later (Redémarrer, a PC away from the office) it does not wait.
function Wait-Shared($path, [int]$seconds = 90, [int]$logonMinutes = 5) {
    if (Test-Path -LiteralPath $path) { return $true }
    $logon = $null   # when this person logged on: the start of their Windows desktop (explorer) in this session
    try {
        $me = [Diagnostics.Process]::GetCurrentProcess().SessionId
        $logon = Get-Process explorer -EA Stop | Where-Object SessionId -eq $me | Sort-Object StartTime | Select-Object -First 1 -ExpandProperty StartTime
    } catch { }
    if ($logon -and ((Get-Date) - $logon).TotalMinutes -gt $logonMinutes) { return $false }   # not just after logging on
    $deadline = (Get-Date).AddSeconds($seconds)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 2
        if (Test-Path -LiteralPath $path) { return $true }
    }
    $false
}

if ($SourceDir -ne $scriptDir -and (Wait-Shared $shared)) {
    $candidate = Join-Path $appDir 'RD_Bar.new.ps1'
    $busy = $null   # another bar already running (e.g. started twice): it keeps going, so no update now (this one stops below)
    try {
        $newHash = (Get-FileHash -LiteralPath $shared).Hash
        if ($newHash -eq "$(Get-Content -LiteralPath $undoneFile -EA 0 | Select-Object -First 1)".Trim()) {
            $updateRefused = "La dernière version de RD Browser n'a pas pu démarrer sur ce PC : la version précédente est gardée en attendant une correction."
        }
        elseif ($newHash -ne $selfHash -and -not [Threading.Mutex]::TryOpenExisting('Local\RD_Bar_Tray', [ref]$busy)) {
            Copy-Item -LiteralPath $shared $candidate -Force
            $errors = $null
            [void][Management.Automation.Language.Parser]::ParseFile($candidate, [ref]$null, [ref]$errors)
            if ($errors) {   # keep this one, and say why near the clock once the bar is up
                $updateRefused = "La nouvelle version de RD Browser n'a pas été installée : erreur ligne $($errors[0].Extent.StartLineNumber) - $($errors[0].Message)"
            } else {
                Copy-Item -LiteralPath $PSCommandPath $previousCopy -Force
                Move-Item -LiteralPath $candidate $PSCommandPath -Force
                $newBar = Start-Process $psExe (Get-RunArgs $PSCommandPath) -WindowStyle Hidden -PassThru
                $deadline = (Get-Date).AddSeconds(60)
                while ((Get-Date) -lt $deadline -and -not $newBar.HasExited) {
                    if ("$(Get-Content -LiteralPath $okFile -EA 0 | Select-Object -First 1)".Trim() -eq $newHash) { return }   # the new one is up
                    Start-Sleep -Milliseconds 500
                }
                if ("$(Get-Content -LiteralPath $okFile -EA 0 | Select-Object -First 1)".Trim() -eq $newHash -or -not $newBar.HasExited) { return }   # up, or still starting on a slow network
                # the new version stopped before its window was up: put this one back and carry on with it
                Copy-Item -LiteralPath $previousCopy $PSCommandPath -Force
                Set-Content -LiteralPath $undoneFile $newHash -Encoding ASCII
                $updateRefused = "La nouvelle version de RD Browser n'a pas démarré sur ce PC : la version précédente a été remise. Prévenez la personne qui gère RD Browser."
            }
        }
    } catch { }
    if ($busy) { $busy.Dispose() }
    Remove-Item -LiteralPath $candidate -Force -EA 0
}

# ---------------------------------------------------------------- single instance
$isFirst = $false
$selfPath = $PSCommandPath   # this script, for Redémarrer
$mutex = New-Object Threading.Mutex($true, 'Local\RD_Bar_Tray', [ref]$isFirst)
if (-not $isFirst) { return }
Read-Config
Update-ShortcutIcons

# ---------------------------------------------------------------- search
# One search for every location (docs/plan-search-rework.md). Each name is prepared once, out of sight, when the list of
# folders is read: lower case, no accents, split into words, numbers and codes. "RD042 Essai stabilité" becomes the line
# " rd 42 rd#42 essai stabilite ". What was typed is split by the same rule (RdSearch, below), then:
#   digits alone (42)                                -> the folder with that number in the first numbered location (RD)
#   a location's prefix and a number (RD42, pr 12)  -> that number in that location; other words typed narrow it down
#   other letters joined to a number (ALP2, IL-6)    -> that exact code, in every location; other words narrow it down
#   letters, a space, a number (alp 2, essai 42)     -> that exact code if a name has it (ALP002); otherwise the word and the number
#   words (essai, lyse cell)                         -> names with all these words, each from its start; numbers exact
# Results, best first: exact code or number (then nothing else); all words whole; all words as word starts; and only
# if nothing was found, words of 5 letters or more with one typing mistake ("résultats approchants").
# Within each: items opened recently, then the locations in the settings' order, then the names in natural order.
# The rules for splitting names and for typing mistakes, written once, in C#: the background reader and the window both use them.
$searchCode = @'
namespace RdBar {
using System; using System.Collections.Generic; using System.Globalization; using System.Text;

// A piece of a name, or of what was typed: a word, a number, or a word followed by a number (a code: ALP002, IL-6, RD 42)
public class RdPart {
    public string Word;     // letters, lower case without accents; null for a number alone
    public string Number;   // digits without leading zeros (042 -> 42); null for a word alone
    public bool Joined;     // word and number written together or joined by - or _ (ALP002, IL-6), not by a space (RD 42)
    public string Code { get { return Word + "#" + Number; } }   // alp#2
}

// The rules for reading names and what was typed. Written once here, used both by the background reader and by the window.
// Only simple C# (version 5): Windows PowerShell 5.1 compiles it with an older compiler.
public static class RdSearch {
    // lower case, accents removed, œ æ ß spelled out: "Stabilité" -> "stabilite"
    public static string Plain(string text) {
        if (string.IsNullOrEmpty(text)) return "";
        string d = text.ToLowerInvariant().Replace("\u0153", "oe").Replace("\u00e6", "ae").Replace("\u00df", "ss").Normalize(NormalizationForm.FormD);
        StringBuilder sb = new StringBuilder(d.Length);
        foreach (char c in d) if (CharUnicodeInfo.GetUnicodeCategory(c) != UnicodeCategory.NonSpacingMark) sb.Append(c);
        return sb.ToString().Normalize(NormalizationForm.FormC);
    }

    // "RD042 Essai stabilité" -> rd+42 (joined), essai, stabilite. A number right after a word, with nothing, spaces, - or _
    // between them, makes one part with it; any other sign between them (. , ( ...) keeps them apart.
    public static RdPart[] Parts(string text) {
        string t = Plain(text);
        List<RdPart> parts = new List<RdPart>();
        RdPart open = null;      // the last part, if it is a word that a number may still join
        bool space = false;      // a space since that word
        int i = 0;
        while (i < t.Length) {
            char c = t[i];
            if (char.IsLetter(c)) {
                int s = i; while (i < t.Length && char.IsLetter(t[i])) i++;
                open = new RdPart(); open.Word = t.Substring(s, i - s); parts.Add(open); space = false;
            } else if (c >= '0' && c <= '9') {
                int s = i; while (i < t.Length && t[i] >= '0' && t[i] <= '9') i++;
                string n = t.Substring(s, i - s).TrimStart('0'); if (n.Length == 0) n = "0";
                if (open != null) { open.Number = n; open.Joined = !space; }
                else { RdPart p = new RdPart(); p.Number = n; parts.Add(p); }
                open = null;
            } else {
                if (char.IsWhiteSpace(c)) space = true; else if (c != '-' && c != '_') open = null;
                i++;
            }
        }
        return parts.ToArray();
    }

    // a name ready to search: its words, numbers and codes between spaces. "RD042 Essai stabilité" -> " rd 42 rd#42 essai stabilite "
    // So " stab" finds a word starting with stab, " essai " the whole word, " 42 " the number 42 (not 420), " rd#42 " the code.
    public static string Line(string text) {
        StringBuilder sb = new StringBuilder(" ");
        foreach (RdPart p in Parts(text)) {
            if (p.Word != null) sb.Append(p.Word).Append(' ');
            if (p.Number != null) sb.Append(p.Number).Append(' ');
            if (p.Word != null && p.Number != null) sb.Append(p.Code).Append(' ');
        }
        return sb.ToString();
    }

    // the number of a name that starts with the prefix: ("RD042 Essai", "RD") -> "42"; ("RD_Browser", "RD") -> null
    public static string Lead(string text, string prefix) {
        if (string.IsNullOrEmpty(prefix)) return null;
        RdPart[] parts = Parts(text);
        if (parts.Length == 0 || parts[0].Word != Plain(prefix) || parts[0].Number == null) return null;
        return parts[0].Number;
    }

    // natural order: numbers compared as numbers, signs ignored. "RD7" before "RD42" before "RD123"; "BET001" before "BET-004"
    // Each number is written after its length (42 -> 00242), so shorter numbers come first, whatever their length.
    public static string SortKey(string text) {
        StringBuilder sb = new StringBuilder();
        foreach (RdPart p in Parts(text)) {
            if (p.Word != null) sb.Append(p.Word).Append(' ');
            if (p.Number != null) sb.Append(p.Number.Length.ToString("D3")).Append(p.Number).Append(' ');
        }
        return sb.ToString();
    }

    // every distinct word (letters only, 4 letters or more) of the prepared names, in order: what typing mistakes are compared to
    public static string[] Vocabulary(IEnumerable<string> lines) {
        Dictionary<string, bool> words = new Dictionary<string, bool>();   // not HashSet: Windows PowerShell 5.1 compiles without System.Core
        foreach (string line in lines) {
            if (line == null) continue;
            foreach (string w in line.Split(' ')) {
                if (w.Length < 4) continue;
                bool letters = true;
                foreach (char c in w) if (!char.IsLetter(c)) { letters = false; break; }
                if (letters) words[w] = true;
            }
        }
        string[] list = new List<string>(words.Keys).ToArray();
        Array.Sort(list, StringComparer.Ordinal);
        return list;
    }

    // true if some word of the vocabulary starts with what was typed (then it is not a typing mistake)
    public static bool Known(string typed, string[] vocab) {
        foreach (string w in vocab) if (w.StartsWith(typed, StringComparison.Ordinal)) return true;
        return false;
    }

    // the words of the vocabulary whose start is one typing mistake away from what was typed:
    // a letter missing (stabilte), extra (stabiliite), wrong (stabelite), or two letters swapped (stabiltie). "stabli" -> stabilite
    public static string[] Near(string typed, string[] vocab) {
        List<string> hits = new List<string>();
        int n = typed.Length;
        foreach (string w in vocab) {
            for (int k = n - 1; k <= n + 1; k++) {
                if (k > w.Length) break;
                if (OneOff(typed, w.Substring(0, k))) { hits.Add(w); break; }
            }
        }
        return hits.ToArray();
    }

    // true if a and b differ by one typing mistake at most
    public static bool OneOff(string a, string b) {
        if (Math.Abs(a.Length - b.Length) > 1) return false;
        int i = 0;
        while (i < a.Length && i < b.Length && a[i] == b[i]) i++;
        if (a.Length == b.Length) {
            if (i == a.Length) return true;                                  // the same
            if (Rest(a, i + 1, b, i + 1)) return true;                       // one letter wrong
            return i + 1 < a.Length && a[i] == b[i + 1] && a[i + 1] == b[i] && Rest(a, i + 2, b, i + 2);   // two letters swapped
        }
        if (a.Length > b.Length) return Rest(a, i + 1, b, i);               // one letter extra in a
        return Rest(a, i, b, i + 1);                                         // one letter missing in a
    }

    static bool Rest(string a, int i, string b, int j) {   // a from i is the same as b from j, to the end
        if (a.Length - i != b.Length - j) return false;
        for (; i < a.Length; i++, j++) if (a[i] != b[j]) return false;
        return true;
    }
}
}
'@

# What was typed -> what to look for: Lead (a numbered location's own number), Codes, Pairs (letters, a space, a number:
# a code or a word and a number, see Find-Items), Numbers and Words; nothing yet for an empty box, one letter, or a prefix
# alone (RD, PR: on its way to a number). Label: what the bar shows (RD042, ALP002, AL ...).
function Read-Search($text) {
    $parts = @([RdBar.RdSearch]::Parts("$text"))
    $numbered = @($locations | Where-Object Prefix)
    $q = @{ Lead = $null; Loc = $null; Codes = @(); Pairs = @(); Numbers = @(); Words = @(); Label = "$text".Trim() }
    if ($parts.Count -eq 1 -and $null -eq $parts[0].Word) {   # digits alone: the first numbered location
        if (-not $numbered.Count) { return }
        $q.Loc = $numbered[0]; $q.Lead = [RdBar.RdSearch]::Plain($q.Loc.Prefix) + '#' + $parts[0].Number
        $q.Label = $q.Loc.Prefix + $parts[0].Number.PadLeft(3, '0')
        return $q
    }
    foreach ($p in $parts) {
        $loc = $null
        if ($p.Word -and $null -ne $p.Number -and -not $q.Lead) { $loc = $numbered | Where-Object { $_.Prefix -eq $p.Word.ToUpperInvariant() } | Select-Object -First 1 }
        if ($loc) { $q.Loc = $loc; $q.Lead = $p.Code }
        elseif ($p.Word -and $null -ne $p.Number -and $p.Joined) { $q.Codes += $p.Code }
        elseif ($p.Word -and $null -ne $p.Number) { $q.Pairs += $p }
        else {
            if ($p.Word -and $p.Word.Length -ge 2) { $q.Words += $p.Word }   # one letter alone is ignored (elisa w = elisa, until "we")
            if ($null -ne $p.Number) { $q.Numbers += $p.Number }
        }
    }
    if (-not ($q.Lead -or $q.Codes.Count -or $q.Pairs.Count -or $q.Numbers.Count -or $q.Words.Count)) { return }
    if (-not ($q.Lead -or $q.Codes.Count -or $q.Pairs.Count -or $q.Numbers.Count) -and $q.Words.Count -eq 1 -and @($numbered | ForEach-Object Prefix) -contains $q.Words[0].ToUpperInvariant()) { return }
    # a number or a code alone, as before: shown as RD042, ALP002 (alp 2 too); a longer word as typed (stabilite2)
    $code = if ($q.Lead) { $q.Lead } elseif ($q.Codes.Count) { $q.Codes[0] } elseif ($q.Pairs.Count) { $q.Pairs[0].Code }
    $w, $n = "$code" -split '#'
    if ($parts.Count -eq 1 -and $code -and $w.Length -le 8) { $q.Label = $w.ToUpperInvariant() + $n.PadLeft(3, '0') }
    elseif ($q.Label -match '^[a-z]{2,8}$') { $q.Label = $q.Label.ToUpperInvariant() }   # letters alone (al, elisa): AL, ELISA
    $q
}

function Find-Files($files, $btn) {   # among the folder's files, those a button looks for (newest first)
    $ext = if ($btn.Extensions) { @($btn.Extensions) } else { '.xlsx', '.xlsm', '.xls' }
    $pattern = [regex]::new([regex]::Escape(("$($btn.Pattern)" -replace '[\s_-]')), 'IgnoreCase')   # spaces, _ and - are ignored on both sides
    $hits = foreach ($f in $files) { if ($ext -contains $f.Extension -and $pattern.IsMatch(($f.BaseName -replace '[\s_-]'))) { $f } }   # a plain loop: fast
    $hits | Sort-Object LastWriteTime -Descending
}

# Files in the root of a folder, ordered by type (Excel, Word, PDF, PowerPoint, images, others), newest first within a type.
# Excel's temporary ~$ files and Windows' hidden/system files (Thumbs.db, desktop.ini) are left out.
$fileTypes = @(
    @{ Icon = 'sheet'; Ext = '.xlsx', '.xlsm', '.xls', '.csv' }
    @{ Icon = 'doc';   Ext = '.docx', '.docm', '.doc', '.rtf', '.odt', '.txt' }
    @{ Icon = 'pdf';   Ext = '.pdf' }
    @{ Icon = 'slides'; Ext = '.pptx', '.pptm', '.ppt' }
    @{ Icon = 'image'; Ext = '.png', '.jpg', '.jpeg', '.tif', '.tiff', '.bmp', '.gif' }
)
$typeOf = & { $h = @{}; for ($t = 0; $t -lt $fileTypes.Count; $t++) { foreach ($e in $fileTypes[$t].Ext) { $h[$e] = $t } }; $h }   # extension -> its position
function Get-FileType($file) {   # position of the file's type in $fileTypes (others last)
    $t = $typeOf["$($file.Extension)"]
    if ($null -eq $t) { $fileTypes.Count } else { $t }
}
function Get-FileIcon($ext) {   # icon name for a file extension
    $t = Get-FileType ([pscustomobject]@{ Extension = $ext })
    if ($t -lt $fileTypes.Count) { $fileTypes[$t].Icon } else { 'file' }
}
function Get-FolderFiles($files) {   # the files worth showing, by type; attributes 6 = Hidden (2) + System (4): such files are left out
    $keep = foreach ($f in $files) { if ($f.Name -notlike '~$*' -and ([int]$f.Attributes -band 6) -eq 0) { $f } }
    $keep | Sort-Object @{ Expression = { $t = $typeOf["$($_.Extension)"]; if ($null -eq $t) { 99 } else { $t } } }, @{ Expression = 'LastWriteTime'; Descending = $true }   # as Get-FileType
}

# ---------------------------------------------------------------- global shortcut
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
# A part below that does not compile stops the start (-ErrorAction Stop): after an update, the previous version is then
# put back (see self-update). Without it, the bar would run with no shortcut or no search, and pass for working.
Add-Type -ReferencedAssemblies System.Windows.Forms -ErrorAction Stop -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Windows.Forms;
public class RdHotkey : NativeWindow, IDisposable {
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint vk);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr h, int id);
    public event EventHandler Pressed;
    public bool Registered;
    public RdHotkey(uint mods, uint vk) { CreateHandle(new CreateParams()); Registered = RegisterHotKey(Handle, 1, mods | 0x4000, vk); }
    protected override void WndProc(ref Message m) { if (m.Msg == 0x0312 && Pressed != null) Pressed(this, EventArgs.Empty); base.WndProc(ref m); }
    public void Dispose() { UnregisterHotKey(Handle, 1); DestroyHandle(); }
}
'@

# Standard Windows browse window (same as Explorer, with an address bar for \\server paths), for a file or a folder.
# The search rules ($searchCode) are compiled with it: one compilation is quicker at start-up than two.
Add-Type -ErrorAction Stop -TypeDefinition (@'
using System; using System.Runtime.InteropServices;
public static class RdPicker {
    [ComImport, Guid("DC1C5A9C-E88A-4dde-A5A1-60F82A20AEF7")] class FileOpenDialog { }
    [ComImport, Guid("42f85136-db7e-439c-85f1-e4075d135fc8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IFileDialog {
        [PreserveSig] int Show(IntPtr parent);
        void SetFileTypes(uint count, IntPtr specs);
        void SetFileTypeIndex(uint index);
        void GetFileTypeIndex(out uint index);
        void Advise(IntPtr events, out uint cookie);
        void Unadvise(uint cookie);
        void SetOptions(uint options);
        void GetOptions(out uint options);
        void SetDefaultFolder(IShellItem item);
        void SetFolder(IShellItem item);
        void GetFolder(out IShellItem item);
        void GetCurrentSelection(out IShellItem item);
        void SetFileName([MarshalAs(UnmanagedType.LPWStr)] string name);
        void GetFileName([MarshalAs(UnmanagedType.LPWStr)] out string name);
        void SetTitle([MarshalAs(UnmanagedType.LPWStr)] string title);
        void SetOkButtonLabel([MarshalAs(UnmanagedType.LPWStr)] string label);
        void SetFileNameLabel([MarshalAs(UnmanagedType.LPWStr)] string label);
        void GetResult(out IShellItem item);
    }
    [ComImport, Guid("43826D1E-E718-42EE-BC55-A1E261C37BFE"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellItem {
        void BindToHandler(IntPtr bc, ref Guid handler, ref Guid iid, out IntPtr result);
        void GetParent(out IShellItem parent);
        void GetDisplayName(uint kind, [MarshalAs(UnmanagedType.LPWStr)] out string name);
    }
    // Returns the chosen path, or null if cancelled
    public static string Pick(IntPtr owner, bool folder, string title) {
        IFileDialog d = (IFileDialog)new FileOpenDialog();
        try {
            uint o; d.GetOptions(out o);
            d.SetOptions(o | 0x40u | 0x800u | 0x1000u | (folder ? 0x20u : 0u));   // real paths only, must exist, folders if asked
            d.SetTitle(title);
            if (d.Show(owner) != 0) return null;
            IShellItem item; d.GetResult(out item);
            string path; item.GetDisplayName(0x80058000u, out path);
            return path;
        } finally { Marshal.ReleaseComObject(d); }
    }
}
'@ + "`n" + $searchCode)

# Returns the registered shortcut, or nothing if the text is invalid or another program already uses it
function Register-Hotkey($text) {
    $mods = 0; $vk = 0
    foreach ($part in "$text" -split '\+') {
        switch -regex ($part.Trim()) {
            '^(ctrl|control)$' { $mods = $mods -bor 2 }
            '^alt$'            { $mods = $mods -bor 1 }
            '^shift$'          { $mods = $mods -bor 4 }
            '^win$'            { $mods = $mods -bor 8 }
            default            { try { $vk = [int][Windows.Forms.Keys]($_ -replace '^(\d)$', 'D$1') } catch { } }
        }
    }
    if (-not ($mods -and $vk)) { return }
    $h = New-Object RdHotkey([uint32]$mods, [uint32]$vk)
    if (-not $h.Registered) { $h.Dispose(); return }
    $h.add_Pressed({ Show-Bar })
    $h
}

# ---------------------------------------------------------------- window (colours are theme resources set by Set-Look)
$window = [Windows.Markup.XamlReader]::Parse(@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="RD Browser" Width="760" SizeToContent="Height" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="NoResize" Topmost="True" ShowInTaskbar="False" FontFamily="Segoe UI">
  <Window.Resources>
    <Style x:Key="Ico" TargetType="Path">
      <Setter Property="Stretch" Value="Uniform"/><Setter Property="StrokeThickness" Value="1.8"/><Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="StrokeLineJoin" Value="Round"/><Setter Property="StrokeStartLineCap" Value="Round"/><Setter Property="StrokeEndLineCap" Value="Round"/>
      <Setter Property="Stroke" Value="{DynamicResource Muted}"/>
    </Style>
    <Style x:Key="Hover" TargetType="Border">
      <Setter Property="Background" Value="Transparent"/><Setter Property="Cursor" Value="Hand"/>
      <Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="{DynamicResource Hover}"/></Trigger></Style.Triggers>
    </Style>
    <Style x:Key="Tool" TargetType="Border" BasedOn="{StaticResource Hover}">
      <Setter Property="Width" Value="34"/><Setter Property="Height" Value="34"/><Setter Property="CornerRadius" Value="6"/><Setter Property="Margin" Value="0,0,2,0"/>
    </Style>
    <Style x:Key="Kbd" TargetType="Border">
      <Setter Property="BorderBrush" Value="{DynamicResource KbdLine}"/><Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="4"/><Setter Property="Padding" Value="6,1"/><Setter Property="VerticalAlignment" Value="Center"/>
    </Style>
    <!-- One line of the links rail (shared links and "Mes liens"); the Alt number badge is hidden when there is none -->
    <DataTemplate x:Key="LinkTpl">
      <Border Style="{StaticResource Hover}" Height="32" Margin="0,1" Padding="8,0,6,0" CornerRadius="4" ToolTip="{Binding Tip}">
        <DockPanel>
          <Path Style="{StaticResource Ico}" Width="15" Height="15" Margin="0,0,8,0" Stroke="{DynamicResource Text}" Data="{Binding Geo}"/>
          <Border x:Name="K" DockPanel.Dock="Right" Style="{StaticResource Kbd}" CornerRadius="3" Padding="4,0">
            <TextBlock Text="{Binding N}" FontSize="10" Foreground="{DynamicResource KbdText}"/>
          </Border>
          <TextBlock Text="{Binding Name}" FontSize="13" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" Foreground="{DynamicResource Text}"/>
        </DockPanel>
      </Border>
      <DataTemplate.Triggers>
        <DataTrigger Binding="{Binding N}" Value=""><Setter TargetName="K" Property="Visibility" Value="Collapsed"/></DataTrigger>
      </DataTemplate.Triggers>
    </DataTemplate>
    <!-- One card (shortcut column and recent items): coloured square with a white icon, name, a grey line under it, key badge.
         Tint = colour of the square (the accent colour when Folder is true); Sel = highlighted; Sub or Hint empty = not shown. -->
    <DataTemplate x:Key="CardTpl">
      <Border x:Name="B" Height="44" Margin="0,0,0,6" Padding="6,0,8,0" CornerRadius="9" BorderThickness="1" Cursor="Hand" ToolTip="{Binding Tip}"
              Background="{DynamicResource Box}" BorderBrush="{DynamicResource CardLine}">
        <DockPanel>
          <Border x:Name="Q" Width="30" Height="30" CornerRadius="7" VerticalAlignment="Center" Background="{Binding Tint}">
            <Path Style="{StaticResource Ico}" Width="15" Height="15" Stroke="White" Data="{Binding Geo}"/>
          </Border>
          <Border x:Name="K" DockPanel.Dock="Right" Margin="6,0,0,0" Style="{StaticResource Kbd}" CornerRadius="3" Padding="4,0">
            <TextBlock x:Name="KT" Text="{Binding Hint}" FontSize="10" Foreground="{DynamicResource KbdText}"/>
          </Border>
          <!-- Recent items only: one small square per key file that exists (letter = its Ctrl key, colour = file type, number = several files) -->
          <ItemsControl DockPanel.Dock="Right" VerticalAlignment="Center" Focusable="False" ItemsSource="{Binding Minis}">
            <ItemsControl.ItemsPanel><ItemsPanelTemplate><StackPanel Orientation="Horizontal"/></ItemsPanelTemplate></ItemsControl.ItemsPanel>
            <ItemsControl.ItemTemplate>
              <DataTemplate>
                <Grid x:Name="G" Margin="6,0,0,0" Background="Transparent" ToolTip="{Binding Tip}">
                  <Border x:Name="M" Width="24" Height="24" CornerRadius="5" BorderThickness="1.5" BorderBrush="Transparent" Background="{Binding Tint}">
                    <TextBlock Text="{Binding Letter}" FontFamily="Bahnschrift SemiBold, Segoe UI Semibold" FontSize="13" Foreground="White"
                               HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <Border x:Name="N" MinWidth="14" Height="14" Margin="0,-6,-6,0" Padding="2,0" HorizontalAlignment="Right" VerticalAlignment="Top"
                          CornerRadius="7" BorderThickness="1.5" BorderBrush="{DynamicResource Box}" Background="{DynamicResource Text}">
                    <TextBlock Text="{Binding Count}" FontSize="8.5" FontWeight="Bold" Foreground="{DynamicResource Box}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                </Grid>
                <DataTemplate.Triggers>
                  <DataTrigger Binding="{Binding Folder}" Value="True"><Setter TargetName="M" Property="Background" Value="{DynamicResource Accent}"/></DataTrigger>
                  <DataTrigger Binding="{Binding Sel}" Value="True"><Setter TargetName="M" Property="BorderBrush" Value="White"/></DataTrigger>
                  <Trigger SourceName="G" Property="IsMouseOver" Value="True"><Setter TargetName="M" Property="BorderBrush" Value="{DynamicResource Text}"/></Trigger>
                  <DataTrigger Binding="{Binding Count}" Value=""><Setter TargetName="N" Property="Visibility" Value="Collapsed"/></DataTrigger>
                </DataTemplate.Triggers>
              </DataTemplate>
            </ItemsControl.ItemTemplate>
          </ItemsControl>
          <StackPanel Margin="9,0,0,0" VerticalAlignment="Center">
            <TextBlock x:Name="T" Text="{Binding Text}" FontSize="13" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" Foreground="{DynamicResource Text}"/>
            <TextBlock x:Name="S" Text="{Binding Sub}" FontSize="11" TextTrimming="CharacterEllipsis" Foreground="{DynamicResource Muted}"/>
          </StackPanel>
        </DockPanel>
      </Border>
      <DataTemplate.Triggers>
        <Trigger SourceName="B" Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="{DynamicResource Hover}"/></Trigger>
        <DataTrigger Binding="{Binding Folder}" Value="True"><Setter TargetName="Q" Property="Background" Value="{DynamicResource Accent}"/></DataTrigger>
        <DataTrigger Binding="{Binding Sel}" Value="True">
          <Setter TargetName="B" Property="Background" Value="{DynamicResource Sel}"/>
          <Setter TargetName="B" Property="BorderBrush" Value="{DynamicResource Sel}"/>
          <Setter TargetName="Q" Property="Background" Value="#2EFFFFFF"/>
          <Setter TargetName="T" Property="Foreground" Value="{DynamicResource SelText}"/>
          <Setter TargetName="S" Property="Foreground" Value="{DynamicResource SelText}"/>
          <Setter TargetName="K" Property="BorderBrush" Value="{DynamicResource SelKbd}"/>
          <Setter TargetName="KT" Property="Foreground" Value="{DynamicResource SelText}"/>
        </DataTrigger>
        <DataTrigger Binding="{Binding Sub}" Value=""><Setter TargetName="S" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding Hint}" Value=""><Setter TargetName="K" Property="Visibility" Value="Collapsed"/></DataTrigger>
      </DataTemplate.Triggers>
    </DataTemplate>
  </Window.Resources>
  <Grid x:Name="Root">
    <Border Margin="24" CornerRadius="8" BorderThickness="1" Background="{DynamicResource Card}" BorderBrush="{DynamicResource CardLine}">
      <Border.Effect><DropShadowEffect BlurRadius="28" ShadowDepth="6" Opacity="0.35"/></Border.Effect>
      <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="180"/></Grid.ColumnDefinitions>
        <Grid.RowDefinitions><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>

        <!-- Search box (accent underline), RD header, action tiles, list of files or folders -->
        <Grid Margin="14,14,12,10">
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition/></Grid.RowDefinitions>
          <Grid x:Name="SearchArea" Height="44">
            <Border CornerRadius="6" BorderThickness="1" Background="{DynamicResource Box}" BorderBrush="{DynamicResource CardLine}"/>
            <Border Height="2" VerticalAlignment="Bottom" CornerRadius="0,0,6,6" Background="{DynamicResource Accent}"/>
            <DockPanel Margin="12,0">
              <Path Style="{StaticResource Ico}" Width="18" Height="18" Data="M17,10 A7,7 0 1 1 3,10 A7,7 0 1 1 17,10 M15,15 L21,21"/>
              <Border DockPanel.Dock="Right" Style="{StaticResource Kbd}"><TextBlock Text="Échap" FontSize="11" Foreground="{DynamicResource KbdText}"/></Border>
              <Grid Margin="10,0">
                <TextBox x:Name="Box" BorderThickness="0" Background="Transparent" FontSize="18" VerticalContentAlignment="Center"
                         Foreground="{DynamicResource Text}" CaretBrush="{DynamicResource Text}"/>
                <TextBlock Text="RD000" FontSize="18" Margin="3,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False" Foreground="{DynamicResource Dim}">
                  <TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Visibility" Value="Collapsed"/>
                    <Style.Triggers><DataTrigger Binding="{Binding Text, ElementName=Box}" Value=""><Setter Property="Visibility" Value="Visible"/></DataTrigger></Style.Triggers>
                  </Style></TextBlock.Style>
                </TextBlock>
              </Grid>
            </DockPanel>
          </Grid>
          <DockPanel x:Name="Header" Grid.Row="1" Margin="4,12,4,0">
            <TextBlock x:Name="RdName" FontSize="15" FontWeight="Bold"/>
            <TextBlock x:Name="RdPath" FontSize="12" Margin="10,0,0,1" VerticalAlignment="Bottom" TextTrimming="CharacterEllipsis" Foreground="{DynamicResource Muted}"/>
          </DockPanel>
          <!-- Empty box: the last items opened on this PC (RD folders, protocols, client projects), the first one highlighted -->
          <StackPanel x:Name="RecentPanel" Grid.Row="2" Margin="0,12,0,0" Visibility="Collapsed">
            <DockPanel Margin="4,0,4,6">
              <TextBlock DockPanel.Dock="Right" Text="↑ ↓ puis Entrée · Ctrl+lettre ouvre le fichier" FontSize="11" Foreground="{DynamicResource Muted}"/>
              <TextBlock Text="RÉCEMMENT OUVERTS" FontSize="11" FontWeight="Bold" Foreground="{DynamicResource Muted}"/>
            </DockPanel>
            <ItemsControl x:Name="RecentList" ItemTemplate="{StaticResource CardTpl}"/>
          </StackPanel>
          <!-- Shortcut column (Dossier, Manip, ...) on the left, the white list on the right. Only what exists is shown;
               with no shortcut (a list of folders to choose from) the column disappears and the list takes the whole width. -->
          <Grid Grid.Row="3" Grid.RowSpan="2" Margin="0,10,0,0">
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
          <ItemsControl x:Name="Tiles" Width="184" Margin="0,0,10,0" VerticalAlignment="Top" ItemTemplate="{StaticResource CardTpl}"/>
          <!-- White panel: a title line with a count, then the folder's other files (or a list to choose from) -->
          <Border x:Name="ListPanel" Grid.Column="1" Padding="4,4,4,6" VerticalAlignment="Top" CornerRadius="7" BorderThickness="1"
                  Background="{DynamicResource Box}" BorderBrush="{DynamicResource CardLine}">
            <DockPanel>
              <Border DockPanel.Dock="Top" Margin="0,0,0,3" Padding="10,6" BorderThickness="0,0,0,1" BorderBrush="{DynamicResource Line}">
                <DockPanel>
                  <TextBlock x:Name="PanelCount" DockPanel.Dock="Right" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource Muted}"/>
                  <TextBlock x:Name="PanelTitle" FontSize="11.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" Foreground="{DynamicResource Muted}"/>
                </DockPanel>
              </Border>
              <ItemsControl x:Name="Rows">
                <ItemsControl.ItemTemplate><DataTemplate>
                  <Border x:Name="R" Height="32" Margin="0,1,0,0" Padding="10,0" CornerRadius="5" Background="Transparent" Cursor="Hand">
                    <DockPanel>
                      <Path x:Name="P" Style="{StaticResource Ico}" Width="16" Height="16" Margin="0,0,10,0" Stroke="{DynamicResource Text}" Data="{Binding Geo}"/>
                      <Border x:Name="K" DockPanel.Dock="Right" Margin="8,0,0,0" Style="{StaticResource Kbd}">
                        <TextBlock x:Name="KT" Text="{Binding Hint}" FontSize="11" Foreground="{DynamicResource KbdText}"/>
                      </Border>
                      <TextBlock x:Name="S" DockPanel.Dock="Right" Text="{Binding Sub}" FontSize="12" Margin="10,0,0,0" VerticalAlignment="Center" Foreground="{DynamicResource Muted}"/>
                      <TextBlock x:Name="T" Text="{Binding Text}" FontSize="13.5" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" Foreground="{DynamicResource Text}"/>
                    </DockPanel>
                  </Border>
                  <DataTemplate.Triggers>
                    <Trigger SourceName="R" Property="IsMouseOver" Value="True"><Setter TargetName="R" Property="Background" Value="{DynamicResource Hover}"/></Trigger>
                    <DataTrigger Binding="{Binding Sel}" Value="True">
                      <Setter TargetName="R" Property="Background" Value="{DynamicResource Sel}"/>
                      <Setter TargetName="P" Property="Stroke" Value="{DynamicResource SelText}"/>
                      <Setter TargetName="T" Property="Foreground" Value="{DynamicResource SelText}"/>
                      <Setter TargetName="T" Property="FontWeight" Value="SemiBold"/>
                      <Setter TargetName="S" Property="Foreground" Value="{DynamicResource SelText}"/>
                      <Setter TargetName="S" Property="Opacity" Value="0.82"/>
                      <Setter TargetName="K" Property="BorderBrush" Value="{DynamicResource SelKbd}"/>
                      <Setter TargetName="KT" Property="Foreground" Value="{DynamicResource SelText}"/>
                    </DataTrigger>
                    <DataTrigger Binding="{Binding On}" Value="False">
                      <Setter TargetName="R" Property="Cursor" Value="Arrow"/>
                      <Setter TargetName="R" Property="Background" Value="Transparent"/>
                      <Setter TargetName="P" Property="Stroke" Value="{DynamicResource Dim}"/>
                      <Setter TargetName="T" Property="Foreground" Value="{DynamicResource Dim}"/>
                    </DataTrigger>
                    <DataTrigger Binding="{Binding Hint}" Value=""><Setter TargetName="K" Property="Visibility" Value="Collapsed"/></DataTrigger>
                  </DataTemplate.Triggers>
                </DataTemplate></ItemsControl.ItemTemplate>
              </ItemsControl>
            </DockPanel>
          </Border>
          </Grid>
        </Grid>

        <!-- Links rail: quick links and Mes liens (stops at the footer; the colour picker opens just above it) -->
        <Border Grid.Column="1" Background="{DynamicResource Side}" BorderBrush="{DynamicResource Line}" BorderThickness="1,0,0,0" CornerRadius="0,8,0,0">
          <Grid>
            <DockPanel Margin="8,14,8,8">
              <StackPanel>
                <TextBlock x:Name="LinksTitle" Text="Liens rapides" FontSize="12" FontWeight="SemiBold" Margin="8,0,0,6" Foreground="{DynamicResource Text}"/>
                <ItemsControl x:Name="Links" ItemTemplate="{StaticResource LinkTpl}"/>
                <TextBlock Text="Mes liens" FontSize="12" FontWeight="SemiBold" Margin="8,12,0,6" Foreground="{DynamicResource Text}"/>
                <ItemsControl x:Name="MyLinks" ItemTemplate="{StaticResource LinkTpl}"/>
                <Border x:Name="AddLink" Style="{StaticResource Hover}" Height="32" Margin="0,1" Padding="8,0,6,0" CornerRadius="4"
                        ToolTip="Ajouter votre propre lien vers un dossier ou un fichier (visible seulement par vous, sur ce PC)">
                  <DockPanel>
                    <Path Style="{StaticResource Ico}" Width="15" Height="15" Margin="0,0,8,0" Data="M12,5 L12,19 M5,12 L19,12"/>
                    <TextBlock Text="Ajouter un lien" FontSize="13" VerticalAlignment="Center" Foreground="{DynamicResource Muted}"/>
                  </DockPanel>
                </Border>
              </StackPanel>
            </DockPanel>
            <Border x:Name="Picker" Visibility="Collapsed" VerticalAlignment="Bottom" Margin="8,0,8,8" Padding="10,8,10,8" CornerRadius="8" BorderThickness="1"
                    Background="{DynamicResource Box}" BorderBrush="{DynamicResource CardLine}">
              <Border.Effect><DropShadowEffect BlurRadius="16" ShadowDepth="3" Opacity="0.25"/></Border.Effect>
              <StackPanel>
                <DockPanel Margin="0,0,0,6">
                  <TextBlock Text="Couleurs" FontSize="11" FontWeight="SemiBold" Foreground="{DynamicResource Muted}"/>
                  <TextBlock x:Name="SchemeName" FontSize="11" Margin="8,0,0,0" TextAlignment="Right" TextTrimming="CharacterEllipsis" Foreground="{DynamicResource Text}"/>
                </DockPanel>
                <ItemsControl x:Name="Swatches">
                  <ItemsControl.ItemsPanel><ItemsPanelTemplate><UniformGrid Columns="5"/></ItemsPanelTemplate></ItemsControl.ItemsPanel>
                  <ItemsControl.ItemTemplate><DataTemplate>
                    <Border x:Name="O" Width="26" Height="26" Margin="0,1" CornerRadius="13" BorderThickness="1" Background="Transparent" Cursor="Hand"
                            BorderBrush="{DynamicResource CardLine}" ToolTip="{Binding Name}">
                      <Border CornerRadius="12" BorderThickness="4" Background="{Binding Accent}" BorderBrush="{Binding Surface}" IsHitTestVisible="False"/>
                    </Border>
                    <DataTemplate.Triggers>
                      <Trigger SourceName="O" Property="IsMouseOver" Value="True"><Setter TargetName="O" Property="BorderBrush" Value="{DynamicResource Muted}"/></Trigger>
                      <DataTrigger Binding="{Binding On}" Value="True">
                        <Setter TargetName="O" Property="BorderBrush" Value="{DynamicResource Text}"/>
                        <Setter TargetName="O" Property="BorderThickness" Value="2"/>
                      </DataTrigger>
                    </DataTemplate.Triggers>
                  </DataTemplate></ItemsControl.ItemTemplate>
                </ItemsControl>
              </StackPanel>
            </Border>
          </Grid>
        </Border>

        <!-- Footer across the whole bar: a separator line, the message on the left, the tool buttons on the right -->
        <Border Grid.Row="1" Grid.Column="1" Background="{DynamicResource Side}" BorderBrush="{DynamicResource Line}" BorderThickness="1,0,0,0" CornerRadius="0,0,8,0"/>
        <Border Grid.Row="1" Grid.ColumnSpan="2" BorderThickness="0,1,0,0" BorderBrush="{DynamicResource Line}"/>
        <TextBlock x:Name="Message" Grid.Row="1" Margin="18,6,12,6" VerticalAlignment="Center" FontSize="12" TextWrapping="Wrap"/>
        <StackPanel Grid.Row="1" Grid.Column="1" Orientation="Horizontal" Margin="8">
          <Border x:Name="ThemeBtn" Style="{StaticResource Tool}"><Path x:Name="ThemeIco" Style="{StaticResource Ico}" Width="18" Height="18"/></Border>
          <Border x:Name="PaletteBtn" Style="{StaticResource Tool}" ToolTip="Changer les couleurs"><Path x:Name="PaletteIco" Style="{StaticResource Ico}" Width="18" Height="18"/></Border>
          <Border x:Name="KeyBtn" Style="{StaticResource Tool}"><Path x:Name="KeyIco" Style="{StaticResource Ico}" Width="18" Height="18"/></Border>
          <Border x:Name="Cog" Style="{StaticResource Tool}" ToolTip="Ouvrir les fichiers de RD Browser (réglages, scripts)"><Path x:Name="CogIco" Style="{StaticResource Ico}" Width="18" Height="18"/></Border>
        </StackPanel>
      </Grid>
    </Border>
  </Grid>
</Window>
'@)
foreach ($n in 'Box', 'SearchArea', 'Header', 'RdName', 'RdPath', 'Message', 'RecentPanel', 'RecentList', 'Tiles','ListPanel', 'PanelTitle', 'PanelCount', 'Rows', 'Links', 'LinksTitle', 'MyLinks', 'AddLink', 'ThemeBtn', 'ThemeIco', 'KeyBtn', 'Cog',
              'PaletteBtn', 'Picker', 'Swatches', 'SchemeName') {
    Set-Variable $n $window.FindName($n)
}

$icons = @{}
@{
    folder = 'M3,7 A2,2 0 0 1 5,5 L9,5 L11,7 L19,7 A2,2 0 0 1 21,9 L21,17 A2,2 0 0 1 19,19 L5,19 A2,2 0 0 1 3,17 Z'
    sheet  = 'M6,3 L18,3 A2,2 0 0 1 20,5 L20,19 A2,2 0 0 1 18,21 L6,21 A2,2 0 0 1 4,19 L4,5 A2,2 0 0 1 6,3 Z M4,9 L20,9 M4,15 L20,15 M10,3 L10,21'
    globe  = 'M21,12 A9,9 0 1 1 3,12 A9,9 0 1 1 21,12 Z M3,12 L21,12 M12,3 C8,7 8,17 12,21 M12,3 C16,7 16,17 12,21'
    calc   = 'M6,2 L18,2 A2,2 0 0 1 20,4 L20,20 A2,2 0 0 1 18,22 L6,22 A2,2 0 0 1 4,20 L4,4 A2,2 0 0 1 6,2 Z M8,6 L16,6 L16,10 L8,10 Z M8,14 L8.01,14 M12,14 L12.01,14 M16,14 L16.01,14 M8,18 L8.01,18 M12,18 L12.01,18 M16,18 L16.01,18'
    doc    = 'M14,3 L7,3 A2,2 0 0 0 5,5 L5,19 A2,2 0 0 0 7,21 L17,21 A2,2 0 0 0 19,19 L19,8 Z M14,3 L14,8 L19,8 M9,13 L15,13 M9,17 L15,17'
    pdf    = 'M14,3 L7,3 A2,2 0 0 0 5,5 L5,19 A2,2 0 0 0 7,21 L17,21 A2,2 0 0 0 19,19 L19,8 Z M14,3 L14,8 L19,8 M8,17 L16,17 L16,12 L8,12 Z'
    slides = 'M4,4 L20,4 A1,1 0 0 1 21,5 L21,16 A1,1 0 0 1 20,17 L4,17 A1,1 0 0 1 3,16 L3,5 A1,1 0 0 1 4,4 Z M12,17 L12,21 M8,21 L16,21'
    image  = 'M5,3 L19,3 A2,2 0 0 1 21,5 L21,19 A2,2 0 0 1 19,21 L5,21 A2,2 0 0 1 3,19 L3,5 A2,2 0 0 1 5,3 Z M10,9 A1.5,1.5 0 1 1 7,9 A1.5,1.5 0 1 1 10,9 Z M21,15 L16,10 L5,21'
    file   = 'M14,3 L7,3 A2,2 0 0 0 5,5 L5,19 A2,2 0 0 0 7,21 L17,21 A2,2 0 0 0 19,19 L19,8 Z M14,3 L14,8 L19,8'
    rein   = $kidneyPath   # kidney with calyces (also the application icon)
    cellule = 'M12,3 C16.5,2.6 20.8,5.6 21,10.5 C21.2,15 18.5,20.5 12.5,21 C7,21.4 3,17.8 3,12.5 C3,7.2 7,3.4 12,3 Z M16.5,11.5 A3.5,3.5 0 1 1 9.5,11.5 A3.5,3.5 0 1 1 16.5,11.5 Z M7.5,15.5 L7.51,15.5 M16.5,17 L16.51,17'   # cell: outline, nucleus, two organelles
    # quick-link icons from the Lucide set (lucide.dev, ISC licence), redrawn as single paths
    horloge     = 'M 22 12 A 10 10 0 1 1 2 12 A 10 10 0 1 1 22 12 Z M 12 6 v 6 l 4 2'
    calendrier  = 'M 8 2 v 3 M 16 2 v 3 M 5 3 H 19 A 2 2 0 0 1 21 5 V 19 A 2 2 0 0 1 19 21 H 5 A 2 2 0 0 1 3 19 V 5 A 2 2 0 0 1 5 3 Z M 3 9 h 18'
    fiole       = 'M 14 2 v 6 a 2 2 0 0 0 .245 .96 l 5.51 10.08 A 2 2 0 0 1 18 22 H 6 a 2 2 0 0 1 -1.755 -2.96 l 5.51 -10.08 A 2 2 0 0 0 10 8 V 2 M 6.453 15 h 11.094 M 8.5 2 h 7'
    microscope  = 'M 6 18 h 8 M 3 22 h 18 M 14 22 a 7 7 0 1 0 0 -14 h -1 M 9 14 h 2 M 9 12 a 2 2 0 0 1 -2 -2 V 6 h 6 v 4 a 2 2 0 0 1 -2 2 Z M 12 6 V 3 a 1 1 0 0 0 -1 -1 H 9 a 1 1 0 0 0 -1 1 v 3'
    thermometre = 'M 14 4 v 10.54 a 4 4 0 1 1 -4 0 V 4 a 2 2 0 0 1 4 0 Z'
    congelateur = 'M 10 20 l -1.25 -2.5 L 6 18 M 10 4 L 8.75 6.5 L 6 6 M 14 20 l 1.25 -2.5 L 18 18 M 14 4 l 1.25 2.5 L 18 6 M 17 21 l -3 -6 h -4 M 17 3 l -3 6 l 1.5 3 M 2 12 h 6.5 L 10 9 M 20 10 l -1.5 2 l 1.5 2 M 22 12 h -6.5 L 14 15 M 4 10 l 1.5 2 L 4 14 M 7 21 l 3 -6 l -1.5 -3 M 7 3 l 3 6 h 4'
    pipette     = 'M 12 9 l -8.414 8.414 A 2 2 0 0 0 3 18.828 v 1.344 a 2 2 0 0 1 -.586 1.414 A 2 2 0 0 1 3.828 21 h 1.344 a 2 2 0 0 0 1.414 -.586 L 15 12 M 18 9 l .4 .4 a 1 1 0 1 1 -3 3 l -3.8 -3.8 a 1 1 0 1 1 3 -3 l .4 .4 l 3.4 -3.4 a 1 1 0 1 1 3 3 z M 2 22 l .414 -.414'
    tube        = 'M 14.5 2 v 17.5 c 0 1.4 -1.1 2.5 -2.5 2.5 c -1.4 0 -2.5 -1.1 -2.5 -2.5 V 2 M 8.5 2 h 7 M 14.5 16 h -5'
    seringue    = 'M 18 2 l 4 4 M 17 7 l 3 -3 M 19 9 L 8.7 19.3 c -1 1 -2.5 1 -3.4 0 l -.6 -.6 c -1 -1 -1 -2.5 0 -3.4 L 15 5 M 9 11 l 4 4 M 5 19 l -3 3 M 14 4 l 6 6'
    planning    = 'M 16 14 v 2.2 l 1.6 1 M 16 4 h 2 a 2 2 0 0 1 2 2 v .832 M 8 4 H 6 a 2 2 0 0 0 -2 2 v 14 a 2 2 0 0 0 2 2 h 2 M 22 16 A 6 6 0 1 1 10 16 A 6 6 0 1 1 22 16 Z M 9 2 H 15 A 1 1 0 0 1 16 3 V 5 A 1 1 0 0 1 15 6 H 9 A 1 1 0 0 1 8 5 V 3 A 1 1 0 0 1 9 2 Z'
    liste       = 'M 9 2 H 15 A 1 1 0 0 1 16 3 V 5 A 1 1 0 0 1 15 6 H 9 A 1 1 0 0 1 8 5 V 3 A 1 1 0 0 1 9 2 Z M 16 4 h 2 a 2 2 0 0 1 2 2 v 14 a 2 2 0 0 1 -2 2 H 6 a 2 2 0 0 1 -2 -2 V 6 a 2 2 0 0 1 2 -2 h 2 M 12 11 h 4 M 12 16 h 4 M 8 11 h .01 M 8 16 h .01'
    equipe      = 'M 16 21 v -2 a 4 4 0 0 0 -4 -4 H 6 a 4 4 0 0 0 -4 4 v 2 M 16 3.128 a 4 4 0 0 1 0 7.744 M 22 21 v -2 a 4 4 0 0 0 -3 -3.87 M 13 7 A 4 4 0 1 1 5 7 A 4 4 0 1 1 13 7 Z'
    box    = 'M21,8 L12,3 L3,8 L3,16 L12,21 L21,16 Z M3,8 L12,13 L21,8 M12,13 L12,21'
    moon   = 'M21,12.79 A9,9 0 1 1 11.21,3 A7,7 0 0 0 21,12.79 Z'
    sun    = 'M16,12 A4,4 0 1 1 8,12 A4,4 0 1 1 16,12 Z M12,2 L12,4 M12,20 L12,22 M4.93,4.93 L6.34,6.34 M17.66,17.66 L19.07,19.07 M2,12 L4,12 M20,12 L22,12 M4.93,19.07 L6.34,17.66 M17.66,6.34 L19.07,4.93'
    key    = 'M3,6 L21,6 A1,1 0 0 1 22,7 L22,17 A1,1 0 0 1 21,18 L3,18 A1,1 0 0 1 2,17 L2,7 A1,1 0 0 1 3,6 Z M6,10 L6.01,10 M10,10 L10.01,10 M14,10 L14.01,10 M18,10 L18.01,10 M7,14 L17,14'
    palette = 'M12,3 A9,9 0 0 0 12,21 C13.1,21 13.8,20.2 13.8,19.2 C13.8,18.7 13.6,18.3 13.3,18 C13,17.7 12.8,17.3 12.8,16.8 C12.8,15.8 13.6,15 14.6,15 L17,15 A4,4 0 0 0 21,11 C21,6.6 17,3 12,3 Z M7.5,11.5 L7.51,11.5 M9.5,7.5 L9.51,7.5 M14.5,7.5 L14.51,7.5 M17,11 L17.01,11'
    cog    = 'M15,12 A3,3 0 1 1 9,12 A3,3 0 1 1 15,12 Z M19.4,15 a1.65,1.65 0 0 0 .33,1.82 l.06,.06 a2,2 0 1 1 -2.83,2.83 l-.06,-.06 a1.65,1.65 0 0 0 -1.82,-.33 a1.65,1.65 0 0 0 -1,1.51 V21 a2,2 0 1 1 -4,0 v-.09 A1.65,1.65 0 0 0 9,19.4 a1.65,1.65 0 0 0 -1.82,.33 l-.06,.06 a2,2 0 1 1 -2.83,-2.83 l.06,-.06 a1.65,1.65 0 0 0 .33,-1.82 a1.65,1.65 0 0 0 -1.51,-1 H3 a2,2 0 1 1 0,-4 h.09 A1.65,1.65 0 0 0 4.6,9 a1.65,1.65 0 0 0 -.33,-1.82 l-.06,-.06 a2,2 0 1 1 2.83,-2.83 l.06,.06 A1.65,1.65 0 0 0 9,4.6 a1.65,1.65 0 0 0 1,-1.51 V3 a2,2 0 1 1 4,0 v.09 a1.65,1.65 0 0 0 1,1.51 a1.65,1.65 0 0 0 1.82,-.33 l.06,-.06 a2,2 0 1 1 2.83,2.83 l-.06,.06 A1.65,1.65 0 0 0 19.4,9 a1.65,1.65 0 0 0 1.51,1 H21 a2,2 0 1 1 0,4 h-.09 a1.65,1.65 0 0 0 -1.51,1 Z'
}.GetEnumerator() | ForEach-Object { $icons[$_.Key] = [Windows.Media.Geometry]::Parse($_.Value) }
$window.FindName('KeyIco').Data = $icons.key
$window.FindName('CogIco').Data = $icons.cog
$window.FindName('PaletteIco').Data = $icons.palette
$linkIcons = @{ calculatrice = 'calc'; document = 'doc'; carton = 'box'; tableau = 'sheet'; web = 'globe'; dossier = 'folder'; rein = 'rein'; cellule = 'cellule'
               horloge = 'horloge'; calendrier = 'calendrier'; fiole = 'fiole'; microscope = 'microscope'; thermometre = 'thermometre'; congelateur = 'congelateur'; pipette = 'pipette'; tube = 'tube'; seringue = 'seringue'; planning = 'planning'; liste = 'liste'; equipe = 'equipe' }

# ---------------------------------------------------------------- colours (each PC remembers its mode and scheme; first time follows Windows, scheme Pétrole)
# Each scheme: id saved in scheme.txt, name shown in the picker, accent tint of the window surface,
# then six colours per mode: card, links rail, text, accent, text on accent, error. Everything else is mixed from them.
function New-Scheme($id, $name, $tint, $light, $dark) { [pscustomobject]@{ Id = $id; Name = $name; Tint = $tint; L = -split $light; D = -split $dark } }
$Schemes = @(
    New-Scheme 'bleu'      'Bleu'             0.08 '#FBFBFC #F0F2F5 #1D232A #0B62C4 #FFFFFF #B3261E' '#1F242B #191D23 #E8EBEF #3D84DB #FFFFFF #FF8A80'
    New-Scheme 'graphite'  'Graphite'         0    '#FAFAFA #EFEFEF #1C1C1C #3A3A3A #FFFFFF #B3261E' '#202020 #1A1A1A #EDEDED #D6D6D6 #141414 #FF8A80'
    New-Scheme 'ardoise'   'Ardoise'          0.07 '#F8FAFC #EEF2F7 #1E293B #475F8A #FFFFFF #B3261E' '#1B2230 #151B26 #E2E8F0 #8AA4D0 #0E1420 #FF8A80'
    New-Scheme 'ocean'     'Océan'            0.07 '#F8FBFD #EBF3F8 #12263A #00639B #FFFFFF #B3261E' '#142230 #101B26 #E0ECF5 #4FB3E8 #002236 #FF8A80'
    New-Scheme 'glacier'   'Glacier'          0.06 '#FBFDFE #EEF6F9 #1B2B33 #13789A #FFFFFF #B3261E' '#172328 #121D21 #E2F1F6 #6FD0EA #032430 #FF8A80'
    New-Scheme 'petrole'   'Pétrole'          0.07 '#F9FBFC #EBF2F5 #14262E #086F8E #FFFFFF #B3261E' '#16222A #111B21 #E1EEF3 #4BB0D3 #04202B #FF8A80'
    New-Scheme 'sarcelle'  'Sarcelle'         0.07 '#FAFCFC #ECF3F3 #15292A #0E7C7B #FFFFFF #B3261E' '#172324 #121C1D #E3F0EF #3DBAB3 #06201F #FF8A80'
    New-Scheme 'excel'     'Vert Excel'       0.07 '#FBFCFB #EEF3EF #1B2A20 #217346 #FFFFFF #B3261E' '#1C2420 #161D19 #E5EEE8 #4CAF7A #0A1F12 #FF8A80'
    New-Scheme 'foret'     'Forêt'            0.07 '#F9FBF7 #EDF2E8 #1F2A1B #3F6B2A #FFFFFF #B3261E' '#1D231A #171C14 #E6EDE1 #8BBE6A #121A0C #FF8A80'
    New-Scheme 'sauge'     'Sauge'            0.06 '#FAFBF9 #EFF2EE #232B26 #5E7F6B #FFFFFF #B3261E' '#212623 #1A1E1C #E4EAE6 #94B8A2 #142019 #FF8A80'
    New-Scheme 'sable'     'Sable'            0.07 '#FCFBF8 #F3F0E8 #2B271E #8A6D3B #FFFFFF #B3261E' '#24221C #1D1B16 #EEEADF #D4B27A #241A08 #FF8A80'
    New-Scheme 'ambre'     'Ambre'            0.07 '#FFFCF7 #F7F1E6 #2A2216 #9A5B00 #FFFFFF #B3261E' '#241F18 #1D1913 #F1EADF #F0A93B #241500 #FF8A80'
    New-Scheme 'orange'    'Orange sécurité'  0.06 '#FCFBFA #F3F0ED #23201D #C2410C #FFFFFF #9F1239' '#22201E #1B1917 #EEEAE6 #FF8A4C #2A0E00 #FF7A9A'
    New-Scheme 'brique'    'Brique'           0.06 '#FBFAF9 #F3EFEC #2A1F1B #A63F27 #FFFFFF #9F1239' '#251E1C #1E1816 #F0E6E2 #E87F63 #2A0F07 #FF7A9A'
    New-Scheme 'bordeaux'  'Bordeaux'         0.06 '#FCFAFA #F4EEEF #2A1B1E #8C1C3A #FFFFFF #B45309' '#261C1F #1F1719 #F1E4E7 #E0708E #2A0A12 #FDBA74'
    New-Scheme 'rose'      'Rose'             0.06 '#FDFAFB #F7EEF1 #2C1D23 #B8395F #FFFFFF #B45309' '#281D21 #20171B #F3E5EA #F08BAE #2E0B18 #FDBA74'
    New-Scheme 'prune'     'Prune'            0.07 '#FCFAFC #F3EEF4 #261C29 #7A3E8C #FFFFFF #B3261E' '#241D27 #1D1720 #EEE5F1 #C48ADB #22102B #FF8A80'
    New-Scheme 'lavande'   'Lavande'          0.07 '#FBFAFE #F1EFF8 #221F33 #6550C8 #FFFFFF #B3261E' '#1F1D2B #191724 #E9E6F5 #A898F2 #17112F #FF8A80'
    New-Scheme 'indigo'    'Indigo'           0.07 '#F9FAFE #EDEFF9 #1A1D35 #3442A8 #FFFFFF #B3261E' '#1A1D2E #151826 #E3E6F7 #8090F0 #0D1030 #FF8A80'
    New-Scheme 'moka'      'Moka'             0.06 '#FBF9F8 #F2EDEA #2A211D #6F4E37 #FFFFFF #B3261E' '#241E1B #1D1815 #EFE6E0 #C49A7C #24140A #FF8A80'
    New-Scheme 'contraste' 'Contraste élevé'  0    '#FFFFFF #F0F0F0 #000000 #0037B3 #FFFFFF #A00000' '#000000 #0D0D0D #FFFFFF #FFD400 #000000 #FF6B6B'
)

function Get-Mix($a, $b, $t) {   # colour a moved a fraction t of the way to colour b
    $x = foreach ($i in 1, 3, 5) { [Convert]::ToInt32($a.Substring($i, 2), 16) }
    $y = foreach ($i in 1, 3, 5) { [Convert]::ToInt32($b.Substring($i, 2), 16) }
    '#' + (-join (0..2 | ForEach-Object { '{0:X2}' -f [int][math]::Floor($x[$_] + ($y[$_] - $x[$_]) * $t + 0.5) }))
}

function Get-Palette($scheme, $mode) {
    $card, $side, $text, $accent, $onAccent, $err = if ($mode -eq 'dark') { $scheme.D } else { $scheme.L }
    $tint = if ($mode -eq 'dark' -and $scheme.Tint) { $scheme.Tint + 0.02 } else { $scheme.Tint }
    [ordered]@{
        Card = (Get-Mix $card $accent $tint); Box = $card; CardLine = (Get-Mix $card $text 0.16)
        Side = $side; Line = (Get-Mix $side $text 0.09); Hover = (Get-Mix $side $text 0.06)
        Text = $text; Muted = (Get-Mix $text $card 0.36); Dim = (Get-Mix $text $card 0.56)
        KbdLine = (Get-Mix $card $text 0.2); KbdText = (Get-Mix $text $card 0.28)
        Accent = $accent; Sel = $accent; SelText = $onAccent; SelKbd = (Get-Mix $accent $onAccent 0.45); Error = $err
    }
}

function Set-Look {   # applies $themeName (light/dark) and $schemeIdx to the window and the colour picker
    $conv = New-Object Windows.Media.BrushConverter
    foreach ($c in (Get-Palette $Schemes[$schemeIdx] $themeName).GetEnumerator()) { $window.Resources[$c.Key] = $conv.ConvertFromString($c.Value) }
    $ThemeIco.Data = $icons[$(if ($themeName -eq 'dark') { 'sun' } else { 'moon' })]
    $ThemeBtn.ToolTip = if ($themeName -eq 'dark') { 'Passer en mode clair' } else { 'Passer en mode sombre' }
    $SchemeName.Text = $Schemes[$schemeIdx].Name
    $Swatches.ItemsSource = @(for ($i = 0; $i -lt $Schemes.Count; $i++) {
        $p = Get-Palette $Schemes[$i] $themeName
        [pscustomobject]@{ I = $i; Name = $Schemes[$i].Name; Accent = $conv.ConvertFromString($p.Accent); Surface = $conv.ConvertFromString($p.Card); On = ($i -eq $schemeIdx) }
    })
}

function Show-Picker([bool]$open) {
    $Picker.Visibility = if ($open) { 'Visible' } else { 'Collapsed' }
    if ($open) { $PaletteBtn.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'Hover') }
    else { $PaletteBtn.ClearValue([Windows.Controls.Border]::BackgroundProperty) }
}
function Save-Pref($file, $value) { try { $null = New-Item -ItemType Directory -Force $appDir; Set-Content -LiteralPath $file $value -Encoding ASCII } catch { } }

# ---------------------------------------------------------------- background readers
# Reading the NAS can take seconds, so the window never does it after start-up: readers, set up once and reused, read out
# of sight, and the window collects each result when it is ready (checked every 100 ms). Each reading names the function
# that receives its result, e.g. Start-Reading $readFiles @{ path = $folder } 'Complete-FolderFiles' -Now.
# A reader does not see this script's functions or variables: what it runs ($readFiles ...) uses only what it is given.
# Two sets of 4, so that what the person waits for (a folder's files, the folder list) never waits behind readings that
# can wait (settings, recent folders' squares), even when some of those hang on a share that does not answer.
function New-Readers([int]$max) {   # a set of readers, made ready out of sight (start-up does not wait for it)
    $pool = [runspacefactory]::CreateRunspacePool(1, $max)
    $pool.CleanupInterval = [TimeSpan]::FromMinutes(2)   # readers left idle are let go after 2 minutes (memory)
    @{ Pool = $pool; Opening = $pool.BeginOpen($null, $null) }
}
$readers    = New-Readers 4   # readings that can wait: settings, recent folders' squares
$nowReaders = New-Readers 4   # what the person waits for: a folder's files, the folder list
$readings = New-Object Collections.ArrayList   # readings whose result has not been collected yet
$readingTimer = New-Object Windows.Threading.DispatcherTimer
$readingTimer.Interval = [TimeSpan]::FromMilliseconds(100)
$readingTimer.Add_Tick({ Receive-Readings })

function Start-Reading([scriptblock]$work, [hashtable]$params, [string]$done, $tag, [int]$wait = 0, [switch]$Now) {
    # $done receives the reading (its .Tag, .Failed) and the result. $wait: milliseconds the window may wait for a quick
    # result, to draw it in one go; if it came in time, it has already been given to $done (.Collected is set).
    # -Now: something the person waits for, read by the second set of readers.
    $set = if ($Now) { $nowReaders } else { $readers }
    if ($set.Opening) { try { $set.Pool.EndOpen($set.Opening) } catch { }; $set.Opening = $null }   # first use: make sure the set is ready
    if ($set.Pool -and "$($set.Pool.RunspacePoolStateInfo.State)" -ne 'Opened') { $set.Pool = $null }   # could not be set up, or broken:
                                                                                                         # one fresh reader per reading, as before
    $ps = [powershell]::Create()
    if ($set.Pool) { $ps.RunspacePool = $set.Pool }
    [void]$ps.AddScript($work, $true).AddParameters($params)   # $true: nothing is left behind in the reader for the next reading
    $job = @{ PS = $ps; Handle = $ps.BeginInvoke(); Done = $done; Tag = $tag; Failed = $false; Collected = $false }
    if ($wait -and $job.Handle.AsyncWaitHandle.WaitOne($wait)) { Complete-Reading $job; return $job }
    [void]$readings.Add($job); $readingTimer.Start()
    $job
}

function Complete-Reading($job) {   # gives a finished reading's result to its function
    $out = @()
    try { $out = @($job.PS.EndInvoke($job.Handle)) } catch { }
    $job.Failed = $job.PS.HadErrors
    $job.PS.Dispose()
    $job.Collected = $true
    $null = & $job.Done $job $out
}

function Receive-Readings {   # the timer: collects every finished reading; stops when none is left
    foreach ($job in @($readings | Where-Object { $_.Handle.IsCompleted })) { $readings.Remove($job); Complete-Reading $job }
    if (-not $readings.Count) { $readingTimer.Stop() }
}

# A folder's files (root only); 'missing' if the folder is gone or cannot be opened
$readFiles = { param($path) try { $d = [IO.DirectoryInfo]$path; if ($d.Exists) { $d.GetFiles() } else { 'missing' } } catch { 'missing' } }

# ---------------------------------------------------------------- state and rendering
# The bar is always in exactly one situation, $S.Mode; the screen (Render) and the keys both follow it:
#   empty         nothing to search yet (box empty, nothing opened on this PC; or a prefix alone like "RD"): a hint
#   recent        box empty: the last items opened ($S.Recents), the first one highlighted
#   loading       the list of folders is being read; the search runs again when it arrives
#   none          nothing found for what was typed
#   folder        one folder found ($S.Folder): shortcut column + its other files ($S.Files); while $S.FilesLoading, only the Dossier card
#   protocol      one protocol found ($S.Folder, its PDF and Word in .Docs): PDF and Word cards
#   chooseFolder  several folders or protocols found ($S.Pick), or guesses for a typing mistake ($S.Near): choose one
#   chooseFile    several files for one shortcut, e.g. two Manip ($S.Pick): choose one; Échap goes back to the folder
# $S.FolderPick keeps the list a folder or protocol was chosen from, so that Échap can go back to it.
$S = @{ Mode = 'empty'; Sel = -1; Rd = $null; Near = $false; Where = $null; Folder = $null; Matches = @{}; Files = @(); Pick = $null; PickLabel = ''; PickTotal = 0; FolderPick = $null
        Recents = @(); Restore = $null; Visible = $false; Quitting = $false; Capture = $false; Dialog = $false
        FilesLoading = $false; PendingButton = $null; RecentAct = $null; Shown = 0 }   # Restore: a recent item being shown again; FilesLoading: a folder's files are
                                                                     # still being read; Shown counts the folders shown, to drop late results
# RecentAct: a recent item's square was clicked: its action and that item's search, done once the item is shown again
# Sel: the highlighted line (0, 1 ...). In a folder or protocol, a card instead: -1 = the Dossier card (a protocol: its PDF),
#      -2 - i = shortcut card i (Manip = card 1 -> -3; a protocol's Word -> -3).
$fg = [Windows.Controls.TextBlock]::ForegroundProperty

function Set-Message($text, [switch]$IsError) {
    $S.MsgText = $text; $S.MsgErr = [bool]$IsError   # remembered, so a hover hint can put it back
    $Message.Text = $text
    $Message.Visibility = if ($text) { 'Visible' } else { 'Collapsed' }
    $Message.SetResourceReference($fg, $(if ($IsError) { 'Error' } else { 'Muted' }))
}

function Get-Count {   # how many lines can be highlighted with ↑ ↓ in the current mode
    switch ($S.Mode) {
        'recent'       { return @($S.Recents).Count }
        'chooseFolder' { return @($S.Pick).Count }
        'chooseFile'   { return @($S.Pick).Count }
        'folder'       { return @($S.Files).Count }
    }
    0
}
function Get-Live { $n = Get-Count; if ($n) { 0..($n - 1) } }   # indexes of those lines

function Set-Panel($title, $count) {   # the white list panel: hidden when there is nothing to list
    $ListPanel.Visibility = if ($title) { 'Visible' } else { 'Collapsed' }
    $PanelTitle.Text = $title
    $PanelCount.Text = "$count"
}

function New-Row($i, $geo, $text, $sub) {   # one line of the white list
    $sel = $i -eq $S.Sel
    [pscustomobject]@{ I = $i; Geo = $geo; Text = $text; Sub = $sub; On = $true; Sel = $sel; Hint = $(if ($sel) { 'Entrée' } else { '' }) }
}

function Get-Window($n) {   # first and last line to show: $pickRows lines around the highlighted one, and where that is
    $first = [math]::Max(0, [math]::Min([math]::Max(0, $S.Sel) - 3, $n - $pickRows))
    $last  = [math]::Min($n, $first + $pickRows) - 1
    $where = if ($n -gt $pickRows) { "lignes $($first + 1)-$($last + 1) sur $n (↑↓ pour défiler)" } else { '' }
    $first, $last, $where
}

function Join-Message { @($args | Where-Object { $_ }) -join ' · ' }   # the non-empty parts of a message, separated by " · "

function Render {
    $m = $S.Mode
    $shown = $m -in 'folder', 'protocol', 'chooseFile'   # one folder or protocol on screen
    $Header.Visibility = if ($m -in 'empty', 'recent') { 'Collapsed' } else { 'Visible' }
    $RdName.Text = if ($shown) { $S.Folder.Name } elseif ($m -eq 'none') { "$($S.Rd) introuvable" } else { $S.Rd }
    $RdName.SetResourceReference($fg, $(if ($m -eq 'none') { 'Error' } else { 'Text' }))
    $RdPath.Text = if ($shown) { $S.Folder.FullName } else { "dans $($S.Where)" }
    $RecentPanel.Visibility = if ($m -eq 'recent') { 'Visible' } else { 'Collapsed' }
    $RecentList.ItemsSource = if ($m -eq 'recent') { @(for ($i = 0; $i -lt $S.Recents.Count; $i++) { New-RecentCard $i $S.Recents[$i] }) }
    Build-Tiles
    $Rows.ItemsSource = $null
    Set-Panel '' 0
    $n = Get-Count
    $first, $last, $where = Get-Window $n
    switch ($m) {
        { $_ -in 'empty', 'recent' } {
            if ($configError) { Set-Message $configError -IsError }   # settings problem: say it where people look
            else { Set-Message ('Tapez un numéro, un code ou des mots (' + (@($locations | ForEach-Object Name) -join ', ') + ')') }
        }
        'loading' { Set-Message 'Chargement de la liste…' }
        'none' {   # nothing found because the locations could not be read: say so, not just "introuvable"
            if ($projFail) { Set-Message "Emplacements inaccessibles : $(@($locations | ForEach-Object Root) -join ' ; ')" -IsError } else { Set-Message '' }
        }
        'protocol' {   # say which versions exist
            $v = @(if ($S.Folder.Docs.Pdf) { 'PDF' }; if ($S.Folder.Docs.Word) { 'Word' }) -join ' et '
            Set-Message (Join-Message "Protocole en $v" $(if ($S.FolderPick) { 'Échap pour revenir à la liste' }))
        }
        'folder' {   # the folder's other files, by type
            $Rows.ItemsSource = @(for ($i = $first; $i -le $last; $i++) {
                $f = $S.Files[$i]; New-Row $i $icons[(Get-FileIcon $f.Extension)] $f.Name $f.LastWriteTime.ToString('yyyy-MM-dd')
            })
            Set-Panel $(if ($n) { 'Autres fichiers du dossier' } else { '' }) $n
            if ($S.FilesLoading) { Set-Message (Join-Message 'Lecture des fichiers…' $(if ($S.FolderPick) { 'Échap pour revenir à la liste des dossiers' })) }
            elseif ($S.FolderPick) { Set-Message (Join-Message 'Échap pour revenir à la liste des dossiers' $where) }
            elseif ($n) { Set-Message $where }
            elseif (@($S.Matches.Values | Where-Object { $_.Count }).Count) { Set-Message 'Pas d''autre fichier à la racine de ce dossier' }
            else { Set-Message 'Aucun fichier à la racine de ce dossier' }
        }
        'chooseFolder' {   # several folders or protocols; or guesses ($S.Near), even just one
            $Rows.ItemsSource = @(for ($i = $first; $i -le $last; $i++) {
                $p = $S.Pick[$i]; New-Row $i $(if ($p.Docs) { $icons.pdf } else { $icons.folder }) $p.Name $p.Enterprise
            })
            Set-Panel "Résultats $(if ($S.Near) { 'approchants ' })pour « $($S.Rd) »" $(if ($S.PickTotal -gt $n) { "$n sur $($S.PickTotal)" } else { $n })
            Set-Message $(if ($S.Near) { Join-Message "Rien d'exact pour « $($S.Rd) » : noms à une faute de frappe près" $where }
                          elseif ($S.PickTotal -gt $n) { Join-Message "$($S.PickTotal) résultats - les $n premiers ici. Ajoutez un mot ou un numéro pour préciser" $where }
                          else { Join-Message "$n résultats pour $($S.Rd) - choisissez-en un" $where })
        }
        'chooseFile' {   # several files for one shortcut
            $Rows.ItemsSource = @(for ($i = $first; $i -le $last; $i++) {
                $f = $S.Pick[$i]; New-Row $i $icons[(Get-FileIcon $f.Extension)] $f.Name $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm')
            })
            Set-Panel "Fichiers $($S.PickLabel)" $n
            Set-Message (Join-Message "$n fichiers $($S.PickLabel) trouvés - choisissez-en un (Échap pour revenir)" $where)
        }
    }
}

# ---------------------------------------------------------------- cards (shortcut column and recent items share one design, CardTpl)
# colour of a card's square: by file type, or by kind of recent item; 'folder' uses the accent colour of the chosen scheme
$cardTints = @{ sheet = '#107C41'; doc = '#185ABD'; pdf = '#C42B1C'; slides = '#C2410C'; image = '#7A3E8C'; file = '#5B6A6A'
                protocol = '#9A5B00'; client = '#5B4BA8'; folder = '#00000000' }
function New-Card($i, $icon, $tint, $text, $sub, $tip, $sel, $hint) {
    [pscustomobject]@{ I = $i; Geo = $icons[$icon]; Tint = $cardTints[$tint]; Folder = ($tint -eq 'folder'); Text = $text; Sub = $sub; Tip = $tip
                       On = $true; Sel = [bool]$sel; Hint = $hint; Minis = $null }   # Minis: a recent item's small squares (none elsewhere)
}

function Build-Tiles {   # the shortcut column: only what exists; Entrée opens the folder while no file is highlighted
    $m = $S.Mode
    $Tiles.Visibility = if ($m -in 'folder', 'protocol', 'chooseFile') { 'Visible' } else { 'Collapsed' }
    if ($m -eq 'protocol') {   # its PDF and/or Word; Entrée opens the PDF, or the Word when there is no PDF
        $d = $S.Folder.Docs
        $Tiles.ItemsSource = @(
            if ($d.Pdf)  { $sel = $S.Sel -eq -1; New-Card 0 'pdf' 'pdf' 'PDF' (Split-Path $d.Pdf -Leaf) "$($d.Pdf) ($(if ($sel) { 'Entrée ou ' })Ctrl+P)" $sel $(if ($sel) { '↵' } else { 'P' }) }
            if ($d.Word) { $sel = $S.Sel -eq -3 -or ($S.Sel -eq -1 -and -not $d.Pdf); New-Card 1 'doc' 'doc' 'Word' (Split-Path $d.Word -Leaf) "$($d.Word) ($(if ($sel) { 'Entrée ou ' })Ctrl+W)" $sel $(if ($sel) { '↵' } else { 'W' }) }
        )
        return
    }
    if ($m -notin 'folder', 'chooseFile') { $Tiles.ItemsSource = $null; return }
    $Tiles.ItemsSource = @(for ($i = 0; $i -lt $buttons.Count; $i++) {
        $b = $buttons[$i]; $found = @($S.Matches[$i])
        if ($b.Type -notin 'folder', 'file') { continue }   # buttons of any other type are not set up yet: hidden
        $letter = Get-ButtonLetter $i
        $key = "Ctrl+$letter"
        if ($b.Type -eq 'folder') {
            $sel = $m -eq 'folder' -and $S.Sel -eq -1
            New-Card $i 'folder' 'folder' $b.Label 'Ouvrir le dossier' "Ouvrir le dossier dans l'Explorateur ($(if ($sel) { 'Entrée ou ' })$key)" $sel $(if ($sel) { '↵' } else { $letter })
        } elseif ($found.Count) {   # a file button with nothing found is not shown at all
            $sel = $m -eq 'folder' -and $S.Sel -eq -2 - $i   # reached with ↓ from the Dossier card
            $sub = if ($found.Count -gt 1) { "$($found.Count) fichiers" } else { $found[0].Name }
            $icon = Get-FileIcon $found[0].Extension
            New-Card $i $icon $icon $b.Label $sub "$sub · Ouvrir le fichier $($b.Label) ($(if ($sel) { 'Entrée ou ' })$key)" $sel $(if ($sel) { '↵' } else { $letter })   # tip: the full name, in case it is cut
        }
    })
}

# ---------------------------------------------------------------- "Récemment ouverts": the last items opened on this PC
# An item is remembered when something is opened from it (the folder, one of its files, a protocol's PDF or Word).
# What is kept: what was typed (to find it again), its name and kind, and when. Nothing is read on the NAS to draw the list.
$recentMax = 4
function Get-RecentKey($f) { "$($f.FullName)|$($f.Name)" }   # protocols share their folder, so the name is part of the key

function Find-Recent($r, $found) {   # which of the items found now is the recent item $r: same key; else same folder (and number);
    $path = ($r.Key -split '\|')[0]  #   else same name. So a renamed Word file or a moved folder is still recognised
    $hit = @($found | Where-Object { (Get-RecentKey $_) -eq $r.Key })
    if (-not $hit.Count) {
        $hit = @($found | Where-Object { $_.FullName -eq $path })
        if ($hit.Count -gt 1) { $hit = @($hit | Where-Object { "$($_.Number)" -eq $r.Number }) }   # protocols of one subfolder
    }
    if (-not $hit.Count) { $hit = @($found | Where-Object { $_.Name -eq $r.Name }) }
    if ($hit.Count -eq 1) { $hit[0] }
}

function Read-Recents {
    $json = $null
    try { $json = Get-Content -LiteralPath $recentFile -Raw -Encoding UTF8 -EA Stop | ConvertFrom-Json } catch { }
    $list = foreach ($r in $json) {
        $t = [datetime]::MinValue
        try { $t = [datetime]::Parse("$($r.Time)", [Globalization.CultureInfo]::InvariantCulture, 'RoundtripKind') } catch { }
        if ("$($r.Query)".Trim() -and "$($r.Key)") {
            [pscustomobject]@{ Query = "$($r.Query)"; Key = "$($r.Key)"; Name = "$($r.Name)"; Kind = "$($r.Kind)"; Where = "$($r.Where)"; Number = "$($r.Number)"; Time = $t }
        }
    }
    @($list | Select-Object -First $recentMax)
}

function Add-Recent {   # called after something was opened from the item shown in the bar
    if (-not ($S.Folder -and $Box.Text.Trim())) { return }
    $f = $S.Folder
    $item = [pscustomobject]@{ Query = $Box.Text.Trim(); Key = (Get-RecentKey $f); Name = $f.Name
                               Kind = $(if ($f.Docs) { 'protocol' } elseif ($f.Code) { 'client' } else { 'folder' })
                               Where = "$($f.Enterprise)"; Number = "$($f.Number)"; Time = (Get-Date).ToString('o') }
    # the same item, even if its file was renamed since: same key, or same search leading to the same folder and number
    $others = Read-Recents | Where-Object { -not ($_.Key -eq $item.Key -or ($_.Query -eq $item.Query -and ($_.Key -split '\|')[0] -eq $f.FullName -and $_.Number -eq $item.Number)) }
    $list = @($item) + @($others | ForEach-Object { $_.Time = $_.Time.ToString('o'); $_ })
    try {
        $null = New-Item -ItemType Directory -Force $appDir
        ConvertTo-Json -InputObject @($list | Select-Object -First $recentMax) | Set-Content -LiteralPath $recentFile -Encoding UTF8 -EA Stop
    } catch { }   # not worth an error message: the list is only a convenience
}

function Get-Ago($t) {   # "il y a 5 min", "il y a 2 h", "hier", "lundi", "02/12"
    if ($t -eq [datetime]::MinValue) { return '' }
    $now = Get-Date; $d = $now - $t
    if ($d.TotalMinutes -lt 1) { return "à l'instant" }
    if ($d.TotalHours -lt 1) { return "il y a $([math]::Floor($d.TotalMinutes)) min" }
    if ($t.Date -eq $now.Date) { return "il y a $([math]::Floor($d.TotalHours)) h" }
    if ($t.Date -eq $now.Date.AddDays(-1)) { return 'hier' }
    if ($d.TotalDays -lt 7) { return $t.ToString('dddd', [Globalization.CultureInfo]'fr-FR') }
    $t.ToString('dd/MM')
}

function New-RecentCard($i, $r) {   # one card of the list: icon and colour by kind, name, then kind and time
    $sel = $i -eq $S.Sel
    $ago = Get-Ago $r.Time
    $kind = if ($r.Kind -in 'protocol', 'client') { $r.Kind } else { 'folder' }
    $sub = switch ($kind) { 'protocol' { Join-Message 'protocole' $ago } 'client' { Join-Message $r.Where $ago } default { $ago } }
    $card = New-Card $i $(if ($kind -eq 'protocol') { 'doc' } else { 'folder' }) $kind $r.Name $sub "Tapé : $($r.Query)" $sel $(if ($sel) { '↵' } else { '' })
    $card.Minis = @(Get-RecentMinis $i $r $sel)
    $card
}

# Small squares on each recent item: one per key file that exists, to open it in one click (or Ctrl+letter on the highlighted item).
# Folders: read in the background each time the bar opens (Start-RecentScan); the last result is kept, so squares show at once
# and are corrected when the reading ends. Protocols: their PDF and Word come from the background list, nothing more to read.
$recentMinis = @{}   # recent item's key -> its squares, as last found

function New-Mini($act, $letter, $tint, $tip, $count) {   # one square; Act = button number, or 'pdf' / 'word' for a protocol
    [pscustomobject]@{ Act = $act; Letter = $letter; Tint = $tint; Folder = ($tint -eq 'folder'); Tip = $tip; Count = $(if ($count -gt 1) { "$count" } else { '' }) }
}

function Start-RecentScan {   # each recent folder's files, read out of sight (not twice at once)
    $keys = @($S.Recents | ForEach-Object Key)
    foreach ($k in @($recentMinis.Keys)) { if ($keys -notcontains $k) { $recentMinis.Remove($k) } }   # items no longer in the list
    foreach ($r in @($S.Recents)) {
        if ($r.Kind -eq 'protocol' -or @($readings | Where-Object { $_.Done -eq 'Complete-RecentScan' -and $_.Tag -eq $r.Key }).Count) { continue }
        [void](Start-Reading $readFiles @{ path = [string](($r.Key -split '\|')[0]) } 'Complete-RecentScan' $r.Key)
    }
}

function Get-MinisText($list) { (@($list) | ForEach-Object { "$($_.Letter)$($_.Count)$($_.Tint)|$($_.Tip)" }) -join ';' }

function Complete-RecentScan($job, $out) {   # a recent folder has been read: which of its key files exist (same rules as the shortcut column)
    $key = $job.Tag
    $before = if ($recentMinis.ContainsKey($key)) { Get-MinisText $recentMinis[$key] } else { $null }
    if ($out.Count -eq 1 -and $out[0] -is [string]) { $recentMinis[$key] = @() }   # folder gone or unreachable: no squares
    else { $recentMinis[$key] = @(Get-FolderMinis @(Get-FolderFiles $out)) }
    $changed = $before -ne (Get-MinisText $recentMinis[$key])
    if ($changed -and $S.Visible -and $S.Mode -eq 'recent') { Render }   # redrawn only when a square appeared, went or changed
    $changed
}

function Get-ButtonLetter($i) { $b = $buttons[$i]; if ($b.Shortcut) { "$($b.Shortcut)".ToUpper() } else { "$($i + 1)" } }   # its Ctrl key

function Get-FolderMinis($all) {   # a folder's squares: the folder itself, then each file button that has a file
    for ($i = 0; $i -lt $buttons.Count; $i++) {
        $b = $buttons[$i]
        $letter = Get-ButtonLetter $i
        if ($b.Type -eq 'folder') { New-Mini $i $letter 'folder' "Ouvrir le dossier (Ctrl+$letter)" 1; continue }
        if ($b.Type -ne 'file') { continue }
        $found = @(Find-Files $all $b)
        if (-not $found.Count) { continue }   # missing files are never shown
        $what = if ($found.Count -gt 1) { "$($found.Count) fichiers" } else { $found[0].Name }
        New-Mini $i $letter (Get-FileIcon $found[0].Extension) "$($b.Label) · $what (Ctrl+$letter)" $found.Count
    }
}

function Get-RecentMinis($i, $r, $sel) {   # the squares of recent item $i, ready to draw
    $list = if ($r.Kind -eq 'protocol') {
        $p = if ($projIndex) { Find-Recent $r $projDocs }
        if ($p.Docs.Pdf)  { New-Mini 'pdf' 'P' 'pdf' "PDF · $(Split-Path $p.Docs.Pdf -Leaf) (Ctrl+P)" 1 }
        if ($p.Docs.Word) { New-Mini 'word' 'W' 'doc' "Word · $(Split-Path $p.Docs.Word -Leaf) (Ctrl+W)" 1 }
    } else { $recentMinis[$r.Key] }
    foreach ($m in @($list | Where-Object { $_ })) {   # nothing known yet (still being read): no square
        $t = if ($m.Folder) { $cardTints.folder } else { $cardTints[$m.Tint] }
        [pscustomobject]@{ I = $i; Act = $m.Act; Letter = $m.Letter; Tint = $(if ($t) { $t } else { $cardTints.file }); Folder = $m.Folder
                           Tip = $m.Tip; Count = $m.Count; Sel = [bool]$sel }
    }
}

function Invoke-RecentMini($i, $act) {   # a square: show the item again, then do what its key does there (open, or the list of files)
    $r = @($S.Recents)[$i]
    if (-not $r) { return }
    $S.RecentAct = @{ Act = $act; Query = $r.Query }
    Open-Recent $i
}

function Open-Recent($i) {   # shows the item in the bar again, as if its code had been typed
    $r = @($S.Recents)[$i]
    if (-not $r) { return }
    $S.Restore = $r
    $Box.Text = $r.Query   # starts the search (Update-FromInput), which then picks this item if several are found
    $Box.CaretIndex = $Box.Text.Length
}

# ---------------------------------------------------------------- results: the items for what was typed (at each key), showing one, ↑ ↓
# The items for what was typed ($q from Read-Search), best first; Near: they are guesses (a typing mistake was assumed).
function Find-Items($q) {
    $recent = @{}; $k = 0
    foreach ($r in @($S.Recents)) { if ($r.Key) { $recent[$r.Key] = $k++ } }   # most recent first
    # Letters, a space, a number (alp 2, ALP 002, il 6): first an exact code, as before, so alp 2 opens ALP002 alone. If no
    # name has that code, a word and a number (essai 42 finds "RD042 Essai"). A single letter is then left out, as
    # elsewhere; its number too if nothing else was typed (v 2 alone is not "every name with a 2"; essai v 2 is essai and 2).
    $tries = @()
    if ($q.Pairs.Count) { $tries += @{ Codes = @($q.Codes) + @($q.Pairs | ForEach-Object Code); Numbers = @($q.Numbers); Words = @($q.Words) } }
    $long = @($q.Pairs | Where-Object { $_.Word.Length -ge 2 })
    $numbers = @($q.Numbers) + @($long | ForEach-Object Number)
    if ($q.Lead -or $q.Codes.Count -or $numbers.Count -or $q.Words.Count) { $numbers += @($q.Pairs | Where-Object { $_.Word.Length -lt 2 } | ForEach-Object Number) }
    $tries += @{ Codes = @($q.Codes); Numbers = $numbers; Words = @($q.Words) + @($long | ForEach-Object Word) }
    foreach ($t in $tries) {
        $result = Find-Matching $q $t $recent
        if ($result.Items.Count) { break }
    }
    $result
}

# One reading of what was typed ($t: its Codes, Numbers and Words; the Lead is $q's): the items, and the typing-mistake fallback
function Find-Matching($q, $t, $recent) {
    if (-not ($q.Lead -or $t.Codes.Count -or $t.Numbers.Count -or $t.Words.Count)) { return @{ Items = @(); Near = $false } }   # nothing left to look for
    # an exact number or code: only the items that have it (found at once in the list's index); otherwise the whole list
    $pool = if ($q.Lead) { $projKeys["$($q.Loc.Name)|$($q.Lead)"] } elseif ($t.Codes.Count) { $projKeys[$t.Codes[0]] } else { $projIndex }
    if ($q.Lead -and $q.Loc.Files) { $pool = @($pool | Sort-Object Enterprise) }   # PR12 in subfolders A, B ...: in that order
    $whole = @($t.Numbers) + @(if ($q.Lead) { $t.Codes } else { $t.Codes | Select-Object -Skip 1 })   # what must be there exactly (the first code gave the pool)
    $found = @(Select-Matching $pool $whole $t.Words $recent)
    $near = $false
    if (-not $found.Count -and $t.Words.Count -and $projVocab.Count) {
        # nothing found: a word of 5 letters or more that starts no word of the list may be a typing mistake. The items
        # kept are those with a word one mistake away (stabilte -> stabilite). Shorter words (WB, IL, IF) are too alike.
        $kept = @(); $guessed = $false
        foreach ($w in $t.Words) {
            if ($w.Length -lt 5 -or [RdBar.RdSearch]::Known($w, $projVocab)) { $kept += $w; continue }
            $guessed = $true
            $starts = @(foreach ($v in [RdBar.RdSearch]::Near($w, $projVocab)) { " $v" })
            $pool = @(foreach ($p in $pool) { foreach ($v in $starts) { if ($p.Line.Contains($v)) { $p; break } } })
        }
        if ($guessed) { $found = @(Select-Matching $pool $whole $kept $recent); $near = [bool]$found.Count }
    }
    @{ Items = $found; Near = $near }
}

# Of $pool, the items whose prepared name has every token of $whole (numbers and codes, exact) and every word typed at the
# start of one of its words. Order: all words whole first (ELISA before ELISAs), then words found only as a start;
# within each, the items opened recently (most recent first), then the list's own order.
function Select-Matching($pool, [string[]]$whole, [string[]]$words, $recent) {
    $need = [string[]](@(foreach ($t in $whole) { " $t " }) + @(foreach ($w in $words) { " $w" }))
    $full = [string[]]@(foreach ($w in $words) { " $w " })
    $byRecent = $recent.Count -gt 0
    $wholeRecent = New-Object Collections.ArrayList; $wholeOther = New-Object Collections.ArrayList
    $startRecent = New-Object Collections.ArrayList; $startOther = New-Object Collections.ArrayList
    foreach ($p in $pool) {   # a plain loop: this runs at each key typed, on the whole list
        $line = $p.Line; $ok = $true
        foreach ($t in $need) { if (-not $line.Contains($t)) { $ok = $false; break } }
        if (-not $ok) { continue }
        $all = $true
        foreach ($t in $full) { if (-not $line.Contains($t)) { $all = $false; break } }
        if ($byRecent -and $recent.ContainsKey("$($p.FullName)|$($p.Name)")) {   # key as Get-RecentKey
            if ($all) { [void]$wholeRecent.Add($p) } else { [void]$startRecent.Add($p) }
        }
        elseif ($all) { [void]$wholeOther.Add($p) } else { [void]$startOther.Add($p) }
    }
    if ($byRecent) {
        $byTime = { $recent["$($_.FullName)|$($_.Name)"] }
        $wholeRecent = @($wholeRecent | Sort-Object $byTime); $startRecent = @($startRecent | Sort-Object $byTime)
    }
    @($wholeRecent) + @($wholeOther) + @($startRecent) + @($startOther)
}

function Update-FromInput {   # searches what was typed, then sets the mode
    $S.Pick = $null; $S.FolderPick = $null; $S.Folder = $null; $S.Files = @(); $S.Matches = @{}; $S.FilesLoading = $false; $S.PendingButton = $null
    $S.Near = $false; $S.Shown++
    $q = Read-Search $Box.Text
    $S.Rd = $q.Label; $S.Where = if ($q.Loc) { $q.Loc.Root } else { 'tous les emplacements' }
    $found = @(); $loading = $false
    if (-not $q) { }
    elseif (-not $scanSpec.Count) { $S.Rd = $null }   # no location set up: treat like an empty box
    elseif ($null -eq $projIndex) { $loading = $true; Start-ProjectScan }
    else {
        $result = Find-Items $q
        $found = @($result.Items); $S.Near = $result.Near
        # Only the list read in the background is searched (instant). The NAS is never asked while typing: that listed the
        # whole folder at each key, and froze the bar on a slow network. A numbered folder (RD42) not in the list: if the
        # list is over a minute old, a new one is read and the search runs again when it arrives ("Chargement…"), so a
        # folder created a moment ago is still found. Protocols and codes are not waited for, as before.
        if (-not $found.Count -and $q.Lead -and -not $q.Loc.Files) {
            if (((Get-Date) - $projStamp).TotalSeconds -ge 60) { Start-ProjectScan }
            $loading = [bool]$projJob
        }
    }
    # Several folders with one number in a numbered location (RD042 Essai, RD042 Essai copie): the number still opens one,
    # as before: the one opened most recently, else the first by name. Its other words find the others (rd42 copie).
    # Protocols are different: one number in several subfolders (A, B) is a list to choose from.
    $oneOf = $q.Lead -and -not $q.Loc.Files -and -not $S.Near
    $mode = if (-not $S.Rd) { if (-not $Box.Text.Trim() -and @($S.Recents).Count) { 'recent' } else { 'empty' } }
            elseif ($loading) { 'loading' }
            elseif (($found.Count -gt 1 -and -not $oneOf) -or ($found.Count -and $S.Near)) { 'chooseFolder' }   # a guess is never opened directly
            elseif ($found.Count) { 'one' }
            else { 'none' }
    if ($mode -eq 'chooseFolder') { $S.Pick = @($found | Select-Object -First $projListMax); $S.PickTotal = $found.Count }
    # a recent item being shown again: if its search gives a list, or several folders with its number, open the one that
    # was used (Échap goes back to the list)
    $r = $S.Restore
    if ($r -and $mode -ne 'loading') {
        $S.Restore = $null
        if (($mode -eq 'chooseFolder' -or $found.Count -gt 1) -and $Box.Text.Trim() -eq $r.Query) {
            $hit = Find-Recent $r $found   # among all results, not only the first $projListMax shown
            if ($hit) { if ($mode -eq 'chooseFolder') { $S.FolderPick = $S.Pick }; $found = @($hit); $mode = 'one' }
        }
    }
    if ($mode -eq 'one') { return Select-Folder $found[0] }
    if ($mode -ne 'loading') { $S.RecentAct = $null }   # a square was clicked but its item was not found again: do nothing
    $S.Mode = $mode
    $S.Sel = if ($mode -in 'recent', 'chooseFolder') { 0 } else { -1 }   # first recent item, or first line of a list, highlighted
    Render
}

function Select-Folder($folder) {   # shows one folder or protocol; a folder's files are read in the background
    $S.Folder = $folder; $S.Pick = $null; $S.Matches = @{}; $S.Files = @(); $S.Sel = -1; $S.PendingButton = $null; $S.Shown++
    $ra = $S.RecentAct; $S.RecentAct = $null   # set when a recent item's square was clicked; only for that item's own search
    $act = if ($ra -and $Box.Text.Trim() -eq $ra.Query) { $ra.Act }
    if ($folder.Docs) {   # a protocol: its PDF and Word, no folder view
        $S.Mode = 'protocol'; Render
        if ($act -in 'pdf', 'word') { Open-Doc $act }
        return
    }
    $S.Mode = 'folder'
    if ($act -is [int]) { $S.PendingButton = $act }   # done as soon as the folder's files are known (Complete-FolderFiles)
    $job = Start-Reading $readFiles @{ path = [string]$folder.FullName } 'Complete-FolderFiles' $S.Shown 250 -Now
    if ($job.Collected) { return }   # the usual case: read at once, drawn in one go
    $S.FilesLoading = $true   # a slow folder: draw the header and the Dossier card now, the files when they arrive
    Render
}

function Complete-FolderFiles($job, $files) {   # the files of a folder have been read: give the shortcuts theirs, list the others
    if ($job.Tag -ne $S.Shown -or $S.Mode -ne 'folder') { return }   # another folder or search since: too late
    if ($files.Count -eq 1 -and $files[0] -is [string]) { $files = @() }   # gone or cannot be opened: no files
    $S.FilesLoading = $false
    $all = @(Get-FolderFiles $files)
    for ($i = 0; $i -lt $buttons.Count; $i++) { if ($buttons[$i].Type -eq 'file') { $S.Matches[$i] = @(Find-Files $all $buttons[$i]) } }
    # files already reachable from a shortcut (Manip, Study Plan, Rapport final ...) are not listed again
    $onTiles = @($S.Matches.Values | ForEach-Object { $_ } | ForEach-Object { $_.FullName })
    $S.Files = @($all | Where-Object { $onTiles -notcontains $_.FullName })
    Render
    $b = $S.PendingButton; $S.PendingButton = $null
    if ($null -ne $b -and $S.Visible) { Invoke-Button $b }   # a shortcut key pressed while the files were being read
}

function Get-CardStops {   # the shortcut cards shown, top to bottom, as $S.Sel values (-1 = the Dossier card, -2 - i = card i)
    if ($S.Mode -eq 'protocol') { return @(-1) + @(if ($S.Folder.Docs.Pdf -and $S.Folder.Docs.Word) { -3 }) }   # PDF, then Word
    $stops = New-Object Collections.ArrayList
    for ($i = 0; $i -lt $buttons.Count; $i++) {
        $b = $buttons[$i]
        if ($b.Type -eq 'folder') { if ($stops -notcontains -1) { [void]$stops.Add(-1) } }
        elseif ($b.Type -eq 'file' -and @($S.Matches[$i]).Count) { [void]$stops.Add(-2 - $i) }
    }
    if ($stops -notcontains -1) { $stops.Insert(0, -1) }   # no Dossier card: "nothing highlighted" (Entrée = the folder) comes first
    @($stops)
}

function Move-Sel($step, [switch]$Wheel) {   # ↑ ↓; -Wheel: the mouse wheel over a list, which only moves along its lines
    if ($S.Mode -in 'folder', 'protocol' -and -not $Wheel) {   # the shortcut column top to bottom, then the other files, then round again
        $stops = @(Get-CardStops) + @(Get-Live)
        $at = [math]::Max(0, [array]::IndexOf($stops, $S.Sel))
        $S.Sel = $stops[($at + $step + $stops.Count) % $stops.Count]
        return Render
    }
    $live = @(Get-Live)
    if (-not $live.Count) { return }
    $idx = [array]::IndexOf($live, $S.Sel)
    if ($idx -lt 0) { $S.Sel = $live[$(if ($step -gt 0) { 0 } else { $live.Count - 1 })] }
    elseif ($S.Mode -eq 'folder' -and ($idx + $step -lt 0 -or $idx + $step -ge $live.Count)) { $S.Sel = -1 }   # past either end: back to the shortcuts (Entrée = folder)
    else { $S.Sel = $live[($idx + $step + $live.Count) % $live.Count] }
    Render
}

function Build-Links {
    $n = 0
    $Links.ItemsSource = @(foreach ($l in $config.QuickLinks) {
        $n++
        if (-not "$($l.Path)".Trim()) { continue }   # no address yet: hidden
        $ico = $linkIcons["$($l.Icon)".ToLower()]
        if (-not $ico) { $ico = if ($l.Path -match '^[a-z]+://') { 'globe' } else { 'folder' } }
        [pscustomobject]@{ N = $n; Name = $(if ($l.Name) { $l.Name } else { "Lien $n" }); Path = $l.Path; Tip = "$($l.Path)   (Alt+$n)"; Geo = $icons[$ico] }
    })
    $LinksTitle.Visibility = if ($Links.Items.Count) { 'Visible' } else { 'Collapsed' }
}

# ---------------------------------------------------------------- "Mes liens": each person's own links, saved on this PC only
# Up to 6; Alt+7, 8, 9, 0 open the first 4. Kind (folder/file) is stored so the bar never has to check the network to draw them.
$myMax  = 6
$myKeys = '7', '8', '9', '0'
$myList = @()

function Read-MyLinks {
    $json = $null
    try { $json = Get-Content -LiteralPath $myLinksFile -Raw -Encoding UTF8 -EA Stop | ConvertFrom-Json } catch { }
    $list = foreach ($l in $json) {
        if ("$($l.Path)".Trim()) { [pscustomobject]@{ Name = "$($l.Name)"; Path = "$($l.Path)"; Kind = "$($l.Kind)" } }
    }
    $script:myList = @($list | Select-Object -First $myMax)
}

function Save-MyLinks {
    try {
        $null = New-Item -ItemType Directory -Force $appDir
        ConvertTo-Json -InputObject @($myList) | Set-Content -LiteralPath $myLinksFile -Encoding UTF8 -EA Stop
    } catch { Set-Message "Impossible d'enregistrer vos liens - $($_.Exception.Message)" -IsError }
    Build-MyLinks
}

function Build-MyLinks {
    $MyLinks.ItemsSource = @(for ($i = 0; $i -lt $myList.Count; $i++) {
        $l = $myList[$i]
        $n = if ($i -lt $myKeys.Count) { $myKeys[$i] } else { '' }
        $ico = if ($l.Kind -eq 'folder') { 'folder' } elseif ([IO.Path]::GetExtension($l.Path) -match '^\.(xls|xlsx|xlsm|csv)$') { 'sheet' } else { 'doc' }
        $tip = "Clic droit : renommer, déplacer, supprimer`n" + $l.Path + $(if ($n) { "   (Alt+$n)" })
        [pscustomobject]@{ I = $i; N = $n; Name = $l.Name; Path = $l.Path; Tip = $tip; Geo = $icons[$ico] }
    })
    $AddLink.Visibility = if ($myList.Count -lt $myMax) { 'Visible' } else { 'Collapsed' }
}

# Runs a window that takes the focus (browse, rename) without the bar hiding itself meanwhile; returns what the block returns
function Invoke-Modal([scriptblock]$block) {
    $S.Dialog = $true
    try { & $block }
    finally {
        $S.Dialog = $false
        if ($S.Visible) { [void]$window.Activate(); [void]$Box.Focus() }
    }
}

function Add-MyLink([bool]$folder) {
    $title = if ($folder) { 'Choisir un dossier pour Mes liens' } else { 'Choisir un fichier pour Mes liens' }
    $owner = (New-Object Windows.Interop.WindowInteropHelper $window).Handle
    $path = $null
    try { $path = Invoke-Modal { [RdPicker]::Pick($owner, $folder, $title) } }
    catch { return Set-Message "Impossible d'ouvrir la fenêtre de choix - $($_.Exception.Message)" -IsError }
    if (-not $path) { return }   # cancelled
    $name = if ($folder) { Split-Path $path -Leaf } else { [IO.Path]::GetFileNameWithoutExtension($path) }
    if (-not $name) { $name = $path }   # e.g. a whole drive
    $script:myList = @($myList) + [pscustomobject]@{ Name = $name; Path = $path; Kind = $(if ($folder) { 'folder' } else { 'file' }) }
    Save-MyLinks
    Set-Message "Lien ajouté : $name. Clic droit dessus pour le renommer, le déplacer ou le supprimer."
}

# ---------------------------------------------------------------- "Nouveautés": what's new, shown once per new text
# The text is Nouveautes.txt in the shared folder's Setup subfolder (or next to RD_Bar.ps1). When it changes, each person sees it once,
# the first time their bar starts; the tray menu's "Nouveautés" shows it again at any time.
function Get-NewsText {
    foreach ($f in (Join-Path $SourceDir 'Setup\Nouveautes.txt'), (Join-Path $SourceDir 'Nouveautes.txt')) {
        try { return "$(Get-Content -LiteralPath $f -Raw -Encoding UTF8 -EA Stop)".Trim() } catch { }
    }
    ''
}

function Get-TextStamp($text) {   # a short fingerprint of the text, to tell whether it changed
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))) -replace '-' } finally { $sha.Dispose() }
}

function Show-News([switch]$IfNew) {
    $text = Get-NewsText
    if (-not $text) {
        if (-not $IfNew -and $tray) { $tray.ShowBalloonTip(4000, 'RD Browser', 'Pas de nouveautés pour le moment.', 'Info') }
        return
    }
    $stamp = Get-TextStamp $text
    if ($IfNew -and "$(Get-Content -LiteralPath $newsSeenFile -EA 0 | Select-Object -First 1)".Trim() -eq $stamp) { return }   # already seen
    $dlg = [Windows.Markup.XamlReader]::Parse(@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Nouveautés" WindowStyle="None" AllowsTransparency="True" Background="Transparent" SizeToContent="WidthAndHeight"
        ResizeMode="NoResize" Topmost="True" ShowInTaskbar="True" WindowStartupLocation="CenterScreen" FontFamily="Segoe UI">
  <Border Margin="24" CornerRadius="8" BorderThickness="1" Background="{DynamicResource Box}" BorderBrush="{DynamicResource CardLine}">
    <Border.Effect><DropShadowEffect BlurRadius="28" ShadowDepth="6" Opacity="0.35"/></Border.Effect>
    <DockPanel Width="480">
      <Border DockPanel.Dock="Top" Padding="20,16,20,12" BorderThickness="0,0,0,1" BorderBrush="{DynamicResource Line}">
        <TextBlock Text="Nouveautés" FontSize="17" FontWeight="SemiBold" Foreground="{DynamicResource Text}"/>
      </Border>
      <Border DockPanel.Dock="Bottom" Padding="20,10,20,14" BorderThickness="0,1,0,0" BorderBrush="{DynamicResource Line}">
        <Button x:Name="Ok" Content="OK" IsDefault="True" IsCancel="True" HorizontalAlignment="Right" MinWidth="96" Height="32" FontSize="13"
                Cursor="Hand" Foreground="{DynamicResource SelText}" Background="{DynamicResource Accent}" BorderThickness="0"/>
      </Border>
      <ScrollViewer MaxHeight="420" VerticalScrollBarVisibility="Auto" Padding="20,12,16,12">
        <TextBlock x:Name="Body" FontSize="13.5" LineHeight="20" TextWrapping="Wrap" Foreground="{DynamicResource Text}"/>
      </ScrollViewer>
    </DockPanel>
  </Border>
</Window>
'@)
    $dlg.Resources.MergedDictionaries.Add($window.Resources)   # same colours as the bar
    $dlg.FindName('Body').Text = $text
    $dlg.FindName('Ok').Add_Click({ $dlg.Close() })
    $dlg.Add_MouseLeftButtonDown({ try { $dlg.DragMove() } catch { } })   # can be moved by dragging
    $S.Dialog = $true
    try { [void]$dlg.ShowDialog() } finally { $S.Dialog = $false }
    Save-Pref $newsSeenFile $stamp   # seen: not shown again until the text changes
}

function Read-NewName($current) {   # small box above the bar; returns the new name, or nothing if cancelled
    $dlg = [Windows.Markup.XamlReader]::Parse(@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent" SizeToContent="WidthAndHeight" ResizeMode="NoResize"
        ShowInTaskbar="False" WindowStartupLocation="CenterOwner" FontFamily="Segoe UI">
  <Border Margin="16" Padding="16,12" CornerRadius="8" BorderThickness="1" Background="{DynamicResource Box}" BorderBrush="{DynamicResource CardLine}">
    <Border.Effect><DropShadowEffect BlurRadius="16" ShadowDepth="3" Opacity="0.25"/></Border.Effect>
    <StackPanel Width="300">
      <TextBlock Text="Renommer le lien" FontSize="13" FontWeight="SemiBold" Foreground="{DynamicResource Text}"/>
      <TextBox x:Name="NameBox" Margin="0,8,0,0" Padding="4,3" FontSize="14"/>
      <TextBlock Text="Entrée = valider · Échap = annuler" FontSize="11" Margin="0,6,0,0" Foreground="{DynamicResource Muted}"/>
    </StackPanel>
  </Border>
</Window>
'@)
    $dlg.Resources.MergedDictionaries.Add($window.Resources)   # same colours as the bar
    $dlg.Owner = $window
    $nameBox = $dlg.FindName('NameBox')
    $nameBox.Text = $current
    $dlg.Add_ContentRendered({ [void]$nameBox.Focus(); $nameBox.SelectAll() })
    $dlg.Add_PreviewKeyDown({
        param($src, $e)
        if ($e.Key -eq 'Return') { $e.Handled = $true; $dlg.DialogResult = $true }
        elseif ($e.Key -eq 'Escape') { $e.Handled = $true; $dlg.DialogResult = $false }
    })
    if ($dlg.ShowDialog() -and $nameBox.Text.Trim()) { $nameBox.Text.Trim() }
}

function Edit-MyLink($action) {   # acts on the link that was right-clicked ($S.EditIdx)
    $i = $S.EditIdx
    $list = [Collections.ArrayList]@($myList)
    if ($i -lt 0 -or $i -ge $list.Count) { return }
    switch ($action) {
        'rename' {
            $new = Invoke-Modal { Read-NewName $list[$i].Name }
            if (-not $new) { return }
            $list[$i] = [pscustomobject]@{ Name = $new; Path = $list[$i].Path; Kind = $list[$i].Kind }
        }
        'up'     { if ($i -gt 0) { $list[$i], $list[$i - 1] = $list[$i - 1], $list[$i] } }
        'down'   { if ($i -lt $list.Count - 1) { $list[$i], $list[$i + 1] = $list[$i + 1], $list[$i] } }
        'remove' { $list.RemoveAt($i) }
    }
    $script:myList = @($list)
    Save-MyLinks
}

# Menus: "Ajouter un lien" (folder or file) and right-click on one of "Mes liens"
function New-Menu($items) {   # each item: label, action
    $menu = New-Object Windows.Controls.ContextMenu
    foreach ($it in $items) {
        $mi = New-Object Windows.Controls.MenuItem
        $mi.Header = $it[0]
        $mi.Add_Click($it[1])
        [void]$menu.Items.Add($mi)
    }
    # if the person clicked away from the bar while the menu was open, hide the bar as usual
    $menu.Add_Closed({
        [void]$window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::ApplicationIdle,
            [Action]{ if ($S.Visible -and -not $window.IsActive -and -not $S.Dialog) { Hide-Bar } })
    })
    $menu
}

function Show-Menu($menu, $target) {
    $menu.PlacementTarget = $target
    $menu.Placement = 'MousePoint'
    $menu.IsOpen = $true
}

$addMenu = New-Menu @(
    , @('Ajouter un dossier…', { Add-MyLink $true })
    , @('Ajouter un fichier…', { Add-MyLink $false })
)
$editMenu = New-Menu @(
    , @('Renommer…', { Edit-MyLink 'rename' })
    , @('Monter',    { Edit-MyLink 'up' })
    , @('Descendre', { Edit-MyLink 'down' })
    , @('Supprimer', { Edit-MyLink 'remove' })
)

# ---------------------------------------------------------------- search locations (SearchPaths): folder and document names, read in the background
# Reading hundreds of folders on the NAS takes seconds, so it is done out of sight; typing then only searches this list.
$projIndex = $null; $projDocs = @(); $projKeys = @{}; $projVocab = [string[]]@(); $projIndexRoot = $null; $projFail = $false; $projJob = $null; $projStamp = [datetime]::MinValue

# Every location's folder names and protocols, read by a background reader, and prepared for the search out of sight
# (see "search"), so that typing has nothing slow left to do. What it gives back:
#   Items  every folder and protocol, each with Line (its words, numbers and codes), Lead (its own number in a numbered
#          location: rd#42), LocIndex (the location's place in the settings); in the order results are shown
#   Index  each code or number -> the items that have it: "RD|rd#42" (a numbered location's own number), "alp#2" (any code)
#   Words  every distinct word of 4 letters or more, for typing mistakes
# $search is the RdSearch helper (the same rules as the window), given to the reader rather than looked up by name.
$readFolderList = {
    param($spec, $search)
    $at = 0
    $all = @(
        foreach ($line in $spec) {
            $kind, $name, $prefix, $root = $line -split '\|', 4
            $locIndex = $at++
            $lead = if ($prefix) { $search::Plain($prefix) + '#' }   # rd#: then the folder's number
            if ($kind -eq 'files') {   # documents in the location and in each subfolder (A, B ...), grouped by number
                $groups = @{}
                $dirs = @($root) + @(try { [IO.Directory]::GetDirectories($root) } catch { Write-Error "$name inaccessible" })
                foreach ($dir in $dirs) {
                    try { $files = [IO.Directory]::GetFiles($dir) } catch { continue }
                    foreach ($f in $files) {
                        $ext = [IO.Path]::GetExtension($f).ToLowerInvariant()
                        $isPdf = $ext -eq '.pdf'; $isWord = $ext -in '.docx', '.docm', '.doc'
                        $base = [IO.Path]::GetFileNameWithoutExtension($f)
                        if (-not ($isPdf -or $isWord) -or $base.StartsWith('~$')) { continue }
                        $num = $search::Lead($base, $prefix)   # PR012 ELISA -> 12
                        $key = $dir + '|' + $(if ($null -ne $num) { "#$num" } else { $base.ToLowerInvariant() })
                        $g = $groups[$key]
                        if (-not $g) {
                            $g = [pscustomobject]@{ Name = $base; FullName = $dir; Code = $false; Loc = $name; LocIndex = $locIndex; Number = $num
                                                    Lead = $(if ($null -ne $num) { $lead + $num })
                                                    Enterprise = $(if ($dir -eq $root) { $name } else { [IO.Path]::GetFileName($dir) })
                                                    Docs = [pscustomobject]@{ Pdf = $null; Word = $null }; Line = $null; SortKey = $null }
                            $groups[$key] = $g
                        }
                        $slot = if ($isPdf) { 'Pdf' } else { 'Word' }
                        $old = $g.Docs.$slot   # several of one kind: keep the most recent
                        if (-not $old -or [IO.File]::GetLastWriteTime($f) -gt [IO.File]::GetLastWriteTime($old)) { $g.Docs.$slot = $f }
                        if ($isWord) { $g.Name = $base }   # the Word file's name is the protocol's name, when there is one
                    }
                }
                $groups.Values
                continue
            }
            try {
                foreach ($d in [IO.Directory]::GetDirectories($root)) {
                    $dName = [IO.Path]::GetFileName($d)
                    if ($kind -eq 'num') {   # numbered location: its folders, labelled with the location's name
                        $num = $search::Lead($dName, $prefix)   # RD042 Essai -> 42
                        [pscustomobject]@{ Name = $dName; FullName = $d; Enterprise = $name; Code = $false; Loc = $name; LocIndex = $locIndex
                                           Number = $num; Lead = $(if ($null -ne $num) { $lead + $num }); Line = $null; SortKey = $null }
                        continue
                    }
                    try {   # client location: client folder > project folders, labelled with the client's name
                        foreach ($p in [IO.Directory]::GetDirectories($d)) {
                            [pscustomobject]@{ Name = [IO.Path]::GetFileName($p); FullName = $p; Enterprise = $dName; Code = $true; Loc = $name; LocIndex = $locIndex
                                               Lead = $null; Line = $null; SortKey = $null }
                        }
                    } catch { }   # a client folder we may not open: skip it
                }
            } catch { Write-Error "$name inaccessible" }
        }
    )
    foreach ($x in $all) {
        # its words, numbers and codes; a client project also by its client's name (alpha finds ALPHA's projects)
        $x.Line = $search::Line($x.Name) + $(if ($x.Code) { $search::Line($x.Enterprise).Substring(1) })
        $x.SortKey = $search::SortKey($x.Name)
    }
    $items = @($all | Sort-Object LocIndex, SortKey, Enterprise, Name, FullName)   # name and path last: the same order at each reading
    $index = @{}
    foreach ($x in $items) {   # in the order shown, so each code's items are too
        $keys = @(if ($x.Lead) { "$($x.Loc)|$($x.Lead)" }) + @(foreach ($t in $x.Line.Split(' ')) { if ($t.IndexOf('#') -gt 0) { $t } })
        foreach ($k in $keys) {
            $l = $index[$k]
            if (-not $l) { $l = $index[$k] = New-Object Collections.ArrayList }
            if (-not $l.Count -or -not [object]::ReferenceEquals($l[$l.Count - 1], $x)) { [void]$l.Add($x) }   # once, even if named twice
        }
    }
    [pscustomobject]@{ Items = $items; Index = $index; Words = $search::Vocabulary([string[]]@(foreach ($x in $items) { $x.Line })) }
}

function Start-ProjectScan {   # reads the list again, out of sight (not twice at once)
    if (-not $scanSpec.Count -or $projJob) { return }
    $script:projJob = Start-Reading $readFolderList @{ spec = [string[]]$scanSpec; search = [RdBar.RdSearch] } 'Complete-ProjectScan' $scanKey -Now   # a search may be waiting
}

function Complete-ProjectScan($job, $found) {   # the list has been read
    $script:projJob = $null
    if ($job.Tag -ne $scanKey) { return Start-ProjectScan }   # the search locations changed meanwhile: read the new ones instead
    $list = @($found)[0]
    $items = @(if ($list) { $list.Items })
    $script:projFail = $job.Failed -and -not $items.Count   # location unreachable
    $script:projIndex = $items
    $script:projKeys = if ($list -and $list.Index) { $list.Index } else { @{} }
    $script:projVocab = [string[]]@(if ($list) { $list.Words })
    $script:projDocs = @(foreach ($p in $items) { if ($p.Docs) { $p } })   # protocols, kept apart for recent squares
    $script:projIndexRoot = $job.Tag
    $script:projStamp = Get-Date
    if ($S.Visible -and $S.Mode -eq 'loading') { Update-FromInput }   # someone was waiting for the list
    elseif ($S.Visible -and $S.Mode -eq 'recent') { Render }            # protocols' squares (PDF, Word) can now be drawn
}

function Update-ProjectIndex {   # on opening the bar: forget the list if the location changed, refresh it if older than a minute
    if ($scanKey -ne $projIndexRoot) { $script:projIndex = $null; $script:projDocs = @(); $script:projKeys = @{}; $script:projVocab = [string[]]@(); $script:projIndexRoot = $scanKey; $script:projStamp = [datetime]::MinValue }
    if ($scanSpec.Count -and ((Get-Date) - $projStamp).TotalSeconds -gt 60) { Start-ProjectScan }
}

$projListMax = 30   # longest list of folders; beyond that, the person is asked for another word or a number
$pickRows = 8       # lines of a list shown at once (the bar would not fit on screen otherwise)

# ---------------------------------------------------------------- actions
$configJob = $null
function Update-Config {   # on opening the bar: the shared settings again if over a minute old, read out of sight (a slow NAS never delays the bar)
    if ($configJob -or ((Get-Date) - $configStamp).TotalSeconds -lt 60) { return }
    $script:configJob = Start-Reading $readSettings @{ path = (Join-Path $SourceDir $settingsName) } 'Complete-Config'
}

function Complete-Config($job, $out) {   # the shared settings have been read in the background
    $script:configJob = $null
    Sync-Config $(if ($out.Count -eq 1 -and $out[0] -is [byte[]]) { , [byte[]]$out[0] } elseif ($out.Count) { "$($out[0])" } else { 'lecture impossible' })
}

function Get-ButtonIndex($label) {   # a button found by its name, or -1
    for ($k = 0; $k -lt $buttons.Count; $k++) { if ($label -and $buttons[$k].Label -eq $label) { return $k } }
    -1
}

function Get-ButtonsText { (@($buttons) | ForEach-Object { "$($_.Label)|$($_.Type)|$($_.Pattern)|$(@($_.Extensions) -join ' ')|$($_.Shortcut)" }) -join ';' }

function Sync-Config($read) {   # $read: as $readSettings gives it. Applied only if the file, or why it cannot be read, changed
    $key = if ($read -is [byte[]]) { [Convert]::ToBase64String($read) } else { "$read" }
    if ($key -eq $configRead) { $script:configStamp = Get-Date; return }   # the usual case: nothing changed
    $before = $hotkey; $oldButtons = @($buttons); $oldButtonsText = Get-ButtonsText; $oldScanKey = $scanKey
    Use-Config $read
    $buttonsChanged = (Get-ButtonsText) -ne $oldButtonsText
    if ($buttonsChanged) { $recentMinis.Clear() }   # squares name buttons by number: they are found again
    Update-ProjectIndex    # a changed search location: its list is read again
    Build-Links
    if ($hotkey -ne $before -and -not $S.Capture) {   # a new default shortcut in the settings: listened to now, not at the next start
        $h = Register-Hotkey $hotkey
        if ($h) { if ($hk) { $hk.Dispose() }; $script:hk = $h; Update-HotkeyLabels }
        else { $script:hotkey = $before }   # taken by another program: the current one keeps working
    }
    if (-not $S.Visible) { return }
    if ($buttonsChanged) { Start-RecentScan }
    # what is on screen, with the new settings, without losing the person's place (highlighted line, open list, key pressed)
    if ($scanKey -ne $oldScanKey -and $S.Mode -in 'none', 'chooseFolder', 'loading', 'empty') { Update-FromInput }   # former locations: search again
    elseif ($buttonsChanged -and $S.Mode -in 'folder', 'chooseFile' -and $S.Folder) {   # the shortcut column follows the new buttons
        # carried over by the button's name (its number may have changed): a key pressed while the files are read, an open list of files
        $pressed = if ($null -ne $S.PendingButton) { $oldButtons[$S.PendingButton].Label }
        $listed  = if ($S.Mode -eq 'chooseFile') { $S.PickLabel }
        Select-Folder $S.Folder   # the same folder (Échap still goes back to its list)
        $i = Get-ButtonIndex $pressed
        if ($i -ge 0) { if ($S.FilesLoading) { $S.PendingButton = $i } elseif ($S.Mode -eq 'folder') { Invoke-Button $i } }   # still done
        $i = Get-ButtonIndex $listed
        if ($i -ge 0 -and -not $S.FilesLoading -and @($S.Matches[$i]).Count -gt 1) { Invoke-Button $i }   # the list again; never a file not chosen
    }
    else { Render }   # same view; messages, links and shortcut column follow the new settings
    if ($S.Capture) { Start-Capture }   # recording a new shortcut: its prompt stays
}

function Hide-Bar {
    $S.HoverSaved = $null; $S.RecentAct = $null
    if ($S.Capture) { Complete-Capture '' }
    Show-Picker $false
    if ($S.Visible) { $S.Visible = $false; $window.Hide() }
}

function Show-Bar {
    if (-not $S.Visible) {
        Update-Config
        Update-ProjectIndex
        Build-Links
        Read-MyLinks
        Build-MyLinks
        $S.Recents = @(Read-Recents)
        Start-RecentScan
        if ($Box.Text) { $Box.Text = '' } else { Update-FromInput }
        $area = [Windows.SystemParameters]::WorkArea
        $window.Left = $area.Left + ($area.Width - $window.Width) / 2
        $window.Top  = $area.Top + $area.Height * 0.2
        $S.Visible = $true
        $window.Show()
    }
    [void]$window.Activate()
    [void]$Box.Focus()
}

function Open-Target($path, [switch]$Remember) {   # -Remember: also add the item shown in the bar to "Récemment ouverts"
    $path = [Environment]::ExpandEnvironmentVariables($path)
    try { Start-Process -FilePath $path -EA Stop; if ($Remember) { Add-Recent }; Hide-Bar }
    catch { Set-Message "Impossible d'ouvrir $path - $($_.Exception.Message)" -IsError }
}

function Open-AppFiles {   # cog button and tray menu: Explorer on the RD Browser folder, settings file selected
    $cfg = Join-Path $SourceDir $settingsName
    $explorer = Join-Path $env:SystemRoot 'explorer.exe'
    try {   # the last settings reading says whether the file is there: the NAS is not asked while the window waits
        if ($configFromNas) { Start-Process -FilePath $explorer -ArgumentList "/select,`"$cfg`"" -EA Stop }
        else { Start-Process -FilePath $explorer -ArgumentList "`"$SourceDir`"" -EA Stop }   # settings file not read: the folder itself
        Hide-Bar
    } catch { Set-Message "Impossible d'ouvrir $SourceDir - $($_.Exception.Message)" -IsError }
}

function Invoke-Row($i) {   # Entrée or a click on a highlighted line, whatever the mode
    switch ($S.Mode) {
        'recent'       { Open-Recent $i }
        'chooseFolder' { $S.FolderPick = $S.Pick; Select-Folder $S.FolderPick[$i] }   # the list is kept for Échap
        'chooseFile'   { Open-Target $S.Pick[$i].FullName -Remember }
        'folder'       { if (@(Get-Live) -contains $i) { Open-Target $S.Files[$i].FullName -Remember } }
    }
}

function Open-Doc($which) {   # a protocol's PDF or Word; 'default' = the PDF, else the Word
    $d = $S.Folder.Docs
    $path = switch ($which) { 'pdf' { $d.Pdf } 'word' { $d.Word } default { if ($d.Pdf) { $d.Pdf } else { $d.Word } } }
    if ($path) { Open-Target $path -Remember } else { Show-Nothing }
}

function Show-Nothing {   # a key with nothing to open (no such file here): the search box blinks once; missing files are never named
    $blink = [Windows.Media.Animation.DoubleAnimation]::new(1.0, 0.35, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(110)))
    $blink.AutoReverse = $true
    $SearchArea.BeginAnimation([Windows.UIElement]::OpacityProperty, $blink)
}

function Invoke-Enter {   # Entrée: the highlighted line or card; none: the folder itself (a protocol: its PDF, else its Word)
    if ($S.Sel -ge 0) { Invoke-Row $S.Sel }   # a highlighted line (recent item, list line, file)
    elseif ($S.Sel -le -2 -and $S.Mode -in 'folder', 'protocol') { Invoke-Button (-2 - $S.Sel) }   # a shortcut card reached with ↓
    elseif ($S.Mode -eq 'protocol') { Open-Doc 'default' }
    elseif ($S.Mode -eq 'folder') { Open-Target $S.Folder.FullName -Remember }
}

function Invoke-Escape {   # Échap: one step back; from a search, the main window (recent items); from there, the bar hides
    if ($S.Mode -eq 'chooseFile') {   # list of matching files -> the folder, its card highlighted
        $i = Get-ButtonIndex $S.PickLabel
        $S.Pick = $null; $S.Mode = 'folder'; $S.Sel = $(if ($i -ge 0) { -2 - $i } else { -1 }); Render
    }
    elseif ($S.Mode -in 'folder', 'protocol' -and $S.FolderPick) {                                # the folder -> the list it was chosen from
        $S.Pick = $S.FolderPick; $S.FolderPick = $null; $S.Folder = $null; $S.Mode = 'chooseFolder'; $S.Sel = 0; Render
    }
    elseif ($Box.Text) { $Box.Text = '' }   # a search (found or not) -> the main window: an empty box shows the recent items
    else { Hide-Bar }
}

function Invoke-Button($i) {   # a shortcut card: open the folder, the one matching file, or the list of matching files
    if ($S.Mode -eq 'protocol') { return Open-Doc $(if ($i -eq 0) { 'pdf' } else { 'word' }) }
    if ($S.Mode -notin 'folder', 'chooseFile') { return }
    $m = @($S.Matches[$i])
    if ($buttons[$i].Type -eq 'folder') { Open-Target $S.Folder.FullName -Remember }
    elseif ($S.FilesLoading) { $S.PendingButton = $i }   # done as soon as the files have been read
    elseif ($m.Count -eq 1) { Open-Target $m[0].FullName -Remember }
    elseif ($m.Count -gt 1) { $S.Pick = $m; $S.PickLabel = $buttons[$i].Label; $S.Mode = 'chooseFile'; $S.Sel = 0; Render }
    else { Show-Nothing }
}

# ---------------------------------------------------------------- changing the shortcut (keyboard button)
function Update-HotkeyLabels {
    $KeyBtn.ToolTip = "Changer le raccourci (actuel : $hotkey)"
    if ($tray) { $tray.Text = "RD Browser ($hotkey)"; $miOpen.Text = "Ouvrir RD Browser`t$hotkey" }
}

function Start-Capture {
    $S.Capture = $true
    if ($hk) { $hk.Dispose(); $script:hk = $null }   # free it so the same keys can be pressed again
    $KeyBtn.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'Sel')
    Set-Message "Appuyez sur le nouveau raccourci (actuel : $hotkey).`nÉchap = annuler · Retour arrière = par défaut ($defaultHotkey)"
}

function Complete-Capture($candidate, [switch]$Reset) {
    $S.Capture = $false
    $KeyBtn.ClearValue([Windows.Controls.Border]::BackgroundProperty)
    if ($candidate) {
        if ($h = Register-Hotkey $candidate) {
            $script:hk = $h
            $script:hotkey = $candidate
            if ($Reset) { Remove-Item -LiteralPath $hotkeyFile -EA 0 } else { Save-Pref $hotkeyFile $candidate }
            Update-HotkeyLabels
            return Set-Message "Raccourci enregistré : $candidate"
        }
        Set-Message "Le raccourci $candidate est déjà utilisé par un autre programme. Cliquez à nouveau sur le clavier pour en choisir un autre." -IsError
    }
    $script:hk = Register-Hotkey $hotkey   # put the current shortcut back
}

# ---------------------------------------------------------------- events
$Box.Add_TextChanged({ Update-FromInput })
$Rows.Add_MouseLeftButtonUp({ param($src, $e) $d = $e.OriginalSource.DataContext; if ($d.On) { Invoke-Row $d.I } })
$RecentList.Add_MouseLeftButtonUp({ param($src, $e)   # a square opens its file; elsewhere on the card, the item comes back in the bar
    $d = $e.OriginalSource.DataContext
    if ($null -ne $d.Act) { Invoke-RecentMini $d.I $d.Act } elseif ($null -ne $d.I) { Open-Recent $d.I }
})
$Tiles.Add_MouseLeftButtonUp({ param($src, $e) $d = $e.OriginalSource.DataContext; if ($d.On) { Invoke-Button $d.I } })
$Rows.Add_PreviewMouseWheel({ param($src, $e) if ($S.Mode -in 'folder', 'chooseFolder', 'chooseFile') { $e.Handled = $true; Move-Sel $(if ($e.Delta -gt 0) { -1 } else { 1 }) -Wheel } })   # scroll long lists
$Links.Add_MouseLeftButtonUp({ param($src, $e) $d = $e.OriginalSource.DataContext; if ($d.Path) { Open-Target $d.Path } })
$MyLinks.Add_MouseLeftButtonUp({ param($src, $e) $d = $e.OriginalSource.DataContext; if ($d.Path) { Open-Target $d.Path } })
$MyLinks.Add_MouseRightButtonUp({
    param($src, $e)
    $d = $e.OriginalSource.DataContext
    if ($null -eq $d.I) { return }
    $e.Handled = $true
    $S.EditIdx = $d.I
    $editMenu.Items[1].IsEnabled = $d.I -gt 0                       # Monter
    $editMenu.Items[2].IsEnabled = $d.I -lt $myList.Count - 1      # Descendre
    Show-Menu $editMenu $MyLinks
})
$AddLink.Add_MouseLeftButtonUp({ Show-Menu $addMenu $AddLink })
# While the mouse is over "Mes liens", the footer says what right-click does; leaving puts the previous message back
$myHoverHint = 'Mes liens : clic droit sur un lien pour le renommer, le déplacer ou le supprimer · Alt+7 à Alt+0 ouvrent les 4 premiers'
$MyLinks.Add_MouseEnter({
    if ($S.MsgText -ne $myHoverHint) { $S.HoverSaved = @{ Text = $S.MsgText; Err = $S.MsgErr } }
    Set-Message $myHoverHint
})
$MyLinks.Add_MouseLeave({
    $saved = $S.HoverSaved; $S.HoverSaved = $null
    if ($saved -and $S.MsgText -eq $myHoverHint) { Set-Message $saved.Text -IsError:$saved.Err }   # only if nothing replaced the hint meanwhile
})
$Cog.Add_MouseLeftButtonUp({ Open-AppFiles })
$KeyBtn.Add_MouseLeftButtonUp({ if ($S.Capture) { Complete-Capture ''; Render } else { Start-Capture } })
$ThemeBtn.Add_MouseLeftButtonUp({ $script:themeName = if ($themeName -eq 'dark') { 'light' } else { 'dark' }; Set-Look; Save-Pref $themeFile $themeName })
$PaletteBtn.Add_MouseLeftButtonUp({ Show-Picker ($Picker.Visibility -ne 'Visible') })
$Swatches.Add_MouseLeftButtonUp({
    param($src, $e)
    $d = $e.OriginalSource.DataContext
    if ($null -eq $d.I) { return }
    $script:schemeIdx = $d.I
    Set-Look
    Save-Pref $schemeFile $Schemes[$d.I].Id
})
$window.Add_Deactivated({   # clicking elsewhere hides the bar, like the Start menu (not while one of its own windows or menus is open)
    if (-not ($S.Dialog -or $addMenu.IsOpen -or $editMenu.IsOpen)) { Hide-Bar }
})
$window.Add_Closing({ param($src, $e) if (-not $S.Quitting) { $e.Cancel = $true; Hide-Bar } })   # Alt+F4 hides

$window.Add_PreviewKeyDown({
    param($src, $e)
    $key  = "$(if ($e.Key -eq 'System') { $e.SystemKey } else { $e.Key })"
    $mods = [Windows.Input.Keyboard]::Modifiers
    $e.Handled = $true

    if ($S.Capture) {   # recording a new shortcut: every key comes here
        if ($key -eq 'Escape') { Complete-Capture ''; return Render }
        if ($key -eq 'Back')   { return Complete-Capture $defaultHotkey -Reset }
        if ($key -match '(Ctrl|Alt|Shift|Win)$|^None$') { return }
        $parts = @(foreach ($m in 'Control', 'Alt', 'Shift', 'Windows') { if ($mods -band [Windows.Input.ModifierKeys]$m) { $m -replace 'Control', 'Ctrl' -replace 'Windows', 'Win' } })
        if (-not ($parts -match 'Ctrl|Alt|Win')) { return Set-Message 'Ajoutez Ctrl, Alt ou Win à la touche (ex. Ctrl+Alt+K). Échap = annuler.' -IsError }
        return Complete-Capture (($parts + ($key -replace '^D(\d)$', '$1')) -join '+')
    }

    if ($key -eq 'Escape' -and $Picker.Visibility -eq 'Visible') { return Show-Picker $false }
    switch ($key) {
        'Escape' { return Invoke-Escape }
        'Down'   { return Move-Sel 1 }
        'Up'     { return Move-Sel -1 }
        'Return' { return Invoke-Enter }
    }
    $digit = if ($key -match '^(D|NumPad)(\d)$') { [int]$Matches[2] }
    if ($null -ne $digit -and $mods -eq 'Alt') {   # Alt+1..6 = shared links, Alt+7 8 9 0 = the first 4 of "Mes liens"
        $ql = @($config.QuickLinks)
        $mine = [array]::IndexOf($myKeys, "$digit")
        if ($mine -ge 0) { if ($mine -lt $myList.Count) { Open-Target $myList[$mine].Path } }
        elseif ($digit -le $ql.Count -and "$($ql[$digit - 1].Path)".Trim()) { Open-Target $ql[$digit - 1].Path }
        return
    }
    if ($mods -eq 'Control' -and $S.Mode -eq 'protocol') {   # a protocol: Ctrl+P = PDF, Ctrl+W = Word
        if ($key -eq 'P') { return Open-Doc 'pdf' }
        if ($key -eq 'W') { return Open-Doc 'word' }
    }
    $letter = $key -replace '^(D|NumPad)(\d)$', '$2'   # the key as a button letter (Get-ButtonLetter): M, or 1 for Ctrl+1
    if ($mods -eq 'Control' -and $S.Mode -eq 'recent' -and $S.Sel -ge 0) {   # highlighted recent item: Ctrl+letter = its square
        $r = @($S.Recents)[$S.Sel]
        if ($digit -ge 1 -and $digit -le $buttons.Count -and $r.Kind -ne 'protocol') { $letter = Get-ButtonLetter ($digit - 1) }   # its number works too, as in a folder
        $m = @(Get-RecentMinis $S.Sel $r $true) | Where-Object { $_.Letter -eq $letter } | Select-Object -First 1
        if ($m) { return Invoke-RecentMini $S.Sel $m.Act }
        # its files not known yet (being read, or the list not ready): show the item and let the key act once they are
        if ($r.Kind -eq 'protocol' -and -not $projIndex -and $letter -in 'P', 'W') { return Invoke-RecentMini $S.Sel $(if ($letter -eq 'P') { 'pdf' } else { 'word' }) }
        if ($r.Kind -ne 'protocol' -and -not $recentMinis.ContainsKey($r.Key)) {
            for ($i = 0; $i -lt $buttons.Count; $i++) {
                if ($buttons[$i].Type -in 'folder', 'file' -and (Get-ButtonLetter $i) -eq $letter) { return Invoke-RecentMini $S.Sel $i }
            }
        }
        $known = if ($r.Kind -eq 'protocol') { 'P', 'W' }
                 else { for ($i = 0; $i -lt $buttons.Count; $i++) { if ($buttons[$i].Type -in 'folder', 'file') { Get-ButtonLetter $i } } }
        if (@($known) -contains $letter) { return Show-Nothing }   # a shortcut with nothing to open here: blink, as elsewhere
        # any other key goes on as usual (Ctrl+V still pastes)
    }
    if ($mods -eq 'Control' -and $S.Mode -eq 'folder') {
        for ($i = 0; $i -lt $buttons.Count; $i++) {
            if ($letter -eq (Get-ButtonLetter $i) -or $digit -eq $i + 1) { return Invoke-Button $i }   # its letter; its number works too
        }
    }
    $e.Handled = $false
})

$saved = Get-Content -LiteralPath $themeFile -EA 0 | Select-Object -First 1
$themeName = if ($saved -in 'dark', 'light') { $saved }
             elseif ((Get-ItemPropertyValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' AppsUseLightTheme -EA 0) -eq 0) { 'dark' }
             else { 'light' }
$savedScheme = "$(Get-Content -LiteralPath $schemeFile -EA 0 | Select-Object -First 1)".Trim()
$schemeIdx = [array]::IndexOf(@($Schemes.Id), $savedScheme)
if ($schemeIdx -lt 0) { $schemeIdx = [array]::IndexOf(@($Schemes.Id), 'petrole') }   # default scheme
Set-Look

# ---------------------------------------------------------------- tray icon and menu
[Windows.Forms.Application]::EnableVisualStyles()
# icon: the kidney with calyces, white on the Pétrole blue (same drawing as the shortcuts' icon file).
# If it cannot be drawn on this PC, the former "RD" letters are used, so the bar always has a visible icon.
try {
    $iconStream = [IO.MemoryStream]::new((New-AppIconPng 32))
    $bmp = New-Object Drawing.Bitmap $iconStream
} catch {
    $bmp = New-Object Drawing.Bitmap 32, 32
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.TextRenderingHint = 'AntiAliasGridFit'
    $square = New-Object Drawing.Drawing2D.GraphicsPath
    $square.AddArc(1, 1, 14, 14, 180, 90); $square.AddArc(17, 1, 14, 14, 270, 90)
    $square.AddArc(17, 17, 14, 14, 0, 90); $square.AddArc(1, 17, 14, 14, 90, 90)
    $square.CloseFigure()
    $g.FillPath((New-Object Drawing.SolidBrush ([Drawing.ColorTranslator]::FromHtml('#086F8E'))), $square)
    $fmt = New-Object Drawing.StringFormat
    $fmt.Alignment = $fmt.LineAlignment = 'Center'
    $font = New-Object Drawing.Font('Segoe UI', 14, 'Bold', 'Pixel')
    $g.DrawString('R', $font, [Drawing.Brushes]::White, (New-Object Drawing.RectangleF(1, 1.5, 20, 20)), $fmt)
    $g.DrawString('D', $font, [Drawing.Brushes]::White, (New-Object Drawing.RectangleF(10.5, 11, 20, 20)), $fmt)
    $g.Dispose()
}

$menu = New-Object Windows.Forms.ContextMenuStrip
function Add-MenuItem($text, $action) { $item = $menu.Items.Add($text); $item.Add_Click($action); $item }
$miOpen = Add-MenuItem 'Ouvrir RD Browser' { Show-Bar }
$miOpen.Font = New-Object Drawing.Font($miOpen.Font, 'Bold')
$null = Add-MenuItem "Ouvrir l'emplacement des dossiers RD" {
    Update-Config   # settings over a minute old: read again out of sight, for next time
    # Explorer opens the folder and waits for the NAS itself, so the bar never waits; if it cannot be reached, Windows says so
    Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList "`"$root`""
}
$null = Add-MenuItem 'Ouvrir les fichiers de RD Browser (réglages)' { Open-AppFiles }
$null = Add-MenuItem 'Nouveautés' { Show-News }
$null = $menu.Items.Add((New-Object Windows.Forms.ToolStripSeparator))
function Stop-Bar([switch]$Restart) {   # Quitter, or Redémarrer: close this bar, then start a fresh one (which also picks up a new version)
    $S.Quitting = $true
    if ($hk) { $hk.Dispose() }   # frees the keyboard shortcut for the new bar
    $tray.Dispose()
    $window.Close()
    if ($Restart) {
        try { $mutex.ReleaseMutex(); $mutex.Dispose() } catch { }   # let the new bar start (only one runs at a time)
        Start-Process $psExe (Get-RunArgs $selfPath) -WindowStyle Hidden
    }
    [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown()
}
$null = Add-MenuItem 'Redémarrer (et appliquer une mise à jour)' { Stop-Bar -Restart }
$null = Add-MenuItem "Quitter (jusqu'à la prochaine connexion)" { Stop-Bar }

$tray = New-Object Windows.Forms.NotifyIcon
$tray.Icon = [Drawing.Icon]::FromHandle($bmp.GetHicon())
$tray.ContextMenuStrip = $menu
$tray.Add_MouseClick({ param($src, $e) if ($e.Button -eq 'Left') { Show-Bar } })
$tray.Visible = $true

$hk = Register-Hotkey $hotkey
Update-HotkeyLabels
if (-not $hk) {
    $tray.ShowBalloonTip(6000, 'RD Browser', "Le raccourci $hotkey n'a pas pu être activé (un autre programme l'utilise peut-être). Cliquez plutôt sur l'icône RD près de l'horloge, ou changez-le avec le bouton clavier de la barre.", 'Warning')
} elseif ($updateRefused) {
    $tray.ShowBalloonTip(10000, 'RD Browser : mise à jour non appliquée', $updateRefused, 'Warning')
} elseif ($Welcome) {
    $tray.ShowBalloonTip(5000, 'RD Browser est prêt', "Appuyez sur $hotkey n'importe où pour l'ouvrir. Il reste ici, près de l'horloge.", 'Info')
}

Save-Pref $okFile $selfHash   # this version started fully on this PC (an update waits for this before letting go; see self-update)
Update-ProjectIndex   # start reading the project folders now, so the list is ready at first use
[void]$window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::ApplicationIdle, [Action]{ try { Show-News -IfNew } catch { } })
[System.Windows.Threading.Dispatcher]::Run()
