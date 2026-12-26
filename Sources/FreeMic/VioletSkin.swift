import SwiftUI

// Artwork for the violet skin, all drawn here: the case is a violet jade casket
// marked with a chiming bell, its lid is strung like a harp, and the buds are two
// veiled ladies whose stems are flutes.

let violetJade = LinearGradient(colors: [Color(red: 0.66, green: 0.50, blue: 0.88),
                                         Color(red: 0.24, green: 0.12, blue: 0.42)],
                                startPoint: .topLeading, endPoint: .bottomTrailing)
let roseSilver = LinearGradient(colors: [Color(red: 1, green: 0.89, blue: 0.93),
                                         Color(red: 0.81, green: 0.58, blue: 0.72)],
                                startPoint: .leading, endPoint: .trailing)
private let orchid = Color(red: 0.80, green: 0.62, blue: 1)
private let blossom = Color(red: 1, green: 0.70, blue: 0.87)

/// A bell with sound spreading from both sides. The case's status light hangs
/// under it as the clapper.
struct BellEmblem: View {
    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                ForEach([0.0, 180], id: \.self) { side in
                    SoundWave(radius: 16 + CGFloat(index) * 7, direction: side)
                        .stroke(roseSilver, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                        .opacity(0.95 - Double(index) * 0.29)
                }
            }
            Bell().fill(Color(red: 1, green: 0.92, blue: 0.98).opacity(0.2))
            Bell().stroke(roseSilver, lineWidth: 1)
            Path { path in
                path.addEllipse(in: CGRect(x: 46, y: 9, width: 4, height: 4))
                path.move(to: CGPoint(x: 40.4, y: 22))
                path.addLine(to: CGPoint(x: 55.6, y: 22))
                path.move(to: CGPoint(x: 39.6, y: 26))
                path.addLine(to: CGPoint(x: 56.4, y: 26))
            }
            .stroke(roseSilver, lineWidth: 0.8)
        }
        .frame(width: 96, height: 54)
    }

    private struct Bell: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: 48, y: 13))
            path.addCurve(to: CGPoint(x: 56, y: 24), control1: CGPoint(x: 54.5, y: 13), control2: CGPoint(x: 55.5, y: 19))
            path.addCurve(to: CGPoint(x: 59.5, y: 32), control1: CGPoint(x: 56.4, y: 28), control2: CGPoint(x: 57.5, y: 30))
            path.addLine(to: CGPoint(x: 36.5, y: 32))
            path.addCurve(to: CGPoint(x: 40, y: 24), control1: CGPoint(x: 38.5, y: 30), control2: CGPoint(x: 39.6, y: 28))
            path.addCurve(to: CGPoint(x: 48, y: 13), control1: CGPoint(x: 40.5, y: 19), control2: CGPoint(x: 41.5, y: 13))
            path.closeSubpath()
            return path
        }
    }

    private struct SoundWave: Shape {
        let radius: CGFloat
        /// In degrees: 0 is to the right, 180 to the left.
        let direction: Double

        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.addArc(center: CGPoint(x: 48, y: 25), radius: radius, startAngle: .degrees(direction - 38),
                        endAngle: .degrees(direction + 38), clockwise: false)
            return path
        }
    }
}

/// Harp strings across the inside of the lid; neighbours shimmer in turn.
struct HarpStrings: View {
    let isPlaying: Bool

    var body: some View {
        ZStack {
            strings(from: -40, rest: 0.55, plucked: 1)
            strings(from: -32, rest: 0.95, plucked: 0.3)
        }
    }

    private func strings(from first: CGFloat, rest: Double, plucked: Double) -> some View {
        Strings(first: first)
            .stroke(LinearGradient(colors: [Color(red: 1, green: 0.89, blue: 0.93),
                                            Color(red: 1, green: 0.89, blue: 0.93).opacity(0.25)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 1)
            .opacity(isPlaying ? plucked : rest)
            .animation(isPlaying ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true) : .default,
                       value: isPlaying)
    }

    /// Every other string, starting `first` from the middle.
    private struct Strings: Shape {
        let first: CGFloat

        func path(in rect: CGRect) -> Path {
            var path = Path()
            for x in stride(from: first, through: -first, by: 16) {
                path.move(to: CGPoint(x: rect.midX + x, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.midX + x, y: rect.maxY))
            }
            return path
        }
    }
}

/// A white jade flute, for the buds' stems.
struct Flute: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [.white, Color(red: 0.79, green: 0.70, blue: 0.92)],
                           startPoint: .leading, endPoint: .trailing)
            Holes().fill(Color(red: 0.35, green: 0.23, blue: 0.50))
        }
    }

    private struct Holes: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            for y in stride(from: rect.minY + 10, to: rect.maxY - 4, by: 4.5) {
                path.addEllipse(in: CGRect(x: rect.midX - 1.5, y: y - 1.1, width: 3, height: 2.2))
            }
            return path
        }
    }
}

