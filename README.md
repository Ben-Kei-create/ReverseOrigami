# Oriversi / オリバーシ

**FOLD. REVERSE. VANISH.**

iPhone向けの折り紙戦略パズル。SwiftUI と SceneKit を使用し、オフラインで動作します。

## Xcode で起動

1. Mac で `git clone https://github.com/Ben-Kei-create/ReverseOrigami.git` を実行します。
2. `cd ReverseOrigami && open Oriversi.xcodeproj` で Xcode 16 以降を開きます。ルートの Package.swift はロジックのテスト用です。
3. Oriversi スキームと iOS 17 以降の iPhone シミュレータを選び、⌘R で実行します。
4. 実機では Xcode の Settings → Accounts で Apple Account を追加し、ターゲットの Signing & Capabilities で Team を指定します。Bundle Identifier は仮の値なので、必要に応じて自分の一意の ID に変更してください。
5. iPhone を Mac に接続して信頼し、必要に応じて開発者モードを有効にします。実行先を iPhone に変えて ⌘R を押します。

署名なしのビルド確認には Mac で以下を実行します。

```sh
xcodebuild -project Oriversi.xcodeproj -scheme Oriversi -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

## 遊び方

- 2P / DUEL と VS CPU では印をタップして挟みます。黒が先手、CPU は白です。
- 辺から別の辺へ指を滑らせます。線が吸着したら点線の駒を確認して離します。中央まで戻すとキャンセルできます。同色同士だけが消えます。
- 1P / ENDLESS は折るたびに最大3駒が補充されます。消せなくなるまでの折り回数がスコアです。
- チュートリアルは13章。対戦と1Pの中断データは共通の1枠です。練習は別に進捗を記録します。

## 検証

Swift 5.9 以降でリポジトリ直下から `swift test` を実行します。対象は Core のみです。アプリのビルドには Apple の SDK が必要です。

初回の実機確認では、四隅のタッチ位置、角折りと対角折りでの固定駒、プレビューと消滅結果、音と触覚、操作中断と再開、VoiceOver、CPU 応答時間を確認してください。アイコンと効果音は暫定です。TestFlight 配布・ストア申請は未実施です。

## iPhone シミュレータでのスクリーンショット

Mac に Xcode 16 以降と iPhone 16 Pro 対応の iOS シミュレータランタイムがある場合、リポジトリ直下で次を実行できます。

```sh
./Scripts/capture.sh
```

撮影専用の端末を作成し、アプリをビルドして起動します。ホーム、対戦開始、1P（シード42）、チュートリアル第4章、カバー交換、折り途中（撮影用に角度を固定）の画像を `Screenshots/` に保存し、終了時に専用端末を削除します。通常のシミュレータや実機の保存データは使用しません。画面遷移は撮影用の環境変数で指定するため、操作や音・振動は別途確認してください。

GitHub では Actions の「iPhone screenshots」から Run workflow を選び、成功した実行の Artifacts で Oriversi-iPhone をダウンロードできます。

## 裏面カバー

1P で折りが成功すると、スコアとは別に 1 pt が貯まります。対戦・練習・キャンセルは対象外です。ホームの「裏面カバー」で生成り（初期）、藍の山並み（10 pt）、朱の風車（25 pt）、墨と金箔（50 pt）を選べます。交換すると自動で装着し、以後の付け替えは無料です。ポイントと所有状況は端末に保存します。ゲームの勝敗や消滅判定には影響しません。
