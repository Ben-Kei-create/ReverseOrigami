# Oriversi — グローバル申請チェック

状態: 製品化ブランチで、ロジック修正・多言語化・申請メタデータ点検まで実施。**この Linux 環境では Xcode ビルドと実機確認は未実施。**

対象言語: English（基準）, 日本語, 繁體中文, Español, Français, 한국어, Deutsch。  
表示名の既定値は `Oriversi`。日本語環境では `オリバーシ`。

## このブランチで入れたこと

- String Catalog（`Localizable.xcstrings` / `InfoPlist.xcstrings`）と `String(localized:)` による多言語UI
- 設定の言語選択（Auto + 上記7言語）
- ホーム操作のアイコン化、VoiceOver ラベル、設定へのプライバシー説明・バージョン・進行リセット
- 壊れたセーブデータとカバー保存の拒否条件を強化
- `PrivacyInfo.xcprivacy`（UserDefaults CA92.1、トラッキングなし、収集データなし）
- 1024px・アルファなしアイコン、暗号化申告 NO、パズルカテゴリ
- `swift test` と `python3 Scripts/check_release.py`
- Pull Request 向け Core テスト workflow

## App Store Connect に必要な本人作業

1. Bundle ID `com.benkei.create.Oriversi` は仮。他アプリに揃えるなら変更してから登録する。
2. サポートURL とプライバシーポリシーURL を用意する。収集データがなくてもプライバシーポリシーは必須。
3. 年齢制限質問票、価格、配信国を設定する。オフラインのパズルで、アカウントも課金もない想定。
4. 各言語のストア掲載文を入れる。英語を必須にし、可能なら日本語ほか対応言語も入れる。
   - 名前: Oriversi / オリバーシ
   - サブタイトル案: Fold. Reverse. Vanish.
   - 説明では、挟む・折る・同色が消える、1P Endless、2P、CPU、オフライン、データ非収集を短く書く。
   - キーワード案: origami, reversi, puzzle, fold, board, offline
5. スクリーンショットを用意する。6.7インチ必須。日本語撮影は `Scripts/capture.sh`。英語ほかの画面も主要言語分あると審査・検索で有利。
6. Xcode で実機確認する。
   - 折る・裏返す・消える
   - 端ドラッグが画面幅に収まるか
   - カバー交換、進行保存、言語切替、VoiceOver
   - PrivacyInfo が Copy Bundle Resources に入っているか
7. Product > Archive → Distribute。バージョン 1.0 / ビルド 1。
8. 翻訳は機械下書きを含むので、主要言語は可能ならネイティブ確認する。
9. アイコンと効果音は暫定。ストア用に最終版へ差し替える。

## 地域・審査メモ

- 通信なし、ログインなし、広告なし、トラッキングなし。
- 権限ダイアログは出さない。UserDefaults のみ端末内保存。
- 縦画面の iPhone 専用。iPad は対象外。
- 輸出コンプライアンスは非暗号化（`ITSAppUsesNonExemptEncryption = NO`）。
- 中国本土など追加規制がある地域へ出す場合は、現地のゲーム許認可を別途確認する。
