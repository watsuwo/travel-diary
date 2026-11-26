// 通知の決まり (docs/DESIGN.md の「通知」)。だれに・何を・どんな文で送るかをここで決める。
// Firestore と Cloud Messaging を呼ぶのは notifications.ts。ここは純粋な関数だけにしてテストする。
// 文面の言葉は docs/glossary.md に合わせる (相手を「さん」なしで呼ぶ、「マッチ」と書かない)。

/** 通知の種類。DESIGN.md の一覧の ID と同じ。 */
export type NotificationKind =
  | 'partnerJoined'
  | 'placeSaved'
  | 'matched'
  | 'planAdded'
  | 'memoryAdded'
  | 'proposalReceived'
  | 'proposalDeclined'
  | 'partnerAnswered'
  | 'revealed'
  | 'unpaired'
  | 'planTomorrow'
  | 'makeMemory'
  | 'specialDaySoon'
  | 'specialDay'
  | 'onThisDay'
  | 'deletionSoon';

/** 設定の「通知」の種類。always はオフにできない。 */
export type NotificationCategory =
  | 'partner'
  | 'planReminder'
  | 'makeMemory'
  | 'specialDays'
  | 'questions'
  | 'onThisDay'
  | 'always';

export const CATEGORY: Record<NotificationKind, NotificationCategory> = {
  partnerJoined: 'always',
  placeSaved: 'partner',
  matched: 'partner',
  planAdded: 'partner',
  memoryAdded: 'partner',
  proposalReceived: 'partner',
  proposalDeclined: 'partner',
  partnerAnswered: 'questions',
  revealed: 'questions',
  unpaired: 'always',
  planTomorrow: 'planReminder',
  makeMemory: 'makeMemory',
  specialDaySoon: 'specialDays',
  specialDay: 'specialDays',
  onThisDay: 'onThisDay',
  deletionSoon: 'always',
};

/** 夜に鳴らさず、朝にまとめて送る種類 (相手の動き)。時刻で送るものと、解除の知らせは含めない。 */
export const DEFERRABLE: ReadonlySet<NotificationKind> = new Set([
  'placeSaved',
  'matched',
  'planAdded',
  'memoryAdded',
  'proposalReceived',
  'proposalDeclined',
  'partnerAnswered',
  'revealed',
  'partnerJoined',
]);

export type Lang = 'ja' | 'en';

/** 通知を受け取る人の設定 (users/{uid} の notifications。アプリが書く)。 */
export interface RecipientSettings {
  lang: Lang;
  /** IANA の時間帯 (Asia/Tokyo など)。 */
  timeZone: string;
  /** 中身 (場所・予定・思い出の名前) を出さない。アプリロックがオンか「通知に中身を出す」をオフにした人。 */
  hideContent: boolean;
  /** 種類ごとのオン・オフ。書いていない種類はオン。 */
  categories: Partial<Record<NotificationCategory, boolean>>;
}

/** users/{uid} の notifications を読む。形が違う値は既定 (日本語・東京・中身を出す・すべてオン) にする。 */
export function parseSettings(raw: unknown): RecipientSettings {
  const r = (raw ?? {}) as Record<string, unknown>;
  const categories: Partial<Record<NotificationCategory, boolean>> = {};
  if (r.categories !== null && typeof r.categories === 'object') {
    for (const [k, v] of Object.entries(r.categories as Record<string, unknown>)) {
      if (typeof v === 'boolean' && k in CATEGORY_KEYS) categories[k as NotificationCategory] = v;
    }
  }
  return {
    lang: r.lang === 'en' ? 'en' : 'ja',
    timeZone: typeof r.timeZone === 'string' && isTimeZone(r.timeZone) ? r.timeZone : 'Asia/Tokyo',
    hideContent: r.hideContent === true,
    categories,
  };
}

const CATEGORY_KEYS: Record<NotificationCategory, true> = {
  partner: true,
  planReminder: true,
  makeMemory: true,
  specialDays: true,
  questions: true,
  onThisDay: true,
  always: true,
};

