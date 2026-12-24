/// One packet of the protocol Huawei headsets speak over Bluetooth SPP.
///
///     5A │ length (2) │ 00 │ command (2) │ fields … │ CRC-16/XMODEM (2)
///
/// Integers are big-endian; `length` counts everything between itself and the
/// CRC. A field is tag (1) + length (1) + value. Huawei doesn't document any of
/// this — it's reverse-engineered, so parsing rejects whatever doesn't add up.
///
/// Protocol reference: https://github.com/melianmiko/OpenFreebuds (with thanks;
/// this is an independent implementation, none of its code is used).
struct Frame: Equatable {
    struct Field: Equatable {
        let tag: UInt8
        let value: [UInt8]
    }

    static let magic: UInt8 = 0x5A

    let command: UInt16
    let fields: [Field]

    init(command: UInt16, fields: [Field]) {
        self.command = command
        self.fields = fields
    }

    /// A read request: the wanted fields, sent empty.
    init(reading command: UInt16, _ tags: UInt8...) {
        self.init(command: command, fields: tags.map { Field(tag: $0, value: []) })
    }

    /// Parses `command + fields`; nil if a field runs past the end.
    init?(payload: ArraySlice<UInt8>) {
        guard payload.count >= 2 else { return nil }
        var rest = payload
        command = UInt16(rest.removeFirst()) << 8 | UInt16(rest.removeFirst())

        var fields: [Field] = []
        while !rest.isEmpty {
            guard rest.count >= 2 else { return nil }
            let tag = rest.removeFirst()
            let length = Int(rest.removeFirst())
            guard rest.count >= length else { return nil }
            fields.append(Field(tag: tag, value: Array(rest.prefix(length))))
            rest = rest.dropFirst(length)
        }
        self.fields = fields
    }

    subscript(tag: UInt8) -> [UInt8]? { fields.last { $0.tag == tag }?.value }

    /// The value of a one-byte field.
    func byte(_ tag: UInt8) -> UInt8? {
        guard let value = self[tag], value.count == 1 else { return nil }
        return value[0]
    }

    var bytes: [UInt8] {
        var body: [UInt8] = [0x00, UInt8(command >> 8), UInt8(command & 0xFF)]
        for field in fields {
            body += [field.tag, UInt8(field.value.count)] + field.value
        }
        let out = [Self.magic, UInt8(body.count >> 8), UInt8(body.count & 0xFF)] + body
        let crc = crc16(out[...])
        return out + [UInt8(crc >> 8), UInt8(crc & 0xFF)]
    }
}

/// Cuts the RFCOMM byte stream back into frames; packets arrive split and merged.
struct FrameDecoder {
    /// Far above any packet we read. Keeps a stray `5A` from announcing a huge
    /// frame and stalling the stream while we wait for it.
    private static let maxLength = 4096

    private var buffer: [UInt8] = []

    mutating func push(_ bytes: [UInt8]) -> [Frame] {
        buffer += bytes
        var frames: [Frame] = []
        var start = 0

        while start < buffer.count {
            guard buffer[start] == Frame.magic else { start += 1; continue }
            guard buffer.count - start >= 4 else { break }          // header incomplete
            let length = Int(buffer[start + 1]) << 8 | Int(buffer[start + 2])
            guard buffer[start + 3] == 0, (3...Self.maxLength).contains(length) else {
                start += 1
                continue
            }
            let crcStart = start + 3 + length
            guard buffer.count >= crcStart + 2 else { break }       // body incomplete
            let crc = UInt16(buffer[crcStart]) << 8 | UInt16(buffer[crcStart + 1])
            guard crc == crc16(buffer[start..<crcStart]) else { start += 1; continue }

            if let frame = Frame(payload: buffer[(start + 4)..<crcStart]) { frames.append(frame) }
            start = crcStart + 2
        }
        buffer.removeFirst(start)
        return frames
    }
}

/// CRC-16/XMODEM: polynomial 0x1021, initial value 0, no reflection.
func crc16(_ bytes: ArraySlice<UInt8>) -> UInt16 {
    var crc: UInt16 = 0
    for byte in bytes {
        crc ^= UInt16(byte) << 8
        for _ in 0..<8 {
            crc = crc & 0x8000 != 0 ? crc << 1 ^ 0x1021 : crc << 1
        }
    }
    return crc
}
