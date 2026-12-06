# お出かけ

ふたりの「行きたい場所」を「予定」に変え、終わったおでかけが「思い出」として残る、カップル向けのアプリ。Flutter で iOS / Android に、バックエンドは Firebase。

- 設計の文書の一覧(全体の構成・データの設計・関数の一覧など): [docs/README.md](docs/README.md)
- プロダクト(コンセプト・機能・収益・プライバシー・システム構成): [docs/PRODUCT.md](docs/PRODUCT.md)
- デザイン(色・フォント・画面の構成と流れ): [docs/DESIGN.md](docs/DESIGN.md)
- ブランチとリリースの運用 (CI/CD・Claude による自動化): [docs/release-flow.md](docs/release-flow.md)
- 使うソフトウェアの版 (Node・Java・Flutter・Ruby など): [docs/versions.md](docs/versions.md)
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

Cloud Functions 用に Node.js 24、収集・管理画面用に Node.js 26、エミュレーター用に Java 25 が要る (版の一覧と決め方は [docs/versions.md](docs/versions.md))。

```sh
cd firebase/functions && npm ci && npm test   # Cloud Functions のテスト
cd firebase && npm ci && npm test             # セキュリティルールのテスト (エミュレーターを起動して動かす)
cd firebase && DEVICE=<デバイス ID> npm run test:app  # アプリの結合テスト (端末からエミュレーターにつなぐ)
```

テストの分け方 (ユニット・結合・E2E) は [docs/testing.md](docs/testing.md)。

デプロイは `main` に入ったときに CI (`deploy-backend.yml`) が行う。手元からはデプロイしない。
