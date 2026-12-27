# Programa la copia diaria de AniTrack en esta PC. Volver a ejecutarlo reemplaza la tarea.
# Para quitarla: Unregister-ScheduledTask -TaskName 'AniTrack - copia de seguridad'
param(
    [string]$Carpeta = 'G:\Mi unidad\Anime\Copias de AniTrack'
)
$ErrorActionPreference = 'Stop'
$node = (Get-Command node).Source
$script = Join-Path $PSScriptRoot 'respaldo.mjs'
# conhost --headless evita que se abra una ventana. Con --diaria, solo la primera vez del día hace la copia.
$action = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\conhost.exe" `
    -Argument "--headless `"$node`" `"$script`" copiar `"--carpeta=$Carpeta`" --diaria"
$user = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
# Cada hora, para reintentar si falta internet, Drive o el disco.
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).Date -RepetitionInterval (New-TimeSpan -Hours 1)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName 'AniTrack - copia de seguridad' -Description 'Guarda una copia por dia de AniTrack en Google Drive.' `
    -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Force | Out-Null
Get-ScheduledTaskInfo -TaskName 'AniTrack - copia de seguridad' | Select-Object TaskName, NextRunTime
