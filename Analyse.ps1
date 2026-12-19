#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateRange(1,30)][int]$Samples = 5,
    [ValidateRange(1,30)][int]$IntervalSeconds = 3,
    [string]$OutputDirectory = (Join-Path $env:LOCALAPPDATA 'RolegWindows\Rapportar'),
    [switch]$OpenReport
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) {
    throw 'Bruk 64-bits PowerShell i Windows.'
}
. "$PSScriptRoot\Innstillingar.ps1"
. "$PSScriptRoot\Register.ps1"
. "$PSScriptRoot\Rapport.ps1"

# Collect the measurements before the relatively expensive app inventory.
$started = Get-Date
$notes = [System.Collections.Generic.List[string]]::new()
$lines = [System.Collections.Generic.List[string]]::new()
Write-Host 'Lèt programma gå som vanleg. Måler ressursbruk utan å endre innstillingar.'
$system = @(Read-RolegSection 'System' {
    Get-CimInstance Win32_OperatingSystem -Property BuildNumber,TotalVisibleMemorySize,LastBootUpTime
})
$lines.Add('Roleg Windows | Lokal analyse')
$lines.Add($started.ToString('yyyy-MM-dd HH:mm:ss'))
if ($system.Count) {
    $uptime = [math]::Floor(($started - $system[0].LastBootUpTime).TotalMinutes)
    $total = [math]::Round($system[0].TotalVisibleMemorySize / 1024)
    $lines.Add("Windows-bygg $($system[0].BuildNumber) | $total MiB fysisk minne for Windows | $uptime minutt sidan oppstart")
}
$readings = @(
    for ($i = 1; $i -le $Samples; $i++) {
        if ($i -gt 1) { Start-Sleep -Seconds $IntervalSeconds }
        Write-Host "Måling $i av $Samples"
        $cpu = Read-RolegSection 'Prosessor' {
            $counter = Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -Property PercentProcessorTime
            if ($null -eq $counter.PercentProcessorTime) { throw 'CPU' }
            [int]$counter.PercentProcessorTime
        }
        Read-RolegSection 'Minne' {
            $mem = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory -Property AvailableBytes,CommittedBytes,CommitLimit,PoolNonpagedBytes,PagesInputPersec
            if ($null -eq $mem.AvailableBytes) { throw 'RAM' }
            [pscustomobject]@{
                Tid = (Get-Date).ToString('HH:mm:ss')
                'CPU_%' = $cpu
                Ledig = [math]::Round($mem.AvailableBytes / 1MB)
                Tildelt = [math]::Round($mem.CommittedBytes / 1MB)
                Grense = [math]::Round($mem.CommitLimit / 1MB)
                Fast = [math]::Round($mem.PoolNonpagedBytes / 1MB)
                'Sider/s' = $mem.PagesInputPersec
            }
        }
    }
)
$raw = @(Read-RolegSection 'Prosessar' {
    Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -Property Name,IDProcess,WorkingSetPrivate,PrivateBytes |
        Where-Object { $_.IDProcess -gt 0 -and $_.Name -ne '_Total' } |
        Select-Object Name,IDProcess,WorkingSetPrivate,PrivateBytes
})
$groups = @(Read-RolegSection 'Prosessgrupper' { Group-RolegMemory $raw })
if (-not $groups.Count) { $notes.Add('Ingen prosessmålingar tilgjengelege.') }
$lines.Add('')
$lines.Add('1. Ressursbruk under målinga (MiB)')
if ($readings.Count) {
    $range = $readings | Measure-Object Ledig -Minimum -Average -Maximum
    $lines.Add(('Tilgjengeleg RAM, min / snitt / maks = {0} / {1:N0} / {2} MiB' -f $range.Minimum,$range.Average,$range.Maximum))
}
Add-RolegTable $lines $readings
$lines.Add('Ledig inkluderer minne i ventemodus. Tildelt og Grense gjeld virtuelt minne (commit).')
$lines.Add('Fast er ikkje-vekslebart kjerneminne. Sider/s omfattar òg lesing frå programfiler.')
$lines.Add('Målingane omfattar PowerShell. Ta fleire målingar med dei same programma opne ved samanlikning.')
$lines.Add('')
$lines.Add('2. Prosessar etter privat fysisk minne (MiB), siste måling')
$lines.Add('Fleire prosessar med same namn er samla. Delt minne er utelate frå RAM-kolonnen.')
$lines.Add('Privat er privat tildelt minne, også det som ikkje ligg i RAM. Ikkje legg saman kolonnane.')
Add-RolegTable $lines $groups

