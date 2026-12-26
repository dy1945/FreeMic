import SwiftUI
import AppKit

/// FreeBuds-style "connected" card for the Mac. When a Bluetooth headphone
/// becomes the output, a black pill grows out of the notch, expands into a card,
/// the charging case pops open, the buds float up, and the battery rings fill.
///
/// Same frugal shape as the volume HUD: one borderless panel reused across
/// shows, created lazily, driven by a short scripted timeline. Hover pauses the
/// auto-dismiss; a click dismisses it right away.
final class ConnectCardController {
    private let model = ConnectCardModel()
    private var panel: NSPanel?
    private var timeline: [DispatchWorkItem] = []
    private var hideWork: DispatchWorkItem?

    /// Bluetooth links flap on connect; don't replay for the same device
    /// within this window unless forced (preview).
    private var lastShown: (name: String, at: Date)?
    private static let cooldown: TimeInterval = 30

    private static let holdDuration: TimeInterval = 6
    private let panelWidth: CGFloat = 460
    private let shadowRoom: CGFloat = 44

    var isShowing: Bool { panel?.isVisible == true }

    /// Plays the full connect animation. `battery` may be empty — the rings fill
    /// in when `update(battery:for:)` delivers the reading. Returns false if it
    /// was skipped for having played moments ago.
    @discardableResult
    func show(deviceName: String, battery: BatteryReading, skin: CardSkin,
              photo: DevicePhoto? = nil, loaded: Bool = false, force: Bool = false) -> Bool {
        if !force, let last = lastShown, last.name == deviceName,
           Date().timeIntervalSince(last.at) < Self.cooldown { return false }
        lastShown = (deviceName, Date())

        cancelTimeline()
        hideWork?.cancel()

        let panel = ensurePanel()
        let notch = notchHeight()
        let form = battery.isEmpty
            ? bt_classifyForm(name: deviceName, hasPerBud: false, hasCase: false)
            : battery.form

        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) {
            model.phase = .hidden
            model.lidOpen = false
            model.budsOut = false
            model.floating = false
            model.ringsOn = false
            model.deviceName = deviceName
            model.form = form
            model.skin = skin
            model.photo = skin == .classic ? photo : nil
            model.battery = battery
            model.batteryLoaded = loaded || !battery.isEmpty
            model.budsInCase = false
            model.gestureHint = nil
            model.topInset = notch
        }
        model.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        position(panel)
        panel.orderFrontRegardless()

        // Choreography: pill → card → lid → buds → rings → idle float.
        step(0.02) { $0.phase = .pill }
        step(0.22) { $0.phase = .expanded }
        step(0.50) { $0.lidOpen = true }
        step(0.72) { $0.budsOut = true }
        step(0.95) { $0.ringsOn = true }
        step(1.60) { if !$0.reduceMotion { $0.floating = true } }
        scheduleHide(after: 0.22 + Self.holdDuration)
        return true
    }

    /// Feeds a fresh battery reading into a card that's on screen for `name`.
    func update(battery: BatteryReading, for name: String) {
        guard isShowing, model.deviceName == name else { return }
        if model.battery != battery { model.battery = battery }
        model.batteryLoaded = true
        // A name-based guess may have been wrong; trust real per-bud / case data,
        // but only before the illustration has started animating.
        if !model.lidOpen, battery.form != .unknown { model.form = battery.form }
    }

    /// Adds what only the direct FreeBuds link knows.
    func update(budsInCase: Bool, gestureHint: String?, for name: String) {
        guard isShowing, model.deviceName == name else { return }
        if model.budsInCase != budsInCase { model.budsInCase = budsInCase }
        if model.gestureHint != gestureHint { model.gestureHint = gestureHint }
    }

    /// Collapses back into the notch and hides.
    func dismiss() {
        guard isShowing else { return }
        cancelTimeline()
        hideWork?.cancel()
        model.floating = false
        model.ringsOn = false
        model.phase = .pill
        step(0.26) { $0.phase = .hidden }
        let work = DispatchWorkItem { [weak self] in
            self?.panel?.orderOut(nil)
            self?.model.photo = nil   // a few MB
        }
        timeline.append(work)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55, execute: work)
    }

    // MARK: - Timeline

    private func step(_ delay: TimeInterval, _ change: @escaping (ConnectCardModel) -> Void) {
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            change(self.model)
        }
        timeline.append(work)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelTimeline() {
        timeline.forEach { $0.cancel() }
        timeline.removeAll()
    }

    private func scheduleHide(after delay: TimeInterval) {
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.dismiss() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // MARK: - Panel

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        model.onHover = { [weak self] inside in
            guard let self, self.model.phase == .expanded else { return }
            if inside { self.hideWork?.cancel() } else { self.scheduleHide(after: 2.5) }
        }
        model.onTap = { [weak self] in self?.dismiss() }

        let hosting = NSHostingView(rootView: ConnectCardView(model: model))
        hosting.frame = NSRect(x: 0, y: 0, width: panelWidth, height: 200)
        let panel = NSPanel(contentRect: hosting.frame,
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.contentView = hosting
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.isMovable = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.acceptsMouseMovedEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        self.panel = panel
        return panel
    }

    /// Top-center, flush with the screen's top edge, sized for the expanded
    /// card (with its hint line) plus room for its shadow.
    private func position(_ panel: NSPanel) {
        guard let screen = NSScreen.main else { return }
        let f = screen.frame
        let height = ConnectCardView.bodyHeight + ConnectCardView.hintHeight + model.topInset + shadowRoom
        panel.setFrame(NSRect(x: f.midX - panelWidth / 2, y: f.maxY - height,
                              width: panelWidth, height: height), display: true)
    }

    /// Height of the camera housing on notched MacBooks (0 elsewhere), so the
    /// pill starts exactly notch-sized and the content clears it.
    private func notchHeight() -> CGFloat {
        guard let screen = NSScreen.main else { return 0 }
        return max(0, screen.safeAreaInsets.top)
    }
}

