import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

//! Di2 battery: serial code, candidate adverts, pick order and the stored code.
//! Helpers are plain functions, not (:test): the runner calls every (:test) function as a test.

function sameList(a as Array<Number>, b as Array<Number>) as Boolean {
    if (a.size() != b.size()) {
        return false;
    }
    for (var i = 0; i < a.size(); i++) {
        if (a[i] != b[i]) {
            return false;
        }
    }
    return true;
}

(:test)
function di2HashMatchesFnvVectors(logger as Logger) as Boolean {
    Test.assertEqual(Di2Id.fnv1a([]b), -2128831035);                                   // 0x811c9dc5
    Test.assertEqual(Di2Id.fnv1a([0x61]b), -468965076);                                // "a" 0xe40c292c
    Test.assertEqual(Di2Id.fnv1a([0x66, 0x6f, 0x6f, 0x62, 0x61, 0x72]b), -1080231576); // "foobar" 0xbf9cf968
    return true;
}

(:test)
function di2CodeDropsTrailingZeros(logger as Logger) as Boolean {
    var sn = [0x53, 0x4e, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38]b;            // "SN12345678"
    Test.assertEqual(Di2Id.code(sn), -237104356);                                     // 0xf1de131c
    Test.assertEqual(Di2Id.code([0x53, 0x4e, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38, 0x00, 0x00]b),
                     -237104356);
    Test.assertEqual(Di2Id.code([0x31, 0x32, 0x33, 0x34]b), -37477635);               // "1234" 0xfdc422fd: 4 bytes is enough
    return true;
}

(:test)
function di2UnusableSerials(logger as Logger) as Boolean {
    Test.assert(Di2Id.code(null) == null);
    Test.assert(Di2Id.code([]b) == null);
    Test.assert(Di2Id.code([0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30]b) == null); // "00000000"
    Test.assert(Di2Id.code([0x00, 0x00, 0x00, 0x00, 0x00]b) == null);
    Test.assert(Di2Id.code([0x41, 0x42, 0x43, 0x00, 0x00, 0x00]b) == null);            // 3 bytes once the zeros go
    // 11 letters and digits, like the user's Di2 (made-up value)
    Test.assert(Di2Id.code([0x4b, 0x37, 0x32, 0x41, 0x30, 0x39, 0x31, 0x34, 0x42, 0x35, 0x58]b) != null);
    return true;
}

(:test)
function di2CandidateNeedsShimanoAndNoSensor(logger as Logger) as Boolean {
    Test.assert(Di2Pick.isCandidate([0x044A], 1152, false));         // the user's Di2: appearance 1152, no services
    Test.assert(Di2Pick.isCandidate([0x0059, 0x044A], 0, false));
    Test.assert(!Di2Pick.isCandidate([0x0059], 1152, false));        // not Shimano
    Test.assert(!Di2Pick.isCandidate([] as Array<Number>, 1152, false));
    for (var a = 1153; a <= 1157; a++) {                             // cycling computer, speed, cadence, power, speed+cadence
        Test.assert(!Di2Pick.isCandidate([0x044A], a, false));
    }
    Test.assert(Di2Pick.isCandidate([0x044A], 1158, false));
    Test.assert(!Di2Pick.isCandidate([0x044A], 1152, true));         // lists service 1816 or 1818
    return true;
}

(:test)
function di2FirstPickNeedsStrengthAndLead(logger as Logger) as Boolean {
    var none = [] as Array<Number>;
    Test.assert(sameList(Di2Pick.order([-62], false), [0]));         // alone: only the -80 dBm floor
    Test.assert(sameList(Di2Pick.order([-80], false), [0]));
    Test.assert(sameList(Di2Pick.order([-81], false), none));
    Test.assert(sameList(Di2Pick.order([-75, -60, -66], false), [1])); // 6 dB ahead of the next
    Test.assert(sameList(Di2Pick.order([-65, -60], false), none));     // only 5 dB ahead
    Test.assert(sameList(Di2Pick.order(none, false), none));
    return true;
}

(:test)
function di2LearnedTriesStrongestFirst(logger as Logger) as Boolean {
    Test.assert(sameList(Di2Pick.order([-85, -60, -91, -62], true), [1, 3, 0])); // >= -90 dBm, no lead needed
    Test.assert(sameList(Di2Pick.order([-90], true), [0]));
    Test.assert(sameList(Di2Pick.order([-91], true), [] as Array<Number>));
    return true;
}

(:test)
function di2StoreReadsOnlyNumbers(logger as Logger) as Boolean {
    var saved = Application.Storage.getValue("di2");
    var s = new Di2Store();
    var wrote = s.save(-237104356);
    var back = s.load();
    Application.Storage.setValue("di2", "nope");
    var text = s.load();
    s.clear();
    var gone = s.load();
    if (saved != null) {
        Application.Storage.setValue("di2", saved);
    }
    Test.assert(wrote);
    Test.assertEqual(back, -237104356);
    Test.assert(text == null);                                       // not a Number: nothing remembered
    Test.assert(gone == null);
    return true;
}

(:test)
function di2BuildForgetClearsStore(logger as Logger) as Boolean {
    var saved = Application.Storage.getValue("di2");
    Application.Storage.setValue("di2", 12345);
    var known = Di2Build.learned();
    Di2Build.forget();
    var after = Di2Build.learned();
    if (saved != null) {
        Application.Storage.setValue("di2", saved);
    }
    Test.assert(known);
    Test.assert(!after);
    return true;
}

(:test)
function di2LevelIsByteZero(logger as Logger) as Boolean {
    Test.assertEqual(Di2Id.level([0x46]b), 70);             // the probe's reading: 0x46 = 70 %
    Test.assertEqual(Di2Id.level([0x46, 0x01]b), 70);
    Test.assert(Di2Id.level(new [0]b) == null);
    Test.assert(Di2Id.level(null) == null);                 // a failed read passes null (BleDelegate docs)
    return true;
}
