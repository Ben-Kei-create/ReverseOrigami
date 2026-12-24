# オリバーシ（ReverseOrigami） — 申請前チェック

状態: 申請直前の準備まで（2026-12-24, Claude）。**このブランチはまだXcodeでビルドしていません。**

## このブランチで直したこと
- チームIDを設定
- 表示名「オリバーシ」・カテゴリ（パズル）・暗号化申告 NO を追加
- PrivacyInfo.xcprivacy（UserDefaults 利用の申告つき）を追加
- Swiftのコードとアイコンはそのまま

## Xcodeでのビルド手順
1. `git clone https://github.com/Ben-Kei-create/ReverseOrigami.git && cd ReverseOrigami && git checkout claude/submission-prep`（既にあるなら `git fetch && git checkout claude/submission-prep`）
2. Xcodeで直接開けます（XcodeGen不要）
3. `open Oriversi.xcodeproj` → 実機かシミュレータで起動確認
4. 確認点：
- 折る・裏返す・消えるの基本操作（SceneKit の盤面）
- 端のドラッグ操作が画面幅に収まるか（12/13の修正分）
- カバーショップ
- 進行の保存
5. Product > Archive → Distribute（バージョン 1.0 / ビルド 1、Bundle ID `com.benkei.create.Oriversi`）

## 本人の作業として残っているもの
- README にある通り Bundle ID com.benkei.create.Oriversi は仮。他のアプリに揃えるなら com.fumiakiMogi777.Oriversi に変更してから App Store Connect に登録
- ios-screenshots ブランチにスクリーンショット作業があるので、申請用画像はそちらを確認
- サポート・プライバシーURL（GiveTeX 案は別ブランチ）
