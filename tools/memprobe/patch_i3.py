# Extra memory-probe patch for the final review's I3 (scratch copy only): force the blue-streak wind cell
# (windStyle 1) and print usedMemory after each settings menu level is pushed (top, page menu, choice list).
# usage: python3 -I patch_i3.py <copy>/zoompage
import sys

root = sys.argv[1] + "/source/"


def patch(rel, old, new):
    path = root + rel
    text = open(path, encoding="utf-8").read()
    if text.count(old) != 1:
        sys.exit("%s: expected 1 match of %r, found %d" % (rel, old[:60], text.count(old)))
    open(path, "w", encoding="utf-8").write(text.replace(old, new))


MEM = '        System.println("MENUMEM %s " + System.getSystemStats().usedMemory + " / " + System.getSystemStats().totalMemory);\n'
patch("ZoomPageView.mc", '_windStyle = prop("windStyle", 0, 0, 1);', "_windStyle = 1;")
patch("SettingsMenu.mc",
      "        WatchUi.pushView(menu, new ChoiceDelegate(key, parent), WatchUi.SLIDE_LEFT);\n",
      "        WatchUi.pushView(menu, new ChoiceDelegate(key, parent), WatchUi.SLIDE_LEFT);\n" + MEM % "choices")
patch("SettingsMenu.mc",
      "            WatchUi.pushView(new PageMenu(page), new PageMenuDelegate(page, item), WatchUi.SLIDE_LEFT);\n",
      "            WatchUi.pushView(new PageMenu(page), new PageMenuDelegate(page, item), WatchUi.SLIDE_LEFT);\n"
      + "    " + MEM % "pagemenu")
patch("SettingsMenu.mc",
      '        listItem(Rez.Strings.SetWindStyle, "windStyle");\n',
      '        listItem(Rez.Strings.SetWindStyle, "windStyle");\n' + MEM % "top")
print("I3 patch applied")
