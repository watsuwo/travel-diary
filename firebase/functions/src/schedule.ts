// 時刻で送る通知 (予定の前日・翌朝の「思い出にする？」・記念日・誕生日の予告・1年前の今日・削除の予告) の決まり。
// docs/DESIGN.md の「通知」。どの日が何に当たるかは、アプリ (app/lib/domain/anniversary.dart・special_days.dart・
// planning.dart の memoriesOnThisDay) と同じに数える。送るのは scheduledNotifications.ts。
import type { Lang, MessageVars, NotificationKind } from './notify.js';
import { routeFor } from './notify.js';

/** 朝の知らせを送る時 (その人の時間帯)。 */
export const MORNING_HOUR = 9;
/** 予定の前日の知らせを送る時。 */
export const EVENING_HOUR = 20;
/** 解除から何日目に、削除の予告を送るか (30 日で消すので 3 日前)。 */
export const DELETION_NOTICE_DAY = 27;
/** 相手の誕生日の、何日前に知らせるか。 */
export const BIRTHDAY_NOTICE_DAYS = [7, 1];

/** その人の時間帯での今日 (yyyy-MM-dd)。 */
export function localYmd(now: Date, timeZone: string): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone, year: 'numeric', month: '2-digit', day: '2-digit' }).format(now);
}

function parse(ymd: string): [number, number, number] {
  const [y, m, d] = ymd.split('-').map(Number);
  return [y, m, d];
}

function fmt(y: number, m: number, d: number): string {
  const t = new Date(Date.UTC(y, m - 1, d));
  return `${t.getUTCFullYear().toString().padStart(4, '0')}-${String(t.getUTCMonth() + 1).padStart(2, '0')}-${String(t.getUTCDate()).padStart(2, '0')}`;
}

export function addDays(ymd: string, n: number): string {
  const [y, m, d] = parse(ymd);
  return fmt(y, m, d + n);
}

function dayNumber(ymd: string): number {
  const [y, m, d] = parse(ymd);
  return Date.UTC(y, m - 1, d) / 86_400_000;
}

/** 付き合って何日目か (付き合った日が 1 日目)。前なら 0。 */
export function daysTogether(startedOn: string, today: string): number {
  const diff = dayNumber(today) - dayNumber(startedOn);
  return diff < 0 ? 0 : diff + 1;
}

/** months か月後の日。その月にその日がなければ月末 (1/31 → 2/28)。 */
export function addMonthsClamped(startedOn: string, months: number): string {
  const [y0, m0, d0] = parse(startedOn);
  const y = y0 + Math.floor((m0 - 1 + months) / 12);
  const m = ((m0 - 1 + months) % 12) + 1;
  const last = new Date(Date.UTC(y, m, 0)).getUTCDate();
  return fmt(y, m, Math.min(d0, last));
}

export interface CoupleAnniversary {
  kind: 'monthly' | 'yearly' | 'hundredDays';
  count: number;
}

/** 「付き合って◯日目」を出す日数か。100・200・300・500・1000 日と、そのあと 1000 日ごと (アプリの isDayMilestone と同じ。2026-12-20)。 */
export function isDayMilestone(days: number): boolean {
  return [100, 200, 300, 500].includes(days) || (days > 0 && days % 1000 === 0);
}

/**
 * 今日が付き合った日からの記念日なら、その記念日。重なれば周年 > 月 > 日数の節目 (アプリの nextAnniversary と同じ)。
 * 月の記念日は 1 年目 (1〜11 か月) だけ、日数は節目だけ (2026-12-20。毎月・100 日ごとでは多すぎたため)。
 */
export function anniversaryOn(startedOn: string, today: string): CoupleAnniversary | null {
  if (dayNumber(today) <= dayNumber(startedOn)) return null;
  const [sy, sm] = parse(startedOn);
  const [ty, tm] = parse(today);
  const months = (ty - sy) * 12 + (tm - sm);
  for (const i of [months - 1, months, months + 1]) {
    if (i >= 1 && addMonthsClamped(startedOn, i) === today) {
      if (i % 12 === 0) return { kind: 'yearly', count: i / 12 };
      if (i <= 11) return { kind: 'monthly', count: i };
    }
  }
  const days = daysTogether(startedOn, today);
  return isDayMilestone(days) ? { kind: 'hundredDays', count: days } : null;
}

