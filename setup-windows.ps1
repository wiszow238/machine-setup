<#
.SYNOPSIS
    Set up a Windows PC from a checklist, with or without admin rights.

.DESCRIPTION
    Detects what this PC allows, shows a checklist, then installs what you pick.
    Nearly everything goes into your user folder through Scoop and needs no admin.

    Must stay a single ASCII-only file that runs on Windows PowerShell 5.1.

.PARAMETER Admin
    You can approve admin prompts, even if the script can't detect it.
.PARAMETER NoAdmin
    Treat this as a PC without admin rights.
.PARAMETER Yes
    Skip the checklist and install the defaults.
.PARAMETER Only
    Install only these ids, e.g. -Only git,zed,node
.PARAMETER Skip
    Uncheck these ids, e.g. -Skip docker,openlogi
.PARAMETER List
    Show every item and its id.
.PARAMETER DryRun
    Show what would happen without changing anything.
.PARAMETER Plain
    Ordinary scrolling output instead of the progress screen.
.PARAMETER NoEmoji
    Text only.
.PARAMETER Demo
    Try the screens with pretend installs.
.PARAMETER Worker
    Internal. Used by the script to run one item in the background.
.PARAMETER StateFile
    Internal.
#>
param(
    [switch]$Admin,
    [switch]$NoAdmin,
    [switch]$Yes,
    [string[]]$Only,
    [string[]]$Skip,
    [switch]$List,
    [switch]$DryRun,
    [switch]$Plain,
    [switch]$NoEmoji,
    [switch]$Demo,
    [string]$Worker,
    [string]$StateFile
)

# This check comes first and uses only basic commands, because almost nothing
# else works in a restricted session.
if ("$($ExecutionContext.SessionState.LanguageMode)" -ne 'FullLanguage') {
    Write-Host ''
    Write-Host '[x] PowerShell is locked down on this PC (Constrained Language Mode).' -ForegroundColor Red
    Write-Host '    That is a company policy, so this script cannot run here.'
    Write-Host '    Ask IT to allow PowerShell scripts for your account, or to install your tools for you.'
    return
}

$script:SelfText = $MyInvocation.MyCommand.ScriptBlock.ToString()
$script:OnWindows = ($env:OS -eq 'Windows_NT')
$script:Esc = [string][char]27

# ---------------------------------------------------------------------------
# The checklist. To add something, add one Add-Item line here.
#
# Parts: one string per package, "SCOOP | WINGET | COMMAND | INSTALLED NAME"
#   SCOOP           bucket/name
#   WINGET          fallback id if Scoop is unreachable, plus any extra winget
#                   options needed to get the per-user version
#   COMMAND         a command that proves it is already installed
#   INSTALLED NAME  wildcard for its name in Windows' list of installed apps
#
# For setup beyond installing packages, add a case to Invoke-PostInstall.
# ---------------------------------------------------------------------------
function Initialize-Items {
    $script:Items = New-Object System.Collections.ArrayList

    $script:Section = 'Essentials'
    Add-Item terminal   1 0x1F47B 'Windows Terminal'  'modern terminal'              @('extras/windows-terminal | Microsoft.WindowsTerminal --scope user | wt | ')
    Add-Item shell      1 0x1F41A 'PowerShell 7'      'with Oh My Posh, robbyrussell' @('main/pwsh | Microsoft.PowerShell | pwsh | ', 'main/oh-my-posh | JanDeDobbeleer.OhMyPosh | oh-my-posh | ')
    Add-Item zed        1 0x26A1  'Zed'               'default editor, JetBrains keys' @('extras/zed | ZedIndustries.Zed --scope user | zed | Zed*')
    Add-Item git        1 0x1F333 'Git'               'git, GitHub CLI, aliases'     @('main/git | Git.Git --scope user | git | ', 'main/gh | GitHub.cli --installer-type zip | gh | ')
    Add-Item ditto      1 0x1F4CB 'Ditto'             'clipboard history'            @('extras/ditto |  |  | Ditto*') -Alternative 'use built-in clipboard history: Win+V'
    Add-Item openlogi   1 0x1F42D 'OpenLogi'          'Logitech mouse settings'      @('extras/openlogi |  | openlogi | OpenLogi*')
    Add-Item powertoys  1 0x1F9F0 'PowerToys'         'window snapping and more'     @('extras/powertoys | Microsoft.PowerToys --scope user |  | PowerToys*') -Alternative 'use built-in snapping: Win+arrow keys'
    Add-Item basics     1 0x1F527 'CLI basics'        'jq, wget, just'               @('main/jq | jqlang.jq | jq | ', 'main/wget |  | wget | ', 'main/just | Casey.Just | just | ')

    $script:Section = 'Containers and Linux (need admin)'
    Add-Item docker     1 0x1F433 'Docker Desktop'    'paid licence at larger firms' @(' | Docker.DockerDesktop | docker | Docker Desktop*') -NeedsAdmin -Alternative 'ask IT for Docker Desktop and WSL2'
    Add-Item wsl        0 0x1F427 'WSL2 + Ubuntu'     'Linux inside Windows'         @() -NeedsAdmin -Alternative 'ask IT to enable WSL2'

    $script:Section = 'Languages and infrastructure'
    Add-Item node       1 0x1F7E2 'Node'              'fnm + current LTS'            @('main/fnm | Schniz.fnm | fnm | ')
    Add-Item python     0 0x1F40D 'Python'            'pyenv-win + latest Python 3'  @('main/pyenv |  | pyenv | ') -Alternative 'use uv instead: uv python install'
    Add-Item uv         0 0x1F31E 'uv'                'fast Python packages'         @('main/uv | astral-sh.uv | uv | ')
    Add-Item java       0 0x2615  'Java'              'newest long-term Temurin'     @('java/temurin-lts-jdk |  | javac | *JDK*')
    Add-Item go         0 0x1F439 'Go'                'latest Go'                    @('main/go |  | go | ')
    Add-Item rust       0 0x1F980 'Rust'              'rustup + stable'              @('main/rustup | Rustlang.Rustup | rustup | ')
    Add-Item terraform  0 0x1F9F1 'Terraform'         'tenv + latest Terraform'      @('main/tenv |  | tenv | ')

    $script:Section = 'Cloud CLIs'
    Add-Item aws        0 0x1F7E0 'AWS CLI'           'Amazon Web Services'          @('main/aws | Amazon.AWSCLI --scope user | aws | ')
    Add-Item gcloud     0 0x1F535 'Google Cloud CLI'  'GCP'                          @('extras/gcloud |  | gcloud | ')
    Add-Item azure      0 0x1F537 'Azure CLI'         'Microsoft Azure'              @('main/azure-cli |  | az | ')

    $script:Section = 'AI tools'
    Add-Item claude     0 0x1F916 'Claude'            'desktop app'                  @('extras/claude | Anthropic.Claude --scope user |  | Claude')
    Add-Item claudecode 0 0x1F916 'Claude Code'       'terminal agent'               @('main/claude-code | Anthropic.ClaudeCode | claude | ')
    Add-Item chatgpt    0 0x1F916 'ChatGPT'           'desktop app'                  @('extras/chatgpt | OpenAI.ChatGPT |  | ChatGPT*')
    Add-Item codex      0 0x1F916 'Codex CLI'         'terminal agent'               @('main/codex | OpenAI.Codex | codex | ')
    Add-Item gemini     0 0x1F916 'Gemini'            'desktop app'                  @()
    Add-Item antigrav   0 0x1F916 'Antigravity CLI'   "Google's terminal agent"      @('main/antigravity-cli | Google.AntigravityCLI | agy | ')
    Add-Item cursor     0 0x1F916 'Cursor'            'AI editor'                    @('extras/cursor | Anysphere.Cursor --scope user | cursor | Cursor*')

    Set-Unavailable gemini 'no Windows package; use gemini.google.com'
}

function Initialize-DemoItems {
    $script:Items = New-Object System.Collections.ArrayList
    $script:Section = 'Pretend installs (nothing is really installed)'
    Add-Item demo_quick 1 0x1F407 'Quick thing'    'finishes fast'            @()
    Add-Item demo_noisy 1 0x1F941 'Noisy thing'    'prints far over 20 lines' @()
    Add-Item demo_wide  1 0x1F992 'Wide thing'     'very long lines'          @()
    Add-Item demo_fail  1 0x1F34C 'Slippery thing' 'always fails'             @()
    Add-Item demo_slow  1 0x1F422 'Slow thing'     'takes its time'           @()
    Add-Item demo_off   0 0x1F4A4 'Sleepy thing'   'unchecked by default'     @()
    Add-Item demo_no    0 0x1F512 'Locked thing'   'cannot be chosen'         @()
    Set-Unavailable demo_no 'example of an unavailable item'
}

$script:Quips = @(
    'Convincing electrons to cooperate'
    'Untangling some cables'
    'Asking the internet nicely'
    'Blaming DNS, just in case'
    'Reticulating splines'
    'Good time for a coffee'
    'Feeding the package hamsters'
    'Turning it off and on again'
    "Reading the manual so you don't have to"
    'It works on my machine. Soon, on yours too'
    'Moving bits from there to here'
    'Polishing the pixels'
)

$script:GitAliases = @(
    'gst=status'   # upstream sets this to just "git" by mistake
    'st=status'
    'di=diff'
    'co=checkout'
    'ci=commit'
    'cp=cherry-pick'
    'br=branch'
    'sta=stash'
    'llog=log --date=local'
    'flog=log --pretty=fuller --decorate'
    "lg=log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit --date=relative"
    'lol=log --graph --decorate --oneline'
    'lola=log --graph --decorate --oneline --all'
    'blog=log origin/master... --left-right'
    'ds=diff --staged'
    'fixup=commit --fixup'
    'squash=commit --squash'
    'amendit=commit --amend --no-edit'
    'unstage=reset HEAD'
    'rum=rebase master@{u}'
)

