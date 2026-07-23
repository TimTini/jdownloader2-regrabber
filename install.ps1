#Requires -Version 5.1
<#
.SYNOPSIS
  Install JDownloader 2 Regrabber Event Scripter + Downloads context menu entry.

.PARAMETER JdHome
  Optional path to JDownloader 2 install folder (contains JDownloader2.exe / cfg).

.PARAMETER SkipMenu
  Only install the Event Scripter script; do not patch DownloadTableContext.menu.json.

.EXAMPLE
  .\install.ps1
  .\install.ps1 -JdHome "D:\Apps\JDownloader"
#>
[CmdletBinding()]
param(
    [string]$JdHome,
    [switch]$SkipMenu
)

$ErrorActionPreference = "Stop"
$ButtonName = "Regrabber"
$Trigger = "DOWNLOAD_TABLE_CONTEXT_MENU_BUTTON"
$EsActionClass = "org.jdownloader.extensions.eventscripter.GenericEventScriptTriggerContextMenuAction"
$ScriptSource = Join-Path $PSScriptRoot "scripts\regrabber.js"

function Write-Info([string]$Message) { Write-Host "[*] $Message" }
function Write-Ok([string]$Message) { Write-Host "[+] $Message" -ForegroundColor Green }
function Write-Warn2([string]$Message) { Write-Host "[!] $Message" -ForegroundColor Yellow }

