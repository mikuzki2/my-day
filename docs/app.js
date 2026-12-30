import * as L from './logic.js';

// ---------- Хранение ----------
const KEY = 'my-day', BACKUP = 'my-day-previous';
const $ = s => document.querySelector(s);
const esc = s => String(s).replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
const main = $('#main'), sheet = $('#sheet'), party = $('#party');
let today = L.localDay();

function read(key) {
  try { return L.restore(JSON.parse(localStorage.getItem(key))); } catch { return null; }
}
function load() {
  const saved = read(KEY);
  if (saved) return saved;
  // Нечитаемые данные не затираем, а откладываем рядом.
  try { const raw = localStorage.getItem(KEY); if (raw) localStorage.setItem(KEY + '-damaged', raw); } catch { /* нет доступа */ }
  return read(BACKUP) || L.initial(today);
}
let state = load();
function save() {
  try {
    const old = localStorage.getItem(KEY);
    if (old && read(KEY)) localStorage.setItem(BACKUP, old);
    localStorage.setItem(KEY, JSON.stringify(state));
  } catch {
    alert('Не получилось сохранить. Проверь, есть ли на телефоне место и не включён ли частный доступ.');
  }
}

// ---------- Фразы: без упрёков ----------
const CHEER = ['Готово. Это считается.', 'Есть! Маленький шаг, а путь короче.', 'Отлично, ещё одна отметка.', 'Вот так и растут привычки.', 'Хорошая работа.', 'Спасибо себе за это.', 'Лень сегодня отдыхает без тебя.', 'Ещё один кирпичик на место.'];
const FULL = ['На сегодня всё. Отдыхай с чистой совестью.', 'Полный день! Теперь можно выдохнуть.', 'Все отметки на месте. Красота.'];
const BACK = ['Хорошо, что ты здесь. Начнём с одного шага.', 'Паузы бывают у всех. Продолжаем с этого места.', 'Новый день, чистый лист.'];
const HELLO = {
  morning: ['Доброе утро. Хватит одного маленького дела.', 'Начни с самого лёгкого, остальное подтянется.', 'Утро хорошее время для первого шага.'],
  day: ['Не обязательно идеально. Достаточно начать.', 'Пять минут сейчас лучше, чем час когда-нибудь.', 'Выбери одно дело и сделай его вполсилы.'],
  evening: ['День ещё не закончился, одной отметки хватит.', 'Спокойный вечер и один маленький шаг.', 'Даже одна страница или пять минут считаются.'],
};
let cheer = '';
const pick = list => { const rest = list.filter(x => x !== cheer); return rest[Math.floor(Math.random() * rest.length)]; };
function phrase(st) {
  if (cheer) return cheer;
  const h = new Date().getHours();
  const list = st.status[today] === 'full' ? FULL : st.points && !st.current ? BACK : HELLO[h >= 5 && h < 12 ? 'morning' : h >= 12 && h < 18 ? 'day' : 'evening'];
  return list[L.ord(today) % list.length];
}

// ---------- Экраны ----------
let tab = 'today', month = null, popped = null;
const CHECK = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>';
const TABS = {
  today: ['Сегодня', '<circle cx="12" cy="12" r="9"/><path d="M8 12.5l2.7 2.7L16 9.8"/>'],
  progress: ['Прогресс', '<path d="M5 20v-7M12 20V5M19 20v-11"/>'],
  money: ['Расходы', '<rect x="3" y="6" width="18" height="13" rx="3"/><path d="M3 10.5h18M15.5 15h2"/>'],
  settings: ['Настройки', '<path d="M4 7h9M19 7h1M4 17h1M11 17h9"/><circle cx="16" cy="7" r="2.6"/><circle cx="8" cy="17" r="2.6"/>'],
};
const meter = (share, hot) => `<div class="meter ${hot ? 'hot' : ''}"><i style="width:${Math.min(Math.max(share, 0), 1) * 100}%"></i></div>`;
const tint = h => `--tint:var(--${h?.tint || 'brand'})`;

