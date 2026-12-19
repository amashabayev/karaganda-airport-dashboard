# Генератор ДЕМОНСТРАЦИОННЫХ (вымышленных) данных.
# Нужен, чтобы проверить дашборд и сборщик без доступа к 1С. Цифры условные.

function Get-DemoData([datetime]$Today, [datetime]$Now, [datetime]$From, [datetime]$To) {
  $null = Get-Random -SetSeed 20261219

  # Шаблон расписания. days: дни недели (1=пн ... 7=вс). Номера рейсов условные.
  $tpl = @(
    @{ t = '06:50'; f = 'KC 951'; al = 'Air Astana';  dir = 'dep'; type = 'pax';   r = 'Караганда — Алматы';   ac = 'A320';    seats = 174; d = 1..7 }
    @{ t = '08:10'; f = 'KC 952'; al = 'Air Astana';  dir = 'arr'; type = 'pax';   r = 'Алматы — Караганда';   ac = 'A320';    seats = 174; d = 1..7 }
    @{ t = '09:05'; f = 'IQ 341'; al = 'Qazaq Air';   dir = 'dep'; type = 'pax';   r = 'Караганда — Астана';   ac = 'Q400';    seats = 76;  d = 1..5 }
    @{ t = '10:20'; f = 'KC 7601'; al = 'FlyArystan'; dir = 'arr'; type = 'pax';   r = 'Шымкент — Караганда';  ac = 'A320';    seats = 180; d = @(1, 3, 5, 7) }
    @{ t = '11:15'; f = 'KC 7602'; al = 'FlyArystan'; dir = 'dep'; type = 'pax';   r = 'Караганда — Шымкент';  ac = 'A320';    seats = 180; d = @(1, 3, 5, 7) }
    @{ t = '12:40'; f = 'CG 811'; al = 'Карго (демо)'; dir = 'arr'; type = 'cargo'; r = 'Чжэнчжоу — Караганда'; ac = 'B747F';   seats = 0;   d = @(2, 4, 6) }
    @{ t = '14:30'; f = 'CG 812'; al = 'Карго (демо)'; dir = 'dep'; type = 'cargo'; r = 'Караганда — Льеж';     ac = 'B747F';   seats = 0;   d = @(2, 4, 6) }
    @{ t = '13:50'; f = 'DV 717'; al = 'SCAT';        dir = 'arr'; type = 'pax';   r = 'Актау — Караганда';    ac = 'B737';    seats = 148; d = @(2, 5) }
    @{ t = '15:10'; f = 'DV 718'; al = 'SCAT';        dir = 'dep'; type = 'pax';   r = 'Караганда — Актау';    ac = 'B737';    seats = 148; d = @(2, 5) }
    @{ t = '16:25'; f = 'TK 4512'; al = 'Turkish Airlines'; dir = 'arr'; type = 'pax'; r = 'Стамбул — Караганда'; ac = 'A321'; seats = 190; d = @(3, 7) }
    @{ t = '18:05'; f = 'TK 4513'; al = 'Turkish Airlines'; dir = 'dep'; type = 'pax'; r = 'Караганда — Стамбул'; ac = 'A321'; seats = 190; d = @(3, 7) }
    @{ t = '19:30'; f = 'IQ 342'; al = 'Qazaq Air';   dir = 'arr'; type = 'pax';   r = 'Астана — Караганда';   ac = 'Q400';    seats = 76;  d = 1..5 }
    @{ t = '20:45'; f = 'CG 905'; al = 'Карго (демо)'; dir = 'arr'; type = 'cargo'; r = 'Урумчи — Караганда';   ac = 'B767F';   seats = 0;   d = @(1, 3, 5, 7) }
    @{ t = '22:30'; f = 'CG 906'; al = 'Карго (демо)'; dir = 'dep'; type = 'cargo'; r = 'Караганда — Будапешт'; ac = 'B767F';   seats = 0;   d = @(1, 3, 5, 7) }
    @{ t = '21:40'; f = 'KC 955'; al = 'Air Astana';  dir = 'dep'; type = 'pax';   r = 'Караганда — Алматы';   ac = 'A321';    seats = 212; d = @(5, 6, 7) }
    @{ t = '23:20'; f = 'KC 956'; al = 'Air Astana';  dir = 'arr'; type = 'pax';   r = 'Алматы — Караганда';   ac = 'A321';    seats = 212; d = @(5, 6, 7) }
    @{ t = '07:35'; f = 'DV 280'; al = 'SCAT';        dir = 'arr'; type = 'pax';   r = 'Алматы — Караганда';   ac = 'B737';    seats = 180; d = 1..7 }
    @{ t = '08:30'; f = 'DV 281'; al = 'SCAT';        dir = 'dep'; type = 'pax';   r = 'Караганда — Алматы';   ac = 'B737';    seats = 180; d = 1..7 }
    @{ t = '08:05'; f = 'FS 212'; al = 'FlyArystan';  dir = 'arr'; type = 'pax';   r = 'Алматы — Караганда';   ac = 'A320';    seats = 180; d = 1..7 }
    @{ t = '09:10'; f = 'FS 213'; al = 'FlyArystan';  dir = 'dep'; type = 'pax';   r = 'Караганда — Алматы';   ac = 'A320';    seats = 180; d = 1..7 }
    @{ t = '10:50'; f = 'FS 892'; al = 'FlyArystan';  dir = 'arr'; type = 'pax';   r = 'Дубай — Караганда';    ac = 'A321';    seats = 212; d = @(2, 4, 6) }
    @{ t = '11:55'; f = 'FS 893'; al = 'FlyArystan';  dir = 'dep'; type = 'pax';   r = 'Караганда — Дубай';    ac = 'A321';    seats = 212; d = @(2, 4, 6) }
    @{ t = '17:50'; f = 'KC 681'; al = 'Air Astana';  dir = 'arr'; type = 'pax';   r = 'Франкфурт — Караганда'; ac = 'A321';   seats = 194; d = @(1, 4, 6) }
    @{ t = '18:40'; f = 'KC 682'; al = 'Air Astana';  dir = 'dep'; type = 'pax';   r = 'Караганда — Франкфурт'; ac = 'A321';   seats = 194; d = @(1, 4, 6) }
    @{ t = '19:35'; f = 'FS 548'; al = 'FlyArystan';  dir = 'arr'; type = 'pax';   r = 'Москва — Караганда';   ac = 'A320';    seats = 180; d = 1..7 }
    @{ t = '20:55'; f = 'FS 549'; al = 'FlyArystan';  dir = 'dep'; type = 'pax';   r = 'Караганда — Москва';   ac = 'A320';    seats = 180; d = 1..7 }
    @{ t = '21:35'; f = 'KC 803'; al = 'Air Astana';  dir = 'arr'; type = 'pax';   r = 'Астана — Караганда';   ac = 'A320';    seats = 174; d = 1..7 }
    @{ t = '22:25'; f = 'KC 804'; al = 'Air Astana';  dir = 'dep'; type = 'pax';   r = 'Караганда — Астана';   ac = 'A320';    seats = 174; d = 1..7 }
    @{ t = '01:00'; f = 'CG 151'; al = 'Карго (демо)'; dir = 'arr'; type = 'cargo'; r = 'Урумчи — Караганда';   ac = 'B777F';   seats = 0;   d = 1..7 }
    @{ t = '03:00'; f = 'CG 152'; al = 'Карго (демо)'; dir = 'dep'; type = 'cargo'; r = 'Караганда — Милан';    ac = 'B777F';   seats = 0;   d = 1..7 }
    @{ t = '18:15'; f = 'CG 289'; al = 'Карго (демо)'; dir = 'arr'; type = 'cargo'; r = 'Шанхай — Караганда';   ac = 'B767F';   seats = 0;   d = @(2, 3, 5, 6) }
    @{ t = '20:15'; f = 'CG 290'; al = 'Карго (демо)'; dir = 'dep'; type = 'cargo'; r = 'Караганда — Льеж';     ac = 'B767F';   seats = 0;   d = @(2, 3, 5, 6) }
  )

  $flights = New-Object System.Collections.ArrayList
  $todayS = Fmt-Date $Today
  $nowHM = $Now.ToString('HH:mm', $Inv)
  for ($day = $From; $day -le $To; $day = $day.AddDays(1)) {
    $dow = [int]$day.DayOfWeek; if ($dow -eq 0) { $dow = 7 }
    $ds = Fmt-Date $day
    foreach ($x in $tpl) {
      if ($x.d -notcontains $dow) { continue }
      $isFuture = $ds -gt $todayS
      if ($x.type -eq 'pax') {
        $load = (Get-Random -Minimum 62 -Maximum 96) / 100.0
        if ($dow -ge 5) { $load = [math]::Min(0.98, $load + 0.05) }
        $pax = [int]($x.seats * $load)
        $cargo = (Get-Random -Minimum 2 -Maximum 16) / 10.0
      } else {
        $pax = 0
        $cargo = (Get-Random -Minimum 280 -Maximum 820) / 10.0
      }
      # статус
      $note = ''
      if ($ds -lt $todayS) { $status = if ($x.dir -eq 'arr') { 'Прибыл' } else { 'Вылетел' } }
      elseif ($isFuture) { $status = 'По расписанию' }
      else {
        $delayed = (Get-Random -Maximum 100) -lt 18
        if ($x.t -lt $nowHM) {
          if ($delayed -and $x.t -gt $Now.AddHours(-2).ToString('HH:mm', $Inv)) { $status = 'Задержка'; $note = 'ожидается +' + (Get-Random -Minimum 30 -Maximum 120) + ' мин' }
          else { $status = if ($x.dir -eq 'arr') { 'Прибыл' } else { 'Вылетел' } }
        } elseif ($x.t -lt $Now.AddHours(2).ToString('HH:mm', $Inv) -and $x.dir -eq 'dep' -and $x.type -eq 'pax') { $status = 'Регистрация' }
        elseif ($delayed) { $status = 'Задержка'; $note = 'ожидается +' + (Get-Random -Minimum 30 -Maximum 120) + ' мин' }
        else { $status = if ($x.dir -eq 'arr') { 'Ожидается' } else { 'По расписанию' } }
      }
      [void]$flights.Add([pscustomobject]@{
          date = $ds; time = $x.t; flight = $x.f; airline = $x.al; dir = $x.dir; type = $x.type; route = $x.r; aircraft = $x.ac
          pax = $pax; cargo_t = $cargo; status = $status; note = $note
        })
    }
  }

  # Финансовые обороты, тенге, с января прошлого года по прошлый месяц.
  $articles = @(
    @{ a = 'Аэропортовый сбор (взлёт-посадка)'; base = 260e6 }
    @{ a = 'Сбор за обслуживание пассажиров'; base = 170e6 }
    @{ a = 'Обработка грузов и почты'; base = 310e6 }
    @{ a = 'Аренда помещений'; base = 55e6 }
    @{ a = 'Парковка'; base = 18e6 }
    @{ a = 'Реклама'; base = 9e6 }
    @{ a = 'VIP-зал'; base = 14e6 }
    @{ a = 'Оплата труда'; base = -380e6 }
    @{ a = 'Налоги и отчисления с ФОТ'; base = -52e6 }
    @{ a = 'Коммунальные услуги'; base = -64e6 }
    @{ a = 'Материалы и ГСМ'; base = -78e6 }
    @{ a = 'Амортизация'; base = -95e6 }
    @{ a = 'Ремонт и обслуживание'; base = -41e6 }
  )
  $season = @(0.86, 0.84, 0.92, 0.95, 1.02, 1.10, 1.18, 1.20, 1.06, 0.98, 0.92, 1.00)
  $tx = New-Object System.Collections.ArrayList
  $m = Get-Date -Year ($Today.Year - 1) -Month 1 -Day 1
  $end = Get-Date -Year $Today.Year -Month $Today.Month -Day 1
  while ($m -lt $end) {
    $growth = 1 + 0.12 * (($m.Year - ($Today.Year - 1)) * 12 + $m.Month) / 12.0
    foreach ($x in $articles) {
      $k = if ($x.base -gt 0) { $season[$m.Month - 1] * $growth } else { 1 + ($growth - 1) * 0.5 }
      $amt = [math]::Abs($x.base) * $k * (Get-Random -Minimum 94 -Maximum 107) / 100.0
      [void]$tx.Add([pscustomobject]@{ month = (Fmt-Month $m); article = $x.a; amount = [math]::Round($amt) })
    }
    $m = $m.AddMonths(1)
  }

  return @{
    flights   = $flights
    cargo     = @()
    financeTx = $tx
    sources   = @(
      @{ block = 'Рейсы и пассажиры'; name = 'Демо-данные (вымышленные)' }
      @{ block = 'Грузы'; name = 'Демо-данные (вымышленные)' }
      @{ block = 'Финансы'; name = 'Демо-данные (вымышленные)' }
    )
  }
}