function isTimeZone(tz: string): boolean {
  try {
    new Intl.DateTimeFormat('en', { timeZone: tz });
    return true;
  } catch {
    return false;
  }
}

/** その種類を、その人に送るか (設定でオフにしていないか)。 */
export function wants(kind: NotificationKind, s: RecipientSettings): boolean {
  const c = CATEGORY[kind];
  return c === 'always' || s.categories[c] !== false;
}

/** その人の時間帯での、いまの時 (0〜23)。 */
export function localHour(now: Date, timeZone: string): number {
  const h = new Intl.DateTimeFormat('en-US', { timeZone, hour: 'numeric', hourCycle: 'h23' }).format(now);
  return Number(h) % 24;
}

/** 鳴らさない時間 (22 時から 8 時のあいだ)。 */
export const QUIET_FROM = 22;
export const QUIET_UNTIL = 8;

export function isQuiet(now: Date, timeZone: string): boolean {
  const h = localHour(now, timeZone);
  return h >= QUIET_FROM || h < QUIET_UNTIL;
}

/** 文に差し込む値。種類ごとに要るものだけを入れる。 */
export interface MessageVars {
  /** 相手の呼び名。 */
  partner: string;
  place?: string;
  /** 保存をまとめた件数 (placeSaved)。 */
  count?: number;
  plan?: string;
  memory?: string;
  /** yyyy-MM-dd。 */
  date?: string;
  /** 記念日の表示名 (「付き合って1年」「けんたの誕生日」など。アプリが計算したもの)。 */
  label?: string;
  /** 誕生日までの日数 (specialDaySoon)。 */
  days?: number;
}

export interface Message {
  title: string;
  body: string;
}

/** yyyy-MM-dd を、その言語の「5月4日(土)」「Sat, May 4」にする。 */
export function formatDay(ymd: string, lang: Lang): string {
  const [y, m, d] = ymd.split('-').map(Number);
  const date = new Date(Date.UTC(y, m - 1, d));
  if (lang === 'en') {
    return new Intl.DateTimeFormat('en-US', { timeZone: 'UTC', weekday: 'short', month: 'short', day: 'numeric' }).format(date);
  }
  const w = new Intl.DateTimeFormat('ja-JP', { timeZone: 'UTC', weekday: 'short' }).format(date);
  return `${m}月${d}日(${w})`;
}

/**
 * 通知の題と本文。hideContent なら、場所・予定・思い出の名前を出さない文にする。
 * 答え合わせの答えの文は、どの種類にも入れない (vars にも持たない)。
 */
