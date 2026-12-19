# Общие функции сборщика.

$Inv = [Globalization.CultureInfo]::InvariantCulture
$CollectorRoot = Split-Path $PSScriptRoot -Parent
$LogDir = Join-Path $CollectorRoot 'logs'

function Write-Log([string]$Message, [string]$Level = 'INFO') {
  if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir | Out-Null }
  $line = '{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
  Write-Host $line
  Add-Content -Path (Join-Path $LogDir ("collector-{0}.log" -f (Get-Date -Format 'yyyy-MM'))) -Value $line -Encoding UTF8
}

function Read-JsonFile([string]$Path) {
  $text = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
  # PowerShell 5.1 не понимает комментарии в JSON — убираем строки, начинающиеся с //
  $text = ($text -split "`n" | Where-Object { $_ -notmatch '^\s*//' }) -join "`n"
  return $text | ConvertFrom-Json
}

function Write-Utf8([string]$Path, [string]$Text) {
  [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding $false))
}

# Путь из конфига: абсолютный оставляем, относительный считаем от папки collector.
function Resolve-RelPath([string]$Path) {
  if ([IO.Path]::IsPathRooted($Path)) { return $Path }
  return [IO.Path]::GetFullPath((Join-Path $CollectorRoot $Path))
}

function Fmt-Date([datetime]$d) { $d.ToString('yyyy-MM-dd', $Inv) }
function Fmt-Month([datetime]$d) { $d.ToString('yyyy-MM', $Inv) }

# Разбор даты/времени из 1С и Excel: «2026-12-18T00:00:00», «18.12.2026», «18.12.2026 7:40:00», число Excel.
function Parse-AnyDate($v) {
  if ($null -eq $v -or "$v" -eq '') { return $null }
  if ($v -is [datetime]) { return $v }
  if ($v -is [double] -or $v -is [int]) { return [datetime]::FromOADate([double]$v) }
  $s = "$v".Trim()
  $formats = @('yyyy-MM-ddTHH:mm:ss', 'yyyy-MM-dd', 'dd.MM.yyyy H:mm:ss', 'dd.MM.yyyy HH:mm', 'dd.MM.yyyy H:mm', 'dd.MM.yyyy', 'yyyy-MM', 'MM.yyyy')
  $r = [datetime]::MinValue
  if ([datetime]::TryParseExact($s, [string[]]$formats, $Inv, 'None', [ref]$r)) { return $r }
  if ([datetime]::TryParse($s, [Globalization.CultureInfo]::GetCultureInfo('ru-RU'), 'None', [ref]$r)) { return $r }
  throw "Не удалось разобрать дату: '$s'"
}

# Число из 1С/Excel: «1 234,5», «1234.5», пустое -> 0.
function Parse-Num($v) {
  if ($null -eq $v) { return 0.0 }
  if ($v -is [double] -or $v -is [int] -or $v -is [decimal] -or $v -is [long]) { return [double]$v }
  $s = ("$v" -replace '[\s\u00A0]', '') -replace ',', '.'
  if ($s -eq '') { return 0.0 }
  return [double]::Parse($s, $Inv)
}

# Значение поля по имени из сопоставления полей (fields в конфиге).
function Get-Field($row, $fields, [string]$name) {
  $col = $fields.$name
  if (-not $col) { return $null }
  $p = $row.PSObject.Properties[$col]
  if ($p) { return $p.Value }
  return $null
}

# Приведение значений направления/типа рейса к arr|dep и pax|cargo.
function Normalize-Dir($v) {
  $s = "$v".Trim().ToLower()
  if ($s -match '^(arr|прил|приб|п$|in)') { return 'arr' }
  if ($s -match '^(dep|выл|отпр|отб|в$|out)') { return 'dep' }
  throw "Непонятное направление рейса: '$v' (ожидается Прилёт/Вылет)"
}
function Normalize-Type($v) {
  $s = "$v".Trim().ToLower()
  if ($s -match '(cargo|груз)') { return 'cargo' }
  return 'pax'
}
