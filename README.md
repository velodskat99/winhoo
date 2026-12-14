# Winhoo

Winhoo is a data field for Garmin Edge bike computers. It fills the screen with your ride numbers in large digits, over two pages, and includes a wind cell that shows how the wind blows relative to your riding direction. Tap the wind cell to open a full-screen wind page. Wind data comes from Open-Meteo, requested by the Edge itself through your phone's connection: no API key and no server of our own. Both apps can also show Garmin's own weather when there is no Open-Meteo reading yet or that reading is too old.

This repository contains two Connect IQ data fields:

| Data field | Folder | What it is |
|---|---|---|
| **Winhoo** | `zoompage/` | The multi-cell, two-page data field with a tap-to-open wind page. This is the main app. |
| **Wind Streaks** | `datafield/` | A data field that shows the wind relative to your heading, with animated streaks in the background. |

Both use the wind code in `shared/`.

![Default page 1 (illustrative render)](docs/images/default-page-1.png)
![Default page 2 (illustrative render)](docs/images/default-page-2.png)

*Illustrative renders of the default pages on an Edge 1040 field, drawn with a box renderer. They are approximations, not simulator or device screenshots.*

## Features

- **Two pages.** Each page has its own cell count and its own field for every cell. On touch Edges, a tap anywhere except the wind cell switches page; a "1/2" or "2/2" box shows for about 2 seconds. Page 2 can be turned off.
- **Layouts of 1, 2, 3, 5, 7 or 9 cells**, or a full-screen wind page. The cell count comes from the settings only; tapping does not change it. The configured count is an upper limit: if the data field is short, the renderer automatically shows fewer cells.
- **25 fields, plus a blank cell**, for every cell:
  - Live: speed, power (3 s), heart rate, cadence, grade, gear, wind
  - Averages: avg speed, avg power, avg HR
  - Lap: lap time, lap power, lap HR
  - Training: normalized power (NP), power to weight (W/kg), work (kJ), training stress (TSS)
  - Time and distance: timer, distance, time (clock), sunset, ascent, altitude
  - Other: Edge battery, Di2 battery
- **Zone colouring.** The heart-rate cell and the 3 s power cell are filled with their zone colour (on by default). Heart-rate zones come from your Garmin user profile; power zones are computed from the FTP you set (below 55 %, 55 to below 75, 75 to below 90, 90 to below 105, and 105 % of FTP or more). The lower bound of zones 2 to 5 is inclusive; zone 5 starts at exactly 105 % of FTP.

  | Zone | Fill colour | Text |
  |---|---|---|
  | 1 | grey `0xAAAAAA` | black or white by contrast |
  | 2 | blue `0x378ADD` | always white |
  | 3 | bright green `0x4CD964` | black or white by contrast |
  | 4 | amber `0xFFB000` | black or white by contrast |
  | 5 | deep red `0xB00020` | black or white by contrast |

  Zone 2 is the one exception: it keeps the original blue and uses white text, a deliberate choice.
- **Top bar.** An optional bar at the top showing heart-rate zones, power zones, or speed compared with your average. It can be turned off.
- **Wind cell and wind page.** The cell shows an arrow (pointing the way the wind blows, with your heading as up) and the headwind/tailwind or crosswind component. Before you start moving it shows the wind speed with a small "N" for north. Tap it to open the wind page: blue streak background, headwind/tailwind/crosswind, gusts, data source and age. Tap anywhere to close it. The wind cell style can be "Simple" or "Blue streaks background".
- **Di2 battery over Bluetooth.** The Di2 battery cell reads the standard Bluetooth battery service of your Shimano Di2 directly, about every 30 minutes. At 25 % or less the whole cell is filled red.
- **TSS, kJ and NP** are calculated by the data field itself, because Connect IQ cannot read Garmin's own values. They can differ slightly from Garmin's built-in fields. TSS uses the FTP you enter in Winhoo's settings.
- **Languages:** English and Traditional Chinese UI. Cell labels are short English capitals in both.
- **Supported models:** Edge 540, 840, 1040, 550, 850, 1050 and 1060. The Edge 540 and 550 have no touch screen, so they only have page 1.

