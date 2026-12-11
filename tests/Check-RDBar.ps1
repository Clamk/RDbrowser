# Checks RD_Bar.ps1 before a release, without the NAS and without changing anything on this PC.
# Run it from anywhere:   powershell -NoProfile -ExecutionPolicy Bypass -File tests\Check-RDBar.ps1
# (or pwsh). It builds sample folders in a temporary folder, deletes them at the end, and prints one line per check.
# What it cannot check: the window itself (layout, colours, clicks). That still needs a try on one Windows PC.
param([string]$Script = (Join-Path $PSScriptRoot '..\RD_Bar.ps1'), [int]$Names = 3000)

$results = New-Object Collections.ArrayList
function Add-Result($check, $ok, $detail) {   # $ok: $true, $false, or 'skip'
    [void]$results.Add([pscustomobject]@{ Check = $check; Result = $(if ("$ok" -eq 'skip') { 'SKIP' } elseif ($ok) { 'PASS' } else { 'FAIL' }); Detail = $detail })
}
function Show-Results { $results | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Host }
function Get-Ms([scriptblock]$block) { $t = [Diagnostics.Stopwatch]::StartNew(); $null = & $block; [math]::Round($t.Elapsed.TotalMilliseconds, 1) }

$Script = (Resolve-Path $Script).Path
$repo = Split-Path $Script

# ---------------------------------------------------------------- 1. typing mistakes and window layouts
$errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($Script, [ref]$null, [ref]$errors)
Add-Result 'Syntax (no typing mistakes)' (-not $errors) $(if ($errors) { "line $($errors[0].Extent.StartLineNumber): $($errors[0].Message)" } else { 'RD_Bar.ps1 reads cleanly' })
if ($errors) { Show-Results; exit 1 }

$source = [IO.File]::ReadAllText($Script)
$xamls = [regex]::Matches($source, "(?s)XamlReader\]::Parse\(@'\r?\n(.*?)\r?\n'@")
$bad = @(foreach ($x in $xamls) { try { [void][xml]$x.Groups[1].Value } catch { $_.Exception.Message } })
Add-Result 'Window layouts are well-formed' ($xamls.Count -ge 3 -and -not $bad.Count) "$($xamls.Count) layouts$(if ($bad) { ': ' + $bad[0] })"

# ---------------------------------------------------------------- load the parts that do not need a window
$functions = 'Get-SettingsText', 'ConvertFrom-Settings', 'Read-Config', 'Use-Config', 'Read-Search', 'Find-Items', 'Find-Matching', 'Select-Matching', 'Find-Files',
             'Get-FileType', 'Get-FileIcon', 'Get-FolderFiles', 'Start-Reading', 'Complete-Reading', 'Receive-Readings', 'Start-ProjectScan',
             'Complete-ProjectScan', 'New-Mini', 'Get-MinisText', 'Complete-RecentScan',
             'Get-ButtonLetter', 'Get-FolderMinis', 'Get-RecentMinis', 'Find-Recent', 'Get-RecentKey', 'Update-Config', 'Complete-Config', 'Update-ProjectIndex', 'Sync-Config', 'New-Readers', 'Update-ShortcutIcons', 'Get-ButtonsText',
             'Get-ButtonIndex', 'Open-AppFiles', 'Invoke-Escape', 'Wait-Shared',
             'Invoke-Enter', 'Move-Sel', 'Get-CardStops', 'Get-Live', 'Get-Count'
