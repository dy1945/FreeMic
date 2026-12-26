import SwiftUI

/// A look for the connect card: colours, plus artwork pasted onto each part of
/// the case and buds. The opening animation is the same for every skin.
/// `classic` shows the headset's official photo instead when there is one.
///
/// To add one, add a case; the compiler then asks for whatever has no default.
enum CardSkin: String, CaseIterable, Identifiable {
    case classic, christmas, cultivation, violet

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return Localization.shared.t("原装", "Original")
        case .christmas: return Localization.shared.t("圣诞", "Christmas")
        case .cultivation: return Localization.shared.t("凡人修仙", "Cultivation")
        case .violet: return Localization.shared.t("紫灵", "Violet")
        }
    }

    // MARK: Words

    /// Under the headset's name once it's connected.
    var connectedText: String {
        switch self {
        case .classic, .christmas: return Localization.shared.t("已连接到这台 Mac", "Connected to this Mac")
        case .cultivation: return Localization.shared.t("法宝已认主 · 已连接这台 Mac", "Bound to you · on this Mac")
        case .violet: return Localization.shared.t("妙音入耳 · 已连接这台 Mac", "In tune · on this Mac")
        }
    }

    /// The same line while the buds are still in the open case.
    var caseOpenText: String {
        switch self {
        case .classic, .christmas: return Localization.shared.t("已开盖 · 取出即可使用", "Case open · ready to use")
        case .cultivation: return Localization.shared.t("宝瓶已开 · 取出即可使用", "Vial open · ready to use")
        case .violet: return Localization.shared.t("玉匣已开 · 取出即可使用", "Casket open · ready to use")
        }
    }

    // MARK: Colours

    /// The case and the outside of its lid.
    var shell: LinearGradient {
        switch self {
        case .classic: return porcelain
        case .christmas: return santaRed
        case .cultivation: return vialJade
        case .violet: return violetJade
        }
    }

    /// The hollow on the inside of the lid.
    var lidLining: LinearGradient {
        let colors: [Color]
        switch self {
        case .classic: colors = [Color(white: 0.56), Color(white: 0.3)]
        case .christmas: colors = [Color(red: 0.12, green: 0.42, blue: 0.25), Color(red: 0.05, green: 0.21, blue: 0.13)]
        case .cultivation: colors = [Color(red: 0.08, green: 0.13, blue: 0.30), Color(red: 0.06, green: 0.27, blue: 0.27)]
        case .violet: colors = [Color(red: 0.16, green: 0.09, blue: 0.31), Color(red: 0.54, green: 0.28, blue: 0.59)]
        }
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    /// The dark opening the buds come out of.
    var opening: Color {
        switch self {
        case .classic: return Color(white: 0.17)
        case .christmas: return Color(red: 0.16, green: 0.05, blue: 0.06)
        case .cultivation: return Color(red: 0.20, green: 0.68, blue: 0.42)
        case .violet: return Color(red: 0.77, green: 0.42, blue: 0.79)
        }
    }

    /// The halo behind the buds, and battery rings that aren't low.
    var accent: Color {
        switch self {
        case .classic: return Color(red: 0.18, green: 0.78, blue: 0.66)
        case .christmas: return Color(red: 0.36, green: 0.80, blue: 0.42)
        case .cultivation: return Color(red: 0.42, green: 0.86, blue: 0.62)
        case .violet: return Color(red: 0.80, green: 0.62, blue: 1)
        }
    }

    // MARK: Artwork, each clipped to the part it's on

    @ViewBuilder var lidArt: some View {
        switch self {
        case .classic: EmptyView()
        case .christmas: SnowCap().fill(snowWhite).frame(height: 17)
        case .cultivation: Ellipse().fill(agedGold).frame(width: 46, height: 10).offset(y: -5)
        case .violet: Ellipse().fill(roseSilver).frame(width: 46, height: 10).offset(y: -5)
        }
    }

    @ViewBuilder func lidLiningArt(isTwinkling: Bool) -> some View {
        switch self {
        case .classic: EmptyView()
        case .christmas: StringLights(isTwinkling: isTwinkling)
        case .cultivation: MoonlitSky(isTwinkling: isTwinkling)
        case .violet: HarpStrings(isPlaying: isTwinkling)
        }
    }

    @ViewBuilder var caseArt: some View {
        switch self {
        case .classic: EmptyView()
        case .christmas: KnitBand().padding(.top, 12)
        case .cultivation: VineEmblem()
        case .violet: BellEmblem()
        }
    }

    /// The case's top front edge: the seam while closed, the lit rim once open.
    @ViewBuilder func caseEdge(isOpen: Bool) -> some View {
        switch self {
        case .classic: Rectangle().fill(Color(white: isOpen ? 1 : 0.6)).frame(height: 1)
        case .christmas: Rectangle().fill(snowWhite).frame(height: 5)
        case .cultivation: Rectangle().fill(agedGold).frame(height: 3.5)
        case .violet: Rectangle().fill(roseSilver).frame(height: 3.5)
        }
    }

    /// How far down the case its status light sits.
    var lightInset: CGFloat {
        switch self {
        case .classic: return 16
        case .christmas: return 45
        case .cultivation: return 24.5
        case .violet: return 33.5
        }
    }

    @ViewBuilder var stemArt: some View {
        switch self {
        case .classic: EmptyView()
        case .christmas: CandyStripes().fill(Color(red: 0.83, green: 0.13, blue: 0.18))
        case .cultivation: Bamboo()
        case .violet: Flute()
        }
    }

    /// Sits on top of a bud's head.
    @ViewBuilder var budTopper: some View {
        switch self {
        case .classic: EmptyView()
        case .christmas: SantaHat().rotationEffect(.degrees(-8)).offset(x: 1, y: -11)
        case .cultivation: Topknot()
        case .violet: VeiledLady()
        }
    }

    /// Around the headset, behind it; appears together with the buds.
    @ViewBuilder func halo(on: Bool, isMoving: Bool) -> some View {
        switch self {
        case .classic, .christmas: EmptyView()
        case .cultivation: SwordArray(on: on, isMoving: isMoving)
        case .violet: SilkAndSound(on: on, isMoving: isMoving)
        }
    }

    /// Behind everything else on the card.
    @ViewBuilder func backdrop(isMoving: Bool) -> some View {
        switch self {
        case .classic: EmptyView()
        case .christmas: Snowfall(isMoving: isMoving)
        case .cultivation: SpiritMountains(isMoving: isMoving)
        case .violet: PetalClouds(isMoving: isMoving)
        }
    }
}