function habitNote(h, day) {
  if (day < h.start) { const n = L.diff(h.start, day); return `Старт ${L.dayMonth(h.start)}, ${n === 1 ? 'уже завтра' : 'через ' + L.daysText(n)}`; }
  const done = L.isDone(state, h, day), plan = L.planned(h, day);
  if (day !== today) return done ? 'Сделано' : plan ? 'Не отмечено' : 'День отдыха';
  if (!done && !plan) { const next = L.nextPlanned(h, day); return next ? `Отдых, дальше ${L.ON_DAY[L.weekday(next) - 1]}` : 'День отдыха'; }
  const s = L.habitStreak(state, h, today);
  if (!s.current) return 'Начни с малого';
  if (s.best > s.current) return `Серия ${s.current}, рекорд ${s.best}`;
  return s.current === 1 ? 'Серия началась' : `Серия ${s.current}, это рекорд`;
}
function habitCard(h, day) {
  const on = day >= h.start, done = L.isDone(state, h, day);
  return `<button class="card habit row ${popped === h.id ? 'pop' : ''}" style="${tint(h)}" data-act="mark" data-id="${h.id}" data-day="${day}" aria-pressed="${done}" ${on ? '' : 'disabled'}>
    <span class="badge" aria-hidden="true">${esc(h.icon)}</span>
    <span class="grow"><b>${esc(h.name)}</b><br><span class="dim">${habitNote(h, day)}</span></span>
    ${on ? `<span class="tick">${CHECK}</span>` : ''}</button>`;
}

function todayView() {
  const st = L.stats(state, today), lv = L.level(st.points), sp = L.spending(state, L.monthOf(today), today);
  const spent = sp.list.filter(e => e.day === today).reduce((n, e) => n + e.amount, 0);
  const monday = L.add(today, 1 - L.weekday(today)), t = state.timer;
  const week = L.WEEK.map((name, i) => {
    const d = L.add(monday, i), s = st.status[d] || 'out';
    return `<div class="small"><div class="cell ${s}">${s === 'full' ? '✓' : ''}</div>${d === today ? `<b>${name}</b>` : name}</div>`;
  }).join('');
  let lazy = '';
  if (t) lazy = lazyCard('⏱️', t.done ? 'Пять минут прошли' : `Таймер идёт: <span data-clock>${clock(t)}</span>`, t.done ? 'Посмотреть, что дальше' : esc(t.step));
  else if (L.remaining(state, today).length) lazy = lazyCard('🐢', 'Мне лень', 'Крошечный шаг и таймер на 5 минут');
  return `<header><p class="dim">${L.fullDay(today)}</p><h1>Сегодня</h1></header>
    ${installHint()}
    <p aria-live="polite"><b>${phrase(st)}</b></p>
    <section class="card stack" style="gap:16px">
      <div class="row"><span style="font-size:30px" aria-hidden="true">🔥</span>
        <div class="grow"><b style="font-size:20px" id="streak">${st.current ? L.daysText(st.current) + ' подряд' : 'Серия впереди'}</b>
        <p class="dim">${!st.best ? 'Отметь любую привычку' : st.best > st.current ? 'Рекорд: ' + L.daysText(st.best) : 'Это личный рекорд'}</p></div>
        <div style="width:92px"><b style="font-size:15px">Уровень ${lv.n}</b>${meter(lv.share)}</div></div>
      <div class="grid7 week" aria-hidden="true">${week}</div>
    </section>
    <section class="stack">${L.active(state).map(h => habitCard(h, today)).join('')}${lazy}</section>
    <section class="card row"><div class="grow"><b>Траты сегодня: <span class="num">${L.tenge(spent)}</span></b><p class="dim">${sp.left === null ? 'За месяц ' + L.tenge(sp.total) : sp.left >= 0 ? 'До лимита осталось ' + L.tenge(sp.left) : 'Сверх лимита ' + L.tenge(-sp.left)}</p></div>
      <button class="plus press" data-act="add" aria-label="Добавить трату">+</button></section>`;
}
const lazyCard = (icon, title, text) => `<button class="card lazy row" data-act="lazy"><span class="badge" aria-hidden="true">${icon}</span><span class="grow"><b>${title}</b><br><span class="dim">${text}</span></span></button>`;

const standalone = () => navigator.standalone === true || matchMedia('(display-mode: standalone)').matches;
function installHint() {
  if (standalone() || !/iPhone|iPad/.test(navigator.userAgent)) return '';
  return `<section class="card stack"><b>Сначала поставь иконку</b><p class="dim">Нажми «Поделиться» в Safari, затем «На экран “Домой”». Отмечай уже там: отметки из Safari в иконку не переносятся.</p></section>`;
}

