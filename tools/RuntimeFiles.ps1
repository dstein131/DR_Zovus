. "$PSScriptRoot\Environment.ps1"

function Assert-Directory([string]$Path) {
    $item = Get-SafeItem $Path
    if (-not $item -or -not $item.PSIsContainer) { throw "Required directory missing: $Path" }
}

function Get-FileDigest([string]$Path) {
    $item = Get-SafeItem $Path
    if (-not $item) { return $null }
    if ($item.PSIsContainer) { throw "Expected a file, found a directory: $Path" }
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

function Read-Metadata([string]$Path) {
    if (-not (Get-FileDigest $Path)) { throw "Missing metadata: $Path" }
    Get-Content -LiteralPath $Path -Encoding UTF8 -Raw | ConvertFrom-Json
}

function Set-CheckedFile([string]$Path, [string]$ExpectedHash, [scriptblock]$Stage, [string]$NewHash) {
    $parent = Split-Path -LiteralPath $Path
    Assert-Directory $parent
    $temp = Join-Path $parent ('.zovos-' + [guid]::NewGuid().ToString('N') + '.tmp')
    try {
        & $Stage $temp
        $stagedHash = Get-FileDigest $temp
        if (-not $stagedHash -or ($NewHash -and $stagedHash -ne $NewHash)) {
            throw "Could not stage verified content for $Path"
        }
        if ([string](Get-FileDigest $Path) -ne $ExpectedHash) {
            throw "Destination changed since preview: $Path"
        }
        if ($ExpectedHash) { [IO.File]::Replace($temp, $Path, [NullString]::Value) }
        else { [IO.File]::Move($temp, $Path) }
        if ((Get-FileDigest $Path) -ne $stagedHash) { throw "Write verification failed: $Path" }
    } finally {
        if (Get-SafeItem $temp) { Remove-Item -LiteralPath $temp }
    }
}

function Save-Metadata([string]$Path, $Document, [string]$ExpectedHash) {
    $json = ConvertTo-Json -InputObject $Document -Depth 6
    Set-CheckedFile $Path $ExpectedHash {
        param($TempPath)
        [IO.File]::WriteAllText($TempPath, $json + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
    }
}

function Get-DeploymentContext($Config) {
    if (-not $Config.lichRoot) { throw 'Set lichRoot using tools\discover.ps1 and verify the active runtime.' }
    $root = Resolve-ZovosPath $Config.lichRoot
    if (-not (Get-FileDigest (Join-Path $root 'lich.rbw'))) { throw "No Lich launcher at $root" }
    $scripts = if ($Config.lichScriptsDir) { Resolve-ZovosPath $Config.lichScriptsDir } else { Join-Path $root 'scripts' }
    $custom = Join-Path $scripts 'custom'
    $profiles = Join-Path $scripts 'profiles'
    $data = if ($Config.lichDataDir) { Resolve-ZovosPath $Config.lichDataDir } else { Join-Path $root 'data' }
    if ($Config.lichCustomScriptsDir -and (Resolve-ZovosPath $Config.lichCustomScriptsDir) -ne $custom) {
        throw "Lich loads custom scripts under $custom. Check your active scripts folder."
    }
    if ($Config.lichProfilesDir -and (Resolve-ZovosPath $Config.lichProfilesDir) -ne $profiles) {
        throw "This tool only manages standard DR-Scripts profiles under $profiles."
    }
    foreach ($path in $root, $scripts, $data) {
        if ((Test-WithinPath $path $RepoRoot) -or (Test-WithinPath $RepoRoot $path)) {
            throw "Runtime paths must not overlap the repository: $path"
        }
    }
    if ((Test-WithinPath $scripts $data) -or (Test-WithinPath $data $scripts)) {
        throw 'Scripts and data directories must not overlap.'
    }
    Assert-Directory $scripts
    Assert-Directory $data
    $customItem = Get-SafeItem $custom
    if ($customItem -and -not $customItem.PSIsContainer) { throw "Custom script target is not a directory: $custom" }
    foreach ($file in 'base.yaml', 'base-empty.yaml') {
        if (-not (Get-FileDigest (Join-Path $profiles $file))) {
            throw "Missing DR-Scripts profile prerequisite: $profiles\$file. Bootstrap DR-Scripts first."
        }
    }
    foreach ($instance in Get-ChildItem -LiteralPath $data -Directory -Filter 'DR*' -Force) {
        if (Get-SafeItem (Join-Path $instance.FullName 'Zovos-setup.yaml')) {
            throw "Possible instance-specific Zovos profile at $($instance.FullName). Review the active profile before deploying."
        }
    }
    $backupRoot = if ($Config.backupDirectory -ceq '.local\backups') {
        Join-Path $RepoRoot $Config.backupDirectory
    } else { Resolve-ZovosPath $Config.backupDirectory }
    if (((Test-WithinPath $backupRoot $RepoRoot) -and -not (Test-WithinPath $backupRoot (Join-Path $RepoRoot '.local'))) -or
        (Test-WithinPath $RepoRoot $backupRoot)) { throw 'Backup directory must be outside the repository or under .local.' }
    $separateFrom = @($root, $scripts, $data)
    if ($Config.genieRoot) { $separateFrom += (Resolve-ZovosPath $Config.genieRoot) }
    if ($Config.genieScriptsDir) { $separateFrom += (Resolve-ZovosPath $Config.genieScriptsDir) }
    foreach ($path in $separateFrom) {
        if ((Test-WithinPath $backupRoot $path) -or (Test-WithinPath $path $backupRoot)) {
            throw "Backup directory must not overlap runtime paths: $path"
        }
    }
    $backupItem = Get-SafeItem $backupRoot
    if ($backupItem -and -not $backupItem.PSIsContainer) { throw "Backup target is not a directory: $backupRoot" }
    $statePath = Join-Path $backupRoot 'deployment.json'
    $specs = [ordered]@{
        profile = @{
            Source = Join-Path $RepoRoot 'profiles\Zovos-setup.yaml'
            Target = Join-Path $profiles 'Zovos-setup.yaml'
        }
        status = @{
            Source = Join-Path $RepoRoot 'scripts\custom\zovos-status.lic'
            Target = Join-Path $custom 'zovos-status.lic'
        }
    }
    $destinations = @($specs.Values | ForEach-Object Target)
    $state = [ordered]@{}
    $stateHash = Get-FileDigest $statePath
    if ($stateHash) {
        $old = Read-Metadata $statePath
        if ($old.version -ne 1 -or $old.profilePath -ine $destinations[0] -or
            $old.statusPath -ine $destinations[1] -or $old.hashes -isnot [pscustomobject]) {
            throw "Deployment manifest does not match these targets: $statePath. Use a separate backup directory."
        }
        foreach ($entry in $old.hashes.PSObject.Properties) {
            if ($entry.Name -cnotin @($specs.Keys) -or $entry.Value -isnot [string] -or $entry.Value -notmatch '\A[0-9A-Fa-f]{64}\z') {
                throw "Invalid deployment manifest entry: $($entry.Name)"
            }
            $state[$entry.Name] = $entry.Value
        }
    }
    @{
        Scripts = $scripts; Custom = $custom; Specs = $specs; BackupRoot = $backupRoot
        StatePath = $statePath; StateHash = $stateHash; State = $state
        ProfilePath = $destinations[0]; StatusPath = $destinations[1]
    }
}

function Find-StatusCollision($Context) {
    $directories = @($Context.Scripts)
    if (Get-SafeItem $Context.Custom) {
        $directories += @($Context.Custom)
        $directories += @(Get-ChildItem -LiteralPath $Context.Custom -Directory -Force | ForEach-Object FullName)
    }
    foreach ($directory in $directories) {
        Assert-Directory $directory
        foreach ($candidate in Get-ChildItem -LiteralPath $directory -File -Force -Filter 'zovos-status.*') {
            if ($candidate.FullName -ine $Context.StatusPath) { return $candidate.FullName }
        }
    }
}

function Get-DeploymentPlan($Context) {
    $collision = Find-StatusCollision $Context
    foreach ($key in $Context.Specs.Keys) {
        $spec = $Context.Specs[$key]
        $source = Get-FileDigest $spec.Source
        if (-not $source) { throw "Missing repository file: $($spec.Source)" }
        $actual = Get-FileDigest $spec.Target
        $expected = $Context.State[$key]
        $condition = if ($key -eq 'status' -and $collision) { "Name conflict: $collision" }
        elseif ($actual -and -not $expected) { 'Unowned destination' }
        elseif ($expected -and -not $actual) { 'Missing owned destination' }
        elseif ($actual -ne $expected) { 'Drift (runtime changed)' }
        elseif (-not $actual) { 'New' }
        elseif ($actual -eq $source) { 'Unchanged' }
        else { 'Modified (repository changed)' }
        [pscustomobject]@{
            Key = $key; Condition = $condition; Source = $spec.Source; Target = $spec.Target
            Actual = $actual; NewHash = $source; Expected = $expected
        }
    }
}

function Write-OperationLog($Level, $Operation, $Message) {
    Write-Host "[$([DateTime]::UtcNow.ToString('o'))] [$Level] [$Operation] $Message"
}

function New-ManagedBackup($Context, $Rows, $Reason) {
    $id = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ') + '-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
    $folder = Join-Path $Context.BackupRoot $id
    [void](Get-SafeItem $folder)
    [void][IO.Directory]::CreateDirectory($folder)
    $hashes = [ordered]@{}
    foreach ($row in $Rows) {
        if (-not $row.Actual) { continue }
        $hashes[$row.Key] = $row.Actual
        Set-CheckedFile (Join-Path $folder $row.Key) '' {
            param($TempPath)
            [IO.File]::Copy($row.Target, $TempPath)
        } $row.Actual
    }
    Save-Metadata (Join-Path $folder 'backup.json') @{
        version = 1; id = $id; createdUtc = [DateTime]::UtcNow.ToString('o'); reason = $Reason
        profilePath = $Context.ProfilePath; statusPath = $Context.StatusPath; hashes = $hashes
    } ''
    return $id
}

function Get-RestorationPlan($Context, [string]$BackupId, [string[]]$File) {
    if ($BackupId -cnotmatch '\A\d{8}T\d{9}Z-[a-f0-9]{8}\z') { throw 'Supply a valid backup ID, not a path.' }
    $folder = Join-Path $Context.BackupRoot $BackupId
    $backup = Read-Metadata (Join-Path $folder 'backup.json')
    if ($backup.version -ne 1 -or $backup.id -cne $BackupId -or $backup.profilePath -ine $Context.ProfilePath -or
        $backup.statusPath -ine $Context.StatusPath -or $backup.hashes -isnot [pscustomobject]) {
        throw "Backup manifest does not match these targets: $BackupId"
    }
    $keys = @($backup.hashes.PSObject.Properties | ForEach-Object Name)
    foreach ($key in $keys) {
        if ($key -cnotin @($Context.Specs.Keys)) { throw "Unexpected backup key: $key" }
    }
    if (-not $File) { $File = $keys }
    if (-not $File) { throw "No prior files to restore in backup $BackupId." }
    $collision = Find-StatusCollision $Context
    foreach ($key in ($File | Select-Object -Unique)) {
        if ($key -notin $keys) { throw "Backup $BackupId has no $key file." }
        $entry = $backup.hashes.PSObject.Properties[$key]
        $source = Join-Path $folder $entry.Name
        $newHash = $entry.Value
        if ($newHash -isnot [string] -or $newHash -notmatch '\A[0-9A-Fa-f]{64}\z' -or
            (Get-FileDigest $source) -ne $newHash) { throw "Backup integrity check failed: $BackupId/$key" }
        $target = $Context.Specs[$key].Target
        $actual = Get-FileDigest $target
        $expected = $Context.State[$key]
        $condition = if ($key -eq 'status' -and $collision) { "Name conflict: $collision" }
        elseif (-not $expected) { 'Unowned destination' }
        elseif ($actual -and $actual -ne $expected) { 'Drift (runtime changed)' }
        elseif ($actual -eq $newHash) { 'Unchanged' }
        else { 'Restore' }
        [pscustomobject]@{
            Key = $entry.Name; Condition = $condition; Source = $source; Target = $target
            Actual = $actual; NewHash = $newHash; Expected = $expected
        }
    }
}

function Invoke-RuntimeFiles {
    param(
        [ValidateSet('Deploy','Status','Backup','Restore')][string]$Operation,
        [string]$ConfigPath,
        [switch]$Apply,
        [string]$BackupId,
        [string[]]$File
    )
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $config = Read-ZovosConfig $ConfigPath
    $writing = $Apply -or $Operation -eq 'Backup'
    if ($Apply -and $config.deploymentMode -cne 'allow-apply') {
        throw 'Apply requires deploymentMode: allow-apply in the local configuration as well as -Apply.'
    }
    $lock = $null
    try {
        $context = Get-DeploymentContext $config
        if ($writing) {
            [void][IO.Directory]::CreateDirectory($context.BackupRoot)
            $lockPath = Join-Path $context.BackupRoot 'operation.lock'
            [void](Get-FileDigest $lockPath)
            $lock = [IO.File]::Open($lockPath, 'OpenOrCreate', 'ReadWrite', 'None')
            $context = Get-DeploymentContext $config
        }
        $plan = if ($Operation -eq 'Restore') { @(Get-RestorationPlan $context $BackupId $File) }
        else { @(Get-DeploymentPlan $context) }
        Write-OperationLog INFO $Operation "Mode: $(if ($writing) { 'write' } else { 'read-only' })"
        foreach ($row in $plan) {
            Write-OperationLog INFO $Operation "$($row.Key): $($row.Condition) -> $($row.Target)"
            if ($config.logLevel -eq 'DEBUG') {
                Write-OperationLog DEBUG $Operation "SHA256 expected=$($row.Expected) runtime=$($row.Actual) candidate=$($row.NewHash)"
            }
        }
        if (-not $writing) { return }
        $ok = 'Unchanged', 'New', 'Modified (repository changed)', 'Restore'
        if (@($plan | Where-Object Condition -NotIn $ok).Count) { throw 'Refusing to write while there are conflicts. See docs\troubleshooting.md.' }
        if ($Operation -eq 'Backup') {
            $owned = @($plan | Where-Object Actual)
            if (-not $owned.Count) { throw 'There are no deployed, unchanged-by-runtime files to back up.' }
            return (New-ManagedBackup $context $owned $Operation)
        }
        $changes = @($plan | Where-Object Condition -NE 'Unchanged')
        if (-not $changes.Count) { return }
        $id = New-ManagedBackup $context $changes $Operation
        Write-OperationLog INFO $Operation "Previous files preserved in backup $id (new files have no previous version)."
        foreach ($row in $changes) {
            if ($row.Key -eq 'status') {
                $collision = Find-StatusCollision $context
                if ($collision) { throw "Script name collision appeared: $collision" }
                [void](Get-SafeItem $context.Custom)
                [void][IO.Directory]::CreateDirectory($context.Custom)
            }
            Set-CheckedFile $row.Target ([string]$row.Actual) {
                param($TempPath)
                [IO.File]::Copy($row.Source, $TempPath)
            } $row.NewHash
            $context.State[$row.Key] = $row.NewHash
            Save-Metadata $context.StatePath @{
                version = 1; profilePath = $context.ProfilePath; statusPath = $context.StatusPath; hashes = $context.State
            } ([string]$context.StateHash)
            $context.StateHash = Get-FileDigest $context.StatePath
            Write-OperationLog INFO $Operation "$($row.Key) verified and recorded."
        }
    } catch {
        Write-OperationLog ERROR $Operation "Stopped: $($_.Exception.Message)"
        throw
    } finally {
        if ($lock) { $lock.Dispose() }
        Write-OperationLog INFO $Operation "Elapsed $($timer.ElapsedMilliseconds) ms."
    }
}
