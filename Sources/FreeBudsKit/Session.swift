/// Talks to one headset over an already open channel: asks every query once,
/// then keeps `state` current from the packets the headset pushes on its own.
///
/// Knows nothing about Bluetooth or threads — bytes go out through `send`,
/// timers through `after` — so all of it can be tested without a headset.
public final class FreeBudsSession {
    public private(set) var state = FreeBudsState()

    /// Called after a packet changed `state`, with the value before it.
    public var onChange: (_ old: FreeBudsState) -> Void = { _ in }
    /// One line per packet for the diagnostics report, device names and
    /// addresses masked.
    public var onTrace: (String) -> Void = { _ in }
    /// Whether the headset has answered at all, i.e. this is the right channel.
    public private(set) var hasReplied = false

    private let model: FreeBudsModel
    private let send: ([UInt8]) -> Void
    private let after: (_ seconds: Double, _ work: @escaping () -> Void) -> Void

    private var decoder = FrameDecoder()
    private var queue: [FreeBudsQuery] = []
    private var current: FreeBudsQuery?
    private var alreadyRetried: Set<FreeBudsQuery> = []
    /// Bumped with every request, so a timeout can tell it's no longer wanted.
    private var requestID = 0
    /// Rows of the device list received so far, by position.
    private var hostRows: [Int: FreeBudsHost] = [:]

    /// Models skip queries they don't support, so silence is normal.
    static let replyTimeout = 1.5

    public init(model: FreeBudsModel,
                send: @escaping ([UInt8]) -> Void,
                after: @escaping (_ seconds: Double, _ work: @escaping () -> Void) -> Void) {
        self.model = model
        self.send = send
        self.after = after
    }

    /// Reads everything once. Requests go out one at a time.
    public func start() {
        queue = FreeBudsQuery.allCases
        sendNext()
    }

    /// Asks one thing now, ahead of what `start` still has to get through: a
    /// model that skips queries can keep that going for many seconds.
    public func ask(_ query: FreeBudsQuery) {
        queue.removeAll { $0 == query }
        queue.insert(query, at: 0)
        sendNext()
    }

    public func receive(_ bytes: [UInt8]) {
        for frame in decoder.push(bytes) {
            hasReplied = true
            onTrace("← " + frame.summary)
            let isWholeAnswer = apply(frame)
            if isWholeAnswer, let current, current.request.command == frame.command {
                alreadyRetried.remove(current)
                finish()
            }
        }
    }

    // MARK: - Requests

    private func sendNext() {
        guard current == nil, !queue.isEmpty else { return }
        let query = queue.removeFirst()
        current = query
        requestID += 1
        if query == .hosts { hostRows = [:] }

        let request = query.request
        onTrace("→ " + request.summary)
        send(request.bytes)

        let id = requestID
        after(Self.replyTimeout) { [weak self] in
            guard let self, self.requestID == id, self.current == query else { return }
            self.giveUp(on: query)
        }
    }

    /// Unanswered queries get one more try, after everything else.
    private func giveUp(on query: FreeBudsQuery) {
        if query == .hosts { publishHosts() }       // better a partial list than none
        if alreadyRetried.insert(query).inserted { queue.append(query) }
        finish()
    }

    private func finish() {
        current = nil
        sendNext()
    }

    // MARK: - Packets

    /// Folds a packet into `state`. False if more packets belong to this answer.
    private func apply(_ frame: Frame) -> Bool {
        switch frame.command {
        case Command.battery, Command.batteryChanged:
            update { readBattery(frame, into: &$0.battery) }
        case Command.noiseControl:
            // Field 1: level, then mode.
            if let value = frame[1], value.count == 2,
               let noise = NoiseControl(level: value[0], mode: value[1]) {
                update { $0.noiseControl = noise }
            }
        case Command.budsEvent:
            if frame.byte(1) != nil { ask(.noiseControl) }
        case Command.doubleTap:
            set(GestureSetting(.doubleTap, left: tap(frame.byte(1)), right: tap(frame.byte(2))))
        case Command.tripleTap:
            set(GestureSetting(.tripleTap, left: tap(frame.byte(1)), right: tap(frame.byte(2))))
        case Command.longPress:
            set(GestureSetting(.longPress, left: press(frame.byte(1)), right: press(frame.byte(2))))
        case Command.swipe:
            let both = swipe(frame.byte(1))
            set(GestureSetting(.swipe, left: both, right: both))
        case Command.pinch:
            guard frame.byte(1) == 3, frame.byte(2) == 0 else { break }     // hold, outside a call
            set(GestureSetting(.pinchHold, left: pinch(frame.byte(3)), right: pinch(frame.byte(4))))
        case Command.host:
            return readHost(frame)
        case Command.hostsChanged:
            ask(.hosts)
        default:
            break
        }
        return true
    }

