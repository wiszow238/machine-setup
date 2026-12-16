# Checks setup-windows.ps1's decisions using made-up PCs. Installs nothing.
$env:MACHINE_SETUP_TEST = '1'
. (Join-Path $PSScriptRoot '../setup-windows.ps1')
$env:MACHINE_SETUP_TEST = ''
$script:Bad = 0
function Check {
    param($Name, $Actual, $Expected)
    if ("$Actual" -ceq "$Expected") { Write-Host "ok    $Name" }
    else { Write-Host "FAIL  ${Name}: expected '$Expected', got '$Actual'"; $script:Bad++ }
}
function Use-Pc {
    param([hashtable]$Facts, [switch]$ForceAdmin, [switch]$ForceNoAdmin)
    $script:Admin = $ForceAdmin; $script:NoAdmin = $ForceNoAdmin
    $all = @{ InAdminGroup = $true; UacRefuses = $false; Winget = $true; WingetReachable = $true; ScoopReachable = $true; Virtualization = $true }
    foreach ($key in $Facts.Keys) { $all[$key] = $Facts[$key] }
    Initialize-Items
    Set-Plan $all
}

$bytes = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot '../setup-windows.ps1'))
Check 'script is ASCII only' @($bytes | Where-Object { $_ -gt 127 }).Count 0

Use-Pc @{}
Check 'admin PC: Scoop' $script:Backend 'scoop'
Check 'admin PC: Docker available' (Get-SetupItem docker).Unavailable ''
Check 'ids are unique' @($script:Items | Group-Object Id | Where-Object { $_.Count -gt 1 }).Count 0

Use-Pc @{ InAdminGroup = $false }
Check 'standard user: Docker needs admin' ((Get-SetupItem docker).Unavailable -like 'needs admin; ask IT*') $true
Check 'standard user: Git still available' (Get-SetupItem git).Unavailable ''
Check 'standard user: Docker is on the IT list' ((Get-ItRequests) -join '|') 'Docker Desktop: please install Docker Desktop and enable WSL2 (needs admin)'

Use-Pc @{ InAdminGroup = $false; UacRefuses = $true }
Check 'UAC refuses: says so' ((Get-SetupItem docker).Unavailable -like '*refuses admin prompts*') $true
Use-Pc @{ InAdminGroup = $false } -ForceAdmin
Check '-Admin overrides detection' (Get-SetupItem docker).Unavailable ''
Use-Pc @{} -ForceNoAdmin
Check '-NoAdmin overrides detection' ((Get-SetupItem docker).Unavailable -like 'needs admin*') $true

Use-Pc @{ ScoopReachable = $false }
Check 'Scoop blocked: winget' $script:Backend 'winget'
Check 'Scoop blocked: Git still available' (Get-SetupItem git).Unavailable ''
Check 'Scoop blocked: Ditto suggests Win+V' ((Get-SetupItem ditto).Unavailable -like '*Win+V*') $true
Use-Pc @{ Winget = $false; WingetReachable = $false }
Check 'no winget: Scoop' $script:Backend 'scoop'
Check 'no winget: Docker explains' ((Get-SetupItem docker).Unavailable -like 'needs winget*') $true
Use-Pc @{ ScoopReachable = $false; Winget = $false; WingetReachable = $false }
Check 'nothing reachable' $script:Backend 'none'
Check 'nothing reachable: Git unavailable' (Get-SetupItem git).Unavailable 'no installer works on this PC'
Use-Pc @{ Virtualization = $false }
Check 'no virtualization: Docker unchecked' (Get-SetupItem docker).Chosen $false

Check 'failure: policy' (Get-Failure 'This program is blocked by group policy.').Kind 'policy'
Check 'failure: App Control' (Get-Failure 'An Application Control policy has blocked this file').Kind 'policy'
Check 'failure: network' (Get-Failure 'The remote name could not be resolved: github.com').Kind 'network'
Check 'failure: hash' (Get-Failure 'ERROR Hash check failed!').Kind 'security'
Check 'failure: denied' (Get-Failure 'Access is denied.').Kind 'admin'
Check 'failure: long path' (Get-Failure 'The specified path, file name, or both are too long. PathTooLongException').Kind 'longpath'
Check 'failure: other keeps the error line' (Get-Failure "hello`nError: banana").Reason 'Error: banana'