const monthBar = m => `<div class="row between"><button class="link" style="width:44px;font-size:26px" data-act="month" data-n="-1" aria-label="Предыдущий месяц">‹</button><b>${L.monthName(m)}</b><button class="link" style="width:44px;font-size:26px" data-act="month" data-n="1" aria-label="Следующий месяц" ${m >= L.monthOf(today) ? 'disabled' : ''}>›</button></div>`;

function progressView() {
  const st = L.stats(state, today), lv = L.level(st.points), m = month || L.monthOf(today), list = L.badges(st, state.timersDone);
  const names = { full: 'всё выполнено', part: 'выполнена часть', rest: 'отдых', wait: 'ждёт отметки', empty: 'без отметок' };
  let cells = '<span></span>'.repeat(L.weekday(m + '-01') - 1);
  for (let i = 0; i < L.daysIn(m); i++) {
    const d = L.add(m + '-01', i), s = st.status[d] || 'out';
    cells += `<button class="cell press ${s}" data-act="day" data-day="${d}" aria-label="${L.dayMonth(d)}${names[s] ? ', ' + names[s] : ''}" ${s === 'out' ? 'disabled' : ''}>${i + 1}</button>`;
  }
  return `<h1>Прогресс</h1>
    <section class="card stack"><div class="row between"><h2>Уровень ${lv.n}</h2><span class="dim">${L.pointsText(st.points)}</span></div>${meter(lv.share)}<p class="dim">${lv.title}. До следующего уровня ${L.pointsText(lv.left)}.</p></section>
    <section class="card stack"><div class="figs"><div><b>${st.current}</b><span class="small">серия сейчас</span></div><div><b>${st.best}</b><span class="small">личный рекорд</span></div><div><b>${st.full}</b><span class="small">полных дней</span></div></div>
      <p class="small">Для серии хватает одной привычки в день. Дни отдыха её не обрывают.</p></section>
    <section class="card stack">${monthBar(m)}<div class="grid7 small" aria-hidden="true">${L.WEEK.map(w => `<span>${w}</span>`).join('')}</div><div class="grid7">${cells}</div>
      <div class="row legend small"><span><i style="background:var(--brand)"></i>всё</span><span><i style="background:var(--soft)"></i>часть</span><span><i style="border-color:var(--soft)"></i>отдых</span></div>
      <p class="small">Нажми на день, чтобы посмотреть или поправить отметки.</p></section>
    <div class="row between"><h2>Значки</h2><span class="dim">${list.filter(b => b.earned).length} из ${list.length}</span></div>
    <section class="two">${list.map(b => `<div class="card award ${b.earned ? 'got' : ''}"><span class="badge" aria-hidden="true">${b.icon}</span><b>${b.title}</b><p class="dim">${b.earned ? b.detail : b.target > 1 ? `${b.value} из ${b.target}` : b.detail}</p><p class="small">${b.earned ? 'Получен' : 'Впереди'}</p></div>`).join('')}</section>`;
}

