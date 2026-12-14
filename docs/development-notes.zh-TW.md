# 風紋 Wind Streaks

Garmin Edge 資料欄位：畫面上方是前進方向，顯示風跟你的關係（逆風、順風、側風），背景是 Apple 天氣風格的風紋，每秒移動一次。風的資料由碼表直接向 Open-Meteo 查詢（免費、不用金鑰、不用伺服器）。

同一個資料夾裡還有第二個資料欄位 **Winhoo**（之前暫名 WahooWind、Zoom Page）：整頁的數據格子，有兩頁。格數和每一格顯示什麼都在設定裡改；點風格子會打開跟風紋欄位一樣的整頁風紋，點其他地方換頁。說明見最後一節。

支援機型：Edge 540、840、1040（x40）、550、850、1050（x50）和 1060（x60）。2026-12-11 起不再支援 Edge 1030 Plus；下面較早的驗證記錄和 `docs/` 裡較早的文件還會提到它。

2026-12-11 從 WahooWind 改名為 Winhoo。`docs/` 裡較早的文件（檔名 `wahoowind-*`）寫於改名前，內容用的是舊名。

```
datafield/                   風紋資料欄位（Monkey C）
zoompage/                    Winhoo 資料欄位（Monkey C；資料夾沿用舊暫名）
shared/                      兩個 app 共用的風向程式（Open-Meteo、風向計算、風向標、風紋）與測試
docs/design.md               風紋設計文件（含資料品質比較、上架與維護）
docs/plan.md                 風紋實作計畫
docs/zoompage-design.md      Zoom Page 設計文件（Winhoo 的前身）
docs/zoompage-plan.md        Zoom Page 實作計畫
docs/wahoowind-design.md     Winhoo 設計文件（併入風紋整頁、設定選單）
docs/wahoowind-plan.md       Winhoo 實作計畫
docs/wahoowind-v2-design.md  Winhoo v2 設計文件（兩頁、MyGahoo 風格、圈與訓練欄位）
docs/wahoowind-v2-plan.md    Winhoo v2 實作計畫
docs/privacy-policy-draft.md 隱私政策草稿（上架用）
docs/screenshots/            模擬器截圖
tools/                       開發工具：測試、建置、記憶體、截圖（見 tools/README.md）
backend/                     擱置中：Cloudflare Worker（Apple WeatherKit / 快取 / 資料比較），之後需要時再用
```

兩個 app 的 `monkey.jungle` 都用 `base.sourcePath = $(base.sourcePath);../shared` 引用 `shared/`，所以改共用程式後兩個都要重新編譯、重跑測試。每個機型都有剛好尺寸的圖示（`resources-<機型>/drawables/`），編譯時才不會出現縮放警告。

## 編譯與測試

需要：JDK 17 以上、Connect IQ SDK（用 SDK Manager 下載），以及 SDK Manager 裡下載好的 Edge 裝置檔。
專案根目錄的 `developer_key.der` 是 app 的簽名金鑰，**請備份**：之後在商店更新 app 時必須用同一把金鑰。

```bash
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
```

```bash
cd datafield && "$SDK/bin/monkeyc" -f monkey.jungle -d edge1040 -o bin/WindStreaks.prg -y ../developer_key.der
```

模擬器（先打開模擬器，再載入 app）：

```bash
open "$SDK/bin/ConnectIQ.app"
```

```bash
"$SDK/bin/monkeydo" bin/WindStreaks.prg edge1040
```

在模擬器裡讓欄位顯示風（選單在模擬器視窗上方）：

1. Settings → Set Position：輸入位置，例如 `24.8066, 120.9686`（新竹）。
2. Simulation → Activity Data：按左下角的播放鍵，再按 Start，產生模擬的速度與行進方向。
3. Simulation → Background Events → Temporal Event → OK：立刻向 Open-Meteo 查詢，不用等 5 分鐘。
4. Settings → Units Display → Metric；Settings → Language → Chinese (Traditional)：改成公制與繁體中文。
5. Data Fields → Layout：1 Field 是整頁，2 Fields 是半頁，8 Fields A 是小格子。

截圖：`screenshots/edge1040-layouts.png`。

單元測試：

```bash
cd datafield && "$SDK/bin/monkeyc" -f monkey.jungle -d edge1040 -o bin/WindStreaksTest.prg -y ../developer_key.der --unit-test && "$SDK/bin/monkeydo" bin/WindStreaksTest.prg edge1040 -t
```

側載到自己的 Edge：用 USB 連接後，把 `bin/WindStreaks.prg` 複製到 Edge 的 `GARMIN/APPS/`，再到騎乘頁面新增「Connect IQ 欄位 → 風紋」。

注意：要給模擬器載入的 `.prg` 請放在專案資料夾裡。從 `/private/tmp` 這類暫存位置載入時，模擬器會卡在藍色三角形的載入畫面（記錄檔顯示 Signature check failed）。

量記憶體、截圖、重開模擬器等開發工具的用法：[tools/README.md](../tools/README.md)。

## Winhoo（之前暫名 WahooWind、Zoom Page）

一個資料欄位，兩種畫面：
- **數據頁**：1、2、3、5、7、9 格共 6 段，格數只由設定決定，點螢幕不會改格數。頂端燈條顯示心率區間、功率區間或速度比平均。每一格的標籤和數字都靠右。
- **風格子**：風速不到 20 km/h 用 ▶，從 20 km/h 起用 ➤。箭頭指向風吹去的方向，以前進方向為上（逆風往下、順風往上）。逆風橘、順風綠、側風藍，資料過時變灰，藍色風紋底上用白色。還沒有前進方向時，箭頭用字色、北朝上，小「N」標示北方，數字顯示風速。有前進方向時，數字顯示逆風／順風或側風分量，風速不到 1 km/h 顯示「無風」。
- **風紋頁**：點風格子打開，在風紋頁點任何地方回到數據頁。C 版維持原來的風紋頁：藍底風紋、逆風／順風／側風標籤、大數字、另一個分量和陣風、騎士箭頭、資料來源與更新時間。欄位只有半頁時用半頁版，更小時用風向標。

