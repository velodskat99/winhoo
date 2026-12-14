import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

(:test)
function hexWritesEveryByte(logger as Logger) as Boolean {
    Test.assertEqual(ProbeFmt.hex([0x00, 0x0f, 0xa5, 0xff]b), "000fa5ff");
    Test.assertEqual(ProbeFmt.hex([]b), "-");
    Test.assertEqual(ProbeFmt.hex(null), "-");
    return true;
}

(:test)
function textKeepsOnlyPrintableBytes(logger as Logger) as Boolean {
    Test.assertEqual(ProbeFmt.text([0x52, 0x44, 0x2d, 0x00, 0x7f, 0x41]b), "RD-..A");
    Test.assertEqual(ProbeFmt.text(null), "");
    return true;
}

(:test)
function shimanoNamesAreCandidates(logger as Logger) as Boolean {
    Test.assertEqual(ProbeFmt.looksShimano("RD-R8150 1A2B", ""), true);
    Test.assertEqual(ProbeFmt.looksShimano("rdr9250", ""), true);
    Test.assertEqual(ProbeFmt.looksShimano("EW-WU111", ""), true);
    Test.assertEqual(ProbeFmt.looksShimano("SHIMANO", ""), true);
    Test.assertEqual(ProbeFmt.looksShimano("My Di2", ""), true);
    return true;
}

(:test)
function shimanoTextInAdvertIsCandidate(logger as Logger) as Boolean {
    // A 128-bit UUID spelled from "SHIMANO_BLE" sits byte-reversed in the raw advert.
    Test.assertEqual(ProbeFmt.looksShimano(null, "..ELB_ONAMIHS...."), true);
    Test.assertEqual(ProbeFmt.looksShimano(null, "xxSHIMANOxx"), true);
    return true;
}

(:test)
function otherDevicesAreNotCandidates(logger as Logger) as Boolean {
    Test.assertEqual(ProbeFmt.looksShimano(null, ""), false);
    Test.assertEqual(ProbeFmt.looksShimano("Forerunner 965", "...."), false);
    Test.assertEqual(ProbeFmt.looksShimano("HRM-Pro:123456", ""), false);
    Test.assertEqual(ProbeFmt.looksShimano("Bird", ""), false);
    Test.assertEqual(ProbeFmt.looksShimano("NEWS", ""), false);
    return true;
}

(:test)
function shimanoMakerIsCandidate(logger as Logger) as Boolean {
    // 0x044a is SHIMANO INC. in the Bluetooth SIG company list. On the Edge the Di2 advertised it
    // with no name, so the name checks never fired.
    Test.assertEqual(ProbeFmt.madeByShimano([0x044a]), true);
    Test.assertEqual(ProbeFmt.madeByShimano([0x004c, 0x044a]), true);
    Test.assertEqual(ProbeFmt.madeByShimano([0x004c]), false);
    Test.assertEqual(ProbeFmt.madeByShimano([] as Array<Number>), false);
    return true;
}

(:test)
function onlyStandardProfilesAreRegistered(logger as Logger) as Boolean {
    // On the Edge 1040 the guessed Shimano service (no characteristics) came back with status 254
    // and the system then stopped the field. Only Battery and Device Information are registered.
    var p = ProbeSetup.profiles();
    Test.assertEqual(p.size(), 2);
    var first = p[0][:uuid] as BluetoothLowEnergy.Uuid;
    var second = p[1][:uuid] as BluetoothLowEnergy.Uuid;
    Test.assertMessage(first.equals(ProbeSetup.sig("180f")), "first profile is Battery 180f");
    Test.assertMessage(second.equals(ProbeSetup.sig("180a")), "second profile is Device Information 180a");
    for (var i = 0; i < p.size(); i++) {
        var chars = p[i][:characteristics] as Array;
        Test.assertMessage(chars.size() > 0, "profile " + i + " has characteristics");
    }
    return true;
}

