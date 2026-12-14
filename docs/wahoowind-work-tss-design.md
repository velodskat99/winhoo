# WahooWind：新增作功（KJ）和 TSS 欄位

日期：2026-12-09
狀態：使用者已同意這份設計（2026-12-09：「好，照這樣做」）。實作計畫：[docs/wahoowind-work-tss-plan.md](wahoowind-work-tss-plan.md)。

## 為什麼

使用者最常用兩頁資料：
- 一頁是 Garmin 內建頁：計時、時間、距離、NP、爬升、平均功率、作功、TSS、變速器電量。
- 一頁是 MyGahoo：W 3S、圈時間、心率、圈功率、檔位、踏頻、速度。

使用者希望 WahooWind 有這兩頁的每個欄位，之後就能只用 WahooWind。對照後，MyGahoo 那頁的 7 個欄位 WahooWind 都有；Garmin 那頁缺作功、TSS 和變速器電量。

## 目標

- 兩頁的欄位清單都多兩個選項：作功（格子標籤 KJ）和 TSS（格子標籤 TSS）。
- 碼表上的設定選單和手機設定都能選，中英文都有。

## 不做

- 變速器（Shimano Di2）電量：Connect IQ 讀不到。SDK 寫明 `AntPlus.Shifting` 不提供 Shimano 的狀態；Di2 走 Shimano 沒公開的私有 ANT 網路；Activity.Info 只有檔位和齒數，沒有電量。商店上有第三方欄位用藍牙直連 Di2 後變速器，所以藍牙也許可行，但要拿使用者的車實測，另外做實驗，不在這份設計裡。
- 不改預設欄位，使用者現有的設定不受影響。
- 不讀 Garmin 算好的作功、TSS，也不讀 Garmin 的 FTP：Connect IQ 沒有這些 API（Activity.Info 和 UserProfile 都沒有）。

## 限制

- 沿用 v2：8 款機型、`minApiLevel` 3.2.0、記憶體峰值不超過 totalMemory 的 85%。
- 舊欄位代碼不變，新代碼接在後面：作功 23、TSS 24。
- Edge 1030 Plus 的記憶體最緊。

## 做法

Connect IQ 沒有 Garmin 算好的值，所以只能由 WahooWind 自己算。作功考慮過兩種算法：
- 平均功率 × 計時時間：Garmin 的平均功率會受「功率平均是否含 0」這個設定影響，不採用。
- 在 `compute()` 裡自己累加：採用。

TSS 只能用 WahooWind 算的 NP、計時時間和 WahooWind 設定裡的 FTP。

## 決定

- **作功**：計時進行時，把每次 `compute()` 讀到的瞬時功率乘以計時時間的增量累加起來（焦耳），顯示成 kJ，四捨五入到整數。暫停時計時時間不動，所以不會累加；計時歸零（存檔、捨棄，或計時時間倒退）時從 0 開始。從沒讀到功率時顯示 n/a。
- **TSS** = 計時小時數 × (NP ÷ FTP)² × 100，四捨五入到整數。NP 還沒有值，或 FTP 沒設（0）時顯示 n/a。討論時寫的是「--」，但 WahooWind 沒有資料一律顯示 n/a，所以改成 n/a，在計畫審查時告訴使用者。
- **中途載入**：欄位在騎乘途中才載入時，作功和 NP 從載入那一刻開始算，TSS 卻用整個活動的計時時間，所以會偏低。這和 NP 現在的行為一致，寫進 README。
- **選單順序**：排在 NP、W/kg 後面。
- **名稱**：格子標籤 `KJ`、`TSS`。選單名稱英文 `Work (kJ)`、`Training stress (TSS)`；中文 `作功 kJ`、`訓練壓力 TSS`。
- **數字和 Garmin 可能差一點**：算法和取樣方式不完全相同。

## 留給實作的

- 測試的細節、README 的措辭。
