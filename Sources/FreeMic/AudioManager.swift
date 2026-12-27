import SwiftUI
import CoreAudio
import AudioToolbox
import FreeBudsKit
import FreeMicCore
import UserNotifications

/// Bluetooth output profile, inferred from CoreAudio signals. The headset is
/// `.hfp` (call mode — degraded, telephony-grade output) while any Bluetooth
/// mic is running IO or the output's sample rate sits at telephony rates;
/// otherwise it's `.a2dp` (high-quality stereo).
///
/// `.busyElsewhere` is call mode that isn't this Mac's doing: nothing here uses
/// the headset's mic or plays to it, or the headset says its other device (say,
/// a phone on a call) is using it. Nothing to warn about.
enum HeadphoneProfile: Equatable {
    case notBluetooth, a2dp, hfp, busyElsewhere
}

/// Observable model that mirrors the system audio state and drives the UI.
/// All mutations happen on the main thread (UI calls + main-queue CoreAudio listeners).
final class AudioManager: ObservableObject {
    struct Device: Identifiable, Equatable, Microphone {
        let id: AudioDeviceID
        let uid: String
        let name: String
        let isBuiltIn: Bool
        let isBluetooth: Bool
        let isLastResort: Bool
    }

    /// Current default *output* device (what we report as the "headphone").
    @Published var outputName: String = ""
    @Published var outputIsBluetooth: Bool = false

    /// Current default-output volume in `0...1`, whether it exposes a volume
    /// control at all, and its mute state — surfaced in the volume HUD.
    @Published var outputVolume: Double = 0
    @Published var outputHasVolume: Bool = false
    @Published var outputMuted: Bool = false

    /// SF Symbol representing the current output, used by the HUD.
    var outputSymbolName: String { outputIsBluetooth ? "headphones" : "speaker.wave.2.fill" }

    /// Battery level of the current Bluetooth headphone (empty when the output
    /// isn't Bluetooth or the device reports nothing). Read off the main thread
    /// and published back on it.
    @Published var battery = BatteryReading()
    private let batteryQueue = DispatchQueue(label: "com.vibe.freemic.battery", qos: .utility)
    private var batteryTimer: Timer?
    /// Minutes since the headphone connected.
    private var batteryTicks = 0
    /// Throttle for battery reads: the `system_profiler` fallback spawns a
    /// subprocess, so device-change bursts must not each trigger one.
    private var batteryReadInFlight = false
    private var lastBatteryRead: (name: String, at: Date)?
    private static let batteryMinInterval: TimeInterval = 30

    /// Direct link to a Huawei headset (opt-in): exact battery, noise control,
    /// gestures, and which device is using it.
    let headset = HeadsetLink()
    /// Created lazily on the first event worth showing.
    private lazy var headsetHUD = HeadsetHUDController()

    /// Available *input* devices and the currently selected one.
    @Published var inputDevices: [Device] = []
    @Published var currentInputID: AudioDeviceID = 0

    /// Setting: after a Bluetooth headset's mic is released (e.g. a video meeting
    /// ends), automatically switch the default input back to the preferred mic so
    /// the headset returns to high-quality A2DP output. Persisted; defaults ON.
    @Published var autoRevertEnabled: Bool {
        didSet { UserDefaults.standard.set(autoRevertEnabled, forKey: Self.autoRevertKey) }
    }

    /// The mic an automatic revert just switched to, so the panel can show a
    /// light confirmation note. Self-clears.
    @Published var autoRevertNotice: String?

    /// Setting: the mics to use instead of a Bluetooth one, best first; empty
    /// means automatic (built-in, else another physical mic). Persisted.
    @Published private(set) var preferredMics: [PreferredMic] = []
    private static let preferredMicsKey = "preferredMics"
    /// v0.1.0 kept a single one under these.
    private static let preferredMicUIDKey = "preferredMicUID"
    private static let preferredMicNameKey = "preferredMicName"
    /// The input on the last refresh, to notice it being unplugged. nil until the
    /// first refresh: what's connected at launch isn't news.
    private var lastInput: Device?
    private var didFindInputs = false

    /// All mics silenced, by the shortcut or in the panel.
    @Published private(set) var micIsMuted = false
    private let muter = MicMuter()

    private static let autoRevertKey = "autoRevertToBuiltInMic"
    private var noticeHideWork: DispatchWorkItem?

    /// Setting: show the Dynamic-Island volume HUD on volume changes.
    /// Persisted; defaults ON.
    @Published var volumeHUDEnabled: Bool {
        didSet { UserDefaults.standard.set(volumeHUDEnabled, forKey: Self.volumeHUDKey) }
    }
    private static let volumeHUDKey = "volumeHUDEnabled"

    /// Setting: never let a Bluetooth mic become the input. Stronger than
    /// auto-revert — it enforces *immediately* (and proactively) rather than
    /// after the mic is released, so the headset never enters HFP at all.
    /// Persisted; defaults OFF (opt-in).
    @Published var lockBuiltInMic: Bool {
        didSet {
            UserDefaults.standard.set(lockBuiltInMic, forKey: Self.lockKey)
            if lockBuiltInMic { enforceLockIfNeeded() }
        }
    }
    private static let lockKey = "lockBuiltInMic"