function moneyView() {
  const m = month || L.monthOf(today), sp = L.spending(state, m, today), max = sp.categories[0]?.[1] || 1;
  let days = '', last = '';
  for (const e of sp.list) {
    if (e.day !== last) {
      const n = L.diff(today, e.day), sum = sp.list.filter(x => x.day === e.day).reduce((a, x) => a + x.amount, 0);
      days += `${last ? '</div></section>' : ''}<section class="stack"><div class="row between dim"><span>${n === 0 ? 'Сегодня' : n === 1 ? 'Вчера' : L.fullDay(e.day)}</span><span class="num">${L.tenge(sum)}</span></div><div class="card" style="padding:4px 16px">`;
      last = e.day;
    }
    const [icon, title] = L.CATEGORIES[e.category];
    days += `<button class="line row" data-act="edit" data-id="${e.id}"><span aria-hidden="true">${icon}</span><span class="grow">${title}${e.comment ? `<br><span class="dim">${esc(e.comment)}</span>` : ''}</span><b class="num">${L.tenge(e.amount)}</b></button>`;
  }
  if (last) days += '</div></section>';
  return `<h1>Расходы</h1>${monthBar(m)}
    <section class="card stack"><div><p class="dim">Потрачено</p><p class="big" id="total">${L.tenge(sp.total)}</p></div>
      ${sp.limit === null ? '' : `${meter(sp.total / sp.limit, sp.total >= sp.limit * .8)}<div class="row between"><b>${sp.left >= 0 ? 'Осталось ' + L.tenge(sp.left) : 'Сверх лимита ' + L.tenge(-sp.left)}</b><span class="dim">из ${L.tenge(sp.limit)}</span></div>${sp.perDay ? `<p class="dim">Примерно ${L.tenge(sp.perDay)} в день до конца месяца</p>` : ''}`}
      ${m === L.monthOf(today) ? `<button class="link" style="text-align:left" data-act="limit">${sp.limit === null ? 'Задать лимит на месяц' : 'Изменить лимит'}</button>` : ''}</section>
    <button class="main press" data-act="add">+ Добавить трату</button>
    ${sp.list.length ? `<section class="card stack" style="gap:16px"><b>Куда ушли деньги</b>${sp.categories.map(([c, n]) => `<div class="bar"><div class="row dim"><span aria-hidden="true">${L.CATEGORIES[c][0]}</span><span class="grow"><span style="color:var(--ink)">${L.CATEGORIES[c][1]}</span> ${Math.round(n / sp.total * 100)}%</span><b class="num" style="color:var(--ink)">${L.tenge(n)}</b></div><i style="width:${n / max * 100}%"></i></div>`).join('')}</section>${days}`
      : '<section class="card center stack"><b>Трат пока нет</b><p class="dim">Нажми «Добавить трату», это займёт пару секунд.</p></section>'}`;
}

function settingsView() {
  const lim = L.limitFor(state, L.monthOf(today));
  return `<h1>Настройки</h1>
    <section class="stack"><p class="dim">Привычки</p><div class="card" style="padding:4px 16px">${L.active(state).map(h => `<button class="line row" data-act="habit" data-id="${h.id}"><span aria-hidden="true">${esc(h.icon)}</span><span class="grow">${esc(h.name)}<br><span class="dim">${L.scheduleText(L.daysFor(h, today))}</span></span><span class="dim">›</span></button>`).join('')}</div></section>
    <section class="stack"><p class="dim">Расходы</p><div class="card" style="padding:4px 16px"><button class="line row" data-act="limit"><span class="grow">Лимит на месяц</span><span class="dim">${lim ? L.tenge(lim) : 'Не задан'} ›</span></button></div></section>
    <section class="stack"><p class="dim">Напоминание раз в день</p><div class="card dim">Сайт не умеет напоминать сам. Открой на айфоне «Напоминания», создай «Мой день», выбери время и повтор «Ежедневно».</div></section>
    <section class="stack"><p class="dim">Данные</p><div class="card" style="padding:4px 16px"><button class="line" data-act="export">Сохранить копию в файл</button><button class="line" data-act="import">Восстановить из копии</button></div>
      <p class="small">Всё хранится только на этом телефоне. Если удалить иконку с экрана или очистить данные сайтов, отметки и траты пропадут. Иногда сохраняй копию.</p></section>
    <input type="file" id="file" accept="application/json,.json" hidden>`;
}

const VIEWS = { today: todayView, progress: progressView, money: moneyView, settings: settingsView };
function render() {
  main.innerHTML = VIEWS[tab]();
  $('#tabs').innerHTML = Object.entries(TABS).map(([id, [name, path]]) => `<button data-act="tab" data-id="${id}" ${id === tab ? 'aria-current="page"' : ''}><svg viewBox="0 0 24 24" aria-hidden="true">${path}</svg>${name}</button>`).join('');
}

// ---------- Окна ----------
let form = null; // что сейчас редактируется
const head = (title, close = 'Отмена') => `<div class="head"><button class="link" data-act="close">${close}</button><b>${title}</b></div>`;
function open(view) { form = view; draw(); if (!sheet.open) sheet.showModal(); sheet.scrollTop = 0; }
function draw() { sheet.innerHTML = SHEETS[form.type](form); }
function close() { sheet.close(); }
sheet.addEventListener('close', () => { form = null; sheet.innerHTML = ''; render(); });
for (const d of [sheet, party]) d.addEventListener('click', e => { if (e.target === d) { const r = d.getBoundingClientRect(); if (e.clientY < r.top || e.clientY > r.bottom || e.clientX < r.left || e.clientX > r.right) d.close(); } });

