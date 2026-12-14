# Di2 battery plan, final verification: after patch.py, puts a Di2 battery cell in page 1 cell 5 of the
# memory-probe copy (never the real project), so getInitialView starts the Di2 reader.
# usage: python3 -I patch_di2.py <copy>/zoompage
import sys

root = sys.argv[1]
path = root + "/source/ZoomPageView.mc"
old = "        _fields2 = FieldFormat.DEFAULT_FIELDS_P2;\n"
text = open(path, encoding="utf-8").read()
if text.count(old) != 1:
    sys.exit("ZoomPageView.mc: expected 1 match of %r, found %d" % (old, text.count(old)))
new = old + "        _fields1 = FieldFormat.DEFAULT_FIELDS.slice(0, null);\n        _fields1[4] = FieldFormat.F_DI2;\n"
open(path, "w", encoding="utf-8").write(text.replace(old, new))
print("patched di2 cell", root)