## Default layouts

Cell 1 is the full-width top cell. Cells 2 to 9 fill rows of two: 2 and 3, 4 and 5, 6 and 7, 8 and 9. The default page 1 shows 7 cells; page 2 shows 9.

### Page 1: 7 cells

| Cell | Position | Field |
|---|---|---|
| 1 | top, full width | Power (3 s) |
| 2 | row 2, left | Lap power |
| 3 | row 2, right | Lap time |
| 4 | row 3, left | Heart rate |
| 5 | row 3, right | Cadence |
| 6 | row 4, left | Gear |
| 7 | row 4, right | Speed |

Cells 8 and 9 are set to Wind and Distance but only appear if you change the page 1 layout to 9 cells.

### Page 2: 9 cells

| Cell | Position | Field |
|---|---|---|
| 1 | top, full width | Timer (ride time) |
| 2 | row 2, left | Distance |
| 3 | row 2, right | Ascent |
| 4 | row 3, left | Normalized power |
| 5 | row 3, right | Training stress (TSS) |
| 6 | row 4, left | Work (kJ) |
| 7 | row 4, right | Di2 battery |
| 8 | row 5, left | Wind |
| 9 | row 5, right | Time (clock) |

## Settings

The phone lists every setting. The Edge menu has the same settings in the same order, with these exceptions: Page 2 is hidden on the non-touch Edge 540 and 550, and "Forget Di2" appears on the Edge only. Names are shown as on the phone; the Edge menu uses shorter titles (for example "Cell 1: top" on the Edge versus "Page 1 · Cell 1 (top, full width)" on the phone). The table is a guide, not the exact wording on either screen.