/// Observable backing store for the card; the controller scripts its flags.
final class ConnectCardModel: ObservableObject {
    enum Phase { case hidden, pill, expanded }

    @Published var phase: Phase = .hidden
    @Published var lidOpen = false
    @Published var budsOut = false
    @Published var floating = false
    @Published var ringsOn = false

    @Published var deviceName = ""
    @Published var form: BatteryReading.Form = .unknown
    @Published var skin: CardSkin = .classic
    /// The headset itself, to show instead of a drawing.
    @Published var photo: DevicePhoto?
    /// Clip-on buds rather than stems.
    var isClipOn: Bool { deviceName.lowercased().contains("freeclip") }
    @Published var battery = BatteryReading()
    @Published var batteryLoaded = false
    /// Connected but still in the case, i.e. the lid was just opened.
    @Published var budsInCase = false
    @Published var gestureHint: String?
    @Published var topInset: CGFloat = 0

    var reduceMotion = false
    var onHover: (Bool) -> Void = { _ in }
    var onTap: () -> Void = {}
}

// MARK: - Card

struct ConnectCardView: View {
    @ObservedObject var model: ConnectCardModel
    @ObservedObject private var loc = Localization.shared

    static let cardWidth: CGFloat = 372
    static let bodyHeight: CGFloat = 150
    /// Added below the body when there's a gesture hint to show.
    static let hintHeight: CGFloat = 26
    private static let pillWidth: CGFloat = 186

    private var expanded: Bool { model.phase == .expanded }
    private var pillHeight: CGFloat { model.topInset > 0 ? model.topInset : 30 }

    var body: some View {
        VStack(spacing: 0) {
            card
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, .dark)
    }

    private var card: some View {
        let width = expanded ? Self.cardWidth : Self.pillWidth
        let hintHeight = model.gestureHint == nil ? 0 : Self.hintHeight
        let height = expanded ? Self.bodyHeight + hintHeight + model.topInset : pillHeight
        let radius: CGFloat = expanded ? 34 : pillHeight / 2
        // Square top, rounded bottom — reads as the notch itself growing.
        let shape = UnevenRoundedRectangle(topLeadingRadius: 0,
                                           bottomLeadingRadius: radius,
                                           bottomTrailingRadius: radius,
                                           topTrailingRadius: 0,
                                           style: .continuous)
        let stack = VStack(spacing: 0) {
            content
            if let hint = model.gestureHint { hintRow(hint) }
        }
        return stack
            .padding(.top, model.topInset)
            .opacity(expanded ? 1 : 0)
            .scaleEffect(expanded ? 1 : 0.94, anchor: .top)
            .animation(.easeOut(duration: expanded ? 0.3 : 0.14).delay(expanded ? 0.08 : 0),
                       value: expanded)
            // Top-aligned so the growing clip uncovers the content downward.
            .frame(width: width, height: height, alignment: .top)
            .background {
                ZStack {
                    shape.fill(.black)
                    if expanded { model.skin.backdrop(isMoving: !model.reduceMotion) }
                }
            }
            .clipShape(shape)
        .shadow(color: .black.opacity(expanded ? 0.4 : 0), radius: 14, x: 0, y: 6)
        .opacity(model.phase == .hidden ? 0 : 1)
        .animation(.spring(response: 0.46, dampingFraction: 0.76), value: model.phase)
        .animation(.spring(response: 0.46, dampingFraction: 0.86), value: model.gestureHint)
        .contentShape(shape)
        .onHover { model.onHover($0) }
        .onTapGesture { model.onTap() }
    }

