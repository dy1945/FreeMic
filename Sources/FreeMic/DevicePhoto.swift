import SwiftUI
import AppKit

/// A headset the connect card has official photos of.
enum PhotographedHeadset: String, CaseIterable, Identifiable {
    case freeBudsPro5 = "freebuds-pro-5"
    case freeClip2 = "freeclip-2"

    struct Colour: Identifiable, Equatable {
        /// Folder name in the app's `DeviceArt`.
        let id: String
        let title: String
    }

    var id: String { rawValue }

    init?(deviceName: String) {
        let name = deviceName.lowercased()
        let match = Self.allCases.first { name.contains($0.title.lowercased()) }
        guard let match else { return nil }
        self = match
    }

    var title: String {
        switch self {
        case .freeBudsPro5: return "FreeBuds Pro 5"
        case .freeClip2: return "FreeClip 2"
        }
    }

    /// Named as on Huawei's site.
    var colours: [Colour] {
        func colour(_ id: String, _ zh: String, _ en: String) -> Colour {
            Colour(id: id, title: Localization.shared.t(zh, en))
        }
        switch self {
        case .freeBudsPro5:
            return [colour("blue", "穹宇蓝", "Blue"), colour("silver", "冰霜银", "Grey"),
                    colour("white", "雪域白", "White"), colour("gold", "大地金", "Sand")]
        case .freeClip2:
            return [colour("blue", "丹宁蓝", "Blue"), colour("white", "羽沙白", "White"),
                    colour("black", "摩登黑", "Black"), colour("rose-gold", "玫瑰金", "Rose Gold"),
                    colour("berry-purple", "冰莓紫", "Berry Purple"), colour("play", "潮玩拼色", "Color Play")]
        }
    }

    /// Where things are on the photo, in the pixels `tools/device_art.py` traced it in.
    fileprivate var geometry: DevicePhoto.Geometry {
        switch self {
        case .freeBudsPro5:
            return .init(canvas: CGSize(width: 1560, height: 1280), lidTop: 60, hinge: 500, seam: 612, coverHeight: 430,
                         budsDrop: 300, shownHeight: 108)
        case .freeClip2:
            return .init(canvas: CGSize(width: 1050, height: 1400), lidTop: 262, hinge: 768, seam: 862, coverHeight: 430,
                         budsDrop: 360, shownHeight: 128)
        }
    }

    /// The photo in one piece, small; nil when the app was built without photos.
    func thumbnail(colour: String) -> NSImage? { image("whole", colour: colour) }

    fileprivate func image(_ layer: String, colour: String) -> NSImage? {
        Bundle.main.url(forResource: layer, withExtension: "png", subdirectory: "DeviceArt/\(rawValue)/\(colour)")
            .flatMap(NSImage.init(contentsOf:))
    }

    /// The photos aren't in the repository (see `tools/device_art.py`), so a build may lack them.
    static let photosAreIncluded = allCases.contains { $0.thumbnail(colour: "blue") != nil }
}

/// A product photo cut into layers, so its lid can be closed and opened.
struct DevicePhoto {
    /// Vertical positions with the case open, on a canvas the size of the photo.
    struct Geometry {
        let canvas: CGSize
        let lidTop: CGFloat
        let hinge: CGFloat
        /// Where the closed lid's front edge meets the case.
        let seam: CGFloat
        let coverHeight: CGFloat
        /// How far down the buds are out of sight.
        let budsDrop: CGFloat
        /// Height to draw the canvas at, in points.
        let shownHeight: CGFloat
    }

    let geometry: Geometry
    let cover, lid, back, buds, front: NSImage
    /// A bud held above the case.
    let float: NSImage?

    init?(_ headset: PhotographedHeadset, colour: String) {
        func image(_ layer: String) -> NSImage? { headset.image(layer, colour: colour) }
        guard let cover = image("cover"), let lid = image("lid"), let back = image("back"),
              let buds = image("buds"), let front = image("front") else { return nil }
        geometry = headset.geometry
        (self.cover, self.lid, self.back, self.buds, self.front) = (cover, lid, back, buds, front)
        float = image("float")
    }
}

