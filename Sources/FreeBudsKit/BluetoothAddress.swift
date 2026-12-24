/// A 6-byte Bluetooth hardware address, most significant byte first.
public struct BluetoothAddress: Hashable, CustomStringConvertible {
    public let bytes: [UInt8]

    public init?(bytes: [UInt8]) {
        guard bytes.count == 6 else { return nil }
        self.bytes = bytes
    }

    /// The first `AA-BB-CC-DD-EE-FF` (or colon-separated) address in `text`.
    /// Works on bare addresses and on CoreAudio device UIDs, which embed one.
    public init?(findingIn text: String) {
        let pattern = #/(?:[0-9A-Fa-f]{2}[-:]){5}[0-9A-Fa-f]{2}/#
        guard let match = text.firstMatch(of: pattern) else { return nil }
        self.init(bytes: match.output
            .split(whereSeparator: { $0 == "-" || $0 == ":" })
            .compactMap { UInt8($0, radix: 16) })
    }

    /// Dash-separated, the form IOBluetooth prints and accepts.
    public var description: String {
        bytes.map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined(separator: "-")
    }

    /// True for the same address in either byte order. Bluetooth stacks disagree
    /// on the order, and which one the headset uses isn't documented.
    public func matches(_ other: BluetoothAddress) -> Bool {
        bytes == other.bytes || bytes == other.bytes.reversed()
    }
}