function Find-JDownloaderHome {
    param([string]$Hint)

    if ($Hint) {
        if (-not (Test-Path -LiteralPath $Hint)) {
            throw "JdHome not found: $Hint"
        }
        return (Resolve-Path -LiteralPath $Hint).Path
    }

    if ($env:JD_HOME -and (Test-Path -LiteralPath $env:JD_HOME)) {
        return (Resolve-Path -LiteralPath $env:JD_HOME).Path
    }

    $candidates = New-Object System.Collections.Generic.List[string]

    $uninstallRoots = @(
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    foreach ($root in $uninstallRoots) {
        Get-ItemProperty $root -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -match 'JDownloader' } |
            ForEach-Object {
                if ($_.InstallLocation) { [void]$candidates.Add($_.InstallLocation.TrimEnd('\', '/')) }
            }
    }

    @(
        (Join-Path $env:LOCALAPPDATA "JDownloader 2.0"),
        (Join-Path $env:ProgramFiles "JDownloader 2.0"),
        (Join-Path ${env:ProgramFiles(x86)} "JDownloader 2.0"),
        "C:\JDownloader",
        "D:\JDownloader",
        "E:\JDownloader",
        "F:\JDownloader"
    ) | ForEach-Object {
        if ($_ -and (Test-Path -LiteralPath $_)) { [void]$candidates.Add($_) }
    }

    foreach ($path in ($candidates | Select-Object -Unique)) {
        $exe = Join-Path $path "JDownloader2.exe"
        $cfg = Join-Path $path "cfg"
        if ((Test-Path -LiteralPath $exe) -or (Test-Path -LiteralPath $cfg)) {
            return $path
        }
    }

    throw @"
Could not find JDownloader 2.
Pass -JdHome `"C:\path\to\JDownloader`" or set env JD_HOME.
"@
}

function Assert-JdNotRunning {
    $running = Get-Process -Name "JDownloader2" -ErrorAction SilentlyContinue
    if (-not $running) {
        Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -match 'JDownloader\.jar' } |
            ForEach-Object { $running = $true }
    }
    if ($running) {
        throw "JDownloader is running. Quit JD completely, then re-run install.ps1."
    }
}

function Backup-File([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $stamp = Get-Date -Format "yyyyMMddHHmmss"
    $bak = "$Path.bak-regrabber-$stamp"
    Copy-Item -LiteralPath $Path -Destination $bak -Force
    Write-Info "Backup: $bak"
}

function Get-JsonObject([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $raw = [System.IO.File]::ReadAllText($Path)
    return (ConvertFrom-Json -InputObject $raw)
}

function Write-JsonFile([string]$Path, $Object) {
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir | Out-Null
    }
    $json = $Object | ConvertTo-Json -Depth 100 -Compress
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $json, $utf8)
}

function Ensure-EventScripterEnabled([string]$CfgDir) {
    $path = Join-Path $CfgDir "org.jdownloader.extensions.eventscripter.EventScripterExtension.json"
    Backup-File $path
    $obj = Get-JsonObject $path
    if (-not $obj) {
        $obj = [pscustomobject]@{
            apipanelvisible = $false
            freshinstall    = $false
            enabled         = $true
        }
    } else {
        $obj.enabled = $true
        if ($null -eq $obj.PSObject.Properties["freshinstall"]) {
            $obj | Add-Member -NotePropertyName freshinstall -NotePropertyValue $false
        } else {
            $obj.freshinstall = $false
        }
    }
    Write-JsonFile $path $obj
    Write-Ok "Event Scripter enabled"
}

function Install-RegrabberScript([string]$CfgDir, [string]$ScriptText) {
    $path = Join-Path $CfgDir "org.jdownloader.extensions.eventscripter.EventScripterExtension.scripts.json"
    Backup-File $path

    $list = @()
    $existing = Get-JsonObject $path
    if ($existing) {
        $list = @($existing | Where-Object { $_.name -ne $ButtonName })
    }

    $entry = [pscustomobject]@{
        eventTrigger         = $Trigger
        eventTriggerSettings = [pscustomobject]@{}
        id                   = [int64]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())
        name                 = $ButtonName
        script               = $ScriptText
        enabled              = $true
    }
    $list += $entry
    Write-JsonFile $path $list
    Write-Ok "Script installed -> $path"
}

function New-MenuAction {
    return [pscustomobject]@{
        actionData = [pscustomobject]@{
            clazzName = $EsActionClass
            data      = $null
            iconKey   = $null
            name      = $null
            setup     = $null
            tooltip   = $null
        }
        className = $null
        iconKey   = $null
        items     = @()
        mnemonic  = $null
        name      = $ButtonName
        shortcut  = $null
        type      = "ACTION"
        visible   = $true
    }
}

function Remove-RegrabberFromItems([object[]]$Items) {
    $out = New-Object System.Collections.ArrayList
    foreach ($it in @($Items)) {
        $cn = $null
        if ($it.actionData -and $it.actionData.clazzName) {
            $cn = [string]$it.actionData.clazzName
        }
        $isRegrabber = ($cn -eq $EsActionClass) -or ([string]$it.name -eq $ButtonName)
        if ($isRegrabber) { continue }

        if ($it.items) {
            $child = Remove-RegrabberFromItems @($it.items)
            $it | Add-Member -NotePropertyName items -NotePropertyValue $child -Force
        }
        [void]$out.Add($it)
    }
    return , @($out.ToArray())
}

function Install-ContextMenu([string]$CfgDir) {
    $menuDir = Join-Path $CfgDir "menus_v2"
    $path = Join-Path $menuDir "DownloadTableContext.menu.json"
    if (-not (Test-Path -LiteralPath $path)) {
        Write-Warn2 "Menu file missing (JD never opened Downloads menu manager?). Skip menu patch: $path"
        Write-Warn2 "Manual: Downloads right-click -> Open Menu Manager -> add EventScripter Trigger -> rename to Regrabber"
        return
    }

    Backup-File $path
    $menu = Get-JsonObject $path
    if (-not $menu) { throw "Failed to parse menu JSON: $path" }

    $cleaned = Remove-RegrabberFromItems @($menu.items)
    $action = New-MenuAction
    $menu.items = @($action) + @($cleaned)
    Write-JsonFile $path $menu
    Write-Ok "Context menu patched (Regrabber at top) -> $path"
}

# --- main ---
if (-not (Test-Path -LiteralPath $ScriptSource)) {
    throw "Missing script file: $ScriptSource"
}

$jd = Find-JDownloaderHome -Hint $JdHome
$cfg = Join-Path $jd "cfg"
if (-not (Test-Path -LiteralPath $cfg)) {
    throw "cfg folder not found under: $jd"
}

Write-Info "JDownloader home: $jd"
Assert-JdNotRunning

$scriptText = [System.IO.File]::ReadAllText($ScriptSource).Replace("`r`n", "`n").TrimEnd() + "`n"

Ensure-EventScripterEnabled -CfgDir $cfg
Install-RegrabberScript -CfgDir $cfg -ScriptText $scriptText

if (-not $SkipMenu) {
    Install-ContextMenu -CfgDir $cfg
}

Write-Ok "Done."
Write-Host ""
Write-Host "Next:"
Write-Host "  1. Start JDownloader 2"
Write-Host "  2. Downloads tab -> select link(s) -> right-click -> Regrabber"
Write-Host "  3. First run may ask Event Scripter API permissions -> Allow"
Write-Host "  4. Confirm new items in Linkgrabber"
Write-Host ""
Write-Host "Optional: set REMOVE_OLD = false inside scripts\regrabber.js and re-run install.ps1"