export function buildMessage(kind: NotificationKind, v: MessageVars, opts: { lang: Lang; hideContent: boolean }): Message {
  const { lang, hideContent: hide } = opts;
  const p = v.partner;
  const day = v.date ? formatDay(v.date, lang) : '';
  const ja = lang === 'ja';
  switch (kind) {
    case 'partnerJoined':
      return ja
        ? { title: `${p}が参加しました`, body: '行きたい場所を、ふたりで貯めていけます。' }
        : { title: `${p} joined`, body: 'You can now collect places to go together.' };
    case 'placeSaved': {
      const n = v.count ?? 1;
      if (ja) {
        const title = n > 1 ? `${p}が行きたい場所を${n}件保存しました` : `${p}が行きたい場所を保存しました`;
        if (hide) return { title: `${p}が行きたい場所を保存しました`, body: '' };
        return { title, body: n > 1 ? `${v.place}ほか` : `${v.place}` };
      }
      const title = n > 1 ? `${p} saved ${n} places` : `${p} saved a place`;
      if (hide) return { title: `${p} saved a place`, body: '' };
      return { title, body: n > 1 ? `${v.place} and more` : `${v.place}` };
    }
    case 'matched':
      return ja
        ? { title: 'ふたりとも行きたい場所ができました', body: hide ? '' : `${v.place}。行く日を決めますか？` }
        : { title: 'You both want to go', body: hide ? '' : `${v.place}. Pick a day?` };
    case 'planAdded':
      return ja
        ? { title: `${p}が予定を入れました`, body: hide ? '' : `${day} ${v.plan}` }
        : { title: `${p} added a plan`, body: hide ? '' : `${day} ${v.plan}` };
    case 'memoryAdded':
      return ja
        ? { title: `${p}が思い出を残しました`, body: hide ? '' : `${v.memory}` }
        : { title: `${p} saved a memory`, body: hide ? '' : `${v.memory}` };
    case 'proposalReceived': {
      // 候補が 2 日以上なら、最初の日に「ほか」を付ける
      const more = (v.count ?? 1) > 1;
      return ja
        ? { title: `${p}から行く日の相談が届きました`, body: hide ? '' : `${v.place}・${day}${more ? 'ほか' : ''}` }
        : { title: `${p} wants to pick a day with you`, body: hide ? '' : `${v.place} · ${day}${more ? ' and more' : ''}` };
    }
    case 'proposalDeclined':
      return ja
        ? { title: `${p}は、どの日も都合が合いませんでした`, body: hide ? '' : `${v.place}` }
        : { title: `None of the days work for ${p}`, body: hide ? '' : `${v.place}` };
    case 'partnerAnswered':
      return ja
        ? { title: `${p}が今日の質問に答えました`, body: `答えると、${p}の答えが見られます。` }
        : { title: `${p} answered today's question`, body: `Answer it to see ${p}'s answer.` };
    case 'revealed':
      return ja
        ? { title: '答え合わせができます', body: `${p}も今日の質問に答えました。` }
        : { title: 'Time to compare answers', body: `${p} answered today's question too.` };
    case 'unpaired':
      return ja
        ? { title: 'ペアが解除されました', body: '30日間は、自分の投稿を書き出せます。' }
        : { title: 'Your pair was dissolved', body: 'You can export your own posts for 30 days.' };
    case 'planTomorrow':
      return ja
        ? hide
          ? { title: '明日は予定があります', body: day }
          : { title: `明日は「${v.plan}」の日です`, body: day }
        : hide
          ? { title: 'You have a plan tomorrow', body: day }
          : { title: `Tomorrow: ${v.plan}`, body: day };
    case 'makeMemory':
      return ja
        ? { title: hide ? '昨日の予定の思い出を残しませんか？' : `「${v.plan}」の思い出を残しませんか？`, body: '昨日の写真から選べます。' }
        : { title: hide ? "Save a memory of yesterday's plan?" : `Save a memory of "${v.plan}"?`, body: "Pick from yesterday's photos." };
    case 'specialDaySoon':
      return ja
        ? { title: hide ? 'もうすぐ記念日です' : `${p}の誕生日まで、あと${v.days}日です`, body: hide ? '' : day }
        : { title: hide ? 'A special day is coming up' : `${p}'s birthday is in ${v.days} days`, body: hide ? '' : day };
    case 'specialDay':
      // 本文は付き合って何日目か (100 日ごとの記念日は題に入っているので、渡さない)
      return ja
        ? { title: hide ? '今日は記念日です' : `今日は${v.label}です`, body: hide || !v.days ? '' : `付き合って${v.days}日目` }
        : { title: hide ? 'Today is a special day' : `Today: ${v.label}`, body: hide || !v.days ? '' : `Day ${v.days} together` };
    case 'onThisDay':
      return ja
        ? { title: hide ? '1年前の今日の思い出があります' : `1年前の今日は「${v.memory}」の日でした`, body: '思い出を見返してみませんか？' }
        : { title: hide ? 'You have a memory from a year ago' : `A year ago today: ${v.memory}`, body: 'Take a look back?' };
    case 'deletionSoon':
      return ja
        ? { title: '3日後にデータが消えます', body: '自分の投稿を書き出すなら、今のうちです。' }
        : { title: 'Your data will be deleted in 3 days', body: 'Export your own posts now if you want to keep them.' };
  }
}

