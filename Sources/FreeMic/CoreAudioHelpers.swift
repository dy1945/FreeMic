import CoreAudio
import AudioToolbox
import Foundation

/// Thin, typed wrappers over the CoreAudio HAL property API.
/// All functions are read-only except those named `ca_set…`.

let kSystemObject = AudioObjectID(kAudioObjectSystemObject)

/// Returns the device ID for a system-level default selector
/// (e.g. `kAudioHardwarePropertyDefaultOutputDevice`).
func ca_defaultDevice(_ selector: AudioObjectPropertySelector) -> AudioDeviceID {
    var address = AudioObjectPropertyAddress(
        mSelector: selector,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
    var dev = AudioDeviceID(0)
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    AudioObjectGetPropertyData(kSystemObject, &address, 0, nil, &size, &dev)
    return dev
}

/// Sets the system default input device. Returns true on success.
func ca_setDefaultInput(_ id: AudioDeviceID) -> Bool {
    var dev = id
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultInputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
    let status = AudioObjectSetPropertyData(
        kSystemObject, &address, 0, nil,
        UInt32(MemoryLayout<AudioDeviceID>.size), &dev)
    return status == noErr
}

/// All hardware audio devices known to the system.
func ca_allDevices() -> [AudioDeviceID] {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDevices,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(kSystemObject, &address, 0, nil, &size) == noErr else { return [] }
    let count = Int(size) / MemoryLayout<AudioDeviceID>.size
    guard count > 0 else { return [] }
    var ids = [AudioDeviceID](repeating: 0, count: count)
    guard AudioObjectGetPropertyData(kSystemObject, &address, 0, nil, &size, &ids) == noErr else { return [] }
    return ids
}

/// Human-readable device name. Falls back to a placeholder if unavailable.
func ca_name(_ id: AudioDeviceID) -> String {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioObjectPropertyName,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
    var name: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    let status = AudioObjectGetPropertyData(id, &address, 0, nil, &size, &name)
    guard status == noErr, let n = name else { return Localization.shared.t("未知设备", "Unknown device") }
    return n.takeRetainedValue() as String
}

/// Persistent unique ID of the device; empty if unavailable. For Bluetooth
/// devices it usually contains the hardware address, though that's undocumented.
func ca_uid(_ id: AudioDeviceID) -> String {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyDeviceUID,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
    var uid: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    let status = AudioObjectGetPropertyData(id, &address, 0, nil, &size, &uid)
    guard status == noErr, let u = uid else { return "" }
    return u.takeRetainedValue() as String
}

/// Number of audio channels a device exposes in the given scope.
private func ca_channelCount(_ id: AudioDeviceID, scope: AudioObjectPropertyScope) -> Int {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyStreamConfiguration,
        mScope: scope,
        mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr, size > 0 else { return 0 }
    let ptr = UnsafeMutableRawPointer.allocate(
        byteCount: Int(size),
        alignment: MemoryLayout<AudioBufferList>.alignment)
    defer { ptr.deallocate() }
    guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, ptr) == noErr else { return 0 }
    let abl = UnsafeMutableAudioBufferListPointer(ptr.assumingMemoryBound(to: AudioBufferList.self))
    var channels = 0
    for buffer in abl { channels += Int(buffer.mNumberChannels) }
    return channels
}

/// True if the device has at least one input channel (i.e. it's a microphone source).
func ca_hasInput(_ id: AudioDeviceID) -> Bool {
    ca_channelCount(id, scope: kAudioObjectPropertyScopeInput) > 0
}

/// Transport type, e.g. `kAudioDeviceTransportTypeBluetooth` / `...BuiltIn`.
func ca_transportType(_ id: AudioDeviceID) -> UInt32 {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyTransportType,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
    var t: UInt32 = 0
    var size = UInt32(MemoryLayout<UInt32>.size)
    AudioObjectGetPropertyData(id, &address, 0, nil, &size, &t)
    return t
}

