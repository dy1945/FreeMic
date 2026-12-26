/// What choosing a microphone depends on. No Apple frameworks in this module,
/// so the rules can be tested without audio hardware.
public protocol Microphone {
    /// CoreAudio's persistent ID; empty if unavailable.
    var uid: String { get }
    var name: String { get }
    var isBuiltIn: Bool { get }
    var isBluetooth: Bool { get }
    /// Virtual or aggregate devices and iPhone mics: they may carry no sound, or
    /// take over a phone, so they're never picked while there's a better choice.
    var isLastResort: Bool { get }
}

/// The microphone the user wants instead of a Bluetooth one.
public struct PreferredMic: Equatable {
    public let uid: String
    /// Shown while it's unplugged. Also finds it again in another USB port,
    /// which changes the UID of devices without a serial number.
    public let name: String

    public init(uid: String, name: String) {
        self.uid = uid
        self.name = name
    }

    /// Never a Bluetooth mic, even one with the same name.
    public func find<Mic: Microphone>(in mics: [Mic]) -> Mic? {
        let mics = mics.filter { !$0.isBluetooth }
        return mics.first { !uid.isEmpty && $0.uid == uid } ?? mics.first { $0.name == name }
    }
}

/// Where the input goes when it leaves a Bluetooth mic: the preferred mic, else
/// the built-in one, else another physical one. nil if none is connected.
/// `allowingLastResort` accepts any mic at all, as long as it isn't Bluetooth.
public func fallbackMic<Mic: Microphone>(in mics: [Mic], preferred: PreferredMic?,
                                         allowingLastResort: Bool = false) -> Mic? {
    let wired = mics.filter { !$0.isBluetooth }
    return preferred?.find(in: mics)
        ?? wired.first(where: \.isBuiltIn)
        ?? wired.first { !$0.isLastResort }
        ?? (allowingLastResort ? wired.first : nil)
}
