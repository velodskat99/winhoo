import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.UserProfile;
import Toybox.WatchUi;

//! Winhoo: a full-page grid of 1, 2, 3, 5, 7 or 9 cells with a zone bar on top, on two pages.
//! Tap a cell to switch between page 1 and page 2 (page 2 can be turned off in the settings).
//! Tap the wind cell for the full wind page (the Wind Streaks page); tap again to go back.
class ZoomPageView extends WatchUi.DataField {
    private const BAR_HR = 0;
    private const BAR_POWER = 1;
    private const BAR_SPEED = 2;
    private const PAD = 6;
    private const CELLS = 9;

    private var _fonts as Array<Graphics.FontType>;
    private var _wind as WindTracker;
    private var _windCell as WindCell;
    private var _windPage as WindPage;
    private var _power as PowerAverager;
    private var _grade as GradeCalc;
    private var _laps as LapStats;
    private var _np as NpCalc;
    private var _work as WorkCalc;
    private var _timerWatch as TimerWatch;
    private var _tap as TapFilter;
    private var _di2 as Di2Reader;

    private var _speed as Float or Null = null;
    private var _avgSpeed as Float or Null = null;
    private var _avgPower as Number or Null = null;
    private var _hr as Number or Null = null;
    private var _avgHr as Number or Null = null;
    private var _cadence as Number or Null = null;
    private var _distance as Float or Null = null;
    private var _timer as Number or Null = null;
    private var _ascent as Number or Null = null;
    private var _altitude as Float or Null = null;
    private var _fSize as Number or Null = null;
    private var _rSize as Number or Null = null;
    private var _fIdx as Number or Null = null;
    private var _rIdx as Number or Null = null;
    private var _fMax as Number or Null = null;
    private var _battery as Float or Null = null;
    private var _weightG as Number or Null = null;
    private var _sunset as [Number, Number] or Null = null;
    private var _sunsetAt as Number = -1000000;

    private var _fields1 as Array<Number> = [] as Array<Number>;
    private var _fields2 as Array<Number> = [] as Array<Number>;
    private var _bar as Number = BAR_HR;
    private var _ftp as Number = 0;
    private var _windStyle as Number = 0;
    private var _zoneFill as Boolean = true;
    private var _level1 as Number = ZoomLayout.DEFAULT_LEVEL;
    private var _level2 as Number = Pages.DEFAULT_P2_LEVEL;
    private var _page as Number = 1;
    private var _windOpen as Boolean = false;
    private var _hintUntil as Number = 0;
    private var _fieldH as Number = 0;
    private var _areaTop as Number = 0;
    private var _lastCells as Array<Array<Number>> = [] as Array<Array<Number>>;
    private var _touch as Boolean = true;
    private var _screenH as Number = 470;
    private var _metricDist as Boolean = true;
    private var _metricElev as Boolean = true;
    private var _is24 as Boolean = true;
    private var _windUnit as Number = Units.UNIT_KMH;
    private var _hrZones as Array<Number> or Null = null;

    private var _fontKey as Number = -1;
    private var _cellFont as Array<Number> = [] as Array<Number>;
    // Per layout (see pageFonts): the page's label block, and the digit height of every half cell.
    private var _titles as Array<CellTitle> = [] as Array<CellTitle>;
    private var _labelH as Number = 12;
    private var _halfH as Number = 20;