    private func update(_ change: (inout FreeBudsState) -> Void) {
        let old = state
        change(&state)
        if state != old { onChange(old) }
    }

    /// Packets carry only what they have to say, so absent fields keep their value.
    private func readBattery(_ frame: Frame, into battery: inout FreeBudsBattery?) {
        func level(_ byte: UInt8) -> Int? { (1...100).contains(byte) ? Int(byte) : nil }

        var new = battery ?? FreeBudsBattery()
        if let value = frame.byte(1) { new.overall = level(value) }
        if model.hasSeparateBuds {
            if let levels = frame[2], levels.count == 3 {
                new.left.level = level(levels[0])
                new.right.level = level(levels[1])
                new.chargingCase.level = level(levels[2])
            }
            if let charging = frame[3], charging.count == 3 {
                new.left.isCharging = charging[0] == 1
                new.right.isCharging = charging[1] == 1
                new.chargingCase.isCharging = charging[2] == 1
            }
            if let inCase = frame[5], inCase.count == 2 {
                new.left.inCaseFlag = inCase[0] == 1
                new.right.inCaseFlag = inCase[1] == 1
            }
        }
        battery = new
    }

    /// Device list: field 2 row count, 3 row number, 4 address, 5 state, 9 name.
    private func readHost(_ frame: Frame) -> Bool {
        guard let count = frame.byte(2), let row = frame.byte(3), let rawState = frame.byte(5),
              let address = frame[4].flatMap(BluetoothAddress.init(bytes:)) else { return false }
        let name = String(decoding: frame[9] ?? [], as: UTF8.self)
        hostRows[Int(row)] = FreeBudsHost(name: name, address: address, rawState: rawState)
        guard hostRows.count >= Int(count) else { return false }
        publishHosts()
        return true
    }

    private func publishHosts() {
        guard !hostRows.isEmpty else { return }
        let hosts = hostRows.sorted { $0.key < $1.key }.map(\.value)
        hostRows = [:]
        update { $0.hosts = hosts }
    }

    // MARK: - Gestures

    private func set(_ setting: GestureSetting?) {
        guard let setting else { return }
        update { state in
            let new = setting.gesture == .pinchHold ? GestureSetting.shortPinches + [setting] : [setting]
            let kept = state.gestures.filter { old in !new.contains { $0.gesture == old.gesture } }
            state.gestures = (kept + new).sorted { $0.gesture.rawValue < $1.gesture.rawValue }
        }
    }

    // Each kind of gesture numbers its actions differently; 0xFF (-1) is always "off".

    private func tap(_ code: UInt8?) -> GestureSetting.Action? {
        switch code {
        case 0xFF: return .off
        case 0: return .assistant
        case 1: return .playPause
        case 2: return .next
        case 7: return .previous
        default: return nil
        }
    }

    private func press(_ code: UInt8?) -> GestureSetting.Action? {
        switch code {
        case 0xFF: return .off
        case 0: return .assistant
        case 10: return .noiseControl
        case 18: return .volumeUp
        case 19: return .volumeDown
        default: return nil
        }
    }

    private func pinch(_ code: UInt8?) -> GestureSetting.Action? {
        switch code {
        case 0xFF: return .off
        case 5: return .assistant
        case 6: return .noiseControl
        default: return nil
        }
    }

    private func swipe(_ code: UInt8?) -> GestureSetting.Action? {
        switch code {
        case 0xFF: return .off
        case 0: return .volume
        default: return nil
        }
    }
}

extension Frame {
    /// `0108 1=5a 2=5a5546` — for the diagnostics report. The device list's
    /// addresses (field 4) and names (field 9) are reduced to their size, and so
    /// is anything long: that's text or blobs, which may identify the owner.
    var summary: String {
        func hex(_ bytes: [UInt8]) -> String {
            bytes.map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
        }
        let parts = fields.map { field -> String in
            let isPersonal = command == Command.host && (field.tag == 4 || field.tag == 9)
            let isHidden = !field.value.isEmpty && (isPersonal || field.value.count > 13)
            return "\(field.tag)=" + (isHidden ? "<\(field.value.count)B>" : hex(field.value))
        }
        return ([hex([UInt8(command >> 8), UInt8(command & 0xFF)])] + parts).joined(separator: " ")
    }
}
