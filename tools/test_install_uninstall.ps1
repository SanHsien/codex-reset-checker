[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Assert-Condition {
    param(
        [Parameter(Mandatory)]
        [bool]$Condition,
        [Parameter(Mandatory)]
        [string]$Message
    )

    if (-not $Condition) {
        throw "[install-uninstall] $Message"
    }
}

function Assert-ExactText {
    param(
        [AllowNull()]
        [string]$Actual,
        [AllowNull()]
        [string]$Expected,
        [Parameter(Mandatory)]
        [string]$Message
    )

    if (-not [string]::Equals($Actual, $Expected, [StringComparison]::Ordinal)) {
        throw "[install-uninstall] $Message"
    }
}

function Normalize-FullPath {
    param([Parameter(Mandatory)][string]$Path)

    return ([IO.Path]::GetFullPath($Path)).TrimEnd('\')
}

function Get-RegistryValueSnapshot {
    param(
        [Parameter(Mandatory)][string]$SubKeyPath,
        [Parameter(Mandatory)][string]$ValueName
    )

    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($SubKeyPath, $false)
    try {
        if ($null -eq $key -or -not (@($key.GetValueNames()) -contains $ValueName)) {
            return [pscustomobject]@{ Exists = $false; Value = $null; Kind = $null }
        }

        return [pscustomobject]@{
            Exists = $true
            Value = $key.GetValue($ValueName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            Kind = $key.GetValueKind($ValueName)
        }
    }
    finally {
        if ($null -ne $key) {
            $key.Dispose()
        }
    }
}

function Set-RegistryValueSnapshot {
    param(
        [Parameter(Mandatory)][string]$SubKeyPath,
        [Parameter(Mandatory)][string]$ValueName,
        [Parameter(Mandatory)]$Snapshot
    )

    $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($SubKeyPath)
    try {
        if ($Snapshot.Exists) {
            $key.SetValue($ValueName, $Snapshot.Value, $Snapshot.Kind)
        }
        else {
            $key.DeleteValue($ValueName, $false)
        }
    }
    finally {
        if ($null -ne $key) {
            $key.Dispose()
        }
    }
}

function Assert-RegistryValueRestored {
    param(
        [Parameter(Mandatory)][string]$SubKeyPath,
        [Parameter(Mandatory)][string]$ValueName,
        [Parameter(Mandatory)]$Expected
    )

    $actual = Get-RegistryValueSnapshot $SubKeyPath $ValueName
    Assert-Condition ($actual.Exists -eq $Expected.Exists) "未能還原 registry 值：$ValueName"
    if ($Expected.Exists) {
        Assert-Condition ($actual.Kind -eq $Expected.Kind) "未能還原 registry 值型別：$ValueName"
        Assert-ExactText ([string]$actual.Value) ([string]$Expected.Value) "未能還原 registry 值內容：$ValueName"
    }
}

function Require-CiContext {
    $required = [ordered]@{
        CI = 'true'
        GITHUB_ACTIONS = 'true'
        CI_INSTALL_REPOSITORY = 'SanHsien/codex-reset-checker'
        CI_INSTALL_EVENT = 'push'
        CI_INSTALL_REF = 'refs/heads/main'
        CI_INSTALL_RUNNER_ENVIRONMENT = 'github-hosted'
        CI_INSTALL_RUNNER_OS = 'Windows'
        CI_INSTALL_SERVER_URL = 'https://github.com'
    }

    foreach ($name in $required.Keys) {
        $actual = [Environment]::GetEnvironmentVariable($name, 'Process')
        Assert-Condition ([string]::Equals($actual, $required[$name], [StringComparison]::Ordinal)) "拒絕在非允許的 CI context 執行：$name"
    }
}

function Assert-File {
    param([Parameter(Mandatory)][string]$Path)

    Assert-Condition (Test-Path -LiteralPath $Path -PathType Leaf) "找不到必要檔案：$([IO.Path]::GetFileName($Path))"
}

function Assert-DirectoryAbsent {
    param([Parameter(Mandatory)][string]$Path)

    Assert-Condition (-not (Test-Path -LiteralPath $Path)) "預期此安裝目標不存在"
}

function Assert-Shortcut {
    param(
        [Parameter(Mandatory)][object]$Wsh,
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$ExpectedTargetLeaf,
        [Parameter(Mandatory)][string]$ExpectedArgument,
        [Parameter(Mandatory)][string]$ExpectedWorkingDirectory
    )

    Assert-File $Path
    $shortcut = $Wsh.CreateShortcut($Path)
    try {
        $targetLeaf = [IO.Path]::GetFileName($shortcut.TargetPath)
        Assert-Condition ([string]::Equals($targetLeaf, $ExpectedTargetLeaf, [StringComparison]::OrdinalIgnoreCase)) "捷徑目標不符"
        Assert-Condition ($shortcut.Arguments.Contains($ExpectedArgument, [StringComparison]::OrdinalIgnoreCase)) "捷徑參數不符"
        Assert-Condition ([string]::Equals((Normalize-FullPath $shortcut.WorkingDirectory), (Normalize-FullPath $ExpectedWorkingDirectory), [StringComparison]::OrdinalIgnoreCase)) "捷徑工作目錄不符"
    }
    finally {
        [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shortcut)
    }
}

Require-CiContext
Assert-Condition ($IsWindows -and $env:RUNNER_ENVIRONMENT -ceq 'github-hosted' -and
    $env:GITHUB_REPOSITORY -ceq 'SanHsien/codex-reset-checker' -and
    $env:GITHUB_EVENT_NAME -ceq 'push' -and $env:GITHUB_REF -ceq 'refs/heads/main') 'Hosted main push required'

$repo = Split-Path -Parent $PSScriptRoot
$installScript = Join-Path $repo 'scripts\install.ps1'
$uninstallScript = Join-Path $repo 'scripts\uninstall.ps1'
$sourceExe = Join-Path $repo 'dist\codex-reset-checker.exe'
foreach ($file in @($installScript, $uninstallScript, $sourceExe)) { Assert-File $file }
$files = @('assets\icon.ico', 'assets\icon.png', 'scripts\codex-reset-tray.ps1', 'scripts\launch-tray.vbs', 'codex-reset-tray.bat')
foreach ($file in $files) { Assert-File (Join-Path $repo $file) }

# Use the disposable runner's existing shell folders. Never redirect the desktop
# or replace any pre-existing installation, shortcut or startup entry.
$menu = Join-Path ([Environment]::GetFolderPath('Programs')) 'Codex Reset Checker'
$desktop = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Codex Reset Tray.lnk'
$startup = Join-Path ([Environment]::GetFolderPath('Startup')) 'CodexResetTray.lnk'
foreach ($item in @($menu, $desktop, $startup)) { Assert-DirectoryAbsent $item }

$root = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ("crc-" + [Guid]::NewGuid().ToString('N')))
$installDir = Join-Path $root.FullName 'Install With Spaces'
$originalEntry = Join-Path $root.FullName 'Existing Entry'
$bin = Join-Path $installDir 'bin'
$exe = Join-Path $bin 'codex-reset-checker.exe'
$environmentSnapshot = Get-RegistryValueSnapshot 'Environment' 'Path'
try {
    # A single existing entry exposes scalar string concatenation in Add-PathEntry.
    [Environment]::SetEnvironmentVariable('Path', $originalEntry, 'User')
    $wsh = New-Object -ComObject WScript.Shell
    foreach ($pass in 1..2) {
        Write-Host "Installing local dist, pass $pass"
        & $installScript -InstallDir $installDir -NoDesktopShortcut
        Assert-Condition ($LASTEXITCODE -eq 0) 'Installed executable version check failed'
        Assert-ExactText ([Environment]::GetEnvironmentVariable('Path', 'User')) "$originalEntry;$bin" 'Installer did not preserve exactly two PATH entries'
        Assert-ExactText (Get-FileHash -LiteralPath $exe).Hash (Get-FileHash -LiteralPath $sourceExe).Hash 'Unexpected binary'
        foreach ($file in $files) { Assert-File (Join-Path $installDir $file) }
        Assert-Shortcut $wsh (Join-Path $menu 'Codex Reset Checker (CLI).lnk') 'powershell.exe' '--watch' $installDir
        # Read the installed shortcut through an ASCII file name for WSH, too.
        $trayLink = Join-Path $menu 'Codex Reset Tray (常駐監看).lnk'
        Assert-File $trayLink
        $inspectionLink = Join-Path $root.FullName 'inspect.lnk'
        Copy-Item -LiteralPath $trayLink -Destination $inspectionLink -Force
        Assert-Shortcut $wsh $inspectionLink 'wscript.exe' 'launch-tray.vbs' $installDir
        Assert-Condition (@(Get-ChildItem -LiteralPath $menu -File -Filter '*.lnk').Count -eq 2) 'Unexpected shortcut count'
        Assert-DirectoryAbsent $desktop
        Assert-DirectoryAbsent $startup
    }
    & $uninstallScript -InstallDir $installDir
    foreach ($item in @($installDir, $menu, $desktop, $startup)) { Assert-DirectoryAbsent $item }
    Assert-ExactText ([Environment]::GetEnvironmentVariable('Path', 'User')) $originalEntry 'Uninstall changed the unrelated PATH entry'
} finally {
    Set-RegistryValueSnapshot 'Environment' 'Path' $environmentSnapshot
    Assert-RegistryValueRestored 'Environment' 'Path' $environmentSnapshot
}
Write-Host 'INSTALL_UNINSTALL_CI_GREEN'
