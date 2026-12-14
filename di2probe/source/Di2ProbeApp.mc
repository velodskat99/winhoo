import Toybox.Application;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.WatchUi;

//! Throwaway Bluetooth test field for a Shimano Di2. See Probe for what it does.
class Di2ProbeApp extends Application.AppBase {
    private var _probe as Probe or Null = null;

    function initialize() {
        AppBase.initialize();
    }

    //! Bluetooth starts here rather than in onStart, so the unit-test run never touches it.
    function getInitialView() as [Views] or [Views, InputDelegates] {
        var probe = new Probe();
        _probe = probe;
        BluetoothLowEnergy.setDelegate(probe);
        probe.start();
        return [new Di2ProbeField(probe)];
    }

    function onStop(state as Dictionary or Null) as Void {
        var probe = _probe;
        if (probe != null) {
            probe.stop();
        }
    }
}