    /// Laid out at full card size so nothing reflows while the shape morphs;
    /// the clip reveals it as the card grows.
    private var content: some View {
        HStack(spacing: 14) {
            illustration
                .frame(width: 124, height: 124)

            VStack(alignment: .leading, spacing: 0) {
                Text(model.deviceName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Circle().fill(Color.green).frame(width: 6, height: 6)
                    Text(model.budsInCase ? model.skin.caseOpenText : model.skin.connectedText)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }
                .padding(.top, 4)

                Spacer(minLength: 8)
                batteryRow
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 14)
        .padding(.trailing, 20)
        .padding(.vertical, 12)
        .frame(width: Self.cardWidth, height: Self.bodyHeight)
    }

    /// What the buds' gestures are set to, as read from the headset.
    private func hintRow(_ hint: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "hand.tap")
                .font(.system(size: 10))
            Text(hint)
                .font(.system(size: 11))
                .lineLimit(1)
        }
        .foregroundStyle(.white.opacity(0.55))
        .padding(.horizontal, 28)
        .frame(width: Self.cardWidth, height: Self.hintHeight, alignment: .top)
        .transition(.opacity)
    }

    @ViewBuilder
    private var illustration: some View {
        if let photo = model.photo {
            DevicePhotoArt(model: model, photo: photo)
        } else {
            switch model.form {
            case .earbuds: EarbudsCaseArt(model: model)
            case .overEar, .unknown: HeadphonesArt(model: model)
            }
        }
    }

    // MARK: Battery

    private struct Item: Identifiable {
        let id: String
        let label: String
        let level: Int
        var isCharging = false
    }

    private var items: [Item] {
        let b = model.battery
        var out: [Item] = []
        if let l = b.left {
            out.append(Item(id: "L", label: loc.t("左耳", "Left"), level: l, isCharging: b.charging.contains(.left)))
        }
        if let r = b.right {
            out.append(Item(id: "R", label: loc.t("右耳", "Right"), level: r, isCharging: b.charging.contains(.right)))
        }
        if out.isEmpty, let s = b.single {
            let label: String
            switch model.form {
            case .earbuds: label = loc.t("耳机", "Buds")
            case .overEar, .unknown: label = loc.t("电量", "Battery")
            }
            out.append(Item(id: "S", label: label, level: s))
        }
        if let c = b.caseLevel {
            out.append(Item(id: "C", label: loc.t("充电盒", "Case"), level: c,
                            isCharging: b.charging.contains(.chargingCase)))
        }
        return out
    }

    @ViewBuilder
    private var batteryRow: some View {
        let items = self.items
        if items.isEmpty {
            HStack(spacing: 6) {
                if !model.batteryLoaded {
                    ProgressView().controlSize(.small).scaleEffect(0.7)
                }
                Text(model.batteryLoaded
                     ? loc.t("该耳机未提供电量信息", "No battery info from this device")
                     : loc.t("正在读取电量…", "Reading battery…"))
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .frame(height: 62, alignment: .bottomLeading)
        } else {
            HStack(spacing: 16) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    BatteryRing(level: item.level, label: item.label, isCharging: item.isCharging,
                                accent: model.skin.accent, armed: model.ringsOn, delay: Double(index) * 0.12)
                }
            }
        }
    }
}

/// One battery ring: sweeps from empty to the level while the percentage counts up.
private struct BatteryRing: View {
    let level: Int
    let label: String
    let isCharging: Bool
    let accent: Color
    let armed: Bool
    let delay: Double

    @State private var shown = false

    private var color: Color {
        switch level {
        case ..<20: return .red
        case ..<40: return .orange
        default:    return accent
        }
    }

    var body: some View {
        let value = shown ? Double(level) : 0
        VStack(spacing: 5) {
            ZStack {
                Circle().stroke(.white.opacity(0.14), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: value / 100)
                    .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Color.clear.modifier(CountingPercent(value: value))
            }
            .frame(width: 44, height: 44)
            HStack(spacing: 2) {
                if isCharging {
                    Image(systemName: "bolt.fill").font(.system(size: 8))
                }
                Text(label)
                    .font(.system(size: 10))
                    .lineLimit(1)
            }
            .foregroundStyle(.white.opacity(0.55))
        }
        .animation(.easeOut(duration: 0.5), value: level)
        .onAppear { if armed { fill() } }
        .onChange(of: armed) { isArmed in
            if isArmed { fill() } else { shown = false }
        }
    }

