import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;

//! Reads the Di2 battery over Bluetooth: the app's only BleDelegate. It registers two profiles, hands
//! scan results and callbacks to Di2Flow (which decides everything) and runs the commands the flow
//! queues. It never bonds, writes or subscribes to notifications.
//! Created in getInitialView, so the background process and the unit-test run never touch Bluetooth,
//! and Bluetooth starts only on the first sync(true).
class Di2Reader extends BluetoothLowEnergy.BleDelegate {
    const BATCH_LIMIT = 60;                     // scan results handled per callback, as in the probe

    private var _flow as Di2Flow;
    private var _started as Boolean;            // setDelegate done
    private var _reg as Number;                 // profile being registered: 0 none, 1 battery, 2 device information
    private var _device as BluetoothLowEnergy.Device or Null;
    private var _linked as Boolean;             // _device has reported CONNECTED
    private var _stale as Number;               // DISCONNECTED callbacks still due for devices dropped while linked
    private var _batSvc as BluetoothLowEnergy.Uuid;
    private var _batChr as BluetoothLowEnergy.Uuid;
    private var _infoSvc as BluetoothLowEnergy.Uuid;
    private var _serialChr as BluetoothLowEnergy.Uuid;
    private var _csc as BluetoothLowEnergy.Uuid;     // cycling speed and cadence service
    private var _power as BluetoothLowEnergy.Uuid;   // cycling power service

    function initialize() {
        BleDelegate.initialize();
        _flow = new Di2Flow(new Di2Store());
        _started = false;
        _reg = 0;
        _device = null;
        _linked = false;
        _stale = 0;
        _batSvc = sig("180f");
        _batChr = sig("2a19");
        _infoSvc = sig("180a");
        _serialChr = sig("2a25");
        _csc = sig("1816");
        _power = sig("1818");
    }

    //! Whether a shown page has the Di2 cell. Bluetooth starts on the first true.
    function sync(on as Boolean) as Void {
        if (on && !_started) {
            _started = true;
            BluetoothLowEnergy.setDelegate(self);
        }
        if (_started) {
            _flow.sync(on, System.getTimer());
            run();
        }
    }

    //! Once a second, from compute().
    function tick() as Void {
        if (_started) {
            _flow.tick(System.getTimer());
            run();
        }
    }

    //! The app is stopping: stop scanning, disconnect.
    function stop() as Void {
        sync(false);
    }

    //! Forget Di2, from the settings menu.
    function forget() as Void {
        _flow.forget(System.getTimer());
        run();
    }

    //! The last good battery reading this run, or null.
    function percent() as Number or Null {
        return _flow.percent();
    }

    function onProfileRegister(uuid as BluetoothLowEnergy.Uuid, status as BluetoothLowEnergy.Status) as Void {
        if (_reg == 0) {
            return;
        }
        if (status != BluetoothLowEnergy.STATUS_SUCCESS) {
            registerDone(false);
        } else if (_reg == 1) {
            _reg = 2;
            registerNext();
        } else {
            registerDone(true);
        }
        run();
    }