    function initialize(di2 as Di2Reader) {
        DataField.initialize();
        _di2 = di2;
        _fonts = [Graphics.FONT_NUMBER_THAI_HOT, Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM,
                  Graphics.FONT_NUMBER_MILD, Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL,
                  Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        _wind = new WindTracker();
        _windCell = new WindCell();
        _windPage = new WindPage();
        _power = new PowerAverager();
        _grade = new GradeCalc();
        _laps = new LapStats();
        _np = new NpCalc();
        _work = new WorkCalc();
        _timerWatch = new TimerWatch();
        _tap = new TapFilter();

        var ds = System.getDeviceSettings();
        _touch = ds.isTouchScreen;
        _screenH = ds.screenHeight;
        loadSettings();
    }

    //! Reads the phone settings and the device's unit and clock preferences.
    function loadSettings() as Void {
        _fields1 = loadFields("field", FieldFormat.DEFAULT_FIELDS);
        _fields2 = loadFields("p2field", FieldFormat.DEFAULT_FIELDS_P2);
        _bar = prop("bar", BAR_HR, 0, 3);
        _ftp = prop("ftp", 0, 0, 2000);
        _windStyle = prop("windStyle", 0, 0, 1);
        var zoneFill = SettingsUi.read("zoneFill");
        _zoneFill = zoneFill instanceof Boolean ? zoneFill as Boolean : true;
        _level1 = prop("level", ZoomLayout.DEFAULT_LEVEL, ZoomLayout.WIND_PAGE, ZoomLayout.MAX_LEVEL);
        _level2 = prop("p2level", Pages.DEFAULT_P2_LEVEL, ZoomLayout.WIND_PAGE, Pages.OFF);

        var ds = System.getDeviceSettings();
        _metricDist = ds.distanceUnits != System.UNIT_STATUTE;
        _metricElev = ds.elevationUnits != System.UNIT_STATUTE;
        _is24 = ds.is24Hour;
        _windUnit = Units.resolve(Units.UNIT_AUTO);
        _windCell.configure(_windStyle == 1, _windUnit);
        _windPage.configure(_windUnit);
        if (Toybox has :UserProfile) {
            _hrZones = UserProfile.getHeartRateZones(UserProfile.getCurrentSport());
            _weightG = UserProfile.getProfile().weight;
        }
        _fontKey = -1;
    }

    private function loadFields(prefix as String, defaults as Array<Number>) as Array<Number> {
        var fields = [] as Array<Number>;
        for (var i = 0; i < CELLS; i++) {
            fields.add(prop(prefix + (i + 1), defaults[i], 0, FieldFormat.F_COUNT - 1));
        }
        return fields;
    }

    //! Call after loadSettings() when the settings change: page 2 closes when it is turned off, and
    //! the wind overlay closes when the current page has no wind cell any more.
    function applySettings() as Void {
        var level = Pages.levelOf(_page, _level1, _level2);
        var fields = _page == 2 ? _fields2 : _fields1;
        var next = Pages.settle(_page, _windOpen, level, Pages.hasWind(fields, level), _level2, _touch);
        if (next[0] != _page) {
            _lastCells = [] as Array<Array<Number>>;
        }
        _page = next[0];
        _windOpen = next[1];
    }

    //! The Di2 reader runs while a shown page has the Di2 battery cell.
    function needsDi2() as Boolean {
        return Pages.shows(FieldFormat.F_DI2, _fields1, _level1, _fields2, _level2, _touch);
    }

    //! Weather is needed for a wind cell or a wind page on page 1, or on page 2 when it can be reached.
    function needsWind() as Boolean {
        return Pages.hasWind(_fields1, _level1) || _level1 == ZoomLayout.WIND_PAGE
            || (Pages.twoPages(_level2, _touch)
                && (Pages.hasWind(_fields2, _level2) || _level2 == ZoomLayout.WIND_PAGE));
    }

    private function prop(key as String, fallback as Number, lo as Number, hi as Number) as Number {
        var v = SettingsUi.read(key);
        return v instanceof Number ? ZoomLayout.clamp(v as Number, lo, hi) : fallback;
    }

    function compute(info as Activity.Info) as Void {
        _wind.update(info);
        _power.add(info.currentPower);
        _grade.update(info.elapsedDistance, info.altitude, info.currentSpeed);
        _speed = info.currentSpeed;
        _avgSpeed = info.averageSpeed;
        _avgPower = info.averagePower;
        _hr = info.currentHeartRate;
        _avgHr = info.averageHeartRate;
        _cadence = info.currentCadence;
        _distance = info.elapsedDistance;
        _timer = info.timerTime;
        _ascent = info.totalAscent;
        _altitude = info.altitude;

        if (_timerWatch.wentBackwards(info.timerTime)) {
            onTimerReset();
        }
        var running = info.timerState == Activity.TIMER_STATE_ON;
        _laps.sample(info.timerTime, running, info.currentPower, info.currentHeartRate);
        _np.sample(running, info.currentPower);
        _work.sample(info.timerTime, running, info.currentPower);
        _fSize = info.frontDerailleurSize;
        _rSize = info.rearDerailleurSize;
        _fIdx = info.frontDerailleurIndex;
        _rIdx = info.rearDerailleurIndex;
        _fMax = info.frontDerailleurMax;
        _battery = System.getSystemStats().battery;

        var nowSec = Time.now().value();
        if (nowSec - _sunsetAt >= (_sunset == null ? 60 : 600)) {
            _sunsetAt = nowSec;
            var loc = info.currentLocation;
            if (loc == null) {
                loc = Sunset.storedLocation();
            }
            _sunset = Sunset.at(loc, Time.now());
        }
        _di2.tick();
    }

    //! A lap was started: the lap values restart.
    function onTimerLap() as Void {
        var info = Activity.getActivityInfo();
        _laps.lap(info == null ? null : info.timerTime);
    }

    //! The activity was saved or discarded: lap values, normalized power and work start over.
    function onTimerReset() as Void {
        _laps.reset();
        _np.reset();
        _work.reset();
    }

    //! coords: [x, y] from the ClickEvent. Returns true when the tap was ours.
    function onTapAt(coords as [Number, Number]) as Boolean {
        var h = _fieldH;
        if (!_touch || h <= 0) {
            return false;
        }
        if (!_tap.accept(System.getTimer())) {
            return true;
        }
        var y = coords[1];
        if (y >= h) {
            // Screen coordinates instead of field coordinates: assume the field sits at the bottom.
            y -= _screenH - h;
        }
        var level = Pages.levelOf(_page, _level1, _level2);
        var fields = _page == 2 ? _fields2 : _fields1;
        var idx = ZoomLayout.cellAt(_lastCells, coords[0], y);
        var hitWind = idx >= 0 && idx < fields.size() && fields[idx] == FieldFormat.F_WIND;
        var next = Pages.tap(_page, _windOpen, hitWind, level, _level2, _touch);
        _page = next[0];
        _windOpen = next[1];
        if (next[2]) {
            _hintUntil = System.getTimer() + Pages.HINT_MS;
            // The cells of the other page are not drawn yet: stale ones must not decide the next tap.
            _lastCells = [] as Array<Array<Number>>;
        }
        WatchUi.requestUpdate();
        return true;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        _fieldH = h;
        var night = getBackgroundColor() == Graphics.COLOR_BLACK;
        var fg = night ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK;
        var bg = night ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE;
        dc.setColor(fg, bg);
        dc.clear();

        var top = 0;
        var barColor = barColor();
        if (barColor != null) {
            top = h / 60 > 6 ? h / 60 : 6;
            dc.setColor(barColor, barColor);
            dc.fillRectangle(0, 0, w, top);
        }

        var now = Time.now().value();
        var app = Application.getApp() as ZoomPageApp;
        var reading = _wind.reading(app.windData, now);
        var heading = _wind.headingDeg();
        var level = Pages.levelOf(_page, _level1, _level2);
        var fields = _page == 2 ? _fields2 : _fields1;
        if (_windOpen || level == ZoomLayout.WIND_PAGE) {
            var page = _windPage.draw(dc, [0, top, w, h - top] as Array<Number>, reading, heading, now, night);
            // Drawn here for the same reason as the cells below (small VM stack).
            if (page != null) {
                BigDigits.draw(dc, page[0] as Number, page[1] as Number, page[2] as String, page[3] as Number,
                               page[4] as Number, page[5] as Number);
            }
            drawPageHint(dc, top, fg, bg);
            return;
        }

        level = ZoomLayout.levelFor(level, h - top, _screenH);
        var cells = ZoomLayout.cells(level, 0, top, w, h - top);
        var key = _page * 10000000 + level * 1000000 + w * 1000 + (h - top);
        if (key != _fontKey) {
            _fontKey = key;
            _cellFont = [-1, -1, -1, -1, -1, -1, -1, -1, -1] as Array<Number>;
            pageFonts(dc, cells, fields);
        }
        _areaTop = top;
        _lastCells = cells;

        for (var i = 0; i < cells.size(); i++) {
            var c = cells[i];
            var code = fields[i];
            var spec = null;
            if (code == FieldFormat.F_WIND) {
                spec = _windCell.draw(dc, c, reading, heading, now, c[2] >= w, night, _titles[i]);
            } else if (code != FieldFormat.F_NONE) {
                spec = drawValueCell(dc, i, code, c, fg, bg);
            }
            // Big digits are drawn from here, not from inside the cell code: the Edge VM stack is small
            // and the polygon fill must not sit under a deep call chain.
            if (spec != null) {
                BigDigits.draw(dc, spec[0] as Number, spec[1] as Number, spec[2] as String, spec[3] as Number,
                               spec[4] as Number, spec[5] as Number);
            }
        }
        drawGrid(dc, cells, w, night ? 0x555555 : 0xAAAAAA);
        drawPageHint(dc, top, fg, bg);
    }

    //! "1/2" or "2/2" in the top left corner, shown for a moment after a page switch.
    private function drawPageHint(dc as Graphics.Dc, top as Number, fg as Number, bg as Number) as Void {
        if (!Pages.twoPages(_level2, _touch) || System.getTimer() >= _hintUntil) {
            return;
        }
        var label = _page + "/2";
        var font = Graphics.FONT_SMALL;
        dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(PAD, top + PAD, dc.getTextWidthInPixels(label, font) + 2 * PAD,
                                dc.getFontHeight(font) + PAD, PAD);
        dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
        dc.drawText(2 * PAD, top + PAD + PAD / 2, font, label, Graphics.TEXT_JUSTIFY_LEFT);
    }

    //! Draws the label (and the value, when it falls back to a system font). Returns the big-digit value as
    //! [x, y, text, height, colour, hole colour] for BigDigits.draw, or null. bg: the cell background.
    private function drawValueCell(dc as Graphics.Dc, idx as Number, code as Number, c as Array<Number>,
                                   fg as Number, bg as Number) as Array or Null {
        var x = c[0];
        var y = c[1];
        var cw = c[2];
        var ch = c[3];
        // Wahoo-style: the heart-rate and power cells take their zone colour as background. The Di2 battery
        // cell turns light red at 25 % or less, whether or not zone colours are on.
        var zone = (code != FieldFormat.F_DI2 && _zoneFill)
            ? Zones.fieldZone(code, _hr, _hrZones, _power.value(), _ftp) : 0;
        var fill = code == FieldFormat.F_DI2 ? Zones.di2Fill(_di2.percent(), bg) : Zones.zoneColor(zone);
        if (fill != null) {
            dc.setColor(fill, fill);
            var r = ZoomLayout.cellFill(c, dc.getWidth(), _areaTop, dc.getHeight(), PAD);
            dc.fillRectangle(r[0], r[1], r[2], r[3]);
            fg = zone > 0 ? Zones.zoneText(zone) : Zones.textOn(fill);
            bg = fill;
        }
        dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
        _titles[idx].draw(dc, y + 2);

        var labelH = _labelH;
        var value = valueText(code);
        var margin = BigDigits.sideMargin(cw);
        var maxW = cw - 2 * margin;
        var bottom = ZoomLayout.bottomPad(ch);
        var maxH = ch - labelH - bottom;
        if (BigDigits.supports(value)) {
            // Every half cell of the page shares one height ("888.8" fits); a full row fits "888".
            // Wider values (1:47:26, 52/17) shrink to fit.
            var h = ZoomLayout.cellDigitHeight(cw >= dc.getWidth(), cw, maxH, _halfH);
            h = BigDigits.fitTo(value, h, BigDigits.innerWidth(cw));
            if (h >= BigDigits.MIN_HEIGHT) {
                return [x + cw - margin - BigDigits.width(value, h), y + ch - bottom - h, value, h, fg, bg];
            }
        }
        var fi = _cellFont[idx];
        if (fi < 0) {
            fi = pickFont(dc, FieldFormat.template(code), maxW, maxH, 0);
            _cellFont[idx] = fi;
        }
        if (dc.getTextWidthInPixels(value, _fonts[fi]) > maxW) {
            fi = pickFont(dc, value, maxW, maxH, fi + 1);
        }
        dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + cw - margin, y + ch - bottom - Graphics.getFontAscent(_fonts[fi]), _fonts[fi], value,
                    Graphics.TEXT_JUSTIFY_RIGHT);
        return null;
    }

