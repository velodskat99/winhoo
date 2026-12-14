import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

//! The Bluetooth profiles the probe registers. Connect IQ only shows services and characteristics
//! that were registered first, and takes at most three profiles.
module ProbeSetup {
    typedef CharDef as { :uuid as BluetoothLowEnergy.Uuid, :descriptors as Array<BluetoothLowEnergy.Uuid> };
    typedef ProfileDef as { :uuid as BluetoothLowEnergy.Uuid, :characteristics as Array<CharDef> };

    //! Battery (180f: level 2a19 with its CCCD) and Device Information (180a). Only standard services:
    //! on the Edge 1040 a guessed Shimano service registered with no characteristics came back with
    //! status 254, and the system then stopped the field ("Profile Registration Unhandled Error").
    //! v3: of the five Device Information characteristics v2 asked for, the Di2 only had maker and
    //! firmware; the other three slots now ask for serial number, system ID and PnP ID (still five).
    function profiles() as Array<ProfileDef> {
        return [
            {
                :uuid => sig("180f"),
                :characteristics => [{ :uuid => sig("2a19"), :descriptors => [BluetoothLowEnergy.cccdUuid()] }]
            },
            {
                :uuid => sig("180a"),
                :characteristics => [
                    { :uuid => sig("2a29") },  // manufacturer name
                    { :uuid => sig("2a26") },  // firmware revision
                    { :uuid => sig("2a25") },  // serial number: never logged as is (isIdentity)
                    { :uuid => sig("2a23") },  // system ID: never logged as is (isIdentity)
                    { :uuid => sig("2a50") }   // PnP ID: vendor and product numbers
                ]
            }
        ];
    }

    //! Serial number (2a25) and system ID (2a23) identify one unit. The log only gets their length, a
    //! 16-bit hash and the kind of characters (ProbeFmt.idSummary), never the value.
    function isIdentity(u as BluetoothLowEnergy.Uuid) as Boolean {
        return u.equals(sig("2a25")) || u.equals(sig("2a23"));
    }

    //! A 16-bit Bluetooth SIG UUID on the standard base.
    function sig(short as String) as BluetoothLowEnergy.Uuid {
        return BluetoothLowEnergy.stringToUuid("0000" + short + "-0000-1000-8000-00805f9b34fb");
    }
}