    /// Current A2DP/HFP profile of the Bluetooth headphone output. Drives the
    /// menu-bar glyph tint, the header status line, and the HFP banner.
    @Published var headphoneProfile: HeadphoneProfile = .notBluetooth

    /// Whether a Bluetooth *input* device is actually running IO. HFP can also
    /// be selected for output-only playback, so the UI must not equate every
    /// telephony-rate output with microphone use.
    @Published private(set) var bluetoothMicIsRunning = false

    /// Display names of the apps currently holding a Bluetooth mic (normally
    /// zero or one). Empty while attribution finds nothing identifiable.
    @Published var hfpMicUsers: [String] = []

    /// In-memory note about the last HFP episode ("微信 · 14:32"), so you can
    /// tell afterwards who dragged the headset into call mode. Not persisted.
    @Published var lastHFPNote: String?

    /// Setting: post a system notification when the headset drops into HFP.
    /// Persisted; defaults ON, but the permission prompt is deferred until the
    /// first HFP event actually happens (never at launch).
    @Published var hfpNotifyEnabled: Bool {
        didSet { UserDefaults.standard.set(hfpNotifyEnabled, forKey: Self.hfpNotifyKey) }
    }
    private static let hfpNotifyKey = "hfpDegradeNotify"
    private var didRequestNotifyAuth = false

    /// Setting: play the FreeBuds-style connect card when a Bluetooth headphone
    /// becomes the output. Persisted; defaults ON.
    @Published var connectCardEnabled: Bool {
        didSet { UserDefaults.standard.set(connectCardEnabled, forKey: Self.connectCardKey) }
    }
    private static let connectCardKey = "connectCardOnConnect"

    /// Setting: the connect card's look. Persisted.
    @Published var connectCardSkin: CardSkin {
        didSet { UserDefaults.standard.set(connectCardSkin.rawValue, forKey: Self.connectCardSkinKey) }
    }
    private static let connectCardSkinKey = "connectCardSkin"

    /// Setting: the colour of each photographed headset (the headset doesn't
    /// report its own), by `PhotographedHeadset.id`. Persisted.
    @Published var headsetColours: [String: String] {
        didSet { UserDefaults.standard.set(headsetColours, forKey: Self.headsetColoursKey) }
    }
    private static let headsetColoursKey = "headsetColours"

    func colour(of headset: PhotographedHeadset) -> String {
        headsetColours[headset.id] ?? headset.colours[0].id
    }

    private func photo(of name: String) -> DevicePhoto? {
        PhotographedHeadset(deviceName: name).flatMap { DevicePhoto($0, colour: colour(of: $0)) }
    }
    /// Created lazily on the first connect, so launch stays cheap.
    private lazy var connectCard = ConnectCardController()
    /// The Bluetooth output seen on the last refresh (nil = not Bluetooth), so
    /// only a real connect transition plays the card — never the launch state.
    private var lastBluetoothOutput: String?
    private var didInitialRefresh = false
    /// The card sat out the latest connect because it had just played.
    private var connectCardWasSkipped = false

    /// Nominal-sample-rate listener bound to the current output device — fires
    /// when a Bluetooth headset flips between A2DP (44.1/48kHz) and HFP (8/16kHz).
    private var profileListener: AudioObjectPropertyListenerBlock?
    /// `DeviceIsRunningSomewhere` on the same device — whether this Mac is
    /// playing to the headset.
    private var outputRunningListener: AudioObjectPropertyListenerBlock?
    private var profileMonitorID: AudioDeviceID = 0
    /// The headset is being asked who put it in call mode; see `recomputeProfile`.
    private var callCheck: DispatchWorkItem?
    private var callCheckIsDone = false

    /// `DeviceIsRunningSomewhere` listeners + last-seen running state, keyed by the
    /// Bluetooth input devices we're currently monitoring.
    private var runningMonitors: [AudioDeviceID: AudioObjectPropertyListenerBlock] = [:]
    private var runningState: [AudioDeviceID: Bool] = [:]
    private var pendingRevert: DispatchWorkItem?

    /// Coalesces bursts of CoreAudio notifications (a device connecting fires
    /// the device-list, default-input and default-output listeners together)
    /// into a single `refresh()`.
    private var pendingRefresh: DispatchWorkItem?

    /// Volume-change listeners bound to the *current* default output device.
    private var volumeListeners: [(AudioObjectPropertySelector, AudioObjectPropertyScope, AudioObjectPropertyListenerBlock)] = []
    private var volumeMonitorID: AudioDeviceID = 0
    /// Created lazily on the first volume change, so launch stays cheap.
    private lazy var volumeHUD = VolumeHUDController()

