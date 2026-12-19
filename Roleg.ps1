#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Windows','Edge')] [string]$Scope = 'Windows',
    [ValidateSet('Preview','Apply','Undo','Menu')] [string]$Mode = 'Preview'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT' -or [Environment]::OSVersion.Version.Build -lt 22000) {
    throw 'Dette skriptet er laga for Windows 11.'
}
if (-not [Environment]::Is64BitProcess) { throw 'Bruk 64-bits PowerShell.' }
. "$PSScriptRoot\Innstillingar.ps1"
. "$PSScriptRoot\Register.ps1"

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = [Security.Principal.WindowsPrincipal]::new($identity)
$admin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$root = [Microsoft.Win32.Registry]::CurrentUser
Write-Host "Windows $([Environment]::OSVersion.Version.Build) | $($identity.Name)"
if ($Scope -eq 'Edge') {
    $root = [Microsoft.Win32.Registry]::LocalMachine
    Write-Host 'Edge på heile PC-en. Bruk berre på ein privat PC du administrerer.'
    Write-Host 'Lokale reglar kan gi teksten «Administrert av organisasjonen».'
} else {
    Write-Host 'Windows for kontoen over. Sjekk at det er rett brukar.'
}
$mutex = [System.Threading.Mutex]::new($false, "Global\Krevne.RolegWindows.$Scope")
$held = $false
try {
    try { $held = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $held = $true }
    if (-not $held) { throw 'Eit anna oppsett køyrer. Prøv seinare.' }
    if ($Mode -eq 'Menu') {
        Invoke-RolegPlan -Root $root -Scope $Scope -Mode Preview
        if ($Scope -eq 'Edge' -and -not $admin) {
            Write-Host 'Berre førehandsvising. Ingen endringar er gjorde.' -ForegroundColor Yellow
            Write-Host 'Høgreklikk på 2-Edge.cmd og vel «Kjør som administrator» for å endre eller angre.'
            return
        }
        Write-Host 'Lista viser det skriptet vil slå av. missing betyr at verdien ikkje finst.'
        $choice = Read-Host 'Skriv JA for å bruke oppsettet, ANGRE for å hente tilbake kopien, eller trykk Enter for å avslutte'
        if ($choice -eq 'JA') { $Mode = 'Apply' }
        elseif ($choice -eq 'ANGRE') { $Mode = 'Undo' }
        else { return }
    }
    if ($Mode -ne 'Preview' -and $Scope -eq 'Edge' -and -not $admin) {
        throw 'Høgreklikk på 2-Edge.cmd og vel «Kjør som administrator».'
    }
    Invoke-RolegPlan -Root $root -Scope $Scope -Mode $Mode
    if ($Mode -ne 'Preview') {
        if ($Scope -eq 'Edge') {
            Write-Host 'Lukk Edge heilt og opne på nytt. Kontroller reglane på edge://policy.'
        } else {
            Write-Host 'Lagre arbeidet og logg ut og inn att når det passar.'
        }
    }
} finally {
    if ($held) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