    //! Once per layout: the page's label font (the largest that fits the normal row), its block, and the
    //! digit height all half cells share.
    private function pageFonts(dc as Graphics.Dc, cells as Array<Array<Number>>,
                               fields as Array<Number>) as Void {
        var w = dc.getWidth();
        var heights = [] as Array<Number>;
        for (var i = 0; i < ZoomLayout.LABEL_FONTS.size(); i++) {
            heights.add(Graphics.getFontHeight(ZoomLayout.LABEL_FONTS[i]));
        }
        var rowH = cells.size() > 2 ? cells[1][3] : cells[0][3];
        var largeBlock = ZoomLayout.labelBlock(ZoomLayout.LABEL_FONTS[0]);
        var idx = ZoomLayout.labelFontIndex(w, rowH, heights, largeBlock);
        _labelH = idx == 0 ? largeBlock : ZoomLayout.labelBlock(ZoomLayout.LABEL_FONTS[idx]);
        _halfH = ZoomLayout.halfDigitHeight(w, rowH, _labelH);
        _windCell.configurePage(ZoomLayout.LABEL_FONTS[idx], _labelH, _halfH);
        _titles = [] as Array<CellTitle>;
        for (var j = 0; j < cells.size(); j++) {
            var code = fields[j];
            _titles.add(new CellTitle(dc, cells[j], idx,
                FieldFormat.labelLong(code, _metricDist, _metricElev, _windUnit),
                FieldFormat.label(code, _metricDist, _metricElev, _windUnit)));
        }
    }