/// Looped hair with a blossom in it, a lock down the back, and a sheer veil
/// over the lower half of the face.
struct VeiledLady: View {
    private static let hair = LinearGradient(colors: [Color(red: 0.62, green: 0.52, blue: 0.82),
                                                      Color(red: 0.24, green: 0.17, blue: 0.38)],
                                             startPoint: .top, endPoint: .bottom)

    var body: some View {
        ZStack(alignment: .topLeading) {
            Path { path in   // the lock
                path.move(to: CGPoint(x: 19, y: 4))
                path.addCurve(to: CGPoint(x: 23, y: 15), control1: CGPoint(x: 23, y: 6), control2: CGPoint(x: 23.6, y: 10))
                path.addCurve(to: CGPoint(x: 22, y: 31), control1: CGPoint(x: 22.6, y: 21), control2: CGPoint(x: 25, y: 25))
                path.addCurve(to: CGPoint(x: 20, y: 15), control1: CGPoint(x: 21, y: 27), control2: CGPoint(x: 19, y: 21))
                path.closeSubpath()
            }
            .fill(Self.hair)
            Path { path in   // the veil
                path.move(to: CGPoint(x: -0.3, y: 11.5))
                path.addQuadCurve(to: CGPoint(x: 21.6, y: 10.5), control: CGPoint(x: 8, y: 8.6))
                path.addQuadCurve(to: CGPoint(x: 19.5, y: 25), control: CGPoint(x: 22.5, y: 18))
                path.addQuadCurve(to: CGPoint(x: 14.5, y: 25.5), control: CGPoint(x: 17, y: 22.5))
                path.addQuadCurve(to: CGPoint(x: 9.5, y: 26), control: CGPoint(x: 12, y: 23))
                path.addQuadCurve(to: CGPoint(x: 4.5, y: 24.5), control: CGPoint(x: 7, y: 23))
                path.addQuadCurve(to: CGPoint(x: -0.3, y: 11.5), control: CGPoint(x: 0, y: 19))
                path.closeSubpath()
            }
            .fill(Color(red: 0.77, green: 0.59, blue: 0.94).opacity(0.72))
            Path { path in
                path.move(to: CGPoint(x: -0.3, y: 11.5))
                path.addQuadCurve(to: CGPoint(x: 21.6, y: 10.5), control: CGPoint(x: 8, y: 8.6))
            }
            .stroke(roseSilver, lineWidth: 0.9)
            loop(tilt: -24).offset(x: 4.9, y: -9.5)
            loop(tilt: 24).offset(x: 11.7, y: -9.5)
            Path { path in
                path.addArc(center: CGPoint(x: 10.7, y: 10.7), radius: 11,
                            startAngle: .degrees(189), endAngle: .degrees(348), clockwise: false)
                path.addQuadCurve(to: CGPoint(x: 8, y: 5), control: CGPoint(x: 17, y: 3))
                path.addQuadCurve(to: CGPoint(x: -0.2, y: 9), control: CGPoint(x: 3, y: 6))
                path.closeSubpath()
            }
            .fill(Self.hair)
            flower.offset(x: 12.5, y: -2.5)
        }
        .frame(width: 24, height: 48, alignment: .topLeading)
    }

    private func loop(tilt: Double) -> some View {
        Ellipse()
            .stroke(Self.hair, lineWidth: 2.6)
            .frame(width: 5.4, height: 10)
            .rotationEffect(.degrees(tilt))
    }

    private var flower: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { index in
                Ellipse()
                    .fill(blossom)
                    .frame(width: 3.4, height: 5)
                    .offset(y: -2.5)
                    .rotationEffect(.degrees(Double(index) * 72))
            }
            Circle().fill(Color(red: 1, green: 0.89, blue: 0.60)).frame(width: 2.2, height: 2.2)
        }
        .frame(width: 8, height: 8)
    }
}

/// A silk scarf floating in an arch over the case, with sound rippling out
/// from behind it.
struct SilkAndSound: View {
    let on: Bool
    let isMoving: Bool