/// Devices that may carry no sound of their own (virtual, aggregate) or belong
/// to a phone (Continuity). Fine if the user picks one, not as a guess.
func ca_isLastResortInput(_ transport: UInt32) -> Bool {
    [kAudioDeviceTransportTypeVirtual, kAudioDeviceTransportTypeAggregate, kAudioDeviceTransportTypeAutoAggregate,
     kAudioDeviceTransportTypeContinuityCaptureWired, kAudioDeviceTransportTypeContinuityCaptureWireless]
        .contains(transport)
}

/// Registers a main-queue listener for a system-object property change.
func ca_addSystemListener(_ selector: AudioObjectPropertySelector,
                          _ handler: @escaping () -> Void) {
    var address = AudioObjectPropertyAddress(
        mSelector: selector,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
    _ = AudioObjectAddPropertyListenerBlock(kSystemObject, &address, DispatchQueue.main) { _, _ in
        handler()
    }
}

/// True if *any* process is currently running IO on the device. For a Bluetooth
/// headset this flips to `true` while its mic is in use (HFP call) and back to
/// `false` once released — the signal we use to detect "the meeting ended".
func ca_isRunningSomewhere(_ id: AudioDeviceID) -> Bool {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
    var running: UInt32 = 0
    var size = UInt32(MemoryLayout<UInt32>.size)
    guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &running) == noErr else { return false }
    return running != 0
}

/// Nominal sample rate of the device (e.g. 44100). A Bluetooth *output* drops
/// to telephony rates (8k/16kHz) while the headset is in HFP call mode, so this
/// doubles as an A2DP ↔ HFP tell. Returns -1 on failure.
func ca_nominalSampleRate(_ id: AudioDeviceID) -> Double {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyNominalSampleRate,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
    var rate: Float64 = 0
    var size = UInt32(MemoryLayout<Float64>.size)
    guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &rate) == noErr else { return -1 }
    return rate
}

/// Registers a main-queue listener on a *specific device's* property and returns
/// the block, which must be passed back to `ca_removeDeviceListener` to detach.
func ca_addDeviceListener(_ id: AudioDeviceID,
                          _ selector: AudioObjectPropertySelector,
                          scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                          _ handler: @escaping () -> Void) -> AudioObjectPropertyListenerBlock {
    var address = AudioObjectPropertyAddress(
        mSelector: selector,
        mScope: scope,
        mElement: kAudioObjectPropertyElementMain)
    let block: AudioObjectPropertyListenerBlock = { _, _ in handler() }
    AudioObjectAddPropertyListenerBlock(id, &address, DispatchQueue.main, block)
    return block
}

/// Detaches a listener previously registered with `ca_addDeviceListener`.
func ca_removeDeviceListener(_ id: AudioDeviceID,
                             _ selector: AudioObjectPropertySelector,
                             scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                             block: @escaping AudioObjectPropertyListenerBlock) {
    var address = AudioObjectPropertyAddress(
        mSelector: selector,
        mScope: scope,
        mElement: kAudioObjectPropertyElementMain)
    AudioObjectRemovePropertyListenerBlock(id, &address, DispatchQueue.main, block)
}

// MARK: - Output volume

/// Virtual "main" output volume selector — the value the volume keys move,
/// synthesised by CoreAudio for devices without a real master channel.
/// FourCC `'vmvc'`; spelled out to stay independent of SDK symbol renames.
let kVirtualMainVolumeSelector: AudioObjectPropertySelector = 0x766d7663

private func ca_readFloat32(_ id: AudioDeviceID,
                            _ selector: AudioObjectPropertySelector,
                            scope: AudioObjectPropertyScope,
                            element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> Float? {
    var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    guard AudioObjectHasProperty(id, &address) else { return nil }
    var value: Float32 = 0
    var size = UInt32(MemoryLayout<Float32>.size)
    guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr else { return nil }
    return value
}

/// Current output volume in `0...1`, or `nil` if the device exposes no volume
/// control (some Bluetooth devices manage their own level). Tries the virtual
/// main volume, then a master `VolumeScalar`, then averages the stereo channels.
func ca_outputVolume(_ id: AudioDeviceID) -> Float? {
    if let v = ca_readFloat32(id, kVirtualMainVolumeSelector, scope: kAudioObjectPropertyScopeOutput) { return v }
    if let v = ca_readFloat32(id, kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeOutput) { return v }
    var total: Float = 0, n = 0
    for ch in UInt32(1)...UInt32(2) {
        if let v = ca_readFloat32(id, kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeOutput, element: ch) {
            total += v; n += 1
        }
    }
    return n > 0 ? total / Float(n) : nil
}

/// Whether the output device is muted (best-effort; false if unsupported).
func ca_outputMuted(_ id: AudioDeviceID) -> Bool {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioObjectPropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)
    guard AudioObjectHasProperty(id, &address) else { return false }
    var muted: UInt32 = 0
    var size = UInt32(MemoryLayout<UInt32>.size)
    guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &muted) == noErr else { return false }
    return muted != 0
}

