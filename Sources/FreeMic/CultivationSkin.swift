import SwiftUI

// Artwork for the cultivation skin, all drawn here: the case is a jade vial that
// gathers moonlight, the buds are two little cultivators on bamboo swords.

let vialJade = LinearGradient(colors: [Color(red: 0.23, green: 0.60, blue: 0.45),
                                       Color(red: 0.05, green: 0.25, blue: 0.19)],
                              startPoint: .topLeading, endPoint: .bottomTrailing)
let agedGold = LinearGradient(colors: [Color(red: 0.97, green: 0.86, blue: 0.55),
                                       Color(red: 0.72, green: 0.53, blue: 0.24)],
                              startPoint: .leading, endPoint: .trailing)
private let paleJade = Color(red: 0.62, green: 0.93, blue: 0.74)

/// Leaves climbing both sides of the vial, around a drop of its green liquid.
/// The case's status light glows inside the drop.
struct VineEmblem: View {
    var body: some View {
        ZStack {
            Leaves().fill(paleJade.opacity(0.22))
            Leaves().stroke(agedGold, lineWidth: 0.7)
            Vine().stroke(agedGold, style: StrokeStyle(lineWidth: 1, lineCap: .round))
            Drop().fill(Color(red: 0.03, green: 0.17, blue: 0.13))
            Drop().stroke(agedGold, lineWidth: 1)
        }
        .frame(width: 96, height: 54)
    }

    private struct Drop: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: 48, y: 14))
            path.addCurve(to: CGPoint(x: 48, y: 33), control1: CGPoint(x: 51, y: 20), control2: CGPoint(x: 61, y: 33))
            path.addCurve(to: CGPoint(x: 48, y: 14), control1: CGPoint(x: 35, y: 33), control2: CGPoint(x: 45, y: 20))
            path.closeSubpath()
            return path
        }
    }

    private struct Vine: Shape {
        func path(in rect: CGRect) -> Path {
            VineEmblem.mirrored { path in
                path.move(to: CGPoint(x: 48, y: 45))
                path.addQuadCurve(to: CGPoint(x: 14, y: 16), control: CGPoint(x: 20, y: 45))
            }
        }
    }

    private struct Leaves: Shape {
        private static let leaves: [(base: CGPoint, tip: CGPoint)] = [
            (CGPoint(x: 37, y: 42), CGPoint(x: 33, y: 26)),
            (CGPoint(x: 28, y: 37), CGPoint(x: 24, y: 19)),
            (CGPoint(x: 27, y: 37), CGPoint(x: 11, y: 34)),
        ]

        func path(in rect: CGRect) -> Path {
            VineEmblem.mirrored { path in
                for leaf in Self.leaves {
                    let dx = leaf.tip.x - leaf.base.x, dy = leaf.tip.y - leaf.base.y
                    let middle = CGPoint(x: leaf.base.x + dx * 0.45, y: leaf.base.y + dy * 0.45)
                    path.move(to: leaf.base)
                    path.addQuadCurve(to: leaf.tip, control: CGPoint(x: middle.x - dy * 0.42, y: middle.y + dx * 0.42))
                    path.addQuadCurve(to: leaf.base, control: CGPoint(x: middle.x + dy * 0.42, y: middle.y - dx * 0.42))
                    path.closeSubpath()
                }
            }
        }
    }

    /// Draws the left half, then its reflection about the case's middle.
    fileprivate static func mirrored(_ draw: (inout Path) -> Void) -> Path {
        var half = Path()
        draw(&half)
        var path = half
        path.addPath(half, transform: CGAffineTransform(translationX: 96, y: 0).scaledBy(x: -1, y: 1))
        return path
    }
}

/// The night sky inside the lid: a full moon pouring light into the vial.
struct MoonlitSky: View {
    let isTwinkling: Bool

