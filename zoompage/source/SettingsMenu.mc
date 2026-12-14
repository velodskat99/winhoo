import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Values behind the on-device settings (pure, unit-tested).
module SettingChoices {
    //! "Cells shown" menu order: 1, 2, 3, 5, 7, 9 cells, then the wind page.
    const LEVEL_VALUES = [1, 2, 3, 4, 5, 6, 0] as Array<Number>;

    //! Page 2 "cells" menu order: the cell counts, then the wind page, then off.
    const P2_LEVEL_VALUES = [1, 2, 3, 4, 5, 6, 0, 7] as Array<Number>;

    //! Settings key of a cell: "field3" on page 1, "p2field3" on page 2.
    function fieldKey(page as Number, cell as Number) as String {
        return (page == 2 ? "p2field" : "field") + cell;
    }

    //! [page, cell] for "field1".."field9" and "p2field1".."p2field9"; null for any other key.
    function parseFieldKey(key as String) as [Number, Number] or Null {
        var page = 1;
        var rest = key;
        if (key.find("p2field") == 0) {
            page = 2;
            rest = key.substring(2, key.length()) as String;
        }
        if (rest.length() != 6 || rest.find("field") != 0) {
            return null;
        }
        var cell = (rest.substring(5, 6) as String).toNumber();
        if (cell == null || cell < 1 || cell > 9) {
            return null;
        }
        return [page, cell];
    }

    //! The default field code of a cell (the properties.xml default).
    function defaultField(page as Number, cell as Number) as Number {
        var d = page == 2 ? FieldFormat.DEFAULT_FIELDS_P2 : FieldFormat.DEFAULT_FIELDS;
        return d[cell - 1];
    }

    //! The FTP picker's three wheels (hundreds, tens, ones) for a stored value; 000 means not set.
    function ftpDigits(watts as Number) as Array<Number> {
        var w = ZoomLayout.clamp(watts, 0, 999);
        return [w / 100, w / 10 % 10, w % 10];
    }

    function ftpFromDigits(d as Array) as Number {
        return (d[0] as Number) * 100 + (d[1] as Number) * 10 + (d[2] as Number);
    }

    function indexOf(values as Array<Number>, v as Number) as Number {
        for (var i = 0; i < values.size(); i++) {
            if (values[i] == v) {
                return i;
            }
        }
        return -1;
    }
}

