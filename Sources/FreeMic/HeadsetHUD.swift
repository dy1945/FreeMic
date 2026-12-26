import SwiftUI
import AppKit

/// Small pill confirming something done on the headset itself, such as noise
/// control switched by pinching a bud, or with a global shortcut. Same place and look as the volume HUD,
/// except that its text sits below the notch instead of behind it.
final class HeadsetHUDController {
    private let model = HeadsetHUDModel()
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?

    private let panelWidth: CGFloat = 300
    private let shadowRoom: CGFloat = 28

    func show(symbol: String, title: String, detail: String?) {
        guard let screen = NSScreen.main else { return }
        model.symbol = symbol
        model.title = title
        model.detail = detail
        model.topInset = max(0, screen.safeAreaInsets.top)

        let panel = ensurePanel()
        let height = HeadsetHUDView.contentHeight + model.topInset + shadowRoom
        panel.setFrame(NSRect(x: screen.frame.midX - panelWidth / 2, y: screen.frame.maxY - height,
                              width: panelWidth, height: height), display: true)
        if !panel.isVisible {
            model.shown = false
            panel.orderFrontRegardless()
        }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) { model.shown = true }

        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: work)
    }

    private func hide() {
        withAnimation(.easeOut(duration: 0.24)) { model.shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
            guard let self, !self.model.shown else { return }      // shown again meanwhile
            self.panel?.orderOut(nil)
        }
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.contentView = NSHostingView(rootView: HeadsetHUDView(model: model))
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.isMovable = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        self.panel = panel
        return panel
    }
}

final class HeadsetHUDModel: ObservableObject {
    @Published var symbol = "ear"
    @Published var title = ""
    @Published var detail: String?
    @Published var topInset: CGFloat = 0
    @Published var shown = false
}

struct HeadsetHUDView: View {
    @ObservedObject var model: HeadsetHUDModel

    static let contentHeight: CGFloat = 38

    var body: some View {
        // Square top, rounded bottom — part of the screen edge, like the volume HUD.
        let shape = UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 19,
                                           bottomTrailingRadius: 19, topTrailingRadius: 0,
                                           style: .continuous)
        return HStack(spacing: 9) {
            Image(systemName: model.symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
            Text(model.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
            if let detail = model.detail {
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.62))
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 16)
        .frame(width: 236, height: Self.contentHeight)
        .padding(.top, model.topInset)
        .background(shape.fill(.black))
        .shadow(color: .black.opacity(0.35), radius: 11, x: 0, y: 5)
        .scaleEffect(model.shown ? 1 : 0.9, anchor: .top)
        .opacity(model.shown ? 1 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