/// Glossy white plastic; the buds are made of it in every skin.
let porcelain = LinearGradient(colors: [.white, Color(white: 0.80)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)

/// The same particle always gets the same numbers in 0..<1, so it keeps its path between frames.
func scatter(_ particle: Int, _ salt: Int) -> Double {
    let value = sin(Double(particle) * 12.9898 + Double(salt) * 78.233) * 43758.5453
    return value - value.rounded(.down)
}

// MARK: - Christmas

private let santaRed = LinearGradient(colors: [Color(red: 0.89, green: 0.23, blue: 0.26),
                                               Color(red: 0.61, green: 0.08, blue: 0.13)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing)
private let snowWhite = LinearGradient(colors: [.white, Color(red: 0.87, green: 0.91, blue: 0.95)],
                                       startPoint: .leading, endPoint: .trailing)

/// Snow lying on the lid, its lower edge hanging in uneven drips.
private struct SnowCap: Shape {
    /// Share of the width, and how far it hangs (negative: a gap between drips).
    private static let drips: [(width: CGFloat, drop: CGFloat)] = [
        (0.12, 0.7), (0.08, -0.3), (0.15, 1), (0.08, -0.4), (0.14, 0.6),
        (0.08, -0.3), (0.15, 0.9), (0.08, -0.4), (0.12, 0.7),
    ]

    func path(in rect: CGRect) -> Path {
        let edge = rect.minY + rect.height * 0.6
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: edge))
        var x = rect.minX
        for drip in Self.drips {
            let next = x + drip.width * rect.width
            path.addQuadCurve(to: CGPoint(x: next, y: edge),
                              control: CGPoint(x: (x + next) / 2, y: edge + drip.drop * rect.height * 0.8))
            x = next
        }
        path.closeSubpath()
        return path
    }
}

/// Fairy lights strung across the inside of the lid.
private struct StringLights: View {
    let isTwinkling: Bool

    private static let yellow = Color(red: 1, green: 0.83, blue: 0.36)
    private static let red = Color(red: 1, green: 0.35, blue: 0.30)
    private static let blue = Color(red: 0.44, green: 0.83, blue: 1)
    private static let bulbs: [(x: CGFloat, y: CGFloat, color: Color)] = [
        (-33, 1.5, yellow), (-21, 4.5, red), (-9, 2.5, blue), (9, 2.5, yellow), (21, 4.5, blue), (33, 1.5, red),
    ]

    var body: some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 3, y: 0))
                path.addQuadCurve(to: CGPoint(x: 44, y: 2), control: CGPoint(x: 22, y: 13))
                path.addQuadCurve(to: CGPoint(x: 85, y: 0), control: CGPoint(x: 66, y: 13))
            }
            .stroke(Color.black.opacity(0.55), lineWidth: 1)
            .frame(width: 88, height: 14)

            ForEach(Self.bulbs.indices, id: \.self) { index in
                let bulb = Self.bulbs[index]
                ZStack {
                    Circle().fill(bulb.color.opacity(0.28)).frame(width: 9, height: 9)
                    Ellipse().fill(bulb.color).frame(width: 3.6, height: 4.6)
                }
                // Neighbours take turns.
                .opacity(isTwinkling && index.isMultiple(of: 2) ? 0.3 : 1)
                .animation(isTwinkling
                           ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true)
                               .delay(index.isMultiple(of: 3) ? 0.4 : 0)
                           : .default,
                           value: isTwinkling)
                .offset(x: bulb.x, y: bulb.y)
            }
        }
        .offset(y: -3)
    }
}