function Add-Item {
    param($Id, $Default, $Emoji, $Label, $Description, $Parts, [switch]$NeedsAdmin, $Alternative = '')
    $parsed = @(foreach ($part in $Parts) {
            $f = @($part -split '\|' | ForEach-Object { $_.Trim() })
            [pscustomobject]@{ Scoop = $f[0]; Winget = $f[1]; Command = $f[2]; Name = $f[3] }
        })
    [void]$script:Items.Add([pscustomobject]@{
            Id = $Id; Default = [bool]$Default; Chosen = [bool]$Default
            Emoji = [char]::ConvertFromUtf32($Emoji); Label = $Label; Description = $Description
            Parts = $parsed; NeedsAdmin = [bool]$NeedsAdmin; Alternative = $Alternative
            Section = $script:Section; Unavailable = ''; Present = $false; Copy = ''
            Status = ''; Reason = ''; Kind = ''; Log = ''
        })
}

function Get-SetupItem {
    param($Id)
    foreach ($item in $script:Items) { if ($item.Id -eq $Id) { return $item } }
}

function Set-Unavailable {
    param($Id, $Reason)
    $item = Get-SetupItem $Id
    if ($item) { $item.Unavailable = $Reason; $item.Chosen = $false }
}

# ---------------------------------------------------------------------------
# Looks
# ---------------------------------------------------------------------------
function Initialize-Looks {
    # The older Windows console can't draw emoji. Windows Terminal and VS Code can.
    $script:Emoji = (-not $NoEmoji) -and ($env:WT_SESSION -or $env:TERM_PROGRAM -eq 'vscode' -or -not $script:OnWindows)
    $script:Bold = "$Esc[1m"; $script:Dim = "$Esc[2m"; $script:Reset = "$Esc[0m"
    $script:Green = "$Esc[32m"; $script:Yellow = "$Esc[33m"; $script:Cyan = "$Esc[36m"
    if ($script:Emoji) {
        $u = { param($code) [char]::ConvertFromUtf32($code) }
        $script:IconOk = & $u 0x2705; $script:IconBad = & $u 0x274C; $script:IconSame = & $u 0x1F44C
        $script:IconStop = & $u 0x270B; $script:IconLock = & $u 0x1F512; $script:IconWarn = (& $u 0x26A0) + (& $u 0xFE0F) + ' '
        $script:Rocket = (& $u 0x1F680) + ' '; $script:Party = (& $u 0x1F389) + ' '; $script:Wave = (& $u 0x1F44B) + ' '
        $script:LogIcon = (& $u 0x1F4DC) + ' '; $script:Todo = (& $u 0x1F4DD) + ' '; $script:Clock = (& $u 0x23F3) + ' '
        $script:Detective = (& $u 0x1F50D) + ' '
        $script:BarFull = & $u 0x2588; $script:BarEmpty = & $u 0x2591; $script:Rule = & $u 0x2500
        $script:Pointer = & $u 0x276F; $script:BoxOn = & $u 0x25C9; $script:BoxOff = & $u 0x25CB; $script:BoxNo = & $u 0xB7
        $script:Spinner = @(0x280B, 0x2819, 0x2839, 0x2838, 0x283C, 0x2834, 0x2826, 0x2827, 0x2807, 0x280F | ForEach-Object { & $u $_ })
    } else {
        $script:IconOk = '[ok]'; $script:IconBad = '[x]'; $script:IconSame = '[=]'; $script:IconStop = '[-]'
        $script:IconLock = '[!]'; $script:IconWarn = '[!]'
        $script:Rocket = ''; $script:Party = ''; $script:Wave = ''; $script:LogIcon = ''; $script:Todo = ''; $script:Clock = ''; $script:Detective = ''
        $script:BarFull = '#'; $script:BarEmpty = '-'; $script:Rule = '-'
        $script:Pointer = '>'; $script:BoxOn = '[x]'; $script:BoxOff = '[ ]'; $script:BoxNo = ' - '
        $script:Spinner = @('|', '/', '-', '\')
    }
}

function Get-Title {
    param($Item)
    if ($script:Emoji) { "$($Item.Emoji) $($Item.Label)" } else { $Item.Label }
}

function Stop-Setup {
    param($Message)
    throw (New-Object System.OperationCanceledException $Message)
}

function Enter-Screen {
    if ($script:FullScreen) { return }
    [Console]::TreatControlCAsInput = $true
    [Console]::Out.Write("$Esc[?1049h$Esc[?25l$Esc[?7l$Esc[2J$Esc[H")
    $script:FullScreen = $true
}

function Exit-Screen {
    if (-not $script:FullScreen) { return }
    [Console]::Out.Write("$Esc[?7h$Esc[?25h$Esc[?1049l")
    [Console]::TreatControlCAsInput = $false
    $script:FullScreen = $false
}

function Show-Frame {
    param([string[]]$Lines)
    $count = [Math]::Min($Lines.Count, $script:Rows)
    $text = New-Object System.Text.StringBuilder
    [void]$text.Append("$Esc[H")
    for ($i = 0; $i -lt $count; $i++) {
        if ($i) { [void]$text.Append("`r`n") }
        [void]$text.Append($Lines[$i]).Append("$($script:Reset)$Esc[K")
    }
    [void]$text.Append("$Esc[J")
    [Console]::Out.Write($text.ToString())
}

function Update-WindowSize {
    $script:Rows = 24; $script:Cols = 80
    try {
        if ([Console]::WindowHeight -gt 0) { $script:Rows = [Console]::WindowHeight }
        if ([Console]::WindowWidth -gt 0) { $script:Cols = [Console]::WindowWidth }
    } catch { $script:Rows = 24 }
}

# ---------------------------------------------------------------------------
# What does this PC allow?
# ---------------------------------------------------------------------------
function Get-RegistryValue {
    param($Path, $Name)
    try { (Get-ItemProperty -Path $Path -Name $Name -ErrorAction Stop).$Name } catch { $null }
}

function Test-Url {
    param($Url)
    try {
        $null = Invoke-WebRequest -Uri $Url -Method Head -UseBasicParsing -TimeoutSec 15 -ErrorAction Stop
        $true
    } catch {
        # Any HTTP answer except a proxy refusal means the site is reachable.
        $response = $_.Exception.Response
        if (-not $response) { return $false }
        (403, 407) -notcontains [int]$response.StatusCode
    }
}

function Initialize-Network {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    try { [Net.WebRequest]::DefaultWebProxy.Credentials = [Net.CredentialCache]::DefaultNetworkCredentials }
    catch { Write-Verbose 'No system proxy' }
}

function Get-PcFacts {
    $facts = @{
        Elevated = $false; ElevationIsNormal = $false; InAdminGroup = $false; UacRefuses = $false
        PolicyLocked = ''; PolicyAllowsScripts = $true; AppControl = ''
        Winget = $false; WingetBlocked = $false; ScoopReachable = $false; WingetReachable = $false
        Virtualization = $true; WslInstalled = $false
    }
    if (-not $script:OnWindows) { $facts.ScoopReachable = $true; return $facts }

    # Admin rights. A non-elevated admin still has the Administrators SID listed.
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal $identity
    $facts.Elevated = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    try { $facts.InAdminGroup = $facts.Elevated -or [bool]((& whoami.exe /groups) -match 'S-1-5-32-544(\s|$)') }
    catch { $facts.InAdminGroup = $facts.Elevated }
    $uac = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
    $facts.UacRefuses = (Get-RegistryValue $uac 'ConsentPromptBehaviorUser') -eq 0
    # With UAC off, or on the built-in Administrator account, every window is elevated.
    $facts.ElevationIsNormal = ((Get-RegistryValue $uac 'EnableLUA') -eq 0) -or ("$($identity.User)" -match '-500$')

    # Script policy
    foreach ($entry in Get-ExecutionPolicy -List) {
        if ("$($entry.Scope)" -match 'Policy$' -and "$($entry.ExecutionPolicy)" -ne 'Undefined' -and -not $facts.PolicyLocked) {
            $facts.PolicyLocked = "$($entry.ExecutionPolicy)"
        }
    }
    if ($facts.PolicyLocked) {
        $facts.PolicyAllowsScripts = ('RemoteSigned', 'Unrestricted', 'Bypass') -contains $facts.PolicyLocked
    }

    # Application control. Having a policy doesn't mean our apps are blocked, so
    # this is only a warning; the Scoop step finds out for real.
    try {
        [xml]$policy = Get-AppLockerPolicy -Effective -Xml -ErrorAction Stop
        if (@($policy.AppLockerPolicy.RuleCollection | Where-Object { $_.Type -eq 'Exe' -and $_.EnforcementMode -eq 'Enabled' }).Count) { $facts.AppControl = 'AppLocker' }
    } catch { Write-Verbose 'AppLocker not readable' }
    try {
        $guard = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop
        if ($guard.UsermodeCodeIntegrityPolicyEnforcementStatus -eq 2) { $facts.AppControl = 'Windows App Control' }
    } catch { Write-Verbose 'Device Guard not readable' }

    # Installers and network
    $facts.WingetBlocked = (Get-RegistryValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppInstaller' 'EnableAppInstaller') -eq 0
    $facts.Winget = [bool](Get-Command winget -CommandType Application -ErrorAction SilentlyContinue) -and -not $facts.WingetBlocked
    $facts.ScoopReachable = (Test-Url 'https://raw.githubusercontent.com/ScoopInstaller/Install/master/install.ps1') -and (Test-Url 'https://github.com')
    if ($facts.Winget) { $facts.WingetReachable = Test-Url 'https://cdn.winget.microsoft.com/cache/source2.msix' }

    # Docker and WSL
    $facts.WslInstalled = Test-Path (Join-Path $env:ProgramFiles 'WSL\wsl.exe')
    try {
        $facts.Virtualization = [bool]((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).HypervisorPresent) -or
        [bool](@(Get-CimInstance Win32_Processor -ErrorAction Stop)[0].VirtualizationFirmwareEnabled)
    } catch { $facts.Virtualization = $true }
    $facts
}

# Turns facts into decisions: which installer to use and what to grey out.
# Kept free of system calls so it can be tested with made-up facts.
function Set-Plan {
    param($Facts)
    $script:CanElevate = [bool]$Facts.InAdminGroup
    if ($Admin) { $script:CanElevate = $true }
    if ($NoAdmin) { $script:CanElevate = $false }

    $script:Backend = 'none'
    if ($Facts.ScoopReachable) { $script:Backend = 'scoop' }
    elseif ($Facts.WingetReachable) { $script:Backend = 'winget' }

    foreach ($item in $script:Items) {
        if ($item.Unavailable -or $item.Present) { continue }
        $why = ''
        if ($item.NeedsAdmin) {
            if (-not $script:CanElevate) {
                $why = 'needs admin'
                if ($Facts.UacRefuses) { $why = 'needs admin, and this PC refuses admin prompts' }
            } elseif ($item.Id -eq 'docker' -and -not $Facts.Winget) {
                $why = 'needs winget, which is missing or blocked'
            } elseif (-not $Facts.Virtualization) {
                $item.Description = 'virtualization looks switched off in the BIOS'
                $item.Default = $false; $item.Chosen = $false
            }
        } elseif ($script:Backend -eq 'none' -and $item.Parts.Count) {
            $why = 'no installer works on this PC'
        } elseif ($script:Backend -eq 'winget' -and @($item.Parts | Where-Object { -not $_.Winget }).Count) {
            $why = 'only available through Scoop, which is blocked here'
        }
        if ($why) {
            $item.Reason = $why
            if ($item.Alternative) { $why = "$why; $($item.Alternative)" }
            Set-Unavailable $item.Id $why
        }
    }
}

function Write-Fact {
    param($Good, $Text)
    if ($Good) { Write-Host "  $($script:IconOk) $Text" } else { Write-Host "  $($script:IconLock) $Text" -ForegroundColor Yellow }
}

function Show-Report {
    param($Facts)
    Write-Host ''
    if ($Admin) { Write-Fact $true 'Admin: yes, because you passed -Admin. Windows will ask when it is needed.' }
    elseif ($NoAdmin) { Write-Fact $true 'Admin: off, because you passed -NoAdmin.' }
    elseif ($script:CanElevate) { Write-Fact $true 'Admin: yes. Windows will ask when it is needed.' }
    else { Write-Fact $false 'Admin: no. Most things still work. If you can get admin another way, re-run with -Admin.' }
    if ($Admin -and -not $Facts.InAdminGroup -and $script:OnWindows) {
        Write-Fact $false "Your account isn't an administrator, so Windows will ask for someone else's admin password."
    }

    if (-not $Facts.PolicyLocked) { Write-Fact $true 'PowerShell scripts: allowed' }
    else { Write-Fact $true "PowerShell scripts: allowed by company policy ($($Facts.PolicyLocked))" }

    if ($Facts.AppControl) { Write-Fact $false "$($Facts.AppControl) is on. Some apps may be blocked; the script tests this early on." }

    switch ($script:Backend) {
        'scoop' { Write-Fact $true 'Installer: Scoop (your user folder, no admin)' }
        'winget' { Write-Fact $false 'Installer: winget, because Scoop is blocked. Fewer items are available.' }
        default { Write-Fact $false 'Installer: neither Scoop nor winget is reachable. Check the network, VPN or proxy.' }
    }
    Write-Host ''
}

# ---------------------------------------------------------------------------
# Checklist screen
# ---------------------------------------------------------------------------
function Show-Checklist {
    param($Cursor)
    Update-WindowSize
    $lines = New-Object System.Collections.ArrayList
    $last = ''; $cursorRow = 0; $count = 0
    for ($i = 0; $i -lt $script:Items.Count; $i++) {
        $item = $script:Items[$i]
        if ($item.Section -ne $last) {
            $last = $item.Section
            [void]$lines.Add("  $($script:Bold)$($script:Cyan)$last$($script:Reset)")
        }
        $note = $item.Description
        if ($item.Unavailable) { $box = "$($script:Dim)$($script:BoxNo)"; $note = $item.Unavailable }
        else {
            if ($item.Copy) { $note = "$note $($script:Reset)$($script:Yellow)(other copy: $($item.Copy))" }
            elseif ($item.Present) { $note = "$note $($script:Green)(already here)" }
            if ($item.Chosen) { $box = "$($script:Green)$($script:BoxOn)$($script:Reset)"; $count++ } else { $box = $script:BoxOff }
        }
        $label = $item.Label.PadRight(20)
        if ($script:Emoji) { $label = "$($item.Emoji) $label" }
        if ($i -eq $Cursor) {
            $cursorRow = $lines.Count
            [void]$lines.Add(" $($script:Yellow)$($script:Pointer)$($script:Reset) $box $($script:Bold)$label$($script:Reset) $($script:Dim)$note")
        } else {
            [void]$lines.Add("   $box $label $($script:Dim)$note")
        }
    }

    $view = [Math]::Max(1, $script:Rows - 5)
    $top = [Math]::Max(0, [Math]::Min($cursorRow - [Math]::Floor($view / 2), $lines.Count - $view))
    $frame = @(
        " $($script:Bold)$($script:Rocket)What should this PC have?$($script:Reset)  $($script:Dim)$count selected"
        " $($script:Dim)$(if ($script:Cols -ge 78) { 'up/down move   space toggle   a all   n none   d defaults   enter go   q quit' } else { 'space toggle  enter go  q quit' })"
    )
    if ($top -gt 0) { $frame += "   $($script:Dim)... more above" } else { $frame += '' }
    for ($i = $top; $i -lt [Math]::Min($top + $view, $lines.Count); $i++) { $frame += $lines[$i] }
    if ($top + $view -lt $lines.Count) { $frame += "   $($script:Dim)... more below" }
    Show-Frame $frame
}

function Set-AllItems {
    param($Mode)
    foreach ($item in $script:Items) {
        if ($item.Unavailable) { continue }
        switch ($Mode) { 'all' { $item.Chosen = $true } 'none' { $item.Chosen = $false } 'default' { $item.Chosen = $item.Default } }
    }
}

function Test-CtrlC {
    param($Key)
    $Key.Key -eq [ConsoleKey]::C -and ($Key.Modifiers -band [ConsoleModifiers]::Control)
}

# Returns $false if the user quits.
function Read-Checklist {
    $cursor = 0; $n = $script:Items.Count
    Enter-Screen
    try {
        while ($true) {
            Show-Checklist $cursor
            # Draws again if the window changes size while waiting.
            $size = "$($script:Rows) $($script:Cols)"
            while (-not [Console]::KeyAvailable -and "$($script:Rows) $($script:Cols)" -eq $size) { Start-Sleep -Milliseconds 50; Update-WindowSize }
            if (-not [Console]::KeyAvailable) { continue }
            $key = [Console]::ReadKey($true)
            if (Test-CtrlC $key) { return $false }
            if ($key.Key -eq [ConsoleKey]::Enter) { return $true }
            if ($key.Key -eq [ConsoleKey]::UpArrow -or $key.KeyChar -eq 'k') { $cursor = ($cursor + $n - 1) % $n }
            elseif ($key.Key -eq [ConsoleKey]::DownArrow -or $key.KeyChar -eq 'j') { $cursor = ($cursor + 1) % $n }
            elseif ($key.KeyChar -eq ' ') { if (-not $script:Items[$cursor].Unavailable) { $script:Items[$cursor].Chosen = -not $script:Items[$cursor].Chosen } }
            elseif ($key.KeyChar -eq 'a') { Set-AllItems 'all' }
            elseif ($key.KeyChar -eq 'n') { Set-AllItems 'none' }
            elseif ($key.KeyChar -eq 'd') { Set-AllItems 'default' }
            elseif ($key.KeyChar -eq 'q') { return $false }
        }
    } finally { Exit-Screen }
}

# ---------------------------------------------------------------------------
# Is it already installed?
# ---------------------------------------------------------------------------
function Get-ScoopRoot {
    if ($env:SCOOP) { return $env:SCOOP }
    # A custom folder chosen when Scoop was installed is only recorded here.
    $config = if ($env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME } else { Join-Path $HOME '.config' }
    $file = Join-Path $config 'scoop/config.json'
    if (Test-Path $file) {
        try { $root = (Get-Content -Raw $file | ConvertFrom-Json).root_path } catch { $root = '' }
        if ($root) { return $root }
    }
    Join-Path $HOME 'scoop'
}

function Get-InstalledNames {
    if (-not $script:OnWindows) { return @() }
    $keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $names = @(Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue | ForEach-Object { $_.DisplayName })
    try { $names += @(Get-AppxPackage -ErrorAction Stop | ForEach-Object { ($_.Name -split '\.')[-1] }) }
    catch { Write-Verbose 'Store apps not readable' }
    @($names | Where-Object { $_ })
}

function Test-ScoopApp {
    param($Package)
    if (-not $Package) { return $false }
    Test-Path (Join-Path (Get-ScoopRoot) "apps/$(($Package -split '/')[-1])/current")
}

# Says where a copy from outside Scoop is, or '' if there isn't one.
function Get-OtherCopy {
    param($Part)
    if (Test-ScoopApp $Part.Scoop) { return '' }
    if ($Part.Command) {
        $found = @(Get-Command $Part.Command -CommandType Application -ErrorAction SilentlyContinue)
        if ($found.Count) {
            if ($found[0].Source -match '[\\/](npm|node_modules|fnm_multishells)[\\/]') { return 'installed with npm' }
            return $found[0].Source
        }
    }
    if ($Part.Name) { return "$(@($script:InstalledNames | Where-Object { $_ -like $Part.Name })[0])" }
    ''
}

function Test-Part {
    param($Part)
    (Test-ScoopApp $Part.Scoop) -or [bool](Get-OtherCopy $Part)
}

# Fills in Present and Copy, and unchecks items that came from somewhere else.
function Find-Installed {
    foreach ($item in $script:Items) {
        $item.Present = [bool](Test-Present $item)
        if (-not $item.Present) { continue }
        # Stays checked, so the parts from Scoop keep getting upgrades.
        if (@($item.Parts | Where-Object { Test-ScoopApp $_.Scoop }).Count) { continue }
        $item.Copy = "$(@($item.Parts | ForEach-Object { Get-OtherCopy $_ } | Where-Object { $_ })[0])"
        # Git stays checked: it uses the copy that's there and adds the aliases.
        if ($item.Copy -and $item.Id -ne 'git') { $item.Default = $false; $item.Chosen = $false }
    }
}

function Show-Copies {
    $copies = @($script:Items | Where-Object { $_.Copy })
    if (-not $copies.Count) { return }
    Write-Host ''
    Write-Host "$($script:Detective)Already installed another way. This script won't add a second copy:"
    foreach ($item in $copies) {
        $what = if ($item.Chosen) { 'only its extra setup will run' } else { 'left unchecked' }
        Write-Host "  - $($item.Label) ($($item.Copy)): $what"
    }
}

function Test-Present {
    param($Item)
    if ($Item.Id -eq 'wsl') { return $false }   # WSL alone doesn't mean Ubuntu is there
    if (-not $Item.Parts.Count) { return $false }
    foreach ($part in $Item.Parts) { if (-not (Test-Part $part)) { return $false } }
    $true
}

# ---------------------------------------------------------------------------
# Worker: runs one item in a background PowerShell, writing to a log
# ---------------------------------------------------------------------------
# Picks up PATH and settings written by installs that ran before this one.
function Sync-Environment {
    if (-not $script:OnWindows) { return }
    $user = [Environment]::GetEnvironmentVariables('User')
    foreach ($name in @($user.Keys)) {
        if (('PATH', 'TEMP', 'TMP', 'PSModulePath') -notcontains $name) { Set-Item -Path "Env:$name" -Value $user[$name] }
    }
    $paths = @([Environment]::GetEnvironmentVariable('Path', 'User'), [Environment]::GetEnvironmentVariable('Path', 'Machine'), $env:Path) -join ';' -split ';'
    $env:Path = @($paths | Where-Object { $_ } | Select-Object -Unique) -join ';'
}

function Invoke-Tool {
    param($Command, [string[]]$Arguments, [switch]$AllowFailure)
    $script:Changed = $true
    if ($script:State.DryRun) { Write-Host "would run: $Command $($Arguments -join ' ')"; return }
    Write-Host "> $Command $($Arguments -join ' ')"
    # Windows PowerShell treats anything a program prints to stderr as an error,
    # so errors can't be fatal while it runs. The exit code decides.
    $ErrorActionPreference = 'Continue'
    $global:LASTEXITCODE = 0
    & $Command @Arguments 2>&1 | ForEach-Object { Write-Host "$_" }
    if ($LASTEXITCODE -ne 0 -and -not $AllowFailure) { throw "$Command failed with exit code $LASTEXITCODE" }
}

# Runs a tool and returns its output lines, without changing anything.
function Get-ToolOutput {
    param($Command, [string[]]$Arguments)
    if (-not (Get-Command $Command -ErrorAction SilentlyContinue)) { return @() }
    $ErrorActionPreference = 'SilentlyContinue'
    @(& $Command @Arguments 2>$null | ForEach-Object { "$_" })
}

# True if any line a tool prints matches. The inner @() matters: without it, one
# line that doesn't match would count as a result.
function Test-ToolOutput {
    param($Command, [string[]]$Arguments, $Pattern)
    @(@(Get-ToolOutput $Command $Arguments) -match $Pattern).Count -gt 0
}

function Get-ScoopVersion {
    param($Package)
    try { (Get-Content -Raw (Join-Path (Get-ScoopRoot) "apps/$(($Package -split '/')[-1])/current/manifest.json") -ErrorAction Stop | ConvertFrom-Json).version } catch { '' }
}

function Update-ScoopApp {
    param($Package)
    $changedBefore = $script:Changed
    $before = Get-ScoopVersion $Package
    # Scoop leaves an app alone, and says so, if it is open right now.
    Invoke-Tool 'scoop' @('update', ($Package -split '/')[-1]) -AllowFailure
    if (-not $script:State.DryRun -and ($LASTEXITCODE -ne 0 -or -not (Test-ScoopApp $Package))) { throw "Scoop could not update $Package" }
    if (-not $script:State.DryRun -and (Get-ScoopVersion $Package) -eq $before) { $script:Changed = $changedBefore }
}

function Install-Part {
    param($Part)
    $name = if ($Part.Scoop) { $Part.Scoop } else { $Part.Winget }
    if (Test-ScoopApp $Part.Scoop) { Update-ScoopApp $Part.Scoop; return }
    if (Test-Part $Part) { Write-Host "$name is already here from outside Scoop, so it's left alone"; return }
    if ($script:State.Backend -eq 'winget') {
        $id, $extra = $Part.Winget -split '\s+'
        $arguments = @('install', '--id', $id, '--exact', '--silent', '--disable-interactivity', '--accept-package-agreements', '--accept-source-agreements')
        if ($extra) { $arguments += $extra }
        Invoke-Tool 'winget' $arguments
    } else {
        $bucket = ($Part.Scoop -split '/')[0]
        if (-not (Test-Path (Join-Path (Get-ScoopRoot) "buckets/$bucket"))) { Invoke-Tool 'scoop' @('bucket', 'add', $bucket) }
        # Scoop can exit 0 after a failed install, so check the result instead.
        Invoke-Tool 'scoop' @('install', $Part.Scoop) -AllowFailure
        if (-not $script:State.DryRun -and -not (Test-ScoopApp $Part.Scoop)) { throw "Scoop could not install $($Part.Scoop)" }
    }
    Sync-Environment
}

function Set-GitConfig {
    param($Key, $Value, [switch]$IfEmpty)
    $current = (Get-ToolOutput 'git' @('config', '--global', '--get', $Key)) -join "`n"
    if ($current -ceq $Value -or ($IfEmpty -and $current)) { return }
    Invoke-Tool 'git' @('config', '--global', $Key, $Value)
}

function Install-Scoop {
    $scoop = Get-Command scoop -ErrorAction SilentlyContinue
    if ($scoop) { Write-Host 'Scoop is already installed' }
    elseif ($script:State.DryRun) { $script:Changed = $true; Write-Host 'would install Scoop into your user folder' }
    else {
        $script:Changed = $true
        $installer = Join-Path $script:State.TempDir 'scoop-install.ps1'
        Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/ScoopInstaller/Install/master/install.ps1' -UseBasicParsing -OutFile $installer
        $ErrorActionPreference = 'Continue'
        if ($script:State.ScoopAsAdmin) { & $installer -RunAsAdmin } else { & $installer }
        $ErrorActionPreference = 'Stop'
        Sync-Environment
        if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) { throw 'Scoop did not install' }
    }

    # 7zip is needed to unpack most apps, and is a real test of whether this PC
    # lets programs run from your user folder.
    if (-not (Test-ScoopApp 'main/7zip')) { Invoke-Tool 'scoop' @('install', 'main/7zip') -AllowFailure }
    if (-not $script:State.DryRun) {
        if (-not (Test-ScoopApp 'main/7zip')) { throw 'Scoop could not install 7zip, which it needs for everything else' }
        $probe = Join-Path (Get-ScoopRoot) 'shims\7z.exe'
        try { $null = & $probe i 2>&1; $ran = ($LASTEXITCODE -eq 0) } catch { $ran = $false; Write-Host "$_" }
        if (-not $ran) { throw 'USER-FOLDER-BLOCKED: this PC does not let programs run from your user folder' }
    }

    # Scoop needs git to add its other app lists.
    if (-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) {
        Invoke-Tool 'scoop' @('install', 'main/git') -AllowFailure
        Sync-Environment
    }
    if (-not (Test-Path (Join-Path (Get-ScoopRoot) 'buckets/extras'))) { Invoke-Tool 'scoop' @('bucket', 'add', 'extras') }

    # Refresh the app lists, so everything after this gets the latest version.
    Invoke-Tool 'scoop' @('update') -AllowFailure
}

$script:BlockStart = '# >>> machine-setup >>>'
$script:BlockEnd = '# <<< machine-setup <<<'

# Windows PowerShell profiles are often saved in the PC's older text encoding.
# Reading those as UTF-8 would destroy accented letters.
function Read-TextFile {
    param($Path)
    $bytes = [IO.File]::ReadAllBytes($Path)
    foreach ($encoding in (New-Object Text.UTF8Encoding $false, $true), $null) {
        if (-not $encoding) {
            if ($PSVersionTable.PSVersion.Major -ge 6) { [Text.Encoding]::RegisterProvider([Text.CodePagesEncodingProvider]::Instance) }
            $encoding = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.ANSICodePage)
        }
        $reader = New-Object IO.StreamReader (New-Object IO.MemoryStream (, $bytes)), $encoding, $true
        try { return $reader.ReadToEnd() } catch { Write-Verbose 'Not UTF-8' } finally { $reader.Dispose() }
    }
    throw "Couldn't read $Path"
}

