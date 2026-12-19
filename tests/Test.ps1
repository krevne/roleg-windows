#requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
. "$repo\Innstillingar.ps1"
. "$repo\Register.ps1"

function Assert-True([bool]$Result, [string]$Reason) {
    if (-not $Result) { throw $Reason }
}
function Assert-Throws([scriptblock]$Action, [string]$Pattern) {
    try { & $Action } catch {
        if ($_.Exception.Message -notmatch $Pattern) { throw }
        return
    }
    throw "Expected failure matching $Pattern"
}
foreach ($file in Get-ChildItem -LiteralPath $repo -Recurse -Filter '*.ps1') {
    $errorsFound = $null
    $tokensFound = $null
    $null = [Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokensFound,[ref]$errorsFound)
    if ($errorsFound) { throw ($errorsFound | Out-String) }
}

$hive = [Microsoft.Win32.Registry]::CurrentUser
$testPath = "Software\RolegTest-$([guid]::NewGuid())"
$testKey = $hive.CreateSubKey($testPath)
try {
    foreach ($area in 'Windows','Edge') {
        $items = @(Get-RolegPlan $area)
        $backupPath = "Software\Krevne\RolegWindows\v1\$area"
        Assert-True ($items.Count -gt 5) 'Plan missing'
        Assert-True (@($items.Name | Sort-Object -Unique).Count -eq $items.Count) 'Duplicate backup ID'
        foreach ($it in $items) {
            if ($area -eq 'Edge') {
                Assert-True ($it.Path -eq 'Software\Policies\Microsoft\Edge') 'Unexpected Edge target'
            } else {
                Assert-True ($it.Path.StartsWith('Software\Microsoft\Windows\CurrentVersion\')) 'Unexpected Windows target'
            }
            Assert-True ($it.Name -notmatch 'SmartScreen|Defender|Password|Update|Firewall|SafeBrowsing') 'Out of scope'
        }
        if ($area -eq 'Edge') {
            Assert-True ($items.Name -contains 'DefaultBrowserSettingsCampaignEnabled') 'Missing campaign switch'
        }

        Invoke-RolegPlan $testKey $area Preview
        Assert-True ($null -eq $testKey.OpenSubKey($backupPath)) 'Preview created a backup'
        Assert-True ($null -eq $testKey.OpenSubKey($items[0].Path)) 'Preview wrote settings'
        Write-RolegValue $testKey $items[0] '1'
        Write-RolegValue $testKey $items[1] '0'
        Invoke-RolegPlan $testKey $area Apply
        Invoke-RolegPlan $testKey $area Apply
        foreach ($it in $items) { Assert-True ((Read-RolegValue $testKey $it) -eq '0') 'Apply failed' }
        $snapshot = Read-RolegBackup $testKey $backupPath $items
        Assert-True ($snapshot.Count -eq ($items.Count - 1)) 'Unexpected backup size'
        Assert-True ($snapshot[$items[0].Name] -eq '1') 'Lost first backup'
        Write-RolegValue $testKey $items[0] '1'
        Invoke-RolegPlan $testKey $area Apply
        Write-RolegValue $testKey $items[2] '7'
        Assert-Throws { Invoke-RolegPlan $testKey $area Undo } 'Delvis'
        Assert-True ((Read-RolegValue $testKey $items[2]) -eq '7') 'Later change was overwritten'
        Write-RolegValue $testKey $items[2] '0'
        Invoke-RolegPlan $testKey $area Undo
        Invoke-RolegPlan $testKey $area Undo
        Assert-True ((Read-RolegValue $testKey $items[0]) -eq '1') 'Original value not restored'
        Assert-True ((Read-RolegValue $testKey $items[1]) -eq '0') 'Existing zero lost'
        foreach ($it in $items[2..($items.Count - 1)]) {
            Assert-True ((Read-RolegValue $testKey $it) -eq 'missing') 'New value not removed'
        }
        # Shadow only the writer in a child scope and fail after a successful write.
        & {
            $writer = (Get-Command Write-RolegValue -CommandType Function).ScriptBlock
            $failAt = $items[3].Name
            function Write-RolegValue($Root, $Item, [string]$Value) {
                & $writer $Root $Item $Value
                if ($Item.Name -eq $failAt -and $Value -eq '0') { throw 'Injected write failure' }
            }
            Assert-Throws { Invoke-RolegPlan $testKey $area Apply } 'Injected write failure'
        }
        Assert-True ((Read-RolegValue $testKey $items[0]) -eq '1') 'Failed to roll back the initial write'
        Assert-True ((Read-RolegValue $testKey $items[2]) -eq 'missing') 'Failed to undo a new value'
        Assert-True ((Read-RolegValue $testKey $items[3]) -eq 'missing') 'Failed to roll back the failing write'
        Assert-True ((Read-RolegBackup $testKey $backupPath $items).Count -gt 0) 'No recovery copy after failure'
        # Retry with a backup from the failed run. Open a real read-only handle
        # for just one value, exercising PowerShell's wrapped SetValue exception.
        function Invoke-WithBlockedValue($modeToTest) {
            $writer = (Get-Command Write-RolegValue -CommandType Function).ScriptBlock
            $blockedName = $items[3].Name
            function Write-RolegValue($Root, $Item, [string]$Value) {
                if ($Item.Name -ne $blockedName) {
                    & $writer $Root $Item $Value
                    return
                }
                $handle = $Root.OpenSubKey($Item.Path, $false)
                try {
                    if ($Value -eq 'missing') { $handle.DeleteValue($Item.Name) }
                    else { $handle.SetValue($Item.Name, 0, [Microsoft.Win32.RegistryValueKind]::DWord) }
                } finally { $handle.Dispose() }
            }
            Invoke-RolegPlan $testKey $area $modeToTest
        }
        $messages = (Invoke-WithBlockedValue Apply 3>&1 6>&1 | Out-String -Width 500)
        Assert-True ($messages.Contains('Tilgang nekta') -and $messages.Contains($items[3].Name)) 'Missing denial diagnostic'
        Assert-True ($messages.Contains("fullført $($items.Count - 2), hoppa over 1")) 'Incorrect result counts'
        Assert-True ((Read-RolegValue $testKey $items[0]) -eq '0') 'Earlier write rolled back on denial'
        Assert-True ((Read-RolegValue $testKey $items[3]) -eq 'missing') 'Blocked value changed'
        Assert-True ((Read-RolegValue $testKey $items[4]) -eq '0') 'Did not continue after denial'
        Assert-True ((Read-RolegBackup $testKey $backupPath $items).ContainsKey($items[3].Name)) 'Existing recovery copy lost'
        Invoke-RolegPlan $testKey $area Undo
        # Fresh install, partial apply, retry and partial undo.
        Invoke-WithBlockedValue Apply
        Assert-True (-not (Read-RolegBackup $testKey $backupPath $items).ContainsKey($items[3].Name)) 'Backed up an unwritten value'
        Invoke-RolegPlan $testKey $area Apply
        Assert-Throws { Invoke-WithBlockedValue Undo } 'Delvis'
        Assert-True ((Read-RolegBackup $testKey $backupPath $items).Count -eq 1) 'Undo lost pending recovery'
        Assert-True ((Read-RolegValue $testKey $items[0]) -eq '1') 'Undo failed for unrelated value'
        Invoke-RolegPlan $testKey $area Undo
        Assert-True ((Read-RolegValue $testKey $items[3]) -eq 'missing') 'Retry of undo failed'

        $bad = $testKey.CreateSubKey($items[-1].Path)
        try { $bad.SetValue($items[-1].Name, 'unexpected string') } finally { $bad.Dispose() }
        Assert-Throws { Invoke-RolegPlan $testKey $area Apply } 'Uventa registertype'
        Assert-True ((Read-RolegValue $testKey $items[0]) -eq '1') 'Partial write during preflight'
        Save-RolegBackup $testKey $backupPath @{UnknownName='42'}
        Assert-Throws { Invoke-RolegPlan $testKey $area Undo } 'Ugyldig kopi'
        Write-Host "PASS - $area"
    }
} finally {
    $testKey.Dispose()
    $hive.DeleteSubKeyTree($testPath)
}
