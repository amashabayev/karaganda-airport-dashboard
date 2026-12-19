<#
.SYNOPSIS
  Сохраняет логин и пароль пользователя 1С «только чтение» в зашифрованный файл.

.DESCRIPTION
  Запускать на том компьютере и под той учётной записью Windows, от имени которой будет
  работать ежедневная задача. Файл шифруется Windows (DPAPI): на другом компьютере или
  под другим пользователем его не расшифровать. Пароль не попадает в config.json и в чат.
#>
param([string]$Path = (Join-Path $PSScriptRoot '..\secrets\odata-credential.xml'))

$dir = Split-Path $Path -Parent
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
$cred = Get-Credential -Message 'Пользователь 1С для дашборда (только чтение)'
if (-not $cred) { Write-Host 'Отменено.'; exit 1 }
$cred | Export-Clixml -Path $Path
Write-Host "Сохранено: $([IO.Path]::GetFullPath($Path))"
