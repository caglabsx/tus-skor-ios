import SwiftUI

@main
struct ChronieApp: App {
    @StateObject private var engine = StopwatchEngine.shared
    @StateObject private var groups = GroupSync.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Kronometre değişince süreni gruplara yazar (kilit ekranından başlatıp durdurunca da)
        GroupSync.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(engine)
                .environmentObject(groups)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    groups.handle(url)
                }
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    if let url = activity.webpageURL {
                        groups.handle(url)
                    }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        engine.appBecameActive()
                        Task { @MainActor in
                            await groups.pushMine()
                            await groups.refreshAll()
                        }
                    } else if newPhase == .background {
                        Task { @MainActor in
                            await groups.pushMine()
                        }
                    }
                }
        }
    }
}
