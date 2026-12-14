# Extra memory-probe patch (scratch copy only): force HR 172 and 3 s power 200 with FTP 200 into the
# zone-fill call, so the HR and power cells are filled (zone 4) and the cellFill path runs every frame.
# usage: python3 -I patch_zone.py <copy>/zoompage
import sys
path = sys.argv[1] + "/source/ZoomPageView.mc"
old = "Zones.fieldZone(code, _hr, _hrZones, _power.value(), _ftp)"
new = "Zones.fieldZone(code, 172, [100, 130, 150, 165, 180, 195], 200, 200)"
text = open(path, encoding="utf-8").read()
if text.count(old) != 1:
    sys.exit("expected 1 match, found %d" % text.count(old))
open(path, "w", encoding="utf-8").write(text.replace(old, new))
print("zone patch applied")
