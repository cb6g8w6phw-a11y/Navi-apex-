import KiteShared
import SwiftUI
import UIKit

@main
struct NaviApexApp: App {
    @Environment(\.scenePhase) private var phase

    init() {
        // Import only compatible legacy preferences before the shared engine reads its store.
        NaviLegacyMigration.run()
        if #available(iOS 16.2, *) { LiveTurns.shared.bridge = LiveTurn() }
    }

    var body: some Scene {
        WindowGroup {
            SharedApp()
                .ignoresSafeArea()
                .onOpenURL { url in MainViewControllerKt.kiteOpenLink(text: url.absoluteString) }
        }
        .onChange(of: phase) { p in
            switch p {
            case .active: MainViewControllerKt.kiteForeground()
            case .background: MainViewControllerKt.kiteBackground()
            default: break
            }
        }
    }
}

private struct SharedApp: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        MainViewControllerKt.MainViewController()
    }
    func updateUIViewController(_ controller: UIViewController, context: Context) {}
}