# Puts Text in our marked block in a file and leaves every other line as it is.
function Set-Block {
    param($Path, $Text)
    $old = ''
    if (Test-Path $Path) { $old = Read-TextFile $Path }
    # Stops if the markers don't pair up, instead of guessing which lines are ours.
    $marks = @([regex]::Matches($old, "$([regex]::Escape($script:BlockStart))|$([regex]::Escape($script:BlockEnd))") | ForEach-Object { $_.Value })
    $paired = $marks.Count % 2 -eq 0
    for ($i = 0; $i -lt $marks.Count; $i++) { if ($marks[$i] -ne ($script:BlockStart, $script:BlockEnd)[$i % 2]) { $paired = $false } }
    if (-not $paired) { throw "The '$($script:BlockStart)' and '$($script:BlockEnd)' lines in $Path don't pair up. Fix that by hand, then re-run. Nothing was changed." }
    $pattern = '(?s)\r?\n?' + [regex]::Escape($script:BlockStart) + '.*?' + [regex]::Escape($script:BlockEnd) + '\r?\n?'
    $kept = [regex]::Replace($old, $pattern, "`r`n").TrimEnd()
    $block = (@($script:BlockStart) + ($Text -split '\r?\n') + @($script:BlockEnd)) -join "`r`n"
    $new = if ($kept) { "$kept`r`n`r`n$block`r`n" } else { "$block`r`n" }
    if ($new -ceq $old) { Write-Host "$Path is already up to date"; return }
    $script:Changed = $true
    if ($script:State.DryRun) { Write-Host "would update the machine-setup block in $Path"; return }
    $null = New-Item -ItemType Directory -Force -Path (Split-Path $Path)
    # With a byte order mark, so Windows PowerShell reads any non-English text correctly.
    [IO.File]::WriteAllText($Path, $new, (New-Object Text.UTF8Encoding $true))
    Write-Host "Updated $Path"
}