$variables = 'settingsName', 'readSettings', 'readFiles', 'readFolderList', 'fileTypes', 'typeOf', 'cardTints', 'recentMinis', 'searchCode', 'projListMax'
$missing = New-Object Collections.ArrayList; [void]$missing.AddRange($functions); [void]$missing.AddRange(@($variables | ForEach-Object { "`$$_" }))
foreach ($st in $ast.EndBlock.Statements) {
    $name = if ($st -is [Management.Automation.Language.FunctionDefinitionAst]) { $st.Name }
            elseif ($st.Extent.Text -match '^\$(\w+)\s*=') { "`$$($Matches[1])" }
    if ($missing -contains $name) { . ([scriptblock]::Create($st.Extent.Text)); $missing.Remove($name) }
}
Add-Result 'All checked parts found in RD_Bar.ps1' (-not $missing.Count) $(if ($missing.Count) { 'missing: ' + ($missing -join ', ') } else { "$($functions.Count) functions, $($variables.Count) values" })
if ($missing.Count) { Show-Results; exit 1 }
try { Add-Type -TypeDefinition $searchCode; $compiled = $true } catch { $compiled = $_.Exception.Message }
Add-Result 'Search rules (C#) compile' ($compiled -eq $true) $(if ($compiled -eq $true) { 'RdSearch ready' } else { $compiled })
if ($compiled -ne $true) { Show-Results; exit 1 }
# Windows PowerShell 5.1 compiles C# 5 only, with the basic libraries (no System.Core: no HashSet, no Linq), and Add-Type
# counts a compiler warning as an error. Compiled here as the bar does at start: the file picker and the search rules together.
$pickerCall = $ast.Find({ param($a) $a -is [Management.Automation.Language.CommandAst] -and $a.GetCommandName() -eq 'Add-Type' -and $a.Extent.Text -match 'class RdPicker' }, $true)
$definition = & ([scriptblock]::Create(@($pickerCall.CommandElements)[-1].Extent.Text))   # the picker's code + $searchCode
$asWindows = try {
    Add-Type -TypeDefinition ($definition -replace 'namespace RdBar\b', 'namespace RdBarCheck5' -replace 'class RdPicker\b', 'class RdPickerCheck5') -CompilerOptions '-langversion:5', '-warnaserror' -ErrorAction Stop
    $true
} catch { $_.Exception.Message }
$core = [regex]::Matches(($searchCode -replace '//.*'), '\b(HashSet|Linq|Enumerable|SortedSet)\b') | ForEach-Object Value
Add-Result 'Picker and search rules compile on Windows PowerShell 5.1 too' ($asWindows -eq $true -and $definition -match 'class RdSearch' -and -not $core) `
    "C# 5, no warning: $asWindows$(if ($core) { '; needs System.Core: ' + ($core -join ', ') })"
# a part that does not compile must stop the start: after an update, the previous version is then put back
$compiles = @([regex]::Matches($source, '(?m)^\s*Add-Type\b[^\r\n]*-TypeDefinition[^\r\n]*') | ForEach-Object Value)
$going = @($compiles | Where-Object { $_ -notmatch '-ErrorAction Stop' })
Add-Result 'C# that does not compile stops the start' ($compiles.Count -ge 2 -and -not $going.Count) "$($compiles.Count) compiled parts$(if ($going) { '; would go on: ' + $going[0].Trim() })"
# the real search update, under another name (Update-FromInput itself is replaced by a stand-in below)
$real = $ast.Find({ param($a) $a -is [Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Update-FromInput' }, $false)
. ([scriptblock]::Create('function Test-Search ' + $real.Body.Extent.Text))

# what the bar has around these parts, replaced by quiet stand-ins
function Render { $script:rendered = $true }
function Update-FromInput { $script:searchedAgain = $true }
function Select-Folder($folder) {   # as when its files take a while; or, with $filesAtOnce, read at once
    $script:shownAgain = $folder.Name; $S.PendingButton = $null; $S.Mode = 'folder'; $S.Pick = $null
    $S.FilesLoading = -not $filesAtOnce; $S.Matches = $(if ($filesAtOnce) { $filesAtOnce } else { @{} })
}
function Invoke-Button($i) { $script:invoked = $i }
function Invoke-Row($i) { $script:row = $i }
function Open-Target($path) { $script:opened = $path }
function Open-Doc($which) { $script:doc = $which }
function Hide-Bar { $script:hidden = $true }
function Start-Capture { $script:promptAgain = $true }
function Save-AppIco { $script:iconDrawn = $true }
function Build-Links { }
function Start-RecentScan { }
function Update-HotkeyLabels { }
function Register-Hotkey($text) { $script:registered = $text; [pscustomobject]@{ Keys = $text } | Add-Member ScriptMethod Dispose { } -PassThru }
$S = @{ Visible = $false; Mode = 'empty'; Capture = $false }; $filesAtOnce = $null
$readers = New-Readers 4; $nowReaders = New-Readers 4
$readings = New-Object Collections.ArrayList
$readingTimer = [pscustomobject]@{}
$readingTimer | Add-Member ScriptMethod Start { }; $readingTimer | Add-Member ScriptMethod Stop { }
function Wait-Readings { while ($readings.Count) { Start-Sleep -Milliseconds 20; Receive-Readings } }

# ---------------------------------------------------------------- sample folders (deleted at the end)
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("rdbar-check-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
function Get-TmpPath($path) { [IO.Path]::Combine([string[]](@($tmp) + ($path -split '/'))) }   # "nas/RD007" -> this PC's own separators
function New-Dir($path) { $null = New-Item -ItemType Directory -Force (Get-TmpPath $path) }
function New-File($path) { $null = New-Item -ItemType File -Force (Get-TmpPath $path) }
try {
    New-Dir 'nas/RD_Browser'; New-Dir 'pc'
    # names in the habits of a lab: accents, a word inside another (Analyse / lyse), dates and versions, short abbreviations,
    # a number used twice (an old copy kept next to the folder)
    foreach ($d in 'RD007', 'RD042 Essai stabilité', 'RD123 ELISA IL-6', 'RD200 Lille', 'RD200 Lille - ancien', 'RD300 Analyse PCR', 'RD301 Culture 2024-03 v2', 'RD302 WB anti-GFP') { New-Dir "nas/$d" }
    New-File 'nas/RD042 Essai stabilité/RD042 Manip v2.xlsx'
    New-File 'nas/RD042 Essai stabilité/RD042 Manip v1.xlsx'
    New-File 'nas/RD042 Essai stabilité/Study plan RD042.docx'
    New-File 'nas/RD042 Essai stabilité/~$RD042 Manip v2.xlsx'
    New-File 'nas/RD042 Essai stabilité/notes.txt'
    New-File 'nas/RD007/RD007_manip.xlsm'
    foreach ($d in 'ALPHA\ALP002 Essai', 'ALPHA\ALP010 Suite 2', 'ALPHA\ALB003 Autre', 'BETA\BET001 Premier', 'BETA\BET-004 Dosage protéines') { New-Dir "clients/$($d -replace '\\', '/')" }
    New-File 'protocoles/A/PR012 ELISA.pdf'; New-File 'protocoles/A/PR012 ELISA.docx'; New-File 'protocoles/B/PR012 Western.pdf'; New-File 'protocoles/PR003 Lyse stabilité.docx'
    New-File 'protocoles/PR004_Extraction-ARN.docx'
    $ini = (Get-Content -LiteralPath (Join-Path $repo 'RD_Browser.ini') -Raw -Encoding UTF8) `
        -replace '(?m)^Protocoles\s*=\s*\|', 'Protocoles = ../../protocoles |' -replace '(?m)^Clients\s*=\s*$', 'Clients    = ../../clients'   # / works on every system
    [IO.File]::WriteAllText((Get-TmpPath 'nas/RD_Browser/RD_Browser.ini'), $ini, (New-Object Text.UTF8Encoding($true)))

    $SourceDir = Get-TmpPath 'nas/RD_Browser'; $appDir = Get-TmpPath 'pc'; $hotkeyFile = Join-Path $appDir 'hotkey.txt'

    # ---------------------------------------------------------------- 2. settings
    $parsed = ConvertFrom-Settings (Get-SettingsText ([IO.File]::ReadAllBytes((Join-Path $repo 'RD_Browser.ini'))))
    Add-Result 'RD_Browser.ini reads without warnings' (-not $parsed.Warnings.Count -and $parsed.Buttons.Count -eq 6 -and $parsed.SearchPaths.Count -eq 3) `
        "$($parsed.SearchPaths.Count) locations, $($parsed.QuickLinks.Count) links, $($parsed.Buttons.Count) buttons$(if ($parsed.Warnings) { '; ' + ($parsed.Warnings -join ' ; ') })"
    $old = ConvertFrom-Settings "[SearchPaths]`nProtocoles = x | Prefix=PR | Words | Files"
    Add-Result 'Former option Words: still accepted, no warning' (-not $old.Warnings.Count -and $old.SearchPaths.Count -eq 1) "$(if ($old.Warnings) { $old.Warnings -join ' ; ' } else { 'no warning' })"
    $broken = ConvertFrom-Settings "[Buttons]`nManip = file | Patern=manip`nDossier = folder`n[Colours]`nx = 1"
    Add-Result 'A wrong line is named, the rest still loads' ($broken.Warnings.Count -eq 2 -and $broken.Buttons.Count -eq 2) ($broken.Warnings -join ' ; ')
    if ($PSVersionTable.PSVersion.Major -le 5) {   # "ANSI" is the PC's own code page: only meaningful in Windows PowerShell, which the bar uses
        $ansi = ConvertFrom-Settings (Get-SettingsText ([Text.Encoding]::Default.GetBytes("[QuickLinks]`nRéactifs = C:\x")))
        Add-Result 'Settings saved as ANSI keep their accents' ($ansi.QuickLinks[0].Name -eq 'Réactifs') $ansi.QuickLinks[0].Name
    } else { Add-Result 'Settings saved as ANSI keep their accents' 'skip' 'only in Windows PowerShell 5.1 (what the bar runs on)' }

    Read-Config
    Add-Result 'Start-up: shared settings read, copy kept on the PC' (-not $configError -and (Test-Path (Join-Path $appDir $settingsName)) -and $scanSpec.Count -eq 3) "$($scanSpec.Count) search locations; copy on PC: $(Test-Path (Join-Path $appDir $settingsName))"
    Use-Config 'Le chemin réseau est introuvable.'
    Add-Result 'NAS unreachable: the PC copy is used and the reason shown' ($configError -like '*introuvable*copie de ce PC*' -and $buttons.Count -eq 6) $configError
    Use-Config ([Text.Encoding]::UTF8.GetBytes("[SearchPaths]`nRD = .. | Prefix=RD-`nProtocoles = x | Prefix= pr _ | Files"))
    $prefixes = @($locations | ForEach-Object Prefix) -join ', '
    Read-Config
    Add-Result 'A prefix written with a sign (RD-) is the same prefix' ($prefixes -eq 'RD, PR') $prefixes
    # the gear button: settings file selected if it was read, else its folder; the NAS is not asked again
    if (-not $env:SystemRoot) { $env:SystemRoot = $tmp; $fakeRoot = $true }   # outside Windows
    function Start-Process { [CmdletBinding()] param($FilePath, $ArgumentList) $script:explorerArgs = "$ArgumentList" }
    Remove-Item -LiteralPath (Join-Path $SourceDir $settingsName) -Force   # gone since it was read: still selected, as the NAS is not asked
    Open-AppFiles; $read = $explorerArgs
    [IO.File]::WriteAllBytes((Join-Path $SourceDir $settingsName), [IO.File]::ReadAllBytes((Join-Path $appDir $settingsName)))
    Use-Config 'Le chemin réseau est introuvable.'; Open-AppFiles; $notRead = $explorerArgs
    Remove-Item function:Start-Process; if ($fakeRoot) { $env:SystemRoot = $null }
    Add-Result 'Gear button: settings file selected, NAS not asked again' ($read -like '/select,*' -and $notRead -notlike '/select*') "read: Explorer $read; not read: Explorer $notRead"
    Read-Config

    # settings changed on the NAS while the bar runs: read on opening (at most once a minute), applied only if changed
    $configJob = $null; $hk = $null; $registered = $null
    Update-Config
    Add-Result 'Opening again within a minute: settings not read again' (-not $configJob) 'no reading started'
    $configStamp = [datetime]::MinValue; $before = $configError
    Update-Config; Wait-Readings
    Add-Result 'Settings unchanged: nothing re-applied' (-not $configJob -and $registered -eq $null -and ((Get-Date) - $configStamp).TotalSeconds -lt 5) 'read again, same file: kept as is'
    $iniPath = Get-TmpPath 'nas/RD_Browser/RD_Browser.ini'
    $iniBytes = [IO.File]::ReadAllBytes($iniPath)   # put back below
    [IO.File]::WriteAllText($iniPath, ((Get-Content -LiteralPath $iniPath -Raw) -replace 'Hotkey = Ctrl\+Alt\+F', 'Hotkey = Ctrl+Alt+R' -replace '(?m)^Bouton 6 .*$', 'Protocole = file | Pattern=protocole | Shortcut=P'))
    $configStamp = [datetime]::MinValue
    Update-Config; Wait-Readings
    Add-Result 'Settings changed: applied, new shortcut listened to' ($buttons[5].Label -eq 'Protocole' -and $hotkey -eq 'Ctrl+Alt+R' -and $registered -eq 'Ctrl+Alt+R') "6th button: $($buttons[5].Label); shortcut: $hotkey (registered: $registered)"
    # changed settings arriving while the bar is open: the person keeps their place
    function Test-Change($edit, $state) {   # writes the settings file changed by $edit, applies it with the bar in $state; says what happened
        [IO.File]::WriteAllText($iniPath, (& $edit ([Text.Encoding]::UTF8.GetString($iniBytes))))
        foreach ($k in $state.Keys) { $S[$k] = $state[$k] }
        $script:rendered = $false; $script:searchedAgain = $false; $script:shownAgain = $null; $script:promptAgain = $false
        Sync-Config (& $readSettings $iniPath); Wait-Readings
    }
    Test-Change { param($t) $t -replace 'Hotkey = Ctrl\+Alt\+F', 'Hotkey = Ctrl+Alt+T' } @{ Visible = $true; Mode = 'recent'; Sel = 2; Capture = $false }
    Add-Result 'Settings changed, recent list open: highlighted line kept' ($rendered -and -not $searchedAgain -and $S.Sel -eq 2) "highlighted line: $($S.Sel + 1); searched again: $searchedAgain"
    Test-Change { param($t) $t -replace '(?m)^Bouton 5 .*$', 'Protocole = file | Pattern=protocole | Shortcut=P' } `
        @{ Mode = 'folder'; Folder = [pscustomobject]@{ Name = 'RD042 Essai stabilité' }; PendingButton = 1; FilesLoading = $true; Capture = $true }
    Add-Result 'Buttons changed, folder open: same folder, pressed key kept, prompt kept' ($shownAgain -eq 'RD042 Essai stabilité' -and $S.PendingButton -eq 1 -and $promptAgain -and -not $searchedAgain) `
        "shown again: $shownAgain; Ctrl+M still waiting: $($S.PendingButton -eq 1); prompt kept: $promptAgain"
    Test-Change { param($t) $t -replace '(?m)^Clients\s*=.*$', 'Clients =' } @{ Mode = 'none'; Capture = $false; PendingButton = $null }
    Add-Result 'Search locations changed after "introuvable": searched again' ($searchedAgain) "searched again: $searchedAgain"
    $projJob = 'a list being read'   # it would search again when it arrives: here only the change itself may do it
    Test-Change { param($t) $t -replace '(?m)^Protocoles\s*=.*$', 'Protocoles =' } @{ Mode = 'loading' }
    $loadingAgain = $searchedAgain
    Test-Change { param($t) $t -replace '(?m)^RD\s*=.*$', 'RD = ../.. | Prefix=RD' } @{ Mode = 'empty' }   # e.g. typed while no location was set up
    $projJob = $null
    Add-Result 'Search locations changed during "Chargement" or the hint: searched again' ($loadingAgain -and $searchedAgain) "during Chargement: $loadingAgain; on the hint: $searchedAgain"
    # a list of files open (two Manip) when the buttons change: the list comes back, by the button's name; never a file not chosen
    $filesAtOnce = @{ 2 = @('v1', 'v2') }; $invoked = $null
    Test-Change { param($t) $t -replace '(?m)^Dossier\s*=.*$', "Dossier = folder | Shortcut=D`nProtocole = file | Pattern=protocole | Shortcut=P" } `
        @{ Mode = 'chooseFile'; PickLabel = 'Manip'; Folder = [pscustomobject]@{ Name = 'RD042 Essai stabilité' } }
    $twoBack = $invoked -eq 2
    $filesAtOnce = @{ 1 = @('v2') }; $invoked = $null
    Test-Change { param($t) $t -replace '(?m)^Bouton 6 .*$', 'Protocole = file | Pattern=protocole | Shortcut=P' } @{ Mode = 'chooseFile'; PickLabel = 'Manip' }
    $oneNotOpened = $null -eq $invoked
    $filesAtOnce = $null
    Add-Result 'Buttons changed, list of files open: list shown again' ($twoBack -and $oneNotOpened) "2 Manip: list again (Manip now 3rd button): $twoBack; 1 Manip left: nothing opened: $oneNotOpened"
    [IO.File]::WriteAllBytes($iniPath, $iniBytes)
    $S.Visible = $false; $S.Mode = 'empty'; $S.Folder = $null; $S.Capture = $false
    Read-Config

    # ---------------------------------------------------------------- 3. background readers
    function Complete-Test($job, $out) { $script:testOut = $out }
    $ms = Get-Ms { $script:slowJob = Start-Reading { param($ms) Start-Sleep -Milliseconds $ms; 'done' } @{ ms = 1500 } 'Complete-Test' }
    Add-Result 'A slow reading does not hold up the window' ($ms -lt 50 -and -not $slowJob.Collected) "Start-Reading returned in $ms ms (reading takes 1,500 ms)"
    Wait-Readings
    Add-Result '... and its result arrives when ready' ("$testOut" -eq 'done') "result: $testOut"
    $quick = Start-Reading { 'fast' } @{} 'Complete-Test' $null 250
    Add-Result 'A quick reading is drawn in one go' ($quick.Collected -and "$testOut" -eq 'fast') "collected at once: $($quick.Collected)"
    # the person's own reading does not wait behind 4 slow background ones (e.g. a share that does not answer)
    foreach ($k in 1..4) { $null = Start-Reading { Start-Sleep -Milliseconds 1500 } @{} 'Complete-Test' }
    $other = Start-Reading { 'files' } @{} 'Complete-Test' $null 250
    $mine = Start-Reading { 'files' } @{} 'Complete-Test' $null 250 -Now
    Add-Result 'A folder asked for does not wait behind background readings' ($mine.Collected -and -not $other.Collected) "with 4 slow background readings: own folder read at once: $($mine.Collected); a 5th background one waited: $(-not $other.Collected)"
    Wait-Readings
    # the folder list is read by the person's set: a search never waits behind 4 slow background readings
    foreach ($k in 1..4) { $null = Start-Reading { Start-Sleep -Milliseconds 1500 } @{} 'Complete-Test' }
    $projJob = $null; $t = [Diagnostics.Stopwatch]::StartNew(); Start-ProjectScan
    while ($projJob) { Start-Sleep -Milliseconds 20; Receive-Readings }
    $listMs = $t.ElapsedMilliseconds
    Add-Result 'Folder list not held up by background readings' ($listMs -lt 1000 -and $projIndex.Count -gt 0) "list read in $listMs ms while 4 background readings took 1,500 ms"
    Wait-Readings
    # a set of readers that cannot be set up: readings still work, one reader each
    $broken = @{ Pool = [runspacefactory]::CreateRunspacePool(1, 1); Opening = $null }; $broken.Pool.Open(); $broken.Pool.Dispose()   # opened then closed: same on PowerShell 5.1 and 7
    $keep = $readers; $readers = $broken
    $script:testOut = $null; $null = Start-Reading { 'still read' } @{} 'Complete-Test'; Wait-Readings
    $readers = $keep
    Add-Result 'Readers that cannot be set up: readings still work' ("$testOut" -eq 'still read' -and -not $broken.Pool) "result: $testOut"
    $script:testOut = $null
    $null = Start-Reading $readSettings @{ path = (Get-TmpPath 'nowhere/RD_Browser.ini') } 'Complete-Test'; Wait-Readings
    Add-Result 'Settings reader gives the reason when it cannot read' ($testOut.Count -eq 1 -and $testOut[0] -is [string] -and $testOut[0] -notlike '*Exception calling*') "$testOut"

    # ---------------------------------------------------------------- 4. folder list and searches
    Start-ProjectScan; Wait-Readings
    $order = @($projIndex | ForEach-Object { '{0:D2} {1}' -f $_.LocIndex, $_.SortKey })
    $sorted = ($order -join '|') -eq (@($order | Sort-Object) -join '|')
    $ready = @($projIndex | Where-Object { $_.Line -ne [RdBar.RdSearch]::Line($_.Name) + $(if ($_.Code) { [RdBar.RdSearch]::Line($_.Enterprise).Substring(1) }) }).Count -eq 0
    Add-Result 'Folder list arrives sorted, names prepared' ($projIndex.Count -eq 18 -and $sorted -and $ready -and $projDocs.Count -eq 4 -and $projVocab.Count -gt 10) `
        "$($projIndex.Count) items ($($projDocs.Count) protocols); in order: $sorted; prepared: $ready; $($projVocab.Count) words for typing mistakes"
    $projJob = $null
    Complete-ProjectScan @{ Tag = 'the former locations'; Failed = $false } @([pscustomobject]@{ Items = @([pscustomobject]@{ Name = 'OLD' }); Index = @{}; Words = @() })
    $dropped = -not @($projIndex | Where-Object Name -eq 'OLD').Count -and $projJob
    Wait-Readings
    Add-Result 'A list of former locations is dropped and read again' ($dropped -and $projIndex.Count -eq 18) "dropped and read again: $([bool]$dropped); list now: $($projIndex.Count) items"
    # a location that cannot be read (NAS away): an empty list, marked as failed so the bar names it, then read again
    $keepSpec = $scanSpec; $keepKey = $scanKey
    $scanSpec = @("num|Gone|RD|$(Get-TmpPath 'gone')"); $scanKey = $scanSpec[0]
    Start-ProjectScan; Wait-Readings
    $unread = $projFail -and -not @($projIndex).Count -and -not $projKeys.Count -and -not $projVocab.Count
    $what = "failed: $projFail; $(@($projIndex).Count) items, $($projKeys.Count) codes, $($projVocab.Count) words"
    $scanSpec = $keepSpec; $scanKey = $keepKey
    Start-ProjectScan; Wait-Readings
    Add-Result 'A location that cannot be read: empty list, marked as failed' ($unread -and -not $projFail -and $projIndex.Count -eq 18) "$what; then read again: $($projIndex.Count) items"
    $plain = [RdBar.RdSearch]::Plain('Stabilité ÉLISA Cœur')
    $line = [RdBar.RdSearch]::Line('RD042 Essai stabilité, IL-6 2024-03')
    Add-Result 'Names: no accents, split into words, numbers and codes' ($plain -eq 'stabilite elisa coeur' -and $line -eq ' rd 42 rd#42 essai stabilite il 6 il#6 2024 3 ') "$plain;$line"
    # natural order, numbers of any length (a 13-digit lot number after a 3-digit one)
    $natural = 'RD7', 'RD042', 'RD123', 'RD999 Lot 999', 'RD999 Lot 1234567890123'
    $byKey = @($natural | Sort-Object { [RdBar.RdSearch]::SortKey($_) })
    Add-Result 'Natural order: numbers compared as numbers' (($byKey -join '|') -eq ($natural -join '|')) ($byKey -join ', ')

    $projStamp = Get-Date   # the list is fresh: a search never starts a new reading here
    function Find-Text($text) {   # what the search finds, as "name (subfolder of a protocol)", and ~ in front for guesses
        $q = Read-Search $text
        if (-not $q) { return '' }
        $r = Find-Items $q
        $(if ($r.Near) { '~ ' }) + (@($r.Items | ForEach-Object { "$($_.Name)$(if ($_.Docs) { ' (' + $_.Enterprise + ')' })" }) -join ', ')
    }
    # what was typed, what must be found (in that order), and, when it changed on purpose, what was found before
    foreach ($case in @(
            # numbers and codes: exact, as before (RD4 is RD004, never RD042)
            @('42', 'RD042 Essai stabilité'), @('rd 7', 'RD007'), @('RD4', ''), @('ALP2', 'ALP002 Essai'), @('alp-002', 'ALP002 Essai'),
            @('PR12', 'PR012 ELISA (A), PR012 Western (B)'), @('pr3', 'PR003 Lyse stabilité (Protocoles)'),
            @('pr4', 'PR004_Extraction-ARN (Protocoles)'), @('bet4', 'BET-004 Dosage protéines'),
            @('il6', 'RD123 ELISA IL-6', 'nothing'), @('IL-6', 'RD123 ELISA IL-6', 'nothing'), @('v2', 'RD301 Culture 2024-03 v2', 'nothing'),
            # nothing yet: one letter, a location's prefix alone (on its way to a number)
            @('e', ''), @('rd', ''), @('PR', ''),
            # a number with words: the number exact, the words anywhere in its name
            @('pr12 elisa', 'PR012 ELISA (A)', 'nothing'), @('rd42 essai', 'RD042 Essai stabilité', 'nothing'), @('alp2 essai', 'ALP002 Essai', 'nothing'),
            @('essai 42', 'RD042 Essai stabilité', 'nothing'), @('culture 2024', 'RD301 Culture 2024-03 v2', 'nothing'),
            @('rd123 il6', 'RD123 ELISA IL-6', 'nothing'), @('rd42 il6', ''), @('rd42 essai 2024', ''), @('rd200', 'RD200 Lille, RD200 Lille - ancien'),
            @('essai v 2', 'ALP002 Essai', 'nothing'), @('rd42 v 2', ''),
            # letters, a space, a number: the exact code first (alp 2 is ALP002, not also ALP010 Suite 2), else the word and the number
            @('alp 2', 'ALP002 Essai'), @('ALP 002', 'ALP002 Essai'), @('alp 1', ''), @('suite 2', 'ALP010 Suite 2'), @('il 6', 'RD123 ELISA IL-6', 'nothing'),
            @('v 2', 'RD301 Culture 2024-03 v2', 'nothing'), @('a 2', ''),
            # letters: codes and words starting with them; whole words first
            @('AL', 'ALB003 Autre, ALP002 Essai, ALP010 Suite 2'), @('alp', 'ALP002 Essai, ALP010 Suite 2, ALB003 Autre', 'ALP002 Essai, ALP010 Suite 2'),
            @('alpha', 'ALB003 Autre, ALP002 Essai, ALP010 Suite 2', 'nothing'), @('beta', 'BET001 Premier, BET-004 Dosage protéines', 'nothing'),
            # words: in every location, from the start of a word, all of them
            @('elisa', 'RD123 ELISA IL-6, PR012 ELISA (A)', 'PR012 ELISA (A)'), @('essai', 'RD042 Essai stabilité, ALP002 Essai', 'nothing'),
            @('stabilite', 'RD042 Essai stabilité, PR003 Lyse stabilité (Protocoles)', 'PR003 Lyse stabilité (Protocoles)'),
            @('stab', 'RD042 Essai stabilité, PR003 Lyse stabilité (Protocoles)', 'PR003 Lyse stabilité (Protocoles)'),
            @('lyse', 'PR003 Lyse stabilité (Protocoles)'), @('lys', 'PR003 Lyse stabilité (Protocoles)', 'nothing'), @('analyse', 'RD300 Analyse PCR', 'nothing'),
            @('wb', 'RD302 WB anti-GFP', 'nothing'), @('anti gfp', 'RD302 WB anti-GFP', 'nothing'), @('extraction arn', 'PR004_Extraction-ARN (Protocoles)'),
            @('elisa w', 'RD123 ELISA IL-6, PR012 ELISA (A)', 'nothing'), @('elisa western', ''), @('proteine', 'BET-004 Dosage protéines', 'nothing'),
            @('lille', 'RD200 Lille, RD200 Lille - ancien', 'nothing'),
            # typing mistakes (~): only when nothing else is found, only for words of 5 letters or more
            @('stabilte', '~ RD042 Essai stabilité, PR003 Lyse stabilité (Protocoles)', 'nothing'), @('essai stabilte', '~ RD042 Essai stabilité', 'nothing'),
            @('wesetrn', '~ PR012 Western (B)', 'nothing'), @('essais', '~ RD042 Essai stabilité, ALP002 Essai', 'nothing'), @('dosgae', '~ BET-004 Dosage protéines', 'nothing'),
            @('pr12 elsia', '~ PR012 ELISA (A)', 'nothing'), @('elsa', ''), @('xyzzy', ''))) {
        $got = Find-Text $case[0]
        $was = if ($case.Count -gt 2) { "; before: $($case[2])" }
        Add-Result "Search « $($case[0]) »" ($got -eq $case[1]) "$(if ($got) { $got } else { '(nothing)' })$was"
    }
    # what the bar does with the results: one opens at once, a guess never does, a number not found is "introuvable";
    # a number two folders share opens one, as before (the first by name); words typed alone are shown in capitals, as before
    $Box = [pscustomobject]@{ Text = '' }; $S.Recents = @(); $S.Restore = $null
    function Get-Mode($text) { $Box.Text = $text; $script:shownAgain = $null; Test-Search; $(if ($shownAgain) { "opened $shownAgain" } else { $S.Mode }) + $(if ($S.Rd) { " ($($S.Rd))" }) }
    $modes = @(foreach ($t in 'rd42', 'elisa', 'dosgae', 'RD4', 'rd', 'al', 'alp 2', 'rd200', 'stabilite2') { Get-Mode $t }) -join '; '
    Add-Result 'Results: one opens, guesses listed, number not found' ($modes -eq ('opened RD042 Essai stabilité (RD042); chooseFolder (ELISA); chooseFolder (DOSGAE); none (RD004); empty; ' +
                                                                                  'chooseFolder (AL); opened ALP002 Essai (ALP002); opened RD200 Lille (RD200); none (stabilite2)')) $modes
    # a number two folders share: the one opened last; a recent item shown again: its own, even if not the last opened
    $lille = Get-TmpPath 'nas/RD200 Lille'; $copy = Get-TmpPath 'nas/RD200 Lille - ancien'
    $S.Recents = @([pscustomobject]@{ Key = "$copy|RD200 Lille - ancien"; Query = 'rd200'; Name = 'RD200 Lille - ancien' }, [pscustomobject]@{ Key = "$lille|RD200 Lille"; Query = 'rd200'; Name = 'RD200 Lille' })
    $last = Get-Mode 'rd200'
    $S.Restore = $S.Recents[1]; $own = Get-Mode 'rd200'
    $S.Recents = @(); $S.Restore = $null
    Add-Result 'A number two folders share: one opens' ($last -eq 'opened RD200 Lille - ancien (RD200)' -and $own -eq 'opened RD200 Lille (RD200)') "rd200, the copy opened last: $last; the other one's recent item: $own"
    # a recent item whose search gives a list (elisa): that item opens, and Échap goes back to the list
    $S.Recents = @([pscustomobject]@{ Key = "$((Get-TmpPath 'protocoles/A'))|PR012 ELISA"; Query = 'elisa'; Name = 'PR012 ELISA'; Number = '12' })
    $S.Restore = $S.Recents[0]; $fromList = Get-Mode 'elisa'; $back = @($S.FolderPick).Count
    $S.Recents = @(); $S.Restore = $null; $S.FolderPick = $null
    Add-Result 'A recent item from a list: it opens, Échap goes back to the list' ($fromList -eq 'opened PR012 ELISA (ELISA)' -and $back -eq 2) "elisa: $fromList; list kept for Échap: $back results"
    # a number not in a list over a minute old: read again (a folder just created); protocols and codes are not waited for
    $projStamp = (Get-Date).AddMinutes(-5)
    $notWaited = @(foreach ($t in 'pr99', 'alp99') { Get-Mode $t; if ($projJob) { 'read again' } }) -join '; '
    $waited = Get-Mode 'rd999'; $readAgain = [bool]$projJob
    Wait-Readings
    Add-Result 'Number not in an old list: read again for a folder only' ($notWaited -eq 'none (PR099); none (ALP099)' -and $waited -eq 'loading (RD999)' -and $readAgain -and $projIndex.Count -eq 18) `
        "pr99, alp99: $notWaited; rd999: $waited, list read again: $readAgain"
    $projStamp = Get-Date
    # items opened recently come first among results of the same kind
    $S.Recents = @([pscustomobject]@{ Key = "$((Get-TmpPath 'protocoles/A'))|PR012 ELISA" })
    $first = (Find-Text 'elisa') -split ', ' | Select-Object -First 1
    $S.Recents = @()
    Add-Result 'A recent item comes first' ($first -eq 'PR012 ELISA (A)') "elisa, with PR012 ELISA opened recently: $first first"

    # ---------------------------------------------------------------- 5. recent-item squares and button letters
    $key = (Get-TmpPath 'nas/RD042 Essai stabilité') + '|RD042 Essai stabilité'
    $null = Start-Reading $readFiles @{ path = ($key -split '\|')[0] } 'Complete-RecentScan' $key; Wait-Readings
    $minis = (@(Get-RecentMinis 0 ([pscustomobject]@{ Key = $key; Kind = 'folder' }) $false) | ForEach-Object { "$($_.Letter)$(if ($_.Count) { 'x' + $_.Count })" }) -join ' '
    Add-Result 'Recent folder: squares for the files that exist' ($minis -eq 'D Mx2 S') "squares: $minis (no Rapport final in the sample)"
    $gone = (Get-TmpPath 'nas/RD999') + '|RD999'
    $null = Start-Reading $readFiles @{ path = ($gone -split '\|')[0] } 'Complete-RecentScan' $gone; Wait-Readings
    Add-Result 'Recent folder gone: no squares' (@(Get-RecentMinis 0 ([pscustomobject]@{ Key = $gone; Kind = 'folder' }) $false).Count -eq 0) 'none'
    $real = $ast.Find({ param($a) $a -is [Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Start-RecentScan' }, $false)
    . ([scriptblock]::Create($real.Extent.Text))   # the real one, in place of the stand-in
    $S.Recents = @([pscustomobject]@{ Key = $key; Kind = 'folder' }); Start-RecentScan; Wait-Readings
    Add-Result 'Squares of items no longer recent are forgotten' ($recentMinis.Count -eq 1 -and $recentMinis.ContainsKey($key)) "kept: $($recentMinis.Count) (the recent folder; the one gone from the list dropped)"
    $prot = [pscustomobject]@{ Key = (Get-TmpPath 'protocoles/A') + '|PR012 ELISA'; Kind = 'protocol'; Name = 'PR012 ELISA'; Number = '12' }
    $pm = (@(Get-RecentMinis 0 $prot $false) | ForEach-Object Letter) -join ' '
    Add-Result 'Recent protocol: P and W squares' ($pm -eq 'P W') "squares: $pm"
    # not read yet (just after opening): no square and no error
    $Error.Clear(); $keepIndex = $projIndex; $projIndex = $null
    $unread = @(Get-RecentMinis 0 ([pscustomobject]@{ Key = 'not read yet|X'; Kind = 'folder' }) $false) + @(Get-RecentMinis 1 $prot $false)
    $projIndex = $keepIndex
    Add-Result 'Recent folder or protocol not read yet: no square, no error' ($unread.Count -eq 0 -and $Error.Count -eq 0) "squares: $($unread.Count); errors: $($Error.Count)$(if ($Error.Count) { ' - ' + $Error[0] })"
    $letters = (@(for ($i = 0; $i -lt $buttons.Count; $i++) { Get-ButtonLetter $i }) -join ' ')
    Add-Result 'Button letters (cards, squares and Ctrl keys share them)' ($letters -eq 'D M S R 5 6') $letters

    # ---------------------------------------------------------------- Échap: one step back, then the main window, then hidden
    $Box = [pscustomobject]@{ Text = 'ELISA' }; $hidden = $false
    $S.Mode = 'chooseFile'; $S.FolderPick = @('a folder', 'another'); $S.Folder = 'a folder'
    $steps = @(foreach ($k in 1..4) {
        Invoke-Escape
        if ($hidden) { 'hidden' } elseif (-not $Box.Text) { 'main window' } else { $S.Mode }
        if (-not $Box.Text) { $S.Mode = 'recent' }   # what emptying the box shows
    }) -join ' > '
    $Box.Text = 'Hi Claude'; $S.Mode = 'none'; $hidden = $false; Invoke-Escape
    $notFound = -not $Box.Text -and -not $hidden
    Add-Result 'Échap: one step back, then the main window, then hidden' ($steps -eq 'folder > chooseFolder > main window > hidden' -and $notFound) `
        "list of files > $steps; from « introuvable »: main window: $notFound"
    $S.Mode = 'empty'; $S.FolderPick = $null; $S.Folder = $null

    # ---------------------------------------------------------------- ↑ ↓ in a folder: the shortcut column, then the other files
    $S.Mode = 'folder'; $S.Matches = @{ 1 = @('manip'); 2 = @(); 3 = @('r1', 'r2') }; $S.Files = @('a.pdf', 'b.pptx'); $S.Sel = -1
    $name = { switch ($S.Sel) { -1 { 'Dossier' } -3 { 'Manip' } -5 { 'Rapport final' } default { "file $($S.Sel + 1)" } } }
    $down = @(foreach ($k in 1..5) { Move-Sel 1; & $name }) -join ' > '
    $S.Sel = -1; Move-Sel -1; $up = & $name
    $S.Sel = -3; $invoked = $null; Invoke-Enter; $enterCard = $invoked -eq 1
    $S.Sel = -1; $opened = $null; $S.Folder = [pscustomobject]@{ FullName = 'the folder' }; Invoke-Enter; $enterFolder = $opened -eq 'the folder'
    $S.Mode = 'chooseFile'; $S.PickLabel = 'Rapport final'; $S.FolderPick = $null; Invoke-Escape; $backToCard = & $name
    Add-Result '↓ in a folder: Dossier, its cards, then its files' ($down -eq 'Manip > Rapport final > file 1 > file 2 > Dossier' -and $up -eq 'file 2' -and $enterCard -and $enterFolder -and $backToCard -eq 'Rapport final') `
        "Dossier > $down; ↑ from Dossier: $up; Entrée on Manip opens it: $enterCard; Échap from the Rapport final list: $backToCard highlighted"
    $S.Mode = 'protocol'; $S.Folder = [pscustomobject]@{ Docs = [pscustomobject]@{ Pdf = 'p.pdf'; Word = 'w.docx' } }; $S.Sel = -1
    Move-Sel 1; $invoked = $null; Invoke-Enter; $word = $invoked -eq 1; Move-Sel 1; $doc = $null; Invoke-Enter
    Add-Result '↓ in a protocol: PDF, then Word' ($word -and $doc -eq 'default') "↓ then Entrée opens the Word: $word; ↓ again, back to the PDF: $($doc -eq 'default')"
    $S.Mode = 'empty'; $S.Folder = $null; $S.Sel = -1; $S.Files = @(); $S.Matches = @{}

    # ---------------------------------------------------------------- icon file: drawn when missing or damaged, not otherwise
    $icoFile = Get-TmpPath 'pc/RD_Browser_petrole.ico'
    $iconDrawn = $false; [IO.File]::WriteAllBytes($icoFile, [byte[]]::new(0)); Update-ShortcutIcons; $damaged = $iconDrawn
    $iconDrawn = $false; [IO.File]::WriteAllBytes($icoFile, [byte[]]::new(20000)); Update-ShortcutIcons; $kept = -not $iconDrawn
    Add-Result 'Icon file: redrawn if damaged, kept if fine' ($damaged -and $kept) "empty file redrawn: $damaged; good file kept: $kept"

    # ---------------------------------------------------------------- 5b. at start: waiting for the network drive
    # Get-Process stands in for Windows' own list: "explorer" started $logonAgo minutes ago in this session
    $mySession = [Diagnostics.Process]::GetCurrentProcess().SessionId
    function Get-Process { [CmdletBinding()] param($Name) [pscustomobject]@{ SessionId = $mySession; StartTime = (Get-Date).AddMinutes(-$logonAgo) } }
    function Get-WaitMs($path, $seconds) { $t = [Diagnostics.Stopwatch]::StartNew(); $r = Wait-Shared $path $seconds; "$r in $([math]::Round($t.Elapsed.TotalSeconds, 1)) s" }
    New-File 'nas/RD_Bar.ps1'
    $logonAgo = 1;  $there = Get-WaitMs (Get-TmpPath 'nas/RD_Bar.ps1') 3
    $logonAgo = 60; $late  = Get-WaitMs (Get-TmpPath 'drive/RD_Bar.ps1') 3
    $logonAgo = 1;  $never = Get-WaitMs (Get-TmpPath 'drive/RD_Bar.ps1') 3
    $later = [powershell]::Create().AddScript({ param($p) Start-Sleep -Seconds 3; $null = New-Item -ItemType File -Force $p }).AddArgument((Get-TmpPath 'drive/RD_Bar.ps1'))
    $h = $later.BeginInvoke()
    $comes = Get-WaitMs (Get-TmpPath 'drive/RD_Bar.ps1') 20
    [void]$later.EndInvoke($h); $later.Dispose()
    Remove-Item function:Get-Process
    Add-Result 'Network drive at start: waits only just after logging on' `
        ($there -like 'True in 0*' -and $late -like 'False in 0*' -and $never -like 'False in [345]*' -and $comes -match '^True in [3-6]') `
        "already there: $there; logged on long ago: $late; just logged on, drive never comes (3 s limit): $never; drive comes after 3 s: $comes"

    # ---------------------------------------------------------------- 6. speed, with a long list ($Names folders)
    foreach ($n in 1..$Names) { New-Dir ("big/RD{0:D4} {1}" -f $n, @('Essai stabilité', 'ELISA IL-6', 'Western blot', 'Lyse cellulaire')[$n % 4]) }
    $scanSpec = @("num|Big|RD|$(Get-TmpPath 'big')"); $scanKey = $scanSpec[0]
    $locations = @([pscustomobject]@{ Name = 'Big'; Prefix = 'RD'; Root = (Get-TmpPath 'big'); Files = $false })
    $t = [Diagnostics.Stopwatch]::StartNew()
    $big = Start-Reading $readFolderList @{ spec = [string[]]$scanSpec; search = [RdBar.RdSearch] } 'Complete-Test' $scanKey
    [void]$big.Handle.AsyncWaitHandle.WaitOne()
    $outOfSight = [math]::Round($t.Elapsed.TotalMilliseconds)
    $readings.Remove($big); $out = @($big.PS.EndInvoke($big.Handle)); $big.PS.Dispose()
    $ms = Get-Ms { Complete-ProjectScan $big $out }
    Add-Result "Folder list of $Names arrives: time the window is busy" ($ms -lt 100 -and $projIndex.Count -eq $Names) "$ms ms on the window (reading and preparing out of sight: $outOfSight ms)"
    $words = @('el', 'eli', 'elis', 'elisa', 'elisa il')
    $ms = Get-Ms { foreach ($w in $words) { $null = Find-Items (Read-Search $w) } }
    Add-Result 'Word search, per key typed' (($ms / $words.Count) -lt 50) "$([math]::Round($ms / $words.Count, 1)) ms per key (typing ELISA IL)"
    $ms = Get-Ms { foreach ($k in 1..5) { $null = Find-Items (Read-Search 'rd2999') } }
    $hit = @((Find-Items (Read-Search 'rd2999')).Items).Name
    Add-Result 'Number search, per key typed' (($ms / 5) -lt 50 -and $hit -like 'RD2999 *') "$([math]::Round($ms / 5, 1)) ms per key (near the end of the list: $hit)"
    $ms = Get-Ms { foreach ($w in 'stabilte', 'cellulaier', 'wesetrn') { $null = Find-Items (Read-Search $w) } }
    $guess = (Find-Items (Read-Search 'cellulaier')).Near
    Add-Result 'Typing mistake, per key typed' (($ms / 3) -lt 50 -and $guess) "$([math]::Round($ms / 3, 1)) ms per key (stabilte, cellulaier, wesetrn: found anyway: $guess)"
    foreach ($n in 1..200) { New-File ("wide/RD0042 file{0} {1}" -f $n, @('Manip.xlsx', 'Study plan.docx', 'data.csv', 'photo.png', 'Rapport final.pdf')[$n % 5]) }
    $wide = @(([IO.DirectoryInfo](Get-TmpPath 'wide')).GetFiles())
    $ms = Get-Ms { foreach ($k in 1..10) { $recentMinis.Clear(); $null = Complete-RecentScan @{ Tag = 'wide' } $wide } }
    Add-Result 'Recent folder of 200 files: its squares, on the window' (($ms / 10) -lt 50) "$([math]::Round($ms / 10, 1)) ms per folder (up to 4 when the bar opens)"
    $ms = Get-Ms { foreach ($k in 1..5) { $null = Start-Reading $readFiles @{ path = $tmp } 'Complete-Test' } }
    Wait-Readings
    Add-Result 'Starting a background reading' (($ms / 5) -lt 50) "$([math]::Round($ms / 5, 1)) ms each on the window (readers reused)"
}
catch { Add-Result 'Check script ran to the end' $false "$($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
finally {
    $readers.Pool.Dispose(); $nowReaders.Pool.Dispose()
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Show-Results
$failed = @($results | Where-Object Result -eq 'FAIL').Count
if ($failed) { Write-Host "$failed check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host "All $($results.Count) checks passed. Still to do by hand: try the window on one Windows PC." -ForegroundColor Green
