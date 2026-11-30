[CmdletBinding()]
param([string]$ConfigPath)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\RuntimeFiles.ps1"
Invoke-RuntimeFiles -Operation Backup -ConfigPath $ConfigPath
