# 風紋資料欄位（Wind Streaks）設計文件

日期：2026-12-02　狀態：使用者已同意方向（「每秒動一次就好，開始做吧」）

> **2026-12-02 更新**：先只用 Open-Meteo，碼表直接呼叫，不用後端；Apple WeatherKit 與資料比較先跳過。`backend/` 保留但擱置。

## 1. 目的

騎乘中，在 Garmin Edge 騎乘頁面上隨時知道「風跟我行進方向的關係」：現在是逆風、順風還是側風，有多強。外觀借用 Apple 天氣的風紋（風紋流動方向就是風吹的方向），資料偏好用 Apple 天氣（WeatherKit）。

**目標**
- Edge 資料欄位（data field），放在原生騎乘頁面上，不影響導航等原生功能。
- 畫面上方永遠是前進方向；風紋背景每秒移動一次。
- 顯示逆風／順風分量、側風分量（左/右）、陣風、資料新鮮度、資料來源。
- 之後可以上架 Connect IQ Store，換資料來源不必更新碼表上的 app。

**非目標（這一版不做）**
- 雨區、雷達、地圖底圖（資料欄位放不了地圖）。
- Apple 天氣那種流暢動畫（資料欄位約每秒才重畫一次）。
- 風場地圖小工具（之後另一個專案）。

**反目標（就算能跑也算失敗）**
- 停紅燈時箭頭亂轉、數字亂跳。
- 資料已經很舊，畫面卻看起來像即時。
- 大太陽下看不清楚（要在實機驗證，必要時用「跟隨裝置」配色）。

## 2. 畫面

| 欄位大小 | 判斷 | 內容 |
|---|---|---|
| 整頁 | 高 ≥ 300 px | 風紋背景、類型標籤、大數字、側風與陣風、騎士箭頭、來源與更新時間 |
| 半頁 | 高 ≥ 150 px | 同上但縮小，不顯示來源列 |
| 小格子 | 其他 | 不畫風紋；風向箭頭 + 「逆 11」這種短字 |

- **風紋**：畫面座標下的風紋方向 `v = (−sin rel, cos rel)`，`rel` 是風來的方向相對行進方向的角度。風越強，線條越長、越多：長度 `8 + 1.1 × km/h` px，數量依面積與風速，最多 90 條。每次 `onUpdate`（約每秒）往 `v` 移動 `6 + km/h` px，超出邊界就從另一邊繞回來。
- **淡出效果**：不依賴 alpha 混色（不確定 Edge 支不支援），每條線分三段，由暗到亮用三個預先混好的顏色。
- **配色**：預設 Apple 風格藍底（`0x1172B6`）白色風紋；設定可切換「跟隨裝置」（白底或黑底）。
- **類型標籤**：逆風（琥珀 `0xFAC775`）、順風（青綠 `0x9FE1CB`）、側風（淺藍 `0xE6F1FB`）、無風。
- **資料新鮮度**：顯示「N 分鐘前」。超過 30 分鐘數字變灰；超過 90 分鐘視為沒有資料。
- **來源列**：整頁顯示「Apple Weather」或「Open-Meteo」或「Garmin」，滿足 Apple 的標示要求（法律聲明連結放在商店說明與設定裡）。
- **多語系**：英文為預設，繁體中文用 `resources-zht`。只有裝置語言是繁中時才顯示中文，避免沒有中文字型的機型出現缺字。

## 3. 計算

- **行進方向**：用 `Activity.Info.track`（GPS 航向，弧度）；沒有就用 `currentHeading`。
- **平滑**：單位向量指數平滑，α = 0.3（約 3 秒時間常數），避免 0°/360° 交界跳動。
- **停車凍結**：速度 < 1.39 m/s（5 km/h）不更新方向，保留上一個值；從來沒有方向時，顯示「開始騎乘」。
- **相對角度**：`rel = norm(windFrom − heading)`，風向採氣象慣例（風「來」的方向，0° = 北風）。
- **分量**：逆風分量 `head = spd × cos(rel)`（正值逆風、負值順風）；側風 `cross = spd × sin(rel)`（正值從右邊來）。
- **分類**：`spd < 1 km/h` 無風；`head ≥ 0.38 × spd` 逆風；`head ≤ −0.38 × spd` 順風；其餘側風（約 68°–112°）。
- **單位**：跟隨裝置（公制 km/h、英制 mph），也可指定 km/h、mph、m/s、kn。

## 4. 資料流程（直接呼叫 Open-Meteo，不用後端）

```
Edge 資料欄位（前景，每秒）── 每 60 秒把位置四捨五入到 0.01°（約 1 km）存起來
   │
   └ 背景服務（每 5 分鐘）── GET https://api.open-meteo.com/v1/forecast
         latitude=24.80 & longitude=120.97 & current=wind_speed_10m,wind_direction_10m,wind_gusts_10m
         & wind_speed_unit=kmh & timeformat=unixtime
         經藍牙 → 手機 Garmin Connect → 網路
```

- 背景服務把回應轉成小字典（`ok, src, t, dir, spd, gst, attr`）交給前景（`OpenMeteo.toPayload`）。`t` 是資料時間（UTC 秒），`dir` 是風來的方向（度），`spd`/`gst` 單位 km/h。
- 免費 API 不用金鑰，額度依 IP 計算（每天 1 萬次）。請求從每個人自己的手機發出，一個人騎一整天最多 288 次。
- **碼表端備援**：還沒拿到資料、或資料超過 90 分鐘時，改用 Garmin 內建天氣（`Weather.getCurrentConditions()`），來源標「Garmin」。開騎第一分鐘就有東西看。
- **隱私**：只把四捨五入後的座標送給 Open-Meteo，沒有自己的伺服器。
- **`backend/` 先擱置**：只有要用 Apple WeatherKit（要用伺服器簽憑證、藏私鑰）、跨使用者快取或做資料比較時才需要。程式與 40 項測試都保留。

