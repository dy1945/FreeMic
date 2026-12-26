/// A release version such as `0.1.0`, or a tag such as `v0.1.0`.
public struct Version: Comparable {
    private let parts: [Int]

    /// nil unless it's plain numbers and dots, so an odd tag never looks newer.
    public init?(_ text: String) {
        let digits = text.hasPrefix("v") ? text.dropFirst() : text[...]
        let pieces = digits.split(separator: ".", omittingEmptySubsequences: false)
        var parts = pieces.compactMap { Int($0) }
        guard parts.count == pieces.count, parts.allSatisfy({ $0 >= 0 }) else { return nil }
        while parts.last == 0 { parts.removeLast() }    // 1.0 is 1.0.0
        self.parts = parts
    }

    public static func < (a: Version, b: Version) -> Bool {
        a.parts.lexicographicallyPrecedes(b.parts)
    }
}
