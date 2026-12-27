import SwiftUI
import UIKit

extension View {
    /// For a page whose picture runs to the top of the screen: nothing over it at first, and as it moves up under the
    /// round buttons, a soft blur, as under the system's own bars. Never a bar.
    func kpTopShade() -> some View {
        modifier(TopShade())
    }
}

private struct TopShade: ViewModifier {
    /// 0 at the very top, 1 once the page has moved up.
    @State private var strength = 0.0

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Double.self, of: Self.shade) { _, value in
                strength = value
            }
            .overlay(alignment: .top) { ground }
    }

    private var ground: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
            LinearGradient(colors: [KP.bg.opacity(0.7), KP.bg.opacity(0.4)], startPoint: .top, endPoint: .bottom)
        }
        .opacity(strength)
        // Melts away downwards, without an edge.
        .mask {
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: 0.5),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
        .frame(height: 84)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }

    /// Over the page's first 80 points. In steps, so it isn't redrawn at every point.
    private nonisolated static func shade(_ geometry: ScrollGeometry) -> Double {
        let moved: CGFloat = geometry.contentOffset.y + geometry.contentInsets.top
        let part: Double = min(1.0, max(0.0, Double(moved) / 80.0))
        let steps: Double = (part * 20.0).rounded()
        return steps / 20.0
    }
}

/// Keeps the swipe back on a page without the system's bar, which would take it away.
struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context _: Context) -> Holder { Holder() }
    func updateUIViewController(_: Holder, context _: Context) {}

    final class Holder: UIViewController, UIGestureRecognizerDelegate {
        private weak var before: (any UIGestureRecognizerDelegate)?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let swipe = navigationController?.interactivePopGestureRecognizer, swipe.delegate !== self else { return }
            before = swipe.delegate
            swipe.delegate = self
            swipe.isEnabled = true
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let swipe = navigationController?.interactivePopGestureRecognizer, swipe.delegate === self else { return }
            swipe.delegate = before
        }

        func gestureRecognizerShouldBegin(_: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
    }
}