# Every line checks that the tool exists, so re-running with fewer boxes ticked
# never breaks the others.
$script:ProfileText = @'
if ((Get-Command zed -ErrorAction SilentlyContinue) -and -not $env:EDITOR) { $env:EDITOR = 'zed --wait' }
if (Get-Command fnm -ErrorAction SilentlyContinue) { fnm env --use-on-cd --shell powershell | Out-String | Invoke-Expression }
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    $theme = 'robbyrussell'
    if ($env:POSH_THEMES_PATH -and (Test-Path "$env:POSH_THEMES_PATH\robbyrussell.omp.json")) { $theme = "$env:POSH_THEMES_PATH\robbyrussell.omp.json" }
    oh-my-posh init pwsh --config $theme | Invoke-Expression
    Remove-Variable theme
}
'@

# Gives Zed the JetBrains shortcuts, unless a keymap was already chosen.
function Set-ZedKeymap {
    param($Path)
    $setting = '"base_keymap": "JetBrains"'
    $old = ''
    if (Test-Path $Path) { $old = [IO.File]::ReadAllText($Path) }
    if ($old -match '(?m)^[^/\r\n]*"base_keymap"') { Write-Host 'Zed already has a keymap chosen, leaving it alone'; return }
    if ($old.Trim()) {
        # The file can contain comments, so add a line instead of parsing it.
        $start = [regex]'(?m)^[ \t]*\{'
        if (-not $start.IsMatch($old)) { throw "Couldn't read $Path. Add $setting to it by hand." }
        $new = $start.Replace($old, "{`r`n  $setting,", 1)
    } else { $new = "{`r`n  $setting`r`n}`r`n" }
    $script:Changed = $true
    if ($script:State.DryRun) { Write-Host "would set $setting in $Path"; return }
    $null = New-Item -ItemType Directory -Force -Path (Split-Path $Path)
    [IO.File]::WriteAllText($Path, $new)
    Write-Host 'Zed now uses the JetBrains shortcuts'
}