/**
 * 押したときに開く画面 (アプリの lib/data/notification_routes.dart が読む)。
 * home / places / place:{id} / calendar:{yyyy-MM-dd} / memory:{id} / makeMemory:{planId} / answer / export。
 */
export function routeFor(kind: NotificationKind, ids: { placeId?: string; date?: string; memoryId?: string; planId?: string; count?: number }): string {
  switch (kind) {
    case 'placeSaved':
      return (ids.count ?? 1) > 1 || !ids.placeId ? 'places' : `place:${ids.placeId}`;
    case 'matched':
      return ids.placeId ? `place:${ids.placeId}` : 'places';
    case 'planAdded':
    case 'planTomorrow':
      return ids.date ? `calendar:${ids.date}` : 'home';
    case 'memoryAdded':
    case 'onThisDay':
      return ids.memoryId ? `memory:${ids.memoryId}` : 'home';
    case 'makeMemory':
      return ids.planId ? `makeMemory:${ids.planId}` : 'home';
    case 'partnerAnswered':
      return 'answer';
    case 'deletionSoon':
      return 'export';
    default:
      return 'home';
  }
}

/** 相手の保存を、この時間 (ミリ秒) のあいだは 1 つの通知にまとめる。 */
export const COALESCE_MS = 30 * 60 * 1000;

/** まとめている保存の状態 (users/{uid}/notifyState/placeSaved)。 */
export interface CoalesceState {
  since: number;
  count: number;
  firstPlace: string;
}

/** 新しい保存を足したあとの状態。前の状態が古ければ (30 分より前)、数え直す。 */
export function coalesce(prev: CoalesceState | undefined, place: string, now: number): CoalesceState {
  if (prev && now - prev.since < COALESCE_MS) {
    return { since: prev.since, count: prev.count + 1, firstPlace: prev.firstPlace };
  }
  return { since: now, count: 1, firstPlace: place };
}

/** ペアの相手の uid。いなければ null。 */
export function partnerOf(members: unknown, uid: string): string | null {
  if (!Array.isArray(members)) return null;
  const other = members.find((m) => typeof m === 'string' && m !== uid);
  return typeof other === 'string' ? other : null;
}

/** 名前が分からない相手の呼び方 (アプリの placePartnerFallback と同じ)。 */
export function partnerName(names: unknown, uid: string, lang: Lang): string {
  const n = (names as Record<string, unknown> | undefined)?.[uid];
  if (typeof n === 'string' && n.trim() !== '') return n.trim();
  return lang === 'ja' ? '相手' : 'Your partner';
}

/**
 * 夜のあいだにためた通知を、朝に送るときにまとめる。同じ種類は 1 つにし (保存は件数を足す)、新しい順に並べる。
 */
export interface QueuedNotification {
  kind: NotificationKind;
  vars: MessageVars;
  route: string;
  at: number;
}

export function mergeQueued(items: QueuedNotification[]): QueuedNotification[] {
  const byKind = new Map<NotificationKind, QueuedNotification>();
  for (const it of [...items].sort((a, b) => a.at - b.at)) {
    const prev = byKind.get(it.kind);
    if (prev && it.kind === 'placeSaved') {
      const count = (prev.vars.count ?? 1) + (it.vars.count ?? 1);
      byKind.set(it.kind, { ...it, vars: { ...prev.vars, count }, route: 'places' });
    } else {
      byKind.set(it.kind, it);
    }
  }
  return [...byKind.values()].sort((a, b) => b.at - a.at);
}

// ---- 書き込みの変化から、だれに何を送るかを決める ----

/** 送る先と種類。 */
export interface Target {
  to: string;
  kind: NotificationKind;
}

