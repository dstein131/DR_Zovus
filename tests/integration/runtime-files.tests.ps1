$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('Zovos test ' + [guid]::NewGuid().ToString('N'))
$runtime = Join-Path $fixture 'Lich fixture'
$scripts = Join-Path $runtime 'scripts'
$profiles = Join-Path $scripts 'profiles'
$custom = Join-Path $scripts 'custom'
$state = Join-Path $fixture 'backup files'
$profile = Join-Path $profiles 'Zovos-setup.yaml'
$status = Join-Path $custom 'zovos-status.lic'
$configPath = Join-Path $fixture 'environment.json'
$deploy = Join-Path $repo 'tools\deploy.ps1'
$restore = Join-Path $repo 'tools\restore.ps1'
$backup = Join-Path $repo 'tools\backup.ps1'

function Assert($Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}

function Assert-Throws([scriptblock]$Action, [string]$Pattern) {
    try { & $Action | Out-Null }
    catch {
        if ($_.Exception.Message -like $Pattern) { return }
        throw
    }
    throw "Expected an error matching: $Pattern"
}

function Set-FixtureConfig {
    $config | ConvertTo-Json | Set-Content -LiteralPath $configPath -Encoding UTF8
}

try {
    [void][IO.Directory]::CreateDirectory($profiles)
    [void][IO.Directory]::CreateDirectory((Join-Path $runtime 'data'))
    New-Item -ItemType File -Path (Join-Path $runtime 'lich.rbw') | Out-Null
    Set-Content -LiteralPath (Join-Path $profiles 'base.yaml') -Value '{}'
    Set-Content -LiteralPath (Join-Path $profiles 'base-empty.yaml') -Value '{}'
    $unrelated = Join-Path $profiles 'Other-setup.yaml'
    Set-Content -LiteralPath $unrelated -Value 'unrelated'
    $config = Get-Content -LiteralPath (Join-Path $repo 'config\environment.example.json') -Raw | ConvertFrom-Json
    $config.lichRoot = $runtime
    $config.backupDirectory = $state
    Set-FixtureConfig

    & $deploy -ConfigPath $configPath
    Assert (-not (Test-Path -LiteralPath $state)) 'Preview wrote a backup or manifest.'
    Assert (-not (Test-Path -LiteralPath $custom)) 'Preview created a custom directory.'
    Assert (-not (Test-Path -LiteralPath $profile)) 'Preview wrote the profile.'
    Assert-Throws { & $deploy -ConfigPath $configPath -Apply } '*deploymentMode*'
    Assert-Throws { & $deploy -ConfigPath $configPath -Preview -Apply } '*Parameter set cannot be resolved*'

    $config.deploymentMode = 'allow-apply'
    Set-FixtureConfig
    Set-Content -LiteralPath $profile -Value 'existing profile'
    Assert-Throws { & $deploy -ConfigPath $configPath -Apply } '*conflicts*'
    Assert ((Get-Content -LiteralPath $profile) -eq 'existing profile') 'Unowned profile changed.'
    Remove-Item -LiteralPath $profile
    $collision = Join-Path $scripts 'zovos-status.lic'
    Set-Content -LiteralPath $collision -Value 'unrelated script'
    Assert-Throws { & $deploy -ConfigPath $configPath -Apply } '*conflicts*'
    Assert (-not (Test-Path -LiteralPath $profile)) 'A script conflict still installed the profile.'
    Remove-Item -LiteralPath $collision

    & $deploy -ConfigPath $configPath -Apply
    Assert (Test-Path -LiteralPath $status) 'Apply did not install status.'
    $original = (Get-FileHash -LiteralPath $profile).Hash
    & $deploy -ConfigPath $configPath -Apply
    Assert (@(Get-ChildItem -LiteralPath $state -Directory).Count -eq 1) 'No-op apply made another backup.'
    $backupId = & $backup -ConfigPath $configPath
    Assert ($backupId -match '^\d{8}T\d{9}Z-') 'Backup did not produce an ID.'

    Add-Content -LiteralPath $profile -Value '# manual drift'
    Assert-Throws { & $deploy -ConfigPath $configPath -Apply } '*conflicts*'
    Assert-Throws { & $restore -ConfigPath $configPath -BackupId $backupId -Apply } '*conflicts*'
    Assert ((Get-Content -LiteralPath $profile -Raw).Contains('manual drift')) 'Drift was overwritten.'
    Remove-Item -LiteralPath $profile
    & $restore -ConfigPath $configPath -BackupId $backupId -File profile
    Assert (-not (Test-Path -LiteralPath $profile)) 'Restore preview wrote a file.'
    & $restore -ConfigPath $configPath -BackupId $backupId -File profile -Apply
    Assert ((Get-FileHash -LiteralPath $profile).Hash -eq $original) 'Restore did not restore the original bytes.'
    Assert ((Get-Content -LiteralPath $unrelated) -eq 'unrelated') 'Unrelated profile was modified.'

    # A previous owned revision restores over a different, clean owned version.
    $manifestPath = Join-Path $state 'deployment.json'
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    Add-Content -LiteralPath $profile -Value '# simulated prior repository revision'
    $manifest.hashes.profile = (Get-FileHash -LiteralPath $profile).Hash
    $manifest | ConvertTo-Json | Set-Content -LiteralPath $manifestPath -Encoding UTF8
    & $restore -ConfigPath $configPath -BackupId $backupId -Apply
    Assert ((Get-FileHash -LiteralPath $profile).Hash -eq $original) 'Replacement restore failed.'

    Set-Content -LiteralPath (Join-Path (Join-Path $state $backupId) 'status') -Value 'corrupted backup'
    Assert-Throws { & $restore -ConfigPath $configPath -BackupId $backupId } '*integrity check failed*'
    Assert-Throws { & $restore -ConfigPath $configPath -BackupId '..\outside' } '*valid backup ID*'

    $config.lichCustomScriptsDir = $state
    Set-FixtureConfig
    Assert-Throws { & $deploy -ConfigPath $configPath } '*loads custom scripts under*'
    $config.lichCustomScriptsDir = $null
    $config.lichScriptsDir = 'C:\directory\..\other'
    Set-FixtureConfig
    Assert-Throws { & $deploy -ConfigPath $configPath } '*Invalid or ambiguous path*'
    $config.lichScriptsDir = $scripts + '\'
    $config.lichProfilesDir = $profiles + '\'
    Set-FixtureConfig
    & $deploy -ConfigPath $configPath -Preview
    $junction = Join-Path $fixture 'scripts alias'
    New-Item -ItemType Junction -Path $junction -Target $scripts | Out-Null
    try {
        $config.lichScriptsDir = $junction
        $config.lichProfilesDir = $null
        Set-FixtureConfig
        Assert-Throws { & $deploy -ConfigPath $configPath } '*Refusing reparse point*'
    } finally {
        [IO.Directory]::Delete($junction)
    }
    $config.lichScriptsDir = $scripts
    Set-FixtureConfig
    $instanceData = Join-Path $runtime 'data\DRFixture'
    [void][IO.Directory]::CreateDirectory($instanceData)
    Set-Content -LiteralPath (Join-Path $instanceData 'Zovos-setup.yaml') -Value 'instance-specific'
    Assert-Throws { & $deploy -ConfigPath $configPath } '*Possible instance-specific Zovos profile*'
    'Runtime tooling integration passed (temporary files only).'
} finally {
    if (Test-Path -LiteralPath $fixture) { Remove-Item -LiteralPath $fixture -Recurse -Force }
}
