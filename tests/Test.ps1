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
        Invoke-RolegPlan $testKey $area Undo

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