    private func fill() {
        withAnimation(.easeOut(duration: 0.9).delay(delay)) { shown = true }
    }
}

/// Interpolates the number itself, so the percentage counts up with the ring.
private struct CountingPercent: AnimatableModifier {
    var value: Double
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    func body(content: Content) -> some View {
        content.overlay(
            Text("\(Int(value.rounded()))%")
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(.white)
        )
    }
}

// MARK: - Illustrations

/// Soft accent halo that blooms behind the product once it's revealed.
struct Glow: View {
    let color: Color
    let on: Bool
    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [color.opacity(0.32), .clear],
                                 center: .center, startRadius: 2, endRadius: 62))
            .scaleEffect(on ? 1 : 0.5)
            .opacity(on ? 1 : 0)
            .animation(.easeOut(duration: 0.7), value: on)
    }
}

/// Pebble-shaped charging case, seen from the front: the lid tips back on its
/// hinge and two stem buds rise out. Draw order does the masking — lid behind,
/// buds in the middle, case body in front.
struct EarbudsCaseArt: View {
    @ObservedObject var model: ConnectCardModel

    var body: some View {
        ZStack {
            Glow(color: model.skin.accent, on: model.budsOut)
            model.skin.halo(on: model.budsOut, isMoving: model.floating)

            // The hinge is its bottom edge, on the case's top edge (y = 3).
            HingedLid(skin: model.skin, openness: model.lidOpen ? 1 : 0, isTwinkling: model.floating)
                .animation(.spring(response: 0.5, dampingFraction: 0.68), value: model.lidOpen)
                .offset(y: 3 - HingedLid.size.height / 2)

            bud(mirrored: false, x: -17, tilt: -8, delay: 0)
            bud(mirrored: true, x: 17, tilt: 8, delay: 0.07)

            caseBody.offset(y: 30)
        }
        .frame(width: 124, height: 124)
    }

    private var caseBody: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 30,
                                           bottomTrailingRadius: 30, topTrailingRadius: 0,
                                           style: .continuous)
        return ZStack(alignment: .top) {
            shape.fill(model.skin.shell)
            model.skin.caseArt
            model.skin.caseEdge(isOpen: model.lidOpen)
                .animation(.easeOut(duration: 0.3), value: model.lidOpen)
            // A tiny status LED, like the real thing.
            Circle()
                .fill(model.budsOut ? Color.green : Color(white: 0.7))
                .frame(width: 4, height: 4)
                .padding(.top, model.skin.lightInset)
                .animation(.easeOut(duration: 0.3), value: model.budsOut)
        }
        .frame(width: HingedLid.size.width, height: 54, alignment: .top)
        .clipShape(shape)
        .shadow(color: .black.opacity(0.35), radius: 6, x: 0, y: 4)
    }

    @ViewBuilder private var budShape: some View {
        if model.isClipOn { ClipBud(skin: model.skin) } else { StemBud(skin: model.skin) }
    }

    private func bud(mirrored: Bool, x: CGFloat, tilt: Double, delay: Double) -> some View {
        budShape
            .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            .rotationEffect(.degrees(model.budsOut ? tilt : 0))
            // Even at their highest the stems end inside the case.
            .offset(x: x, y: model.budsOut ? -13 : 30)
            .opacity(model.budsOut ? 1 : 0)
            .animation(.spring(response: 0.55, dampingFraction: 0.62).delay(delay), value: model.budsOut)
            .offset(y: model.floating ? -3 : 0)
            .animation(model.floating
                       ? .easeInOut(duration: 1.6).repeatForever(autoreverses: true).delay(delay * 3)
                       : .default,
                       value: model.floating)
    }
}

/// The case's lid, hinged at the back. Rather than rotating in 3D, it projects
/// the opening angle onto the front view: as the lid tips back, its outside
/// shrinks away and its inside comes into view, joined to the case throughout.
private struct HingedLid: View, Animatable {
    let skin: CardSkin
    /// 0 is closed, 1 open.
    var openness: Double
    let isTwinkling: Bool

    var animatableData: Double {
        get { openness }
        set { openness = newValue }
    }

    private static let closedHeight: CGFloat = 26
    private static let openHeight: CGFloat = 38
    static let size = CGSize(width: 96, height: closedHeight + openHeight)

