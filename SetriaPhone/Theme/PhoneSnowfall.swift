import SwiftUI

/// Soft snow over the pages, the Mac app's: blurred dots at three depths, slow, drifting a little and fading as they
/// come down. Drawn by Core Animation; takes no touches.
struct PhoneSnowfall: UIViewRepresentable {
    func makeUIView(context _: Context) -> UIView { SnowfallUIView() }
    func updateUIView(_: UIView, context _: Context) {}
}

private final class SnowfallUIView: UIView {
    /// How wide a flake is, how fast it falls (pt a second), how bright it is, how many a second come in.
    private static let depths: [(size: CGFloat, speed: CGFloat, alpha: CGFloat, rate: Float)] = [
        (3, 20, 0.35, 1.3),
        (5, 30, 0.45, 0.8),
        (8, 42, 0.3, 0.3),
    ]
    private static let imageSize: CGFloat = 24

    private let emitter = CAEmitterLayer()
    private var laidOut = CGSize.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        emitter.emitterShape = .line
        emitter.renderMode = .unordered
        emitter.beginTime = CACurrentMediaTime()
        layer.addSublayer(emitter)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0, laidOut != bounds.size else { return }
        laidOut = bounds.size

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        emitter.frame = bounds
        emitter.emitterPosition = CGPoint(x: bounds.midX, y: -12)
        emitter.emitterSize = CGSize(width: bounds.width * 1.15, height: 1)
        emitter.emitterCells = Self.cells(height: bounds.height)
        CATransaction.commit()
    }

    private static func cells(height: CGFloat) -> [CAEmitterCell] {
        depths.flatMap { depth in
            [CGFloat(-1), 1].map { side in
                let cell = CAEmitterCell()
                cell.contents = flake
                cell.contentsScale = 2
                cell.birthRate = depth.rate / 2
                cell.lifetime = Float((height + 40) / (depth.speed * 0.75))
                cell.velocity = depth.speed
                cell.velocityRange = depth.speed * 0.25
                cell.emissionLongitude = .pi // from a line, down: UIKit's y grows downwards
                cell.emissionRange = .pi / 14
                cell.xAcceleration = side * depth.speed * 0.012
                cell.scale = depth.size / imageSize
                cell.scaleRange = cell.scale * 0.35
                cell.color = UIColor(white: 1, alpha: depth.alpha).cgColor
                cell.alphaRange = Float(depth.alpha * 0.35)
                cell.alphaSpeed = -Float(depth.alpha * 0.8) / cell.lifetime
                return cell
            }
        }
    }

    private static let flake: CGImage? = {
        let pixels = Int(imageSize * 2)
        guard let context = CGContext(
            data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [1, 0.85, 0.35, 0].map { UIColor(red: 1, green: 1, blue: 1, alpha: $0).cgColor } as CFArray,
            locations: [0, 0.3, 0.65, 1]
        ) else { return nil }
        let center = CGPoint(x: pixels / 2, y: pixels / 2)
        context.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: CGFloat(pixels) / 2, options: [])
        return context.makeImage()
    }()
}
