import SwiftUI

@main
struct ChronieApp: App {
    @StateObject private var engine = StopwatchEngine.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(engine)
                .preferredColorScheme(.dark)
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        engine.appBecameActive()
                    }
                }
        }
    }
}