    var body: some View {
        let angle = openness * 100 * .pi / 180
        let inside = CGFloat(max(0, sin(angle)))
        let outside = CGFloat(max(0, cos(angle)))

        ZStack(alignment: .bottom) {
            outline(radius: 30)
                .fill(skin.shell)
                .overlay(alignment: .top) { skin.lidArt }
                .clipShape(outline(radius: 30))
                .frame(height: inside * Self.openHeight + outside * Self.closedHeight)

            ZStack {
                outline(radius: 27).fill(skin.shell)
                outline(radius: 23)
                    .fill(skin.lidLining)
                    .overlay { skin.lidLiningArt(isTwinkling: isTwinkling) }
                    .clipShape(outline(radius: 23))
                    .padding([.top, .horizontal], 4)
            }
            .frame(height: Self.openHeight)
            .scaleEffect(x: 1, y: max(inside, 0.001), anchor: .bottom)

            // The case's opening, seen from slightly above. Its front half is
            // hidden by the case body.
            Ellipse()
                .fill(skin.opening)
                .frame(width: Self.size.width - 4, height: 10 * inside)
                .offset(y: 5 * inside)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .bottom)
    }

    private func outline(radius: CGFloat) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: 0,
                               bottomTrailingRadius: 0, topTrailingRadius: radius,
                               style: .continuous)
    }
}

/// A FreeBuds-style stem earbud (left bud; mirror it for the right one).
private struct StemBud: View {
    let skin: CardSkin

    var body: some View {
        ZStack(alignment: .topLeading) {
            Capsule()
                .fill(porcelain)
                .overlay { skin.stemArt }
                .clipShape(Capsule())
                .frame(width: 9, height: 30)
                .offset(x: 11, y: 16)
            Circle()
                .fill(porcelain)
                .frame(width: 22, height: 22)
            // Speaker mesh and a glossy highlight.
            Capsule()
                .fill(Color(white: 0.3))
                .frame(width: 7, height: 3)
                .offset(x: 4, y: 11)
            Ellipse()
                .fill(.white)
                .frame(width: 6, height: 3)
                .offset(x: 8, y: 3)
            // Mic tip at the end of the stem.
            Circle()
                .fill(Color(white: 0.55))
                .frame(width: 5, height: 5)
                .offset(x: 13, y: 40)
            skin.budTopper
        }
        .frame(width: 24, height: 48, alignment: .topLeading)
        .shadow(color: .black.opacity(0.3), radius: 3, x: 0, y: 2)
    }
}

/// A FreeClip-style clip-on earbud: a ball joined to the part behind the ear,
/// still down in the case, by a soft C-shaped bridge.
private struct ClipBud: View {
    let skin: CardSkin

    var body: some View {
        let bridge = Path { path in
            path.move(to: CGPoint(x: 13, y: 12))
            path.addQuadCurve(to: CGPoint(x: 21, y: 46), control: CGPoint(x: 22, y: 18))
        }.strokedPath(StrokeStyle(lineWidth: 6, lineCap: .round))

        ZStack(alignment: .topLeading) {
            bridge
                .fill(porcelain)
                .overlay { skin.stemArt }
                .clipShape(bridge)
            Circle()
                .fill(porcelain)
                .frame(width: 20, height: 20)
            // A slot for sound and a glossy highlight.
            Capsule()
                .fill(Color(white: 0.3))
                .frame(width: 2.5, height: 6)
                .offset(x: 3, y: 8)
            Ellipse()
                .fill(.white)
                .frame(width: 6, height: 3)
                .offset(x: 7, y: 2.5)
            skin.budTopper
        }
        .frame(width: 24, height: 48, alignment: .topLeading)
        .shadow(color: .black.opacity(0.3), radius: 3, x: 0, y: 2)
    }
}

/// Over-ear / unknown devices: no case to open, so the headphones swing in.
private struct HeadphonesArt: View {
    @ObservedObject var model: ConnectCardModel

    var body: some View {
        ZStack {
            Glow(color: model.skin.accent, on: model.budsOut)
            model.skin.halo(on: model.budsOut, isMoving: model.floating)
            Image(systemName: "headphones")
                .font(.system(size: 62, weight: .light))
                .foregroundStyle(model.skin.shell)
                .shadow(color: .black.opacity(0.35), radius: 5, x: 0, y: 3)
                .scaleEffect(model.budsOut ? 1 : 0.55)
                .rotationEffect(.degrees(model.budsOut ? 0 : -14))
                .opacity(model.budsOut ? 1 : 0)
                .animation(.spring(response: 0.55, dampingFraction: 0.6), value: model.budsOut)
                .offset(y: model.floating ? -3 : 0)
                .animation(model.floating
                           ? .easeInOut(duration: 1.6).repeatForever(autoreverses: true)
                           : .default,
                           value: model.floating)
        }
        .frame(width: 124, height: 124)
    }
}
