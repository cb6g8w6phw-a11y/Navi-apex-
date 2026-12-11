import SwiftUI

@main
struct NaviApexApp: App {
    var body: some Scene {
        WindowGroup {
            MapScreen()
                .preferredColorScheme(.dark)
        }
    }
}
