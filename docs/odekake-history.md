# odekake を取り込んだ経緯

週末の案(UC7)は、別のリポジトリ **odekake**(`watsuwo/odekake`、非公開)のアプリを、このアプリに畳み込んだもの。odekake は 2026-11-30 にアーカイブした(読めるが、変えられない)。ここには、何を持ち込み、何を持ち込まなかったか、なぜかを残す。いまの作りは [PRODUCT.md](PRODUCT.md) の「週末の案」・[architecture.md](architecture.md)・[event-collection.md](event-collection.md)・[consoles.md](consoles.md) が正。

## odekake は何だったか

週末の行き先を、毎週木曜の夜に半日プラン 1 案だけで届けるアプリ。ひとりで使い、「確定する」か「別の案を見る」を選ぶだけ。Flutter のアプリ・Supabase(Postgres と PostGIS・Edge Functions)・イベントの収集(`crawler/`)・Next.js のサイトと管理画面・掲載者の画面を、1 つのリポジトリに持っていた。v1.3.0 まで作ったが、公開しておらず、ユーザーはいない。

課題の整理は odekake の設計書から引き継いだ。

> 行きたい場所を保存しても、結局忘れて行けていない。本質は「保存できないこと」ではなく、**行き先を決める瞬間に、決める材料も気力もないこと**。アプリは「探す道具」ではなく「決めてくれる存在」を目指す。

これは、このアプリの「行きたい → 予定にする で止まる」という課題の裏側でもある。ふたりの空き日・行きたい場所・思い出があるぶん、案の材料が odekake 単独より多い。

## 取り込みの流れ

```mermaid
flowchart LR
  s0["段階 0<br/>下書きと確かめ<br/>#55"] --> s1["段階 1<br/>バックエンド #59<br/>アプリの画面 #60"]
  s1 --> s2["段階 2<br/>イベントの収集<br/>天気・駅 #61"]
  s2 --> s3["段階 3<br/>運営の管理画面 #65<br/>プライバシーポリシー #64"]
  s3 --> s4["段階 4<br/>odekake をアーカイブ<br/>この文書"]
```

| 日付 | 決めたこと |
| --- | --- |
| 2026-11-29 | 統合する。バックエンドは Firebase に一本化する(未公開でデータ移行がなく、いま決めるのが最も安い。バックエンドを 2 つ運用しない) |
| 2026-11-29 | 使う人はペアだけ(ひとりの使い方は残さない)。範囲はアプリ・収集・サイト・管理画面・掲載者の画面のすべて |
| 2026-11-29 | 確かめた結果、Firebase のままでよい(PostGIS と SQL は、地域の店・イベントを読んで関数の中で距離を測る形で置き換えられた。1,000 件で 1 案 約 100ms) |
| 2026-11-29 | 共有されたプランの閲覧ページは持ち込まない(相手は同じ案をアプリで見る。ペアの外に予定を見せるのは方針と合わない) |
| 2026-11-29 | 案から作った予定は、3 つの場所を時刻つきで持つ。主役の場所は行きたい場所に自動で足さない |
| 2026-11-30 | 掲載者の画面は、PRODUCT.md の「掲載(後で)」のとおり、ユーザーが集まってから作る |

## 持ち込んだもの

| odekake | このアプリ | 変えたところ |
| --- | --- | --- |
| `supabase/functions/` の案の組み立て(`compose.ts`)と文章(`copy.ts`) | `firebase/functions/src/suggestion/` | ペア向けに直した(ふたりとも空いている日・ふたりの好きな過ごし方・行きたい場所)。SQL の `plan_context`・`create_plan` は Firestore の読み取りと関数に置き換えた |
| `lib/` の今週のプラン・ジャンル・駅の画面 | `app/lib/ui/weekend_*.dart`・`plan_timeline.dart` | provider と go_router から、Riverpod と自前の画面の切り替えに。見た目と言葉は DESIGN.md と glossary.md に合わせた(「確定する」→「この案で行く」) |
| `crawler/` | `crawler/` | 書き込み先を Supabase から Firestore に。リダイレクト・内側のアドレスへの守りを足した。ジャンルの `gourmet` は `food` に |
| `docs/features/event-collection.md`・`event-sources.md` | [event-collection.md](event-collection.md) | Firestore のコレクションに合わせて書き直した |
| 天気(Open-Meteo) | 気象庁の天気予報(`crawler/src/weather.ts`) | Open-Meteo は商用で使えないので替えた |
| `admin/`(Next.js と SQL の関数) | `admin/`(Vite と React)と関数 `adminConsole` | Supabase Auth のメールのコードから、Google のログインとカスタムクレーム `admin` に。「画面は表を直接読み書きしない」は引き継いだ |
| 巡回先の候補(東京の 63 件) | `crawler/sources/tokyo.json` | そのまま。有効にするのは規約を確かめてから |

## 持ち込まなかったもの

| odekake | 理由 |
| --- | --- |
| 匿名のログイン | このアプリは Apple・Google でログインする |
| `site/` の共有されたプランの閲覧ページ(`/p/<slug>`)と、閲覧・いいね・送客の記録 | 上の 2026-11-29 の決定 |
| `site/` の LP・法務ページ(Next.js) | `firebase/hosting/` の静的なページ(プライバシーポリシー・サポート)にまとめた |
| 管理画面の「報告」「外れたプラン」 | アプリに、案の誤りの報告と評価の機能がない |
| 管理画面の「重複候補」 | 候補の作り方を決めてから足す([event-collection.md](event-collection.md) の「未確認のこと」) |
| `partner/`(掲載者の画面) | ユーザーが集まってから。作るときは管理画面と同じ仕組み(関数 1 つと役割のクレーム)にする |
| Sentry | このアプリでは使っていない |
| 「保存消化型」の案(いつか行きたいだけで組む) | 行きたい場所は、案の材料の 1 つとして使う |

## odekake の文書を読むとき

アーカイブしたリポジトリで読める。とくに経緯が残っているもの:

- `docs/product/product-design.md`: 課題の整理・ターゲット・案の設計・成長と収益の考え
- `docs/features/plan-generation.md`: 案の点数のつけ方と組み立て方
- `docs/features/delivery.md`: 木曜の配信と通知
- `docs/architecture/database.md`: Supabase の表の設計(このアプリの [data-model.md](data-model.md) と見比べるとき)

## 片づけ

- [x] `watsuwo/odekake` をアーカイブした(2026-11-30)。開いていた PR #22(v1.3.0 のリリース)はマージせずに残した
- [ ] Supabase のプロジェクトを止める(運営が Supabase のダッシュボードで。odekake は未公開なので、止めても困る人はいない)
- バンドル ID `com.watsuwo.odekake` は、このアプリが引き継いで使っている(#54)