const amountField = f => `<label class="amount"><input id="amount" inputmode="numeric" autocomplete="off" placeholder="0" aria-label="Сумма в тенге" value="${f.amount ? L.group(f.amount) : ''}"><span class="dim" style="font-size:inherit">₸</span></label>`;
const ICONS = ['📖', '🎓', '🏋️', '🚶', '🏃', '🌍', '✏️', '💻', '🎨', '🎵', '🌿', '💧', '😴', '🧠'];
const SHEETS = {
  expense: f => `${head(f.id ? 'Трата' : 'Новая трата')}<div class="body">${amountField(f)}
    <div class="cats">${Object.entries(L.CATEGORIES).map(([id, [icon, name]]) => `<button class="on press" data-act="cat" data-id="${id}" aria-pressed="${f.category === id}"><span aria-hidden="true">${icon}</span>${name}</button>`).join('')}</div>
    <button class="main" data-act="save-expense" ${f.amount && f.category ? '' : 'disabled'}>Сохранить</button>
    <input data-f="comment" maxlength="200" placeholder="Комментарий, если нужен" aria-label="Комментарий" value="${esc(f.comment)}">
    <label class="field"><span>Дата</span><input type="date" data-f="day" max="${today}" value="${f.day}"></label>
    ${f.id ? '<button class="link bad" data-act="delete">Удалить трату</button>' : ''}</div>`,
  limit: f => `${head('Лимит на месяц')}<div class="body">${amountField(f)}<p class="dim center">Действует с этого месяца, пока ты его не изменишь.</p>
    <button class="main" data-act="save-limit" ${f.amount ? '' : 'disabled'}>Сохранить</button>${f.had ? '<button class="link bad" data-act="no-limit">Убрать лимит</button>' : ''}</div>`,
  habit: f => `${head(f.replace ? 'Новая привычка' : 'Привычка')}<div class="body">
    <label class="field"><span>Название</span><input data-f="name" maxlength="40" value="${esc(f.name)}"></label>
    ${f.replace ? `<p class="small">«${esc(f.old)}» уйдёт с экрана, но её отметки и очки останутся.</p>` : ''}
    <div class="field"><span>Дни</span><div class="picks">${L.WEEK.map((w, i) => `<button class="on" data-act="weekday" data-n="${i + 1}" aria-pressed="${f.days.includes(i + 1)}">${w}</button>`).join('')}</div>
      <p class="small">${f.days.length ? 'Остальные дни для отдыха, серию они не обрывают. Новые дни действуют с сегодняшнего.' : 'Выбери хотя бы один день.'}</p></div>
    <div class="field"><span>Значок</span><div class="picks icons">${ICONS.map(i => `<button class="on" data-act="icon" data-id="${i}" aria-label="Значок ${i}" aria-pressed="${f.icon === i}">${i}</button>`).join('')}</div></div>
    <label class="field"><span>Начало</span><input type="date" data-f="start" value="${f.start}"></label>
    <label class="field"><span>Первый шаг для «Мне лень», можно не заполнять</span><input data-f="firstStep" maxlength="120" placeholder="Например, открыть учебник" value="${esc(f.firstStep)}"></label>
    <button class="main" data-act="save-habit" ${f.name.trim() && f.days.length ? '' : 'disabled'}>Сохранить</button>
    ${f.replace ? '' : '<button class="link" data-act="replace">Заменить новой привычкой</button>'}</div>`,
  day: f => `${head(L.fullDay(f.day), 'Готово')}<div class="body stack">${state.habits.filter(h => L.isDone(state, h, f.day) || (f.day >= h.start && !(h.archived && f.day >= h.archived))).map(h => habitCard(h, f.day)).join('')}</div>`,
  lazy: f => {
    const t = state.timer;
    if (t) {
      const h = L.active(state).find(x => x.id === t.habit);
      if (!t.done) return `${head('Пять минут', 'Свернуть')}<div class="body" style="${tint(h)}"><p class="step" style="padding:4px 0">${esc(t.step)}</p>
        <div class="ring"><svg viewBox="0 0 230 230" aria-hidden="true"><circle cx="115" cy="115" r="105"/><circle cx="115" cy="115" r="105" pathLength="100" stroke-dasharray="100" data-ring stroke-dashoffset="${100 - left(t) / (t.end - t.start) * 100}"/></svg><span data-clock role="timer">${clock(t)}</span></div>
        <p class="dim center">Оставь этот экран открытым: сигнала, если закрыть, не будет. Но время всё равно засчитается.</p><button class="link" data-act="stop">Остановить</button></div>`;
      const canMark = h && today >= h.start && !L.isDone(state, h, today);
      return `${head('', 'Закрыть')}<div class="body center" style="${tint(h)}"><span class="badge" style="width:112px;height:112px;font-size:54px;margin:12px auto 0" aria-hidden="true">🎉</span><h1>Пять минут есть!</h1><p class="dim">Начать было самым трудным, и это позади. Пять минут тоже считаются.</p>
        ${canMark ? `<button class="main" data-act="lazy-mark" data-id="${h.id}">Отметить «${esc(h.name)}»</button>` : ''}${h ? '<button class="link" data-act="again">Ещё 5 минут</button>' : ''}<button class="link" data-act="enough">На сегодня хватит</button></div>`;
    }
    const list = L.remaining(state, today).length ? L.remaining(state, today) : L.active(state);
    const h = list.find(x => x.id === f.habit) || list[0], steps = L.steps(h);
    f.habit = h.id; f.step = steps[f.n % steps.length];
    return `${head('', 'Закрыть')}<div class="body" style="${tint(h)}"><h2 class="center">Всё делать не нужно.<br>Только этот шаг:</h2>
      ${list.length > 1 ? `<div class="chips">${list.map(x => `<button class="on" data-act="lazy-habit" data-id="${x.id}" aria-pressed="${x === h}">${esc(x.name)}</button>`).join('')}</div>` : ''}
      <p class="step" id="step">${esc(f.step)}</p><button class="link" data-act="other">Другой шаг</button><button class="main" data-act="start">Начать, всего 5 минут</button></div>`;
  },
};

