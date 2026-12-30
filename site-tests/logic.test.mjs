import test from 'node:test';
import assert from 'node:assert/strict';
import * as L from '../docs/logic.js';

const eq = assert.deepEqual;
const make = (today = '2027-01-04') => L.initial(today);
const mark = (s, id, ...days) => { for (const d of days) s.marks.push(`${id}|${d}`); return s; };

test('дни и русский текст', () => {
  eq(L.weekday('2027-01-04'), 1);
  eq(L.weekday('2026-12-30'), 3);
  eq(L.add('2026-12-31', 1), '2027-01-01');
  eq(L.addMonth('2026-12', 1), '2027-01');
  eq(L.addMonth('2027-01', -1), '2026-12');
  eq(L.daysIn('2028-02'), 29);
  eq([1, 2, 5, 11, 21, 111].map(L.daysText), ['1 день', '2 дня', '5 дней', '11 дней', '21 день', '111 дней']);
  eq(L.fullDay('2027-01-04'), 'Понедельник, 4 января');
  eq(L.monthName('2027-01'), 'Январь 2027');
  eq(L.tenge(1250000), '1\u00a0250\u00a0000\u00a0₸');
  eq(L.parseAmount('12\u00a0500 ₸'), 12500);
  eq(L.scheduleText([5, 1, 3]), 'Пн, Ср, Пт');
});

test('зал с 4 января по Пн, Ср, Пт', () => {
  const sport = make('2026-12-30').habits[1];
  eq(['2027-01-01', '2027-01-04', '2027-01-05', '2027-01-06', '2027-01-08'].map(d => L.planned(sport, d)), [false, true, false, true, true]);
  eq(L.remaining(make('2026-12-30'), '2026-12-30').map(h => h.name), ['Учёба', 'Чтение']);
  eq(L.nextPlanned(sport, '2026-12-30'), '2027-01-04');
});

test('отдых не обрывает серию, пропуск обрывает, рекорд остаётся', () => {
  const s = mark(make(), 'sport', '2027-01-04', '2027-01-06', '2027-01-08');
  eq(L.habitStreak(s, s.habits[1], '2027-01-10'), { current: 3, best: 3 });
  eq(L.habitStreak(s, s.habits[1], '2027-01-11'), { current: 3, best: 3 });
  eq(L.habitStreak(s, s.habits[1], '2027-01-12'), { current: 0, best: 3 });
  s.habits = [s.habits[1]];
  const st = L.stats(s, '2027-01-10');
  eq([st.current, st.status['2027-01-05'], st.status['2027-01-04']], [3, 'rest', 'full']);
});

test('для серии дня хватает одной привычки, очки за полный день', () => {
  const s = mark(make(), 'study', '2027-01-04', '2027-01-06');
  mark(s, 'reading', '2027-01-05', '2027-01-06'); mark(s, 'sport', '2027-01-06');
  const st = L.stats(s, '2027-01-06');
  eq([st.current, st.best, st.full, st.points], [3, 3, 1, 60]);
  eq([st.status['2027-01-04'], st.status['2027-01-06']], ['part', 'full']);
});

test('смена дней не меняет прошлое', () => {
  const s = mark(make(), 'sport', '2027-01-04', '2027-01-06', '2027-01-08', '2027-01-12');
  const h = s.habits[1];
  L.setDays(h, [2, 4], '2027-01-11');
  eq([L.planned(h, '2027-01-08'), L.planned(h, '2027-01-15'), L.planned(h, '2027-01-14')], [true, false, true]);
  eq(L.habitStreak(s, h, '2027-01-13').current, 4);
});

test('возвращение после паузы', () => {
  eq(L.stats(mark(make('2027-01-01'), 'study', '2027-01-01', '2027-01-03'), '2027-01-03').comeback, false);
  eq(L.stats(mark(make('2027-01-01'), 'study', '2027-01-01', '2027-01-04'), '2027-01-04').comeback, true);
});

test('уровни и значки', () => {
  eq([1, 2, 3, 4, 5].map(L.threshold), [0, 50, 125, 225, 350]);
  eq([0, 49, 50, 125].map(p => L.level(p).n), [1, 1, 2, 3]);
  eq([L.level(80).left, L.level(80).share], [45, 0.4]);
  const s = make('2027-01-01');
  for (let i = 0; i < 30; i++) mark(s, 'study', L.add('2027-01-01', i));
  const earned = L.badges(L.stats(s, '2027-01-30'), 0).filter(b => b.earned).map(b => b.id);
  eq(earned, ['first-day', 'streak-3', 'streak-7', 'streak-14', 'study-20', 'streak-30']);
});

test('расходы, лимит и остаток', () => {
  const s = make();
  const spend = (id, amount, category, day) => s.expenses.push({ id, amount, category, day, at: 1, comment: '' });
  L.setLimit(s, 100000, '2027-01');
  spend('a', 40000, 'food', '2027-01-22'); spend('b', 5000, 'cafe', '2027-01-02'); spend('c', 9000, 'home', '2026-12-31');
  const m = L.spending(s, '2027-01', '2027-01-22');
  eq([m.total, m.left, m.perDay, m.categories], [45000, 55000, 5500, [['food', 40000], ['cafe', 5000]]]);
  spend('d', 70000, 'home', '2027-01-22');
  eq(L.spending(s, '2027-01', '2027-01-22').left, -15000);
  L.setLimit(s, 150000, '2027-02');
  eq(['2026-12', '2027-01', '2027-02', '2027-03'].map(x => L.limitFor(s, x)), [null, 100000, 150000, 150000]);
  L.setLimit(s, 0, '2027-03');
  eq(L.limitFor(s, '2027-03'), null);
});

test('копия восстанавливается, чужой файл отклоняется', () => {
  const s = mark(make(), 'study', '2027-01-04');
  s.expenses.push({ id: 'x', amount: 10, category: 'food', day: '2027-01-04', at: 1, comment: 'чай' });
  eq(L.restore(JSON.parse(JSON.stringify(s))), s);
  for (const bad of [null, {}, [], { app: 'my-day' }, { app: 'my-day', habits: [{ id: '"><img>' }] }]) eq(L.restore(bad), null);
  eq(L.restore({ ...s, marks: ['study|2027-02-30', 5], expenses: [{ id: 'x' }] }).marks, []);
});

test('шаги для переименованной привычки не про книгу', () => {
  const h = make().habits[2];
  h.name = 'Английский'; h.firstStep = 'Открой словарь';
  eq(L.steps(h)[0], 'Открой словарь');
  assert.ok(!L.steps(h).join().includes('книгу'));
});