function Save-WebFile { param($Uri, $Path) Invoke-WebRequest -Uri $Uri -UseBasicParsing -OutFile $Path -ErrorAction Stop }

# pyenv's last release lists nothing newer than Python 3.10, and its own "pyenv
# update" crashes on current Windows. The project keeps a newer list online.
function Update-PythonList {
    $current = Join-Path $env:PYENV '.versions_cache.xml'
    $new = Join-Path $script:State.TempDir 'python-versions.xml'
    try {
        Write-Host "Getting pyenv's newest list of Python versions"
        Save-WebFile 'https://raw.githubusercontent.com/pyenv-win/pyenv-win/master/pyenv-win/.versions_cache.xml' $new
        if (@(([xml][IO.File]::ReadAllText($new)).versions.version).Count -lt 500) { throw 'the list looks incomplete' }
        Copy-Item $new $current -Force
    } catch { Write-Host "Warning: couldn't get the newest list, so this may be an old Python. $($_.Exception.Message)" }
}

function Invoke-PostInstall {
    param($Id)
    $dry = $script:State.DryRun
    switch ($Id) {
        'scoop' { Install-Scoop }
        'zed' { Set-ZedKeymap (Join-Path ([Environment]::GetFolderPath('ApplicationData')) 'Zed/settings.json') }
        'git' {
            foreach ($pair in $script:GitAliases) {
                $at = $pair.IndexOf('=')
                Set-GitConfig "alias.$($pair.Substring(0, $at))" $pair.Substring($at + 1)
            }
            Set-GitConfig 'init.defaultBranch' 'main' -IfEmpty
            Set-GitConfig 'push.autoSetupRemote' 'true' -IfEmpty
            Set-GitConfig 'rebase.autosquash' 'true' -IfEmpty
            Set-GitConfig 'credential.helper' 'manager' -IfEmpty
            if ($script:State.GitName) { Set-GitConfig 'user.name' $script:State.GitName -IfEmpty }
            if ($script:State.GitEmail) { Set-GitConfig 'user.email' $script:State.GitEmail -IfEmpty }
            $zed = [bool](Get-Command zed -CommandType Application -ErrorAction SilentlyContinue) -or ($dry -and $script:State.ZedChosen)
            if ($zed) { Set-GitConfig 'core.editor' 'zed --wait' -IfEmpty }
        }
        'node' {
            if (Test-ToolOutput 'fnm' @('list') 'v\d+\.') { Write-Host 'fnm already has a Node version, leaving it alone'; return }
            Invoke-Tool 'fnm' @('install', '--lts')
            Invoke-Tool 'fnm' @('default', 'lts-latest')
        }
        'python' {
            if (Test-ToolOutput 'pyenv' @('versions', '--bare') '^\s*3\.') { Write-Host 'pyenv already has a Python 3 version, leaving it alone'; return }
            if ($dry) { Invoke-Tool 'pyenv' @('install', '<latest Python 3>'); return }
            Update-PythonList
            $latest = Get-ToolOutput 'pyenv' @('install', '--list') | ForEach-Object { $_.Trim() } |
                Where-Object { $_ -match '^3\.\d+\.\d+$' } | Sort-Object { [version]$_ } | Select-Object -Last 1
            if (-not $latest) { throw 'pyenv could not list Python versions. It relies on VBScript, which some PCs turn off.' }
            Invoke-Tool 'pyenv' @('install', '--quiet', $latest) -AllowFailure
            if (-not $env:PYENV -or -not (Test-Path (Join-Path $env:PYENV "versions\$latest\python.exe"))) { throw "pyenv could not install Python $latest" }
            Invoke-Tool 'pyenv' @('global', $latest)
        }
        'rust' {
            if (Test-ToolOutput 'rustup' @('toolchain', 'list') '^(stable|beta|nightly|\d)') { Write-Host 'rustup already has a toolchain, leaving it alone'; return }
            Invoke-Tool 'rustup' @('default', 'stable')
        }
        'terraform' {
            if (Test-ToolOutput 'tenv' @('tf', 'list') '\d+\.\d+\.\d+') { Write-Host 'tenv already has a Terraform version, leaving it alone'; return }
            Invoke-Tool 'tenv' @('tf', 'install', 'latest')
            Invoke-Tool 'tenv' @('tf', 'use', 'latest')
        }
        'shellconfig' {
            if (-not $script:State.ProfileAllowed) { throw 'PROFILE-BLOCKED: company policy stops PowerShell from loading a profile' }
            # Documents is often redirected to OneDrive, so ask Windows where it is.
            $documents = [Environment]::GetFolderPath('MyDocuments')
            if (-not $documents) { $documents = $HOME }
            foreach ($folder in 'PowerShell', 'WindowsPowerShell') {
                Set-Block (Join-Path (Join-Path $documents $folder) 'Microsoft.PowerShell_profile.ps1') $script:ProfileText
            }
        }
        'demo_quick' { $script:Changed = $true; Write-Host 'Blink and you miss it'; Start-Sleep -Milliseconds 500 }
        'demo_noisy' { $script:Changed = $true; 1..120 | ForEach-Object { Write-Host "noisy line $_"; Start-Sleep -Milliseconds 20 } }
        'demo_wide' { $script:Changed = $true; 1..12 | ForEach-Object { Write-Host ("wide $_ " + ('a-very-long-path/' * 20)); Start-Sleep -Milliseconds 100 } }
        'demo_fail' { $script:Changed = $true; Write-Host 'Warming up'; Start-Sleep -Milliseconds 500; throw 'slipped on a banana peel' }
        'demo_slow' { $script:Changed = $true; 1..12 | ForEach-Object { Write-Host "step $_ of 12"; Start-Sleep -Milliseconds 500 } }
    }
}

function Invoke-Worker {
    $script:State = Get-Content -Raw -Path $StateFile | ConvertFrom-Json
    $resultFile = Join-Path $script:State.TempDir "$Worker.result"
    $result = 'fail'
    try {
        try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch { Write-Verbose 'No console' }
        $ErrorActionPreference = 'Stop'
        $ProgressPreference = 'SilentlyContinue'   # progress bars make downloads crawl in 5.1
        Initialize-Network
        Sync-Environment
        if ($script:State.Demo) { Initialize-DemoItems } else { Initialize-Items }
        $script:InstalledNames = Get-InstalledNames
        $script:Changed = $false
        $item = Get-SetupItem $Worker
        if ($item) { foreach ($part in $item.Parts) { Install-Part $part } }
        Invoke-PostInstall $Worker
        $result = if ($script:Changed) { 'ok' } else { 'same' }
    } catch {
        Write-Host "Error: $($_.Exception.Message)"
    }
    [IO.File]::WriteAllText($resultFile, $result)
}

# ---------------------------------------------------------------------------
# Admin-only items: one UAC prompt each, output sent to the same kind of log
# ---------------------------------------------------------------------------
function Get-ElevatedCommands {
    param($Id, $Facts)
    $commands = @()
    if ($Id -eq 'docker') {
        if (-not $Facts.WslInstalled) { $commands += "wsl.exe --install --no-distribution" }
        $commands += 'winget.exe install --id Docker.DockerDesktop --exact --silent --disable-interactivity --accept-package-agreements --accept-source-agreements'
    }
    if ($Id -eq 'wsl') { $commands += 'wsl.exe --install --distribution Ubuntu --no-launch' }
    $commands
}

