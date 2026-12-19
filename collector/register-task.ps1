<#
.SYNOPSIS
  Создаёт в Планировщике заданий Windows ежедневный запуск сборщика.

.DESCRIPTION
  Задача запускается от имени текущего пользователя (нужно для расшифровки файла с паролем 1С).
  Если компьютер был выключен в нужное время, задача выполнится сразу после включения.
  Для надёжности используйте постоянно включённый компьютер или сервер (см. PRD, раздел «Риски»).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\register-task.ps1 -Time 06:30
#>
param(
  [string]$Time = '06:30',
  [string]$TaskName = 'Дашборд аэропорта — обновление данных'
)

$script = Join-Path $PSScriptRoot 'update-dashboard.ps1'
$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
  -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`"" -WorkingDirectory $PSScriptRoot
$trigger = New-ScheduledTaskTrigger -Daily -At $Time
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 15) `
  -ExecutionTimeLimit (New-TimeSpan -Minutes 30)

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings `
  -Description 'Ежедневно забирает данные из 1С (только чтение) и обновляет дашборд коммерческой аналитики.' -Force | Out-Null

Write-Host "Задача «$TaskName» создана: ежедневно в $Time."
Write-Host "Проверить сейчас:  Start-ScheduledTask -TaskName '$TaskName'"
Write-Host "Журнал сборщика:   $(Join-Path $PSScriptRoot 'logs')"
