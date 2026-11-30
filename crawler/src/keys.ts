import { createHash } from 'node:crypto';

export function sha256(text: string): string {
  return createHash('sha256').update(text).digest('hex');
}

// 表記の揺れ（全角半角、空白、括弧）を寄せたタイトル。
export function normalizeTitle(title: string): string {
  return title
    .normalize('NFKC')
    .toLowerCase()
    .replace(/[\s「」『』【】〈〉《》()［］[\]"'“”‘’]/g, '');
}

// ページの中でイベントを見分けるキー。
// 詳細ページに1件だけなら 'main'、一覧ページに複数載っているなら正規化したタイトル。
export function pageItemKey(title: string, isDetailPage: boolean, eventsOnPage: number): string {
  return isDetailPage && eventsOnPage === 1 ? 'main' : normalizeTitle(title);
}

// タイトル・会場・会期が完全に一致するものをまとめるためのキー（events.dedupe_key）。
export function dedupeKey(title: string, venueName: string, startsOn: string, endsOn: string): string {
  return sha256([normalizeTitle(title), normalizeTitle(venueName), startsOn, endsOn].join('|'));
}
