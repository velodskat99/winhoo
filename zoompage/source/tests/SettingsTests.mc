import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

//! Values behind the on-device settings menu.

//! FTP picker: three wheels (hundreds, tens, ones) start on the stored value; 000 means not set.
(:test)
function ftpDigitsSplitWatts(logger as Logger) as Boolean {
    Test.assert(digitsAre(SettingChoices.ftpDigits(0), 0, 0, 0));
    Test.assert(digitsAre(SettingChoices.ftpDigits(252), 2, 5, 2));
    Test.assert(digitsAre(SettingChoices.ftpDigits(85), 0, 8, 5));
    Test.assert(digitsAre(SettingChoices.ftpDigits(-5), 0, 0, 0));
    // The phone setting allows up to 2000 W; the wheels stop at 999.
    Test.assert(digitsAre(SettingChoices.ftpDigits(1500), 9, 9, 9));
    return true;
}

//! Accepting the wheels gives the watts back exactly (1 W steps, like the phone setting).
(:test)
function ftpFromDigitsJoinsWheels(logger as Logger) as Boolean {
    Test.assertEqual(SettingChoices.ftpFromDigits([2, 5, 2]), 252);
    Test.assertEqual(SettingChoices.ftpFromDigits([0, 0, 0]), 0);
    Test.assertEqual(SettingChoices.ftpFromDigits([9, 9, 9]), 999);
    Test.assertEqual(SettingChoices.ftpFromDigits(SettingChoices.ftpDigits(287)), 287);
    return true;
}

//! Right after a sideloaded update the Edge can start the field before it adds the new settings
//! (Edge 1040 crash log, 2026-12-09: reading p2field1 threw). A missing setting falls back.
(:test)
function missingSettingFallsBack(logger as Logger) as Boolean {
    Test.assertEqual(SettingsUi.number("noSuchSetting", 7), 7);
    return true;
}

//! Saving a setting the Edge does not have yet is dropped instead of crashing the menu.
(:test)
function savingMissingSettingIsDropped(logger as Logger) as Boolean {
    SettingsUi.save("noSuchSetting", 1);
    Test.assertEqual(SettingsUi.number("noSuchSetting", 3), 3);
    return true;
}

function digitsAre(d as Array<Number>, h as Number, t as Number, o as Number) as Boolean {
    return d.size() == 3 && d[0] == h && d[1] == t && d[2] == o;
}

//! "Cells shown" menu: 1, 2, 3, 5, 7, 9 cells, then the wind page.
(:test)
function levelChoicesEndWithWindPage(logger as Logger) as Boolean {
    Test.assertEqual(SettingChoices.LEVEL_VALUES.size(), ZoomLayout.MAX_LEVEL + 1);
    Test.assertEqual(SettingChoices.LEVEL_VALUES[ZoomLayout.MAX_LEVEL], ZoomLayout.WIND_PAGE);
    Test.assertEqual(SettingChoices.indexOf(SettingChoices.LEVEL_VALUES, ZoomLayout.WIND_PAGE), 6);
    Test.assertEqual(SettingChoices.indexOf(SettingChoices.LEVEL_VALUES, 4), 3);
    Test.assertEqual(SettingChoices.indexOf(SettingChoices.LEVEL_VALUES, 9), -1);
    return true;
}

(:test)
function p2LevelChoicesEndWithOff(logger as Logger) as Boolean {
    Test.assertEqual(SettingChoices.P2_LEVEL_VALUES.size(), 8);
    Test.assertEqual(SettingChoices.P2_LEVEL_VALUES[7], Pages.OFF);
    Test.assertEqual(SettingChoices.indexOf(SettingChoices.P2_LEVEL_VALUES, ZoomLayout.WIND_PAGE), 6);
    return true;
}

(:test)
function fieldKeysForBothPages(logger as Logger) as Boolean {
    Test.assertEqual(SettingChoices.fieldKey(1, 3), "field3");
    Test.assertEqual(SettingChoices.fieldKey(2, 9), "p2field9");
    var k = SettingChoices.parseFieldKey("p2field3") as [Number, Number];
    Test.assert(k[0] == 2 && k[1] == 3);
    k = SettingChoices.parseFieldKey("field9") as [Number, Number];
    Test.assert(k[0] == 1 && k[1] == 9);
    Test.assert(SettingChoices.parseFieldKey("level") == null);
    Test.assert(SettingChoices.parseFieldKey("p2level") == null);
    return true;
}

(:test)
function fieldDefaultsForBothPages(logger as Logger) as Boolean {
    Test.assertEqual(SettingChoices.defaultField(1, 1), FieldFormat.F_POWER3S);
    Test.assertEqual(SettingChoices.defaultField(1, 8), FieldFormat.F_WIND);
    Test.assertEqual(SettingChoices.defaultField(2, 1), FieldFormat.F_TIMER);
    Test.assertEqual(SettingChoices.defaultField(2, 5), FieldFormat.F_TSS);
    Test.assertEqual(SettingChoices.defaultField(2, 6), FieldFormat.F_WORK);
    Test.assertEqual(SettingChoices.defaultField(2, 7), FieldFormat.F_DI2);
    Test.assertEqual(SettingChoices.defaultField(2, 9), FieldFormat.F_CLOCK);
    return true;
}

(:test)
function di2FollowsBatteryInMenu(logger as Logger) as Boolean {
    var all = FieldFormat.FIELD_ORDER;
    var i = SettingChoices.indexOf(all, FieldFormat.F_BATTERY);
    Test.assertEqual(all[i + 1], FieldFormat.F_DI2);
    return true;
}

(:test)
function forgetDi2ShowsOnlyWhenRemembered(logger as Logger) as Boolean {
    var saved = Application.Storage.getValue("di2");
    Application.Storage.setValue("di2", 12345);
    var shown = new SettingsMenu().findItemById("di2forget");
    Application.Storage.deleteValue("di2");
    var absent = new SettingsMenu().findItemById("di2forget");
    if (saved != null) {
        Application.Storage.setValue("di2", saved);
    }
    Test.assert(shown >= 0);
    Test.assertEqual(absent, -1);
    return true;
}
