#requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
. "$repo\Rapport.ps1"
$fake = @(
    [pscustomobject]@{ Name='demo'; WorkingSetPrivate=1MB; PrivateBytes=4MB }
    [pscustomobject]@{ Name='other'; WorkingSetPrivate=2MB; PrivateBytes=8MB }
    [pscustomobject]@{ Name='demo#12'; WorkingSetPrivate=2MB; PrivateBytes=2MB }
)
$table = @(Group-RolegMemory $fake)
if ($table.Count -ne 2 -or $table[0].Prosess -ne 'demo' -or $table[0].Tal -ne 2 -or
    $table[0].RAM -ne 3 -or $table[0].Privat -ne 6) { throw 'Unexpected process totals' }
$notes = [System.Collections.Generic.List[string]]::new()
$null = Read-RolegSection 'Test' { throw 'sensitive text' }
if ($notes.Count -ne 1 -or $notes[0].Contains('sensitive text')) { throw 'Missing or unfiltered error' }

$folder = Join-Path $env:TEMP ("Roleg test " + [guid]::NewGuid())
try {
    $screen = Join-Path $env:TEMP ("Roleg-" + [guid]::NewGuid() + '.txt')
    $file = & "$repo\Analyse.ps1" -OutputDirectory $folder -Samples 2 -IntervalSeconds 1 6> $screen
    $summary = Get-Content -LiteralPath $screen -Raw
    foreach ($label in 'CPU i snitt','Tilgjengeleg RAM','Prosess','Tal') {
        if (-not $summary.Contains($label)) { throw "Missing summary field $label" }
    }
    if ($file -isnot [string] -or -not (Test-Path -LiteralPath $file -PathType Leaf)) { throw 'Report missing' }
    $report = [IO.File]::ReadAllText($file)
    foreach ($phrase in 'Tilgjengeleg RAM','CPU_%','Prosess','Privat','av 20 registerverdiar','av 9 registerverdiar','Teneste','Installerte program','App-pakkar') {
        if (-not $report.Contains($phrase)) { throw "Missing $phrase" }
    }
    if ([regex]::Matches($report,'(?m)^\s*\d\d:\d\d:\d\d\s+\d+').Count -ne 2) { throw 'Missing CPU or RAM samples' }
    if ($report -notmatch '(?im)^\s*svchost\s+\d+\s+' -or $report -notmatch '(?im)^\s*RpcSs\s+') {
        throw 'Missing process or service data'
    }
    if ($report.Contains($env:USERPROFILE) -or $report.Contains($folder)) { throw 'Local path in report' }
    if ($report -match '(?im)^(System|Prosessor|Minne|Prosessar|Prosessgrupper|Tenester|Installerte program) kunne ikkje') {
        throw 'Required inventory source unavailable'
    }
    if ($report -match '(?im)^App-pakkar kunne ikkje') { Write-Warning 'Appx unavailable on this host' }
    # The launcher is intentionally separate. Exercise the no-CIM case without opening Notepad.
    & {
        function Get-CimInstance { throw 'sensitive text' }
        $second = & "$repo\Analyse.ps1" -OutputDirectory $folder -Samples 1
        $partial = [IO.File]::ReadAllText($second)
        if ($second -eq $file -or $partial.Contains('sensitive text') -or $partial -notmatch 'Ufullstendige målingar') {
            throw 'Incorrect partial report'
        }
    }
    Write-Host 'PASS - analyse'
} finally {
    if (Test-Path -LiteralPath $screen) { Remove-Item -LiteralPath $screen -Force }
    if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force }
}
