import Toybox.Application;
import Toybox.Lang;

//! Di2 battery helpers that make no Bluetooth calls, so they can be unit-tested.

//! Serial number -> the code that is remembered. The serial itself is never stored, logged or sent.
module Di2Id {
    //! 32-bit FNV-1a hash of the bytes, as a signed Number.
    function fnv1a(bytes as ByteArray) as Number {
        var h = -2128831035;                            // offset basis 0x811c9dc5
        for (var i = 0; i < bytes.size(); i++) {
            h = (h ^ bytes[i]) * 16777619;              // FNV prime; Number arithmetic wraps at 32 bits
        }
        return h;
    }

    //! The code for a serial, or null when the serial can't tell Di2s apart: missing, fewer than
    //! 4 bytes once trailing zero bytes are dropped, or the same byte repeated.
    function code(serial as ByteArray or Null) as Number or Null {
        if (serial == null) {
            return null;
        }
        var n = serial.size();
        while (n > 0 && serial[n - 1] == 0) {
            n--;
        }
        if (n < 4) {
            return null;
        }
        for (var i = 1; i < n; i++) {
            if (serial[i] != serial[0]) {
                return fnv1a(serial.slice(0, n));
            }
        }
        return null;
    }

    //! The battery level from a battery level (2A19) read: byte 0, or null when the read failed (the
    //! value is then null) or returned no bytes.
    function level(value as ByteArray or Null) as Number or Null {
        if (value == null || value.size() == 0) {
            return null;
        }
        return value[0];
    }
}

//! Which adverts may be a Di2, and which devices to connect to.
module Di2Pick {
    const SHIMANO = 0x044A;                             // Bluetooth SIG company id

    //! True for an advert that may be a Di2: Shimano's company id, and not a cycling computer or
    //! sensor (appearance 1153-1157, or service 1816/1818 listed).
    function isCandidate(companyIds as Array<Number>, appearance as Number, sensorService as Boolean) as Boolean {
        if (sensorService || (appearance >= 1153 && appearance <= 1157)) {
            return false;
        }
        return companyIds.indexOf(SHIMANO) >= 0;
    }

    //! Indexes of all the devices, strongest average RSSI first; ties keep index order.
    function byStrength(avgs as Array<Number>) as Array<Number> {
        var idx = [] as Array<Number>;
        for (var i = 0; i < avgs.size(); i++) {         // insertion sort
            idx.add(i);
            for (var j = idx.size() - 1; j > 0 && avgs[idx[j - 1]] < avgs[idx[j]]; j--) {
                var t = idx[j];
                idx[j] = idx[j - 1];
                idx[j - 1] = t;
            }
        }
        return idx;
    }

    //! Indexes of the devices to try, strongest average RSSI first. Always the start of byStrength().
    //! learned (a code is remembered): every device at -90 dBm or better.
    //! Not learned: only the strongest, if it is at -80 dBm or better and alone or 6 dB ahead.
    function order(avgs as Array<Number>, learned as Boolean) as Array<Number> {
        var idx = byStrength(avgs);
        var out = [] as Array<Number>;
        if (learned) {
            for (var k = 0; k < idx.size() && avgs[idx[k]] >= -90; k++) {
                out.add(idx[k]);
            }
        } else if (idx.size() > 0 && avgs[idx[0]] >= -80
                   && (idx.size() == 1 || avgs[idx[0]] - avgs[idx[1]] >= 6)) {
            out.add(idx[0]);
        }
        return out;
    }
}

//! The remembered code, under storage key "di2". Foreground only.
class Di2Store {
    function initialize() {
    }

    //! The remembered code, or null when nothing (or anything but a Number) is stored.
    function load() as Number or Null {
        var v = Application.Storage.getValue("di2");
        return v instanceof Number ? v as Number : null;
    }

    //! Remembers the code. False when the write fails (for example, storage full).
    function save(code as Number) as Boolean {
        try {
            Application.Storage.setValue("di2", code);
        } catch (e) {
            return false;
        }
        return true;
    }

    //! Forgets the code.
    function clear() as Void {
        Application.Storage.deleteValue("di2");
    }
}