兩頁：
- 有兩頁，各自設定格數和每一格的欄位。第 1 頁預設 7 格：3 秒功率、圈功率、圈時間、心率、踏頻、檔位、速度（第 8、9 格預設是風和距離，格數改成 9 才會顯示）。第 2 頁預設 9 格：騎乘時間、距離、爬升、NP、TSS、KJ、Di2 電量、風、時間。已安裝的版本保留原來存的設定，只有預設值改變。
- 點風格子打開風紋頁；點其他地方換到另一頁。風紋頁開著時，點任何地方只是關掉風紋頁。
- 第 2 頁設成「風紋整頁」時，那一頁就是風紋頁，點一下換回第 1 頁。
- 換頁後，左上角出現「1/2」或「2/2」的小框，約 2 秒後消失。
- 第 2 頁設成「關閉」時只有第 1 頁，點螢幕除了風格子以外沒有作用。
- 沒有觸控的 Edge 540、550 只有第 1 頁。

名稱：2026-12-11 改名為 Winhoo。Winhoo 和 Wahoo（別人的商標）拼法、讀音相近，又同是自行車碼錶的軟體，上架時可能被 Garmin 審核退件或被 Wahoo 提出異議；使用者知道這個風險，決定用這個名字。程式裡的資料夾 `zoompage/`、類別名稱 `ZoomPage*` 和 app ID 沿用 Zoom Page 時期的名字，沒有改。app ID 沒變，所以設定會保留，碼表也應該把新檔當成同一個 app 更新（換檔名後還沒在實機確認）。

「Di2」是 Shimano 的商標。格子標籤 `DI2 BATT %`／`DI2 %` 和商店說明要不要用這個字，上架前和改名、TSS／NP 一起確認。

```bash
cd zoompage && "$SDK/bin/monkeyc" -f monkey.jungle -d edge1040 -o bin/Winhoo-edge1040.prg -y ../developer_key.der
```

```bash
cd zoompage && "$SDK/bin/monkeydo" "$PWD/bin/Winhoo-edge1040.prg" edge1040
```

單元測試（共用的風向測試也會一起跑）：

```bash
cd zoompage && "$SDK/bin/monkeyc" -f monkey.jungle -d edge1040 -o bin/WinhooTest.prg -y ../developer_key.der --unit-test && "$SDK/bin/monkeydo" "$PWD/bin/WinhooTest.prg" edge1040 -t
```

`monkeydo -t` 全部通過時，結束代碼仍然是 1，要看輸出裡有沒有 `PASSED`。如果 2 分鐘都沒有結果，把模擬器關掉重開再跑。

2026-12-11 C 版外觀驗證（Mac，Connect IQ SDK 9.3.0）：

- 單元測試：`zoompage` 141/141 通過，0 警告，`datafield` 13/13 通過。
- 編譯：Winhoo 和 Wind Streaks 各 7 款，共 14 個建置都成功，0 警告。
- 記憶體：用 `tools/memprobe/run.sh` 量 Winhoo 的峰值，和同一天、同一個資料夾量的 C 版前基準比較。各機型增加不到 1 KB，都低於 108,310 B 上限（127,424 B 的 85%）。`.prg` 會存原始檔的完整路徑，所以只比較在同一個資料夾量的數字。
- Edge 1040 模擬器使用繁體中文字型時，`FONT_MEDIUM`、`FONT_SMALL`、`FONT_TINY`、`FONT_XTINY` 的字高依序是 31、26、24、18 px。當時標籤上限為一般列高的 37%（12 月 13 日更新，見下方）。
- Edge 1040 的 282 × 470 px 欄位，關閉頂端燈條、標籤高 31 px 時，7 格頁的半寬風格子箭頭繪製直徑是 52 px，9 格頁是 38 px。尺寸由公式算出，未在畫面上量測。
- 12 月 13 日收到 Edge 1040 實騎回饋，以下新版標籤仍待實機驗證。

| 機型 | Winhoo .prg（B） | C 版前峰值（B） | C 版峰值（B） | 增加（B） |
|---|---:|---:|---:|---:|
| Edge 540 | 205,756 | 74,416 | 74,888 | +472 |
| Edge 840 | 205,756 | 74,416 | 74,888 | +472 |
| Edge 1040 | 206,812 | 74,416 | 74,888 | +472 |
| Edge 550 | 211,420 | 74,480 | 74,952 | +472 |
| Edge 850 | 211,420 | 74,480 | 74,952 | +472 |
| Edge 1050 | 215,884 | 74,480 | 74,952 | +472 |
| Edge 1060 | 213,532 | 74,656 | 74,952 | +296 |

