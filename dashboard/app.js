/* Дашборд коммерческой аналитики аэропорта Караганда.
   Данные берутся из window.DASH_DATA (файл data/data.js, его пишет сборщик).
   Формат данных описан в docs/data-format.md. */
(function () {
  'use strict';
  var D = window.DASH_DATA;
  var $ = function (id) { return document.getElementById(id); };

  if (!D) {
    $('lead').innerHTML = '';
    var e = document.createElement('div');
    e.className = 'kg-err';
    e.textContent = 'Нет файла данных data/data.js. Запустите сборщик: collector\\update-dashboard.ps1';
    $('lead').appendChild(e);
    return;
  }

  /* ---------- форматирование ---------- */
  var nf0 = new Intl.NumberFormat('ru-RU', { maximumFractionDigits: 0 });
  var nf1 = new Intl.NumberFormat('ru-RU', { minimumFractionDigits: 1, maximumFractionDigits: 1 });
  var fInt = function (v) { return v == null || isNaN(v) ? '—' : nf0.format(v); };
  var fT = function (v) { return v == null || isNaN(v) ? '—' : nf1.format(v); };
  var fMln = function (v) { return v == null || isNaN(v) ? '—' : nf1.format(v); };
  var MON = ['янв', 'фев', 'мар', 'апр', 'май', 'июн', 'июл', 'авг', 'сен', 'окт', 'ноя', 'дек'];
  var MONL = ['январь', 'февраль', 'март', 'апрель', 'май', 'июнь', 'июль', 'август', 'сентябрь', 'октябрь', 'ноябрь', 'декабрь'];
  var MONG = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
  var WD = ['вс', 'пн', 'вт', 'ср', 'чт', 'пт', 'сб'];
  function pd(s) { var p = s.split('-'); return new Date(+p[0], +p[1] - 1, +(p[2] || 1)); }
  function iso(d) { return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); }
  function addDays(s, n) { var d = pd(s); d.setDate(d.getDate() + n); return iso(d); }
  function dLong(s) { var d = pd(s); return d.getDate() + ' ' + MONG[d.getMonth()]; }
  function dShort(s) { var d = pd(s); return d.getDate() + '.' + String(d.getMonth() + 1).padStart(2, '0'); }
  function monLabel(m) { var d = pd(m); return MONL[d.getMonth()] + ' ' + d.getFullYear(); }
  function pct(cur, prev) { return prev ? (cur - prev) / prev * 100 : null; }
  function setText(id, t) { var el = $(id); if (el) el.textContent = t; }
  function setChg(id, v) {
    var el = $(id); if (!el) return;
    el.classList.remove('up', 'down');
    if (v == null || isNaN(v)) { el.textContent = '—'; return; }
    el.textContent = (v > 0 ? '+' : v < 0 ? '−' : '±') + nf1.format(Math.abs(v)) + '%';
    if (v > 0) el.classList.add('up'); else if (v < 0) el.classList.add('down');
  }
  function sum(a, f) { return a.reduce(function (s, r) { return s + (+r[f] || 0); }, 0); }

  /* ---------- шапка ---------- */
  var meta = D.meta || {};
  if (meta.demo) $('demo-badge').hidden = false;
  var gen = meta.generatedAt ? new Date(meta.generatedAt) : null;
  setText('subtitle', 'Коммерческая сводка' + (gen ? ' · обновлено ' + gen.toLocaleString('ru-RU', { day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' }) : ''));

  /* ---------- вкладки ---------- */
  var tabs = document.querySelectorAll('.kg-tab');
  tabs.forEach(function (t) {
    t.addEventListener('click', function () {
      tabs.forEach(function (x) {
        var on = x === t; x.setAttribute('aria-selected', on);
        $(x.getAttribute('aria-controls')).hidden = !on;
      });
      if (location.hash !== '#' + t.getAttribute('aria-controls')) history.replaceState(null, '', '#' + t.getAttribute('aria-controls'));
      drawAll();
    });
  });

  /* ---------- подсказка ---------- */
  var tip = $('tip');
  function showTip(ev, lines) {
    tip.textContent = '';
    lines.forEach(function (l, i) { var d = document.createElement('div'); if (i === 0) d.style.fontWeight = '600'; d.textContent = l; tip.appendChild(d); });
    tip.hidden = false;
    var w = tip.offsetWidth, h = tip.offsetHeight;
    var x = Math.min(Math.max(8, ev.clientX - w / 2), window.innerWidth - w - 8);
    var y = ev.clientY - h - 14; if (y < 8) y = ev.clientY + 16;
    tip.style.left = x + 'px'; tip.style.top = y + 'px';
  }
  function hideTip() { tip.hidden = true; }
  document.addEventListener('scroll', hideTip, { passive: true });

  /* ---------- столбчатая диаграмма (SVG) ----------
     opts: {rows, label(row)->ось X, series:[{key,cls}], stacked, faded(row), tip(row)->[строки], fmt} */
  var NS = 'http://www.w3.org/2000/svg';
  function svgEl(name, attrs, parent) {
    var e = document.createElementNS(NS, name);
    for (var k in attrs) e.setAttribute(k, attrs[k]);
    if (parent) parent.appendChild(e);
    return e;
  }
  function barChart(host, o) {
    host.textContent = '';
    if (!o.rows.length) { host.textContent = 'Нет данных'; return; }
    var W = host.clientWidth || 320, H = 190, m = { t: 8, r: 4, b: 22, l: 40 };
    var iw = W - m.l - m.r, ih = H - m.t - m.b;
    var max = 0;
    o.rows.forEach(function (r) {
      var v = o.stacked ? o.series.reduce(function (s, x) { return s + (+r[x.key] || 0); }, 0)
        : Math.max.apply(null, o.series.map(function (x) { return +r[x.key] || 0; }));
      if (v > max) max = v;
    });
    var step = niceStep(max / 4), top = Math.ceil(max / step) * step || 1;
    var svg = svgEl('svg', { width: W, height: H, role: 'img' }, host);
    var g = svgEl('g', { transform: 'translate(' + m.l + ',' + m.t + ')' }, svg);
    for (var v = 0; v <= top + 1e-9; v += step) {
      var y = ih - v / top * ih;
      svgEl('line', { x1: 0, x2: iw, y1: y, y2: y, 'class': 'grid' }, g);
      svgEl('text', { x: -6, y: y + 4, 'text-anchor': 'end' }, g).textContent = o.fmt ? o.fmt(v) : fInt(v);
    }
    var n = o.rows.length, bw = iw / n, pad = Math.max(1, bw * 0.18);
    var every = Math.ceil(n / Math.max(2, Math.floor(iw / 46)));
    o.rows.forEach(function (r, i) {
      var x0 = i * bw, base = ih;
      var grp = svgEl('g', { opacity: o.faded && o.faded(r) ? 0.4 : 1 }, g);
      o.series.forEach(function (s, si) {
        var val = +r[s.key] || 0, h = val / top * ih;
        var color = si === 0 ? 'var(--c0)' : 'var(--c1)';
        if (o.stacked) { svgEl('rect', { x: x0 + pad / 2, y: base - h, width: Math.max(1, bw - pad), height: h, fill: color, rx: 1 }, grp); base -= h; }
        else {
          var sw = (bw - pad) / o.series.length;
          svgEl('rect', { x: x0 + pad / 2 + si * sw, y: ih - h, width: Math.max(1, sw - 1), height: h, fill: color, rx: 1 }, grp);
        }
      });
      if (i % every === 0) svgEl('text', { x: x0 + bw / 2, y: ih + 15, 'text-anchor': 'middle' }, g).textContent = o.label(r);
      var hit = svgEl('rect', { x: x0, y: 0, width: bw, height: ih, fill: 'transparent' }, g);
      var on = function (ev) { showTip(ev, o.tip(r)); };
      hit.addEventListener('pointermove', on);
      hit.addEventListener('pointerdown', on);
      hit.addEventListener('pointerleave', hideTip);
    });
  }
  function niceStep(x) {
    if (!(x > 0)) return 1;
    var p = Math.pow(10, Math.floor(Math.log10(x))), f = x / p;
    return (f <= 1 ? 1 : f <= 2 ? 2 : f <= 2.5 ? 2.5 : f <= 5 ? 5 : 10) * p;
  }

  /* ---------- СУТКИ ---------- */
  var daily = (D.daily || []).slice().sort(function (a, b) { return a.date < b.date ? -1 : 1; });
  daily.forEach(function (r) {
    r.flights = (+r.flights_pax || 0) + (+r.flights_cargo || 0);
    r.pax = (+r.pax_arr || 0) + (+r.pax_dep || 0);
    r.cargo_t = (+r.cargo_arr_t || 0) + (+r.cargo_dep_t || 0);
  });
  var byDate = {}; daily.forEach(function (r) { byDate[r.date] = r; });
  var last = daily[daily.length - 1];
  if (last) {
    var prevW = byDate[addDays(last.date, -7)];
    var last7 = daily.slice(-7), prev7 = daily.slice(-14, -7);
    setText('d-flights', fInt(last.flights)); setText('d-flights-pax', fInt(last.flights_pax)); setText('d-flights-cargo', fInt(last.flights_cargo));
    setText('d-pax', fInt(last.pax)); setText('d-pax-arr', fInt(last.pax_arr)); setText('d-pax-dep', fInt(last.pax_dep));
    setText('d-cargo', fT(last.cargo_t)); setText('d-cargo-arr', fT(last.cargo_arr_t)); setText('d-cargo-dep', fT(last.cargo_dep_t));
    setText('d-pax7', fInt(sum(last7, 'pax'))); setText('d-cargo7', fT(sum(last7, 'cargo_t')));
    var chgPax = prevW ? pct(last.pax, prevW.pax) : null;
    setChg('d-flights-chg', prevW ? pct(last.flights, prevW.flights) : null);
    setChg('d-pax-chg', chgPax);
    setChg('d-cargo-chg', prevW ? pct(last.cargo_t, prevW.cargo_t) : null);
    setChg('d-pax7-chg', prev7.length === 7 ? pct(sum(last7, 'pax'), sum(prev7, 'pax')) : null);

    // FR-1: автоматический вывод
    var lead = $('lead'); lead.textContent = '';
    var add = function (t, bold, cls) { var s = document.createElement(bold ? 'b' : 'span'); s.textContent = t; if (cls) s.className = cls; lead.appendChild(s); };
    add('За ' + dLong(last.date) + ' аэропорт обслужил ');
    add(fInt(last.pax), true); add(' пассажиров и '); add(fT(last.cargo_t), true); add(' т груза');
    if (chgPax != null) {
      add('. Пассажиропоток ' + (chgPax >= 0 ? 'вырос на ' : 'снизился на '));
      add(nf1.format(Math.abs(chgPax)) + '%', true, chgPax >= 0 ? 'up' : 'down');
      add(' к тому же дню прошлой недели.');
    } else add('.');
  }

  /* ---------- ТАБЛО ---------- */
  var STATUS = { 'Прибыл': 'ok', 'Вылетел': 'ok', 'Регистрация': 'warn', 'Посадка': 'warn', 'Задержка': 'bad', 'Отменён': 'bad' };
  var board = (D.board || []).slice().sort(function (a, b) { return a.time < b.time ? -1 : 1; });
  setText('b-total', fInt(board.length));
  setText('b-done', fInt(board.filter(function (f) { return f.status === 'Прибыл' || f.status === 'Вылетел'; }).length));
  setText('b-delayed', fInt(board.filter(function (f) { return f.status === 'Задержка'; }).length));
  setText('b-pax', fInt(sum(board, 'pax'))); setText('b-cargo', fT(sum(board, 'cargo_t')));
  var boardFilter = 'all';
  function cell(tr, text, cls, sub) {
    var td = document.createElement('td'); if (cls) td.className = cls;
    td.appendChild(document.createTextNode(text));
    if (sub) { var s = document.createElement('span'); s.className = 'kg-tag'; s.textContent = sub; td.appendChild(s); }
    tr.appendChild(td); return td;
  }
  function emptyRow(tb, cols, text) {
    var tr = document.createElement('tr'), td = document.createElement('td');
    td.colSpan = cols; td.className = 'empty'; td.textContent = text; tr.appendChild(td); tb.appendChild(tr);
  }
  // Загрузка: пассажирский рейс — пассажиры и попутный груз, грузовой — тонны.
  function loadCell(tr, f) {
    if (f.type === 'cargo') return cell(tr, fT(f.cargo_t) + ' т', 'r nw');
    return cell(tr, fInt(f.pax), 'r nw', '+' + fT(f.cargo_t) + ' т');
  }
  // Одна из точек маршрута всегда Караганда: показываем только вторую, со стрелкой.
  var HOME = /^\s*караганда\s*$/i;
  function shortRoute(f) {
    var parts = String(f.route || '').split(/\s+[—–-]\s+/);
    if (parts.length !== 2) return f.route || '';
    var other = HOME.test(parts[0]) ? parts[1] : HOME.test(parts[1]) ? parts[0] : null;
    if (!other) return f.route;
    return (f.dir === 'arr' ? '← ' : '→ ') + other;
  }
  function drawBoard() {
    var tb = $('board-rows'); tb.textContent = '';
    var rows = board.filter(function (f) {
      return boardFilter === 'all' || (boardFilter === 'cargo' ? f.type === 'cargo' : f.dir === boardFilter);
    });
    if (!rows.length) return emptyRow(tb, tb.closest('table').querySelectorAll('th').length, 'Нет рейсов');
    rows.forEach(function (f) {
      var tr = document.createElement('tr');
      cell(tr, f.time, 'nw'); cell(tr, f.flight, 'nw', f.airline); cell(tr, shortRoute(f), '', f.type === 'cargo' ? 'грузовой' : '');
      loadCell(tr, f);
      var td = cell(tr, ''); var b = document.createElement('span');
      b.className = 'kg-st ' + (STATUS[f.status] || ''); b.textContent = f.status || ''; td.appendChild(b);
      if (f.note) { var s = document.createElement('span'); s.className = 'kg-tag'; s.textContent = f.note; td.appendChild(s); }
      tb.appendChild(tr);
    });
  }
  document.querySelectorAll('#board-filter .kg-chip').forEach(function (c) {
    c.addEventListener('click', function () {
      boardFilter = c.dataset.f;
      document.querySelectorAll('#board-filter .kg-chip').forEach(function (x) { x.setAttribute('aria-pressed', x === c); });
      drawBoard();
    });
  });
  drawBoard();

  /* ---------- НЕДЕЛЯ ---------- */
  var week = (D.week || []).slice().sort(function (a, b) { return (a.date + a.time) < (b.date + b.time) ? -1 : 1; });
  var wDays = [];
  week.forEach(function (f) { if (wDays.indexOf(f.date) < 0) wDays.push(f.date); });
  var wAgg = wDays.map(function (d) {
    var fl = week.filter(function (f) { return f.date === d; });
    return { date: d, pax_f: fl.filter(function (f) { return f.type !== 'cargo'; }).length, cargo_f: fl.filter(function (f) { return f.type === 'cargo'; }).length, pax: sum(fl, 'pax'), cargo_t: sum(fl, 'cargo_t') };
  });
  setText('w-flights', fInt(week.length));
  setText('w-flights-pax', fInt(sum(wAgg, 'pax_f'))); setText('w-flights-cargo', fInt(sum(wAgg, 'cargo_f')));
  setText('w-pax', fInt(sum(week, 'pax'))); setText('w-cargo', fT(sum(week, 'cargo_t')));
  var selDay = wDays[0];
  var dayBox = $('week-days');
  wDays.forEach(function (d) {
    var b = document.createElement('button'); b.className = 'kg-chip'; b.setAttribute('aria-pressed', d === selDay);
    b.textContent = WD[pd(d).getDay()] + ' ' + dShort(d);
    b.addEventListener('click', function () {
      selDay = d; dayBox.querySelectorAll('.kg-chip').forEach(function (x) { x.setAttribute('aria-pressed', x === b); }); drawWeekDay();
    });
    dayBox.appendChild(b);
  });
  function drawWeekDay() {
    var tb = $('week-rows'); tb.textContent = '';
    var rows = week.filter(function (f) { return f.date === selDay; });
    if (!rows.length) return emptyRow(tb, tb.closest('table').querySelectorAll('th').length, 'Нет рейсов');
    rows.forEach(function (f) {
      var tr = document.createElement('tr');
      cell(tr, f.time, 'nw'); cell(tr, f.flight, 'nw', f.airline); cell(tr, shortRoute(f), '', f.aircraft);
      loadCell(tr, f);
      tb.appendChild(tr);
    });
  }
  drawWeekDay();

  /* ---------- ФИНАНСЫ ---------- */
  var fin = (D.finance || []).slice().sort(function (a, b) { return a.month < b.month ? -1 : 1; });
  fin.forEach(function (r) { r.profit = (+r.revenue || 0) - (+r.expenses || 0); });
  var isFc = function (r) { return r.kind === 'Прогноз'; };
  var refDate = last ? last.date : iso(new Date());
  var year = String(pd(refDate).getFullYear());
  var yr = fin.filter(function (r) { return r.month.slice(0, 4) === year; });
  if (yr.length) {
    var rev = sum(yr, 'revenue'), exp = sum(yr, 'expenses');
    setText('f-year-label', 'Выручка за ' + year + ' г.');
    setText('f-rev', fMln(rev)); setText('f-exp', fMln(exp)); setText('f-profit', fMln(rev - exp));
    setText('f-rev-fact', fMln(sum(yr.filter(function (r) { return !isFc(r); }), 'revenue')));
    setText('f-rev-fc', fMln(sum(yr.filter(isFc), 'revenue')));
    setText('f-margin', rev ? nf1.format((rev - exp) / rev * 100) + '%' : '—');
  }
  // следующий квартал после текущего
  var td0 = pd(meta.today || iso(new Date()));
  var qStart = new Date(td0.getFullYear(), Math.floor(td0.getMonth() / 3) * 3 + 3, 1);
  var qMonths = [0, 1, 2].map(function (k) { return iso(new Date(qStart.getFullYear(), qStart.getMonth() + k, 1)).slice(0, 7); });
  var qRows = fin.filter(function (r) { return qMonths.indexOf(r.month.slice(0, 7)) >= 0; });
  setText('f-q-label', 'Прибыль, ' + (Math.floor(qStart.getMonth() / 3) + 1) + ' кв. ' + qStart.getFullYear());
  setText('f-q', qRows.length === 3 ? fMln(sum(qRows, 'profit')) : '—');

  var firstFc = fin.filter(isFc)[0];
  var sb = $('f-struct');
  if (firstFc) {
    setText('f-struct-title', 'Структура выручки, прогноз на ' + monLabel(firstFc.month));
    var items = [['Авиационные сборы', 'rev_aero'], ['Обработка грузов', 'rev_cargo'], ['Неавиационные доходы', 'rev_nonaero']];
    var tot = items.reduce(function (s, it) { return s + (+firstFc[it[1]] || 0); }, 0);
    items.forEach(function (it) {
      var v = +firstFc[it[1]] || 0;
      var row = document.createElement('div'); row.className = 'kg-brow';
      var l = document.createElement('span'); l.textContent = it[0];
      var tr = document.createElement('div'); tr.className = 'kg-btrack';
      var fl = document.createElement('div'); fl.className = 'kg-bfill'; fl.style.width = (tot ? v / tot * 100 : 0) + '%'; tr.appendChild(fl);
      var vv = document.createElement('span'); vv.className = 'v'; vv.textContent = fMln(v) + (tot ? ' · ' + Math.round(v / tot * 100) + '%' : '');
      row.appendChild(l); row.appendChild(tr); row.appendChild(vv); sb.appendChild(row);
    });
  } else sb.textContent = 'Нет прогнозных месяцев';

  var ftb = $('fin-rows');
  var fcRows = fin.filter(isFc).slice(0, 7);
  if (!fcRows.length) emptyRow(ftb, 4, 'Нет прогноза');
  fcRows.forEach(function (r) {
    var tr = document.createElement('tr');
    cell(tr, monLabel(r.month), 'nw'); cell(tr, fMln(r.revenue), 'r'); cell(tr, fMln(r.expenses), 'r');
    var p = cell(tr, fMln(r.profit), 'r'); if (r.profit < 0) p.classList.add('down');
    ftb.appendChild(tr);
  });

  /* ---------- источники (NFR-5) ---------- */
  var ul = $('sources');
  (meta.sources || []).forEach(function (s) {
    var li = document.createElement('li');
    li.textContent = s.block + ': ' + s.name + (s.updated ? ' · обновлено ' + new Date(s.updated).toLocaleString('ru-RU') : '');
    ul.appendChild(li);
  });

  /* ---------- графики (перерисовываются при смене вкладки и ширины) ---------- */
  function visible(id) { return !$(id).closest('.kg-sec').hidden; }
  function drawAll() {
    var d28 = daily.slice(-28);
    if (visible('chart-pax')) barChart($('chart-pax'), {
      rows: d28, stacked: true, label: function (r) { return dShort(r.date); },
      series: [{ key: 'pax_arr' }, { key: 'pax_dep' }],
      tip: function (r) { return [WD[pd(r.date).getDay()] + ', ' + dLong(r.date), 'Прилёт: ' + fInt(r.pax_arr), 'Вылет: ' + fInt(r.pax_dep), 'Итого: ' + fInt(r.pax)]; }
    });
    if (visible('chart-cargo')) barChart($('chart-cargo'), {
      rows: d28, stacked: true, label: function (r) { return dShort(r.date); }, fmt: fInt,
      series: [{ key: 'cargo_arr_t' }, { key: 'cargo_dep_t' }],
      tip: function (r) { return [WD[pd(r.date).getDay()] + ', ' + dLong(r.date), 'Прилёт: ' + fT(r.cargo_arr_t) + ' т', 'Вылет: ' + fT(r.cargo_dep_t) + ' т', 'Итого: ' + fT(r.cargo_t) + ' т']; }
    });
    if (visible('chart-week')) barChart($('chart-week'), {
      rows: wAgg, stacked: true, label: function (r) { return WD[pd(r.date).getDay()] + ' ' + dShort(r.date); },
      series: [{ key: 'pax_f' }, { key: 'cargo_f' }],
      tip: function (r) { return [dLong(r.date), 'Пассажирских: ' + r.pax_f, 'Грузовых: ' + r.cargo_f, 'Пассажиров: ' + fInt(r.pax), 'Груз: ' + fT(r.cargo_t) + ' т']; }
    });
    if (visible('chart-fin')) barChart($('chart-fin'), {
      rows: fin.filter(function (r) { return r.month.slice(0, 4) >= year; }), stacked: false,
      label: function (r) { var d = pd(r.month); return MON[d.getMonth()] + (d.getMonth() === 0 ? ' ' + String(d.getFullYear()).slice(2) : ''); },
      series: [{ key: 'revenue' }, { key: 'expenses' }], faded: isFc,
      tip: function (r) { return [monLabel(r.month) + ' · ' + r.kind.toLowerCase(), 'Выручка: ' + fMln(r.revenue), 'Расходы: ' + fMln(r.expenses), 'Прибыль: ' + fMln(r.profit)]; }
    });
  }
  var rt; window.addEventListener('resize', function () { clearTimeout(rt); rt = setTimeout(drawAll, 150); });
  var startTab = location.hash && document.querySelector('.kg-tab[aria-controls="' + location.hash.slice(1) + '"]');
  if (startTab) startTab.click(); else drawAll();
})();
