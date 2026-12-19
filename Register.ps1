# Root is the registry hive in production, a disposable subtree in tests.
function Read-RolegValue($Root, $Item) {
    $key = $Root.OpenSubKey($Item.Path)
    if ($null -eq $key) { return 'missing' }
    try {
        if ($key.GetValueNames() -notcontains $Item.Name) { return 'missing' }
        if ($key.GetValueKind($Item.Name) -ne [Microsoft.Win32.RegistryValueKind]::DWord) {
            throw "Uventa registertype for $($Item.Name). Avbryt."
        }
        return [string]$key.GetValue($Item.Name)
    } finally { $key.Dispose() }
}

function Write-RolegValue($Root, $Item, [string]$Value) {
    $key = $Root.CreateSubKey($Item.Path)
    try {
        if ($Value -eq 'missing') {
            $key.DeleteValue($Item.Name, $false)
        } else {
            $key.SetValue($Item.Name, [int]$Value, [Microsoft.Win32.RegistryValueKind]::DWord)
        }
    } finally { $key.Dispose() }
    if ((Read-RolegValue $Root $Item) -ne $Value) { throw "Kunne ikkje verifisere $($Item.Name)" }
}

function Read-RolegBackup($Root, $Path, $Plan) {
    $saved = @{}
    $key = $Root.OpenSubKey($Path)
    if ($null -eq $key) { return $saved }
    try {
        if ($key.GetValueNames() -notcontains 'Original') { return $saved }
        if ($key.GetValueKind('Original') -ne [Microsoft.Win32.RegistryValueKind]::String) { throw 'Ugyldig kopitype' }
        $doc = ConvertFrom-Json -InputObject $key.GetValue('Original') -ErrorAction Stop
        if ($null -eq $doc -or $doc -isnot [pscustomobject]) { throw 'Ugyldig kopi' }
        # The backup stores values only. Paths are always taken from the code.
        foreach ($entry in $doc.PSObject.Properties) {
            $v = $entry.Value
            if ($entry.Name -cnotin $Plan.Name -or $v -isnot [string] -or
                ($v -cne 'missing' -and ($v -notmatch '^-?[0-9]+$' -or [string][int]$v -cne $v))) {
                throw "Ugyldig kopi for $($entry.Name)"
            }
            $saved[$entry.Name] = $v
        }
        if ($saved.Count -eq 0) { throw 'Tom kopi' }
        return $saved
    } finally { $key.Dispose() }
}

function Save-RolegBackup($Root, $Path, $Saved) {
    $key = $Root.CreateSubKey($Path)
    try {
        if ($Saved.Count -eq 0) {
            $key.DeleteValue('Original', $false)
        } else {
            $json = ConvertTo-Json -InputObject $Saved -Compress
            $key.SetValue('Original', $json, [Microsoft.Win32.RegistryValueKind]::String)
            $key.Flush()
            if ($key.GetValue('Original') -cne $json) { throw 'Kunne ikkje verifisere kopien' }
        }
    } finally { $key.Dispose() }
}

function Test-RolegAccessDenied([Exception]$Exception) {
    # PowerShell wraps RegistryKey exceptions in MethodInvocationException.
    # Check types rather than the localised exception message.
    while ($null -ne $Exception) {
        if ($Exception -is [System.UnauthorizedAccessException] -or
            $Exception -is [System.Security.SecurityException]) { return $true }
        $Exception = $Exception.InnerException
    }
    return $false
}

function Invoke-RolegPlan {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [Microsoft.Win32.RegistryKey]$Root,
        [Parameter(Mandatory)] [ValidateSet('Windows','Edge')] [string]$Scope,
        [Parameter(Mandatory)] [ValidateSet('Preview','Apply','Undo')] [string]$Mode
    )
    $ErrorActionPreference = 'Stop'
    $plan = @(Get-RolegPlan $Scope)
    $path = "Software\Krevne\RolegWindows\v1\$Scope"
    $saved = Read-RolegBackup $Root $path $plan
    $oldCount = $saved.Count
    $originalNames = @($saved.Keys)
    $changes = @()
    $skipped = @()

    foreach ($item in $plan) {
        $name = $item.Name
        $now = Read-RolegValue $Root $item
        $target = '0'
        if ($Mode -eq 'Undo') {
            if (-not $saved.ContainsKey($name)) { continue }
            $target = $saved[$name]
            if ($now -ne '0' -and $now -ne $target) {
                $skipped += $name
                Write-Warning "Endra utanfor skriptet. Beheld $name og kopien."
                continue
            }
        }
        if ($now -eq $target) { continue }
        if (-not $saved.ContainsKey($name)) { $saved[$name] = $now }
        $changes += [pscustomobject]@{ Item = $item; Before = $now; After = $target }
        Write-Host ("{0}  [{1}]  {2} -> {3}" -f $item.Label,$name,$now,$target)
    }
    Write-Host "$Scope / $Mode - $($changes.Count) endringar. $oldCount verdiar i tidlegare kopi."
    if ($Mode -eq 'Preview') { return }

    if ($Mode -eq 'Apply' -and $saved.Count -gt $oldCount) {
        Save-RolegBackup $Root $path $saved
    }
    $attempted = @()
    $denied = @()
    try {
        foreach ($change in $changes) {
            if ((Read-RolegValue $Root $change.Item) -ne $change.Before) {
                throw "Verdien vart endra under køyring. $($change.Item.Name)"
            }
            $attempted += $change
            try {
                Write-RolegValue $Root $change.Item $change.After
            } catch {
                if (-not (Test-RolegAccessDenied $_.Exception)) { throw }
                # Only skip a rejected write if the original value is still intact.
                if ((Read-RolegValue $Root $change.Item) -ne $change.Before) { throw }
                $blocked = $change.Item
                $denied += $blocked.Name
                $skipped += $blocked.Name
                Write-Warning "Tilgang nekta. Hoppar over $($blocked.Label) [$($blocked.Path)\$($blocked.Name)]."
                if ($blocked.Name -eq 'TaskbarDa') {
                    Write-Host 'Du kan slå av Widgetar under Innstillingar > Personalisering > Oppgåvelinje.'
                }
            }
        }
    } catch {
        $failure = $_
        Write-Warning "Feil ved $($change.Item.Label) [$($change.Item.Path)\$($change.Item.Name)]. Prøver å rulle tilbake."
        [array]::Reverse($attempted)
        foreach ($change in $attempted) {
            try {
                if ((Read-RolegValue $Root $change.Item) -eq $change.After) {
                    Write-RolegValue $Root $change.Item $change.Before
                }
            } catch { Write-Warning "Tilbakerulling feila for $($change.Item.Name). Kopien er bevart." }
        }
        throw $failure
    }
    if ($Mode -eq 'Apply' -and $denied.Count -gt 0) {
        # Never discard a recovery copy from a previous run.
        foreach ($name in $denied) {
            if ($name -notin $originalNames) { $saved.Remove($name) }
        }
        Save-RolegBackup $Root $path $saved
    }
    Write-Host ("{0} / {1} - fullført {2}, hoppa over {3}." -f $Scope,$Mode,($changes.Count - $denied.Count),$skipped.Count)
    if ($Mode -eq 'Undo' -and $oldCount -gt 0) {
        foreach ($name in @($saved.Keys)) {
            if ($name -notin $skipped) { $saved.Remove($name) }
        }
        Save-RolegBackup $Root $path $saved
        if ($skipped.Count -gt 0) { throw 'Delvis tilbakeført. Sjå åtvaringane over.' }
    }
}
