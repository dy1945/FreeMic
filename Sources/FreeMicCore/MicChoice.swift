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

/// A microphone the user wants instead of a Bluetooth one.
public struct PreferredMic: Hashable {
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

/// The first of the user's mics that's connected.
public func bestMic<Mic: Microphone>(of preferred: [PreferredMic], in mics: [Mic]) -> Mic? {
    preferred.lazy.compactMap { $0.find(in: mics) }.first
}

/// Where the input goes when it leaves a Bluetooth mic: the best preferred mic,
/// else the built-in one, else another physical one. nil if none is connected.
/// `allowingLastResort` accepts any mic at all, as long as it isn't Bluetooth.
public func fallbackMic<Mic: Microphone>(in mics: [Mic], preferred: [PreferredMic],
                                         allowingLastResort: Bool = false) -> Mic? {
    let wired = mics.filter { !$0.isBluetooth }
    return bestMic(of: preferred, in: mics)
        ?? wired.first(where: \.isBuiltIn)
        ?? wired.first { !$0.isLastResort }
        ?? (allowingLastResort ? wired.first : nil)
}

/// Why devices coming and going calls for another mic.
public enum MicSwitch<Mic: Microphone> {
    /// A better mic was plugged in. Not worth cutting over a call for.
    case better(Mic)
    /// The mic in use is gone, so there's nothing to interrupt.
    case replacement(Mic)
}

/// What to do after the devices changed. nil leaves the input alone, so a mic
/// picked by hand isn't fought over.
public func micSwitch<Mic: Microphone>(from oldMics: [Mic], oldInput: Mic?, to mics: [Mic],
                                       preferred: [PreferredMic]) -> MicSwitch<Mic>? {
    guard let best = bestMic(of: preferred, in: mics) else { return nil }
    if let oldInput, !mics.contains(where: { $0.uid == oldInput.uid }) { return .replacement(best) }
    if !oldMics.contains(where: { $0.uid == best.uid }) { return .better(best) }
    return nil
}

/// The mic after `current` in the list, for switching with a shortcut. Virtual
/// and iPhone mics are skipped unless they're among the user's own. nil if
/// there's nothing else to switch to.
public func nextMic<Mic: Microphone>(after current: Mic?, in mics: [Mic], preferred: [PreferredMic],
                                     allowingBluetooth: Bool) -> Mic? {
    let chosen = Set(preferred.compactMap { $0.find(in: mics)?.uid })
    func isCandidate(_ mic: Mic) -> Bool {
        mic.isBluetooth ? allowingBluetooth : !mic.isLastResort || chosen.contains(mic.uid)
    }
    let start = mics.firstIndex { $0.uid == current?.uid }.map { $0 + 1 } ?? 0
    return (mics[start...] + mics[..<start]).first { isCandidate($0) && $0.uid != current?.uid }
}
