import ComposableArchitecture
import Dependencies
import Kingfisher
import SQLiteData
import SwiftUI

/// Setria on the iPhone: the same site, account, history and recommendations as on the Mac, with its own screens.
@main
struct SetriaPhoneApp: App {
    @UIApplicationDelegateAdaptor(PhoneAppDelegate.self) private var delegate
    @State private var store: StoreOf<PhoneFeature>

    init() {
        AppLanguage.choose(.chosen)

        prepareDependencies {
            $0.defaultDatabase = try! AppDatabase.open()
        }

        #if DEBUG
            let state = PhoneDemo.state
        #else
            let state = PhoneFeature.State()
        #endif
        _store = State(initialValue: Store(initialState: state) { PhoneFeature() })

        KingfisherManager.shared.defaultOptions += [.backgroundDecode]
        ImageCache.default.memoryStorage.config.totalCostLimit = 150 * 1024 * 1024

        _ = CookiesManager.shared // follows signing in and out
        _ = PhoneDownloads.shared // takes up what was being downloaded
    }

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
                .preferredColorScheme(.dark)
        }
    }
}

/// Upright everywhere but the player, which lies on its side.
final class PhoneAppDelegate: NSObject, UIApplicationDelegate {
    static var orientations: UIInterfaceOrientationMask = .portrait

    func application(_: UIApplication, supportedInterfaceOrientationsFor _: UIWindow?) -> UIInterfaceOrientationMask {
        Self.orientations
    }

    func application(_: UIApplication, handleEventsForBackgroundURLSession _: String, completionHandler: @escaping () -> Void) {
        PhoneDownloads.shared.backgroundDone = completionHandler
    }

    /// Turns the screen to `orientations` and keeps it there.
    static func turn(to orientations: UIInterfaceOrientationMask) {
        self.orientations = orientations

        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: orientations)) { _ in }
        }
    }
}
