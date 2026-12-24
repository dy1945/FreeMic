/// Everything the headset has told us so far. Parts it never reports stay empty.
public struct FreeBudsState: Equatable {
    public internal(set) var battery: FreeBudsBattery?
    public internal(set) var noiseControl: NoiseControl?
    public internal(set) var gestures: [GestureSetting] = []
    /// Paired devices the headset knows about, including this Mac.
    public internal(set) var hosts: [FreeBudsHost] = []

    public init() {}
}

// MARK: - Battery

public struct FreeBudsBattery: Equatable {
    public struct Part: Equatable {
        /// `1...100`; nil when unknown. The headset sends 0 for a part it can't
        /// see right now (a truly empty bud couldn't answer), so 0 is unknown too.
        public internal(set) var level: Int?
        public internal(set) var isCharging = false

        /// Explicit "in the case" flag; only some models send it.
        var inCaseFlag: Bool?

        /// Whether this bud sits in the case; nil when the model doesn't say.
        /// Buds only charge inside the case, so charging answers it as well.
        public var isInCase: Bool? { inCaseFlag ?? (isCharging ? true : nil) }
    }

    public internal(set) var left = Part()
    public internal(set) var right = Part()
    public internal(set) var chargingCase = Part()
    /// The one number single-battery headsets report.
    public internal(set) var overall: Int?

    /// Both buds in the case while we're still connected: the lid is open.
    /// (Closing it with the buds inside switches them off.)
    public var lidIsOpen: Bool { left.isInCase == true && right.isInCase == true }
}

// MARK: - Noise control

public struct NoiseControl: Equatable {
    public enum Mode: UInt8 {
        case off = 0, cancellation = 1, awareness = 2
    }

    /// The strength or flavour of the active mode, where the model has one.
    public enum Detail {
        case cozy, general, ultra, dynamic      // cancellation
        case voiceBoost, adaptive               // awareness
    }

    public let mode: Mode
    public let detail: Detail?

    init?(level: UInt8, mode: UInt8) {
        guard let mode = Mode(rawValue: mode) else { return nil }
        self.mode = mode
        switch (mode, level) {
        case (.cancellation, 0): detail = .general
        case (.cancellation, 1): detail = .cozy
        case (.cancellation, 2): detail = .ultra
        case (.cancellation, 3): detail = .dynamic
        case (.awareness, 1): detail = .voiceBoost
        case (.awareness, 4): detail = .adaptive
        default: detail = nil
        }
    }
}

// MARK: - Gestures

/// What one gesture on the buds is set to do.
public struct GestureSetting: Equatable {
    /// In display order.
    public enum Gesture: Int {
        case pinch, doublePinch, triplePinch, pinchHold
        case doubleTap, tripleTap, longPress, swipe
    }

    public enum Action {
        case off, playPause, next, previous, assistant
        case noiseControl, volume, volumeUp, volumeDown
    }

    public let gesture: Gesture
    /// Per side; nil when the headset gives no value, or one we don't know.
    public let left: Action?
    public let right: Action?
    /// The headset can't report this gesture, so this is its factory default.
    public let isFactoryDefault: Bool

    init?(_ gesture: Gesture, left: Action?, right: Action?) {
        guard left != nil || right != nil else { return nil }
        self.gesture = gesture
        self.left = left
        self.right = right
        isFactoryDefault = false
    }

    private init(factoryDefault gesture: Gesture, _ action: Action) {
        self.gesture = gesture
        left = action
        right = action
        isFactoryDefault = true
    }

    /// Buds that answer the pinch-and-hold query also react to short pinches,
    /// but won't say how those are set.
    static let shortPinches = [
        GestureSetting(factoryDefault: .pinch, .playPause),
        GestureSetting(factoryDefault: .doublePinch, .next),
        GestureSetting(factoryDefault: .triplePinch, .previous),
    ]
}

// MARK: - Dual connection

/// A device the headset is paired with (this Mac, a phone, …).
public struct FreeBudsHost: Equatable {
    public let name: String
    public let address: BluetoothAddress
    /// As sent. Known values: 0 disconnected, 1 connected, 9 connected and
    /// playing. What a phone *call* looks like isn't known.
    public let rawState: UInt8

    public var isConnected: Bool { rawState != 0 }
    /// 1 is an idle connection, so anything above it counts as using the headset.
    public var isInUse: Bool { rawState > 1 }
}