2026-12-09 新增 Di2 電量之後：
- 單元測試：edge1040 上 127 個全部通過，沒有警告。新增 34 個：序號代碼（FNV-1a）、候選和挑選規則、記住和忘記、讀取流程（連線、核對序號、讀電量、鎖定、略過車友的 Di2、逾時、斷線），以及選單、低電量顏色、什麼時候用藍牙。
- 自己檢查時找到兩個問題，都先寫測試、看到失敗再修好：讀電量失敗時，系統傳回的值是 null，原本會讓整個欄位當掉；連線中途斷掉時沒有解除配對，系統會在背後一直重連那台 Di2。
- 編譯：Winhoo 8 個機型重新編譯，0 警告。Edge 1030 Plus 的版本不含 Di2 讀取。
- 記憶體峰值（量法同下，第 1 頁第 5 格從踏頻改成 Di2 電量）：Edge 1030 Plus 105,824 B（83.0%），其他 7 款 74,768 到 74,832 B（58.7%），都在上限內。有 Di2 讀取的機型比加之前多約 11 KB；1030 Plus 沒有讀取，也多了 1,944 B（共用的程式）。
- 風格子設成藍色風紋時，Edge 1030 Plus 106,888 B（83.9%），還在上限內。
- Edge 1040 把碼表上的設定選單開到最深一層（量法同下）：82,560 B（64.8%）。照 1040 選單多出的量估計，1030 Plus 選單打開時約 113 KB（89%），比之前估的 109 KB 高，一樣要在上架前用實機確認。
- 模擬器（Edge 1040）：Di2 電量格一直是 n/a（模擬器沒有藍牙，登記服務沒有回應），欄位照常運作。用一份電量固定成 20% 的暫時副本截圖：白底時整格淡紅、黑字，黑底時暗紅、白字（`screenshots/di2-20pct-day.jpg`、`screenshots/di2-20pct-night.jpg`）。正式版執行時，5 分鐘一次的背景查詢照常把新的風資料存下來。
- 還沒在碼表上測。

2026-12-09 新增作功（KJ）和 TSS 兩個欄位之後：
- 單元測試：edge1040 上 93 個全部通過，沒有警告。新增 8 個：作功的累加、暫停、計時倒退、沒有功率、長距離，TSS 的公式和缺值，以及選單裡 KJ、TSS 排在 W/kg 後面。
- 編譯：Winhoo 8 個機型重新編譯，0 警告。風紋沒有改，沒有重新編譯。
- 記憶體峰值（量法同下）：Edge 1030 Plus 102,272 B（80.3%），Edge 1040 63,008 B（49.4%），都在上限內。
- 模擬器（Edge 1040）：用一份暫時改過的副本，把第 1 頁前兩格設成 KJ、TSS，FTP 設 250。開始模擬騎乘前兩格都是 n/a；開始後 KJ 隨時間增加（42 秒、約 170 W 時顯示 7），NP 滿 30 秒後有值，TSS 在 42 秒時變成 1，和手算一致。
- 碼表上設定選單的欄位清單多了兩項，所以下面 1030 Plus 選單的估計值會再高一點，上架前在實機確認時一併看。

2026-12-09 修正「讀不到設定項就當掉」（見〈安裝到碼表〉）之後：
- 單元測試：edge1040 上 85 個全部通過，沒有警告（新增兩個：讀和存一個不存在的設定項）。
- 編譯：Winhoo 8 個機型重新編譯，0 警告。風紋沒有改，沒有重新編譯。
- 記憶體峰值（量法同下）：Edge 1030 Plus 102,104 B（80.1%），Edge 1040 62,096 B（48.7%），都在上限內。其他機型和下面「更重的狀態」沒有重量；這次只多了一個讀設定的小函式，1040 的 .prg 大 304 bytes。

驗證結果（2026-12-08，v2 完成時）：
- 單元測試：edge1040 上 83 個全部通過，沒有警告。
- 編譯：Winhoo 和風紋各 8 個機型，共 16 個，0 警告。
- 記憶體峰值：兩頁都設 9 格、第 1 頁有風格子、心率和功率格都上色，輪流畫第 1 頁、第 2 頁、風紋頁，每個機型跑 35 秒。上限是 totalMemory（127,424 B）的 85%，也就是 108,310 B。8 個機型都在上限內。Edge 540、550 沒有第 2 頁，量的時候也強制畫了，所以它們的數字偏高。

| 機型 | 峰值（B） | 佔 totalMemory |
|---|---|---|
| Edge 1030 Plus | 100,544 | 78.9% |
| Edge 1040 | 61,488 | 48.3% |
| Edge 1050 | 61,552 | 48.3% |
| Edge 1060 | 61,552 | 48.3% |
| Edge 540 | 61,496 | 48.3% |
| Edge 840 | 61,496 | 48.3% |
| Edge 550 | 61,552 | 48.3% |
| Edge 850 | 60,648 | 47.6% |

上表是最後一輪修正前、風格子用預設的簡潔樣式量的。最後版本在較吃記憶體的情況：
- 風格子設成藍色風紋：Edge 1030 Plus 103,088 B（80.9%），Edge 1040 63,032 B（49.5%）。
- Edge 1040 把碼表上的設定選單開到最深一層（第 2 頁 → 第 1 格的欄位清單）：69,120 B（54.2%）。
- Edge 1030 Plus 的模擬器沒有碼表上的設定選單（Trigger App Settings 按不了），所以沒量。如果實機有這個選單，估計約 109 KB（85.7%），略超過 85% 的線，上架前要在實機確認。

在模擬器裡：
- 直接點模擬器裡的碼表螢幕，點其他地方換頁（左上角出現「1/2」或「2/2」）；點風格子打開風紋頁，再點一下回來。
- 檔位在模擬器裡一直是 n/a（模擬器不會送檔位）。
- 碼表上的設定選單：Settings → Trigger App Settings。離開選單後，欄位立刻套用新設定。
- 白天、夜間：Data Fields → Background Color。
- 風資料：跟風紋欄位一樣，先 Set Position、開始 Activity Data，再到 Background Events 選 Winhoo。

### 設定

可以設定的項目：
- 每一頁的格數：1、2、3、5、7、9 格，或風紋整頁。第 2 頁多一個「關閉」。
- 每一頁的第 1 到第 9 格各顯示什麼。
- 燈條。
- 區間上色（預設開啟）。
- FTP。
- 風格子樣式：簡潔或藍色風紋。
- 忘記 Di2：只在碼表上的選單，記住了 Di2 才出現（見〈欄位〉的 Di2 電量）。

