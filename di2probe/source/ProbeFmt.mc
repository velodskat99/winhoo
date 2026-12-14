import Toybox.Lang;

//! Text helpers for the probe's log lines.
module ProbeFmt {
    //! Two lower-case hex digits per byte, or "-" when there are no bytes.
    function hex(bytes as ByteArray or Null) as String {
        if (bytes == null || bytes.size() == 0) {
            return "-";
        }
        var s = "";
        for (var i = 0; i < bytes.size(); i++) {
            s += bytes[i].format("%02x");
        }
        return s;
    }

    //! Printable ASCII bytes as they are and every other byte as ".", so names inside adverts show.
    function text(bytes as ByteArray or Null) as String {
        if (bytes == null) {
            return "";
        }
        var s = "";
        for (var i = 0; i < bytes.size(); i++) {
            var b = bytes[i];
            s += (b >= 0x20 && b < 0x7f) ? b.toChar().toString() : ".";
        }
        return s;
    }

    //! True when the advertised name or the advert's text looks like a Shimano part. A 128-bit UUID
    //! spelled from "SHIMANO_BLE" would sit byte-reversed in the advert, hence "ONAMIHS".
    function looksShimano(name as String or Null, advertText as String) as Boolean {
        if (advertText.find("SHIMANO") != null || advertText.find("ONAMIHS") != null) {
            return true;
        }
        if (name == null) {
            return false;
        }
        var up = name.toUpper();
        return up.find("SHIMANO") != null || up.find("DI2") != null || up.find("RD") == 0 || up.find("EW-") == 0;
    }

    //! Shimano's Bluetooth SIG company ID (SHIMANO INC.). The Di2 advertised it with no name.
    const SHIMANO_COMPANY = 0x044a;

    //! True when one of the advert's manufacturer data blocks carries Shimano's Bluetooth company ID.
    function madeByShimano(companies as Array<Number>) as Boolean {
        return companies.indexOf(SHIMANO_COMPANY) >= 0;
    }

    //! A device worth connecting to: a Shimano-looking name or advert text, or Shimano's company ID.
    function isCandidate(name as String or Null, advertText as String, companies as Array<Number>) as Boolean {
        return looksShimano(name, advertText) || madeByShimano(companies);
    }

    //! FNV-1a (32-bit) over the bytes, folded to 16 bits: enough to tell two reads apart in the log,
    //! too short to give the value back.
    function hash16(bytes as ByteArray) as Number {
        var h = 2166136261l;
        for (var i = 0; i < bytes.size(); i++) {
            h = ((h ^ bytes[i]) * 16777619l) & 4294967295l;
        }
        return (((h >> 16) ^ (h & 65535l)) & 65535l).toNumber();
    }

    //! A log line for a serial number or system ID that does not show the value: its length, hash16,
    //! the kind of characters (empty, digits, alnum, text or binary), whether every character is the
    //! same (a placeholder such as "00000000"), and how many trailing zero bytes were left off first.
    function idSummary(bytes as ByteArray or Null) as String {
        var b = bytes == null ? []b : bytes;
        var n = b.size();
        while (n > 0 && b[n - 1] == 0) {
            n -= 1;
        }
        var digits = n > 0;
        var alnum = n > 0;
        var text = n > 0;
        var same = n >= 2;
        for (var i = 0; i < n; i++) {
            var c = b[i];
            var digit = c >= 0x30 && c <= 0x39;
            var letter = (c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a);
            digits = digits && digit;
            alnum = alnum && (digit || letter);
            text = text && c >= 0x20 && c < 0x7f;
            same = same && c == b[0];
        }
        var kind = n == 0 ? "empty" : (digits ? "digits" : (alnum ? "alnum" : (text ? "text" : "binary")));
        var s = "len=" + b.size() + " h=" + hash16(b).format("%04x") + " kind=" + kind + " same=" + (same ? 1 : 0);
        return n < b.size() ? s + " nul=" + (b.size() - n) : s;
    }
}
