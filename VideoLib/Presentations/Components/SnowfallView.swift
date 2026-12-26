import SwiftUI

/// Soft snow over the pages: blurred dots at three depths, slow, drifting a little to either side and fading as they come
/// down. Drawn by Core Animation, so it costs the app itself nothing per frame. Takes no clicks.
struct SnowfallView: NSViewRepresentable {
    func makeNSView(context _: Context) -> NSView { SnowfallNSView() }
    func updateNSView(_: NSView, context _: Context) {}
}

private final class SnowfallNSView: NSView {
    /// Far, middle, near: how wide a flake is, how fast it falls (pt a second), how bright it is, how many a second come
    /// in over 1000 pt of width.
    private static let depths: [(size: CGFloat, speed: CGFloat, alpha: CGFloat, rate: Float)] = [
        (3, 20, 0.35, 2.6),
        (5, 30, 0.45, 1.6),
        (9, 42, 0.3, 0.6),
    ]
    /// The flake's picture, in points.
    private static let imageSize: CGFloat = 24

    private let emitter = CAEmitterLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        emitter.emitterShape = .line
        emitter.renderMode = .unordered
        emitter.beginTime = CACurrentMediaTime()
        layer?.addSublayer(emitter)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func hitTest(_: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        guard bounds.width > 0, bounds.height > 0, emitter.frame.size != bounds.size else { return }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        emitter.frame = bounds
        // Just over the top edge, a little wider than the window: some drift in from the sides.
        emitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.maxY + 12)
        emitter.emitterSize = CGSize(width: bounds.width * 1.15, height: 1)
        emitter.emitterCells = Self.cells(for: bounds.size)
        CATransaction.commit()
    }

    private static func cells(for size: CGSize) -> [CAEmitterCell] {
        depths.flatMap { depth in
            // Half of them drift one way, half the other.
            [CGFloat(-1), 1].map { side in
                let cell = CAEmitterCell()
                cell.contents = flake
                cell.contentsScale = 2
                cell.birthRate = depth.rate / 2 * Float(size.width / 1000)
                cell.lifetime = Float((size.height + 40) / (depth.speed * 0.75))
                cell.velocity = depth.speed
                cell.velocityRange = depth.speed * 0.25
                cell.emissionLongitude = 0 // from a line, that is straight down
                cell.emissionRange = .pi / 14
                cell.xAcceleration = side * depth.speed * 0.012
                cell.scale = depth.size / imageSize
                cell.scaleRange = cell.scale * 0.35
                cell.color = NSColor(white: 1, alpha: depth.alpha).cgColor
                cell.alphaRange = Float(depth.alpha * 0.35)
                // Nearly gone by the bottom edge.
                cell.alphaSpeed = -Float(depth.alpha * 0.8) / cell.lifetime
                return cell
            }
        }
    }

    /// A white dot melting into nothing: no edge, no star.
    private static let flake: CGImage? = {
        let pixels = Int(imageSize * 2)
        guard let context = CGContext(
            data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [1, 0.85, 0.35, 0].map { NSColor(srgbRed: 1, green: 1, blue: 1, alpha: $0).cgColor } as CFArray,
            locations: [0, 0.3, 0.65, 1]
        ) else { return nil }
        let center = CGPoint(x: pixels / 2, y: pixels / 2)
        context.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: CGFloat(pixels) / 2, options: [])
        return context.makeImage()
    }()
}