// MARK: - Input mute

private func ca_setInput<Value>(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector,
                                element: AudioObjectPropertyElement, to value: Value) -> Bool {
    var address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeInput, mElement: element)
    var settable: DarwinBoolean = false
    guard AudioObjectHasProperty(id, &address),
          AudioObjectIsPropertySettable(id, &address, &settable) == noErr, settable.boolValue else { return false }
    return withUnsafePointer(to: value) {
        AudioObjectSetPropertyData(id, &address, 0, nil, UInt32(MemoryLayout<Value>.size), $0) == noErr
    }
}

/// The device's input channels, as property elements.
private func ca_inputChannels(_ id: AudioDeviceID) -> [AudioObjectPropertyElement] {
    (0..<ca_channelCount(id, scope: kAudioObjectPropertyScopeInput)).map { AudioObjectPropertyElement($0 + 1) }
}

/// Sets a control on the whole device, else on every channel. False if any
/// channel lacks it.
private func ca_setInputControl<Value>(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector, to value: Value) -> Bool {
    if ca_setInput(id, selector, element: kAudioObjectPropertyElementMain, to: value) { return true }
    let channels = ca_inputChannels(id)
    return !channels.isEmpty && channels.map { ca_setInput(id, selector, element: $0, to: value) }.allSatisfy { $0 }
}

/// False if the mic has no mute control.
func ca_setInputMuted(_ id: AudioDeviceID, _ muted: Bool) -> Bool {
    ca_setInputControl(id, kAudioDevicePropertyMute, to: UInt32(muted ? 1 : 0))
}

/// Recording level in `0...1`. False if the mic has no level control.
func ca_setInputVolume(_ id: AudioDeviceID, _ volume: Float) -> Bool {
    ca_setInputControl(id, kVirtualMainVolumeSelector, to: Float32(volume))
        || ca_setInputControl(id, kAudioDevicePropertyVolumeScalar, to: Float32(volume))
}

/// The loudest channel's recording level; nil without a level control.
func ca_inputVolume(_ id: AudioDeviceID) -> Float? {
    let scope = kAudioObjectPropertyScopeInput
    return ca_readFloat32(id, kVirtualMainVolumeSelector, scope: scope)
        ?? ca_readFloat32(id, kAudioDevicePropertyVolumeScalar, scope: scope)
        ?? ca_inputChannels(id).compactMap { ca_readFloat32(id, kAudioDevicePropertyVolumeScalar, scope: scope, element: $0) }.max()
}

private func ca_inputMuteFlag(_ id: AudioDeviceID, element: AudioObjectPropertyElement) -> Bool? {
    var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioObjectPropertyScopeInput, mElement: element)
    guard AudioObjectHasProperty(id, &address) else { return nil }
    var muted: UInt32 = 0
    var size = UInt32(MemoryLayout<UInt32>.size)
    guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &muted) == noErr else { return nil }
    return muted != 0
}

/// Whether nothing can be heard: muted, or the recording level is at zero.
func ca_inputIsSilent(_ id: AudioDeviceID) -> Bool {
    if let muted = ca_inputMuteFlag(id, element: kAudioObjectPropertyElementMain) {
        if muted { return true }
    } else {
        let channels = ca_inputChannels(id).map { ca_inputMuteFlag(id, element: $0) }
        if !channels.isEmpty, channels.allSatisfy({ $0 == true }) { return true }
    }
    return ca_inputVolume(id).map { $0 < 0.005 } ?? false
}