有兩個地方可以改：
- **碼表上**（側載的 .prg 也能用）：設定 → Connect IQ data field，或在資料畫面上長按進到設定（2026-12-08 在 Edge 1040 Solar 上確認）。
  - 選單用短標題（格數、區間上色、FTP（瓦）），因為手機上的長標題在 Edge 螢幕上會被截掉。
  - 最上層是「第 1 頁」和「第 2 頁」，副標題是目前的格數；點進去是這一頁的格數和九個格子。「第 2 頁」只在有觸控的 Edge 上才有；它的格數清單最後一項是「關閉」。
  - FTP 用三個滾輪（百、十、個位），從目前的值開始；000 代表未設定。
  - 記住 Di2 之後，最上層最後一項是「忘記 Di2」。選了馬上忘記，這一項跟著消失，不跳確認（按錯的代價只是重新記一次）。手機設定沒有這一項。
- **手機**（Garmin Connect App 或 Connect IQ App）：只有從 Connect IQ 商店安裝的 app 才會出現，包括只有自己看得到的 beta 版。側載的 .prg 在手機上看不到設定。

格數設成「風紋整頁」時，那一頁就是風紋頁。沒有觸控的 Edge 540、550 只有第 1 頁，只能把第 1 頁設成風紋整頁來看風紋。

格數只看設定，點螢幕不會改。

向 Open-Meteo 查詢的條件：能顯示出來的頁裡，有一頁有風格子（只算目前格數內的格子）或是風紋整頁，才查。第 2 頁只在有觸控的 Edge 上、而且不是「關閉」時才算。

### 欄位

每個欄位的格子標籤（右上角）和說明。沒有資料時通常顯示 n/a。

| 欄位 | 長標籤 | 短標籤 | 說明 |
|---|---|---|---|
| 速度 | KPH / MPH | KPH / MPH | 目前速度 |
| 平均速度 | AVG SPEED KPH / AVG SPEED MPH | AVG KPH / AVG MPH | |
| 3 秒功率 | POWER 3S | W 3S | 最近 3 次取樣的平均 |
| 平均功率 | AVG POWER | AVG W | |
| 心率 | HEART RATE | BPM | |
| 平均心率 | AVG HR BPM | AVG BPM | |
| 踏頻 | CADENCE | RPM | |
| 距離 | DISTANCE KM / DISTANCE MI | KM / MI | |
| 計時 | RIDE TIME | RIDE T. | 活動計時時間，計時器還沒開始時顯示 `--:--` |
| 爬升 | ASCENT M / ASCENT FT | ASC M / ASC FT | |
| 坡度 | GRADE % | GRADE % | |
| 海拔 | ALTITUDE M / ALTITUDE FT | ALT M / ALT FT | |
| 時間 | TIME | TIME | |
| 風 | WIND KPH / MPH / M/S / KT | WIND KPH / MPH / M/S / KT | 風格子，見上面 |
| 圈時間 | LAP TIME | LAP T. | 從這一圈開始算的計時時間，活動計時器還沒開始時顯示 `--:--` |
| 圈功率 | LAP POWER | LAP W | 這一圈的平均功率 |
| 圈心率 | LAP HR BPM | LAP BPM | 這一圈的平均心率 |
| NP | NP W | NP | 整個活動的標準化功率 |
| W/kg | 3S W/KG | W/KG | 3 秒功率除以體重，一位小數 |
| 作功 | WORK KJ | KJ | 計時中累加的功，單位 kJ |
| TSS | RIDE TSS | TSS | 用 NP、計時時間和 FTP 算的訓練壓力分數 |
| 日落 | SUNSET | SUNSET | 今天的日落時間 |
| 碼表電量 | BATTERY % | BATT % | 整數百分比 |
| Di2 電量 | DI2 BATT % | DI2 % | Shimano Di2 的電量，用藍牙讀，約每 30 分鐘讀一次 |
| 檔位 | GEAR | GEAR | 前後齒數或檔位 |

