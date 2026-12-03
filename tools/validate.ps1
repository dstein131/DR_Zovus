[CmdletBinding()]
param(
    [ValidateSet('All','Ruby','Yaml','Tests','Repository')][string]$Check = 'All',
    [string]$RubyExecutable
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Environment.ps1"

function Invoke-Ruby([string[]]$Arguments) {
    & $ruby @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Ruby exited $LASTEXITCODE running: $($Arguments -join ' ')" }
}

Push-Location -LiteralPath $RepoRoot
try {
    if ($Check -in @('All','Repository')) {
        [void](Read-ZovosConfig (Join-Path $RepoRoot 'config\environment.example.json'))
        $paths = & git ls-files --cached --others --exclude-standard
        if ($LASTEXITCODE -ne 0) { throw 'git ls-files failed.' }
        foreach ($path in ($paths | Sort-Object -Unique)) {
            if ($path -match '(^|/)(\.local|backups?|logs?|lich5|Ruby4Lich5)(/|$)|(^|/)(\.env|accounts?|secrets?|credentials|session-tokens)(?:\.[^/]+)?$|\.(?:local\.json|sqlite3?|db(?:-wal|-shm)?|exe|dll|log|pfx|p12|key|pem)$') {
                throw "File not allowed in Git: $path"
            }
            if ((Test-Path -LiteralPath $path -PathType Leaf) -and
                (Select-String -LiteralPath $path -Encoding UTF8 -Pattern '-----BEGIN (?:[A-Z]+ )*PRIVATE KEY-----','(?:gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{40,}|AKIA[A-Z0-9]{16})' -Quiet)) {
                throw "Potential secret in $path (value suppressed)."
            }
        }
        foreach ($file in Get-ChildItem -LiteralPath @('tools','tests') -Recurse -Filter '*.ps1' -File) {
            $tokens = $null
            $parseErrors = $null
            [void][Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$parseErrors)
            if ($parseErrors) { throw "$($file.Name): $($parseErrors -join '; ')" }
        }
        $required = @('README.md', 'CHANGELOG.md', '.github\copilot-instructions.md')
        $required += @('architecture','installation','character','combat-empath','training-plan','upstream-reference',
            'scripting-conventions','troubleshooting','roadmap','training-coverage-audit','live-validation') | ForEach-Object { "docs\$_.md" }
        foreach ($file in $required) {
            if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Required document missing: $file" }
        }
        'PowerShell syntax, configuration, required documents, and basic secret hygiene passed.'
    }

    if ($Check -ne 'Repository') {
        $local = Join-Path $RepoRoot 'config\environment.local.json'
        if (-not $RubyExecutable -and (Test-Path -LiteralPath $local)) {
            $RubyExecutable = (Read-ZovosConfig $local).rubyExecutable
        }
        $ruby = Resolve-RubyExecutable $RubyExecutable
    }
    if ($Check -in @('All','Ruby')) {
        foreach ($file in Get-ChildItem -LiteralPath @('scripts','tools','tests') -Recurse -File |
            Where-Object Extension -In @('.lic','.rb')) {
            Invoke-Ruby @('-c', $file.FullName)
        }
    }
    if ($Check -in @('All','Yaml')) { Invoke-Ruby @('tools\check_yaml.rb') }
    if ($Check -in @('All','Tests')) {
        foreach ($test in Get-ChildItem -LiteralPath 'tests\unit' -Filter '*_test.rb' -File | Sort-Object Name) {
            Invoke-Ruby @($test.FullName)
        }
        & '.\tests\integration\runtime-files.tests.ps1'
    }
} finally {
    Pop-Location
}
