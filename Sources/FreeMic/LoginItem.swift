import ServiceManagement

/// Launch at login, through macOS's own login items. The system keeps the
/// setting, and the user can change it there too, so nothing is stored here.
final class LoginItem: ObservableObject {
    static let shared = LoginItem()

    @Published private(set) var status = SMAppService.mainApp.status
    @Published private(set) var failed = false

    /// On, though macOS may still want the user's approval.
    var isOn: Bool { status == .enabled || status == .requiresApproval }

    /// macOS runs a downloaded app that was never moved from a random read-only
    /// path, which would be gone at the next login.
    var mustMoveFirst: Bool { Bundle.main.bundlePath.contains("/AppTranslocation/") }

    func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            failed = false
        } catch {
            NSLog("FreeMic: login item: %@", error.localizedDescription)
            // Registering also throws when it only lacks the user's approval.
            failed = SMAppService.mainApp.status != .requiresApproval
        }
        status = SMAppService.mainApp.status
    }

    func refresh() {
        let new = SMAppService.mainApp.status
        guard new != status else { return }
        status = new
        failed = false
    }

    func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