(:test)
function unnamedShimanoAdvertIsCandidate(logger as Logger) as Boolean {
    // The Di2 advert recorded on the Edge: no name, appearance "cycling", Shimano manufacturer data.
    var di2 = ProbeFmt.text([0x03, 0x19, 0x80, 0x04, 0x02, 0x01, 0x06, 0x05, 0xff, 0x4a, 0x04, 0x10, 0x00]b);
    Test.assertEqual(ProbeFmt.isCandidate(null, di2, [0x044a]), true);
    Test.assertEqual(ProbeFmt.isCandidate("RD-R8150", "", [] as Array<Number>), true);
    Test.assertEqual(ProbeFmt.isCandidate("KICKR CORE", ".......&.", [] as Array<Number>), false);
    Test.assertEqual(ProbeFmt.isCandidate(null, "..L.....", [0x004c]), false);
    return true;
}

(:test)
function hash16MatchesFnv1aFolded(logger as Logger) as Boolean {
    // FNV-1a 32 of "" is 811c9dc5 and of "a" e40c292c (published vectors), folded to 16 bits.
    Test.assertEqual(ProbeFmt.hash16([]b), 0x1cd9);
    Test.assertEqual(ProbeFmt.hash16([0x61]b), 0xcd20);
    return true;
}

(:test)
function identitySummaryHidesTheValue(logger as Logger) as Boolean {
    // "SN12345678": the log line must not carry the serial itself.
    var s = ProbeFmt.idSummary([0x53, 0x4e, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38]b);
    Test.assertEqual(s, "len=10 h=e2c2 kind=alnum same=0");
    Test.assertMessage(s.find("12345678") == null, "serial digits are not in the summary");
    return true;
}

(:test)
function identitySummaryFlagsPlaceholders(logger as Logger) as Boolean {
    Test.assertEqual(ProbeFmt.idSummary([0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30]b), "len=8 h=7216 kind=digits same=1");
    Test.assertEqual(ProbeFmt.idSummary([]b), "len=0 h=1cd9 kind=empty same=0");
    Test.assertEqual(ProbeFmt.idSummary(null), "len=0 h=1cd9 kind=empty same=0");
    Test.assertEqual(ProbeFmt.idSummary([0x31, 0x32, 0x00, 0x00]b), "len=4 h=4b94 kind=digits same=0 nul=2");
    Test.assertEqual(ProbeFmt.idSummary([0x01, 0x02, 0xff]b), "len=3 h=5ae0 kind=binary same=0");
    return true;
}

(:test)
function deviceInfoAsksForSerialAndSystemId(logger as Logger) as Boolean {
    // v2 registered five Device Information characteristics without trouble, and the Di2 only had
    // 2a29 and 2a26 of them. v3 keeps five: those two, serial number, system ID and PnP ID.
    var chars = ProbeSetup.profiles()[1][:characteristics] as Array;
    Test.assertMessage(chars.size() <= 5, "at most five characteristics, like v2");
    var wanted = ["2a29", "2a26", "2a25", "2a23", "2a50"];
    for (var w = 0; w < wanted.size(); w++) {
        var found = false;
        for (var i = 0; i < chars.size(); i++) {
            var c = chars[i] as Dictionary;
            found = found || (c[:uuid] as BluetoothLowEnergy.Uuid).equals(ProbeSetup.sig(wanted[w]));
        }
        Test.assertMessage(found, "180a asks for " + wanted[w]);
    }
    return true;
}

(:test)
function identityCharacteristicsAreFlagged(logger as Logger) as Boolean {
    Test.assertEqual(ProbeSetup.isIdentity(ProbeSetup.sig("2a25")), true);
    Test.assertEqual(ProbeSetup.isIdentity(ProbeSetup.sig("2a23")), true);
    Test.assertEqual(ProbeSetup.isIdentity(ProbeSetup.sig("2a19")), false);
    Test.assertEqual(ProbeSetup.isIdentity(ProbeSetup.sig("2a26")), false);
    Test.assertEqual(ProbeSetup.isIdentity(ProbeSetup.sig("2a50")), false);
    return true;
}
