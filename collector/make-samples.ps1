<#
.SYNOPSIS
  Создаёт в папке samples примеры файлов выгрузки (CSV) на демо-данных.

.DESCRIPTION
  Показывают, в каком виде 1С должна сохранять отчёты для режима "excel",
  и позволяют проверить этот режим без настоящей 1С.
#>
param([string]$OutDir = (Join-Path $PSScriptRoot '..\samples'))
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\Common.ps1')
. (Join-Path $PSScriptRoot 'lib\Demo.ps1')

$today = (Get-Date).Date
$src = Get-DemoData -Today $today -Now (Get-Date) -From $today.AddDays(-35) -To $today.AddDays(7)
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }
$stamp = $today.ToString('yyyyMMdd')
$ru = [Globalization.CultureInfo]::GetCultureInfo('ru-RU')

$flights = $src.flights | ForEach-Object {
  [pscustomobject][ordered]@{
    'Дата' = ([datetime]::ParseExact($_.date, 'yyyy-MM-dd', $Inv)).ToString('dd.MM.yyyy'); 'Время' = $_.time; 'Рейс' = $_.flight
    'Авиакомпания' = $_.airline; 'Направление' = $(if ($_.dir -eq 'arr') { 'Прилёт' } else { 'Вылет' })
    'Тип' = $(if ($_.type -eq 'cargo') { 'Грузовой' } else { 'Пассажирский' }); 'Маршрут' = $_.route; 'Борт' = $_.aircraft
    'Пассажиров' = $_.pax; 'Груз, кг' = ([math]::Round($_.cargo_t * 1000)).ToString($ru); 'Статус' = $_.status; 'Примечание' = $_.note
  }
}
$cargo = $src.flights | Where-Object { $_.date -lt (Fmt-Date $today) } | ForEach-Object {
  [pscustomobject][ordered]@{
    'Дата' = ([datetime]::ParseExact($_.date, 'yyyy-MM-dd', $Inv)).ToString('dd.MM.yyyy')
    'Направление' = $(if ($_.dir -eq 'arr') { 'Прилёт' } else { 'Вылет' }); 'Вес, кг' = ([math]::Round($_.cargo_t * 1000)).ToString($ru)
  }
}
$fin = $src.financeTx | ForEach-Object {
  [pscustomobject][ordered]@{ 'Период' = ([datetime]::ParseExact($_.month, 'yyyy-MM', $Inv)).ToString('dd.MM.yyyy'); 'Статья' = $_.article; 'Сумма' = ([double]$_.amount).ToString('0.00', $ru) }
}
foreach ($p in @(@{ n = "flights_$stamp.csv"; d = $flights }, @{ n = "cargo_$stamp.csv"; d = $cargo }, @{ n = "finance_$stamp.csv"; d = $fin })) {
  $csv = ($p.d | ConvertTo-Csv -Delimiter ';' -NoTypeInformation) -join "`r`n"
  Write-Utf8 (Join-Path $OutDir $p.n) $csv
  Write-Host "Создан $($p.n)"
}