/** 記念日の表示名。アプリの anniversaryMonthly・anniversaryYearly・anniversaryHundredDays と同じ言い方。 */
export function anniversaryLabel(a: CoupleAnniversary, lang: Lang): string {
  if (lang === 'ja') {
    return a.kind === 'monthly' ? `${a.count}か月記念日` : a.kind === 'yearly' ? `${a.count}周年` : `付き合って${a.count}日目`;
  }
  if (a.kind === 'monthly') return a.count === 1 ? '1-month anniversary' : `${a.count}-month anniversary`;
  if (a.kind === 'yearly') return a.count === 1 ? '1-year anniversary' : `${a.count}-year anniversary`;
  return `Day ${a.count} together`;
}

/** 記念日 (pairs/{pairId}/specialDays)。誕生日は登録した本人のもの (アプリはホームで本人に登録をすすめる)。 */
export interface SpecialDayDoc {
  kind: 'birthday' | 'other';
  title: string;
  date: string;
  createdBy: string;
  yearly: boolean;
}

function inYear(date: string, year: number): string {
  const [, m, d] = parse(date);
  const last = new Date(Date.UTC(year, m, 0)).getUTCDate();
  return fmt(year, m, Math.min(d, last));
}

/** その記念日が、その日に当たるか (アプリの fallsOn と同じ。2/29 はうるう年でない年は 2/28)。 */
export function specialDayFallsOn(day: SpecialDayDoc, ymd: string): boolean {
  if (!day.yearly) return ymd === day.date;
  const [y] = parse(ymd);
  return y >= parse(day.date)[0] && inYear(day.date, y) === ymd;
}

/** 記念日の表示名 (アプリの specialDayLabel と同じ言い方)。 */
export function specialDayLabel(day: SpecialDayDoc, ymd: string, lang: Lang): string {
  const years = day.yearly ? parse(ymd)[0] - parse(day.date)[0] : 0;
  if (day.kind === 'birthday') {
    if (lang === 'ja') return years > 0 ? `${day.title}の${years}歳の誕生日` : `${day.title}の誕生日`;
    return years > 0 ? `${day.title}'s birthday (turns ${years})` : `${day.title}'s birthday`;
  }
  if (years <= 0) return day.title;
  if (lang === 'ja') return `${day.title}(${years}周年)`;
  return `${day.title} (${years === 1 ? '1 year' : `${years} years`})`;
}

/** 1 年以上前の同じ月日 (2/29 はうるう年でない年は 2/28) の思い出の、いちばん新しいもの。 */
export function onThisDay<T extends { date: string }>(memories: T[], today: string): T | null {
  const [ty, tm, td] = parse(today);
  const leap = new Date(Date.UTC(ty, 1, 29)).getUTCMonth() === 1;
  const hits = memories.filter((m) => {
    const [y, mo, d] = parse(m.date);
    if (y >= ty) return false;
    if (mo === 2 && d === 29) return tm === 2 && td === (leap ? 29 : 28);
    return mo === tm && d === td;
  });
  hits.sort((a, b) => (a.date < b.date ? 1 : -1));
  return hits[0] ?? null;
}

/** 時刻で送る通知を決めるのに要る、ペアの中身。 */
export interface PairSnapshot {
  members: string[];
  names: Record<string, string>;
  /** yyyy-MM-dd。入れていなければ null (付き合った日からの記念日は送らない)。 */
  startedOn: string | null;
  unpairedAt: Date | null;
  /** endDate は何日も続く予定の最後の日 (1 日の予定は date と同じ)。 */
  /** skipped は「行かなかった」を押した予定 (思い出にする？を聞かない)。 */
  /** owner は個人の予定の持ち主 (明日の予定・思い出にする？を送らない)。 */
  plans: { id: string; title: string; date: string; endDate?: string; startTime?: string | null; skipped?: boolean; owner?: string | null }[];
  memories: { id: string; title: string; date: string; planId?: string | null }[];
  specialDays: SpecialDayDoc[];
}

export interface ScheduledItem {
  kind: NotificationKind;
  vars: MessageVars;
  route: string;
}

/**
 * [uid] に、いま ([hour] 時・[today]) 送る時刻の通知。朝は 1 つだけにする
 * (記念日 → 誕生日の予告 → 思い出にする？ → 1年前の今日 の順)。
 */