/** ハートの変化 (places の更新)。この更新で、ふたりとも行きたい場所になったら、ハートした人の相手に送る。 */
export function matchedTarget(heartsBefore: unknown, heartsAfter: unknown, members: unknown): Target | null {
  const m = Array.isArray(members) ? members.filter((x): x is string => typeof x === 'string') : [];
  if (m.length < 2) return null;
  const before = new Set(Array.isArray(heartsBefore) ? heartsBefore : []);
  const after = new Set(Array.isArray(heartsAfter) ? heartsAfter : []);
  const both = (s: Set<unknown>) => m.every((u) => s.has(u));
  if (both(before) || !both(after)) return null;
  const added = m.filter((u) => after.has(u) && !before.has(u));
  // ふたりが同時に付けた (ふつうは起きない) ときは、どちらにも送らない (相手の操作を知らせる通知なので)
  if (added.length !== 1) return null;
  const to = partnerOf(m, added[0]);
  return to === null ? null : { to, kind: 'matched' };
}

/** ペアの文書の変化。相手が加わった (作った人に送る)・解除された (解除されたほうに送る)。 */
export function pairTargets(before: Record<string, unknown> | undefined, after: Record<string, unknown> | undefined): Target[] {
  if (!before || !after) return [];
  const out: Target[] = [];
  const mb = Array.isArray(before.members) ? before.members : [];
  const ma = Array.isArray(after.members) ? after.members.filter((x): x is string => typeof x === 'string') : [];
  if (mb.length < 2 && ma.length >= 2) {
    const joined = ma.filter((u) => !mb.includes(u));
    for (const u of ma) if (!joined.includes(u)) out.push({ to: u, kind: 'partnerJoined' });
  }
  const wasUnpaired = before.unpairedAt !== undefined && before.unpairedAt !== null;
  const isUnpaired = after.unpairedAt !== undefined && after.unpairedAt !== null;
  if (!wasUnpaired && isUnpaired && typeof after.unpairedBy === 'string') {
    const to = partnerOf(ma, after.unpairedBy);
    if (to !== null) out.push({ to, kind: 'unpaired' });
  }
  return out;
}

/**
 * 「だれがいつ答えたか」(questions/{id} の answeredOn) の変化。
 * 新しく答えた人の相手に、相手がまだなら partnerAnswered、もう答えていたら revealed を送る。
 */
export function questionTargets(answeredBefore: unknown, answeredAfter: unknown, members: unknown): Target[] {
  const b = (answeredBefore ?? {}) as Record<string, unknown>;
  const a = (answeredAfter ?? {}) as Record<string, unknown>;
  const out: Target[] = [];
  for (const uid of Object.keys(a)) {
    if (uid in b) continue;
    const to = partnerOf(members, uid);
    if (to === null) continue;
    out.push({ to, kind: to in a ? 'revealed' : 'partnerAnswered' });
  }
  return out;
}

/** 作った人 (addedBy・createdBy) の相手。作った人がペアにいなければ送らない。 */
export function creationTarget(actor: unknown, members: unknown, kind: NotificationKind): Target | null {
  if (typeof actor !== 'string' || !Array.isArray(members) || !members.includes(actor)) return null;
  const to = partnerOf(members, actor);
  return to === null ? null : { to, kind };
}

/** 解除したペアには、解除の知らせ (と時刻で送る削除の予告) のほかは送らない。 */
export function pairAllows(pair: Record<string, unknown> | undefined, kind: NotificationKind): boolean {
  if (!pair) return false;
  const unpaired = pair.unpairedAt !== undefined && pair.unpairedAt !== null;
  return !unpaired || kind === 'unpaired' || kind === 'deletionSoon';
}

/** 「この日どう？」の更新 (proposals の更新)。この更新で断られたら、提案した人に送る。 */
export function proposalDeclinedTarget(
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown> | undefined,
  members: unknown,
): Target | null {
  if (!before || !after) return null;
  const was = before.declinedAt !== undefined && before.declinedAt !== null;
  const now = after.declinedAt !== undefined && after.declinedAt !== null;
  if (was || !now || typeof after.createdBy !== 'string') return null;
  if (!Array.isArray(members) || !members.includes(after.createdBy)) return null;
  return { to: after.createdBy, kind: 'proposalDeclined' };
}