Check 'failure: passing mention of openssl' (Get-Failure "Installing openssl`nError: banana").Reason 'Error: banana'
Check 'failure: disk full' (Get-Failure "Installing openssl`nError: disk full").Reason 'The disk is full.'

$dir = Join-Path ([IO.Path]::GetTempPath()) "machine-setup-test-$PID"
$null = New-Item -ItemType Directory -Force -Path $dir
try {
    $script:State = [pscustomobject]@{ DryRun = $false; ZedChosen = $false; GitName = 'Test Person'; GitEmail = '' }
    $file = Join-Path $dir 'profile.ps1'
    [IO.File]::WriteAllText($file, "'keep me'`r`n")
    Set-Block $file $script:ProfileText
    $first = [IO.File]::ReadAllText($file)
    $script:Changed = $false
    Set-Block $file $script:ProfileText
    Check 'profile: second run changes nothing' $script:Changed $false
    Check 'profile: identical after two runs' ([IO.File]::ReadAllText($file) -ceq $first) $true
    Check 'profile: existing lines kept' $first.StartsWith("'keep me'") $true
    $tokens = $null; $problems = $null
    $null = [Management.Automation.Language.Parser]::ParseInput($first, [ref]$tokens, [ref]$problems)
    Check 'profile: valid PowerShell' $problems.Count 0

    $zed = Join-Path $dir 'zed/settings.json'
    Set-ZedKeymap $zed
    Check 'zed: new file' ([IO.File]::ReadAllText($zed) -replace '\s') '{"base_keymap":"JetBrains"}'
    [IO.File]::WriteAllText($zed, "// A comment {`n{`n  // `"base_keymap`": `"Atom`",`n  `"theme`": `"x`"`n}`n")
    Set-ZedKeymap $zed
    Check 'zed: added to an existing file' ([IO.File]::ReadAllLines($zed)[2]) '  "base_keymap": "JetBrains",'
    $before = [IO.File]::ReadAllText($zed)
    Set-ZedKeymap $zed
    Check 'zed: an existing choice is kept' ([IO.File]::ReadAllText($zed) -ceq $before) $true

    $env:SCOOP = Join-Path $dir 'scoop'
    $null = New-Item -ItemType Directory -Force -Path (Join-Path $env:SCOOP 'apps/fromscoop/current')
    $script:InstalledNames = @('Handmade App')
    $script:Items = New-Object System.Collections.ArrayList
    Add-Item fromscoop 1 0x2615 'From Scoop' '' @('main/fromscoop |  |  | ')
    Add-Item handmade 1 0x2615 'Handmade' '' @('main/handmade |  |  | Handmade*')
    Add-Item missing 1 0x2615 'Missing' '' @('main/missing |  | no-such-tool | ')
    Add-Item bundle 1 0x2615 'Bundle' '' @('main/handmade |  |  | Handmade*', 'main/fromscoop |  |  | ')
    Find-Installed
    Check 'copies: Scoop app stays checked' "$($script:Items[0].Chosen)$($script:Items[0].Copy)" 'True'
    Check 'copies: other copy is found and unchecked' "$($script:Items[1].Chosen) $($script:Items[1].Copy)" 'False Handmade App'
    Check 'copies: missing tool stays checked' "$($script:Items[2].Chosen)$($script:Items[2].Copy)" 'True'
    Check 'copies: bundle with a Scoop part stays checked' "$($script:Items[3].Chosen)$($script:Items[3].Copy)" 'True'

    $script:Items.Clear()
    Add-Item python 1 0x2615 'Python' '' @('main/fromscoop |  | pyenv | ')
    $script:Queue = @($script:Items); $script:Queue[0].Status = 'ok'
    $mine = Join-Path $env:SCOOP 'shims'; $theirs = Join-Path $dir 'pcwide'
    $null = New-Item -ItemType Directory -Force -Path $mine, $theirs
    [IO.File]::WriteAllText((Join-Path $mine 'python.bat'), ''); [IO.File]::WriteAllText((Join-Path $theirs 'python.exe'), '')
    Check 'path: warns when another copy wins' @(Get-PathConflicts @($theirs, $mine)) "python: $(Join-Path $theirs 'python.exe')"
    Check 'path: quiet when ours wins' @(Get-PathConflicts @($mine, $theirs)).Count 0
    Check 'path: quiet when there is no other copy' @(Get-PathConflicts @($mine, '', (Join-Path $dir 'gone'))).Count 0
    $script:Queue[0].Status = 'fail'
    Check 'path: ignores failed items' @(Get-PathConflicts @($theirs, $mine)).Count 0
    $env:SCOOP = ''

    $accent = [string][char]0xE9
    $old = Join-Path $dir 'old-encoding.ps1'
    [IO.File]::WriteAllBytes($old, [byte[]](0x23, 0x20, 0xE9, 0x0A))
    Set-Block $old 'x'
    Check 'profile: accents in an older encoding survive' ([IO.File]::ReadAllText($old).StartsWith("# $accent")) $true
    [IO.File]::WriteAllText($old, "# $accent`n")
    Set-Block $old 'x'
    Check 'profile: accents in UTF-8 survive' ([IO.File]::ReadAllText($old).StartsWith("# $accent")) $true
    $damaged = "$($script:BlockStart)`nx`n$($script:BlockEnd)`n$($script:BlockStart)`nmine`n"
    [IO.File]::WriteAllText($old, $damaged)
    $refused = $false
    try { Set-Block $old 'x' } catch { $refused = $true }
    Check 'profile: damaged block is refused and untouched' "$refused $([IO.File]::ReadAllText($old) -ceq $damaged)" 'True True'

    $env:XDG_CONFIG_HOME = Join-Path $dir 'xdg'; $env:SCOOP = ''
    $null = New-Item -ItemType Directory -Force -Path (Join-Path $env:XDG_CONFIG_HOME 'scoop')
    [IO.File]::WriteAllText((Join-Path $env:XDG_CONFIG_HOME 'scoop/config.json'), '{"root_path": "D:\\tools\\scoop"}')
    Check 'scoop: custom folder is found' (Get-ScoopRoot) 'D:\tools\scoop'
    $env:XDG_CONFIG_HOME = ''

    $env:SCOOP = Join-Path $dir 'scoop'
    function scoop { $global:LASTEXITCODE = 1 }
    $threw = $false
    try { Update-ScoopApp 'main/fromscoop' } catch { $threw = $true }
    Check 'scoop: a failed update is a failure' $threw $true
    function scoop { $global:LASTEXITCODE = 0 }
    $script:Changed = $false
    Update-ScoopApp 'main/fromscoop'
    Check 'scoop: nothing to update is not a change' $script:Changed $false
    Remove-Item function:scoop; $env:SCOOP = ''

    # Version managers with nothing installed yet print one line, or none.
    $script:Ran = @()
    function Invoke-Tool { param($Command, [string[]]$Arguments, [switch]$AllowFailure) $script:Ran += "$Command $($Arguments -join ' ')"; $null = $AllowFailure }
    function fnm { $script:Lines }
    function rustup { $script:Lines }
    function tenv { $script:Lines }
    function pyenv { if ($args[0] -eq 'install') { '3.9.1'; '3.15.2'; '3.16.0a1'; '3.10.5' } else { $script:Lines } }
    function Get-RunFor { param($Id, [string[]]$Lines) $script:Lines = $Lines; $script:Ran = @(); Invoke-PostInstall $Id; $script:Ran -join '; ' }
    Check 'node: installed when fnm has none' (Get-RunFor node '* system') 'fnm install --lts; fnm default lts-latest'
    Check 'node: existing version left alone' (Get-RunFor node '* v20.1.0 default', '* system') ''
    Check 'node: single existing version left alone' (Get-RunFor node '* v20.1.0 default') ''
    Check 'rust: installed when rustup has none' (Get-RunFor rust 'no installed toolchains') 'rustup default stable'
    Check 'rust: existing toolchain left alone' (Get-RunFor rust 'stable-x86_64-pc-windows-msvc (default)') ''
    Check 'terraform: installed when tenv has none' (Get-RunFor terraform 'No versions yet') 'tenv tf install latest; tenv tf use latest'
    $env:PYENV = Join-Path $dir 'pyenv'
    $null = New-Item -ItemType Directory -Force -Path (Join-Path $env:PYENV 'versions/3.15.2')
    [IO.File]::WriteAllText((Join-Path $env:PYENV 'versions\3.15.2\python.exe'.Replace('\', [IO.Path]::DirectorySeparatorChar)), '')
    $script:State = [pscustomobject]@{ DryRun = $false; TempDir = $dir }
    $cache = Join-Path $env:PYENV '.versions_cache.xml'
    function Save-WebFile { param($Uri, $Path) $null = $Uri; [IO.File]::WriteAllText($Path, $script:Served) }
    [IO.File]::WriteAllText($cache, 'old')
    foreach ($page in '<html>Sign in to continue</html>', 'not xml', '<versions><version/></versions>') { $script:Served = $page; Update-PythonList }
    Check 'python: a bad list is not used' ([IO.File]::ReadAllText($cache)) 'old'
    $script:Served = "<versions>$('<version/>' * 600)</versions>"
    if ($script:OnWindows) {
        Check 'python: the newest release is picked' (Get-RunFor python @()) 'pyenv install --quiet 3.15.2; pyenv global 3.15.2'
    } else { Update-PythonList }
    Check 'python: a good list is used' ([IO.File]::ReadAllText($cache) -ceq $script:Served) $true
    Check 'python: existing version left alone' (Get-RunFor python '3.12.1') ''
    $env:PYENV = ''
    Check 'terraform: no output at all' (Get-RunFor terraform @()) 'tenv tf install latest; tenv tf use latest'
    Remove-Item function:Invoke-Tool, function:fnm, function:rustup, function:tenv, function:pyenv
    $env:MACHINE_SETUP_TEST = '1'
    . (Join-Path $PSScriptRoot '../setup-windows.ps1')
    $env:MACHINE_SETUP_TEST = ''
    $script:State = [pscustomobject]@{ DryRun = $false; ZedChosen = $false; GitName = 'Test Person'; GitEmail = '' }

    $log = Join-Path $dir 'x.log'
    [IO.File]::WriteAllText($log, ((1..60 | ForEach-Object { "line $_" }) -join "`n") + "`n$Esc[31mred$Esc[0m`n10%`r50%`rdone`n")
    $tail = Get-LogTail $log 20
    Check 'log: 20 lines' $tail.Count 20
    Check 'log: redraws and colours removed' ($tail[-2..-1] -join ',') 'red,done'

    $env:GIT_CONFIG_GLOBAL = Join-Path $dir 'gitconfig'
    Invoke-PostInstall git
    foreach ($pair in $script:GitAliases) {
        $name, $value = $pair -split '=', 2
        Check "alias $name" (& git config --global "alias.$name") $value
    }
    $script:Changed = $false; $script:State.GitName = 'Someone Else'
    Invoke-PostInstall git
    Check 'git: second run changes nothing' $script:Changed $false
    Check 'git: name never overwritten' (& git config --global user.name) 'Test Person'
} catch {
    # Without this, a crash would skip the remaining checks and still pass.
    Write-Host "FAIL  the tests stopped early: $_"; $script:Bad++
} finally { Remove-Item -Recurse -Force $dir; $env:GIT_CONFIG_GLOBAL = '' }
if ($script:Bad) { Write-Host "$($script:Bad) failed"; exit 1 }
Write-Host 'All good'
exit 0