Write-Host 'Les innstillingar, tenester og applister.'
$lines.Add('')
$lines.Add('3. Kontroll av registerverdiane frå dei to oppsetta')
foreach ($scope in 'Windows','Edge') {
    $root = [Microsoft.Win32.Registry]::CurrentUser
    if ($scope -eq 'Edge') { $root = [Microsoft.Win32.Registry]::LocalMachine }
    $items = @(Get-RolegPlan $scope)
    $matches = 0
    foreach ($item in $items) {
        $value = Read-RolegSection $item.Name { Read-RolegValue $root $item }
        if ($value -eq '0') { $matches++; continue }
        if ($null -eq $value) { $value = 'ukjend' }
        if ($value -eq 'missing') { $value = 'ikkje sett' }
        $lines.Add("  $scope | $($item.Label) [$($item.Name)] = $value")
    }
    $lines.Add("$scope | $matches av $($items.Count) registerverdiar samsvarer med oppsettet.")
}
$lines.Add('Kontroller aktive reglar på edge://policy. Widgetknappen kan vere skjult manuelt.')
$lines.Add('')
$lines.Add('4. Tenester som køyrer')
$lines.Add('Prosessar kan ha fleire tenester. Minne er difor ikkje rekna per teneste.')
$names = @{}
foreach ($row in $raw) { $names[[int]$row.IDProcess] = $row.Name -replace '#\d+$','' }
$services = @(Read-RolegSection 'Tenester' {
    Get-CimInstance Win32_Service -Filter "State='Running'" -Property Name,StartMode,ProcessId |
        ForEach-Object {
            [pscustomobject]@{
                Teneste = ($_.Name -replace '_[0-9a-f]{5,}$','_*')
                Start = $_.StartMode
                Prosess = $names[[int]$_.ProcessId]
            }
        } | Sort-Object Teneste
})
Add-RolegTable $lines $services

$lines.Add('')
$lines.Add('5. Installerte program med synleg namn i avinstalleringslista')
$apps = @(Read-RolegSection 'Installerte program' { Get-RolegDesktopApps })
Add-RolegNames $lines $apps
$lines.Add('')
$lines.Add('6. App-pakkar for denne brukaren, utan rammeverk og ressurspakkar')
$packages = @(Read-RolegSection 'App-pakkar' {
    Get-AppxPackage -PackageTypeFilter Main -ErrorAction Stop -WarningAction SilentlyContinue |
        Select-Object -ExpandProperty Name
})
Add-RolegNames $lines $packages
$lines.Add('')
$lines.Add('At eit program er installert, betyr ikkje at det brukar minne no.')
$lines.Add('Les gjennom namna før du deler rapporten. Ingen data blir lasta opp av skriptet.')
if ($notes.Count) {
    $lines.Add('')
    $lines.Add('Ufullstendige målingar')
    foreach ($note in ($notes | Sort-Object -Unique)) {
        $lines.Add($note)
        Write-Warning $note
    }
}
$null = [System.IO.Directory]::CreateDirectory($OutputDirectory)
$fileName = 'Roleg-{0}-{1}.txt' -f $started.ToString('yyyyMMdd-HHmmss'),[guid]::NewGuid().ToString('N').Substring(0,8)
$filePath = [IO.Path]::Combine([IO.Path]::GetFullPath($OutputDirectory), $fileName)
$stream = [IO.File]::Open($filePath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
try {
    $writer = [IO.StreamWriter]::new($stream,[Text.UTF8Encoding]::new($true))
    try { foreach ($line in $lines) { $writer.WriteLine($line) } }
    finally { $writer.Dispose() }
} finally { $stream.Dispose() }
Write-Host "Rapport lagra i $filePath"
Write-Host ''
Write-Host 'Samandrag av målinga'
if ($readings.Count) {
    Write-Host ('Tilgjengeleg RAM, min / snitt / maks = {0} / {1:N0} / {2} MiB' -f $range.Minimum,$range.Average,$range.Maximum)
    $withCpu = @($readings | Where-Object { $null -ne $_.'CPU_%' })
    if ($withCpu.Count) {
        $meanCpu = ($withCpu | Measure-Object -Property 'CPU_%' -Average).Average
        Write-Host ('CPU i snitt = {0:N0} %' -f $meanCpu)
    }
}
if ($groups.Count) {
    Write-Host 'Størst privat fysisk minne (MiB), inkludert analyseprogrammet'
    Write-Host ($groups | Select-Object -First 8 -Property Prosess,Tal,RAM | Format-Table -AutoSize | Out-String)
}
if ($notes.Count) { Write-Host 'Nokre data manglar. Sjå slutten av rapporten.' }
if ($OpenReport) { Start-Process -FilePath "$env:SystemRoot\System32\notepad.exe" -ArgumentList ('"{0}"' -f $filePath) }
$filePath
