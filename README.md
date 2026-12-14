# FocusDial — 精工質感 macOS 狀態欄專注計時器

**FocusDial** 是以原生 Swift（SwiftUI + AppKit + AVFoundation）打造的 macOS Universal 通用版小工具，支援 **Intel (`x86_64`)** 與 **Apple Silicon (`arm64`)** 雙架構。

## 主要功能

1. **狀態欄整合與縮小過渡動畫**
   - 常駐於 macOS 頂部狀態欄，圖示會即時顯示倒數進度圓盤（可於設定開啟「在狀態欄顯示剩餘時間」）。
   - 點擊視窗右上角 `×` 關閉鍵時，視窗會以平滑縮放動畫飛入狀態欄圖示並在背景繼續倒數；再次點擊狀態欄圖示即彈出展開。
   - 右鍵點擊狀態欄圖示可快速控制「顯示 / 隱藏」、「開始 / 暫停」、「停止」或「結束」。

2. **自訂倒數上限與動態金屬轉盤**
   - 點擊中央滾動翻頁數字即可開啟「時 / 分 / 秒」自訂上限與快捷預設鍵（`5 / 15 / 25 / 45 / 60m`）。
   - 設定完成後，橫向金屬刻度轉盤的刻度上限即動態調整為該時間；在待機、暫停或倒數運行期間皆可直接拖曳或滾輪調整剩餘時間，並觸發清脆的機械棘輪卡嗒音效。

3. **多款內建完成提醒聲響（持續提醒直到停止）**
   - 內建 5 種程式合成提醒聲響：`頌缽禪磬 (Zen Bowl)`、`柔和風鈴 (Soft Chime)`、`水晶鐘聲 (Crystal Bell)`、`溫潤木琴 (Warm Marimba)`、`經典數位 (Classic Digital)`。
   - 倒數歸零時自動從狀態欄彈出視窗、發送系統通知並重複響鈴，直到點擊「停止提醒」。

4. **多款背景配樂與整體音量控制**
   - 內建 5 首無縫循環背景配樂：`深沉音景 (Deep Space)`、`細雨窗景 (Warm Rain)`、`柔和電鋼琴 (Lo-Fi Drift)`、`微風林間 (Forest Wind)`、`專注諧波 (Binaural Focus)`，支援開關與淡入淡出。
   - 內建單一主音量滑桿（`0%–100%`）統一調整轉盤音效、背景配樂與提醒聲響。

5. **按鈕彈性過渡、週專注統計與深淺雙主題**
   - 「開始專注」⇄「暫停 / 重設 / 停止」採用 Spring Morph 彈性拆分與合體動畫。
   - 內建每週 `上午 / 下午 / 晚間` 專注熱力圖統計，並支援深色 / 淺色雙主題切換。

---

## 安裝方式（下載即用）

1. 前往本專案的 [Releases](../../releases) 下載最新的 `FocusDial-Universal.dmg`（或 `FocusDial-Universal.zip`）。
2. 打開 `.dmg` 後將 `FocusDial.app` 拖曳至 `應用程式 (Applications)` 資料夾。
3. **首次開啟說明**：由於本工具採用本機即時簽章（Ad-hoc signing），若首次雙擊出現 macOS「無法驗證開發者」提示，請執行以下任一方式即可永久允許開啟：
   - 方法 A（推薦）：在終端機執行一次：
     ```bash
     xattr -cr /Applications/FocusDial.app
     ```
   - 方法 B：打開 macOS「系統設定 → 隱私權與安全性」，捲動至底部點擊「強制打開」。

---

## 本機自行編譯（macOS 13+，需 Xcode Command Line Tools）

```bash
git clone https://github.com/bradbps/FocusDial.git
cd FocusDial
swift test
chmod +x scripts/build_universal.sh
./scripts/build_universal.sh
```

編譯完成後可於 `dist/` 取得：
- `dist/FocusDial.app`
- `dist/FocusDial-Universal.dmg`
- `dist/FocusDial-Universal.zip`
