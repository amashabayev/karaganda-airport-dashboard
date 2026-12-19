# Приведение строк из 1С / Excel к единым таблицам.
# $fields — сопоставление «наше поле» -> «имя колонки/реквизита в источнике» из config.json.

function ConvertTo-Flights($Rows, $Fields) {
  $out = New-Object System.Collections.ArrayList
  foreach ($r in @($Rows)) {
    $dt = Parse-AnyDate (Get-Field $r $Fields 'date')
    if ($null -eq $dt) { continue }
    $timeRaw = Get-Field $r $Fields 'time'
    if ($timeRaw) {
      $tv = Parse-AnyTime $timeRaw
    } else { $tv = $dt.ToString('HH:mm', $Inv) }
    $cargoT = 0.0
    if ($Fields.cargo_t) { $cargoT = Parse-Num (Get-Field $r $Fields 'cargo_t') }
    elseif ($Fields.cargo_kg) { $cargoT = (Parse-Num (Get-Field $r $Fields 'cargo_kg')) / 1000.0 }
    $st = Get-Field $r $Fields 'status'
    [void]$out.Add([pscustomobject]@{
        date     = Fmt-Date $dt.Date
        time     = $tv
        flight   = "$(Get-Field $r $Fields 'flight')".Trim()
        airline  = "$(Get-Field $r $Fields 'airline')".Trim()
        dir      = Normalize-Dir (Get-Field $r $Fields 'dir')
        type     = Normalize-Type (Get-Field $r $Fields 'type')
        route    = "$(Get-Field $r $Fields 'route')".Trim()
        aircraft = "$(Get-Field $r $Fields 'aircraft')".Trim()
        pax      = [int](Parse-Num (Get-Field $r $Fields 'pax'))
        cargo_t  = $cargoT
        status   = if ($st) { "$st".Trim() } else { 'По расписанию' }
        note     = "$(Get-Field $r $Fields 'note')".Trim()
      })
  }
  return $out
}

function Parse-AnyTime($v) {
  if ($v -is [double]) { return [datetime]::FromOADate($v).ToString('HH:mm', $Inv) }  # время из Excel — доля суток
  if ($v -is [datetime]) { return $v.ToString('HH:mm', $Inv) }
  $s = "$v".Trim()
  if ($s -match '(\d{1,2}):(\d{2})') { return ('{0:00}:{1}' -f [int]$Matches[1], $Matches[2]) }
  throw "Не удалось разобрать время: '$s'"
}

function ConvertTo-Cargo($Rows, $Fields) {
  $out = New-Object System.Collections.ArrayList
  foreach ($r in @($Rows)) {
    $dt = Parse-AnyDate (Get-Field $r $Fields 'date')
    if ($null -eq $dt) { continue }
    if ($Fields.weight_t) { $w = Parse-Num (Get-Field $r $Fields 'weight_t') }
    else { $w = (Parse-Num (Get-Field $r $Fields 'weight_kg')) / 1000.0 }
    [void]$out.Add([pscustomobject]@{ date = Fmt-Date $dt.Date; dir = Normalize-Dir (Get-Field $r $Fields 'dir'); weight_t = $w })
  }
  return $out
}

function ConvertTo-FinanceTx($Rows, $Fields) {
  $out = New-Object System.Collections.ArrayList
  foreach ($r in @($Rows)) {
    $dt = Parse-AnyDate (Get-Field $r $Fields 'date')
    if ($null -eq $dt) { continue }
    [void]$out.Add([pscustomobject]@{
        month   = Fmt-Month $dt
        article = "$(Get-Field $r $Fields 'article')".Trim()
        amount  = [math]::Abs((Parse-Num (Get-Field $r $Fields 'amount')))
      })
  }
  return $out
}
