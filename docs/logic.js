// Расчёты без экрана: дни, серии, очки, значки, расходы.
// День хранится строкой «2027-01-04», поэтому часовой пояс отметки не сдвигает.

const DAY_MS = 86400000;
export const ord = iso => Math.round(Date.parse(iso + 'T00:00:00Z') / DAY_MS);
export const iso = n => new Date(n * DAY_MS).toISOString().slice(0, 10);
export const add = (day, n) => iso(ord(day) + n);
export const diff = (a, b) => ord(a) - ord(b);
/** 1 — понедельник, 7 — воскресенье. */
export const weekday = day => ((ord(day) + 3) % 7 + 7) % 7 + 1;
export const monthOf = day => day.slice(0, 7);
export const localDay = (date = new Date()) =>
  `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
export function addMonth(month, n) {
  const [y, m] = month.split('-').map(Number);
  const i = y * 12 + m - 1 + n;
  return `${Math.floor(i / 12)}-${String(i % 12 + 1).padStart(2, '0')}`;
}
export const daysIn = month => diff(addMonth(month, 1) + '-01', month + '-01');

// ---------- Русский текст ----------
export const WEEK = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
export const ON_DAY = ['в понедельник', 'во вторник', 'в среду', 'в четверг', 'в пятницу', 'в субботу', 'в воскресенье'];
const cap = s => s[0].toUpperCase() + s.slice(1);
const fmt = (day, o) => new Intl.DateTimeFormat('ru-RU', { timeZone: 'UTC', ...o }).format(new Date(ord(day) * DAY_MS));
export const dayMonth = day => fmt(day, { day: 'numeric', month: 'long' });
export const fullDay = day => cap(fmt(day, { weekday: 'long', day: 'numeric', month: 'long' }));
export const monthName = m => `${cap(fmt(m + '-01', { month: 'long' }))} ${m.slice(0, 4)}`;
export function plural(n, one, few, many) {
  const t = Math.abs(n) % 100, u = t % 10;
  if (t > 10 && t < 15) return many;
  return u === 1 ? one : u > 1 && u < 5 ? few : many;
}
export const daysText = n => `${n} ${plural(n, 'день', 'дня', 'дней')}`;
export const pointsText = n => `${group(n)} ${plural(n, 'очко', 'очка', 'очков')}`;
export const group = n => String(Math.abs(n)).replace(/\B(?=(\d{3})+$)/g, '\u00a0');
export const tenge = n => (n < 0 ? '−' : '') + group(n) + '\u00a0₸';
export const parseAmount = text => Number(String(text).replace(/\D/g, '').slice(0, 9)) || 0;
export const scheduleText = days => days.length === 7 ? 'Каждый день' : [...days].sort().map(d => WEEK[d - 1]).join(', ');

// ---------- Данные ----------
export const GYM_START = '2027-01-04';
const ALL = [1, 2, 3, 4, 5, 6, 7];
export function initial(today) {
  const habit = (id, kind, name, icon, tint, start, days) =>
    ({ id, kind, name, icon, tint, firstStep: '', start, schedule: [{ from: start, days }], archived: null });
  return {
    app: 'my-day', version: 1,
    habits: [
      habit('study', 'study', 'Учёба', '🎓', 'indigo', today, ALL),
      habit('sport', 'sport', 'Спорт', '🏋️', 'orange', GYM_START, [1, 3, 5]),
      habit('reading', 'reading', 'Чтение', '📖', 'blue', today, ALL),
    ],
    marks: [], expenses: [], limits: [], celebrated: [], timersDone: 0, timer: null,
  };
}

const isDay = d => typeof d === 'string' && /^\d{4}-\d\d-\d\d$/.test(d) && !Number.isNaN(ord(d)) && iso(ord(d)) === d;
const isId = s => typeof s === 'string' && /^[\w-]{1,64}$/.test(s);
/** Проверяет файл копии или сохранённые данные. Возвращает null, если это не они. */
export function restore(raw) {
  const okDays = a => Array.isArray(a) && a.length > 0 && a.every(d => ALL.includes(d));
  if (!raw || raw.app !== 'my-day' || !Array.isArray(raw.habits) || !raw.habits.length) return null;
  const okHabit = h => h && isId(h.id) && typeof h.name === 'string' && typeof h.icon === 'string' && isDay(h.start)
    && (h.archived == null || isDay(h.archived)) && Array.isArray(h.schedule) && h.schedule.length
    && h.schedule.every(p => p && isDay(p.from) && okDays(p.days));
  if (!raw.habits.every(okHabit)) return null;
  const list = (v, ok) => Array.isArray(v) ? v.filter(ok) : [];
  const t = raw.timer;
  return {
    app: 'my-day', version: 1,
    habits: raw.habits.map(h => ({
      id: h.id, kind: ['study', 'sport', 'reading'].includes(h.kind) ? h.kind : 'custom', name: h.name, icon: h.icon,
      tint: ['indigo', 'orange', 'blue'].includes(h.tint) ? h.tint : 'blue', firstStep: String(h.firstStep || ''),
      start: h.start, schedule: h.schedule, archived: h.archived || null,
    })),
    marks: [...new Set(list(raw.marks, m => typeof m === 'string' && isId(m.split('|')[0]) && isDay(m.split('|')[1])))],
    expenses: list(raw.expenses, e => e && isId(e.id) && Number.isInteger(e.amount) && e.amount > 0 && isDay(e.day))
      .map(e => ({ id: e.id, amount: e.amount, day: e.day, at: Number(e.at) || 0, comment: String(e.comment || ''), category: CATEGORIES[e.category] ? e.category : 'other' })),
    limits: list(raw.limits, l => l && /^\d{4}-\d\d$/.test(l.from) && (l.amount === null || l.amount > 0)),
    celebrated: list(raw.celebrated, c => typeof c === 'string'),
    timersDone: Number(raw.timersDone) || 0,
    timer: t && isId(t.habit) && Number.isFinite(t.start) && Number.isFinite(t.end) ? { habit: t.habit, step: String(t.step || ''), start: t.start, end: t.end, done: !!t.done } : null,
  };
}

// ---------- Привычки ----------
export const daysFor = (h, day) => (h.schedule.filter(p => p.from <= day).at(-1) || h.schedule[0]).days;
export const planned = (h, day) => day >= h.start && !(h.archived && day >= h.archived) && daysFor(h, day).includes(weekday(day));
/** Новые дни действуют с указанной даты и не переписывают прошлое. */
export function setDays(h, days, from) {
  days = [...days].sort();
  if (String(days) === String([...daysFor(h, from)].sort()) && !h.schedule.some(p => p.from > from)) return;
  h.schedule = [...h.schedule.filter(p => p.from < from), { from, days }];
}
export function nextPlanned(h, day) {
  const base = day >= h.start ? day : add(h.start, -1);
  for (let i = 1; i <= 7; i++) if (planned(h, add(base, i))) return add(base, i);
  return null;
}
export const active = s => s.habits.filter(h => !h.archived);
export const isDone = (s, h, day) => s.marks.includes(`${h.id}|${day}`);
export const remaining = (s, today) => active(s).filter(h => planned(h, today) && !isDone(s, h, today));

/** Серия одной привычки. Отдых пропускаем, сегодня пропуском ещё не считаем. */
export function habitStreak(s, h, today) {
  const done = new Set(s.marks.filter(m => m.startsWith(h.id + '|')).map(m => m.split('|')[1]));
  const first = [h.start, ...done].sort()[0];
  let current = 0, best = 0;
  for (let n = ord(first); n <= ord(today); n++) {
    const day = iso(n);
    if (done.has(day)) best = Math.max(best, ++current);
    else if (day !== today && planned(h, day)) current = 0;
  }
  return { current, best };
}

export function stats(s, today) {
  const marks = new Set(s.marks.filter(m => m.split('|')[1] <= today));
  const first = [today, ...s.habits.map(h => h.start), ...[...marks].map(m => m.split('|')[1])].sort()[0];
  let current = 0, best = 0, full = 0, missed = 0, began = false, comeback = false;
  const status = {};
  for (let n = ord(first); n <= ord(today); n++) {
    const day = iso(n);
    const plan = s.habits.filter(h => planned(h, day));
    const any = s.habits.some(h => marks.has(`${h.id}|${day}`));
    const all = plan.every(h => marks.has(`${h.id}|${day}`));
    if (any) {
      best = Math.max(best, ++current);
      if (began && missed >= 2) comeback = true;
      began = true; missed = 0;
      if (plan.length && all) full++;
      status[day] = all ? 'full' : 'part';
    } else if (!plan.length) status[day] = 'rest';
    else if (day === today) status[day] = 'wait';
    else { status[day] = 'empty'; current = 0; missed++; }
  }
  const count = kind => { const ids = s.habits.filter(h => h.kind === kind).map(h => h.id); return [...marks].filter(m => ids.includes(m.split('|')[0])).length; };
  return { current, best, full, comeback, status, points: marks.size * 10 + full * 10, workouts: count('sport'), study: count('study') };
}

export const threshold = n => 25 * (n - 1) * (n + 2) / 2;
export function level(points) {
  let n = 1;
  while (points >= threshold(n + 1)) n++;
  const title = n < 2 ? 'Начало пути' : n < 3 ? 'Разгон' : n < 5 ? 'Свой ритм' : n < 8 ? 'Уверенный ход' : n < 12 ? 'Крепкая опора' : n < 20 ? 'Мастер постоянства' : 'Легенда';
  return { n, title, left: threshold(n + 1) - points, share: (points - threshold(n)) / (threshold(n + 1) - threshold(n)) };
}

export function badges(st, timersDone) {
  const b = (id, icon, title, detail, value, target = 1) => ({ id, icon, title, detail, value, target, earned: value >= target });
  return [
    b('first-day', '✨', 'Первый день', 'Первая отметка', st.best),
    b('first-workout', '🏋️', 'Первая тренировка', 'Начало положено', st.workouts),
    b('timer', '🐢', 'Лень не помеха', 'Пять минут по таймеру', timersDone),
    b('full-day', '✅', 'Всё за день', 'Все привычки дня', st.full),
    b('streak-3', '🔥', 'Три подряд', 'Серия 3 дня', st.best, 3),
    b('streak-7', '🚀', 'Неделя', 'Серия 7 дней', st.best, 7),
    b('comeback', '💪', 'Снова в деле', 'Возвращение после паузы', st.comeback ? 1 : 0),
    b('workouts-10', '🥇', 'Десять тренировок', 'Зал стал привычным', st.workouts, 10),
    b('streak-14', '🌿', 'Две недели', 'Серия 14 дней', st.best, 14),
    b('study-20', '🎓', 'Двадцать дней учёбы', 'Знания копятся', st.study, 20),
    b('full-10', '⭐', 'Десять полных дней', 'Все привычки 10 раз', st.full, 10),
    b('streak-30', '🌙', 'Месяц', 'Серия 30 дней', st.best, 30),
    b('workouts-50', '🏆', 'Пятьдесят тренировок', 'Это уже образ жизни', st.workouts, 50),
    b('streak-100', '👑', 'Сто дней', 'Серия 100 дней', st.best, 100),
  ];
}

/** Крошечные шаги. Свой шаг из настроек идёт первым. */
export function steps(h) {
  const own = h.firstStep ? [h.firstStep] : [];
  if (h.kind === 'study') return [...own, 'Открой тетрадь или конспект. Пока больше ничего.', 'Прочитай один абзац.', 'Реши одно самое лёгкое задание.', 'Выпиши три слова по теме.'];
  if (h.kind === 'sport') return [...own, 'Надень спортивную форму.', 'Собери сумку в зал.', 'Сделай десять приседаний.', 'Разомни плечи и спину.'];
  if (h.kind === 'reading' && h.name === 'Чтение') return [...own, 'Открой книгу на закладке.', 'Прочитай одну страницу.', 'Сядь удобно и прочитай один абзац.'];
  return [...own, 'Приготовь всё, что понадобится.', 'Сделай самую лёгкую часть.', 'Просто начни, качество сейчас неважно.'];
}

// ---------- Расходы ----------
export const CATEGORIES = {
  food: ['🛒', 'Продукты'], cafe: ['☕', 'Кафе'], transport: ['🚌', 'Транспорт'], home: ['🏠', 'Дом'],
  health: ['💊', 'Здоровье'], sport: ['🏋️', 'Спорт'], clothes: ['👕', 'Одежда'], fun: ['🎮', 'Отдых'],
  study: ['🎓', 'Учёба'], bills: ['📶', 'Связь'], gifts: ['🎁', 'Подарки'], other: ['📦', 'Другое'],
};
export const limitFor = (s, month) => s.limits.filter(l => l.from <= month).at(-1)?.amount ?? null;
export function setLimit(s, amount, month) {
  s.limits = [...s.limits.filter(l => l.from < month), { from: month, amount: amount || null }];
}
export function spending(s, month, today) {
  const list = s.expenses.filter(e => monthOf(e.day) === month).sort((a, b) => b.day.localeCompare(a.day) || b.at - a.at);
  const total = list.reduce((n, e) => n + e.amount, 0);
  const sums = {};
  for (const e of list) sums[e.category] = (sums[e.category] || 0) + e.amount;
  const limit = limitFor(s, month);
  const left = limit === null ? null : limit - total;
  const perDay = left > 0 && monthOf(today) === month ? Math.floor(left / (daysIn(month) - Number(today.slice(8)) + 1)) : null;
  return { list, total, limit, left, perDay, categories: Object.entries(sums).sort((a, b) => b[1] - a[1]) };
}
