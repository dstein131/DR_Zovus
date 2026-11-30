[CmdletBinding(DefaultParameterSetName = 'Preview')]
param(
    [string]$ConfigPath,
    [Parameter(ParameterSetName = 'Apply')][switch]$Apply,
    [Parameter(ParameterSetName = 'Preview')][switch]$Preview
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\RuntimeFiles.ps1"
Invoke-RuntimeFiles -Operation Deploy -ConfigPath $ConfigPath -Apply:$Apply
