import AppKit
import FreeMicCore

/// Asks GitHub once a day whether there's a newer release. It only tells the
/// user: downloading and replacing the app is up to them. This is the app's only
/// network request, and it can be switched off. Main thread only.
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()

    enum Status { case idle, checking, upToDate, failed }

    /// Setting: check by itself. Persisted; defaults ON.
    @Published var automatic: Bool {
        didSet {
            UserDefaults.standard.set(automatic, forKey: Self.automaticKey)
            checkIfDue()
        }
    }
    /// A newer release's version without the "v"; nil if there's none known.
    @Published private(set) var available: String?
    /// How the last check went.
    @Published private(set) var status = Status.idle

    private static let automaticKey = "checkForUpdates"
    private static let lastCheckKey = "lastUpdateCheck"
    private static let availableKey = "availableUpdate"
    private static let interval: TimeInterval = 24 * 60 * 60
    private static let latestRelease = URL(string: "https://api.github.com/repos/dy1945/FreeMic/releases/latest")!
    private static let releasePage = URL(string: "https://github.com/dy1945/FreeMic/releases/latest")!

    private let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    private var timer: Timer?

    private init() {
        let defaults = UserDefaults.standard
        automatic = defaults.object(forKey: Self.automaticKey) as? Bool ?? true
        available = defaults.string(forKey: Self.availableKey).flatMap { isNewer($0) ? $0 : nil }
    }

    /// Separate from `init` so the command-line modes never go online.
    func start() {
        guard timer == nil else { return }
        // Looks at the clock hourly: a day-long timer would stand still in sleep.
        timer = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { [weak self] _ in self?.checkIfDue() }
        checkIfDue()
    }

    private func checkIfDue() {
        guard timer != nil, automatic else { return }
        if let last = UserDefaults.standard.object(forKey: Self.lastCheckKey) as? Date,
           (0..<Self.interval).contains(Date().timeIntervalSince(last)) { return }
        check()
    }

    func check() {
        // A bare `swift run` binary has no version to compare.
        guard current != nil, status != .checking else { return }
        status = .checking
        let request = URLRequest(url: Self.latestRelease, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        URLSession.shared.dataTask(with: request) { [weak self] data, response, _ in
            struct Release: Decodable { let tag_name: String }
            let isOK = (response as? HTTPURLResponse)?.statusCode == 200
            let tag = isOK ? data.flatMap { try? JSONDecoder().decode(Release.self, from: $0) }?.tag_name : nil
            DispatchQueue.main.async { self?.finish(tag: tag) }
        }.resume()
    }

    private func finish(tag: String?) {
        // Not counted as a check, so the next hour tries again.
        guard let tag, Version(tag) != nil else {
            status = .failed
            return
        }
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        available = isNewer(version) ? version : nil
        status = .upToDate
        UserDefaults.standard.set(available, forKey: Self.availableKey)
        UserDefaults.standard.set(Date(), forKey: Self.lastCheckKey)
    }

    private func isNewer(_ version: String) -> Bool {
        guard let new = Version(version), let current = current.flatMap(Version.init) else { return false }
        return new > current
    }

    func openReleasePage() { NSWorkspace.shared.open(Self.releasePage) }
}
