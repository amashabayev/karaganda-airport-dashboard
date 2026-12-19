<#
.SYNOPSIS
  Ежедневное обновление дашборда аэропорта Караганда.

.DESCRIPTION
  1. Читает настройки из config.json (рядом со скриптом).
  2. Забирает данные из источника: demo | odata | excel (см. config.example.json).
  3. Приводит их к трём единым таблицам: рейсы, грузы, финансовые обороты.
  4. Считает суточные итоги, табло, неделю и финансовый прогноз.
  5. Пишет dashboard\data\data.js и data.json.

  Скрипт только ЧИТАЕТ данные 1С и ничего в 1С не меняет.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\update-dashboard.ps1
  powershell -ExecutionPolicy Bypass -File .\update-dashboard.ps1 -Mode demo
#>
param(
  [string]$ConfigPath = (Join-Path $PSScriptRoot 'config.json'),
  [ValidateSet('', 'demo', 'odata', 'excel')][string]$Mode = '',
  # Дата «сегодня» для расчётов (по умолчанию — текущая). Формат yyyy-MM-dd.
  [string]$Today = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 1   # необязательные поля в config.json могут отсутствовать

. (Join-Path $PSScriptRoot 'lib\Common.ps1')
. (Join-Path $PSScriptRoot 'lib\Normalize.ps1')
. (Join-Path $PSScriptRoot 'lib\Demo.ps1')
. (Join-Path $PSScriptRoot 'lib\OData.ps1')
. (Join-Path $PSScriptRoot 'lib\Excel.ps1')
. (Join-Path $PSScriptRoot 'lib\Build.ps1')

# ---------- настройки ----------
if (Test-Path $ConfigPath) {
  $cfg = Read-JsonFile $ConfigPath
} else {
  Write-Log "config.json не найден, использую config.example.json" 'WARN'
  $cfg = Read-JsonFile (Join-Path $PSScriptRoot 'config.example.json')
}
if ($Mode) { $cfg.mode = $Mode }
$todayDate = if ($Today) { [datetime]::ParseExact($Today, 'yyyy-MM-dd', $Inv) } else { (Get-Date).Date }
$now = if ($Today) { $todayDate.AddHours(13) } else { Get-Date }

$outDir = Resolve-RelPath $cfg.outputDir
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }
$mapping = Read-JsonFile (Resolve-RelPath $cfg.mappingFile)

$from = $todayDate.AddDays(-[int]$cfg.historyDays)
$to = $todayDate.AddDays(7)

Write-Log "Старт. Режим: $($cfg.mode). Сегодня: $(Fmt-Date $todayDate). Период рейсов: $(Fmt-Date $from)..$(Fmt-Date $to)"

try {
  # ---------- 1. сбор исходных данных ----------
  switch ($cfg.mode) {
    'demo'  { $src = Get-DemoData -Today $todayDate -Now $now -From $from -To $to }
    'odata' { $src = Get-ODataData -Cfg $cfg -Today $todayDate -From $from -To $to }
    'excel' { $src = Get-ExcelData -Cfg $cfg -Today $todayDate -From $from -To $to }
    default { throw "Неизвестный режим: $($cfg.mode)" }
  }
  Write-Log ("Получено: рейсов {0}, записей по грузу {1}, финансовых строк {2}" -f @($src.flights).Count, @($src.cargo).Count, @($src.financeTx).Count)

  # ---------- 2. расчёт ----------
  $data = Build-DashboardData -Src $src -Mapping $mapping -Today $todayDate -Now $now `
    -ForecastMonths ([int]$cfg.forecastMonths) -Demo ($cfg.mode -eq 'demo')

  # ---------- 3. запись ----------
  $json = $data | ConvertTo-Json -Depth 8 -Compress
  Write-Utf8 (Join-Path $outDir 'data.json') $json
  # временный файл + переименование, чтобы дашборд не увидел недописанный файл
  $tmp = Join-Path $outDir 'data.js.tmp'
  Write-Utf8 $tmp ("/* Сформировано сборщиком $(Get-Date -Format 's'). Не редактировать вручную. */`nwindow.DASH_DATA = $json;`n")
  Move-Item -Force $tmp (Join-Path $outDir 'data.js')

  Write-Log ("Готово: {0}" -f (Join-Path $outDir 'data.js'))
  exit 0
} catch {
  Write-Log ("ОШИБКА: " + $_.Exception.Message) 'ERROR'
  Write-Log $_.ScriptStackTrace 'ERROR'
  exit 1
}