    //! Index into _fonts of the biggest font (from `start` down) that fits the box.
    private function pickFont(dc as Graphics.Dc, text as String, maxW as Number, maxH as Number, start as Number) as Number {
        for (var i = start; i < _fonts.size(); i++) {
            var f = _fonts[i];
            if (dc.getTextWidthInPixels(text, f) <= maxW && dc.getFontHeight(f) * 0.8 <= maxH) {
                return i;
            }
        }
        return _fonts.size() - 1;
    }

    private function valueText(code as Number) as String {
        if (code == FieldFormat.F_SPEED) {
            return FieldFormat.speed(_speed, _metricDist);
        }
        if (code == FieldFormat.F_AVG_SPEED) {
            return FieldFormat.speed(_avgSpeed, _metricDist);
        }
        if (code == FieldFormat.F_POWER3S) {
            return FieldFormat.integer(_power.value());
        }
        if (code == FieldFormat.F_AVG_POWER) {
            return FieldFormat.integer(_avgPower);
        }
        if (code == FieldFormat.F_HR) {
            return FieldFormat.integer(_hr);
        }
        if (code == FieldFormat.F_AVG_HR) {
            return FieldFormat.integer(_avgHr);
        }
        if (code == FieldFormat.F_CADENCE) {
            return FieldFormat.integer(_cadence);
        }
        if (code == FieldFormat.F_DISTANCE) {
            return FieldFormat.distance(_distance, _metricDist);
        }
        if (code == FieldFormat.F_TIMER) {
            return FieldFormat.timerText(_timer, _timer);
        }
        if (code == FieldFormat.F_ASCENT) {
            return FieldFormat.elevation(_ascent, _metricElev);
        }
        if (code == FieldFormat.F_GRADE) {
            return FieldFormat.integer(_grade.value());
        }
        if (code == FieldFormat.F_ALTITUDE) {
            return FieldFormat.elevation(_altitude, _metricElev);
        }
        if (code == FieldFormat.F_CLOCK) {
            var t = System.getClockTime();
            return FieldFormat.clock(t.hour, t.min, _is24);
        }
        if (code == FieldFormat.F_LAP_TIME) {
            return FieldFormat.timerText(_laps.timeMs(_timer), _timer);
        }
        if (code == FieldFormat.F_LAP_POWER) {
            return FieldFormat.integer(_laps.avgPower());
        }
        if (code == FieldFormat.F_LAP_HR) {
            return FieldFormat.integer(_laps.avgHr());
        }
        if (code == FieldFormat.F_NP) {
            return FieldFormat.integer(_np.value());
        }
        if (code == FieldFormat.F_WKG) {
            return FieldFormat.wkg(_power.value(), _weightG);
        }
        if (code == FieldFormat.F_WORK) {
            return FieldFormat.integer(_work.kj());
        }
        if (code == FieldFormat.F_TSS) {
            return FieldFormat.integer(Tss.score(_np.value(), _timer, _ftp));
        }
        if (code == FieldFormat.F_SUNSET) {
            var s = _sunset;
            return s == null ? FieldFormat.NO_DATA : FieldFormat.clock(s[0], s[1], _is24);
        }
        if (code == FieldFormat.F_BATTERY) {
            return FieldFormat.battery(_battery);
        }
        if (code == FieldFormat.F_DI2) {
            return FieldFormat.integer(_di2.percent());
        }
        if (code == FieldFormat.F_GEAR) {
            return FieldFormat.gear(_fSize, _rSize, _fIdx, _rIdx, _fMax);
        }
        return FieldFormat.NO_DATA;
    }

    //! Colour of the top bar, or null to hide it (no data, FTP not set, or bar off).
    private function barColor() as Number or Null {
        if (_bar == BAR_HR) {
            return Zones.zoneColor(Zones.hrZone(_hr, _hrZones));
        }
        if (_bar == BAR_POWER) {
            return Zones.zoneColor(Zones.powerZone(_power.value(), _ftp));
        }
        if (_bar == BAR_SPEED) {
            return Zones.trendColor(Zones.speedTrend(_speed, _avgSpeed));
        }
        return null;
    }

    private function drawGrid(dc as Graphics.Dc, cells as Array<Array<Number>>, w as Number, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(w >= 400 ? 2 : 1);
        for (var i = 1; i < cells.size(); i++) {
            var c = cells[i];
            var x1 = c[0] > 0 ? c[0] + PAD : c[0];
            var x2 = c[0] + c[2] < w ? c[0] + c[2] - PAD : c[0] + c[2];
            dc.drawLine(x1, c[1], x2, c[1]);
        }
        dc.setPenWidth(1);
    }
}
