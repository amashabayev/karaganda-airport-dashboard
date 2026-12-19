# Расчёт данных дашборда из единых таблиц.
#
# На вход ($Src) — три таблицы, одинаковые для любого источника:
#   flights   : date, time, flight, airline, dir(arr|dep), type(pax|cargo), route, aircraft, pax, cargo_t, status, note
#   cargo     : date, dir(arr|dep), weight_t        — грузы из 1С; если пусто, груз берётся из рейсов
#   financeTx : month(yyyy-MM), article, amount     — обороты по статьям, только факт
#   sources   : [{block, name}]                     — откуда взят каждый блок (для NFR-5)

function Build-DashboardData($Src, $Mapping, [datetime]$Today, [datetime]$Now, [int]$ForecastMonths, [bool]$Demo) {
  $todayS = Fmt-Date $Today
  $flights = @($Src.flights)

  # ---------- суточные итоги за прошедшие дни ----------
  $cargoByDay = @{}
  foreach ($c in @($Src.cargo)) {
    $k = "$($c.date)|$($c.dir)"
    if (-not $cargoByDay.ContainsKey($k)) { $cargoByDay[$k] = 0.0 }
    $cargoByDay[$k] += [double]$c.weight_t
  }
  $useCargoTable = @($Src.cargo).Count -gt 0

  $daily = @()
  $past = $flights | Where-Object { $_.date -lt $todayS -and $_.status -ne 'Отменён' } | Group-Object date | Sort-Object Name
  foreach ($g in $past) {
    $rows = @($g.Group)
    $pax = @($rows | Where-Object { $_.type -eq 'pax' })
    $car = @($rows | Where-Object { $_.type -eq 'cargo' })
    $sumF = { param($set, $field) $s = 0.0; foreach ($r in $set) { $s += [double]$r.$field }; $s }
    $arr = @($rows | Where-Object { $_.dir -eq 'arr' }); $dep = @($rows | Where-Object { $_.dir -eq 'dep' })
    if ($useCargoTable) {
      $ca = $cargoByDay["$($g.Name)|arr"]; $cd = $cargoByDay["$($g.Name)|dep"]
      if ($null -eq $ca) { $ca = 0.0 }; if ($null -eq $cd) { $cd = 0.0 }
    } else { $ca = & $sumF $arr 'cargo_t'; $cd = & $sumF $dep 'cargo_t' }
    $daily += [ordered]@{
      date          = $g.Name
      flights_pax   = $pax.Count
      flights_cargo = $car.Count
      pax_arr       = [int](& $sumF $arr 'pax')
      pax_dep       = [int](& $sumF $dep 'pax')
      cargo_arr_t   = [math]::Round($ca, 1)
      cargo_dep_t   = [math]::Round($cd, 1)
    }
  }

  # ---------- табло на сегодня и неделя ----------
  $clean = { param($f) [ordered]@{ date = $f.date; time = $f.time; flight = $f.flight; airline = $f.airline; dir = $f.dir; type = $f.type;
      route = $f.route; aircraft = $f.aircraft; pax = [int]$f.pax; cargo_t = [math]::Round([double]$f.cargo_t, 1); status = $f.status; note = $f.note } }
  $board = @($flights | Where-Object { $_.date -eq $todayS } | ForEach-Object { & $clean $_ })
  $weekEnd = Fmt-Date $Today.AddDays(7)
  $week = @($flights | Where-Object { $_.date -gt $todayS -and $_.date -le $weekEnd } | ForEach-Object { & $clean $_ })

  # ---------- финансы ----------
  $finance = Build-Finance -Tx @($Src.financeTx) -Mapping $Mapping -Today $Today -ForecastMonths $ForecastMonths

  $nowIso = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz', $Inv)
  $sources = @($Src.sources | ForEach-Object { [ordered]@{ block = $_.block; name = $_.name; updated = $nowIso } })

  return [ordered]@{
    meta    = [ordered]@{ generatedAt = $nowIso; today = $todayS; demo = $Demo; sources = $sources }
    daily   = $daily
    board   = $board
    week    = $week
    finance = $finance
  }
}

