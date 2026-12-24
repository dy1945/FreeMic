import Foundation
import IOBluetooth

/// The headset's serial (SPP) data channel: opens it, then passes raw bytes
/// both ways. Main thread only — IOBluetooth delivers its callbacks on the run
/// loop that opened the channel. One use each: once closed, make a new one.
final class HeadsetChannel: NSObject, IOBluetoothRFCOMMChannelDelegate {
    var onOpen: () -> Void = {}
    var onData: ([UInt8]) -> Void = { _ in }
    /// Not called after `close()`.
    var onFailure: (String) -> Void = { _ in }

    private let device: IOBluetoothDevice
    /// Channel to try when the headset's service list doesn't name one.
    private let fallbackID: BluetoothRFCOMMChannelID
    /// Ask the headset for its service list even if macOS has one cached.
    private let refreshesServices: Bool
    private var channel: IOBluetoothRFCOMMChannel?
    private(set) var id: BluetoothRFCOMMChannelID = 0
    private var isFinished = false

    private static let openTimeout: TimeInterval = 10

    init(device: IOBluetoothDevice, fallbackID: BluetoothRFCOMMChannelID, refreshesServices: Bool) {
        self.device = device
        self.fallbackID = fallbackID
        self.refreshesServices = refreshesServices
    }

    func open() {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.openTimeout) { [weak self] in
            guard let self, self.channel?.isOpen() != true else { return }
            self.fail("timed out")
        }
        // macOS usually has the service list from pairing.
        if !refreshesServices, let id = serialPortID {
            open(id)
        } else if device.performSDPQuery(self) != kIOReturnSuccess {
            open(serialPortID ?? fallbackID)
        }
    }

    func send(_ bytes: [UInt8]) {
        guard let channel else { return }
        // IOBluetooth doesn't say whether it copies, so the buffer lives until
        // `rfcommChannelWriteComplete` hands it back as the refcon.
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: bytes.count, alignment: 1)
        buffer.copyMemory(from: bytes, byteCount: bytes.count)
        if channel.writeAsync(buffer, length: UInt16(bytes.count), refcon: buffer) != kIOReturnSuccess {
            buffer.deallocate()
        }
    }

    /// Closes this channel only; the headset itself stays connected.
    func close() {
        isFinished = true
        channel?.setDelegate(nil)
        channel?.close()
        channel = nil
    }

    /// The channel number of the "Serial Port" service in the cached service list.
    private var serialPortID: BluetoothRFCOMMChannelID? {
        guard let uuid = IOBluetoothSDPUUID(uuid16: 0x1101),
              let record = device.getServiceRecord(for: uuid) else { return nil }
        var id: BluetoothRFCOMMChannelID = 0
        return record.getRFCOMMChannelID(&id) == kIOReturnSuccess ? id : nil
    }

    private func open(_ id: BluetoothRFCOMMChannelID) {
        guard !isFinished else { return }
        self.id = id
        // Through a local: the callback may come before this call returns, and
        // must be free to touch `channel`.
        var opened: IOBluetoothRFCOMMChannel?
        let status = device.openRFCOMMChannelAsync(&opened, withChannelID: id, delegate: self)
        guard !isFinished else { return }
        channel = opened
        if status != kIOReturnSuccess { fail("channel \(id): \(Self.describe(status))") }
    }

    private func fail(_ reason: String) {
        guard !isFinished else { return }
        close()
        onFailure(reason)
    }

    private static func describe(_ status: IOReturn) -> String {
        "error 0x" + String(UInt32(bitPattern: status), radix: 16)
    }

    // MARK: - IOBluetooth callbacks

    @objc func sdpQueryComplete(_ device: IOBluetoothDevice!, status: IOReturn) {
        open(serialPortID ?? fallbackID)
    }

    func rfcommChannelOpenComplete(_ rfcommChannel: IOBluetoothRFCOMMChannel!, status error: IOReturn) {
        guard !isFinished else { return }
        guard error == kIOReturnSuccess else {
            fail("channel \(id): \(Self.describe(error))")
            return
        }
        channel = rfcommChannel
        onOpen()
    }

    func rfcommChannelData(_ rfcommChannel: IOBluetoothRFCOMMChannel!,
                           data dataPointer: UnsafeMutableRawPointer!, length dataLength: Int) {
        guard !isFinished, dataPointer != nil, dataLength > 0 else { return }
        onData(Array(UnsafeRawBufferPointer(start: dataPointer, count: dataLength)))
    }

    func rfcommChannelWriteComplete(_ rfcommChannel: IOBluetoothRFCOMMChannel!,
                                    refcon: UnsafeMutableRawPointer!, status error: IOReturn) {
        refcon?.deallocate()
    }

    func rfcommChannelClosed(_ rfcommChannel: IOBluetoothRFCOMMChannel!) {
        fail("closed by the headset")
    }
}
