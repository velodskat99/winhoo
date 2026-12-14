# Patch a scratch copy of zoompage/ into the Task 12 memory probe (never the real project).
# usage: python3 -I patch.py <copy>/zoompage
# - both pages at 9 cells, page 1 with its default wind cell, page 2 with its defaults
# - successive onUpdate calls cycle page 1 -> page 2 -> wind page
# - a demo wind reading and heading so the wind cell and wind page draw their full vane and streaks
# - prints "MEMPEAK used / total tag" whenever the peak grows; BigDigits.fill samples inside the polygon loop
import sys

root = sys.argv[1]


def patch(rel, old, new, count=1):
    path = root + "/source/" + rel
    text = open(path, encoding="utf-8").read()
    if text.count(old) != count:
        sys.exit("%s: expected %d match(es) of %r, found %d" % (rel, count, old[:60], text.count(old)))
    open(path, "w", encoding="utf-8").write(text.replace(old, new))


patch("BigDigits.mc", "import Toybox.Lang;\n", "import Toybox.Lang;\nimport Toybox.System;\n")
patch("BigDigits.mc", "module BigDigits {\n", "module BigDigits {\n    var memPeak as Number = 0;\n")
patch("BigDigits.mc", "            dc.fillPolygon(pts);\n",
      "            var u = System.getSystemStats().usedMemory;\n"
      "            if (u > memPeak) {\n                memPeak = u;\n            }\n"
      "            dc.fillPolygon(pts);\n")

V = "ZoomPageView.mc"
patch(V, "        _level2 = prop(\"p2level\", Pages.DEFAULT_P2_LEVEL, ZoomLayout.WIND_PAGE, Pages.OFF);\n",
      "        _level2 = prop(\"p2level\", Pages.DEFAULT_P2_LEVEL, ZoomLayout.WIND_PAGE, Pages.OFF);\n"
      "        _level1 = 6;\n        _level2 = 6;\n"
      "        _fields1 = FieldFormat.DEFAULT_FIELDS;\n        _fields2 = FieldFormat.DEFAULT_FIELDS_P2;\n")
patch(V, "    function onUpdate(dc as Graphics.Dc) as Void {\n",
      "    private var _probeStep as Number = 0;\n"
      "    private var _probePeak as Number = 0;\n"
      "    private function probe(tag as String) as Void {\n"
      "        var s = System.getSystemStats();\n"
      "        var u = s.usedMemory > BigDigits.memPeak ? s.usedMemory : BigDigits.memPeak;\n"
      "        if (u > _probePeak) {\n"
      "            _probePeak = u;\n"
      "            System.println(\"MEMPEAK \" + u + \" / \" + s.totalMemory + \" \" + tag);\n"
      "        }\n"
      "    }\n\n"
      "    function onUpdate(dc as Graphics.Dc) as Void {\n"
      "        _probeStep = (_probeStep + 1) % 3;\n"
      "        _page = _probeStep == 1 ? 2 : 1;\n"
      "        _windOpen = _probeStep == 2;\n")
patch(V, "        var reading = _wind.reading(app.windData, now);\n        var heading = _wind.headingDeg();\n",
      "        var reading = _wind.reading(app.windData, now);\n"
      "        if (reading == null) {\n"
      "            reading = new WindReading(\"open-meteo\", now - 180, 60, 18.0, 32.0, \"Open-Meteo\", false);\n"
      "        }\n"
      "        var heading = _wind.headingDeg();\n"
      "        if (heading == null) {\n            heading = 30.0;\n        }\n")
patch(V, "            drawPageHint(dc, top, fg, bg);\n            return;\n",
      "            probe(\"windpage \" + w + \"x\" + h);\n            drawPageHint(dc, top, fg, bg);\n            return;\n")
patch(V, "        drawGrid(dc, cells, w, night ? 0x555555 : 0xAAAAAA);\n        drawPageHint(dc, top, fg, bg);\n    }\n",
      "        drawGrid(dc, cells, w, night ? 0x555555 : 0xAAAAAA);\n"
      "        probe(\"page\" + _page + \" \" + w + \"x\" + h);\n"
      "        drawPageHint(dc, top, fg, bg);\n    }\n")
print("patched", root)