// ---------- Таймер ----------
const params = new URLSearchParams(location.search);
// Короткий таймер нужен только для проверки на своём компьютере.
const LAZY_MS = location.hostname === 'localhost' && Number(params.get('lazy')) ? Number(params.get('lazy')) * 1000 : 300000;
const left = t => Math.max(0, Math.min(t.end - Date.now(), t.end - t.start));
const clock = t => { const s = Math.ceil(left(t) / 1000); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };
let wake = null;
async function keepAwake(on) {
  try {
    if (on && !wake && document.visibilityState === 'visible') { wake = await navigator.wakeLock.request('screen'); wake.addEventListener('release', () => { wake = null; }); }
    if (!on && wake) await wake.release();
  } catch { /* телефон не разрешил, таймер работает и так */ }
}
function startTimer(habit, step) {
  const now = Date.now();
  state.timer = { habit, step, start: now, end: now + LAZY_MS, done: false };
  save(); draw(); keepAwake(true);
}
function tick() {
  const t = state.timer;
  if (!t || t.done) return;
  if (Date.now() >= t.end) {
    keepAwake(false);
    rewarding(() => { t.done = true; state.timersDone++; });
    navigator.vibrate?.([80, 60, 80]);
    if (form?.type === 'lazy') draw();
    if (!form) render();
    return;
  }
  for (const el of document.querySelectorAll('[data-clock]')) el.textContent = clock(t);
  document.querySelector('[data-ring]')?.setAttribute('stroke-dashoffset', 100 - left(t) / (t.end - t.start) * 100);
}
setInterval(tick, 500);

// ---------- Награды ----------
function rewarding(action) {
  const look = () => { const st = L.stats(state, today); return { got: L.badges(st, state.timersDone).filter(b => b.earned), lv: L.level(st.points) }; };
  const before = look(); action(); const after = look();
  const fresh = after.got.filter(b => !before.got.some(x => x.id === b.id) && !state.celebrated.includes(b.id));
  const key = 'level-' + after.lv.n, up = after.lv.n > before.lv.n && !state.celebrated.includes(key);
  state.celebrated.push(...fresh.map(b => b.id), ...(up ? [key] : []));
  save();
  if (!fresh.length && !up) return;
  const row = (icon, title, text) => `<div><span class="badge" aria-hidden="true">${icon}</span><h2>${title}</h2><p class="dim">${text}</p></div>`;
  party.innerHTML = `<div class="stack">${up ? row('⬆️', 'Уровень ' + after.lv.n, after.lv.title) : ''}${fresh.map(b => row(b.icon, b.title, b.detail)).join('')}<button class="main" data-act="party-close">Здорово</button></div>`;
  if (!party.open) party.showModal();
  confetti();
}