    private static let stars: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
        (-37, 1, 1.8), (-32, 11, 1.3), (-3, -14, 1.2), (4, 8, 1.2), (33, -5, 1.4), (38, 5, 1.9), (32, 12, 1.2),
    ]

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.93, green: 0.98, blue: 0.86).opacity(0.5), paleJade.opacity(0.1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(width: 8, height: 22)
                .offset(y: 6)
            Circle()
                .fill(RadialGradient(colors: [Color.white.opacity(0.45), .clear],
                                     center: .center, startRadius: 4, endRadius: 14))
                .frame(width: 28, height: 28)
                .offset(y: -5)
            Circle()
                .fill(Color(red: 0.98, green: 0.97, blue: 0.87))
                .frame(width: 11, height: 11)
                .offset(y: -5)
            ForEach(Self.stars.indices, id: \.self) { index in
                let star = Self.stars[index]
                Circle()
                    .fill(.white)
                    .frame(width: star.size, height: star.size)
                    .opacity(isTwinkling && index.isMultiple(of: 2) ? 0.25 : 0.9)
                    .animation(isTwinkling
                               ? .easeInOut(duration: 1.1).repeatForever(autoreverses: true)
                                   .delay(Double(index) * 0.15)
                               : .default,
                               value: isTwinkling)
                    .offset(x: star.x, y: star.y)
            }
        }
    }
}

/// Green bamboo, for the buds' stems.
struct Bamboo: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.66, green: 0.86, blue: 0.47), Color(red: 0.25, green: 0.55, blue: 0.29)],
                           startPoint: .leading, endPoint: .trailing)
            Joints(inset: 0).fill(Color(red: 0.13, green: 0.36, blue: 0.19))
            Joints(inset: 1.3).fill(Color(red: 0.85, green: 0.96, blue: 0.68))
        }
    }

    private struct Joints: Shape {
        let inset: CGFloat

        func path(in rect: CGRect) -> Path {
            var path = Path()
            for y in stride(from: rect.minY + 1.5, to: rect.maxY, by: 7.5) {
                path.addRect(CGRect(x: rect.minX, y: y + inset, width: rect.width, height: 1.3 - inset * 0.4))
            }
            return path
        }
    }
}

/// Hair tied up in a bun and held by a jade pin.
struct Topknot: View {
    private static let hair = LinearGradient(colors: [Color(red: 0.45, green: 0.48, blue: 0.60),
                                                      Color(red: 0.18, green: 0.20, blue: 0.29)],
                                             startPoint: .top, endPoint: .bottom)

    var body: some View {
        ZStack(alignment: .topLeading) {
            Path { path in
                path.addArc(center: CGPoint(x: 10.7, y: 10.7), radius: 11,
                            startAngle: .degrees(195), endAngle: .degrees(345), clockwise: false)
                path.addQuadCurve(to: CGPoint(x: 10.7, y: 4.2), control: CGPoint(x: 17, y: 3.5))
                path.addQuadCurve(to: CGPoint(x: 0.1, y: 7.9), control: CGPoint(x: 4.5, y: 3.5))
                path.closeSubpath()
            }
            .fill(Self.hair)
            ZStack {
                Capsule().fill(paleJade).frame(width: 20, height: 1.9)
                Circle().fill(agedGold).frame(width: 3.8, height: 3.8).offset(x: 10)
            }
            .rotationEffect(.degrees(-16))
            .frame(width: 24, height: 10)
            .offset(x: -1.3, y: -8.5)
            Ellipse().fill(Self.hair).frame(width: 10, height: 8.5).offset(x: 5.7, y: -7.5)
            Capsule().fill(agedGold).frame(width: 7.5, height: 2.2).offset(x: 6.9, y: -0.6)
        }
        .frame(width: 22, height: 22, alignment: .topLeading)
    }
}

/// Flying swords fanned out in a circle, points outward, slowly turning.
struct SwordArray: View {
    let on: Bool
    let isMoving: Bool

    private static let count = 12
    private static let spacing = 360 / Double(count)

    var body: some View {
        ZStack {
            Circle()
                .stroke(paleJade.opacity(0.35), style: StrokeStyle(lineWidth: 0.8, dash: [2, 3]))
                .frame(width: 103, height: 103)
            ForEach(0..<Self.count, id: \.self) { index in
                Sword()
                    .offset(y: -52)
                    .rotationEffect(.degrees(Double(index) * Self.spacing))
            }
        }
        // One place round and it looks the same again, so the loop has no seam.
        .rotationEffect(.degrees(isMoving ? Self.spacing : 0))
        .animation(isMoving ? .linear(duration: 4).repeatForever(autoreverses: false) : .default, value: isMoving)
        .rotationEffect(.degrees(on ? 0 : -70))
        .frame(width: 128, height: 128)
        // Fades out before the case's lower half, so no tips stick out under it.
        .mask(LinearGradient(stops: [.init(color: .white, location: 0.5), .init(color: .clear, location: 0.72)],
                             startPoint: .top, endPoint: .bottom))
        .scaleEffect(on ? 1 : 0.4)
        .opacity(on ? 1 : 0)
        .animation(.easeOut(duration: 0.8), value: on)
    }