//! Reading, writing and labelling the settings. The keys and values are the same as the phone
//! settings (resources/settings), so either place can change them.
module SettingsUi {
    function text(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    //! A stored setting, or null when the Edge does not have the key yet: right after a sideloaded
    //! update the field can start before the Edge adds the new settings (Edge 1040, 2026-12-09).
    function read(key as String) as Application.Properties.ValueType or Null {
        try {
            return Application.Properties.getValue(key);
        } catch (e instanceof Application.Properties.InvalidKeyException) {
            return null;
        }
    }

    function number(key as String, fallback as Number) as Number {
        var v = read(key);
        return v instanceof Number ? v as Number : fallback;
    }

    //! Saves a value and lets the running field pick it up at once. A key the Edge does not have yet
    //! (see read) is dropped.
    function save(key as String, value as Number or Boolean) as Void {
        try {
            Application.Properties.setValue(key, value);
        } catch (e instanceof Application.Properties.InvalidKeyException) {
            return;
        }
        Application.getApp().onSettingsChanged();
    }

    //! [labels, values] for a list setting.
    function choices(key as String) as Array<Array> {
        if (SettingChoices.parseFieldKey(key) != null) {
            var names = [Rez.Strings.FSpeed, Rez.Strings.FAvgSpeed, Rez.Strings.FPower, Rez.Strings.FAvgPower,
                         Rez.Strings.FHr, Rez.Strings.FAvgHr, Rez.Strings.FCadence, Rez.Strings.FDistance,
                         Rez.Strings.FTimer, Rez.Strings.FAscent, Rez.Strings.FGrade, Rez.Strings.FAltitude,
                         Rez.Strings.FClock, Rez.Strings.FWind, Rez.Strings.FNone, Rez.Strings.FLapTime,
                         Rez.Strings.FLapPower, Rez.Strings.FLapHr, Rez.Strings.FNp, Rez.Strings.FWkg,
                         Rez.Strings.FSunset, Rez.Strings.FBattery, Rez.Strings.FGear,
                         Rez.Strings.FWork, Rez.Strings.FTss, Rez.Strings.FDi2];
            var order = FieldFormat.FIELD_ORDER;
            var labels = [] as Array<ResourceId>;
            for (var i = 0; i < order.size(); i++) {
                labels.add(names[order[i]]);
            }
            return [labels, order];
        }
        if (key.equals("p2level")) {
            return [[Rez.Strings.Level1, Rez.Strings.Level2, Rez.Strings.Level3, Rez.Strings.Level4,
                     Rez.Strings.Level5, Rez.Strings.Level6, Rez.Strings.LevelWind, Rez.Strings.LevelOff],
                    SettingChoices.P2_LEVEL_VALUES];
        }
        if (key.equals("level")) {
            return [[Rez.Strings.Level1, Rez.Strings.Level2, Rez.Strings.Level3, Rez.Strings.Level4,
                     Rez.Strings.Level5, Rez.Strings.Level6, Rez.Strings.LevelWind], SettingChoices.LEVEL_VALUES];
        }
        if (key.equals("bar")) {
            return [[Rez.Strings.BarHr, Rez.Strings.BarPower, Rez.Strings.BarSpeed, Rez.Strings.BarOff], [0, 1, 2, 3]];
        }
        return [[Rez.Strings.WindSimple, Rez.Strings.WindStreaks], [0, 1]];
    }

    //! Current value of a list setting (the properties.xml default when unset).
    function current(key as String) as Number {
        var f = SettingChoices.parseFieldKey(key);
        if (f != null) {
            return number(key, SettingChoices.defaultField(f[0], f[1]));
        }
        if (key.equals("p2level")) {
            return number(key, Pages.DEFAULT_P2_LEVEL);
        }
        return number(key, key.equals("level") ? ZoomLayout.DEFAULT_LEVEL : 0);
    }

    //! Label of a page's cell-count setting: 5 cells, wind page or off.
    function pageLevelLabel(page as Number) as String {
        var level = current(page == 2 ? "p2level" : "level");
        var id = Rez.Strings.Level1;
        if (level == Pages.OFF) {
            id = Rez.Strings.LevelOff;
        } else if (level == ZoomLayout.WIND_PAGE) {
            id = Rez.Strings.LevelWind;
        } else {
            var levels = [Rez.Strings.Level1, Rez.Strings.Level2, Rez.Strings.Level3, Rez.Strings.Level4,
                          Rez.Strings.Level5, Rez.Strings.Level6] as Array<ResourceId>;
            id = levels[ZoomLayout.clamp(level - 1, 0, 5)];
        }
        return text(id);
    }

    function choiceLabel(key as String) as String {
        var c = choices(key);
        var i = SettingChoices.indexOf(c[1] as Array<Number>, current(key));
        return i < 0 ? "" : text((c[0] as Array<ResourceId>)[i]);
    }

    function ftpText(watts as Number) as String {
        return watts <= 0 ? text(Rez.Strings.FtpUnset) : watts.toString() + " W";
    }

    //! Pushes the list for a setting; picking an entry saves it and updates `parent`'s sub-label.
    function openChoices(key as String, parent as WatchUi.MenuItem) as Void {
        var c = choices(key);
        var labels = c[0] as Array<ResourceId>;
        var values = c[1] as Array<Number>;
        var menu = new WatchUi.Menu2({:title => parent.getLabel()});
        for (var i = 0; i < labels.size(); i++) {
            menu.addItem(new WatchUi.MenuItem(text(labels[i]), null, values[i], null));
        }
        var at = SettingChoices.indexOf(values, current(key));
        if (at >= 0) {
            menu.setFocus(at);
        }
        WatchUi.pushView(menu, new ChoiceDelegate(key, parent), WatchUi.SLIDE_LEFT);
    }
}

//! On-device settings, opened from the Edge's activity menu (AppBase.getSettingsView). Same items as
//! the phone settings, which only appear for apps installed from the Connect IQ store; this menu
//! also works for a sideloaded .prg. Titles use the short Menu* strings where the phone's long ones
//! would be cut off on the Edge screen.
class SettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => SettingsUi.text(Rez.Strings.AppName)});
        // Same order as the phone settings: FTP, top bar, zone colours, page 1, page 2, wind cell style.
        addItem(new WatchUi.MenuItem(SettingsUi.text(Rez.Strings.MenuFtp), SettingsUi.ftpText(SettingsUi.number("ftp", 0)), "ftp", null));
        listItem(Rez.Strings.MenuBar, "bar");
        var fill = SettingsUi.read("zoneFill");
        addItem(new WatchUi.ToggleMenuItem(SettingsUi.text(Rez.Strings.MenuZoneFill), null, "zoneFill",
                                           fill instanceof Boolean ? fill as Boolean : true, null));
        pageItem(Rez.Strings.MenuPage1, "page1", 1);
        if (System.getDeviceSettings().isTouchScreen) {
            pageItem(Rez.Strings.MenuPage2, "page2", 2);
        }
        listItem(Rez.Strings.SetWindStyle, "windStyle");
        if (Di2Build.learned()) {
            addItem(new WatchUi.MenuItem(SettingsUi.text(Rez.Strings.MenuForgetDi2), null, "di2forget", null));
        }
    }

    private function pageItem(title as ResourceId, key as String, page as Number) as Void {
        addItem(new WatchUi.MenuItem(SettingsUi.text(title), SettingsUi.pageLevelLabel(page), key, null));
    }

    private function listItem(title as ResourceId, key as String) as Void {
        addItem(new WatchUi.MenuItem(SettingsUi.text(title), SettingsUi.choiceLabel(key), key, null));
    }
}

class SettingsDelegate extends WatchUi.Menu2InputDelegate {
    private var _menu as WatchUi.Menu2;

