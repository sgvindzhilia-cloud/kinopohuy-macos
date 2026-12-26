// A window with the player's controls in the system's own Liquid Glass, over a drawn scene: to see the real material.
import AppKit
import SwiftUI

struct Hills: Shape {
    let points: [(Double, Double)]
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: r.height))
        for (x, y) in points { p.addLine(to: CGPoint(x: r.width * x, y: r.height * y)) }
        p.addLine(to: CGPoint(x: r.width, y: r.height))
        return p
    }
}

struct Scene1: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.36, green: 0.5, blue: 0.58), Color(red: 0.78, green: 0.6, blue: 0.5), Color(red: 0.3, green: 0.25, blue: 0.27)], startPoint: .top, endPoint: .bottom)
            Circle().fill(Color(red: 1, green: 0.88, blue: 0.72)).frame(width: 170).position(x: 850, y: 230)
            Hills(points: [(0, 0.66), (0.18, 0.43), (0.34, 0.63), (0.52, 0.36), (0.7, 0.6), (0.86, 0.4), (1, 0.56)]).fill(Color(red: 0.3, green: 0.29, blue: 0.32))
            Hills(points: [(0, 0.84), (0.22, 0.63), (0.44, 0.84), (0.66, 0.6), (1, 0.8)]).fill(Color(red: 0.17, green: 0.19, blue: 0.2))
            Color.black.opacity(0.3)
        }
    }
}

struct Row: View {
    let clear: Bool
    var glass: Glass { clear ? .clear : .regular }
    func round(_ s: String, _ d: CGFloat) -> some View {
        Image(systemName: s).font(.system(size: d * 0.4, weight: .semibold)).frame(width: d, height: d).glassEffect(glass, in: Circle())
    }
    func pill(_ t: String) -> some View {
        Text(t).font(.system(size: 15, weight: .semibold)).padding(.horizontal, 18).frame(height: 40).glassEffect(glass, in: Capsule())
    }
    var body: some View {
        VStack(spacing: 18) {
            HStack {
                round("xmark", 40)
                HStack(spacing: 20) { Image(systemName: "pip.enter"); Image(systemName: "airplayvideo"); Image(systemName: "arrow.up.left.and.arrow.down.right") }
                    .font(.system(size: 16, weight: .semibold)).padding(.horizontal, 18).frame(height: 40).glassEffect(glass, in: Capsule())
                Spacer()
                Text(clear ? "Glass.clear" : "Glass.regular").font(.system(size: 14, weight: .bold))
            }
            HStack(spacing: 8) {
                Button {} label: { Label("Смотреть", systemImage: "play.fill").foregroundStyle(.black).fontWeight(.semibold) }.buttonStyle(.glassProminent).tint(.white)
                Button("Подробнее", systemImage: "info.circle") {}.buttonStyle(.glass)
                Button("Ещё", systemImage: "ellipsis") {}.labelStyle(.iconOnly).buttonStyle(.glass).buttonBorderShape(.circle)
                Button("Фильмы") {}.buttonStyle(.glass).controlSize(.large)
                Button("Сериалы") {}.buttonStyle(.glass).controlSize(.large)
            }
            .buttonBorderShape(.capsule).controlSize(.extraLarge)
            HStack(spacing: 80) { round("gobackward.10", 58); round("pause.fill", 84); round("goforward.10", 58) }
            HStack(spacing: 10) { pill("О сериале"); pill("Серии"); round("backward.end.fill", 40); round("forward.end.fill", 40); Spacer(); pill("20:48 · закончится в 21:25"); pill("7.8") }
        }
        .foregroundStyle(.white)
    }
}

final class Delegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    func applicationDidFinishLaunching(_: Notification) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1160, height: 760), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: ZStack { Scene1(); VStack(spacing: 36) { Row(clear: true); Row(clear: false) }.padding(36) }.frame(width: 1160, height: 760).environment(\.colorScheme, .dark))
        window.level = .floating
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = Delegate()
    app.setActivationPolicy(.regular)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
