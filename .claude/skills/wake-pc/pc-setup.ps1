# One-time PC setup for /wake-pc (Windows PowerShell 5.1; no administrator rights needed):
#   powershell -ExecutionPolicy Bypass -File .claude\skills\wake-pc\pc-setup.ps1
# 1. Claude desktop starts at every login, so its Remote Control is ready after a wake from shutdown.
# 2. Only when Autologon (Sysinternals) is on: the screen locks right after every login. Windows then logs in by
#    itself after a cold boot, and the lock keeps the desktop closed. Apps keep running while the screen is locked.
#    Without Autologon the lock would ask for the password a second time, so the script skips it; run it again
#    after setting up Autologon.
# Both are scheduled tasks for the current user; run it again to update them. -Remove deletes them.
param([switch]$Remove)
$ErrorActionPreference = 'Stop'
$user = "$env:USERDOMAIN\$env:USERNAME"
$names = 'Claude wake - start Claude', 'Claude wake - lock after login'

if ($Remove) {
    foreach ($n in $names) { Unregister-ScheduledTask -TaskName $n -Confirm:$false -ErrorAction SilentlyContinue }
    Write-Host 'Removed the two tasks.'
    exit 0
}

$app = Get-StartApps | Where-Object { $_.Name -eq 'Claude' } | Select-Object -First 1
if (-not $app) { throw 'Claude desktop is not in the Start menu. Install it from claude.ai/download first.' }

$trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit 0
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited

$t = $trigger.Clone(); $t.Delay = 'PT10S'
Register-ScheduledTask -TaskName $names[0] -Force -Trigger $t -Settings $settings -Principal $principal `
    -Action (New-ScheduledTaskAction -Execute 'explorer.exe' -Argument "shell:AppsFolder\$($app.AppID)") | Out-Null

Write-Host "Claude ($($app.AppID)) starts at login."

$auto = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -ErrorAction SilentlyContinue).AutoAdminLogon
if ($auto -eq '1') {
    $t = $trigger.Clone(); $t.Delay = 'PT5S'
    Register-ScheduledTask -TaskName $names[1] -Force -Trigger $t -Settings $settings -Principal $principal `
        -Action (New-ScheduledTaskAction -Execute 'rundll32.exe' -Argument 'user32.dll,LockWorkStation') | Out-Null
    Write-Host 'Autologon is on: the screen locks right after login.'
} else {
    Unregister-ScheduledTask -TaskName $names[1] -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host 'Autologon is off: no screen lock task. Set up Autologon (Sysinternals), then run this script again.'
}
Write-Host 'Wake from full shutdown also needs Wake-on-LAN in the BIOS (by hand).'