    function initialize(menu as WatchUi.Menu2) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var key = item.getId() as String;
        if (item instanceof WatchUi.ToggleMenuItem) {
            SettingsUi.save(key, item.isEnabled());
        } else if (key.equals("page1") || key.equals("page2")) {
            var page = key.equals("page2") ? 2 : 1;
            WatchUi.pushView(new PageMenu(page), new PageMenuDelegate(page, item), WatchUi.SLIDE_LEFT);
        } else if (key.equals("ftp")) {
            WatchUi.pushView(new FtpPicker(), new FtpPickerDelegate(item), WatchUi.SLIDE_LEFT);
        } else if (key.equals("di2forget")) {
            // No confirmation: a mistaken tap only means the Di2 is learned again.
            (Application.getApp() as ZoomPageApp).forgetDi2();
            _menu.deleteItem(_menu.findItemById("di2forget"));
            WatchUi.requestUpdate();
        } else {
            SettingsUi.openChoices(key, item);
        }
    }
}

//! One page's settings: its layout (cell count), then its nine cells in screen order.
class PageMenu extends WatchUi.Menu2 {
    function initialize(page as Number) {
        Menu2.initialize({:title => SettingsUi.text(page == 2 ? Rez.Strings.MenuPage2 : Rez.Strings.MenuPage1)});
        // Short titles with the cell's place ("Cell 2: row 2 L"); the page is the menu title.
        var titles = [Rez.Strings.MenuCell1, Rez.Strings.MenuCell2, Rez.Strings.MenuCell3, Rez.Strings.MenuCell4,
                      Rez.Strings.MenuCell5, Rez.Strings.MenuCell6, Rez.Strings.MenuCell7, Rez.Strings.MenuCell8,
                      Rez.Strings.MenuCell9] as Array<ResourceId>;
        listItem(Rez.Strings.MenuLevel, page == 2 ? "p2level" : "level");
        for (var i = 0; i < titles.size(); i++) {
            listItem(titles[i], SettingChoices.fieldKey(page, i + 1));
        }
    }

    private function listItem(title as ResourceId, key as String) as Void {
        addItem(new WatchUi.MenuItem(SettingsUi.text(title), SettingsUi.choiceLabel(key), key, null));
    }
}

//! Opens the choice list of the selected item; going back updates the top menu's page sub-label.
class PageMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _page as Number;
    private var _parent as WatchUi.MenuItem;

    function initialize(page as Number, parent as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _page = page;
        _parent = parent;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        SettingsUi.openChoices(item.getId() as String, item);
    }

    function onBack() as Void {
        _parent.setSubLabel(SettingsUi.pageLevelLabel(_page));
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

//! Saves the picked entry of a list setting and goes back to the settings menu.
class ChoiceDelegate extends WatchUi.Menu2InputDelegate {
    private var _key as String;
    private var _parent as WatchUi.MenuItem;

    function initialize(key as String, parent as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _key = key;
        _parent = parent;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        SettingsUi.save(_key, item.getId() as Number);
        _parent.setSubLabel(item.getLabel());
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

//! One wheel of the FTP picker: the digits 0-9.
class DigitFactory extends WatchUi.PickerFactory {
    function initialize() {
        PickerFactory.initialize();
    }

    function getSize() as Number {
        return 10;
    }

    function getValue(index as Number) as Object or Null {
        return index;
    }

    function getDrawable(index as Number, selected as Boolean) as WatchUi.Drawable or Null {
        return new WatchUi.Text({:text => index.toString(), :color => Graphics.COLOR_WHITE,
                                 :font => Graphics.FONT_NUMBER_MILD, :locX => WatchUi.LAYOUT_HALIGN_CENTER,
                                 :locY => WatchUi.LAYOUT_VALIGN_CENTER});
    }
}

//! FTP in watts on three wheels (hundreds, tens, ones), starting at the stored value; 000 clears it.
//! A few taps reach any value, where one 5 W list took 40 taps from "not set" to 250 W. White on
//! black, like the SDK picker sample, so it reads the same on every Edge theme.
class FtpPicker extends WatchUi.Picker {
    function initialize() {
        var title = new WatchUi.Text({:text => SettingsUi.text(Rez.Strings.MenuFtp), :color => Graphics.COLOR_WHITE,
                                      :font => Graphics.FONT_SMALL, :locX => WatchUi.LAYOUT_HALIGN_CENTER,
                                      :locY => WatchUi.LAYOUT_VALIGN_BOTTOM});
        Picker.initialize({:title => title, :pattern => [new DigitFactory(), new DigitFactory(), new DigitFactory()],
                           :defaults => SettingChoices.ftpDigits(SettingsUi.number("ftp", 0))});
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        Picker.onUpdate(dc);
    }
}

class FtpPickerDelegate extends WatchUi.PickerDelegate {
    private var _item as WatchUi.MenuItem;

    function initialize(item as WatchUi.MenuItem) {
        PickerDelegate.initialize();
        _item = item;
    }

    function onCancel() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    function onAccept(values as Array) as Boolean {
        var watts = SettingChoices.ftpFromDigits(values);
        SettingsUi.save("ftp", watts);
        _item.setSubLabel(SettingsUi.ftpText(watts));
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
