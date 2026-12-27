import CoreAudio
import Foundation

/// Silences every mic at once, since a meeting app may use another one than the
/// system's. Mics without a mute control get their recording level set to zero.
///
/// CoreAudio keeps both after the app is gone, so what was changed is written
/// down and undone on quitting or, after a crash, on the next launch. The same
/// goes for a mic that was unplugged while muted.
final class MicMuter {
    typealias Mic = AudioManager.Device

    /// Another app or System Settings insists on opening a mic.
    var onUnmutedElsewhere: (() -> Void)?

    private var isMuted = false
    private var isActive = false

    /// Mics silenced here, by UID, with the level to go back to
    /// (`levelUntouched` if the mute control did it).
    private var silenced: [String: Double] {
        didSet { UserDefaults.standard.set(silenced, forKey: Self.key) }
    }
    private static let key = "mutedMics"
    private static let levelUntouched = -1.0

    private static let watched = [kAudioDevicePropertyMute, kAudioDevicePropertyVolumeScalar, kVirtualMainVolumeSelector]
    private var listeners: [AudioDeviceID: [AudioObjectPropertyListenerBlock]] = [:]
    private var lastCorrection = Date.distantPast

    init() {
        silenced = UserDefaults.standard.dictionary(forKey: Self.key) as? [String: Double] ?? [:]
    }

    func activate() { isActive = true }

    /// Returns the names of mics that couldn't be silenced, or nil, with nothing
    /// changed, if the current one is among them.
    func mute(_ mics: [Mic], currentID: AudioDeviceID) -> [String]? {
        guard isActive, let current = mics.first(where: { $0.id == currentID }),
              silence(current, isCurrent: true) else { return nil }
        isMuted = true
        return targets(mics, currentID: currentID)
            .filter { !silence($0, isCurrent: $0.id == currentID) }
            .map(\.name)
    }

    func unmute(_ mics: [Mic], currentID: AudioDeviceID) {
        isMuted = false
        Array(listeners.keys).forEach(stopWatching)
        restore(mics)
        // It may have been muted elsewhere before.
        _ = ca_setInputMuted(currentID, false)
    }

    /// Catches up with mics that came or went.
    func sync(_ mics: [Mic], currentID: AudioDeviceID) {
        guard isActive else { return }
        for id in Array(listeners.keys) where !mics.contains(where: { $0.id == id }) { stopWatching(id) }
        if isMuted {
            targets(mics, currentID: currentID).forEach { _ = silence($0, isCurrent: $0.id == currentID) }
        } else {
            restore(mics)
        }
    }

    /// Virtual devices carry other apps' sound and iPhone mics belong to the
    /// phone, so those only count while in use.
    private func targets(_ mics: [Mic], currentID: AudioDeviceID) -> [Mic] {
        mics.filter { !$0.isLastResort || $0.id == currentID }
    }

    private func silence(_ mic: Mic, isCurrent: Bool) -> Bool {
        let key = Self.key(of: mic)
        if ca_inputIsSilent(mic.id) {
            // Muted by someone else, who may want it to stay so. The current one is
            // ours to reopen, though: that's what unmuting has to do.
            guard isCurrent || silenced[key] != nil else { return true }
            if silenced[key] == nil {
                silenced[key] = (ca_inputVolume(mic.id) ?? 1) < 0.005 ? 0.5 : Self.levelUntouched
            }
        } else if ca_setInputMuted(mic.id, true) {
            silenced[key] = Self.levelUntouched
        } else if let level = ca_inputVolume(mic.id), ca_setInputVolume(mic.id, 0) {
            silenced[key] = Double(level)
        } else {
            return false
        }
        watch(mic.id)
        return true
    }

    private func restore(_ mics: [Mic]) {
        guard !silenced.isEmpty else { return }
        for mic in mics {
            guard let level = silenced.removeValue(forKey: Self.key(of: mic)) else { continue }
            _ = ca_setInputMuted(mic.id, false)
            if level != Self.levelUntouched { _ = ca_setInputVolume(mic.id, Float(level)) }
        }
    }

    private static func key(of mic: Mic) -> String { mic.uid.isEmpty ? mic.name : mic.uid }

    // MARK: Changes from outside

    private func watch(_ id: AudioDeviceID) {
        guard listeners[id] == nil else { return }
        listeners[id] = Self.watched.map { selector in
            ca_addDeviceListener(id, selector, scope: kAudioObjectPropertyScopeInput) { [weak self] in self?.check(id) }
        }
    }

    private func stopWatching(_ id: AudioDeviceID) {
        for (selector, block) in zip(Self.watched, listeners.removeValue(forKey: id) ?? []) {
            ca_removeDeviceListener(id, selector, scope: kAudioObjectPropertyScopeInput, block: block)
        }
    }

    /// Something opened a silenced mic. A headset starting a call, or a meeting
    /// app adjusting levels, does so by accident, so silence it again. If that
    /// doesn't last, someone means it: give in rather than claim it's muted.
    private func check(_ id: AudioDeviceID) {
        guard isMuted, listeners[id] != nil, !ca_inputIsSilent(id) else { return }
        let isRepeated = Date().timeIntervalSince(lastCorrection) < 3
        lastCorrection = Date()
        if !isRepeated, ca_setInputMuted(id, true) || ca_setInputVolume(id, 0) { return }
        onUnmutedElsewhere?()
    }
}
