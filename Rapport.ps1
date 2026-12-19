function Read-RolegSection([string]$Name,[scriptblock]$Query) {
    try { & $Query }
    catch {
        # Raw error messages may contain a user name or local path.
        $notes.Add("$Name kunne ikkje lesast ($($_.Exception.GetType().Name)).")
    }
}

function Group-RolegMemory([array]$Rows) {
    $Rows | Group-Object -Property { $_.Name -replace '#\d+$','' } | ForEach-Object {
        $ram = ($_.Group | Measure-Object -Property WorkingSetPrivate -Sum).Sum
        $privateBytes = ($_.Group | Measure-Object -Property PrivateBytes -Sum).Sum
        [pscustomobject]@{
            Prosess = $_.Name
            Tal = $_.Count
            RAM = [math]::Round($ram / 1MB,1)
            Privat = [math]::Round($privateBytes / 1MB,1)
        }
    } | Sort-Object -Property @{Expression='RAM';Descending=$true},Prosess
}

function Get-RolegDesktopApps {
    # Read display names directly. Do not run MSI checks or retrieve uninstall commands.
    foreach ($hive in [Microsoft.Win32.Registry]::LocalMachine, [Microsoft.Win32.Registry]::CurrentUser) {
        foreach ($prefix in 'Software','Software\WOW6432Node') {
            $appsKey = $hive.OpenSubKey("$prefix\Microsoft\Windows\CurrentVersion\Uninstall")
            if ($null -eq $appsKey) { continue }
            try {
                foreach ($id in $appsKey.GetSubKeyNames()) {
                    $app = $appsKey.OpenSubKey($id)
                    if ($null -eq $app) { continue }
                    try {
                        if ($app.GetValue('SystemComponent',0) -eq 1) { continue }
                        $title = $app.GetValue('DisplayName',$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                        if ($title -is [string] -and $title.Trim()) { $title.Trim() }
                    } finally { $app.Dispose() }
                }
            } finally { $appsKey.Dispose() }
        }
    }
}

function Add-RolegTable($Lines,[array]$Rows) {
    if ($Rows.Count -eq 0) { $Lines.Add('Ingen data.'); return }
    $Lines.Add(($Rows | Format-Table -AutoSize | Out-String -Width 160).TrimEnd())
}

function Add-RolegNames($Lines,[array]$Names) {
    if ($Names.Count -eq 0) { $Lines.Add('Ingen oppføringar.'); return }
    foreach ($name in ($Names | Sort-Object -Unique)) {
        $Lines.Add('  ' + ($name -replace '[\x00-\x1f]',' '))
    }
}