function Start-Elevated {
    param($Item, $Facts)
    $quote = { param($s) "'" + ($s -replace "'", "''") + "'" }
    $log = & $quote $Item.Log
    $resultFile = & $quote (Join-Path $script:TempDir "$($Item.Id).result")
    $body = @(
        '$env:WSL_UTF8 = 1; $ok = $true'
        'try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch { }'
        "function Log { process { [IO.File]::AppendAllText($log, `"`$_``r``n`") } }"
    )
    if ($Item.Id -eq 'docker') {
        # Windows only sets up winget for accounts that have signed in, and the
        # admin account may not have. This is Microsoft's way to set it up.
        $body += 'if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) { try { Add-AppxPackage -RegisterByFamilyName -MainPackage Microsoft.DesktopAppInstaller_8wekyb3d8bbwe -ErrorAction Stop } catch { "$_" | Log } }'
        $body += "if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) { 'Error: WINGET-MISSING' | Log; [IO.File]::WriteAllText($resultFile, 'fail'); exit 1 }"
    }
    foreach ($command in Get-ElevatedCommands $Item.Id $Facts) {
        $body += "$(& $quote "> $command") | Log"
        # 3010 and 1641 mean "done, restart needed".
        $body += "try { & $command 2>&1 | Log; if (0, 3010, 1641 -notcontains `$LASTEXITCODE) { `"Error: exit code `$LASTEXITCODE`" | Log; `$ok = `$false } } catch { `"Error: `$(`$_.Exception.Message)`" | Log; `$ok = `$false }"
    }
    if ($Item.Id -eq 'docker') {
        # Lets your own account use Docker when someone else's password was used.
        $account = & $quote ([Security.Principal.WindowsIdentity]::GetCurrent().Name)
        $body += "if (`$ok) { net.exe localgroup docker-users $account /add 2>&1 | Out-Null }"
    }
    $body += "[IO.File]::WriteAllText($resultFile, `$(if (`$ok) { 'ok' } else { 'fail' }))"
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($body -join "`n"))
    Start-Process -FilePath $script:PowerShellExe -Verb RunAs -WindowStyle Hidden -PassThru -ArgumentList "-NoProfile -EncodedCommand $encoded"
}

# ---------------------------------------------------------------------------
# Running the queue
# ---------------------------------------------------------------------------
function Start-SetupItem {
    param($Item, $Facts)
    if ($Item.NeedsAdmin -and -not $DryRun -and -not $Item.Present) { return Start-Elevated $Item $Facts }
    if ($Item.NeedsAdmin -and $DryRun) {
        Get-ElevatedCommands $Item.Id $Facts | ForEach-Object { "would run as admin: $_" } | Set-Content -Path $Item.Log -Encoding UTF8
        [IO.File]::WriteAllText((Join-Path $script:TempDir "$($Item.Id).result"), 'ok')
        return $null
    }
    $start = @{
        FilePath = $script:PowerShellExe; PassThru = $true
        RedirectStandardOutput = $Item.Log; RedirectStandardError = "$($Item.Log).err"
        ArgumentList = "-NoProfile -NonInteractive -File `"$($script:WorkerFile)`" -Worker $($Item.Id) -StateFile `"$($script:StatePath)`""
    }
    if ($script:OnWindows) { $start.WindowStyle = 'Hidden' }
    Start-Process @start
}

# Reads a log that another process is still writing to.
function Read-Log {
    param($Path, [long]$From = -24000)
    try {
        $stream = New-Object IO.FileStream $Path, ([IO.FileMode]::Open), ([IO.FileAccess]::Read), ([IO.FileShare]'ReadWrite,Delete')
        try {
            if ($From -lt 0) { $From = [Math]::Max(0, $stream.Length + $From) }
            [void]$stream.Seek($From, [IO.SeekOrigin]::Begin)
            $bytes = New-Object byte[] ([int]($stream.Length - $From))
            $read = $stream.Read($bytes, 0, $bytes.Length)
            $script:LogPosition = $From + $read
            [Text.Encoding]::UTF8.GetString($bytes, 0, $read)
        } finally { $stream.Dispose() }
    } catch { '' }
}

# Last N lines, keeping only what a terminal would show after a redraw.
function Get-LogTail {
    param($Path, $Count)
    $text = (Read-Log $Path) -replace "$Esc\[[0-9;?]*[A-Za-z]", '' -replace "$Esc\][^\a]*\a", '' -replace "`t", '  '
    $lines = foreach ($line in $text -split '\r*\n') {
        $line = ($line -split '\r')[-1] -replace '[\x00-\x1F\x7F]', ''
        if ($line.Trim()) { $line }
    }
    @($lines | Select-Object -Last $Count)
}

function Get-Bar {
    param($Done, $Total)
    $cells = [Math]::Max(4, $script:Cols - 52)
    $filled = [Math]::Floor($Done * $cells / $Total)
    $colours = 39, 38, 44, 43, 49, 48, 84, 83, 119, 118
    $bar = ''
    for ($c = 0; $c -lt $cells; $c++) {
        if ($c -lt $filled) { $bar += "$Esc[38;5;$($colours[[Math]::Floor($c * 10 / $cells)])m$($script:BarFull)" }
        else { $bar += "$($script:Reset)$($script:Dim)$($script:BarEmpty)$($script:Reset)" }
    }
    "[$bar$($script:Reset)]"
}

function Get-StatusIcon {
    param($Status)
    switch ($Status) { 'ok' { $script:IconOk } 'same' { $script:IconSame } 'fail' { $script:IconBad } default { $script:IconStop } }
}

function Show-Progress {
    param($Position, $Tick)
    Update-WindowSize
    $total = $script:Queue.Count
    $item = $script:Queue[$Position]
    $elapsed = $script:Timer.Elapsed
    $next = ''
    if ($Position + 1 -lt $total) { $next = "   next: $(Get-Title $script:Queue[$Position + 1])" }
    $quip = $script:Quips[([Math]::Floor($Tick / 30) + $Position * 5) % $script:Quips.Count]
    $time = '{0:00}:{1:00}' -f [Math]::Floor($elapsed.TotalMinutes), $elapsed.Seconds

    $frame = @(
        ''
        "  $($script:Bold)$($script:Rocket)Setting up your PC$($script:Reset)  $(Get-Bar $Position $total) $($script:Bold)$Position/$total$($script:Reset) $([Math]::Floor($Position * 100 / $total))% $($script:Clock)$time"
        ''
        "  $($script:Cyan)$($script:Spinner[$Tick % $script:Spinner.Count])$($script:Reset) $($script:Bold)Installing $(Get-Title $item)...$($script:Reset)$($script:Dim)$next"
        "    $($script:Dim)$quip"
    )

    # Finished items, wrapped to the window, newest rows kept.
    $rows = @(); $line = ''; $width = 0
    for ($q = 0; $q -lt $Position; $q++) {
        $label = $script:Queue[$q].Label
        if ($width -and $width + $label.Length + 9 -gt $script:Cols) { $rows += $line; $line = ''; $width = 0 }
        $line += "  $(Get-StatusIcon $script:Queue[$q].Status) $label"; $width += $label.Length + 7
    }
    if ($line) { $rows += $line }
    $frame += @($rows | Select-Object -Last 3)

    $frame += "  $($script:Dim)$($script:Rule * 2) $($script:LogIcon)live log $($script:Rule * [Math]::Max(1, $script:Cols - 18))"
    $room = [Math]::Min(20, $script:Rows - $frame.Count)
    if ($room -gt 0) {
        $max = [Math]::Max(1, $script:Cols - 4)
        foreach ($line in Get-LogTail $item.Log $room) {
            if ($line.Length -gt $max) { $line = $line.Substring(0, $max) }
            $frame += "  $($script:Dim)$line"
        }
    }
    Show-Frame $frame
}

# Turns a failed log into a plain reason. Kind decides what goes on the IT list.
function Get-Failure {
    param($Text)
    # The leading commas stop PowerShell from flattening the list.
    $rules = @(
        , @('policy', 'USER-FOLDER-BLOCKED', "This PC doesn't let programs run from your user folder. That's company policy, so retrying won't help.")
        , @('admin', 'WINGET-MISSING', "winget isn't set up for the admin account that was used. Sign in to Windows with it once, or ask IT to install Docker Desktop.")
        , @('policy', 'PROFILE-BLOCKED', "Company policy stops PowerShell profiles from loading, so the prompt and fnm won't start by themselves.")
        , @('policy', 'group policy|blocked by your (organi[sz]ation|(system )?administrator)|application control policy|software restriction|0x800704ec|running scripts is disabled', "Blocked by company policy. Retrying won't help.")
        , @('security', 'contains a virus|potentially unwanted|0x800700e1|hash check failed|hash.{0,40}mismatch|hash does not match', "Antivirus removed the download, or it didn't match its checksum. Don't bypass this.")
        , @('longpath', 'path.{0,20}too long|PathTooLong|260 characters|exceeds the .{0,20}maximum', 'A file path was too long for Windows. Enabling Windows long paths fixes this.')
        , @('other', 'not enough (disk )?space|no space left|disk( is)? full|0x80070070', 'The disk is full.')
        , @('network', 'could not be resolved|unable to connect|underlying connection|proxy (authentication|server|error)|timed out|SSL/TLS|SSL connection|certificate (verify|is not trusted|has expired)|\((403|407|502|503)\)|could not resolve host|no such host', 'Network problem, or a proxy is blocking the download. Check the VPN or proxy, then re-run.')
        , @('admin', 'access.{0,20} denied|0x80070005|requires elevation|administrator (rights|privileges|access)|run as administrator|unauthorizedaccess', 'Needs admin rights. If you can get them, re-run with -Admin.')
        , @('other', 'VBScript', 'pyenv-win needs VBScript, which is off on this PC.')
    )
    # Only the end of the log, so a passing mention earlier isn't blamed.
    $recent = @($Text -split '\r?\n' | Where-Object { $_.Trim() } | Select-Object -Last 25) -join "`n"
    foreach ($rule in $rules) { if ($recent -match $rule[1]) { return @{ Kind = $rule[0]; Reason = $rule[2] } } }
    $lines = @($Text -split '\r?\n' | Where-Object { $_.Trim() })
    $line = @($lines -match '^\s*(error|fatal)') | Select-Object -Last 1
    if (-not $line) { $line = $lines | Select-Object -Last 1 }
    if (-not $line) { $line = 'Unknown problem, see the log' }
    @{ Kind = 'other'; Reason = $line.Trim() }
}

function Set-Failed {
    param($Item, $Kind, $Reason)
    $Item.Status = 'fail'; $Item.Kind = $Kind; $Item.Reason = $Reason
}

