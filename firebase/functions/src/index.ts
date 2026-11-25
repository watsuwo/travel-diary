// Cloud Functions の入口。関数はここから export したものだけがデプロイされる (deploy-backend.yml)。
// 予定している関数 (docs/service-design.md「システム構成」):
//   - 共有 URL の OGP の読み取り (外部サイトへのアクセスはここに閉じ込める)
//   - 通知の送信 (相手の保存・ハート・予定の確認)
//   - 翌朝の「思い出にする？」通知 (定期実行)
//   - ペア解除から 30 日後のデータの削除 (定期実行。日付の計算は retention.ts)
export {};
