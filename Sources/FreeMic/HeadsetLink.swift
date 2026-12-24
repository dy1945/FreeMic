import AppKit
import Combine
import CoreBluetooth
import FreeBudsKit
import IOBluetooth

/// Reads battery, noise control, gestures and dual-connection state straight
/// from a Huawei headset, over a side channel next to the audio link.
///
/// Read-only and opt-in: until the user switches it on, no Bluetooth API is
/// touched, so nobody else ever sees the permission prompt. Main thread only.
final class HeadsetLink: NSObject, ObservableObject, CBCentralManagerDelegate {
    enum Status: Equatable {
        case off                // switched off, or the output isn't a Huawei headset
        case needsPermission
        case connecting
        case ready
    }

    /// Setting: connect to supported headsets. Persisted; defaults OFF.
    @Published var enabled: Bool {
        didSet {
            UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
            reconcile()
        }
    }
    private static let enabledKey = "freeBudsDirectLink"

    @Published private(set) var status = Status.off
    @Published private(set) var state = FreeBudsState()

    /// Called after `state` changed because of the headset, with the old value.
    /// Not called when the state is cleared on disconnect.
    var onChange: (_ old: FreeBudsState) -> Void = { _ in }

    private struct Output: Equatable {
        let name: String
        let uid: String
        let model: FreeBudsModel
    }

    /// The current audio output, when it's a headset we can talk to.
    @Published private var output: Output?
    private var isActive = false
    private var central: CBCentralManager?
    private var channel: HeadsetChannel?
    private var session: FreeBudsSession?
    /// This Mac's Bluetooth address, to find it in the headset's device list.
    private var ownAddress: BluetoothAddress?
    private var readySince: Date?
    private var failures = 0
    /// Most models use channel 1, a few older ones 16.
    private var fallbackID: BluetoothRFCOMMChannelID = 1
    private var pendingWork: DispatchWorkItem?

    private var log: [String] = []
    private static let logLimit = 200
    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()

    override init() {
        enabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        super.init()
    }

    /// Whether the current output is a headset this can work with.
    var isSupported: Bool { output != nil }

    /// Starts honouring the setting. Separate from `init` so the command-line
    /// modes (`--list`, `--watch`) never connect: Bluetooth permission would be
    /// charged to the terminal, which macOS may kill for not declaring it.
    func activate() {
        isActive = true
        reconcile()
    }

    /// Tells the link which Bluetooth headset is the output now (nil: none).
    func outputChanged(name: String?, uid: String) {
        let new = name.flatMap { name in
            FreeBudsModel(deviceName: name).map { Output(name: name, uid: uid, model: $0) }
        }
        guard new != output else { return }
        disconnect()
        output = new
        reconcile()
    }

    func ask(_ query: FreeBudsQuery) { session?.ask(query) }

    /// The other device using the headset right now, going by the headset's own
    /// list. nil when there is none — or when this Mac isn't in the list, since
    /// then there's no telling which entry is somebody else.
    var otherHostInUse: FreeBudsHost? { otherHosts.first(where: \.isInUse) }

    /// Connected devices other than this Mac.
    var otherHosts: [FreeBudsHost] {
        guard let own = ownAddress, state.hosts.contains(where: { $0.address.matches(own) }) else { return [] }
        return state.hosts.filter { $0.isConnected && !$0.address.matches(own) }
    }

    // MARK: - Connecting

    private func reconcile() {
        guard isActive, enabled, output != nil else {
            disconnect()
            return
        }
        guard channel == nil, pendingWork == nil else { return }
        connect()
    }

    private func connect() {
        guard let output else { return }
        guard let central else {
            // macOS kills apps that use Bluetooth without declaring why, which
            // is the case for a bare `swift run` binary.
            guard Bundle.main.object(forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription") != nil else { return }
            // Raises the permission prompt; continues in `centralManagerDidUpdateState`.
            status = .connecting
            self.central = CBCentralManager(delegate: self, queue: nil,
                                            options: [CBCentralManagerOptionShowPowerAlertKey: false])
            return
        }
        guard central.state == .poweredOn else {
            status = central.state == .unauthorized ? .needsPermission : .connecting
            return
        }

        status = .connecting
        guard let device = connectedDevice(for: output) else {
            retry(because: "headset not found among connected devices")
            return
        }
        ownAddress = (IOBluetoothHostController.default()?.addressAsString())
            .flatMap(BluetoothAddress.init(findingIn:))

        let channel = HeadsetChannel(device: device, fallbackID: fallbackID, refreshesServices: failures > 0)
        let session = FreeBudsSession(
            model: output.model,
            send: { [weak channel] in channel?.send($0) },
            after: { seconds, work in DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work) })
        session.onTrace = { [weak self] in self?.note($0) }
        session.onChange = { [weak self, weak session] old in
            guard let self, let session, self.session === session else { return }
            self.state = session.state
            self.onChange(old)
        }
        channel.onOpen = { [weak self, weak channel] in
            self?.note("channel \(channel?.id ?? 0) open")
            session.start()
            self?.expectReply()
        }
        channel.onData = { [weak self, weak session] bytes in
            guard let self, let session else { return }
            session.receive(bytes)
            guard session.hasReplied, self.session === session, self.status != .ready else { return }
            self.pendingWork?.cancel()
            self.pendingWork = nil
            self.readySince = Date()
            self.status = .ready
        }
        channel.onFailure = { [weak self] in self?.retry(because: $0) }
        self.channel = channel
        self.session = session
        note("connecting to \(output.name)")
        channel.open()
    }

