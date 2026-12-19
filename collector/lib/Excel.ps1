# Запасной вариант: 1С каждый день сохраняет отчёты в общую папку (CSV или XLSX).
# Берётся самый свежий файл по маске. CSV читается без Excel; XLSX — через установленный Microsoft Excel.

function Get-ExcelData($Cfg, [datetime]$Today, [datetime]$From, [datetime]$To) {
  $e = $Cfg.excel
  $folder = Resolve-RelPath $e.folder
  $src = @{ flights = @(); cargo = @(); financeTx = @(); sources = @() }

  foreach ($block in @(
      @{ key = 'flights'; conv = 'ConvertTo-Flights'; name = 'Рейсы и пассажиры' }
      @{ key = 'cargo'; conv = 'ConvertTo-Cargo'; name = 'Грузы' }
      @{ key = 'finance'; conv = 'ConvertTo-FinanceTx'; name = 'Финансы' })) {
    $f = $e.files.($block.key)
    if (-not $f -or -not $f.enabled) { Write-Log "Excel: блок '$($block.key)' отключён в config.json" 'WARN'; continue }
    $file = Get-ChildItem -Path $folder -Filter $f.mask -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $file) { throw "В папке $folder нет файла по маске '$($f.mask)'" }
    $age = (Get-Date) - $file.LastWriteTime
    if ($age.TotalHours -gt [double]$e.maxFileAgeHours) { Write-Log "Файл $($file.Name) старше $($e.maxFileAgeHours) ч — данные могут быть неактуальны" 'WARN' }
    Write-Log "Excel: читаю $($file.FullName)"
    $rows = Read-TableFile -Path $file.FullName -Sheet $f.sheet -Delimiter $e.csvDelimiter -Encoding $e.csvEncoding
    $conv = & $block.conv $rows $f.fields
    $target = if ($block.key -eq 'finance') { 'financeTx' } else { $block.key }
    $src[$target] = $conv
    $src.sources += @{ block = $block.name; name = "Выгрузка 1С: $($file.Name) от $($file.LastWriteTime.ToString('dd.MM.yyyy HH:mm'))" }
  }
  return $src
}

function Read-TableFile([string]$Path, $Sheet, [string]$Delimiter, [string]$Encoding) {
  $ext = [IO.Path]::GetExtension($Path).ToLower()
  if ($ext -eq '.csv' -or $ext -eq '.txt') {
    $enc = if ($Encoding -eq 'windows-1251') { [Text.Encoding]::GetEncoding(1251) } else { [Text.Encoding]::UTF8 }
    $text = [IO.File]::ReadAllText($Path, $enc)
    return @($text | ConvertFrom-Csv -Delimiter $Delimiter)
  }
  if ($ext -eq '.xlsx' -or $ext -eq '.xls') { return Read-XlsxViaExcel $Path $Sheet }
  throw "Неподдерживаемый формат файла: $ext"
}

# Чтение листа XLSX через COM Excel. Первая строка — заголовки.
function Read-XlsxViaExcel([string]$Path, $Sheet) {
  $xl = $null; $wb = $null
  try {
    $xl = New-Object -ComObject Excel.Application
    $xl.Visible = $false; $xl.DisplayAlerts = $false
    $wb = $xl.Workbooks.Open($Path, 0, $true)   # только чтение
    $ws = if ($Sheet) { $wb.Worksheets.Item($Sheet) } else { $wb.Worksheets.Item(1) }
    $vals = $ws.UsedRange.Value2
    $rowsN = $vals.GetLength(0); $colsN = $vals.GetLength(1)
    $hdr = @(for ($c = 1; $c -le $colsN; $c++) { "$($vals[1, $c])".Trim() })
    $out = New-Object System.Collections.ArrayList
    for ($r = 2; $r -le $rowsN; $r++) {
      $o = [ordered]@{}; $empty = $true
      for ($c = 1; $c -le $colsN; $c++) { $v = $vals[$r, $c]; if ($null -ne $v -and "$v" -ne '') { $empty = $false }; $o[$hdr[$c - 1]] = $v }
      if (-not $empty) { [void]$out.Add([pscustomobject]$o) }
    }
    return $out
  } catch {
    throw "Не удалось прочитать $Path через Excel (установлен ли Microsoft Excel?): $($_.Exception.Message). Можно настроить в 1С выгрузку в CSV."
  } finally {
    if ($wb) { $wb.Close($false) }
    if ($xl) { $xl.Quit(); [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl) }
  }
}