- 圈：計時進行時每秒取樣一次；0 W 也算進平均，讀不到值的那一秒略過。按圈時，圈時間、圈功率、圈心率重新開始。如果欄位是在騎乘中途才載入，圈從載入的那一刻開始算。自動圈會不會觸發圈事件，還要在碼表上確認。
- NP：整個活動的標準化功率，先算每秒功率的 30 秒移動平均，取四次方後平均再開四次方根。滿 30 秒才有值，活動存檔或捨棄後歸零。如果欄位是在騎乘中途才載入，NP 從載入的那一刻重新開始算。
- W/kg：用 3 秒功率，體重取自 Garmin Connect 的個人資料。沒有功率或沒有體重時顯示 n/a。
- 作功：計時進行時，把每次讀到的功率乘上這段經過的計時時間，累加起來，顯示成整數 kJ。暫停時計時時間不動，所以不會累加；活動存檔或捨棄後歸零。還沒讀到過功率時顯示 n/a。
- TSS：計時小時數 ×（NP ÷ FTP）² × 100，四捨五入到整數。NP 還沒有值（前 30 秒），或 FTP 沒設（000）時顯示 n/a。FTP 用 Winhoo 設定裡的值，請設成和碼表上的 FTP 一樣。
- 作功和 TSS 都是 Winhoo 自己算的（Connect IQ 讀不到 Garmin 算好的值，也讀不到 Garmin 的 FTP），算法和取樣方式和 Garmin 不完全相同，數字可能和 Garmin 內建欄位差一點。如果欄位是在騎乘中途才載入，作功和 NP 從載入的那一刻開始算，TSS 卻用整個活動的計時時間，所以 TSS 會偏低。
- 日落：用目前的位置；沒有 GPS 時用最後存下的位置。裝置不支援或沒有位置時顯示 n/a。
- 檔位：讀碼表自己的 Di2 配對資料，不是藍牙直連。有齒數時顯示「52/13」，只有檔位時顯示「2-7」，單盤只顯示後面。模擬器沒有檔位，一直是 n/a。
- Di2 電量：用藍牙直接讀 Di2 的標準電池服務，不是碼表的 Di2 配對資料。
  - 第一次讀要等欄位找到 Di2：換檔叫醒 Di2 後，通常約 20 秒出現數字；剛好碰上掃描的空檔時，最多再等 1 分鐘。之後約每 30 分鐘讀一次，每次連上、讀完就斷線。讀失敗時保留上一次的數字，2 分鐘後再試。欄位這次啟動後還沒讀到之前顯示 n/a。
  - 第一次讀成功時，碼表記住由 Di2 序號算出的代碼（不存序號本身），之後只讀這一台。記住之後，每次騎乘開始時，訊號比自己的 Di2 強的其他 Di2 可能會先被連上核對序號（約 10 秒，不讀電量，不寫入任何資料）；對不上的，這次騎乘就不再連。
  - 第一次用的時候，換檔叫醒自己的 Di2，並離其他車遠一點；不然可能記成車友醒著的 Di2。記錯了就用「忘記 Di2」。
  - 換車，或換掉 Di2 裡有藍牙的那個零件（序號會變）時，用「忘記 Di2」。只記一台 Di2。
  - 沒有可用序號的 Di2 不會被記住，每次騎乘重新挑，可能挑到車友的。
  - 讀到的那台會被鎖定，30 分鐘後重讀時要再認出它。Di2 的藍牙地址在騎乘中會不會變，還沒在碼表上確認（測試版只試過 30 秒後重連）；如果會變，之後的重讀都會失敗，數字停在上一次，紀錄裡會出現 `DI2 locked not seen`。
  - 電量 25% 以下整格填淡紅色（黑底時是暗紅色），不管區間上色有沒有開。
  - 只有顯示出來的頁裡有 Di2 電量格時才用藍牙（第 2 頁只在有觸控的 Edge 上、而且不是「關閉」時才算）。E-TUBE app 連著 Di2 時讀不到，要等它斷線。
  - 模擬器沒有藍牙，這一格一直是 n/a。
- 風格子在第一次移動之前（還不知道前進方向），圓環以北在上，箭頭放在風吹來的方位，環上方寫「N」。

### 安裝到碼表（側載）