| Setting | What it does | Options | Default |
|---|---|---|---|
| FTP (W) (phone: "FTP in watts (for power zones)") | Your FTP, used for power zones and TSS. Set it to match the FTP on your Edge. | 0 to 2000 W (on the Edge: three digit wheels, up to 999). 0 means not set. | Not set |
| Top bar (phone: "Top bar (zone indicator)") | What the bar at the top shows. | Heart-rate zones, Power zones, Speed vs average, Off | Heart-rate zones |
| Zone colours (phone: "Zone colours for heart-rate and power cells") | Fill the heart-rate and 3 s power cells with the zone colour. | On, Off | On |
| Page 1 > Layout (cells) (phone: "Page 1 layout (number of cells)") | Number of cells on page 1. | 1 cell, 2 cells (stacked), 3 cells, 5 cells, 7 cells, 9 cells, Wind page (full screen) | 7 cells |
| Page 1 > Cell 1 to Cell 9 | The field shown in each of the 9 cells (cells beyond the layout's cell count are not shown). | The 25 fields or Blank | See default layout |
| Page 2 > Layout (cells) (phone: "Page 2 layout (number of cells, touch Edges only)") | Number of cells on page 2. | Same as page 1, plus Off (no page 2) | 9 cells |
| Page 2 > Cell 1 to Cell 9 | The field shown in each of the 9 cells (cells beyond the layout's cell count are not shown). | The 25 fields or Blank | See default layout |
| Wind cell style | Look of the wind cell. | Simple, Blue streaks background | Simple |
| Forget Di2 | Clears the Di2 the field has remembered. Only on the Edge, and only shown once a Di2 has been remembered. | Action | n/a |

Page 2 does not appear on the Edge 540 and 550 (no touch screen).

**Opening the settings**

- **On the Edge** (works for sideloaded apps too): in the settings of the data field. The Edge menu is also reached by long-pressing the data field on the data screen.
- **In Garmin Connect or the Connect IQ phone app:** the same settings appear there, but only for apps installed from the Connect IQ store. A sideloaded `.prg` has no settings on the phone; use the on-device menu.

## Installation

### Prebuilt release

There is no prebuilt release and no Connect IQ store listing yet. For now you have to build the `.prg` yourself (see [Building from source](#building-from-source)) and sideload it.

### Sideload to your Edge

1. Build `zoompage/bin/Winhoo-<model>.prg` for your Edge model.
2. Connect the Edge to your computer with a USB cable. The Edge must be switched on.
   - The Edge 540, 840, 1040 and later connect as MTP devices. On a Mac, Finder cannot see them; use an MTP tool such as [OpenMTP](https://openmtp.ganeshrvel.com) (quit Garmin Express first). On Windows, File Explorer shows the Edge.
3. Copy the `.prg` into the `GARMIN/APPS` folder on the Edge.
4. Unplug the cable. The Edge installs the app by itself; it then appears under the Connect IQ category.
5. On the Edge: choose an activity profile, then Data Screens, add a data screen, pick a layout with 1 field, and choose Winhoo from the Connect IQ category.
6. To update later, copy the new file with the same name again.

If the field only shows the Connect IQ icon after installing, restart the Edge.

## Building from source

### Prerequisites

- JDK 17 or newer
- Connect IQ SDK 9.x, installed with the Connect IQ SDK Manager, together with the device files for the Edge models you want to build (SDK Manager > Devices)
- A developer key of your own (below)

### Developer key

Connect IQ apps must be signed. Generate your own key with the process Garmin documents:

```bash
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
```

Never commit the key. `developer_key.*` is listed in `.gitignore`. Keep a backup: store updates must be signed with the same key.

### Build scripts

The scripts in `tools/` read the SDK location from `$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg` (the macOS location) and use `developer_key.der` in the repository root. Set `KEY` to the absolute path of a key elsewhere (the scripts `cd` into the app folder, so a relative path will not be found). They can be run from any directory.

```bash
KEY=/absolute/path/to/developer_key.der tools/build-all.sh   # Winhoo, all 7 models
KEY=/absolute/path/to/developer_key.der tools/build-all.sh datafield  # Wind Streaks
```

`build-all.sh` builds with warnings on and writes `<app>/bin/<Name>-<model>.prg` (for example `zoompage/bin/Winhoo-edge1040.prg`). It prints one line per model and exits 0 only if every model prints BUILD SUCCESSFUL with no warning lines; otherwise the exit code is non-zero. `tools/test.sh [zoompage|datafield]` builds the unit tests, restarts the simulator, runs them, and succeeds only if the output has a line starting with `PASSED` (see below).

The scripts are written for macOS; on Linux or Windows, use the `monkeyc` commands below. The commands in this README use Bash syntax; on Windows use Git Bash or WSL, or translate them.

### Build one model by hand

```bash
SDK="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/<your-sdk-folder>"
cd zoompage
mkdir -p bin
"$SDK/bin/monkeyc" -f monkey.jungle -d edge1040 -o bin/Winhoo-edge1040.prg -y ../developer_key.der
```

For Wind Streaks, run the same command in `datafield/` with `-o bin/WindStreaks.prg`. Valid device names are `edge540`, `edge840`, `edge1040`, `edge550`, `edge850`, `edge1050` and `edge1060`.

### Run in the simulator

Start the simulator (`"$SDK/bin/ConnectIQ.app"` on macOS), then:

```bash
cd zoompage
"$SDK/bin/monkeydo" "$PWD/bin/Winhoo-edge1040.prg" edge1040
```

The simulator only loads `.prg` files from inside the project folder. To see wind data, use Settings > Set Position, start Simulation > Activity Data, and trigger Simulation > Background Events > Temporal Event. The simulator has no Bluetooth, so the Di2 battery cell stays "n/a" there.

### Unit tests

```bash
cd zoompage
mkdir -p bin
"$SDK/bin/monkeyc" -f monkey.jungle -d edge1040 -o bin/WinhooTest.prg -y ../developer_key.der --unit-test
"$SDK/bin/monkeydo" "$PWD/bin/WinhooTest.prg" edge1040 -t
```

`monkeydo -t` exits with code 1 even when every test passes. Look for `PASSED` in the output instead. (`tools/test.sh` does this check for you.) The shared wind tests run together with the app's tests.

## Repository layout

```
zoompage/    Winhoo data field (Monkey C)
datafield/   Wind Streaks data field (Monkey C)
shared/      Wind code used by both apps (Open-Meteo, wind maths, wind vane, streaks) and its tests
tools/       Build, test, memory, simulator and screenshot helper scripts; see tools/README.md
docs/        Design notes and plans, images
backend/     Shelved Cloudflare Worker experiment, not used by the apps
di2probe/    A throw-away test field used to check that the Di2 battery can be read over Bluetooth
```

Folder and class names `zoompage/` and `ZoomPage*` are historical working names. The documents in `docs/` named `wahoowind-*` were written before the app was renamed to Winhoo and use the old name.

## Known caveats

- Behaviour was checked in the Connect IQ simulator; not everything has been verified on a real device. The newest label layout in particular still needs on-bike verification.
- The Di2 battery cell shows "n/a" in the simulator (no Bluetooth). On a real Edge, whether the Di2's Bluetooth address stays the same during a ride is not confirmed; if it changes, later re-reads fail and the number stays at the last value.
- The Di2 cell remembers the first Di2 it reads, but only if a usable serial number can be read and a code derived from it (the code is stored, not the serial number itself); otherwise the Di2 is selected again each ride. Wake your own Di2 by shifting, away from other bikes, the first time. Use "Forget Di2" after changing bikes or the Bluetooth unit. It cannot read while the E-TUBE app is connected to the Di2.
- The Edge 1030 Plus is not supported. Older documents in `docs/` still mention it.
- The Edge 540 and 550 have no touch screen, so they only have page 1 (set it to the wind page to see the wind page).
- Open-Meteo wind data is requested every 5 minutes by a background service and needs the Edge to be connected to your phone. Winhoo only schedules that fetch when a page that can be reached is configured to show wind (a wind cell or the wind page). Before the first Open-Meteo reading, or when it is too old, Garmin's own weather is shown if available; "Waiting for wind data" appears only when neither source has data. A reading is marked stale when it is more than 30 minutes old (or the background service flags it as stale) and is then shown greyed; a reading older than 90 minutes is no longer used.
- TSS, kJ and NP are the field's own calculation and can differ from Garmin's. If the field is loaded in the middle of a ride, kJ and NP start from that moment, so TSS reads low.
- The default layouts were updated recently. Already-installed apps keep their stored settings; only the defaults changed.

## Documentation

- `docs/development-notes.zh-TW.md`: the development log, in Traditional Chinese. It covers settings, the field list, Di2, sideloading, memory figures and test results.
- `docs/*-design.md` and `docs/*-plan.md`: design notes and implementation plans. Many are in Traditional Chinese; some plans are in English.
- `tools/README.md`: the helper scripts (Traditional Chinese).

## License

Winhoo is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE). You may use, copy and modify it for personal and other non-commercial purposes. Commercial use by others is not permitted.

This is a source-available licence, not an OSI-approved open source licence.

This is a hobby project shared for free. It makes no profit and comes with no warranty.

Author: Cheng Kevin Chu (GitHub: velodskat99).

## Credits and third-party

- **[Open-Meteo](https://open-meteo.com)** provides the weather data (`api.open-meteo.com/v1/forecast`: wind speed, direction and gusts at 10 m). The free API is for non-commercial use and the data is licensed CC BY 4.0. Each request carries your coordinates, rounded to 0.01 degrees, plus the requested wind variables (speed, direction and gusts, in km/h). There is no account and no other rider data is sent; there is no other server.
- **Barlow Condensed** by The Barlow Project Authors, under the SIL Open Font License 1.1. The large digits are polygons generated from `tools/fonts/BarlowCondensed-Bold.ttf` with `tools/GenDigits.java`. The licence is in `tools/fonts/Barlow-OFL.txt`.
- **Garmin Connect IQ SDK** is used to build the apps and is subject to Garmin's own terms.

## Disclaimer and trademarks

Not affiliated with, endorsed by, or sponsored by Garmin or Wahoo Fitness. Garmin, Edge, Connect IQ, Shimano, Di2, TrainingPeaks, TSS, NP and all other names are trademarks of their respective owners and are used only to describe compatibility.

Use at your own risk. Do not rely on this software for safety. Keep your eyes on the road.
