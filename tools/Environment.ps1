$RepoRoot = Split-Path -Parent $PSScriptRoot

function Test-WithinPath([string]$Path, [string]$Parent) {
    $parentPath = $Parent.TrimEnd('\')
    return $Path.Equals($parentPath, [StringComparison]::OrdinalIgnoreCase) -or
        $Path.StartsWith($parentPath + '\', [StringComparison]::OrdinalIgnoreCase)
}

function Resolve-ZovosPath([string]$Path) {
    if ($Path -notmatch '^[A-Za-z]:[\\/]') {
        throw "Expected an absolute local Windows drive path: $Path"
    }
    if ($Path.Substring(2) -match '[:*?"<>|\x00-\x1f]' -or $Path -match '[. ](?:[\\/]|$)') {
        throw "Invalid or ambiguous path: $Path"
    }
    $full = [IO.Path]::GetFullPath($Path)
    if ($full.Length -gt 3) { return $full.TrimEnd('\') }
    return $full
}

function Get-SafeItem([string]$Path) {
    $pathToCheck = $Path
    $item = $null
    while ($pathToCheck) {
        try {
            $part = Get-Item -LiteralPath $pathToCheck -Force -ErrorAction Stop
            if ($part.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Refusing reparse point: $pathToCheck"
            }
            if ($pathToCheck -eq $Path) {
                $item = $part
            } elseif (-not $part.PSIsContainer) {
                throw "Path ancestor is not a directory: $pathToCheck"
            }
        } catch [System.Management.Automation.ItemNotFoundException] {
            # Missing destinations are allowed; still check existing ancestors.
        }
        $pathToCheck = Split-Path -LiteralPath $pathToCheck
    }
    return $item
}

function Assert-ZovosConfig($Config) {
    $paths = 'lichRoot', 'lichScriptsDir', 'lichCustomScriptsDir', 'lichProfilesDir', 'lichDataDir',
        'genieRoot', 'genieScriptsDir', 'rubyExecutable'
    $keys = $paths + @('characterName', 'backupDirectory', 'deploymentMode', 'logLevel')
    if ($Config -isnot [pscustomobject]) { throw 'Environment configuration must be a JSON object.' }
    foreach ($key in $keys) {
        if ($Config.PSObject.Properties.Name -cnotcontains $key) { throw "Missing configuration key: $key" }
    }
    foreach ($key in $Config.PSObject.Properties.Name) {
        if ($keys -cnotcontains $key) { throw "Unknown configuration key: $key" }
    }
    foreach ($key in $paths) {
        $value = $Config.$key
        if ($null -ne $value) {
            if ($value -isnot [string]) { throw "$key must be a path string or null." }
            [void](Resolve-ZovosPath $value)
        }
    }
    if ($Config.characterName -isnot [string] -or $Config.characterName -cne 'Zovos') {
        throw 'This checkout manages only the Zovos character profile.'
    }
    if ($Config.deploymentMode -isnot [string] -or $Config.deploymentMode -cnotin @('preview', 'allow-apply')) {
        throw 'deploymentMode must be preview or allow-apply.'
    }
    if ($Config.logLevel -isnot [string] -or $Config.logLevel -cnotin @('INFO', 'DEBUG')) {
        throw 'logLevel must be INFO or DEBUG.'
    }
    if ($Config.backupDirectory -isnot [string]) { throw 'backupDirectory must be a path string.' }
    if ($Config.backupDirectory -cne '.local\backups') {
        [void](Resolve-ZovosPath $Config.backupDirectory)
    }
}

function Read-ZovosConfig([string]$Path) {
    if (-not $Path) { $Path = Join-Path $RepoRoot 'config\environment.local.json' }
    $Path = Resolve-ZovosPath ([IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)))
    $item = Get-SafeItem $Path
    if (-not $item -or $item.PSIsContainer) {
        throw "Missing configuration: $Path. Run tools\discover.ps1 and copy config\environment.example.json to config\environment.local.json."
    }
    $config = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    Assert-ZovosConfig $config
    return $config
}

function Resolve-RubyExecutable([string]$Executable) {
    if (-not $Executable) {
        $command = Get-Command ruby -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) { $Executable = $command.Source }
    }
    if (-not $Executable) {
        foreach ($root in @($env:RUBY_HOME, (Join-Path $env:SystemDrive 'Ruby4Lich5\current'))) {
            if ($root) {
                $candidate = Join-Path $root 'bin\ruby.exe'
                if (Test-Path -LiteralPath $candidate -PathType Leaf) { $Executable = $candidate; break }
            }
        }
    }
    if (-not $Executable) { throw 'Ruby not found. Specify -RubyExecutable or set rubyExecutable in the local config.' }
    $Executable = Resolve-ZovosPath $Executable
    if (-not (Test-Path -LiteralPath $Executable -PathType Leaf) -or
        [IO.Path]::GetFileName($Executable) -ine 'ruby.exe') { throw "Not a Ruby executable: $Executable" }
    return $Executable
}