function Stop-Worker {
    param($Process)
    if (-not $Process -or $Process.HasExited) { return }
    # Uses .NET directly, because PowerShell won't start programs while stopping.
    if ($script:OnWindows) {
        $start = New-Object Diagnostics.ProcessStartInfo 'taskkill.exe', "/PID $($Process.Id) /T /F"
        $start.UseShellExecute = $false; $start.CreateNoWindow = $true
        [Diagnostics.Process]::Start($start).WaitForExit()
    } else { $Process.Kill($true) }
}

function Invoke-SetupItem {
    param($Position, $Facts)
    $item = $script:Queue[$Position]
    $item.Log = Join-Path $script:LogDir "$($item.Id).log"
    [IO.File]::WriteAllText($item.Log, '')
    $usesInstaller = @($item.Parts).Count -and -not $item.NeedsAdmin -and -not $item.Present
    if ($usesInstaller -and $script:InstallerProblem) { Set-Failed $item $script:InstallerProblem.Kind $script:InstallerProblem.Reason; return }

    if (-not $script:FullScreen) { Write-Host ''; Write-Host "[$($Position + 1)/$($script:Queue.Count)] $(Get-Title $item)" }
    try { $process = Start-SetupItem $item $Facts }
    catch {
        if ($item.NeedsAdmin) { Set-Failed $item 'admin' 'The Windows admin prompt was declined or blocked.' }
        else { $f = Get-Failure "$($_.Exception.Message)"; Set-Failed $item $f.Kind $f.Reason }
        return
    }

    try {
        $tick = 0; $printed = 0
        while ($true) {
            $running = $process -and -not $process.HasExited
            # Makes sure the last lines have reached the log before it is read.
            if ($process -and -not $running) { $process.WaitForExit() }
            if ($script:FullScreen) {
                Show-Progress $Position $tick
                while ([Console]::KeyAvailable) { if (Test-CtrlC ([Console]::ReadKey($true))) { $script:Interrupted = $true } }
            } else {
                $text = Read-Log $item.Log $printed
                if ($text) { $printed = $script:LogPosition; [Console]::Out.Write($text) }
            }
            if (-not $running -or $script:Interrupted) { break }
            $tick++
            Start-Sleep -Milliseconds 120
        }
    } finally {
        # Also runs when Ctrl-C ends the script outright, as it does in plain mode.
        if (-not $item.NeedsAdmin) { Stop-Worker $process }
    }

    if ($script:Interrupted) {
        $item.Status = 'stop'; $item.Reason = 'stopped part-way'
        if ($item.NeedsAdmin -and $process -and -not $process.HasExited) { $item.Reason = 'still finishing in the background' }
        return
    }

    if (Test-Path "$($item.Log).err") {
        $errors = Read-Log "$($item.Log).err" 0
        if ($errors.Trim()) { [IO.File]::AppendAllText($item.Log, "`r`n$errors") }
        Remove-Item "$($item.Log).err" -ErrorAction SilentlyContinue
    }
    $resultFile = Join-Path $script:TempDir "$($item.Id).result"
    $result = 'fail'
    if (Test-Path $resultFile) { $result = [IO.File]::ReadAllText($resultFile).Trim() }
    if ($result -ne 'fail') { $item.Status = $result; return }

    $f = Get-Failure (Read-Log $item.Log)
    Set-Failed $item $f.Kind $f.Reason
    if ($item.Id -eq 'scoop') {
        if ($Facts.WingetReachable -and $f.Reason -notmatch 'user folder') {
            # Scoop itself failed, but winget can still install some things.
            $script:Backend = 'winget'; Save-State
            foreach ($other in $script:Queue) {
                if (-not $other.Status -and -not $other.Present -and -not $other.NeedsAdmin -and @($other.Parts | Where-Object { -not $_.Winget }).Count) {
                    Set-Failed $other $f.Kind "Needs Scoop, which didn't install."
                }
            }
        } else { $script:InstallerProblem = $f }
    }
}

function Save-State {
    @{
        DryRun = [bool]$DryRun; Demo = [bool]$Demo; Backend = $script:Backend; TempDir = $script:TempDir
        GitName = $script:GitName; GitEmail = $script:GitEmail
        ZedChosen = [bool]@($script:Queue | Where-Object { $_.Id -eq 'zed' }).Count
        ProfileAllowed = $script:ProfileAllowed; ScoopAsAdmin = $script:ScoopAsAdmin
    } | ConvertTo-Json | Set-Content -Path $script:StatePath -Encoding UTF8
}

function Invoke-Queue {
    param($Facts)
    if ($script:Interactive -and -not $Plain) { Enter-Screen }
    try {
        for ($p = 0; $p -lt $script:Queue.Count; $p++) {
            if ($script:Interrupted) { $script:Queue[$p].Status = 'stop'; $script:Queue[$p].Reason = 'not started'; continue }
            if (-not $script:Queue[$p].Status) { Invoke-SetupItem $p $Facts }
        }
    } finally { Exit-Screen }
}

# ---------------------------------------------------------------------------
# Before and after
# ---------------------------------------------------------------------------
function Read-GitIdentity {
    $script:GitName = ''; $script:GitEmail = ''
    if (-not (Get-SetupItem 'git').Chosen) { return }
    $name = (Get-ToolOutput 'git' @('config', '--global', '--get', 'user.name')) -join ''
    $email = (Get-ToolOutput 'git' @('config', '--global', '--get', 'user.email')) -join ''
    if ($script:Interactive -and -not $Yes) {
        if (-not $name) { $name = $script:GitName = "$(Read-Host 'Name for your git commits (enter to skip)')".Trim() }
        if (-not $email) { $email = $script:GitEmail = "$(Read-Host 'Email for your git commits (enter to skip)')".Trim() }
    }
    if (-not $name) { [void]$script:Notes.Add('Set your git name:   git config --global user.name "Your Name"') }
    if (-not $email) { [void]$script:Notes.Add('Set your git email:  git config --global user.email you@example.com') }
}

function Test-Succeeded {
    param($Id)
    [bool]@($script:Queue | Where-Object { $_.Id -eq $Id -and ('ok', 'same') -contains $_.Status }).Count
}

function Add-Notes {
    if ($DryRun) { return }
    $add = { param($id, $text) if (Test-Succeeded $id) { [void]$script:Notes.Add($text) } }
    & $add 'shellconfig' 'Open a new terminal window so the new settings load.'
    & $add 'terminal' 'In Windows Terminal, choose PowerShell 7 under Settings > Startup > Default profile.'
    & $add 'openlogi' 'Open OpenLogi once to set up your mouse. Close Logitech Options+ first if it is running.'
    & $add 'powertoys' 'Open PowerToys once and turn on FancyZones for window snapping.'
    & $add 'docker' 'Restart Windows, then open Docker Desktop once to accept its terms.'
    & $add 'wsl' 'Restart Windows, then open Ubuntu once to create your Linux user.'
    & $add 'rust' 'Rust also needs the Microsoft C++ Build Tools, which need admin: https://visualstudio.microsoft.com/visual-cpp-build-tools/'
    & $add 'aws' 'Sign in to AWS:           aws configure sso'
    & $add 'gcloud' 'Sign in to Google Cloud:  gcloud init'
    & $add 'azure' 'Sign in to Azure:         az login'
}

# The file Windows would run for a command, given the folders in PATH.
function Get-PathWinner {
    param($Command, [string[]]$Folders)
    foreach ($folder in $Folders) {
        if (-not $folder) { continue }
        foreach ($extension in '.exe', '.bat', '.cmd') {
            $file = $folder.Trim('"').TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar + $Command + $extension
            if ([IO.File]::Exists($file)) { return $file }
        }
    }
}