/// A jumper pattern around the case: snowflakes and fir trees between two borders.
private struct KnitBand: View {
    var body: some View {
        ZStack {
            Stitches(yarn: "o").fill(Color(red: 1, green: 0.95, blue: 0.88))
            Stitches(yarn: "x").fill(Color(red: 0.20, green: 0.66, blue: 0.36))
        }
        .frame(height: CGFloat(Stitches.chart.count) * Stitches.size)
    }

    private struct Stitches: Shape {
        let yarn: Character

        static let size: CGFloat = 3
        /// One repeat, mirror-symmetric about its first column.
        static let chart: [[Character]] = [
            "oxoxoxoxoxoxoxox",
            "................",
            "........x.......",
            "o......xxx......",
            "oo....xxxxx....o",
            "o....xxxxxxx....",
            "....xxxxxxxxx...",
            "........o.......",
            "................",
            "oxoxoxoxoxoxoxox",
        ].map(Array.init)

        func path(in rect: CGRect) -> Path {
            let size = Self.size
            let reach = Int((rect.width / 2 / size).rounded(.up))
            var path = Path()
            for (row, stitches) in Self.chart.enumerated() {
                let y = rect.minY + CGFloat(row) * size
                for column in -reach...reach {
                    let index = (column % stitches.count + stitches.count) % stitches.count
                    guard stitches[index] == yarn else { continue }
                    let x = rect.midX + CGFloat(column) * size
                    path.addLines([
                        CGPoint(x: x - size / 2, y: y),
                        CGPoint(x: x, y: y + size * 0.45),
                        CGPoint(x: x + size / 2, y: y),
                        CGPoint(x: x + size / 2, y: y + size * 0.62),
                        CGPoint(x: x, y: y + size * 1.07),
                        CGPoint(x: x - size / 2, y: y + size * 0.62),
                    ])
                    path.closeSubpath()
                }
            }
            return path
        }
    }
}

/// Diagonal candy-cane stripes.
private struct CandyStripes: Shape {
    func path(in rect: CGRect) -> Path {
        let slant: CGFloat = 5, stripe: CGFloat = 3.6
        var path = Path()
        for y in stride(from: rect.minY, through: rect.maxY + slant, by: stripe * 2) {
            path.addLines([
                CGPoint(x: rect.minX, y: y),
                CGPoint(x: rect.maxX, y: y - slant),
                CGPoint(x: rect.maxX, y: y - slant + stripe),
                CGPoint(x: rect.minX, y: y + stripe),
            ])
            path.closeSubpath()
        }
        return path
    }
}

private struct SantaHat: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: CGPoint(x: 2, y: 13))
                path.addCurve(to: CGPoint(x: 14, y: 1), control1: CGPoint(x: 2.5, y: 4), control2: CGPoint(x: 8, y: -1))
                path.addCurve(to: CGPoint(x: 20, y: 9), control1: CGPoint(x: 18, y: 2.2), control2: CGPoint(x: 20, y: 5))
                path.addQuadCurve(to: CGPoint(x: 16, y: 7.5), control: CGPoint(x: 18, y: 7))
                path.addQuadCurve(to: CGPoint(x: 17, y: 13), control: CGPoint(x: 17, y: 10))
                path.closeSubpath()
            }
            .fill(santaRed)
            Capsule().fill(.white).frame(width: 19, height: 4.6).offset(x: 0, y: 11)
            Circle().fill(.white).frame(width: 5, height: 5).offset(x: 17.2, y: 7)
        }
        .frame(width: 22, height: 16, alignment: .topLeading)
    }
}

/// Drifting snow. Holds still when `isMoving` is false.
private struct Snowfall: View {
    let isMoving: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isMoving)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                for flake in 0..<30 {
                    let drift = sin(time * 0.6 + scatter(flake, 0) * 6) * 5
                    let x = scatter(flake, 1) * size.width + drift
                    let fallen = scatter(flake, 2) * size.height + time * (10 + 14 * scatter(flake, 3))
                    let y = fallen.truncatingRemainder(dividingBy: size.height + 6) - 3
                    let diameter = 1.2 + 2 * scatter(flake, 4)
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: diameter, height: diameter)),
                                 with: .color(.white.opacity(0.18 + 0.32 * scatter(flake, 5))))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
