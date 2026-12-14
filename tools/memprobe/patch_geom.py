# COPY=geom EXTRA=patch_geom.py tools/memprobe/run.sh edge1040
# run.sh applies patch.py first. Keep page 1 at nine cells and use page 2 for seven.
import sys
from pathlib import Path

path = (Path(sys.argv[1]) / "source/ZoomPageView.mc").resolve()
if path == Path(__file__).resolve().parents[2] / "zoompage/source/ZoomPageView.mc":
    sys.exit("expected a scratch copy")
source = path.read_text(encoding="utf-8")


def patch(old, new):
    global source
    count = source.count(old)
    if count != 1:
        sys.exit(f"{path.name}: expected one match for {old!r}, found {count}")
    source = source.replace(old, new)


patch("        _level1 = 6;\n        _level2 = 6;", "        _level1 = 6;\n        _level2 = 5;")
anchor = "    private var _probeStep as Number = 0;"
patch(anchor, anchor + """
    private var _geomIdx as Number = 0;
    private var _geomKeys as Array<Number> = [0, 0] as Array<Number>;""")

# Capture the selected index in pageFonts. The older view only stores the font.
old = "        _labelFont = ZoomLayout.LABEL_FONTS[ZoomLayout.labelFontIndex(rowH, heights)];"
if old in source:
    patch(old, """        _geomIdx = ZoomLayout.labelFontIndex(rowH, heights);
        _labelFont = ZoomLayout.LABEL_FONTS[_geomIdx];""")
    call = "            pageFonts(level, w, h - top);"
    bottom = "4"
else:
    anchor = "        _halfH = ZoomLayout.halfDigitHeight(w, rowH, _labelH);"
    patch(anchor, "        _geomIdx = idx;\n" + anchor)
    call = "            pageFonts(dc, cells, fields);"
    bottom = "ZoomLayout.bottomPad(firstH)" if "ZoomLayout.bottomPad(ch)" in source else "4"

patch(call, call + """
            if (_geomKeys[_page - 1] != key) {
                _geomKeys[_page - 1] = key;
                var rowH = cells.size() > 2 ? cells[1][3] : cells[0][3];
                var firstH = cells[0][3];
                var full = ZoomLayout.digitHeight(true, w, firstH - _labelH - """ + bottom + """);
                System.println("GEOM w=" + w + " h=" + h + " level=" + level + " rowH=" + rowH
                    + " labelFontH=" + Graphics.getFontHeight(ZoomLayout.LABEL_FONTS[_geomIdx])
                    + " labelBlock=" + _labelH + " halfDigit=" + _halfH + " fullRowDigit=" + full
                    + " labelFontIndex=" + _geomIdx);
            }""")
path.write_text(source, encoding="utf-8")
print("GEOM patch applied", path)