# Tools we installed that a new window would ignore in favour of another copy.
# Windows searches the PC-wide PATH before your own, so IT's copy can win.
function Get-PathConflicts {
    param([string[]]$Folders)
    $root = Get-ScoopRoot
    foreach ($item in $script:Queue) {
        if (('ok', 'same') -notcontains $item.Status) { continue }
        $commands = @($item.Parts | Where-Object { $_.Command -and (Test-ScoopApp $_.Scoop) } | ForEach-Object { $_.Command })
        if (@($item.Parts | Where-Object { Test-ScoopApp $_.Scoop }).Count) {
            # What these install isn't named after the package.
            switch ($item.Id) { 'python' { $commands += 'python' } 'java' { $commands += 'java' } 'rust' { $commands += 'cargo' } }
        }
        foreach ($command in $commands) {
            $winner = Get-PathWinner $command $Folders
            if ($winner -and -not $winner.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { "${command}: $winner" }
        }
    }
}

# Items that IT would have to unblock, as plain text to paste into a ticket.
function Get-ItRequests {
    $asks = @{
        policy = 'please allow it to run'; security = 'please check whether security software is blocking it'
        longpath = 'please enable Windows long paths (LongPathsEnabled)'; admin = 'please install it, or give me admin rights to'
    }
    foreach ($item in $script:Items) {
        if ($item.Status -eq 'fail' -and $asks.ContainsKey("$($item.Kind)")) { "$($item.Label): $($asks[$item.Kind])" }
        elseif ($item.Unavailable -and $item.Default -and $item.Reason) {
            $ask = 'please install or allow it'
            if ($item.Id -eq 'docker') { $ask = 'please install Docker Desktop and enable WSL2' }
            "$($item.Label): $ask ($($item.Reason))"
        }
    }
}

# Returns the exit code.
function Show-Summary {
    $failed = 0
    Write-Host ''
    foreach ($item in $script:Queue) {
        $icon = Get-StatusIcon $item.Status
        switch ($item.Status) {
            'ok' { if ($DryRun) { Write-Host "  $icon $($item.Label) (dry run)" } else { Write-Host "  $icon $($item.Label)" } }
            'same' { Write-Host "  $icon $($item.Label) (already set up)" }
            'fail' {
                $failed++
                Write-Host "  $icon $($item.Label): $($item.Reason)" -ForegroundColor Red
                if ($item.Alternative) { Write-Host "       Instead: $($item.Alternative)" }
                if ($item.Log -and -not $DryRun -and -not $Demo) { Write-Host "       Log: $($item.Log)" -ForegroundColor DarkGray }
            }
            default { Write-Host "  $icon $($item.Label) ($($item.Reason))" }
        }
    }
    $took = '{0}m {1}s' -f [Math]::Floor($script:Timer.Elapsed.TotalMinutes), $script:Timer.Elapsed.Seconds
    Write-Host ''
    if ($script:Interrupted) { Write-Host 'Stopped early. Re-run any time; finished items are skipped.' }
    elseif ($failed) { Write-Host "Finished with $failed problem(s) in $took. Re-run any time; finished items are skipped." }
    elseif ($DryRun) { Write-Host 'Dry run finished. Nothing was changed.' }
    else { Write-Host "$($script:Party)All done in $took. Enjoy your new PC!" -ForegroundColor Green }

    if ($script:OnWindows -and -not $DryRun -and -not $Demo) {
        $folders = ([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User') -join ';') -split ';'
        $conflicts = @(Get-PathConflicts $folders)
        if ($conflicts.Count) {
            Write-Host ''
            Write-Host "$($script:IconWarn) Another copy of these will run instead of the one just set up:" -ForegroundColor Yellow
            $conflicts | ForEach-Object { Write-Host "  - $_" }
            Write-Host "  Windows looks in the PC-wide PATH before yours. To fix it, uninstall that copy or ask IT to."
        }
    }

    $requests = @(Get-ItRequests)
    if ($requests.Count) {
        Write-Host ''
        Write-Host "$($script:IconLock) To paste into an IT ticket:" -ForegroundColor Yellow
        $requests | ForEach-Object { Write-Host "  - $_" }
    }
    if ($script:Notes.Count) {
        Write-Host ''
        Write-Host "$($script:Todo)Left for you"
        $script:Notes | ForEach-Object { Write-Host "  - $_" }
    }
    if (-not $DryRun -and -not $Demo) { Write-Host ''; Write-Host "Full logs: $($script:LogDir)" -ForegroundColor DarkGray }
    if ($failed -or $script:Interrupted) { 1 } else { 0 }
}

function Request-GitHubLogin {
    if ($DryRun -or $script:Interrupted -or -not (Test-Succeeded 'git')) { return }
    Sync-Environment
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { return }
    $ErrorActionPreference = 'Continue'
    & gh auth status 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { return }
    if (-not $script:Interactive -or $Yes) { Write-Host 'Sign in to GitHub when ready:  gh auth login'; return }
    Write-Host ''
    if ((Read-Host 'Sign in to GitHub now? [Y/n]') -match '^\s*n') { Write-Host 'Later, run:  gh auth login' }
    # Out-Host keeps the output on screen; -NoNewWindow lets its menus work.
    else { Start-Process -FilePath (Get-Command gh).Source -ArgumentList 'auth login' -NoNewWindow -Wait | Out-Host }
}

function Select-FromParameters {
    $split = { param($values) @($values | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
    if ($Only) {
        Set-AllItems 'none'
        foreach ($id in & $split $Only) {
            $item = Get-SetupItem $id
            if (-not $item) { Stop-Setup "Unknown item '$id'. See -List." }
            if ($item.Unavailable) { Stop-Setup "'$id' isn't available here: $($item.Unavailable)" }
            $item.Chosen = $true
        }
        # Keeps things you didn't ask for off the IT list.
        foreach ($item in $script:Items) { $item.Default = $item.Chosen }
    }
    foreach ($id in & $split $Skip) {
        $item = Get-SetupItem $id
        if (-not $item) { Stop-Setup "Unknown item '$id'. See -List." }
        $item.Chosen = $false; $item.Default = $false
    }
}

function Set-ScriptPolicy {
    param($Facts)
    # Scoop and your profile need this. It only affects your account, and can't
    # override a policy set by the company.
    $script:ProfileAllowed = $true
    if (-not $script:OnWindows -or $DryRun -or $Facts.PolicyLocked) { return }
    $current = "$(Get-ExecutionPolicy -Scope CurrentUser)"
    if (('RemoteSigned', 'Unrestricted', 'Bypass') -contains $current) { return }
    try { Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force -ErrorAction Stop }
    catch {
        # It also complains when it worked but this window has its own setting.
        if ("$(Get-ExecutionPolicy -Scope CurrentUser)" -ne 'RemoteSigned') { $script:ProfileAllowed = $false }
    }
}

function Start-Setup {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $script:FullScreen = $false; $script:Interrupted = $false; $script:InstallerProblem = $null
    $script:Notes = New-Object System.Collections.ArrayList
    $script:GitName = ''; $script:GitEmail = ''; $script:ProfileAllowed = $true; $script:ScoopAsAdmin = $false
    $script:Backend = 'none'
    if ($Admin -and $NoAdmin) { Stop-Setup 'Use either -Admin or -NoAdmin, not both.' }
    if (-not $script:OnWindows -and -not ($Demo -or $DryRun -or $List)) { Stop-Setup 'This script is for Windows. On a Mac use setup-mac.sh.' }
    $script:PowerShellExe = (Get-Process -Id $PID).Path
    if ((Split-Path -Leaf $script:PowerShellExe) -notmatch '^(powershell|pwsh)(\.exe)?$') { Stop-Setup 'Run this in a normal PowerShell window, not inside an editor.' }

    $script:Interactive = $false
    try { $script:Interactive = [Environment]::UserInteractive -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected -and $Host.UI.SupportsVirtualTerminal }
    catch { $script:Interactive = $false }
    try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch { Write-Verbose 'No console' }

    Initialize-Looks
    if ($Demo) { Initialize-DemoItems } else { Initialize-Items }
    if ($List) {
        foreach ($item in $script:Items) {
            $box = if ($item.Default) { '[x]' } else { '[ ]' }
            $text = if ($item.Unavailable) { $item.Unavailable } else { $item.Description }
            Write-Host ('{0,-12} {1}  {2,-20} {3}' -f $item.Id, $box, $item.Label, $text)
        }
        return 0
    }

    Write-Host "$($script:Wave)Let's set up this PC!"
    $facts = @{}
    if (-not $Demo) {
        Write-Host "$($script:Detective)Checking what this PC allows..."
        Initialize-Network
        $facts = Get-PcFacts
        $trusted = $facts.ElevationIsNormal -or $env:CI -or $env:USERNAME -eq 'WDAGUtilityAccount'
        if ($facts.Elevated -and -not $trusted) {
            Stop-Setup "This window is running as administrator. Please open a normal PowerShell window and run it there.`n    Scoop installs into your own account, and Windows will ask when admin is needed."
        }
        if (-not $facts.PolicyAllowsScripts) {
            Stop-Setup "Company policy only allows approved PowerShell scripts here ($($facts.PolicyLocked)), so this can't install anything.`n    Ask IT to allow RemoteSigned scripts for your account, or to install your tools for you."
        }
        $script:ScoopAsAdmin = [bool]$facts.Elevated
        $script:InstalledNames = Get-InstalledNames
        Find-Installed
        Set-Plan $facts
        Show-Report $facts
    }

    Select-FromParameters
    if (-not $Yes -and -not $Only) {
        if (-not $script:Interactive) { Stop-Setup "There's no window to show the checklist in. Use -Yes for the defaults or -Only with a list." }
        if (-not $Demo) { $null = Read-Host 'Press Enter for the checklist' }
        if (-not (Read-Checklist)) { Write-Host "$($script:Wave)Nothing was changed. Bye!"; return 0 }
    }
    $script:Queue = @($script:Items | Where-Object { $_.Chosen })
    if (-not $script:Queue.Count) { Write-Host "$($script:Wave)Nothing selected, so nothing to do. Bye!"; return 0 }

    $script:TempDir = Join-Path ([IO.Path]::GetTempPath()) "machine-setup-$PID"
    $null = New-Item -ItemType Directory -Force -Path $script:TempDir
    try {
        $script:LogDir = $script:TempDir
        if (-not $Demo) {
            Show-Copies
            Read-GitIdentity
            Set-ScriptPolicy $facts
            if (-not $DryRun) {
                $script:LogDir = Join-Path $env:LOCALAPPDATA "machine-setup\logs\$(Get-Date -Format 'yyyyMMdd-HHmmss')"
                $null = New-Item -ItemType Directory -Force -Path $script:LogDir
            }
            # Scoop goes first and shell settings go last.
            $script:Section = ''
            $needsScoop = $script:Backend -eq 'scoop' -and @($script:Queue | Where-Object {
                    $_.Parts.Count -and -not $_.NeedsAdmin -and (-not $_.Present -or @($_.Parts | Where-Object { Test-ScoopApp $_.Scoop }).Count)
                }).Count
            if ($needsScoop) {
                Add-Item scoop 1 0x1F368 'Scoop' 'installer' @()
                $script:Queue = @(Get-SetupItem 'scoop') + $script:Queue
            }
            Add-Item shellconfig 1 0x1F3A8 'Shell settings' 'PowerShell profile' @()
            $script:Queue += Get-SetupItem 'shellconfig'
        }
        $script:WorkerFile = Join-Path $script:TempDir 'worker.ps1'
        $script:StatePath = Join-Path $script:TempDir 'state.json'
        [IO.File]::WriteAllText($script:WorkerFile, $script:SelfText)
        Save-State

        $script:Timer = [Diagnostics.Stopwatch]::StartNew()
        Invoke-Queue $facts
        Add-Notes
        $code = Show-Summary
        if (-not $Demo) { Request-GitHubLogin }
        return $code
    } finally {
        Exit-Screen
        # An unfinished admin install still needs this folder for its result.
        if (-not $script:Interrupted) { Remove-Item -Recurse -Force $script:TempDir -ErrorAction SilentlyContinue }
    }
}

# Tests set this to load the functions without running anything.
if ($env:MACHINE_SETUP_TEST) { return }
if ($Worker) { Invoke-Worker; return }

$exitCode = 1
try { $exitCode = @(Start-Setup)[-1] }
catch [System.OperationCanceledException] { Write-Host "[x] $($_.Exception.Message)" -ForegroundColor Red }
catch {
    Write-Host "[x] Unexpected problem: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "    $($_.InvocationInfo.PositionMessage)" -ForegroundColor DarkGray
}
# When pasted into a window instead of run as a file, "exit" would close it.
if ($PSCommandPath) { exit $exitCode }
