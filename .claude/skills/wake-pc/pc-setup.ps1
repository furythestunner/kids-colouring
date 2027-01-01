# One-time PC setup for /wake-pc (Windows PowerShell 5.1; no administrator rights needed):
#   powershell -ExecutionPolicy Bypass -File .claude\skills\wake-pc\pc-setup.ps1
# 1. Claude desktop starts at every login, so its Remote Control is ready after a wake from shutdown.
# 2. Claude desktop restarts after every wake from sleep: the app keeps running through sleep, but its Remote
#    Control does not reconnect (seen 2026-12-16: the PC was on, the app open, the PC sessions "computer
#    unreachable"). A fresh start connects again, and the PC sessions come back.
# 3. Only when Autologon (Sysinternals) is on: the screen locks right after every login. Windows then logs in by
#    itself after a cold boot, and the lock keeps the desktop closed. Apps keep running while the screen is locked.
#    Without Autologon the lock would ask for the password a second time, so the script skips it; run it again
#    after setting up Autologon.
# All are scheduled tasks for the current user; run it again to update them. -Remove deletes them.
param([switch]$Remove)
$ErrorActionPreference = 'Stop'
$user = "$env:USERDOMAIN\$env:USERNAME"
$names = 'Claude wake - start Claude', 'Claude wake - lock after login', 'Claude wake - restart after sleep'

if ($Remove) {
    foreach ($n in $names) { Unregister-ScheduledTask -TaskName $n -Confirm:$false -ErrorAction SilentlyContinue }
    Write-Host 'Removed the tasks.'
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

# Wake from sleep is no login, so this task waits for the System log event 1 of Power-Troubleshooter ("The system has
# returned from a low power state"), written at every resume from sleep or hibernation. 20 s later (the network is
# back by then) it closes the desktop app and starts it again, in a hidden PowerShell window. Claude Code in a
# terminal is also claude.exe, from %USERPROFILE%\.local\bin: it is left running.
$evClass = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler
$resume = New-CimInstance -CimClass $evClass -ClientOnly
$resume.Enabled = $true
$resume.Delay = 'PT20S'
$resume.Subscription = '<QueryList><Query Id="0" Path="System"><Select Path="System">' +
    "*[System[Provider[@Name='Microsoft-Windows-Power-Troubleshooter'] and EventID=1]]</Select></Query></QueryList>"
$restart = "Get-Process claude -ErrorAction SilentlyContinue | Where-Object { `$_.Path -notlike '*\.local\bin\*' } | " +
    "Stop-Process -ErrorAction SilentlyContinue; Start-Sleep -Seconds 5; " +
    "Start-Process explorer.exe 'shell:AppsFolder\$($app.AppID)'"
Register-ScheduledTask -TaskName $names[2] -Force -Trigger $resume -Settings $settings -Principal $principal `
    -Action (New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -WindowStyle Hidden -Command `"$restart`"") | Out-Null
Write-Host 'Claude restarts 20 s after every wake from sleep, so its Remote Control connects again.'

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