function toggle(h, day) {
  const mark = `${h.id}|${day}`;
  if (day > today || day < h.start && !state.marks.includes(mark)) return;
  if (state.marks.includes(mark)) { state.marks = state.marks.filter(m => m !== mark); cheer = ''; save(); return; }
  rewarding(() => state.marks.push(mark));
  navigator.vibrate?.(20);
  const full = L.stats(state, day).status[day] === 'full';
  if (full) confetti();
  cheer = pick(full && day === today ? FULL : CHEER);
  popped = h.id;
}

let frame = 0;
function confetti() {
  if (matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  const c = $('#confetti'), g = c.getContext('2d'), k = devicePixelRatio || 1, W = c.width = innerWidth * k, H = c.height = innerHeight * k;
  const r = (a, b) => a + Math.random() * (b - a), colors = ['#0f9b6c', '#ff8a4c', '#ffc24b', '#7b79ee', '#4dbbe0'];
  const bits = Array.from({ length: 80 }, () => ({ x: r(.1, .9), dx: r(-.25, .25), up: r(.35, .9), spin: r(-9, 9), s: r(7, 12) * k, c: colors[Math.floor(r(0, 5))] }));
  const start = performance.now();
  cancelAnimationFrame(frame);
  (function step(now) {
    const p = Math.max(0, (now - start) / 2400);
    g.clearRect(0, 0, W, H);
    if (p >= 1) return;
    g.globalAlpha = p > .8 ? (1 - p) * 5 : 1;
    for (const b of bits) {
      g.save(); g.translate((b.x + b.dx * p) * W, H * (1.02 - 4.4 * b.up * p * (1 - p))); g.rotate(b.spin * p);
      g.fillStyle = b.c; g.fillRect(-b.s / 2, -b.s / 3, b.s, b.s * .66); g.restore();
    }
    frame = requestAnimationFrame(step);
  })(start);
}

// ---------- Копия данных ----------
async function exportData() {
  const file = new File([JSON.stringify(state)], `my-day-${today}.json`, { type: 'application/json' });
  if (navigator.canShare?.({ files: [file] })) {
    try { await navigator.share({ files: [file] }); return; } catch (e) { if (e.name === 'AbortError') return; }
  }
  const a = document.createElement('a');
  a.href = URL.createObjectURL(file); a.download = file.name; a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 10000);
}
document.addEventListener('change', async e => {
  if (e.target.id !== 'file' || !e.target.files[0]) return;
  let data = null;
  try { data = L.restore(JSON.parse(await e.target.files[0].text())); } catch { /* не JSON */ }
  e.target.value = '';
  if (!data) return alert('Это не копия «Моего дня». Текущие данные не изменились.');
  if (!confirm(`Заменить текущие данные копией? В ней ${data.marks.length} отметок и ${data.expenses.length} трат.`)) return;
  state = data; save(); render();
});