    var body: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { index in
                Circle()
                    .stroke(orchid, lineWidth: 0.9)
                    .frame(width: 100 + CGFloat(index) * 14, height: 100 + CGFloat(index) * 14)
                    .scaleEffect(isMoving ? 1.16 : 1)
                    .opacity(isMoving ? 0 : 0.4 - Double(index) * 0.2)
                    .animation(isMoving
                               ? .easeOut(duration: 2.4).repeatForever(autoreverses: false).delay(Double(index) * 1.2)
                               : .default,
                               value: isMoving)
            }
            Scarf()
                .fill(LinearGradient(colors: [Color(red: 0.91, green: 0.72, blue: 1), Color(red: 0.56, green: 0.36, blue: 0.84)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 128, height: 124)
                .rotationEffect(.degrees(isMoving ? 2.5 : -2.5))
                .animation(isMoving ? .easeInOut(duration: 1.9).repeatForever(autoreverses: true) : .default, value: isMoving)
        }
        .scaleEffect(on ? 1 : 0.5)
        .opacity(on ? 1 : 0)
        .animation(.easeOut(duration: 0.8), value: on)
    }

    private struct Scarf: Shape {
        func path(in rect: CGRect) -> Path {
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.midX + x, y: rect.midY + y) }
            var path = Path()
            path.move(to: at(0, -61))
            path.addCurve(to: at(60, 6), control1: at(36, -62), control2: at(62, -34))
            path.addCurve(to: at(55, 44), control1: at(59, 20), control2: at(50, 26))
            path.addCurve(to: at(63.5, 6), control1: at(62, 36), control2: at(64, 26))
            path.addCurve(to: at(0, -54), control1: at(63, -30), control2: at(34, -54))
            path.addCurve(to: at(-63.5, 6), control1: at(-34, -54), control2: at(-63, -30))
            path.addCurve(to: at(-55, 44), control1: at(-64, 26), control2: at(-62, 36))
            path.addCurve(to: at(-60, 6), control1: at(-50, 26), control2: at(-59, 20))
            path.addCurve(to: at(0, -61), control1: at(-62, -34), control2: at(-36, -62))
            path.closeSubpath()
            return path
        }
    }
}

/// A sea of clouds, with petals drifting down. The petals hold
/// still when `isMoving` is false.
struct PetalClouds: View {
    let isMoving: Bool

    var body: some View {
        ZStack {
            CloudBank(top: 0.24, puffs: [(0.02, 0.17), (0.14, 0.12), (0.27, 0.18), (0.42, 0.12), (0.55, 0.17),
                                         (0.68, 0.22), (0.82, 0.15), (0.95, 0.21)])
                .fill(cloud(Color(red: 0.23, green: 0.13, blue: 0.38)))
            CloudBank(top: 0.12, puffs: [(0, 0.12), (0.12, 0.16), (0.25, 0.10), (0.38, 0.15), (0.52, 0.11),
                                         (0.64, 0.14), (0.78, 0.17), (0.90, 0.12), (1, 0.15)])
                .fill(cloud(Color(red: 0.14, green: 0.08, blue: 0.25)))
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !isMoving)) { timeline in
                Canvas { context, size in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    for petal in 0..<20 {
                        let sway = sin(time * 0.9 + scatter(petal, 0) * 6) * 9
                        let x = scatter(petal, 1) * size.width + sway
                        let fallen = scatter(petal, 2) * size.height + time * (9 + 11 * scatter(petal, 3))
                        let y = fallen.truncatingRemainder(dividingBy: size.height + 10) - 5
                        let length = 4 + 2.6 * scatter(petal, 4)
                        var place = context
                        place.translateBy(x: x, y: y)
                        place.rotate(by: .radians(scatter(petal, 5) * 6 + time * (0.4 + scatter(petal, 6))))
                        place.fill(Path(ellipseIn: CGRect(x: -length / 2, y: -1.3, width: length, height: 2.6)),
                                   with: .color((petal.isMultiple(of: 2) ? blossom : orchid)
                                       .opacity(0.3 + 0.4 * scatter(petal, 7))))
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func cloud(_ color: Color) -> LinearGradient {
        LinearGradient(colors: [color, color.opacity(0.1)], startPoint: .top, endPoint: .bottom)
    }

    /// Round puffs along the top of a bank reaching down to the bottom edge.
    private struct CloudBank: Shape {
        /// Shares of the height, like the puffs' radii.
        let top: CGFloat
        let puffs: [(x: CGFloat, radius: CGFloat)]

        func path(in rect: CGRect) -> Path {
            let edge = rect.maxY - top * rect.height
            var path = Path()
            path.addRect(CGRect(x: rect.minX, y: edge, width: rect.width, height: rect.maxY - edge))
            for puff in puffs {
                let radius = puff.radius * rect.height
                path.addEllipse(in: CGRect(x: rect.minX + puff.x * rect.width - radius, y: edge - radius,
                                           width: radius * 2, height: radius * 2))
            }
            return path
        }
    }
}
