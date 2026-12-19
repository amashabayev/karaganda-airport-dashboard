<#
.SYNOPSIS
  Готовит данные для прототипа дашборда на claude.ai из результата сборщика.

.DESCRIPTION
  Читает dashboard\data\data.json и пишет четыре файла в формате наборов данных прототипа:
    daily_traffic.json, flights_today.json, week_schedule.json, finance_monthly.json
  Эти файлы прикрепляются к прототипу вместо прежних.
#>
param(
  [string]$DataJson = (Join-Path $PSScriptRoot '..\dashboard\data\data.json'),
  [string]$OutDir = (Join-Path $PSScriptRoot '..\export\prototype')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\Common.ps1')

$d = Read-JsonFile $DataJson
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }

function Save-Json($name, $rows) {
  $json = ConvertTo-Json -InputObject @($rows) -Depth 4 -Compress
  Write-Utf8 (Join-Path $OutDir $name) $json
  Write-Host ("{0}: {1} строк" -f $name, @($rows).Count)
}

$daily = foreach ($r in $d.daily) {
  [ordered]@{
    date = $r.date
    flights = [int]$r.flights_pax + [int]$r.flights_cargo
    flights_pax = [int]$r.flights_pax; flights_cargo = [int]$r.flights_cargo
    pax = [int]$r.pax_arr + [int]$r.pax_dep; pax_arr = [int]$r.pax_arr; pax_dep = [int]$r.pax_dep
    cargo_t = [math]::Round([double]$r.cargo_arr_t + [double]$r.cargo_dep_t, 1)
    cargo_arr_t = [double]$r.cargo_arr_t; cargo_dep_t = [double]$r.cargo_dep_t
  }
}

function Convert-Flight($f) {
  [ordered]@{
    date = $f.date; time = $f.time; flight = $f.flight; airline = $f.airline
    direction = $(if ($f.dir -eq 'arr') { 'Прилёт' } else { 'Вылет' })
    type = $(if ($f.type -eq 'cargo') { 'Грузовой' } else { 'Пассажирский' })
    route = $f.route; aircraft = $f.aircraft; pax = [int]$f.pax; cargo_t = [double]$f.cargo_t
    status = $f.status; note = $f.note
  }
}

$year = ([datetime]::ParseExact($d.meta.today, 'yyyy-MM-dd', $Inv)).Year
$fin = foreach ($r in $d.finance) {
  if ([int]$r.month.Substring(0, 4) -lt $year) { continue }
  [ordered]@{
    month = $r.month; kind = $r.kind; revenue = $r.revenue; expenses = $r.expenses
    profit = [math]::Round([double]$r.revenue - [double]$r.expenses, 1)
    rev_aero = $r.rev_aero; rev_cargo = $r.rev_cargo; rev_nonaero = $r.rev_nonaero
  }
}

Save-Json 'daily_traffic.json' $daily
Save-Json 'flights_today.json' @($d.board | ForEach-Object { Convert-Flight $_ })
Save-Json 'week_schedule.json' @($d.week | ForEach-Object { Convert-Flight $_ })
Save-Json 'finance_monthly.json' $fin
Write-Host "Готово: $([IO.Path]::GetFullPath($OutDir))"
