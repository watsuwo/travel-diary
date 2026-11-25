# おでかけ手帳

ふたりの「行きたい場所」を「予定」に変え、終わったおでかけが「思い出」として残る、カップル向けのアプリ。Flutter で iOS / Android に、バックエンドは Firebase。

- サービス設計書: [docs/service-design.md](docs/service-design.md)(Claude Docs の設計書を写したもの。図は元の設計書にある)
- ブランチとリリースの運用 (CI/CD・Claude による自動化): [docs/release-flow.md](docs/release-flow.md)
- アプリ本体: [app/](app/)
- Firebase (セキュリティルール・Cloud Functions): [firebase/](firebase/)

## アプリ

使う Flutter の版は `app/pubspec.yaml` の `environment.flutter` に書いてある (CI も同じ値を読む)。版が違うと `flutter pub get` が止まるので、その版の Flutter を入れる (`flutter --version` で確かめる)。

```sh
cd app
flutter pub get
flutter run
flutter test
```

## Firebase

Node.js 22 と、エミュレーター用に Java 21 が要る。

```sh
cd firebase/functions && npm ci && npm test   # Cloud Functions のテスト
cd firebase && npm ci && npm test             # セキュリティルールのテスト (エミュレーターを起動して動かす)
```

デプロイは `main` に入ったときに CI (`deploy-backend.yml`) が行う。手元からはデプロイしない。