    private struct Sword: View {
        var body: some View {
            VStack(spacing: 0) {
                Path { path in
                    path.addLines([CGPoint(x: 1.7, y: 0), CGPoint(x: 3.4, y: 3), CGPoint(x: 3, y: 12),
                                   CGPoint(x: 0.4, y: 12), CGPoint(x: 0, y: 3)])
                    path.closeSubpath()
                }
                .fill(LinearGradient(colors: [.white, Color(red: 0.36, green: 0.78, blue: 0.52)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 3.4, height: 12)
                Capsule().fill(agedGold).frame(width: 6.4, height: 1.5)
                Capsule().fill(Color(red: 0.25, green: 0.55, blue: 0.36)).frame(width: 1.7, height: 4)
            }
        }
    }
}

/// Far mountains, with motes of spirit energy rising past them. The motes hold
/// still when `isMoving` is false.
struct SpiritMountains: View {
    let isMoving: Bool

    /// Peaks and passes from left to right: shares of the width and of the height.
    private static let ranges: [(color: Color, ridge: [(x: CGFloat, y: CGFloat)])] = [
        (Color(red: 0.08, green: 0.20, blue: 0.20),
         [(0, 0.34), (0.07, 0.50), (0.14, 0.40), (0.24, 0.22), (0.36, 0.24), (0.43, 0.50), (0.49, 0.30), (0.55, 0.36),
          (0.61, 0.76), (0.67, 0.42), (0.74, 0.38), (0.79, 0.62), (0.85, 0.40), (0.93, 0.56), (1, 0.36)]),
        (Color(red: 0.04, green: 0.12, blue: 0.12),
         [(0, 0.16), (0.10, 0.26), (0.22, 0.10), (0.34, 0.14), (0.41, 0.32), (0.50, 0.14), (0.66, 0.18), (0.72, 0.36),
          (0.80, 0.16), (0.90, 0.30), (1, 0.12)]),
    ]

    var body: some View {
        ZStack {
            ForEach(Self.ranges.indices, id: \.self) { index in
                let range = Self.ranges[index]
                Ridge(points: range.ridge)
                    .fill(LinearGradient(colors: [range.color, range.color.opacity(0.1)],
                                         startPoint: .top, endPoint: .bottom))
            }
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !isMoving)) { timeline in
                Canvas { context, size in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    for mote in 0..<26 {
                        let sway = sin(time * 0.8 + scatter(mote, 0) * 6) * 4
                        let x = scatter(mote, 1) * size.width + sway
                        let risen = scatter(mote, 2) * size.height + time * (7 + 12 * scatter(mote, 3))
                        let y = size.height + 3 - risen.truncatingRemainder(dividingBy: size.height + 6)
                        let diameter = 1.2 + 1.8 * scatter(mote, 4)
                        let color = mote.isMultiple(of: 4) ? Color(red: 1, green: 0.84, blue: 0.45) : paleJade
                        let glow = CGRect(x: x - diameter, y: y - diameter, width: diameter * 3, height: diameter * 3)
                        context.fill(Path(ellipseIn: glow), with: .color(color.opacity(0.10)))
                        context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: diameter, height: diameter)),
                                     with: .color(color.opacity(0.25 + 0.4 * scatter(mote, 5))))
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    private struct Ridge: Shape {
        let points: [(x: CGFloat, y: CGFloat)]

        func path(in rect: CGRect) -> Path {
            let points = points.map {
                CGPoint(x: rect.minX + $0.x * rect.width, y: rect.maxY - $0.y * rect.height)
            }
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: points[0])
            // Each point pulls the curve towards it, which rounds the peaks off.
            for (point, next) in zip(points.dropFirst(), points.dropFirst(2)) {
                path.addQuadCurve(to: CGPoint(x: (point.x + next.x) / 2, y: (point.y + next.y) / 2), control: point)
            }
            path.addLine(to: points[points.count - 1])
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
            return path
        }
    }
}