## 5. 資料品質：Apple 天氣真的比 Open-Meteo 好嗎？

查到的事實：
- **沒有找到任何獨立的兩者風速準確度對照研究。** 公開的比較多半是業者自己發表（例如 AccuWeather），或只比較自家（meteoblue 每月驗證報告）。
- **在台灣，兩者用的是同一批全球數值模式。** Apple 的資料來源頁列出的模式是 NOAA、加拿大 ECCC、德國 DWD、英國 Met Office／ECMWF、日本 JMA、法國 Météo-France；測站資料只列 NOAA 與 JMA，沒有氣象署（[來源](https://developer.apple.com/weatherkit/data-source-attribution/)）。Open-Meteo 在台灣大概只用全球模式（DWD ICON、NOAA GFS、ECMWF IFS），沒有區域高解析模式；但可以指定模式，例如 ECMWF IFS 9 km（[文件](https://open-meteo.com/en/docs)）。
- **差別在後製。** Apple 可能有用測站與機器學習修正；Open-Meteo 是模式原始值內插，台灣的「現在」值是由每小時資料內插成 15 分鐘。
- **兩者都沒用到氣象署密集的測站網。** 新竹這種沿海又有地形的地方（九降風），附近測站的實測可能比兩者都準。

結論與做法：不要用猜的，量出來。後端內建比較模式：每 10 分鐘在你選的幾個氣象署測站位置，同時記錄 Apple、Open-Meteo（可多個模式）與測站實測，跑兩週後用 `npm run compare-report` 算出各來源的風速平均誤差、偏差與風向誤差，再決定預設來源。
- 實測資料：氣象署 O-A0003-001（綜觀測站，每 10 分鐘）或 O-A0001-001（自動站，每小時），需要免費的開放資料授權碼（[資料集說明](https://data.gov.tw/dataset/9178)）。

## 6. 上架與維護

**費用與限制**
- Apple WeatherKit：Apple Developer Program 每年 US$99，含每月 50 萬次查詢；超過要付費（100 萬次 US$49.99/月起）（[來源](https://developer.apple.com/weatherkit/get-started/)）。用格點快取後，同一區域的騎士共用查詢，個人使用一個月約數千次。
- Apple 規定顯示資料時要放 Apple Weather 標誌與法律聲明連結（[來源](https://developer.apple.com/documentation/weatherkitrestapi/attribution.md)）。碼表上放文字，連結放商店說明與設定頁。
- Open-Meteo 免費版只限非商業（私人或非營利、沒有訂閱或廣告），每天 1 萬次；商業方案從每月 100 萬次起，資料採 CC BY 4.0，要標示來源（[條款](https://open-meteo.com/en/terms)）。
- Connect IQ 付費 app：需要美國、加拿大、澳洲、新加坡或多數歐盟國家的法人或個體戶，加上每年 US$100；**台灣不在名單上**（[來源](https://developer.garmin.com/connect-iq/monetization/merchant-onboarding)）。所以第一版應該是免費 app，伺服器與 Apple 的成本由你負擔。

**讓它好維護的做法**
1. **先維持最簡單**：碼表直連 Open-Meteo，沒有伺服器要維護、沒有費用。代價是換資料來源要更新 app；真的要換（例如改用 Apple）時，再啟用 `backend/`。
2. **備援**：Open-Meteo 失敗時用 Garmin 內建天氣。
3. **標示來源**：Open-Meteo 資料採 CC BY 4.0，碼表上顯示「Open-Meteo」，商店說明也要寫。免費版限非商業使用，所以 app 要免費、不放廣告。
4. **隱私政策**：論壇共識是，app 把位置送到第三方服務就該寫隱私政策（[討論](https://forums.garmin.com/developer/connect-iq/f/discussion/380558/privacy-policy)）。草稿見 `docs/privacy-policy-draft.md`。
5. **當機回報**：上架後用 SDK 的 ERA 看使用者裝置上的當機紀錄，只涵蓋商店安裝、而且要等使用者同步後才會出現；論壇回報偶爾會漏（[說明](https://forums.garmin.com/developer/connect-iq/b/news-announcements/posts/exceptional-crash-logging)）。
6. **新機型**：Garmin 出新 Edge 時，要把型號加進 `manifest.xml` 再上傳，否則新機型裝不了。
7. **測試**：先側載到自己的 Edge；商店的測試版行為論壇說法不一，以自己的裝置為準。
8. **支援管道**：Garmin 論壇 Showcase 討論串 + 商店評論 + Email；建議放 GitHub 收問題。

## 7. 要在實機確認的風險

- `Activity.Info.track` 在 Edge 上的實際行為（停車時是否變羅盤方向）。
- 背景服務的實際觸發時間（第一次可能要等到 5 分鐘）。
- WeatherKit 回應欄位：依開源函式庫，`currentWeather.windSpeed`/`windGust` 是 km/h、`windDirection` 是度，方向慣例推測為「風來的方向」，拿到帳號後用真實回應確認。
- 氣象署 JSON 欄位名稱：依 2024 年新格式撰寫，拿到授權碼後用真實回應確認。
- 藍底在陽光下的可讀性、繁中字型。
- `manifest.xml` 的型號 ID（特別是 Edge 1060、550、850）要以 SDK Manager 的清單為準。