export function scheduledFor(
  uid: string,
  pair: PairSnapshot,
  opts: { hour: number; today: string; lang: Lang; timeZone: string },
): ScheduledItem[] {
  const { hour, today, lang, timeZone } = opts;
  const partner = pair.members.find((m) => m !== uid) ?? null;
  const partnerName = (partner && pair.names[partner]?.trim()) || (lang === 'ja' ? '相手' : 'Your partner');

  if (pair.unpairedAt) {
    if (hour !== MORNING_HOUR) return [];
    const unpairedDay = localYmd(pair.unpairedAt, timeZone);
    return today === addDays(unpairedDay, DELETION_NOTICE_DAY)
      ? [{ kind: 'deletionSoon', vars: { partner: partnerName }, route: routeFor('deletionSoon', {}) }]
      : [];
  }
  if (partner === null) return [];

  if (hour === EVENING_HOUR) {
    const tomorrow = addDays(today, 1);
    // 明日の予定のうち、いちばん早いもの (時刻のない予定は最後。同じなら名前の順)
    const plan = pair.plans
      .filter((p) => p.date === tomorrow && !p.owner)
      .sort((a, b) => (a.startTime ?? '99:99').localeCompare(b.startTime ?? '99:99') || (a.title < b.title ? -1 : 1))[0];
    return plan
      ? [{ kind: 'planTomorrow', vars: { partner: partnerName, plan: plan.title, date: plan.date, ...(plan.startTime ? { time: plan.startTime } : {}) }, route: routeFor('planTomorrow', { date: plan.date, planId: plan.id }) }]
      : [];
  }
  if (hour !== MORNING_HOUR) return [];

  // 記念日: 付き合った日からのもの、ふたりの記念日、相手の誕生日 (自分の誕生日は自分に送らない)
  const startedOn = pair.startedOn;
  const couple = startedOn ? anniversaryOn(startedOn, today) : null;
  const special = pair.specialDays.find(
    (d) => specialDayFallsOn(d, today) && !(d.kind === 'birthday' && d.createdBy === uid),
  );
  if (couple || special) {
    const label = couple ? anniversaryLabel(couple, lang) : specialDayLabel(special!, today, lang);
    return [
      { kind: 'specialDay', vars: { partner: partnerName, label, days: couple?.kind === 'hundredDays' || !startedOn ? undefined : daysTogether(startedOn, today) }, route: routeFor('specialDay', {}) },
    ];
  }

  // 相手の誕生日の予告 (7 日前・前日)
  for (const n of BIRTHDAY_NOTICE_DAYS) {
    const day = addDays(today, n);
    const birthday = pair.specialDays.find((d) => d.kind === 'birthday' && d.createdBy === partner && specialDayFallsOn(d, day));
    if (birthday) {
      return [{ kind: 'specialDaySoon', vars: { partner: birthday.title, days: n, date: day }, route: routeFor('specialDaySoon', {}) }];
    }
  }

  // 昨日終わった予定で、まだ思い出にしていないもの (何日も続く予定は、最後の日の翌日)
  const yesterday = addDays(today, -1);
  const remembered = new Set(pair.memories.map((m) => m.planId).filter((p): p is string => typeof p === 'string'));
  const plan = pair.plans.find((p) => (p.endDate || p.date) === yesterday && !remembered.has(p.id) && !p.skipped && !p.owner);
  if (plan) {
    return [{ kind: 'makeMemory', vars: { partner: partnerName, plan: plan.title }, route: routeFor('makeMemory', { planId: plan.id }) }];
  }

  const memory = onThisDay(pair.memories, today);
  if (memory) {
    const years = Number(today.slice(0, 4)) - Number(memory.date.slice(0, 4));
    return [{ kind: 'onThisDay', vars: { partner: partnerName, memory: memory.title, years }, route: routeFor('onThisDay', { memoryId: memory.id }) }];
  }
  return [];
}

/** 個人の予定か (owner に持ち主の uid がある。2026-12-17)。個人の予定は、おでかけの通知に数えない。 */
export function isPersonalPlan(plan: { owner?: unknown }): boolean {
  return typeof plan.owner === 'string' && plan.owner !== '';
}
