# 開發工具

全部在專案資料夾（這個 README 的上一層）裡執行，指令也可以從任何目錄呼叫。

簽名金鑰預設用專案根目錄的 `developer_key.der`。金鑰放在別處時，在指令前面加 `KEY=<金鑰路徑>`。

## 測試、建置、記憶體

- `tools/test.sh [zoompage|datafield]`：建置 edge1040 的單元測試版（`-w`），重開模擬器跑測試。沒有警告而且 `PASSED` 才算過。記錄寫在 `.superpowers/logs/`。
- `tools/build-all.sh [zoompage|datafield]`：7 個機型（x40、x50、x60）的正式建置（`-w`），輸出到 `<app>/bin/<名稱>-<機型>.prg`。
- 預設是 Winhoo（`zoompage`），加 `datafield` 是風紋。

記憶體峰值：

```bash
tools/memprobe/run.sh
```

```bash
COPY=memprobe-blue EXTRA=patch_i3.py tools/memprobe/run.sh edge1040
```

- 第一行量 7 個機型的預設設定，第二行量 Edge 1040 的「藍色風紋」樣式（需要時再量）。
- 腳本每次都從目前的程式重新複製一份到 `.superpowers/memprobe-copy`（或 `COPY` 指定的名稱），用 `patch.py` 加上量測碼，每個機型跑 35 秒。
- 每個機型取最大的 `MEMPEAK`。上限是 totalMemory 的 85%（108,310 B）。
- 量完刪掉 `zoompage/bin/WinhooMem-*`。
- 注意：`.prg` 裡會存每個原始檔的完整路徑，記憶體數字會隨專案所在的路徑長短變一點。比較前後數字時，要在同一個資料夾量。

## 模擬器和截圖

- `tools/sim/sim-restart.sh`：關掉再打開模擬器，等它開好 1234 埠。`sim-restart-any.sh` 接受 1234–1238 任一埠。
- `tools/sim/load.sh <prg 檔名> <機型>`：在背景重開模擬器，載入 `zoompage/bin/` 裡的 prg。模擬器只肯載入專案資料夾裡的 prg。
- `tools/sim/make_demo_v2.py <專案> <工作資料夾> <版本> <機型...>`：做截圖用的複本，固定每格的數值、風和前進方向，不會動到真的專案。版本列在檔案開頭的 `VARIANTS`。
- `tools/screenshots/compose_fit.py`：把幾張模擬器截圖裁切、縮成一樣高、加上說明排成一張（需要 Pillow）。

## 外觀對照圖

- `tools/mockups/UiMock.java`：用模擬器的字型和程式的排版規則畫 C 版對照圖（`docs/screenshots/wahoowind-ui-*.png`）。用法寫在 `docs/wahoowind-ui-c-design.md` 最後。第四個參數需要一張參考照片，這張照片（第三方 app）沒有收錄在這個 repo。
- `AngleStrip.java`：▶／➤ 箭頭轉 8 個角度的比較圖（`docs/screenshots/wahoowind-ui-c-arrow-angles.png`），用來挑箭頭形狀。
- `FontH.java`、`GlyphRef.java`、`Crop.java`：量字型高度、字形參考圖、裁切截圖的小工具。

## 大數字字型

- `tools/GenDigits.java` 從 `tools/fonts/BarlowCondensed-Bold.ttf`（OFL 授權，見 `Barlow-OFL.txt`）產生 `zoompage/source/DigitGlyphs.mc`。

## Di2 藍牙測試版

- `tools/di2probe/pt.sh`：Di2 Probe 的單元測試。
- `tools/di2probe/pull-run.sh <輸出資料夾>`：從接上 USB 的 Edge 拉 Di2 Probe 的記錄、當機記錄和 EventLogs，序號會遮掉。需要 libmtp 的工具：`brew install libmtp`，或用 `MTP_BIN`（和 `MTP_LIB`）指向解開的 libmtp。
- `tools/di2probe/patch-v3.py`：Di2 Probe 第 3 版（重新連線測試）的修改紀錄。