把 .prg 複製到碼表的 `GARMIN/APPS/` 是 Garmin 開發者文件寫的做法。怎麼從電腦複製過去，Garmin 沒有給 Mac 的方法：
- Edge 540、840、1040 和之後的機型用 MTP 接電腦，Mac 的 Finder 看不到。Garmin 人員在論壇上的說法是：要用 Windows 電腦（檔案總管看得到碼表）。
- 在 Mac 上，論壇使用者最常用 [OpenMTP](https://openmtp.ganeshrvel.com)：免費、開源的第三方軟體，Garmin 沒有推薦，也有人回報看不到碼表。「先關掉 Garmin Express」也是使用者的經驗，不是官方說法。

用 Mac 時：

1. 完全關掉 Garmin Express（有裝的話），再用 USB 線接上碼表。
2. 打開 OpenMTP，把 `zoompage/bin/Winhoo-<機型>.prg` 拖進碼表的 `GARMIN/APPS/`。用 Windows 電腦時，在檔案總管裡拖進同一個資料夾。
3. 拔掉傳輸線，碼表會自己裝好（2026-12-08 在 Edge 1040 Solar 上確認：拔線後 Connect IQ 類別裡就有 Winhoo）。之後再接上時，APPS 裡可能看不到這個檔案；這是正常的，碼表會把側載的 app 移到看不到的地方。
4. 在碼表上：活動模式 → 選一個模式 → 資料畫面 → 新增 → 資料畫面。版面選只有 1 格的，欄位從 Connect IQ 類別選 Winhoo。
5. 之後要更新，用同樣的檔名再複製一次。

也可以用命令列工具 libmtp（2026-12-08 在 Edge 1040 Solar 上試過）：

```bash
brew install libmtp
mtp-folders
```

在列表裡找 `Apps` 那一行前面的編號（這台是 11；MTP 工具裡資料夾顯示成 `Garmin/Apps`），再傳檔：

```bash
mtp-sendfile zoompage/bin/Winhoo-edge1040.prg 11
```

- 傳完用 `mtp-files` 確認 `Apps` 裡有這個檔案，大小和原檔一樣。
- 碼表要先開機。關機充電時，Mac 只看到一個沒有名稱的 Garmin 裝置，MTP 工具讀不到。碼表關機時接上、之後才開機，也還是一樣；要在開機狀態下把線拔掉再插回去，才讀得到（2026-12-09）。
- `Apps` 以外的資料夾編號，每次接上可能不一樣（2026-12-09 這台的 `LOGS` 從 103 變成 104），傳檔或讀檔前用 `mtp-folders` 重新查。碼表停在活動模式時接上電腦只會充電，要回到主畫面再接，才讀得到檔案。
- 這台 Mac 跑 macOS 27 測試版，Homebrew 5.1.3 不認得這個版本，`brew install libmtp` 回「no bottle available」。當時改成直接下載 Homebrew 官方的 libmtp 安裝包（核對 sha256），解開後把 `DYLD_FALLBACK_LIBRARY_PATH` 指向它的 `lib` 和已裝的 libusb 再執行。
- 當時 Chrome 和 ChatGPT 也連著這個 USB 裝置，沒有影響傳檔。
- 不要用 `timeout` 包住 MTP 工具：macOS 內建的 `/usr/bin/timeout` 會清掉 `DYLD_FALLBACK_LIBRARY_PATH`，工具就找不到 libmtp，出現「Symbol not found」（2026-12-09）。
- 2026-12-09 用同樣的檔名把 v2 傳進 `Apps`（編號仍是 11），傳之前 `Apps` 裡只看得到 `OUT.BIN`，舊版已被碼表收起來，不用先刪。碼表把裝好的 app 放在 `Apps/Media`，設定檔在 `Apps/SETTINGS/Winhoo-edge1040.SET`。
- 側載的新版如果多了設定項，碼表可能先啟動欄位，之後才把新設定項補進設定檔。2026-12-09 第一次傳 v2 時就是這樣：欄位一啟動就當掉，畫面只剩 IQ 圖示，錯誤紀錄顯示讀第 2 頁的 `p2field1` 時找不到這個設定項（當時設定檔 282 bytes，碼表後來補成 491 bytes，24 個設定項都在）。程式已改成讀不到的設定項用預設值、存不進去的設定略過不存，不會再因此當掉。
- 2026-12-09 晚上把加了作功（KJ）和 TSS 的版本（187,484 bytes）傳進 `Apps`，`mtp-files` 確認大小相同。這一版沒有新增設定項（KJ、TSS 只是欄位設定的新選項），所以不會遇到上面那種情況。
- 加了 Di2 電量的版本多要了藍牙權限。側載後欄位如果沒有啟動（只顯示 IQ 圖示），先把碼表重開機（Di2 測試版第 1 版就是重開機後才啟動）。
- 2026-12-09 晚上把加了 Di2 電量的版本（211,356 bytes）傳進 `Apps`（編號仍是 11），`mtp-files` 確認大小相同；傳之前 `Apps` 裡只有 `OUT.BIN`。同時在 `LOGS`（這次是 103）放了一個空的 `Winhoo-edge1040.TXT`，讓欄位的紀錄（`DI2 ...` 那幾行）寫得進去。這一版沒有新增設定項（Di2 電量只是欄位設定的新選項）。

欄位當掉時，碼表會把錯誤寫進 `GARMIN/APPS/LOGS/CIQ_LOG.YML`。2026-12-09 在 Edge 1040 Solar 上，接電腦時看到的是 `CIQ_LOG.BAK`（MTP 工具裡是 `Garmin/Apps/LOGS`），內容一樣是錯誤時間和出錯的程式行號。

區間上色：心率格依心率區間、3 秒功率格依 FTP 的功率區間，把整格底色填成區間顏色（灰、藍、亮綠、琥珀、深紅）。按 WCAG 對比值選黑字或白字，五區依序用黑、白、黑、黑、白；除了 Z2 的藍（0x378ADD，Kevin 2026-12-13 指定用原本的藍配白字，約 3.6:1）外，設計色的對比都達 7:1。相鄰兩格都上色時，中間留 6 px 空隙，同一區間的兩格不會黏成一塊。

大數字：Garmin 內建最大的數字字型在大格子裡太小（Edge 1050、1060 最明顯），而 Edge 不支援向量字型，所以數字格和風格子的數字改用多邊形畫（`zoompage/source/BigDigits.mc`）。輪廓資料 `zoompage/source/DigitGlyphs.mc` 由 `tools/GenDigits.java` 從 Barlow Condensed Bold（`tools/fonts/BarlowCondensed-Bold.ttf`）產生：
- 每條輪廓最多 60 點（`fillPolygon` 上限 64）。
- 數字改成等寬（每個數字放在最寬數字的寬度裡置中），數字變動時不會左右跳。
- 先用數字顏色填外框，再用格子背景色填洞。
- 大小：左右各留格寬的 4%（至少 6 px），高度最多是標籤下方空間的 95%（`BigDigits.fitHeight`）。同一頁的半寬格共用能放下「888.8」的字高（Edge 1040 的 7 格頁約 52 px），時間、圈時間、齒比這類更寬的值仍縮到放得下，整列格用能放下「888」的字高。遇到更寬的值（例如 1:47:26 或 52/17）再縮小。
- 列高：3、5、7、9 格頁的最上面一列是一般列高的 1.5 倍，分配後剩下的像素也給最上面一列。
- 標籤：整頁優先用 `FONT_LARGE`（一般列高的 48% 以內，半寬數字至少 36 px），否則沿用 37% 上限並加粗。長標籤放不下就換短標籤，仍放不下才單格縮字，最小用 `FONT_XTINY`。夜間白字、白天黑字，區間上色格依底色選黑或白。
- 位置：數字靠格子右下，標籤靠右上；標籤和數字共用同一條右邊界。
- 高度低於 20 px 時改用系統字型。

重新產生輪廓（需要 Java 11 以上）：

```bash
java -Djava.awt.headless=true tools/GenDigits.java tools/fonts/BarlowCondensed-Bold.ttf zoompage/source/DigitGlyphs.mc
```

注意：Edge 的虛擬機堆疊很小。大數字一律在 `ZoomPageView.onUpdate` 這一層畫，各格只回傳要畫的內容 `[x, y, 文字, 高度, 顏色, 洞的顏色]`。曾經在很深的呼叫裡畫，結果在 Edge 1050 上出現 Stack Overflow。

授權：數字輪廓取自 Barlow Condensed（Copyright 2017 The Barlow Project Authors，https://github.com/jpt/barlow），採 SIL Open Font License 1.1（https://openfontlicense.org）。授權全文在 `tools/fonts/Barlow-OFL.txt`，字體檔要和它放在一起。上架時商店說明要註明。字體檔來自 Google Fonts 官方 GitHub。

截圖：
- C 版對照圖（排版示意）：`screenshots/wahoowind-ui-options-9cells.png`（9 格）、`screenshots/wahoowind-ui-c-wind.png`（風格子日夜與各種狀態）。
- `screenshots/wahoowind-v2-pages.png`（v2：第 1 頁 5 格、點一下到第 2 頁 7 格「2/2」、兩頁都 9 格）
- `screenshots/wahoowind-v2-wind.png`（v2 風格子：出發前朝北「N」、移動中逆風、點風格子開風紋頁、夜間）
- `screenshots/wahoowind-v2-other-models.png`（v2：Edge 1050 兩頁、Edge 540）
- `screenshots/wahoowind-v2-settings.png`（v2 碼表設定選單、第 2 頁、第 2 頁格數含「關閉」）
- `screenshots/wahoowind-v2-zones.png`（v2 區間上色，相鄰格留空隙；風資料過時變灰）
- `screenshots/wahoowind-v2-label-align.png`（標籤改成和數字右邊對齊的前後對照。上面幾張 v2 截圖是改之前拍的，標籤比現在略靠右）
- `screenshots/wahoowind-pages.png`（v1 舊版外觀：數據頁、點風格子打開的風紋頁、半頁版、Edge 1050）
- `screenshots/wahoowind-settings.png`（v1 舊版選單：碼表上的設定選單、格數清單、FTP 滾輪）
- `screenshots/zoompage-barlow.png`（Barlow Condensed、區間上色、燈條）
- `screenshots/zoompage-font-candidates.png`（選字體時比較的 7 個候選）
- `screenshots/zoompage-zonefill.png`、`zoompage-bar-check.png`、`zoompage-tap-check.png`（舊的點擊換格數版）
- `screenshots/zoompage-edge1040-levels.png`、`zoompage-edge1050-levels.png`（Roboto 版）
- `screenshots/zoompage-edge1040-variants.png`（日夜、風格子兩種樣式、佔整列、半頁；改用大數字前拍的）
- `screenshots/zoompage-bigdigits-night.png`（夜間與藍色風紋底的洞填色，以及改版前後對照）
- `screenshots/windstreaks-small-vane.png`（風紋欄位小格子的新樣子）

## Di2 藍牙測試版（暫時，不上架）

`di2probe/` 是一次性的測試欄位，用來看 Di2 能不能用藍牙讀到電量。它是另一個 app（app id 不同），不會動到 Winhoo，只編譯 Edge 1040。

Winhoo 的 Di2 電量格（見〈欄位〉）是照這個測試版的結果做的。用 Winhoo 的 Di2 電量格之前，先把資料畫面上的 Di2 Probe 欄位拿掉：兩個欄位都會連 Di2，同時用可能互相干擾。

它做的事（第 3 版）：
1. 登記 2 個藍牙服務：標準電池服務（180F）和裝置資訊服務（180A）。裝置資訊要讀製造商、韌體版本、序號（2A25）、系統 ID（2A23）、PnP ID（2A50）。Connect IQ 只看得到事先登記的服務和特性（最多 3 個），所以沒辦法列出 Di2 的全部服務。
2. 掃描附近的藍牙裝置。每台第一次看到的廣播內容都記下來（最多 30 台）；像 Shimano 的裝置，每一種不同的廣播內容都記（可能帶電量或檔位）。
3. 像 Shimano 的裝置逐一連線：列出找到的服務，讀出所有登記的特性，再斷線。連不上時最多試 3 次。不寫入任何資料，也不要求綁定配對。「像 Shimano」是指名稱含 SHIMANO、DI2，或以 RD、EW- 開頭，或廣播的廠商資料帶 Shimano 的藍牙公司碼 0x044A。
4. 序號和系統 ID 不會原樣寫進紀錄：只記長度、16 位元雜湊（FNV-1a 折成 4 個 16 進位字）、字元種類（數字、英數、文字、二進位）、是不是每個字元都一樣（假序號），以及尾端去掉幾個 0 位元組。
5. 第一次讀到電量 30 秒後，再連同一台一次、全部重讀（第 2 輪），看重連行不行、序號有沒有變。
6. 20 分鐘後停止掃描。離開再進入活動模式會重新開始。

畫面：`S12 C1 B87%` 表示看到 12 台裝置、1 台像 Shimano、讀到電量 87%。`NO` = 連上了但沒有標準電池服務，`F2` = 連線失敗 2 次，`PAIR`、`READ` = 連線中、讀取中，`END` = 已停止，`REG` = 剛啟動。電量後面的 `R1` = 等第 2 輪，`R2` = 第 2 輪讀完，`R2X` = 第 2 輪放棄。

記錄：側載的 app 用 `System.println` 印的內容，會寫進碼表的 `GARMIN/APPS/LOGS/<prg 檔名>.TXT`，但這個檔案要先存在。記錄檔超過 5 KB 時，碼表會把它改名成 `.BAK` 再開新檔（Garmin 開發者文件），所以讀記錄時兩個都要拿。2026-12-09 用 `mtp-sendfile` 放了一個空的 `DI2PROBE.TXT` 進 `LOGS`（這台是 103），再把 prg 傳進 `Apps`：第 1 版 109,740 bytes，第 2 版 110,524 bytes，第 3 版 113,276 bytes，`mtp-files` 都確認大小正確。傳進 `Apps` 的 prg 在拔線時安裝，裝好的在 `Apps/Media`；換新版時直接傳進 `Apps`，不用先刪舊的。

### 碼表上的結果（Edge 1040 Solar，2026-12-09）

第 1 版：
- 第一次測：欄位在設定畫面和騎乘頁都只顯示 IQ 圖示。記錄檔是空的，也沒有當機紀錄，看起來根本沒啟動；那個活動模式只有這一個 Connect IQ 欄位。碼表重開機後就啟動了。Garmin 論壇上也有使用者說 Connect IQ 欄位偶爾載入不了，重開機就好。
- 重開機後：欄位啟動了 11 次，每次 6 秒內就被系統停掉。碼表的 `CIQ_LOG` 記的是 `System Error`、`Profile Registration Unhandled Error`，沒有程式行號。電池和裝置資訊服務都登記成功（狀態 0），猜的 Shimano 服務（沒有特性）回傳狀態 254，接著欄位就被停掉，所以第 2 版拿掉了它。
- 碼表資訊：韌體 31.76、Connect IQ 6.0.4，可用藍牙連線數 5（後來 4）。

短短幾秒的掃描裡看到的：
- 推定是 Di2：沒有名稱，外觀碼 1152（藍牙規格的「自行車」類），廠商資料的公司碼 0x044A，內容 `10 00`。0x044A 在 Nordic 整理的藍牙公司碼表上是 SHIMANO INC.。第 1 版只看名稱和廣播文字，所以沒把它當成 Shimano，也沒試著連線。
- 其他：手機和手錶（Apple）、Garmin HRM 600 心率帶、Wahoo KICKR CORE 訓練台、一台 Xiaomi 裝置。

第 2 版的修改：拿掉猜的服務、加上公司碼判斷。單元測試 8 個（新增 3 個：只登記兩個標準服務、0x044A 算 Shimano、碼表上錄到的那筆 Di2 廣播會被當成候選），編譯沒有警告。模擬器裡會啟動，10 秒後登記逾時改成掃描，畫面顯示 `S0 C0`，記憶體 12.3/124.4 kB。藍牙連線和讀取還沒在碼表上跑過。

第 2 版在碼表上（重開機後測）：
- 只啟動 1 次，沒有被系統停掉，`CIQ_LOG` 沒有新紀錄。電池和裝置資訊服務都登記成功。
- 開始後第 89 秒（換檔叫醒 Di2 之後）收到 Di2 的廣播，認成候選，12 秒後連上。
- Di2 有電池服務（電量 2A19）和裝置資訊服務，但裝置資訊只有製造商（2A29）和韌體版本（2A26），沒有型號。
- 讀到的值：電量 `46`（16 進位）= **70%**，製造商「SHIMANO」，韌體「4.1.0.0」。三個都成功（狀態 0），不用配對綁定。碼表畫面顯示 `S9 C1 B70%`。
- 讀完就斷線、繼續掃描；離開活動模式時正常停止。
- 剛叫醒時，Di2 廣播的旗標是 `05`（有限時間可被發現），之後變成 `06`（一般可被發現）；兩種都帶「自行車」外觀碼和 Shimano 廠商資料 `10 00`。

結論：Connect IQ 資料欄位可以用藍牙的標準電池服務直接讀 Di2 電量，不需要 Shimano 的私有協定。對照：Garmin 內建的 Di2 電量欄位是指針式的、沒有數字，使用者看起來約 70%，和讀到的值相符。

第 3 版的修改：裝置資訊改讀製造商、韌體、序號、系統 ID、PnP ID（還是 5 個特性；第 2 版登記 5 個沒問題，而 Di2 沒有型號和另外兩個版本字串）；序號和系統 ID 只記摘要；加上第 2 輪重連。單元測試 13 個（新增 5 個：雜湊、摘要不含原值、假序號旗標、裝置資訊的特性清單、哪些特性算識別資料），編譯沒有警告，模擬器能啟動。

第 3 版在碼表上（2026-12-09）：
- 前 3 次啟動都在 1 秒內正常停掉（有 `STOP`，`CIQ_LOG` 沒有新紀錄；原因不確定，可能是剛裝好新版或切換畫面），第 4 次才跑完整。可用藍牙連線數 6。
- 第 25 秒收到 Di2 的廣播（−70 dBm），7 秒後連上。
- 裝置資訊有序號（2A25），沒有系統 ID（2A23）和 PnP ID（2A50）。
- 序號是 11 個英數字（`len=11 kind=alnum same=0`），不是每個字都一樣的假序號；序號的 16 位元雜湊可用來比對。
- 第 2 輪：斷線 30 秒後再連，6 秒連上；電量一樣 70%，序號雜湊跟第 1 輪一樣。

結論：不用綁定就讀得到 Di2 的序號，重連後也不變，可以用來跨騎乘認出使用者自己的 Di2。只有一台 Di2 可測，沒辦法確認不同台的序號不一樣（照理每台都不同）。

編譯：

```bash
cd di2probe && monkeyc -f monkey.jungle -d edge1040 -o bin/DI2PROBE.prg -y ../developer_key.der -w
```

模擬器（SDK 9.3.0，2026-12-09 實測）：
- `SimpleDataField` 會讓模擬器當掉（連只回傳固定文字的最小範例也會；當機報告是模擬器內部的空指標）。Winhoo 用的一般 `DataField` 沒問題，所以測試版也改用 `DataField` 自己畫字。
- 模擬器沒有藍牙硬體：可用連線數是 0，登記服務沒有回應，10 秒後逾時改成直接掃描，什麼都掃不到。藍牙的部分只能在碼表上測。模擬器也不會出現碼表上那個狀態 254 的錯誤。
- prg 的完整路徑太長時，monkeydo 傳過去會出現「Signature check failed」（寫在模擬器的 `CIQ_LOG.YML`），模擬器改跑之前留下的版本。268 個字元的路徑失敗，同一個檔案放在 197 個字元的路徑就正常。
