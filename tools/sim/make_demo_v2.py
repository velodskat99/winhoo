"""Screenshot copies of Winhoo (v2 and later) with fixed demo values; the real project is never changed.

usage: [KEY=<key.der>] make_demo_v2.py <project dir> <work dir> <variant> <device> [<device> ...]
Each variant gets its own app id (fresh storage, so the property defaults below are what it starts
with), demo strings for every field except the wind cell, a fixed wind reading, and optionally a fixed
heading (the "moving" look) and fixed zone inputs. The prgs go to <project>/zoompage/bin/demo2-<variant>-<device>.prg
because the simulator only loads apps from inside the project folder.
"""
import os
import shutil
import subprocess
import sys
import uuid

VARIANTS = {
    # name: page-1 level, page-2 level, property overrides, heading, reading age (s), zone demo
    "p57": dict(level=4, p2=5, props={}, heading=False, age=180, zone=False),
    "p57m": dict(level=4, p2=5, props={}, heading=True, age=180, zone=False),
    "p99": dict(level=6, p2=6, props={}, heading=True, age=180, zone=False),
    "zs": dict(level=4, p2=5, props={"field5": 2, "ftp": 200}, heading=True, age=7200, zone=True),
    # Start states, so no tap is needed: page 2, the wind page, and the "n/2" hint kept on screen.
    "p57h": dict(level=4, p2=5, props={}, heading=False, age=180, zone=False, hint=True),
    "p57h2": dict(level=4, p2=5, props={}, heading=False, age=180, zone=False, hint=True, page=2),
    "p57mw": dict(level=4, p2=5, props={}, heading=True, age=180, zone=False, wind=True),
    "p99p2": dict(level=6, p2=6, props={}, heading=True, age=180, zone=False, page=2),
}
DEMO = {0: "36.8", 1: "29.4", 2: "245", 3: "198", 4: "152", 5: "141", 6: "91", 7: "53.0", 8: "1:47:26",
        9: "638", 10: "-5", 11: "127", 12: "13:58", 15: "12:34", 16: "238", 17: "149", 18: "231",
        19: "3.4", 20: "17:08", 21: "87", 22: "52/13"}

proj, work, name, devices = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
v = VARIANTS[name]
sdk = open(os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")).read().strip()


def patch(path, old, new):
    s = open(path, encoding="utf-8").read()
    if s.count(old) != 1:
        raise SystemExit("anchor not found once in " + path + ": " + old[:70])
    open(path, "w", encoding="utf-8").write(s.replace(old, new, 1))


d = os.path.join(work, "demo2-" + name)
shutil.rmtree(d, ignore_errors=True)
shutil.copytree(os.path.join(proj, "shared"), os.path.join(d, "shared"))
shutil.copytree(os.path.join(proj, "zoompage"), os.path.join(d, "zoompage"), ignore=shutil.ignore_patterns("bin"))
z = os.path.join(d, "zoompage")
src = os.path.join(z, "source")
patch(os.path.join(z, "manifest.xml"), "9d821db5-339f-4d01-b389-2a240063fa79",
      str(uuid.uuid5(uuid.NAMESPACE_URL, "wahoowind-v2-demo-" + name)))
for lang in ("resources", "resources-zht"):
    patch(os.path.join(z, lang, "strings", "strings.xml"), '<string id="AppName">Winhoo</string>',
          '<string id="AppName">WW ' + name + '</string>')
props = os.path.join(z, "resources", "settings", "properties.xml")
patch(props, '<property id="level" type="number">5</property>', '<property id="level" type="number">%d</property>' % v["level"])
patch(props, '<property id="p2level" type="number">6</property>', '<property id="p2level" type="number">%d</property>' % v["p2"])
for key, val in v["props"].items():
    s = open(props, encoding="utf-8").read()
    start = s.index('<property id="%s" type="number">' % key)
    end = s.index("</property>", start) + len("</property>")
    s = s[:start] + '<property id="%s" type="number">%d</property>' % (key, val) + s[end:]
    open(props, "w", encoding="utf-8").write(s)
demo = dict(DEMO)
if v["zone"]:
    demo[4], demo[2] = "172", "200"
entries = ", ".join('%d => "%s"' % (k, t) for k, t in sorted(demo.items()))
zv = os.path.join(src, "ZoomPageView.mc")
patch(zv, "    private function valueText(code as Number) as String {\n",
      "    private function valueText(code as Number) as String {\n"
      "        var demo = {" + entries + "} as Dictionary<Number, String>;\n"
      "        if (demo.hasKey(code)) {\n            return demo[code] as String;\n        }\n")
wt = os.path.join(d, "shared", "WindTracker.mc")
patch(wt, "        return WindState.pick(WindState.parsePayload(windData), _garmin, nowSec);\n",
      "        return new WindReading(\"open-meteo\", nowSec - %d, 60, 18.0, 32.0, \"Open-Meteo\", false);\n" % v["age"])
if v["heading"]:
    patch(wt, "        return _heading.headingDeg();\n", "        return 30.0;\n")
if v["zone"]:
    patch(zv, "Zones.fieldZone(code, _hr, _hrZones, _power.value(), _ftp)",
          "Zones.fieldZone(code, 172, [100, 130, 150, 165, 180, 195] as Array<Number>, 200, 200)")
if v.get("page") == 2:
    patch(zv, "    private var _page as Number = 1;\n", "    private var _page as Number = 2;\n")
if v.get("wind"):
    patch(zv, "    private var _windOpen as Boolean = false;\n", "    private var _windOpen as Boolean = true;\n")
if v.get("hint"):
    patch(zv, "    private var _hintUntil as Number = 0;\n", "    private var _hintUntil as Number = 2000000000;\n")
for dev in devices:
    out = os.path.join(proj, "zoompage", "bin", "demo2-%s-%s.prg" % (name, dev))
    r = subprocess.run([os.path.join(sdk, "bin", "monkeyc"), "-f", os.path.join(z, "monkey.jungle"), "-d", dev,
                        "-o", out, "-y", os.environ.get("KEY", os.path.join(proj, "developer_key.der"))], capture_output=True, text=True)
    ok = "BUILD SUCCESSFUL" in r.stdout
    print(name, dev, "OK" if ok else "FAILED")
    if not ok:
        print("\n".join(l for l in (r.stdout + r.stderr).splitlines() if "ERROR" in l)[:1500])
