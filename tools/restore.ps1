[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$BackupId,
    [ValidateSet('profile','status')][string[]]$File,
    [string]$ConfigPath,
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\RuntimeFiles.ps1"
Invoke-RuntimeFiles -Operation Restore -ConfigPath $ConfigPath -BackupId $BackupId -File $File -Apply:$Apply
