[CmdletBinding()]
param([string]$ConfigPath)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Environment.ps1"

$defaultPath = Join-Path $RepoRoot 'config\environment.local.json'
$config = if ($ConfigPath -or (Test-Path -LiteralPath $defaultPath)) {
    Read-ZovosConfig $ConfigPath
} else {
    Read-ZovosConfig (Join-Path $RepoRoot 'config\environment.example.json')
}

function Find-Root($Explicit, $Candidates, $Markers) {
    if ($Explicit) { return $Explicit }
    $found = @(
        foreach ($candidate in $Candidates) {
            if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Container)) {
                foreach ($marker in $Markers) {
                    if (Test-Path -LiteralPath (Join-Path $candidate $marker) -PathType Leaf) {
                        [IO.Path]::GetFullPath($candidate)
                        break
                    }
                }
            }
        }
    ) | Sort-Object -Unique
    if (@($found | Where-Object { $_ }).Count -gt 1) {
        Write-Warning "Multiple installation candidates; select the active root in the local config: $found"
    } elseif ($found) { return @($found)[0] }
}

function Show-Directory($Name, $Path) {
    if (-not $Path) { return "${Name}: unresolved" }
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return "${Name}: $Path (missing)" }
    $items = @(Get-ChildItem -LiteralPath $Path -File)
    $matches = @($items | Where-Object Name -Like "*$($config.characterName)*" | Select-Object -ExpandProperty Name)
    "${Name}: $Path ($($items.Count) immediate files)"
    if ($matches.Count) { "  Character filename matches: $($matches -join ', ')" }
}

$registered = @(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue)
$lichCandidates = @($env:LICH_ROOT, $env:LICH5_HOME) + @(
    $registered | Where-Object { $_.DisplayName -like 'Ruby4Lich5*' -and $_.InstallLocation } |
        ForEach-Object { Join-Path $_.InstallLocation 'Lich5' }
) + @((Join-Path $env:SystemDrive 'Ruby4Lich5\Lich5'))
$genieCandidates = @($env:GENIE_ROOT, (Join-Path $env:LOCALAPPDATA 'Genie5')) + @(
    $registered | Where-Object DisplayName -EQ 'Genie5' | ForEach-Object InstallLocation
)
$lich = Find-Root $config.lichRoot $lichCandidates @('lich.rbw')
$genie = Find-Root $config.genieRoot $genieCandidates @('current\Genie5.exe', 'Genie5.exe')
$scripts = if ($config.lichScriptsDir) { $config.lichScriptsDir } elseif ($lich) { Join-Path $lich 'scripts' }
$custom = if ($config.lichCustomScriptsDir) { $config.lichCustomScriptsDir } elseif ($scripts) { Join-Path $scripts 'custom' }
$profiles = if ($config.lichProfilesDir) { $config.lichProfilesDir } elseif ($scripts) { Join-Path $scripts 'profiles' }
$data = if ($config.lichDataDir) { $config.lichDataDir } elseif ($lich) { Join-Path $lich 'data' }
$genieScripts = if ($config.genieScriptsDir) { $config.genieScriptsDir } elseif ($genie) { Join-Path $genie 'Scripts' }

"PowerShell: $($PSVersionTable.PSVersion)"
if (Get-Command git -ErrorAction SilentlyContinue) { & git --version } else { 'Git: not found' }
try {
    $ruby = Resolve-RubyExecutable $config.rubyExecutable
    "Ruby executable: $ruby"
    & $ruby --version
    if ($LASTEXITCODE -ne 0) { Write-Warning "Ruby version check failed (exit $LASTEXITCODE)." }
} catch { Write-Warning $_.Exception.Message }
"Lich root: $lich"
if ($lich) {
    $versionPath = Join-Path $lich 'lib\version.rb'
    if (Test-Path -LiteralPath $versionPath -PathType Leaf) {
        Select-String -LiteralPath $versionPath -Pattern '^LICH_VERSION\s*=' | ForEach-Object Line
    }
}
Show-Directory 'Lich scripts' $scripts
if ($scripts -and (Test-Path -LiteralPath $scripts -PathType Container)) {
    foreach ($name in 'go2', 'jinx', 'combat-trainer', 'crossing-training', 'hunting-buddy', 'waggle', 'validate') {
        $present = Test-Path -LiteralPath (Join-Path $scripts "$name.lic") -PathType Leaf
        "  $name.lic present at scripts root: $present"
    }
}
Show-Directory 'Lich custom scripts' $custom
Show-Directory 'Lich profiles' $profiles
Show-Directory 'Lich data (contents not inspected)' $data
"Genie root: $genie"
if ($genie) {
    foreach ($relative in 'current\Genie5.exe', 'Genie5.exe') {
        $exe = Join-Path $genie $relative
        if (Test-Path -LiteralPath $exe -PathType Leaf) {
            "Genie executable version: $((Get-Item -LiteralPath $exe).VersionInfo.ProductVersion)"
            break
        }
    }
    Show-Directory 'Genie config' (Join-Path $genie 'Config')
    Show-Directory 'Genie profiles' (Join-Path $genie 'Profiles')
}
Show-Directory 'Genie scripts' $genieScripts
'Verify these filesystem candidates against your actual launch arguments and game instance. No files written.'