/// The photographed case: its lid tips back, the buds come up, and it ends as
/// the photo itself.
struct DevicePhotoArt: View {
    @ObservedObject var model: ConnectCardModel
    let photo: DevicePhoto

    var body: some View {
        let geometry = photo.geometry
        let scale = geometry.shownHeight / geometry.canvas.height
        let size = CGSize(width: geometry.canvas.width * scale, height: geometry.shownHeight)

        ZStack {
            // Pale, or the dark cases would sink into the black card.
            Glow(color: Color(red: 0.75, green: 0.82, blue: 1), on: model.budsOut)

            ZStack {
                PhotoLid(photo: photo, scale: scale, openness: model.lidOpen ? 1 : 0, part: .behindCase)
                layer(photo.back)
                layer(photo.buds)
                    .offset(y: model.budsOut ? 0 : geometry.budsDrop * scale)
                    .animation(.spring(response: 0.5, dampingFraction: 0.8), value: model.budsOut)
                if let float = photo.float { floating(float, size: size) }
                layer(photo.front)
                PhotoLid(photo: photo, scale: scale, openness: model.lidOpen ? 1 : 0, part: .inFront)
            }
            .animation(.spring(response: 0.55, dampingFraction: 0.78), value: model.lidOpen)
            .frame(width: size.width, height: size.height)
        }
        .frame(width: 124, height: 124)
    }

    private func layer(_ image: NSImage) -> some View {
        Image(nsImage: image).resizable().interpolation(.high)
    }

    private func floating(_ image: NSImage, size: CGSize) -> some View {
        layer(image)
            .scaleEffect(model.budsOut ? 1 : 0.5)
            .offset(y: model.budsOut ? 0 : size.height * 0.4)
            .opacity(model.budsOut ? 1 : 0)
            .animation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.07), value: model.budsOut)
            .offset(y: model.floating ? -3 : 0)
            .animation(model.floating ? .easeInOut(duration: 1.6).repeatForever(autoreverses: true) : .default,
                       value: model.floating)
    }
}

/// The photographed lid, projected onto the front view like `HingedLid`. Its
/// front edge starts below the hinge, in front of the case, and swings up and
/// back behind it — so it's drawn in two places, each showing its share.
private struct PhotoLid: View, Animatable {
    enum Part { case inFront, behindCase }

    let photo: DevicePhoto
    let scale: CGFloat
    /// 0 is closed, 1 open.
    var openness: Double
    let part: Part

    var animatableData: Double {
        get { openness }
        set { openness = newValue }
    }

    var body: some View {
        let g = photo.geometry
        let angle = openness * .pi / 2
        let reach = g.hinge - g.lidTop
        // 1 fully open, 0 edge-on; below 0 the front edge is still under the hinge.
        let start = -(g.seam - g.hinge) / reach
        let rise = start + (1 - start) * CGFloat(sin(angle))
        let edge = g.hinge - reach * rise
        let isInFront = rise <= 0

        ZStack {
            if isInFront == (part == .inFront) {
                // The outside, from its far side down to the front edge, or on
                // towards the hinge once the inside is in front of it.
                let depth = CGFloat(max(0, cos(angle)))
                let height = g.coverHeight * depth
                let bottom = edge + max(0, g.hinge - edge) * depth
                if depth > 0.02 {
                    Image(nsImage: photo.cover).resizable().interpolation(.high)
                        // Narrower as it turns away, to stay behind the lid's rounded top.
                        .scaleEffect(x: 1 - 0.22 * pow(1 - depth, 1.5),
                                     y: (bottom - edge + height) / g.coverHeight, anchor: anchor(g.seam))
                        .offset(y: (bottom - g.seam) * scale)
                }
                if !isInFront {
                    Image(nsImage: photo.lid).resizable().interpolation(.high)
                        .scaleEffect(x: 1, y: max(0.001, rise), anchor: anchor(g.hinge))
                }
            }
        }
    }

    private func anchor(_ y: CGFloat) -> UnitPoint { UnitPoint(x: 0.5, y: y / photo.geometry.canvas.height) }
}
