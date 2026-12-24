/// Everything FreeMic ever sends to the headset: a closed list of *reads*.
/// The protocol is undocumented, so nothing in here may change a setting, and
/// `Frame` stays internal so nothing outside this module can build one either.
public enum FreeBudsQuery: CaseIterable {
    case battery, noiseControl
    case pinchHold, swipe, longPress, doubleTap, tripleTap
    case hosts

    var request: Frame {
        switch self {
        case .battery:      return Frame(reading: Command.battery, 1, 2, 3)
        case .noiseControl: return Frame(reading: Command.noiseControl, 1, 2)
        case .swipe:        return Frame(reading: Command.swipe, 1, 2)
        case .longPress:    return Frame(reading: Command.longPress, 1, 2)
        case .doubleTap:    return Frame(reading: Command.doubleTap, 1, 2)
        case .tripleTap:    return Frame(reading: Command.tripleTap, 1, 2)
        case .hosts:        return Frame(reading: Command.host, 1)
        case .pinchHold:
            // One command reads every pinch setting: field 1 picks the gesture
            // (3 = hold), field 2 the situation (0 = outside a call).
            return Frame(command: Command.pinch, fields: [
                .init(tag: 1, value: [3]),
                .init(tag: 2, value: [0]),
            ])
        }
    }
}

enum Command {
    static let battery: UInt16 = 0x0108
    static let batteryChanged: UInt16 = 0x0127
    static let doubleTap: UInt16 = 0x0120
    static let tripleTap: UInt16 = 0x0126
    /// Sent when something on the buds changed; field 1 means noise control.
    static let budsEvent: UInt16 = 0x2B03
    static let longPress: UInt16 = 0x2B17
    static let swipe: UInt16 = 0x2B1F
    static let noiseControl: UInt16 = 0x2B2A
    /// One paired device per packet.
    static let host: UInt16 = 0x2B31
    static let hostsChanged: UInt16 = 0x2B36
    static let pinch: UInt16 = 0x2B93
}

/// What a headset's Bluetooth name tells us about it.
public struct FreeBudsModel: Equatable {
    /// False for neckbands and over-ears, which have one battery and no case.
    let hasSeparateBuds: Bool

    /// nil unless the name belongs to a Huawei line known to speak the protocol.
    public init?(deviceName: String) {
        let name = deviceName.lowercased()
        guard ["freebuds", "freeclip", "freelace"].contains(where: name.contains) else { return nil }
        hasSeparateBuds = !name.contains("freelace") && !name.contains("studio")
    }
}