    /// An open channel that never answers is the wrong one, or not talking to us.
    private func expectReply() {
        schedule(after: 6) { $0.retry(because: "no reply") }
    }

    private func retry(because reason: String) {
        note("not connected: \(reason)")
        // Only a link that lasted counts as a success. One that drops right away
        // may be losing the channel to Huawei's phone app, so back off then too.
        if let readySince, Date().timeIntervalSince(readySince) > 60 { failures = 0 }
        if readySince == nil { fallbackID = fallbackID == 1 ? 16 : 1 }
        closeChannel()
        status = .connecting
        failures += 1
        schedule(after: min(60, pow(2, Double(failures)))) { $0.connect() }    // 2, 4, 8 … 60 s
    }

    private func disconnect() {
        pendingWork?.cancel()
        pendingWork = nil
        failures = 0
        closeChannel()
        if status != .off { status = .off }
    }

    private func closeChannel() {
        channel?.close()
        channel = nil
        session = nil
        readySince = nil
        if state != FreeBudsState() { state = FreeBudsState() }
    }

    /// There's at most one thing to wait for: the headset's reply or the next retry.
    private func schedule(after delay: TimeInterval, _ work: @escaping (HeadsetLink) -> Void) {
        pendingWork?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingWork = nil
            work(self)
        }
        pendingWork = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    /// The headset behind an audio output, if it's connected. Never anything
    /// else: opening a channel to a headset that isn't connected would page it,
    /// possibly pulling it away from the phone.
    private func connectedDevice(for output: Output) -> IOBluetoothDevice? {
        // CoreAudio's ID for a Bluetooth device contains its address. That isn't
        // documented, so fall back to the name.
        if let address = BluetoothAddress(findingIn: output.uid),
           let device = IOBluetoothDevice(addressString: address.description),
           device.isConnected() { return device }
        let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []
        return paired.first { $0.isConnected() && $0.name == output.name }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        note("Bluetooth state \(central.state.rawValue)")
        if central.state != .poweredOn { closeChannel() }
        reconcile()
    }

    // MARK: - Diagnostics

    private func note(_ line: String) {
        log.append(Self.clock.string(from: Date()) + "  " + line)
        if log.count > Self.logLimit { log.removeFirst(log.count - Self.logLimit) }
    }

    /// Plain-text report for the clipboard: what the headset said, minus the
    /// names and addresses of the devices it's paired with.
    var report: String {
        func describe(_ part: FreeBudsBattery.Part) -> String {
            let level = part.level.map { "\($0)%" } ?? "?"
            let place = part.isInCase.map { $0 ? " in case" : " out" } ?? ""
            return level + (part.isCharging ? " charging" : "") + place
        }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        var lines = [
            "FreeMic \(version) · macOS \(ProcessInfo.processInfo.operatingSystemVersionString)",
            "Headset: \(output?.name ?? "none")",
            "Link: \(enabled ? "\(status)" : "disabled"), failures \(failures)",
        ]
        if let battery = state.battery {
            lines.append("Battery: L \(describe(battery.left)) · R \(describe(battery.right))"
                + " · case \(describe(battery.chargingCase)) · overall \(battery.overall.map(String.init) ?? "?")")
        }
        if let noise = state.noiseControl {
            lines.append("Noise control: \(noise.mode) \(noise.detail.map { "\($0)" } ?? "")")
        }
        for gesture in state.gestures where !gesture.isFactoryDefault {
            lines.append("Gesture: \(gesture.gesture) L \(gesture.left.map { "\($0)" } ?? "?")"
                + " R \(gesture.right.map { "\($0)" } ?? "?")")
        }
        for host in state.hosts {
            let isMac = ownAddress.map(host.address.matches) ?? false
            lines.append("Host: \(isMac ? "this Mac" : "other device") · state \(host.rawState)")
        }
        return (lines + ["", "Log:"] + log).joined(separator: "\n")
    }

    func copyReport() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report, forType: .string)
    }
}
