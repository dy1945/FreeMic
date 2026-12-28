import AppKit
import SwiftUI

// Endless motion for the card skins, handed to Core Animation. SwiftUI would
// redo the card on the main thread for every frame; here the window server moves
// ready-made layers, so the app itself does nothing while they play.

/// Specks drifting up or down, like snow.
struct Particle {
    /// Where it starts, as shares of the width and of the height from the top.
    var x: Double
    var y: Double
    var size: CGSize
    var color: Color
    /// Points per second; negative rises.
    var speed: Double
    /// How far it swings to either side, and how long there and back takes.
    var sway: Double
    var swayPeriod: Double
    /// Seconds per turn, if it tumbles.
    var turnPeriod: Double?
    /// A faint disc three times its size around it.
    var hasGlow = false
}

struct ParticleField: NSViewRepresentable {
    let particles: [Particle]
    let isMoving: Bool

    func makeNSView(context: Context) -> ParticleFieldView { ParticleFieldView(particles) }
    func updateNSView(_ view: ParticleFieldView, context: Context) { view.isMoving = isMoving }
}

final class ParticleFieldView: NSView {
    private let particles: [Particle]
    private var specks: [CALayer] = []
    private var arrangedSize = CGSize.zero
    /// Fixed, so that the specks carry on from where they are while the card grows.
    private let start = CACurrentMediaTime()

    var isMoving = false {
        didSet { if isMoving != oldValue { arrange() } }
    }

    init(_ particles: [Particle]) {
        self.particles = particles
        super.init(frame: .zero)
        wantsLayer = true
        for particle in particles {
            let speck = CALayer()
            speck.bounds.size = particle.size
            speck.cornerRadius = min(particle.size.width, particle.size.height) / 2
            speck.backgroundColor = NSColor(particle.color).cgColor
            if particle.hasGlow {
                let glow = CALayer()
                glow.frame = speck.bounds.insetBy(dx: -particle.size.width, dy: -particle.size.height)
                glow.cornerRadius = glow.bounds.width / 2
                glow.backgroundColor = NSColor(particle.color.opacity(0.25)).cgColor
                speck.addSublayer(glow)
            }
            layer?.addSublayer(speck)
            specks.append(speck)
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        if bounds.size != arrangedSize { arrange() }
    }

    private func arrange() {
        arrangedSize = bounds.size
        // Specks leave and enter just outside the edges. Layers count up from the bottom.
        let margin: CGFloat = 6
        let top = bounds.height + margin, bottom = -margin

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        for (particle, speck) in zip(particles, specks) {
            speck.removeAllAnimations()
            speck.position = CGPoint(x: particle.x * bounds.width, y: (1 - particle.y) * bounds.height)
            if particle.turnPeriod != nil {   // the angle its turn starts from, below
                speck.setAffineTransform(CGAffineTransform(rotationAngle: -2 * .pi * particle.x))
            }
            guard isMoving, bounds.height > 0 else { continue }

            let falls = particle.speed > 0
            let crossing = Double(top - bottom) / abs(particle.speed)
            let covered = Double((falls ? top - speck.position.y : speck.position.y - bottom) / (top - bottom))
            let drift = CABasicAnimation.loop("position.y", from: falls ? top : bottom, to: falls ? bottom : top,
                                              duration: crossing)
            drift.beginTime = start - covered * crossing
            speck.add(drift, forKey: "drift")

            let sway = CABasicAnimation.loop("position.x", from: -particle.sway, to: particle.sway,
                                             duration: particle.swayPeriod / 2, autoreverses: true)
            sway.isAdditive = true
            // Out of step with one another.
            sway.beginTime = start - particle.y * particle.swayPeriod
            speck.add(sway, forKey: "sway")

            if let turnPeriod = particle.turnPeriod {
                let turn = CABasicAnimation.loop("transform.rotation.z", from: 0, to: -2 * Double.pi, duration: turnPeriod)
                turn.beginTime = start - particle.x * turnPeriod
                speck.add(turn, forKey: "turn")
            }
        }
    }
}

/// A still picture of `content`, moved as a whole by `loops` while `isMoving`.
/// Give it a frame; the content is centred in it.
struct LoopingPicture<Content: View>: NSViewRepresentable {
    let isMoving: Bool
    let loops: [CABasicAnimation]
    @ViewBuilder let content: Content

    func makeNSView(context: Context) -> LoopingPictureView {
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        return LoopingPictureView(renderer.cgImage, scale: 2)
    }

    func updateNSView(_ view: LoopingPictureView, context: Context) { view.run(isMoving ? loops : []) }
}

final class LoopingPictureView: NSView {
    private let picture = CALayer()
    private var isRunning = false

    init(_ image: CGImage?, scale: CGFloat) {
        super.init(frame: .zero)
        wantsLayer = true
        picture.contents = image
        picture.contentsScale = scale
        picture.bounds.size = CGSize(width: CGFloat(image?.width ?? 0) / scale, height: CGFloat(image?.height ?? 0) / scale)
        layer?.addSublayer(picture)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.position = CGPoint(x: bounds.midX, y: bounds.midY)
        CATransaction.commit()
    }

    func run(_ loops: [CABasicAnimation]) {
        guard isRunning == loops.isEmpty else { return }
        isRunning = !loops.isEmpty
        picture.removeAllAnimations()
        for loop in loops { picture.add(loop, forKey: loop.keyPath) }
    }
}

extension CABasicAnimation {
    static func loop(_ keyPath: String, from: Double, to: Double, duration: Double,
                     autoreverses: Bool = false) -> CABasicAnimation {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = from
        animation.toValue = to
        animation.duration = duration
        animation.autoreverses = autoreverses
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: autoreverses ? .easeInEaseOut : .linear)
        // Slow motion looks the same at 30 fps as at a ProMotion display's 120.
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
        return animation
    }
}