    function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
        var now = System.getTimer();
        var n = 0;
        for (var r = scanResults.next(); r != null && n < BATCH_LIMIT; r = scanResults.next()) {
            if (r instanceof BluetoothLowEnergy.ScanResult) {
                n += 1;
                var ids = companies(r);
                if (ids.indexOf(Di2Pick.SHIMANO) >= 0          // cheap test first: most adverts aren't Shimano
                        && Di2Pick.isCandidate(ids, r.getAppearance(), sensor(r))) {
                    _flow.seen(r, r.getRssi(), now);
                }
            }
        }
        run();
    }

    function onConnectedStateChanged(device as BluetoothLowEnergy.Device, state as BluetoothLowEnergy.ConnectionState) as Void {
        if (_device == null) {
            return;
        }
        var now = System.getTimer();
        if (state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED) {
            System.println("DI2 conn ok");
            _device = device;
            _linked = true;
            _flow.connected(chr(_batSvc, _batChr) != null, now);
        } else if (_stale > 0) {
            _stale -= 1;                        // the device dropped just before this one
        } else {
            System.println("DI2 link lost");
            _linked = false;                    // already down: no further DISCONNECTED is due for it
            _flow.disconnected(now);            // queues DISCONNECT, which unpairs it
        }
        run();
    }

    function onCharacteristicRead(characteristic as BluetoothLowEnergy.Characteristic, status as BluetoothLowEnergy.Status, value as ByteArray) as Void {
        var u = characteristic.getUuid();
        var ok = status == BluetoothLowEnergy.STATUS_SUCCESS;
        var now = System.getTimer();
        if (u.equals(_serialChr)) {
            _flow.serialRead(ok, value, now);
        } else if (u.equals(_batChr)) {
            _flow.batteryRead(ok, Di2Id.level(value), now);  // value is null when the read failed
        }
        run();
    }

    //! Runs the flow's commands until none are left. Commands may queue more (through the flow).
    private function run() as Void {
        for (var c = _flow.take(); c != Di2Cmd.NONE; c = _flow.take()) {
            if (c == Di2Cmd.REGISTER) {
                _reg = 1;
                registerNext();
            } else if (c == Di2Cmd.SCAN_ON) {
                _stale = 0;                     // nothing is held while scanning: stray callbacks are ignored
                scanState(true);
            } else if (c == Di2Cmd.SCAN_OFF) {
                scanState(false);
            } else if (c == Di2Cmd.CONNECT) {
                connect();
            } else if (c == Di2Cmd.READ_SERIAL) {
                readSerial();
            } else if (c == Di2Cmd.READ_BATTERY) {
                readBattery();
            } else if (c == Di2Cmd.DISCONNECT) {
                disconnect();
            }
        }
    }

    //! Registers the profile for _reg: 1 battery (level with its CCCD, as in the probe), 2 device
    //! information (serial number only). One at a time: the next waits for onProfileRegister.
    private function registerNext() as Void {
        try {
            if (_reg == 1) {
                BluetoothLowEnergy.registerProfile({
                    :uuid => _batSvc,
                    :characteristics => [{ :uuid => _batChr, :descriptors => [BluetoothLowEnergy.cccdUuid()] }]
                });
            } else {
                BluetoothLowEnergy.registerProfile({
                    :uuid => _infoSvc,
                    :characteristics => [{ :uuid => _serialChr }]
                });
            }
        } catch (e) {
            registerDone(false);
        }
    }

    private function registerDone(ok as Boolean) as Void {
        _reg = 0;
        _flow.registered(ok, System.getTimer());
    }

    private function scanState(on as Boolean) as Void {
        try {
            BluetoothLowEnergy.setScanState(on ? BluetoothLowEnergy.SCAN_STATE_SCANNING : BluetoothLowEnergy.SCAN_STATE_OFF);
        } catch (e) {
            System.println("DI2 scan fail");
        }
    }

    //! Connects to the flow's target. Pairing here only opens a connection: no bond is requested.
    private function connect() as Void {
        scanState(false);
        var target = _flow.target();
        var d = null;
        if (target != null && BluetoothLowEnergy.getAvailableConnectionCount() > 0) {
            try {
                d = BluetoothLowEnergy.pairDevice(target as BluetoothLowEnergy.ScanResult);
            } catch (e) {
                d = null;
            }
        }
        if (d == null) {
            System.println("DI2 conn fail");
            _flow.disconnected(System.getTimer());
            return;
        }
        _device = d;
        _linked = false;
    }

    private function readSerial() as Void {
        var c = chr(_infoSvc, _serialChr);
        if (c == null) {
            _flow.serialRead(true, null, System.getTimer());   // no serial number characteristic
            return;
        }
        try {
            c.requestRead();
        } catch (e) {
            _flow.serialRead(false, null, System.getTimer());
        }
    }

    private function readBattery() as Void {
        var c = chr(_batSvc, _batChr);
        if (c == null) {
            _flow.batteryRead(false, null, System.getTimer());
            return;
        }
        try {
            c.requestRead();
        } catch (e) {
            _flow.batteryRead(false, null, System.getTimer());
        }
    }

    //! Ends the connection and unpairs the device, also after the link dropped (a paired device is
    //! searched for and reconnected by the system). The flow already knows, so nothing is reported back.
    private function disconnect() as Void {
        var d = _device;
        _device = null;
        if (d == null) {
            return;
        }
        if (_linked) {
            _stale += 1;
        }
        _linked = false;
        System.println("DI2 disc");
        try {
            BluetoothLowEnergy.unpairDevice(d);
        } catch (e) {
            System.println("DI2 unpair fail");
        }
    }

    //! The characteristic on the held device, or null if there is none.
    private function chr(svc as BluetoothLowEnergy.Uuid, uuid as BluetoothLowEnergy.Uuid) as BluetoothLowEnergy.Characteristic or Null {
        var d = _device;
        if (d == null) {
            return null;
        }
        var s = d.getService(svc);
        if (s == null) {
            return null;
        }
        return s.getCharacteristic(uuid);
    }

    //! The Bluetooth company ids in the advert's manufacturer data.
    private function companies(r as BluetoothLowEnergy.ScanResult) as Array<Number> {
        var ids = [] as Array<Number>;
        var mfr = r.getManufacturerSpecificDataIterator();
        for (var m = mfr.next(); m != null; m = mfr.next()) {
            if (m instanceof Dictionary) {
                var cid = m[:companyId];
                if (cid instanceof Number) {
                    ids.add(cid);
                }
            }
        }
        return ids;
    }

    //! True when the advert lists the cycling speed and cadence or cycling power service.
    private function sensor(r as BluetoothLowEnergy.ScanResult) as Boolean {
        var uuids = r.getServiceUuids();
        for (var u = uuids.next(); u != null; u = uuids.next()) {
            if (u instanceof BluetoothLowEnergy.Uuid) {
                if (u.equals(_csc) || u.equals(_power)) {
                    return true;
                }
            }
        }
        return false;
    }

    //! A 16-bit Bluetooth SIG UUID on the standard base.
    private function sig(short as String) as BluetoothLowEnergy.Uuid {
        return BluetoothLowEnergy.stringToUuid("0000" + short + "-0000-1000-8000-00805f9b34fb");
    }
}

//! The remembered Di2 when no reader is running.
module Di2Build {
    //! A Di2 is remembered.
    function learned() as Boolean {
        return new Di2Store().load() != null;
    }


    //! Forget Di2 while no reader is running (settings opened outside a ride).
    function forget() as Void {
        new Di2Store().clear();
    }

}