    init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Self.autoRevertKey) == nil {
            defaults.set(true, forKey: Self.autoRevertKey)   // default ON
        }
        autoRevertEnabled = defaults.bool(forKey: Self.autoRevertKey)
        lockBuiltInMic = defaults.bool(forKey: Self.lockKey)   // absent → false
        if let saved = defaults.array(forKey: Self.preferredMicsKey) as? [[String: String]] {
            preferredMics = saved.compactMap { mic in mic["name"].map { PreferredMic(uid: mic["uid"] ?? "", name: $0) } }
        } else if let name = defaults.string(forKey: Self.preferredMicNameKey) {
            preferredMics = [PreferredMic(uid: defaults.string(forKey: Self.preferredMicUIDKey) ?? "", name: name)]
        }
        if defaults.object(forKey: Self.hfpNotifyKey) == nil {
            defaults.set(true, forKey: Self.hfpNotifyKey)      // default ON
        }
        hfpNotifyEnabled = defaults.bool(forKey: Self.hfpNotifyKey)
        if defaults.object(forKey: Self.connectCardKey) == nil {
            defaults.set(true, forKey: Self.connectCardKey)    // default ON
        }
        connectCardEnabled = defaults.bool(forKey: Self.connectCardKey)
        if defaults.object(forKey: Self.volumeHUDKey) == nil {
            defaults.set(true, forKey: Self.volumeHUDKey)      // default ON
        }
        volumeHUDEnabled = defaults.bool(forKey: Self.volumeHUDKey)
        connectCardSkin = defaults.string(forKey: Self.connectCardSkinKey).flatMap(CardSkin.init) ?? .classic
        headsetColours = defaults.dictionary(forKey: Self.headsetColoursKey) as? [String: String] ?? [:]

        headset.onChange = { [weak self] old in self?.headsetChanged(from: old) }
        refresh()
        ca_addSystemListener(kAudioHardwarePropertyDevices) { [weak self] in self?.scheduleRefresh() }
        ca_addSystemListener(kAudioHardwarePropertyDefaultInputDevice) { [weak self] in self?.scheduleRefresh() }
        ca_addSystemListener(kAudioHardwarePropertyDefaultOutputDevice) { [weak self] in self?.scheduleRefresh() }

        let timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.pollBattery() }
        timer.tolerance = 15    // lets macOS combine the wake-up with others
        batteryTimer = timer
    }

    deinit { batteryTimer?.invalidate() }

    /// Debounced `refresh()` for CoreAudio listeners — short enough that lock
    /// enforcement still feels instant.
    private func scheduleRefresh() {
        pendingRefresh?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.refresh() }
        pendingRefresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: work)
    }

    /// Re-reads the full audio state from CoreAudio.
    func refresh() {
        pendingRefresh?.cancel()
        pendingRefresh = nil
        let outID = ca_defaultDevice(kAudioHardwarePropertyDefaultOutputDevice)
        outputName = ca_name(outID)
        outputIsBluetooth = isBluetooth(ca_transportType(outID))
        updateOutputVolumeState(outID)   // silent — no HUD on device refresh
        reconcileVolumeMonitor(outID)
        handleConnectTransition()
        headset.outputChanged(name: outputIsBluetooth ? outputName : nil, uid: ca_uid(outID))

        currentInputID = ca_defaultDevice(kAudioHardwarePropertyDefaultInputDevice)
        let oldInputs = inputDevices
        inputDevices = ca_allDevices()
            .filter { ca_hasInput($0) }
            .map { id in
                let t = ca_transportType(id)
                return Device(
                    id: id,
                    uid: ca_uid(id),
                    name: ca_name(id),
                    isBuiltIn: t == kAudioDeviceTransportTypeBuiltIn,
                    isBluetooth: isBluetooth(t),
                    isLastResort: ca_isLastResortInput(t))
            }
        reconcileRunningMonitors()
        reconcileProfileMonitor(outID)
        followPreferredMics(from: oldInputs)
        enforceLockIfNeeded()
        muter.sync(inputDevices, currentID: currentInputID)
        recomputeProfile()
        refreshBattery()
    }

    /// Keeps the badge roughly fresh. Reading most headsets starts a
    /// `system_profiler`, which is far more work than anything else done in the
    /// background, so that's every 5 minutes; opening the panel reads again. A
    /// headset without a level yet gets a few early retries.
    private func pollBattery() {
        guard outputIsBluetooth else { return }
        batteryTicks += 1
        if batteryTicks % 5 == 0 || (battery.isEmpty && batteryTicks <= 3) { refreshBattery(force: true) }
    }

    /// Refreshes the Bluetooth battery reading. Clears it immediately when the
    /// output isn't Bluetooth; otherwise reads on a background queue (the
    /// `system_profiler` fallback can block) and publishes back on the main thread.
    /// Unless `force`d, a read for the same device within `batteryMinInterval`
    /// is skipped, and only one read is ever in flight.
    func refreshBattery(force: Bool = false) {
        guard outputIsBluetooth else {
            if !battery.isEmpty { battery = BatteryReading() }
            lastBatteryRead = nil
            return
        }
        // The direct link gets changes pushed; ask anyway, in case one was missed.
        guard directBattery == nil else {
            headset.ask(.battery)
            return
        }
        let name = outputName
        if !force, let last = lastBatteryRead, last.name == name,
           Date().timeIntervalSince(last.at) < Self.batteryMinInterval { return }
        guard !batteryReadInFlight else { return }
        batteryReadInFlight = true
        lastBatteryRead = (name, Date())
        batteryQueue.async { [weak self] in
            let reading = bt_readBattery(matching: name)
            DispatchQueue.main.async {
                guard let self else { return }
                self.batteryReadInFlight = false
                // If the output changed while we were reading, drop the stale
                // result and read the new device instead.
                guard self.outputIsBluetooth, self.outputName == name else {
                    self.refreshBattery(force: true)
                    return
                }
                guard self.directBattery == nil else { return }
                // A headset often has no level yet right after connecting.
                if reading.isEmpty { self.lastBatteryRead = nil }
                if self.battery != reading { self.battery = reading }
                self.connectCard.update(battery: reading, for: name)
            }
        }
    }

    // MARK: - Direct FreeBuds link

    /// Battery levels from the headset itself; nil while the link has none.
    private var directBattery: BatteryReading? {
        guard let battery = headset.state.battery else { return nil }
        let reading = BatteryReading(battery, deviceName: outputName)
        return reading.isEmpty ? nil : reading
    }

    /// Spreads news from the headset to the badge, the connect card and the HUD.
    private func headsetChanged(from old: FreeBudsState) {
        let new = headset.state
        if new.battery != old.battery, let reading = directBattery {
            battery = reading
            connectCard.update(battery: reading, for: outputName)
        }
        // The card ignores quick reconnects, since Bluetooth links flap. Buds in
        // an open case are no glitch, though: someone just lifted the lid.
        if connectCardWasSkipped, new.battery?.lidIsOpen == true {
            connectCardWasSkipped = false
            connectCard.show(deviceName: outputName, battery: battery, skin: connectCardSkin,
                             photo: photo(of: outputName), force: true)
        }
        updateConnectCardDetails()

        // Confirm a switch made on the buds. Not the first reading, and not the
        // switching on and off the buds do by themselves around the case.
        if let noise = new.noiseControl, old.noiseControl != nil, noise != old.noiseControl,
           new.battery?.lidIsOpen != true, !connectCard.isShowing {
            headsetHUD.show(symbol: noise.symbol, title: noise.title, detail: noise.detailTitle)
        }
        if new.hosts != old.hosts { recomputeProfile() }
    }

    private func updateConnectCardDetails() {
        connectCard.update(budsInCase: headset.state.battery?.lidIsOpen == true,
                           gestureHint: headset.state.gestures.cardHint,
                           for: outputName)
    }

    // MARK: - Connect card (FreeBuds-style pop-up)

    /// Plays the connect card when the output just became a (different)
    /// Bluetooth headphone; dismisses it when the headphone goes away. The
    /// battery is usually not read yet — `refreshBattery` fills it in.
    private func handleConnectTransition() {
        let current: String? = outputIsBluetooth ? outputName : nil
        defer {
            lastBluetoothOutput = current
            didInitialRefresh = true
        }
        guard current != lastBluetoothOutput else { return }
        connectCardWasSkipped = false
        batteryTicks = 0
        if let name = current {
            guard didInitialRefresh, connectCardEnabled else { return }
            connectCardWasSkipped = !connectCard.show(deviceName: name, battery: BatteryReading(), skin: connectCardSkin,
                                                     photo: photo(of: name))
        } else {
            connectCard.dismiss()
        }
    }

    /// Replays the connect card on demand (panel header, settings, `--demo-card`). Uses
    /// the live headphone when there is one, else a sample reading; `headset` asks
    /// for a particular model, connected or not.
    func previewConnectCard(of headset: PhotographedHeadset? = nil) {
        if outputIsBluetooth, headset == nil || headset == PhotographedHeadset(deviceName: outputName) {
            connectCard.show(deviceName: outputName, battery: battery, skin: connectCardSkin,
                             photo: photo(of: outputName), loaded: !battery.isEmpty, force: true)
            updateConnectCardDetails()
            refreshBattery(force: true)   // the card may be waiting for a level
        } else {
            let name = "HUAWEI " + (headset ?? .freeBudsPro5).title
            let demo = BatteryReading(single: nil, left: 86, right: 79, caseLevel: 52, form: .earbuds,
                                      charging: [.chargingCase])
            connectCard.show(deviceName: name, battery: demo, skin: connectCardSkin, photo: photo(of: name), force: true)
            connectCard.update(budsInCase: true, gestureHint: [GestureSetting].cardHintSample, for: name)
        }
    }

    /// Switches the system default input device. Manual switches clear any
    /// pending auto-revert and dismiss the confirmation note.
    func selectInput(_ id: AudioDeviceID) {
        pendingRevert?.cancel()
        noticeHideWork?.cancel()
        autoRevertNotice = nil
        if ca_setDefaultInput(id) {
            currentInputID = id
        }
    }

    // MARK: - Preferred mics

    private var currentInput: Device? { inputDevices.first { $0.id == currentInputID } }

    /// The best of the preferred mics that's connected.
    var preferredInput: Device? { bestMic(of: preferredMics, in: inputDevices) }

    /// Remembers the mics to use instead of a Bluetooth one, best first (empty:
    /// automatic), and switches right away if that puts another one on top.
    func setPreferredMics(_ mics: [PreferredMic]) {
        let old = preferredInput
        preferredMics = mics
        UserDefaults.standard.set(mics.map { ["uid": $0.uid, "name": $0.name] }, forKey: Self.preferredMicsKey)
        if let best = preferredInput, best != old { switchUnlessInUse(to: best) }
    }

    /// Follows the list as mics come and go.
    private func followPreferredMics(from oldInputs: [Device]) {
        defer {
            lastInput = currentInput
            didFindInputs = true
        }
        guard didFindInputs else { return }
        switch micSwitch(from: oldInputs, oldInput: lastInput, to: inputDevices, preferred: preferredMics) {
        case .better(let mic): switchUnlessInUse(to: mic)
        case .replacement(let mic): if mic.id != currentInputID { selectInput(mic.id) }
        case nil: break
        }
    }

    /// Leaves a mic that's in use alone, so a call isn't cut over midway.
    private func switchUnlessInUse(to mic: Device) {
        guard mic.id != currentInputID, !ca_isRunningSomewhere(currentInputID) else { return }
        selectInput(mic.id)
    }

    // MARK: - Shortcuts

    /// Runs a global shortcut and confirms it at the top of the screen.
    func perform(_ action: ShortcutAction) {
        let loc = Localization.shared
        switch action {
        case .muteMic:
            setMicMuted(!micIsMuted)
        case .switchMic:
            guard let mic = nextMic(after: currentInput, in: inputDevices, preferred: preferredMics,
                                    allowingBluetooth: !lockBuiltInMic) else {
                showHUD("mic", loc.t("没有其他麦克风可切换", "No other mic to switch to"))
                return
            }
            selectInput(mic.id)
            if currentInputID == mic.id { showHUD("mic.fill", mic.name) }
        case .toggleBluetoothLock:
            lockBuiltInMic.toggle()
            showHUD(lockBuiltInMic ? "lock.fill" : "lock.open.fill",
                    lockBuiltInMic ? loc.t("已禁用蓝牙麦克风", "Bluetooth mic disabled")
                                   : loc.t("已允许蓝牙麦克风", "Bluetooth mic allowed"))
        }
    }

    private func showHUD(_ symbol: String, _ title: String, detail: String? = nil) {
        // Both live at the top-center; the feedback wins.
        if connectCard.isShowing { connectCard.dismiss() }
        headsetHUD.show(symbol: symbol, title: title, detail: detail)
    }

    /// Lets the app change mute states. Not done in `init`, because `--list` and
    /// `--watch` must leave the mics of a running FreeMic alone.
    func activateMuting() {
        muter.onUnmutedElsewhere = { [weak self] in self?.setMicMuted(false) }
        muter.activate()
        muter.sync(inputDevices, currentID: currentInputID)
    }

    /// Silences or reopens every mic, and says so.
    func setMicMuted(_ muted: Bool) {
        let loc = Localization.shared
        guard muted else {
            muter.unmute(inputDevices, currentID: currentInputID)
            micIsMuted = false
            showHUD("mic.fill", loc.t("麦克风已打开", "Mic on"))
            return
        }
        guard let missed = muter.mute(inputDevices, currentID: currentInputID) else {
            showHUD("exclamationmark.triangle.fill", loc.t("当前麦克风无法静音", "This mic can't be muted"))
            return
        }
        micIsMuted = true
        showHUD("mic.slash.fill", loc.t("麦克风已静音", "Mic muted"),
                detail: missed.isEmpty ? nil : loc.t("除了 ", "except ") + missed.joined(separator: loc.t("、", ", ")))
    }

    /// Reopens the mics without a word, on quitting.
    func releaseMute() {
        if micIsMuted { muter.unmute(inputDevices, currentID: currentInputID) }
    }

    // MARK: - Auto-revert (Plan B: detect mic release on the Bluetooth input)

    /// Keeps a `DeviceIsRunningSomewhere` listener attached to every Bluetooth
    /// input device, adding/removing as devices come and go.
    private func reconcileRunningMonitors() {
        let btInputs = Set(inputDevices.filter { $0.isBluetooth }.map { $0.id })

        for (id, block) in runningMonitors where !btInputs.contains(id) {
            ca_removeDeviceListener(id, kAudioDevicePropertyDeviceIsRunningSomewhere, block: block)
            runningMonitors[id] = nil
            runningState[id] = nil
        }
        for id in btInputs where runningMonitors[id] == nil {
            runningState[id] = ca_isRunningSomewhere(id)
            let block = ca_addDeviceListener(id, kAudioDevicePropertyDeviceIsRunningSomewhere) { [weak self] in
                self?.handleRunningChange(id)
            }
            runningMonitors[id] = block
        }
    }

    /// Fires on a monitored device's running-state change. A `true → false`
    /// transition means the headset mic was just released.
    private func handleRunningChange(_ id: AudioDeviceID) {
        let nowRunning = ca_isRunningSomewhere(id)
        let wasRunning = runningState[id] ?? false
        runningState[id] = nowRunning
        recomputeProfile()   // keep the A2DP/HFP state + offender banner live
        guard wasRunning, !nowRunning else { return }
        scheduleAutoRevert()
    }

    // MARK: - A2DP / HFP profile awareness

    /// Telephony-rate ceiling: a Bluetooth output below this is in call mode
    /// (HFP), not music mode (A2DP). 44.1↔48kHz renegotiation stays above it.
    private static let hfpSampleRateCeiling: Double = 32_000

    /// Recomputes the profile from two independent live signals:
    ///  1. any Bluetooth *input* running IO — a mic grab forces HFP immediately,
    ///  2. the Bluetooth *output* sitting at a telephony sample rate.
    /// Either alone is sufficient, so brief windows where one signal lags the
    /// other are still covered.
    ///
    /// Signal 2 alone is ambiguous on dual-connected buds: the call may be on
    /// the phone. If this Mac isn't even playing to the headset, it is. If it
    /// is playing (some apps hold the output open while paused), the headset can
    /// tell when the direct link is up, but its answer trails the rate change —
    /// so ask, and hold the alarm for a moment.
    private func recomputeProfile() {
        guard outputIsBluetooth else {
            endCallCheck()
            updateBluetoothMicActivity(false)
            applyProfile(.notBluetooth)
            return
        }
        let outID = ca_defaultDevice(kAudioHardwarePropertyDefaultOutputDevice)
        let rate = ca_nominalSampleRate(outID)
        let telephonyRate = rate > 0 && rate < Self.hfpSampleRateCeiling
        let micBusy = inputDevices.contains { $0.isBluetooth && runningState[$0.id] == true }
        updateBluetoothMicActivity(micBusy)

        guard telephonyRate, !micBusy else {
            endCallCheck()
            applyProfile(micBusy ? .hfp : .a2dp)
            return
        }
        if !ca_isRunningSomewhere(outID) {
            endCallCheck()
            applyProfile(.busyElsewhere)
        } else if headset.otherHostInUse != nil {
            applyProfile(.busyElsewhere)
        } else if headset.status == .ready, !callCheckIsDone {
            startCallCheck()
        } else {
            applyProfile(.hfp)
        }
    }

    /// Asks the headset who is using it. A new answer re-runs `recomputeProfile`
    /// by itself; the deadline settles the case where nothing new comes back.
    private func startCallCheck() {
        guard callCheck == nil else { return }
        let deadline = DispatchWorkItem { [weak self] in
            self?.callCheckIsDone = true
            self?.recomputeProfile()
        }
        callCheck = deadline
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: deadline)
        headset.ask(.hosts)
    }

    private func endCallCheck() {
        callCheck?.cancel()
        callCheck = nil
        callCheckIsDone = false
    }

    /// Keeps the microphone-specific state separate from the output profile.
    /// In particular, an output-only app can negotiate a 16kHz HFP route while
    /// every input stream remains idle.
    private func updateBluetoothMicActivity(_ isRunning: Bool) {
        guard isRunning != bluetoothMicIsRunning else { return }
        bluetoothMicIsRunning = isRunning

        if isRunning {
            updateHFPMicUsers()
            // Process-object attribution can appear shortly after the device's
            // running flag, so retry once while the mic is still genuinely busy.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                guard let self, self.bluetoothMicIsRunning, self.hfpMicUsers.isEmpty else { return }
                self.updateHFPMicUsers()
            }
        } else {
            rememberCurrentHFPMicUsers()
            hfpMicUsers = []
        }
    }

    /// Publishes a profile change and runs its side effects: the "last grab"
    /// note on leaving HFP and the degradation notification (only on a live
    /// A2DP → HFP flip — not for the state discovered at launch). Microphone
    /// attribution follows its own activity signal above.
    private func applyProfile(_ new: HeadphoneProfile) {
        let old = headphoneProfile
        guard new != old else { return }
        headphoneProfile = new

        if new == .hfp {
            if old == .a2dp || old == .busyElsewhere { notifyHFPDegraded() }
        } else if old == .hfp {
            rememberCurrentHFPMicUsers()
            hfpMicUsers = []
        }
    }

    private func rememberCurrentHFPMicUsers() {
        guard !hfpMicUsers.isEmpty else { return }
        let time = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .short)
        lastHFPNote = hfpMicUsers.joined(separator: "、") + " · " + time
    }

    /// Fills `hfpMicUsers` with the names of processes running input on any
    /// Bluetooth mic right now. Empty when nothing identifiable shows up
    /// (e.g. the grabber is a faceless system daemon).
    private func updateHFPMicUsers() {
        let busyBTInputs = inputDevices.filter {
            $0.isBluetooth && (runningState[$0.id] ?? ca_isRunningSomewhere($0.id))
        }
        var names: [String] = []
        for dev in busyBTInputs {
            for user in audioProcessesRunningInput(on: dev.id) where !names.contains(user.name) {
                names.append(user.name)
            }
        }
        hfpMicUsers = names
    }

    /// Binds the sample-rate and output-running listeners to the current output
    /// device, re-binding whenever that device changes.
    private func reconcileProfileMonitor(_ outID: AudioDeviceID) {
        guard outID != profileMonitorID else { return }
        if let block = profileListener {
            ca_removeDeviceListener(profileMonitorID, kAudioDevicePropertyNominalSampleRate, block: block)
            profileListener = nil
        }
        if let block = outputRunningListener {
            ca_removeDeviceListener(profileMonitorID, kAudioDevicePropertyDeviceIsRunningSomewhere, block: block)
            outputRunningListener = nil
        }
        profileMonitorID = outID
        guard outID != 0 else { return }
        profileListener = ca_addDeviceListener(outID, kAudioDevicePropertyNominalSampleRate) { [weak self] in
            self?.recomputeProfile()
        }
        outputRunningListener = ca_addDeviceListener(outID, kAudioDevicePropertyDeviceIsRunningSomewhere) { [weak self] in
            self?.recomputeProfile()
        }
    }

    /// Posts the "dropped into HFP" notification, requesting permission lazily
    /// on the very first event. No-op when the setting is off or when running
    /// unbundled (a bare SPM debug binary has no notification identity).
    private func notifyHFPDegraded() {
        guard hfpNotifyEnabled else { return }
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        let micWasRunning = bluetoothMicIsRunning
        let micUser = hfpMicUsers.first
        let deliver = {
            let loc = Localization.shared
            let content = UNMutableNotificationContent()
            content.title = "FreeMic · " + loc.t("音质已降级（HFP）", "Audio degraded (HFP)")
            if micWasRunning {
                let who = micUser ?? loc.t("某个 App", "An app")
                content.body = String(
                    format: loc.t("%@ 正在占用耳机麦克风", "%@ is using the headphone mic"),
                    who)
            } else {
                content.body = loc.t(
                    "蓝牙输出已切换到电话音质模式，未检测到麦克风占用",
                    "Bluetooth output switched to call quality; no mic use detected")
            }
            content.sound = nil   // silent — the user is likely on a call already
            center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
        }
        if didRequestNotifyAuth {
            center.getNotificationSettings { settings in
                if settings.authorizationStatus == .authorized { deliver() }
            }
        } else {
            didRequestNotifyAuth = true
            center.requestAuthorization(options: [.alert]) { granted, _ in
                if granted { deliver() }
            }
        }
    }

    /// Debounce: Bluetooth HFP→A2DP teardown is jittery, and apps briefly drop
    /// the mic mid-meeting. Wait, then re-check the device is genuinely idle.
    private func scheduleAutoRevert() {
        guard autoRevertEnabled else { return }
        pendingRevert?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.performAutoRevertIfIdle() }
        pendingRevert = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)
    }

    private func performAutoRevertIfIdle() {
        guard autoRevertEnabled else { return }
        // Only act when the *current* default input is a Bluetooth device…
        guard let current = inputDevices.first(where: { $0.id == currentInputID }),
              current.isBluetooth else { return }
        // …that is genuinely idle now (a new call may have started during the wait)…
        guard !ca_isRunningSomewhere(currentInputID) else { return }
        // …and there's another mic to fall back to.
        guard let target = fallbackMic(in: inputDevices, preferred: preferredMics) else { return }

        selectInput(target.id)
        flashAutoRevertNotice(target.name)
    }

    private func flashAutoRevertNotice(_ name: String) {
        autoRevertNotice = name
        noticeHideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.autoRevertNotice = nil }
        noticeHideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: work)
    }

    // MARK: - Volume HUD (Dynamic-Island-style overlay on volume changes)

    /// Reads the current output volume / mute into the published state without
    /// triggering the HUD (used by `refresh`).
    private func updateOutputVolumeState(_ outID: AudioDeviceID) {
        if let v = ca_outputVolume(outID) {
            outputVolume = Double(v)
            outputHasVolume = true
        } else {
            outputHasVolume = false
        }
        outputMuted = ca_outputMuted(outID)
    }

    /// Binds volume / mute listeners to the current default output device,
    /// re-binding whenever that device changes.
    private func reconcileVolumeMonitor(_ outID: AudioDeviceID) {
        guard outID != volumeMonitorID else { return }
        for (sel, scope, block) in volumeListeners {
            ca_removeDeviceListener(volumeMonitorID, sel, scope: scope, block: block)
        }
        volumeListeners.removeAll()
        volumeMonitorID = outID
        guard outID != 0 else { return }

        let specs: [(AudioObjectPropertySelector, AudioObjectPropertyScope)] = [
            (kVirtualMainVolumeSelector, kAudioObjectPropertyScopeOutput),
            (kAudioDevicePropertyVolumeScalar, kAudioObjectPropertyScopeOutput),
            (kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput),
        ]
        for (sel, scope) in specs {
            let block = ca_addDeviceListener(outID, sel, scope: scope) { [weak self] in
                self?.handleVolumeChange(outID)
            }
            volumeListeners.append((sel, scope, block))
        }
    }

    /// Fires on an actual volume / mute change on the current output device —
    /// updates state and, if the value really moved, shows the HUD.
    private func handleVolumeChange(_ outID: AudioDeviceID) {
        guard outID == volumeMonitorID else { return }
        let newVolume = ca_outputVolume(outID)
        let newMuted = ca_outputMuted(outID)
        let volumeMoved = newVolume.map { abs(Double($0) - outputVolume) > 0.0005 } ?? false
        let changed = volumeMoved || newMuted != outputMuted

        if let v = newVolume {
            outputVolume = Double(v)
            outputHasVolume = true
        }
        outputMuted = newMuted

        guard changed, outputHasVolume, volumeHUDEnabled else { return }
        // Both live at the top-center; the volume feedback wins.
        if connectCard.isShowing { connectCard.dismiss() }
        volumeHUD.show(deviceName: outputName,
                       volume: outputVolume,
                       muted: outputMuted,
                       symbol: outputSymbolName)
    }

    // MARK: - Lock (never use a Bluetooth mic)

    /// If lock mode is on and the current input is a Bluetooth mic, immediately
    /// switch to the fallback mic — any other mic at all, if need be. Returns true if it switched.
    @discardableResult
    private func enforceLockIfNeeded() -> Bool {
        guard lockBuiltInMic else { return false }
        guard let current = inputDevices.first(where: { $0.id == currentInputID }),
              current.isBluetooth else { return false }
        guard let target = fallbackMic(in: inputDevices, preferred: preferredMics, allowingLastResort: true)
        else { return false }
        selectInput(target.id)
        flashAutoRevertNotice(target.name)
        return true
    }

    private func isBluetooth(_ t: UInt32) -> Bool {
        t == kAudioDeviceTransportTypeBluetooth || t == kAudioDeviceTransportTypeBluetoothLE
    }

    /// Prints the current state to stdout — used by the `--list` debug flag.
    func printDebug() {
        print("BT mic lock   : \(lockBuiltInMic ? "on" : "off")")
        print("Auto-revert   : \(autoRevertEnabled ? "on" : "off")")
        let preferred = preferredMics.map { $0.name + ($0.find(in: inputDevices) == nil ? " (not connected)" : "") }
        print("Preferred mics: \(preferred.isEmpty ? "automatic" : preferred.joined(separator: " > "))")
        let outID = ca_defaultDevice(kAudioHardwarePropertyDefaultOutputDevice)
        let vol = ca_outputVolume(outID).map { "\(Int(($0 * 100).rounded()))%" } ?? "n/a"
        print("Output device : \(ca_name(outID))  (bluetooth=\(isBluetooth(ca_transportType(outID))) volume=\(vol))")
        if isBluetooth(ca_transportType(outID)) {
            let rate = ca_nominalSampleRate(outID)
            let rateStr = rate > 0 ? "\(Int(rate)) Hz" : "n/a"
            let desc: String
            switch headphoneProfile {
            case .a2dp: desc = "A2DP（高音质）"
            case .hfp: desc = "HFP（通话模式 · 音质降级）"
            case .busyElsewhere: desc = "HFP（另一台设备正在使用耳机）"
            case .notBluetooth: desc = "n/a"
            }
            print("Profile       : \(desc)  (output rate \(rateStr))")
            if !hfpMicUsers.isEmpty {
                print("Mic holders   : \(hfpMicUsers.joined(separator: ", "))")
            }
            let b = bt_readBattery(matching: ca_name(outID))
            let parts = [
                b.single.map { "main=\($0)%" },
                b.left.map { "L=\($0)%" },
                b.right.map { "R=\($0)%" },
                b.caseLevel.map { "case=\($0)%" },
            ].compactMap { $0 }
            let form: String
            switch b.form {
            case .earbuds: form = "earbuds(分体)"
            case .overEar: form = "over-ear(头戴)"
            case .unknown: form = "unknown"
            }
            print("Battery       : \(parts.isEmpty ? "n/a" : parts.joined(separator: " "))  form=\(form)")
        }
        let inID = ca_defaultDevice(kAudioHardwarePropertyDefaultInputDevice)
        print("Current input : \(ca_name(inID))")
        print("Input devices :")
        var hijackers: [String] = []
        for d in ca_allDevices() where ca_hasInput(d) {
            let t = ca_transportType(d)
            let mark = d == inID ? "✔︎" : " "
            let bt = isBluetooth(t)
            let running = ca_isRunningSomewhere(d)
            print("  \(mark) \(ca_name(d))  (builtin=\(t == kAudioDeviceTransportTypeBuiltIn) bt=\(bt) running=\(running))")
            // The smoking gun: a Bluetooth mic that's *running* while NOT the system
            // default input means some app opened it directly. That alone forces the
            // headset into HFP (low-quality output) — and the Bluetooth-mic lock, which
            // only governs the *default* input, can't prevent it. Name the process.
            if bt, running, d != inID {
                let users = audioProcessesRunningInput(on: d)
                let who = users.isEmpty
                    ? "未识别进程"
                    : users.map { "\($0.name) (pid \($0.pid))" }.joined(separator: ", ")
                hijackers.append("\(ca_name(d)) ← \(who)")
            }
        }
        if !hijackers.isEmpty {
            print("⚠️  HFP suspect : \(hijackers.joined(separator: "; "))")
            print("                蓝牙麦正被占用但不是默认输入 —— 某个 App 直接打开了它，")
            print("                强制耳机进入 HFP、压低输出音量。锁「默认输入」拦不住它。")
            print("                把该 App 的麦克风改成内置麦，或等它结束占用。")
        }
    }
}
