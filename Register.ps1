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
    try {
        foreach ($change in $changes) {
            if ((Read-RolegValue $Root $change.Item) -ne $change.Before) {
                throw "Verdien vart endra under køyring. $($change.Item.Name)"
            }
            $attempted += $change
            Write-RolegValue $Root $change.Item $change.After
        }
    } catch {
        $failure = $_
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
    if ($Mode -eq 'Undo' -and $oldCount -gt 0) {
        foreach ($name in @($saved.Keys)) {
            if ($name -notin $skipped) { $saved.Remove($name) }
        }
        Save-RolegBackup $Root $path $saved
        if ($skipped.Count -gt 0) { throw 'Delvis tilbakeført. Sjå åtvaringane over.' }
    }
}