// ---------- Нажатия ----------
const habitById = id => state.habits.find(h => h.id === id);
const ACT = {
  tab: d => { tab = d.id; month = null; render(); scrollTo(0, 0); },
  month: d => { month = L.addMonth(month || L.monthOf(today), Number(d.n)); render(); },
  mark: d => { toggle(habitById(d.id), d.day); if (form) draw(); render(); popped = null; },
  day: d => open({ type: 'day', day: d.day }),
  close, 'party-close': () => party.close(),
  // Расходы
  add: () => { open({ type: 'expense', amount: 0, category: null, comment: '', day: today }); $('#amount').focus(); },
  edit: d => open({ type: 'expense', ...state.expenses.find(e => e.id === d.id) }),
  cat: d => { form.category = d.id; for (const b of sheet.querySelectorAll('.cats button')) b.setAttribute('aria-pressed', b.dataset.id === d.id); check(); },
  'save-expense': () => {
    const { id, amount, category, comment } = form, day = form.day && form.day <= today ? form.day : today;
    const old = state.expenses.find(e => e.id === id), next = { amount, category, comment: comment.trim(), day };
    if (old) Object.assign(old, next); else state.expenses.push({ id: newId(), at: Date.now(), ...next });
    save(); close();
  },
  delete: () => { if (confirm('Удалить эту трату?')) { state.expenses = state.expenses.filter(e => e.id !== form.id); save(); close(); } },
  limit: () => { const n = L.limitFor(state, L.monthOf(today)); open({ type: 'limit', amount: n || 0, had: !!n }); $('#amount').focus(); },
  'save-limit': () => { L.setLimit(state, form.amount, L.monthOf(today)); save(); close(); },
  'no-limit': () => { L.setLimit(state, null, L.monthOf(today)); save(); close(); },
  // Привычки
  habit: d => { const h = habitById(d.id); open({ type: 'habit', id: h.id, name: h.name, icon: h.icon, firstStep: h.firstStep, start: h.start, days: [...L.daysFor(h, today)] }); },
  weekday: d => { const n = Number(d.n); form.days = form.days.includes(n) ? form.days.filter(x => x !== n) : [...form.days, n].sort(); draw(); },
  icon: d => { form.icon = d.id; draw(); },
  replace: () => { form = { ...form, replace: true, old: form.name, name: '', icon: '🌿', firstStep: '', start: today }; draw(); sheet.scrollTop = 0; },
  'save-habit': () => {
    const h = habitById(form.id), i = state.habits.indexOf(h), { icon, days } = form, name = form.name.trim(), firstStep = form.firstStep.trim(), start = form.start || today;
    if (form.replace) {
      const next = { id: newId(), kind: 'custom', name, icon, tint: h.tint, firstStep, start, schedule: [{ from: start, days }], archived: null };
      if (state.marks.some(m => m.startsWith(h.id + '|'))) { h.archived = today; state.habits.splice(i + 1, 0, next); } else state.habits[i] = next;
      if (state.timer?.habit === h.id) { state.timer = null; keepAwake(false); }
    } else { Object.assign(h, { name, icon, firstStep, start }); L.setDays(h, days, today); }
    save(); close();
  },
  // «Мне лень»
  lazy: () => open({ type: 'lazy', n: 0 }),
  other: () => { form.n++; draw(); },
  'lazy-habit': d => { form.habit = d.id; form.n = 0; draw(); },
  start: () => startTimer(form.habit, form.step),
  again: () => startTimer(state.timer.habit, 'Продолжай с того же места.'),
  stop: () => { state.timer = null; save(); keepAwake(false); draw(); },
  enough: () => { state.timer = null; save(); close(); },
  'lazy-mark': d => { state.timer = null; close(); toggle(habitById(d.id), today); save(); render(); popped = null; },
  // Данные
  export: exportData, import: () => $('#file').click(),
};
const newId = () => Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 10);
function check() {
  const b = sheet.querySelector('.main');
  if (form.type === 'expense') b.disabled = !(form.amount && form.category);
  if (form.type === 'limit') b.disabled = !form.amount;
  if (form.type === 'habit') b.disabled = !(form.name.trim() && form.days.length);
}
document.addEventListener('click', e => {
  const b = e.target.closest('[data-act]');
  if (b && !b.disabled) { refresh(); ACT[b.dataset.act](b.dataset); }
});
document.addEventListener('input', e => {
  if (!form) return;
  if (e.target.id === 'amount') { form.amount = L.parseAmount(e.target.value); e.target.value = form.amount ? L.group(form.amount) : ''; }
  else if (e.target.dataset.f) form[e.target.dataset.f] = e.target.value;
  check();
});

// ---------- Новый день и возвращение ----------
function refresh() {
  const now = L.localDay();
  if (now === today) return false;
  today = now; cheer = ''; month = null;
  return true;
}
function wakeUp() {
  if (document.visibilityState !== 'visible') return;
  refresh();
  const t = state.timer;
  if (t && Date.now() - t.end > 3 * 3600000) { state.timer = null; save(); }
  else if (t) { tick(); if (!t.done) keepAwake(true); }
  if (!form) render();
}
document.addEventListener('visibilitychange', wakeUp);
setInterval(() => { if (refresh() && !form) render(); }, 30000);

save(); render(); wakeUp();
if (state.timer) open({ type: 'lazy', n: 0 });
navigator.storage?.persist?.().catch(() => {});
if ('serviceWorker' in navigator) navigator.serviceWorker.register('sw.js').catch(() => {});
