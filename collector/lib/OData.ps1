# Чтение данных из 1С через стандартный интерфейс OData (только чтение, метод GET).
#
# ИТ публикует базу 1С на веб-сервере внутри сети с флажком «Публиковать стандартный интерфейс OData»
# и создаёт пользователя только с правами чтения нужных объектов.
# Адрес вида: http://<сервер>/<база>/odata/standard.odata
#
# Логин и пароль хранятся в зашифрованном файле (Windows DPAPI): его создаёт save-credential.ps1,
# расшифровать файл может только та же учётная запись Windows на том же компьютере.

function Get-ODataData($Cfg, [datetime]$Today, [datetime]$From, [datetime]$To) {
  $o = $Cfg.odata
  $credPath = Resolve-RelPath $o.credentialFile
  if (-not (Test-Path $credPath)) { throw "Нет файла учётных данных $credPath. Запустите save-credential.ps1" }
  $cred = Import-Clixml $credPath
  $pair = '{0}:{1}' -f $cred.UserName, $cred.GetNetworkCredential().Password
  $auth = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($pair))

  $vars = @{
    from = $From.ToString('yyyy-MM-ddT00:00:00', $Inv)
    to = $To.ToString('yyyy-MM-ddT23:59:59', $Inv)
    finFrom = (Get-Date -Year ($Today.Year - 1) -Month 1 -Day 1).ToString('yyyy-MM-ddT00:00:00', $Inv)
    today = $Today.ToString('yyyy-MM-ddT00:00:00', $Inv)
  }

  $src = @{ flights = @(); cargo = @(); financeTx = @(); sources = @() }
  $base = $o.baseUrl.TrimEnd('/')

  foreach ($block in @(
      @{ key = 'flights'; conv = 'ConvertTo-Flights'; name = 'Рейсы и пассажиры' }
      @{ key = 'cargo'; conv = 'ConvertTo-Cargo'; name = 'Грузы' }
      @{ key = 'finance'; conv = 'ConvertTo-FinanceTx'; name = 'Финансы' })) {
    $q = $o.queries.($block.key)
    if (-not $q -or -not $q.enabled) { Write-Log "OData: блок '$($block.key)' отключён в config.json" 'WARN'; continue }
    $path = $q.path
    foreach ($k in $vars.Keys) { $path = $path.Replace('{' + $k + '}', $vars[$k]) }
    $rows = Invoke-ODataGet -Url "$base/$path" -Auth $auth
    $conv = & $block.conv $rows $q.fields
    $target = if ($block.key -eq 'finance') { 'financeTx' } else { $block.key }
    $src[$target] = $conv
    $src.sources += @{ block = $block.name; name = "1С (OData): $($q.path.Split('?')[0])" }
  }
  return $src
}

# GET с постраничной загрузкой. Ответ декодируется как UTF-8 (PowerShell 5.1 иначе портит кириллицу).
function Invoke-ODataGet([string]$Url, [string]$Auth) {
  $all = New-Object System.Collections.ArrayList
  $sep = if ($Url.Contains('?')) { '&' } else { '?' }
  if ($Url -notmatch '\$format=') { $Url = "$Url$sep`$format=json" }
  while ($Url) {
    Write-Log "OData GET $Url"
    $resp = Invoke-WebRequest -Uri $Url -Method Get -UseBasicParsing -TimeoutSec 300 `
      -Headers @{ Authorization = $Auth; Accept = 'application/json' }
    $reader = New-Object IO.StreamReader($resp.RawContentStream, [Text.Encoding]::UTF8)
    $resp.RawContentStream.Position = 0
    $json = $reader.ReadToEnd() | ConvertFrom-Json
    foreach ($r in @($json.value)) { [void]$all.Add($r) }
    $next = $json.PSObject.Properties['odata.nextLink']
    $Url = if ($next) { $next.Value } else { $null }
  }
  return $all
}