# Финансы: факт по месяцам из оборотов + прогноз.
# Каждая статья 1С относится к категории по mapping.json: rev_aero | rev_cargo | rev_nonaero | expenses | ignore.
function Build-Finance($Tx, $Mapping, [datetime]$Today, [int]$ForecastMonths) {
  $cats = @('rev_aero', 'rev_cargo', 'rev_nonaero', 'expenses')
  $fact = @{}   # месяц -> @{cat -> сумма}
  $unknown = @{}
  foreach ($t in $Tx) {
    $cat = $null
    $p = $Mapping.articles.PSObject.Properties[$t.article]
    if ($p) { $cat = $p.Value }
    else {
      foreach ($rule in @($Mapping.patterns)) { if ($t.article -match $rule.match) { $cat = $rule.category; break } }
    }
    if (-not $cat) { $unknown[$t.article] = $true; continue }
    if ($cat -eq 'ignore') { continue }
    if ($cats -notcontains $cat) { throw "mapping.json: неизвестная категория '$cat' у статьи '$($t.article)'" }
    if (-not $fact.ContainsKey($t.month)) { $fact[$t.month] = @{ rev_aero = 0.0; rev_cargo = 0.0; rev_nonaero = 0.0; expenses = 0.0 } }
    $fact[$t.month][$cat] += [double]$t.amount
  }
  foreach ($a in $unknown.Keys) { Write-Log "Статья не сопоставлена в mapping.json и пропущена: '$a'" 'WARN' }

  # факт — только закрытые месяцы (текущий месяц ещё не закончен)
  $curMonth = Fmt-Month $Today
  $factMonths = @($fact.Keys | Where-Object { $_ -lt $curMonth } | Sort-Object)
  $div = if ($Mapping.amountUnit -eq 'mln') { 1.0 } else { 1000000.0 }

  $out = @()
  foreach ($m in $factMonths) { $out += (New-FinRow $m 'Факт' $fact[$m] $div) }

  # прогноз: текущий месяц + ForecastMonths-1 следующих
  # метод: тот же месяц прошлого года × темп роста последних 3 месяцев к тем же месяцам прошлого года;
  #        если прошлого года нет — среднее последних 3 фактических месяцев.
  $last3 = @($factMonths | Select-Object -Last 3)
  for ($i = 0; $i -lt $ForecastMonths; $i++) {
    $m = Fmt-Month (Get-Date -Year $Today.Year -Month $Today.Month -Day 1).AddMonths($i)
    $vals = @{}
    foreach ($c in $cats) {
      $cur3 = 0.0; $prev3 = 0.0; $okYoY = $last3.Count -eq 3
      foreach ($lm in $last3) {
        $cur3 += $fact[$lm][$c]
        $py = Fmt-Month ([datetime]::ParseExact($lm, 'yyyy-MM', $Inv).AddYears(-1))
        if ($fact.ContainsKey($py)) { $prev3 += $fact[$py][$c] } else { $okYoY = $false }
      }
      $sameMonthLY = Fmt-Month ([datetime]::ParseExact($m, 'yyyy-MM', $Inv).AddYears(-1))
      if ($okYoY -and $prev3 -gt 0 -and $fact.ContainsKey($sameMonthLY)) {
        $vals[$c] = $fact[$sameMonthLY][$c] * ($cur3 / $prev3)
      } elseif ($last3.Count -gt 0) {
        $vals[$c] = $cur3 / $last3.Count
      } else { $vals[$c] = 0.0 }
    }
    $out += (New-FinRow $m 'Прогноз' $vals $div)
  }
  return $out
}

function New-FinRow([string]$Month, [string]$Kind, $v, [double]$Div) {
  $ra = $v.rev_aero / $Div; $rc = $v.rev_cargo / $Div; $rn = $v.rev_nonaero / $Div
  return [ordered]@{
    month = $Month; kind = $Kind
    revenue = [math]::Round($ra + $rc + $rn, 1); expenses = [math]::Round($v.expenses / $Div, 1)
    rev_aero = [math]::Round($ra, 1); rev_cargo = [math]::Round($rc, 1); rev_nonaero = [math]::Round($rn, 1)
  }
}
